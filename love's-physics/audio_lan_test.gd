extends SceneTree
const REPORT := "/tmp/physics-audio-peer-verified.flag"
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
func run():
	create_timer(18).timeout.connect(func(): print("FAIL timeout");quit(1))
	change_scene_to_file("res://main.tscn")
	await frames(5)
	game = current_scene
	game.lan_port = 24585
	game.prefs.flags.select = true
	game.set_physics_process(false)
	if host:
		if FileAccess.file_exists(REPORT): DirAccess.remove_absolute(REPORT)
		game.lan.host()
		check(await wait_for(func(): return game.mode==game.Mode.SELECT),"guest joined")
		game.load_chapter(2)
		check(await wait_for(func(): return not game.lan.loading),"round ready")
		game.audio.event("jump",0)
		game.audio.event("jump",0)
		game.audio.event("grasp",1)
		await frames(10)
		game.load_level(0)
		check(await wait_for(func(): return not game.lan.loading),"retry ready")
		game.audio.event("jump",0)
		check(await wait_for(func(): return FileAccess.file_exists(REPORT)),"guest checked audio")
		check(FileAccess.get_file_as_string(REPORT)=="passed","authoritative cues match")
		check(game.audio.volumes.SFX==game.audio.DEFAULTS.SFX,"guest volume changes stay local")
		await frames(8)
		quit(failed)
	else:
		game.lan.join("127.0.0.1")
		check(await wait_for(func(): return int(game.audio.counts.get("jump",0))==2),"real reliable cues arrive across retry")
		check(game.audio.counts.get("grasp",0)==1,"partner interaction cue arrives once")
		var old_count: int = game.audio.counts.get("jump",0)
		game.audio.receive(game.lan.epoch-1,9999,"jump",0,1)
		game.audio.receive(game.lan.epoch,game.audio.received_serial,"jump",0,1)
		check(game.audio.counts.jump==old_count,"stale epoch and duplicate cue ignored")
		game.audio.event("wave",0)
		check(game.audio.counts.get("wave",0)==0,"guest does not predict gameplay cue twice")
		game.mode = game.Mode.PAUSE
		var sequence: int = game.audio.received_serial+1
		game.audio.receive(game.lan.epoch,sequence,"wave",0,1)
		game.mode = game.Mode.PLAY
		game.audio.receive(game.lan.epoch,sequence,"wave",0,1)
		check(game.audio.counts.get("wave",0)==0,"paused packet is consumed without replay")
		game.prefs.open()
		game.prefs.preview_volume(0,"SFX")
		check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")),"guest can mute independently")
		var report := FileAccess.open(REPORT,FileAccess.WRITE)
		report.store_string("passed" if failed==0 else "failed")
		report.close()
		await frames(12)
		quit(failed)
