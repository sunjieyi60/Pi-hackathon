extends SceneTree
const FIRST := "/tmp/physics-chat-point-peer.flag"
const DONE := "/tmp/physics-chat-event-peer.flag"
var game
var host := false
var failed := 0
func _initialize():
	set_meta("test_input",true)
	host = OS.get_cmdline_user_args().has("host")
	call_deferred("run")
func frames(n: int):
	for i in n: await physics_frame
func check(ok: bool,label: String):
	if not ok: failed += 1
	print("PASS " if ok else "FAIL ",label)
func wait_for(test: Callable):
	for i in 500:
		if test.call(): return true
		await physics_frame
	return false
func mark(path: String):
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string("passed" if failed==0 else "failed")
	file.close()
func run():
	create_timer(22).timeout.connect(func(): print("FAIL timeout");quit(1))
	change_scene_to_file("res://main.tscn")
	await frames(5)
	game = current_scene
	game.lan_port = 24586
	game.prefs.flags.select = true
	game.set_physics_process(false)
	if host:
		for file in [FIRST,DONE]:
			if FileAccess.file_exists(file): DirAccess.remove_absolute(file)
		game.lan.host()
		check(await wait_for(func(): return game.mode==game.Mode.SELECT),"guest joined")
		var point := preload("res://chat_schema.gd").fresh(700,840)
		point.id = "point_hello"
		point.who = 2
		point.radius = 180
		var event := preload("res://chat_schema.gd").fresh(700,840)
		event.id = "grasp_conversation"
		event.trigger = "grasp"
		event.scope = "map"
		event.lines = [{"speaker":2,"text":"我接住了。"},{"speaker":3,"text":"那我上来。"},{"speaker":2,"text":"嗯，慢点。"},{"speaker":3,"text":"知道啦。"}]
		game.start_custom(game.editor.SAMPLE.duplicate(true)+[point,event])
		check(await wait_for(func(): return not game.lan.loading),"JSON map ready on both peers")
		game.actors[0].position = Vector2(700,840)
		game.actors[1].position = Vector2(760,840)
		for a in game.actors:
			a.velocity = Vector2(0,35)
			a.move_and_slide()
		check(await wait_for(func(): return FileAccess.file_exists(FIRST)),"arrival conversation synchronized")
		check(FileAccess.get_file_as_string(FIRST)=="passed","peer verifies JSON scene")
		game.chat.reset_view()
		game.achievements.event("grasp",1)
		check(await wait_for(func(): return FileAccess.file_exists(DONE)),"interaction conversation synchronized")
		check(FileAccess.get_file_as_string(DONE)=="passed","peer verifies roles and deduplication")
		await frames(8)
		quit(failed)
	else:
		game.lan.join("127.0.0.1")
		check(await wait_for(func(): return game.chat.active_id=="point_hello" and game.chat.card.visible),"point reaches guest")
		check(game.data.chats.size()==2 and game.data.chats[1].lines.size()==4,"map JSON transfers dialogue groups intact")
		mark(FIRST)
		check(await wait_for(func(): return game.chat.active_id=="grasp_conversation"),"interaction reaches guest")
		check(game.chat.lines.size()==4 and game.chat.lines[0].speaker==1 and game.chat.lines[1].speaker==0,"actual pink actor binds triggerer and partner")
		var text: String = game.chat.words.text
		var sequence: int = game.chat.received_serial
		game.chat.reveal(game.lan.epoch-1,sequence+100,"old",[{"speaker":0,"text":"old"}],2.4)
		game.chat.reveal(game.lan.epoch,sequence,"duplicate",[{"speaker":0,"text":"duplicate"}],2.4)
		check(game.chat.words.text==text,"stale and repeated conversation packets ignored")
		game.mode = game.Mode.PAUSE
		var elapsed: float = game.chat.elapsed
		game.chat._process(5)
		check(game.chat.elapsed==elapsed and not game.chat.card.visible,"guest pause freezes conversation")
		mark(DONE)
		await frames(12)
		quit(failed)
