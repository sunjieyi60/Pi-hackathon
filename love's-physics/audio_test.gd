extends SceneTree
var game
var failures := 0
func _initialize():
	set_meta("test_input",true)
	call_deferred("run")
func frames(n: int):
	for i in n: await physics_frame
func check(ok: bool,label: String):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
func count(event: String) -> int:
	return int(game.soundtrack.counts.get(event,0))
func run():
	create_timer(20).timeout.connect(func(): print("FAIL timeout");quit(1))
	change_scene_to_file("res://main.tscn")
	await frames(8)
	game = current_scene
	await process_frame
	await process_frame
	game.set_physics_process(false)
	var sound = game.soundtrack
	check(sound.track=="title" and sound.players[sound.active].playing,"title music starts")
	check(sound.streams.values().all(func(s): return s!=null and s.get_length()>0),"all selected audio assets load")
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 0.5
	var master := AudioServer.get_bus_index("Master")
	var capture_index := AudioServer.get_bus_effect_count(master)
	AudioServer.add_bus_effect(master,capture)
	await frames(30)
	var buffer := capture.get_buffer(capture.get_frames_available())
	var energy := 0.0
	for frame in buffer: energy += frame.length_squared()
	check(energy>0.00001,"actual audio mixer produces nonzero samples")
	var initial := count("ui_press")
	game.ui.buttons[0].pressed.emit()
	await frames(2)
	check(count("ui_press")==initial+1,"menu confirmation sound")
	var items = game.editor.SAMPLE.duplicate(true)
	game.start_custom(items)
	await frames(100)
	check(sound.track=="gentle","custom and early levels use gentle music")
	sound.players[sound.active].seek(sound.players[sound.active].stream.get_length()-1)
	var active: int = sound.active
	await frames(2)
	check(sound.active!=active and sound.mixing,"short music overlaps at loop boundary")
	game.pause_game()
	await frames(2)
	check(sound.players.all(func(p): return p.stream_paused),"pause freezes music")
	game.resume()
	await frames(2)
	check(not sound.players[sound.active].stream_paused,"resume music")
	# Sampled state changes sound once, repeated snapshots remain silent.
	var a = game.actors[0]
	sound.observe(1.0/60)
	initial = count("jump")
	a.jump_age = 0
	a.airborne = true
	a.velocity.y = -game.jump
	sound.observe(1.0/60)
	sound.observe(1.0/60)
	check(count("jump")==initial+1,"jump plays once")
	a.velocity.y = 650
	sound.observe(1.0/60)
	initial = count("land")
	a.airborne = false
	a.velocity.y = 0
	sound.observe(1.0/60)
	check(count("land")==initial+1,"landing sound")
	initial = count("lock")
	a.remaining = 1
	sound.observe(1.0/60)
	sound.observe(1.0/60)
	check(count("lock")==initial+1,"lock edge sound once")
	a.remaining = 0
	initial = count("unlock")
	sound.observe(1.0/60)
	check(count("unlock")==initial+1,"unlock sound")
	initial = count("wave")
	a.wave_age = 0
	sound.observe(1.0/60)
	check(count("wave")==initial+1,"sacrifice sound")
	initial = count("hook")
	game.ropes[0] = {"pin":Vector2(400,300),"length":200.0,"original":200.0}
	sound.observe(1.0/60)
	check(count("hook")==initial+1,"grapple attach")
	initial = count("release")
	game.ropes[0] = {}
	sound.observe(1.0/60)
	check(count("release")==initial+1,"grapple detach")
	game.spring_timers.resize(1)
	game.spring_timers[0] = 0
	sound.observe(1.0/60)
	initial = count("spring")
	game.spring_timers[0] = 0.5
	sound.observe(1.0/60)
	sound.observe(1.0/60)
	check(count("spring")==initial+1,"spring sound once per activation")
	game.helper = 0
	initial = count("hand")
	sound.observe(1.0/60)
	check(count("hand")==initial+1,"hand interaction")
	game.helper = -1
	initial = count("checkpoint")
	game.checkpoint = Vector2(500,840)
	sound.observe(1.0/60)
	check(count("checkpoint")==initial+1,"shared checkpoint sound")
	initial = count("death")
	game.dying = true
	game.mode = game.Mode.FADE
	sound.observe(1.0/60)
	sound.observe(1.0/60)
	check(count("death")==initial+1,"shared death sound once")
	game.mode = game.Mode.PLAY
	sound.observe(1.0/60)
	game.dying = false
	initial = count("clear")
	game.mode = game.Mode.FADE
	sound.observe(1.0/60)
	check(count("clear")==initial+1,"level clear sound")
	game.mode = game.Mode.PLAY
	var prefs = game.prefs
	prefs.path = "res://.godot/audio_test.cfg"
	prefs.open()
	prefs.switch_page(2)
	check(prefs.pages.size()==3 and prefs.pages[2].visible,"separate audio settings page")
	prefs.audio_sliders.sfx.value = 0
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")),"SFX mute independent of music")
	prefs.cancel()
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")),"cancel restores volume")
	prefs.open()
	prefs.audio_sliders.music.value = 42
	prefs.audio_sliders.sfx.value = 55
	prefs.save()
	var cfg := ConfigFile.new()
	check(cfg.load(prefs.path)==OK and cfg.get_value("audio","music")==42 and cfg.get_value("audio","sfx")==55,"volume settings persisted locally")
	prefs.audio.music = 1
	prefs.load_local()
	check(prefs.audio.music==42,"volume settings restore on load")
	game.chapter = 5
	await frames(2)
	check(sound.track=="adventure","later chapters use adventure music")
	game.chapter = 6
	await frames(2)
	check(sound.track=="title","final chapter returns to love theme")
	# Reset to a map with collectibles, boards and movable objects.
	var demo = game.editor.SAMPLE.duplicate(true)
	demo.append({"kind":"gem","x":900,"y":700})
	demo.append({"kind":"collapse","x":700,"y":600,"w":120,"h":40,"fall_delay":0.5,"restore_delay":2.0})
	demo.append({"kind":"distance","x":900,"y":600,"w":120,"h":40,"distance":500})
	demo.append({"kind":"object","x":500,"y":780,"w":60,"h":60,"parts":[{"kind":"block","x":0,"y":0,"w":60,"h":60}]})
	game.start_custom(demo)
	sound.observe(1.0/60)
	initial = count("gem")
	game.collect(1)
	game.collect(1)
	check(count("gem")==initial+1,"collectible confirmed once")
	initial = count("collapse")
	game.collapsing[0].down = true
	sound.observe(1.0/60)
	check(count("collapse")==initial+1,"collapse sound")
	initial = count("board")
	game.distance_boards[0].active = true
	sound.observe(1.0/60)
	check(count("board")==initial+1,"distance board activation")
	initial = count("pickup")
	game.cargo.objects[0].holder = 0
	sound.observe(1.0/60)
	check(count("pickup")==initial+1,"object pickup sound")
	initial = count("throw")
	game.cargo.objects[0].holder = -1
	game.cargo.objects[0].body.velocity = Vector2(780,-200)
	sound.observe(1.0/60)
	check(count("throw")==initial+1,"object throw sound")
	var stable: Dictionary = sound.counts.duplicate()
	for i in 10: game.lan.simulate(1.0/60,0)
	check(sound.counts==stable,"input replay does not emit sounds")
	game.pause_game()
	prefs.open()
	prefs.switch_page(2)
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/audio_settings.png")
	prefs.cancel()
	var before: Dictionary = sound.counts.duplicate()
	sound.emit("wave",0)
	sound.emit("wave",0)
	check(count("wave")<=int(before.get("wave",0))+1,"cooldown prevents duplicate confirmation sound")
	AudioServer.remove_bus_effect(master,capture_index)
	sound.shutdown()
	await create_timer(0.2).timeout
	print("FAILURES ",failures)
	quit(failures)
