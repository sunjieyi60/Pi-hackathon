extends SceneTree
var game
var host := false
var failed := 0
func _initialize():
	set_meta("test_input",true)
	host = OS.get_cmdline_user_args().has("host")
	call_deferred("run")
func key(code: Key,pressed: bool):
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func wait_for(test: Callable,label: String):
	for i in 420:
		if test.call():
			print("PASS ",label)
			return
		await physics_frame
	print("FAIL ",label)
	failed += 1
	quit(1)
func run():
	create_timer(25).timeout.connect(func(): print("FAIL timeout");quit(1))
	change_scene_to_file("res://main.tscn")
	for i in 5: await physics_frame
	game = current_scene
	game.lan_port = 24619
	game.prefs.flags.select = true
	game.album.path = ""
	if host:
		game.lan.host()
		await wait_for(func(): return game.mode==game.Mode.SELECT,"joined")
		var items = game.editor.SAMPLE.duplicate(true)
		items[1].x = 360
		items[2].x = 1200
		items.append({"kind":"object","x":450,"y":770,"w":60,"h":70,"gravity":true,"passable":false,"pickable":true,"parts":[{"kind":"block","x":0,"y":0,"w":60,"h":70},{"kind":"boost","x":0,"y":0,"w":60,"h":70,"rotation":37.5,"acceleration":1234.5,"targets":4}]})
		game.start_custom(items)
		await wait_for(func(): return game.cargo.objects[0].holder==0,"host confirms guest pickup")
		await wait_for(func(): return game.cargo.objects[0].holder==-1 and game.cargo.objects[0].body.velocity.x>100,"host confirms guest throw")
		await wait_for(func(): return game.mode==game.Mode.PAUSE,"guest pause")
		print("host final cargo ",game.cargo.packet())
		await wait_for(func(): return game.soundtrack.counts.get("pickup",0)==1 and game.soundtrack.counts.get("throw",0)==1,"host hears each carry action once")
		var file := FileAccess.open("res://.godot/cargo_lan.bin",FileAccess.WRITE)
		file.store_var(game.cargo.packet())
		file.close()
		await wait_for(func(): return game.mode==game.Mode.LOBBY,"guest done")
	else:
		game.lan.join("127.0.0.1")
		await wait_for(func(): return game.lan.last_frame>0 and game.cargo.objects.size()==1,"object transferred")
		await wait_for(func(): return game.data.zones[0].targets==4 and game.data.zones[0].rotation==37.5,"component BOOST transferred")
		for i in 8: await physics_frame
		key(KEY_S,true)
		key(KEY_PERIOD,true)
		for i in 3: await physics_frame
		key(KEY_PERIOD,false)
		key(KEY_S,false)
		await wait_for(func(): return game.cargo.objects[0].holder==0,"guest predicted pickup")
		for i in 20: await physics_frame
		key(KEY_D,true)
		key(KEY_PERIOD,true)
		for i in 3: await physics_frame
		key(KEY_PERIOD,false)
		key(KEY_D,false)
		await wait_for(func(): return game.cargo.objects[0].holder==-1,"guest throws")
		for i in 25: await physics_frame
		game.lan.request_pause(true)
		await wait_for(func(): return game.mode==game.Mode.PAUSE,"pause")
		for i in 20: await physics_frame
		var state = FileAccess.open("res://.godot/cargo_lan.bin",FileAccess.READ).get_var()
		var actual: Array = game.cargo.packet()
		await wait_for(func(): return actual[0][0].distance_to(state[0][0])<0.2 and actual[0][2]==state[0][2],"both peers converge")
		await wait_for(func(): return game.soundtrack.counts.get("pickup",0)==1 and game.soundtrack.counts.get("throw",0)==1,"guest hears each predicted action once")
		game.title()
		for i in 10: await physics_frame
	print("FAILURES ",failed)
	game.soundtrack.shutdown()
	OS.delay_msec(180)
	await process_frame
	quit(failed)
