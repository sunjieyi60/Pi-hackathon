extends SceneTree
var game
var host := false
var failures := 0
const REPORT := "/tmp/physics-coop-stats-verified.flag"
func _initialize():
	set_meta("test_input",true)
	host = OS.get_cmdline_user_args().has("host")
	call_deferred("run")
func check(ok: bool,label: String):
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ",label)
func wait_for(test: Callable):
	for i in 500:
		if test.call(): return true
		await physics_frame
	return false
func run():
	create_timer(18).timeout.connect(func(): print("FAIL network timeout");quit(1))
	change_scene_to_file("res://main.tscn")
	for i in 5: await physics_frame
	game = current_scene
	game.lan_port = 24583
	game.prefs.flags.select = true
	game.set_physics_process(false)
	if host:
		if FileAccess.file_exists(REPORT): DirAccess.remove_absolute(REPORT)
		game.lan.host()
		check(await wait_for(func(): return game.mode==game.Mode.SELECT),"guest joined")
		game.load_chapter(2)
		check(await wait_for(func(): return not game.lan.loading),"first round ready")
		game.stats.tick(2)
		game.stats.event("hands",0)
		game.stats.death(3)
		game.stats.sync()
		for i in 8: await physics_frame
		game.load_level(0)
		check(await wait_for(func(): return not game.lan.loading),"retry round ready")
		game.stats.tick(1)
		game.stats.finish()
		game.stats.sync()
		for i in 40: await physics_frame
		check(await wait_for(func(): return FileAccess.file_exists(REPORT)),"guest reported verification")
		check(FileAccess.get_file_as_string(REPORT)=="passed","guest verified stats")
		quit(failures)
	else:
		game.lan.join("127.0.0.1")
		check(await wait_for(func(): return game.stats.finished),"received finished run")
		var s = game.stats
		check(absf(s.total.time-3)<0.001,"guest time authoritative without duplication")
		check(s.total.hands==1 and s.total.players[0].hands==1,"attributed event synchronized")
		check(s.total.deaths==1 and s.total.players[0].deaths==1 and s.total.players[1].deaths==1,"shared failure and individual deaths synchronized")
		check(s.run.time==3 and s.run.deaths==1,"retry preserves full run")
		check(s.levels.chapter_2.history.size()==1 and s.total.clears==1,"repeat snapshots do not duplicate clears or history")
		s.tick(10)
		check(s.total.time==3,"guest never accumulates locally")
		var report := FileAccess.open(REPORT,FileAccess.WRITE)
		report.store_string("passed" if failures==0 else "failed")
		report.close()
		for i in 8: await physics_frame
		quit(failures)
