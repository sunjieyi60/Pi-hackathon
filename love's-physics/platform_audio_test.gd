extends SceneTree
var game
var sound
var failures := 0
func _initialize():
	set_meta("test_input",true)
	call_deferred("run")
func check(ok: bool,label: String):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
func snap(dt := 1.0/60):
	sound.clock += dt
	sound.observe(dt)
func count(event: String) -> int:
	return sound.counts.get(event,0)
func steps() -> int:
	return count("step0")+count("step1")
func run():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	game = current_scene
	game.set_physics_process(false)
	sound = game.soundtrack
	sound.set_process(false)
	game.start_custom(game.editor.SAMPLE.duplicate(true))
	var a = game.actors[0]
	a.airborne = false
	a.remaining = 0
	a.velocity = Vector2.ZERO
	sound.reset_scene()
	var initial := steps()
	a.velocity.x = 450
	for i in 30: snap()
	check(steps()==initial,"no footsteps without actual displacement")
	for i in 3:
		a.position.x += 35
		snap(0.08)
	check(steps()==initial+1,"footsteps follow traveled distance")
	initial = steps()
	a.position.x += 500
	snap()
	check(steps()==initial,"teleport correction produces no footstep")
	game.data.land[0][6] = "wood"
	check(sound.surface(a)=="wood","wooden surface selects wood foley")
	game.data.land[0][6] = "snow"
	check(sound.surface(a)=="snow","frozen surface selects snow foley")
	a.supported = true
	check(sound.surface(a)=="cloth","teammate contact selects softer foley")
	a.supported = false
	game.data.land[0][6] = ""
	check(sound.surface(a)=="stone","plain blocks select neutral foley")
	var names := []
	for i in 3:
		sound.clock += 0.2
		sound.emit("jump",0)
		names.append(sound.recent.jump.file)
	check(names[0]!=names[1] and names[1]!=names[2] and names[0]!=names[2],"successive jumps vary their source takes")
	check(names.all(func(n): return n.begins_with("actions/jump")),"jumps use edited body foley")
	a.velocity = Vector2(0,1100)
	a.airborne = true
	snap(0.2)
	a.airborne = false
	a.velocity = Vector2.ZERO
	snap()
	var heavy_gain: float = sound.recent.land.gain
	check(sound.recent.land.file.begins_with("actions/heavy_stone"),"fast fall selects weighty landing")
	a.airborne = true
	a.velocity.y = 240
	snap(0.2)
	a.airborne = false
	a.velocity.y = 0
	snap()
	check(sound.recent.land.file.begins_with("actions/land_stone") and sound.recent.land.gain<heavy_gain,"small fall has softer, lighter landing")
	initial = count("land")
	a.airborne = true
	a.velocity.y = 40
	snap(0.2)
	a.airborne = false
	a.velocity.y = 0
	snap()
	check(count("land")==initial,"tiny contact flicker has no impact sound")
	sound.clock += 1
	for voice in sound.voices:
		voice.stream = sound.streams[sound.audio_path("confirmation_002")]
		voice.set_meta("priority",3)
		voice.set_meta("started",sound.clock)
		voice.play()
	initial = steps()
	sound.emit("step0",0)
	check(steps()==initial,"footsteps do not interrupt important feedback")
	var valid := true
	for family in sound.ActionSounds.VARIANTS:
		for path in sound.ActionSounds.VARIANTS[family]:
			var stream = sound.streams[sound.audio_path(path)]
			if stream==null or stream.get_length()>.3 or stream.get_length()<=0: valid = false
	check(valid,"all edited action clips are short and loadable")
	sound.shutdown()
	OS.delay_msec(180)
	await process_frame
	print("FAILURES ",failures)
	quit(failures)
