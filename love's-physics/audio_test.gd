extends SceneTree
var game
var failures := 0
func _initialize():
	set_meta("test_input",true)
	call_deferred("run")
func frames(n: int):
	for i in n: await physics_frame
func check(ok: bool,label: String):
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ",label)
func count(id: String) -> int: return int(game.audio.counts.get(id,0))
func run():
	create_timer(20).timeout.connect(func(): print("FAIL timeout");quit(1))
	change_scene_to_file("res://main.tscn")
	await frames(5)
	game = current_scene
	var audio = game.audio
	check(audio.CUES.size()==20 and audio.voices.size()==15,"20 cues and bounded voice pool")
	for bus in audio.DEFAULTS: check(AudioServer.get_bus_index(bus)>=0,"bus "+bus)
	check(AudioServer.get_bus_effect_count(0)>0 and AudioServer.get_bus_effect(0,0) is AudioEffectHardLimiter,"master has safety limiter")
	for voice in audio.voices: check(voice.bus in [&"SFX",&"UI"],"voice routed")
	for stream in audio.SAMPLES.values(): check(stream.get_length()>0,"local sample decodes")
	game.ui.add_button("音效检查",func(): pass,0)
	game.ui.buttons[-1].mouse_entered.emit()
	game.ui.buttons[-1].pressed.emit()
	check(count("ui_hover")==1 and count("ui_confirm")==1,"real UI signals emit hover and confirm")
	game.load_level(2)
	await frames(4)
	game.set_physics_process(false)
	var blue = game.actors[0]
	var pink = game.actors[1]
	var before := count("jump")
	blue.keys = blue.JUMP
	blue.walk(1.0/60,pink,game.speed,game.crouch_speed,game.gravity,game.jump,game.terminal)
	check(count("jump")==before+1,"real successful jump emits cue")
	blue.remaining = 0
	blue.keys = blue.LOCK
	blue.update_lock(1.0/60,6,9,true)
	check(count("lock_on")==1,"successful fixed stance sounds")
	blue.update_lock(1.0/60,6,9,true)
	check(count("lock_off")==1,"manual release sounds")
	blue.energy = 0
	blue.update_lock(1.0/60,6,9,true)
	check(count("lock_on")==1,"empty energy produces no successful lock cue")
	blue.position = Vector2(600,600)
	pink.position = Vector2(700,800)
	blue.remaining = 4
	blue.keys = 0
	pink.keys = pink.HOOK
	game.update_links(1.0/60)
	check(count("hook")==1,"actual rope attachment sounds")
	pink.keys = 0
	blue.keys = blue.REEL
	game.update_links(0.1)
	check(count("reel")==1,"actual shortening sounds")
	game.ropes[1].length = game.min_rope
	var reel_count := count("reel")
	await frames(20)
	game.update_links(0.1)
	check(count("reel")==reel_count,"holding shortest rope is silent")
	game.activate_rope(1)
	game.detach()
	game.store_rope(1)
	game.restore_rope_view()
	check(count("release")==1,"rope detachment sounds")
	blue.remaining = 0
	blue.wave_timer = 0
	blue.position = Vector2(200,600)
	pink.position = Vector2(1700,600)
	game.send_wave(0)
	check(count("wave")==0,"missed wave is silent")
	blue.wave_timer = 0
	pink.position = Vector2(400,600)
	game.send_wave(0)
	game.send_wave(0)
	check(count("wave")==1,"effective wave once, cooldown not another cue")
	game.load_chapter(2)
	game.collect(1)
	game.collect(1)
	check(count("gem")==1,"new gem cue only, snapshot repeat silent")
	game.transition(0,1)
	game.transition(0,1)
	check(count("death")==1,"shared failure sounds once")
	game.load_chapter(2)
	game.achievements.award("steady")
	game.achievements.award("steady")
	check(count("achievement")==1,"new achievement cue deduplicated")
	audio.reset_round()
	before = count("jump")
	for i in 100: audio.event("jump",0)
	check(count("jump")==before+1 and audio.voices.size()==15,"frame spam limited without node growth")
	game.mode = game.Mode.PAUSE
	audio._process(0)
	check(audio.voices[0].stream_paused,"pause freezes gameplay sound tails")
	audio.ui("ui_confirm")
	check(audio.voices.slice(12).any(func(v): return v.playing and not v.stream_paused),"UI remains audible while paused")
	game.prefs.path = "/tmp/physics-audio-test.cfg"
	game.prefs.open()
	game.prefs.switch_page(2)
	check(game.prefs.pages.size()==3 and game.prefs.audio_sliders.size()==4,"audio settings page has four controls")
	var master := AudioServer.get_bus_index("Master")
	game.prefs.preview_volume(0,"Master")
	check(AudioServer.is_bus_mute(master) and is_finite(AudioServer.get_bus_volume_db(master)),"zero master truly mutes with finite gain")
	game.prefs.cancel()
	check(not AudioServer.is_bus_mute(master),"cancel restores prior volume")
	game.prefs.open()
	game.prefs.preview_volume(0.43,"SFX")
	game.prefs.preview_volume(0,"UI")
	game.prefs.save()
	audio.volumes = audio.DEFAULTS.duplicate()
	game.prefs.load_local()
	check(is_equal_approx(audio.volumes.SFX,0.43) and AudioServer.is_bus_mute(AudioServer.get_bus_index("UI")),"volume and mute survive disk round trip")
	game.prefs.open()
	game.prefs.reset()
	check(game.prefs.audio_draft==audio.DEFAULTS,"restore defaults includes audio")
	game.prefs.cancel()
	game.title()
	check(not audio.voices.slice(0,12).any(func(v): return v.playing),"title stops leftover gameplay audio")
	game.free()
	game = null
	await frames(4)
	OS.delay_msec(80) # Let the Dummy mixer drain queued playback releases before process exit.
	print("Results: ",failures," failed")
	quit(1 if failures>0 else 0)
