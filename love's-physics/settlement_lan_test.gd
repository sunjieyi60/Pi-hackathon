extends SceneTree
const READY := "res://.godot/physics-settlement-guest-ready.flag"
const DONE := "res://.godot/physics-settlement-guest-done.flag"
var game
var host := false
var failures := 0
func _initialize():
	set_meta("test_input",true)
	host = OS.get_cmdline_user_args().has("host")
	call_deferred("run")
func frames(n: int):
	for i in n: await physics_frame
func check(ok: bool,label: String):
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ",label)
func wait_for(test: Callable):
	for i in 500:
		if test.call(): return true
		await physics_frame
	return false
func mark(path: String):
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string("passed" if failures==0 else "failed")
	file.close()
func run():
	create_timer(18).timeout.connect(func(): print("FAIL network timeout");quit(1))
	change_scene_to_file("res://main.tscn")
	await frames(5)
	game = current_scene
	game.lan_port = 24584
	game.prefs.path = "res://.godot/end_%s.cfg"%str(host)
	game.prefs.flags.select = true
	game.set_physics_process(false)
	if host:
		for path in [READY,DONE]:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
		game.lan.host()
		check(await wait_for(func(): return game.mode==game.Mode.SELECT),"guest joined")
		for n in range(1,7):
			game.load_chapter(n)
			check(await wait_for(func(): return not game.lan.loading),"chapter %d ready"%n)
			if n==2:
				game.stats.tick(74)
				game.stats.event("locks",0)
				game.stats.death(3)
				game.achievements.award("duo_lock")
				game.load_level(0)
				check(await wait_for(func(): return not game.lan.loading),"retry ready")
			if n==3: game.stats.tick(26)
			if n==6:
				game.stats.event("waves",0)
				game.stats.event("waves",1)
			game.transition(1)
			if n<6:
				check(game.settlement.snapshot.is_empty(),"no summary before all six clears")
				game.advance_after_clear(1)
				check(await wait_for(func(): return not game.lan.loading),"next chapter ready")
		game.settlement.open()
		game.settlement.open() # The peer must ignore an already revealed epoch.
		check(await wait_for(func(): return FileAccess.file_exists(READY)),"guest received result")
		check(FileAccess.get_file_as_string(READY)=="passed","guest result matches authoritative facts")
		game.settlement.proceed()
		check(await wait_for(func(): return game.mode==game.Mode.SELECT),"host returns to map selection")
		check(await wait_for(func(): return FileAccess.file_exists(DONE)),"guest continued")
		check(FileAccess.get_file_as_string(DONE)=="passed","guest continuation and archive verified")
		game.soundtrack.shutdown()
		OS.delay_msec(200)
		quit(failures)
	else:
		game.lan.join("127.0.0.1")
		check(await wait_for(func(): return game.mode==game.Mode.RESULT),"guest shows result page")
		var memory: Dictionary = game.settlement.snapshot.duplicate(true)
		check(memory.chapter_mask==63 and memory.stages.size()==6,"guest summary requires all six chapters")
		check(memory.facts.time==100 and memory.facts.deaths==1,"host time and shared deaths match")
		check(memory.quote.contains("双向奔赴") and memory.quote.contains("重新出发了 1 次"),"same fact-based message")
		check(memory.awards.any(func(a): return a.id=="duo_lock" and a.earned),"earned achievements synchronized")
		check(game.ui.buttons[-2].disabled,"guest continuation button disabled")
		game.settlement.proceed()
		check(game.mode==game.Mode.RESULT,"guest cannot advance authority")
		var old := memory.duplicate(true)
		old.quote = "outdated"
		game.settlement.reveal(game.lan.epoch-1,old)
		game.settlement.reveal(game.lan.epoch,old)
		check(game.settlement.snapshot.quote==memory.quote,"stale and duplicate reveals ignored")
		await frames(6)
		check(game.stats.total.time==100 and game.stats.journeys.size()==1,"reading and duplicate reveal do not alter totals")
		mark(READY)
		check(await wait_for(func(): return game.mode==game.Mode.LOBBY),"guest waits for next map")
		check(game.stats.journeys[0].memory==memory,"guest archive preserves full message and awards")
		mark(DONE)
		await frames(8)
		game.soundtrack.shutdown()
		OS.delay_msec(200)
		quit(failures)
