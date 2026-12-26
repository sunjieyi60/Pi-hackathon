extends SceneTree
# Run in two independent Godot processes with -- host and -- guest.
var game
var host := false
var timer := 0
var failed := 0

func _initialize():
	set_meta("test_input",true)
	host = OS.get_cmdline_user_args().has("host")
	call_deferred("run")

func frames(n):
	for i in n:
		await physics_frame

func key(code,pressed):
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func tap(code):
	key(code,true)
	await frames(1)
	key(code,false)
	await frames(1)

func expect(condition: Callable,label: String):
	for i in 260:
		if condition.call():
			print("PASS ",label)
			return
		await physics_frame
	print("FAIL ",label," state ",game.mode," round ",game.lan.epoch)
	failed += 1
	quit(1)
	await physics_frame

func run():
	create_timer(45).timeout.connect(func(): print("FAIL timeout");quit(1))
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await frames(5)
	game = current_scene
	game.prefs.path = "res://.godot/lan_check_%s.cfg" % ("host" if host else "guest")
	game.prefs.flags.select = true
	game.album.path = ""
	game.album.cards = ConfigFile.new()
	game.ui.buttons[1].pressed.emit()
	if host:
		game.ui.buttons[0].pressed.emit()
		await expect(func(): return game.mode==game.Mode.SELECT,"joined")
	else:
		game.ui.field.text = "127.0.0.1"
		game.ui.buttons[1].pressed.emit()
	for index in 2:
		if host:
			if index==0: game.ui.buttons[0].pressed.emit()
			else: game.load_level(1,false,true)
		await expect(func(): return game.mode==game.Mode.OPENING and game.lan.epoch==index+1,"opening")
		if host==(index==0):
			for i in 7: await tap(KEY_SPACE)
			await frames(24)
			await expect(func(): return game.opening.done and game.opening.phase==0 and not game.actors[0].visible,"early finisher waits")
		else:
			await frames(78)
			await expect(func(): return game.opening.page==0 and not game.opening.done,"independent reading")
			for i in 7: await tap(KEY_SPACE)
		await expect(func(): return game.opening.phase==1 and not game.actors[1].visible,"both falling")
		await expect(func(): return game.mode==game.Mode.PLAY and game.actors[1].visible,"both ready")
		await frames(16)
	if host:
		var chapter_map = game.Campaign.build(3)
		game.story_path = "res://.godot/host_story_test.cfg"
		game.save_chapter(3,game.Maps.encode(chapter_map.items,chapter_map.extent,chapter_map.theme,0,"f3efdf"))
		game.load_chapter(3)
	await expect(func(): return game.chapter==3 and game.data.bg=="f3efdf" and not game.lan.loading,"host edited campaign sync")
	if host:
		game.actors[0].position = Vector2(2190,1380)
		game.actors[1].position = game.data.gems[0]+Vector2(0,42)
	await expect(func(): return game.crystals==1 and game.checkpoint==Vector2.ZERO and game.touches.get(Vector2(2190,1380))==1,"one flag and shared reward")
	if host:
		await frames(15)
		game.actors[1].position = Vector2(2270,1380)
	await expect(func(): return game.checkpoint.x==2190,"dual flag")
	if host:
		await frames(12)
		game.actors[0].position.y=2200
	await expect(func(): return game.lan.epoch==4 and game.checkpoint.x==2190 and game.crystals==1,"reward after death")
	if host:
		await frames(16)
		for i in 2: game.actors[i].position = game.data.goal+Vector2(40-80*i,0)
	await expect(func(): return game.chapter==4 and game.crystals==0,"next chapter clears")
	await frames(16)
	game.title()
	print("FAILURES ",failed)
	quit(failed)
