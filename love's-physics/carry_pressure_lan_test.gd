extends SceneTree
var game
var host := false
var failed := 0
func _initialize():
	set_meta("test_input",true)
	host = OS.get_cmdline_user_args().has("host")
	call_deferred("run")
func frames(n: int):
	for i in n: await physics_frame
func key(code: Key,pressed: bool):
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func tap(code: Key):
	key(code,true)
	await frames(2)
	key(code,false)
	await frames(2)
func wait_for(test: Callable,label: String):
	for i in 600:
		if test.call():
			print("PASS ",label)
			return
		await physics_frame
	failed += 1
	print("FAIL ",label)
	game.soundtrack.shutdown()
	quit(1)
func pickup():
	key(KEY_S,true)
	await frames(2)
	await tap(KEY_PERIOD)
	key(KEY_S,false)
	await wait_for(func(): return game.cargo.objects[0].holder==0,"guest pickup")
func run():
	create_timer(35).timeout.connect(func(): print("FAIL timeout");quit(1))
	change_scene_to_file("res://main.tscn")
	await frames(5)
	game = current_scene
	game.lan_port = 24623
	game.prefs.flags.select = true
	if host:
		game.lan.host()
		await wait_for(func(): return game.mode==game.Mode.SELECT,"joined")
		var map = game.editor.SAMPLE.duplicate(true)
		map[0].y = 1000
		map[0].h = 80
		map[1].x = 400
		map[1].y = 1000
		map[2].x = 1400
		map[2].y = 1000
		map[3].y = 1000
		map.append({"kind":"block","x":750,"y":746,"w":210,"h":120})
		map.append({"kind":"block","x":1040,"y":746,"w":210,"h":120})
		map.append({"kind":"object","x":480,"y":860,"w":120,"h":120,"gravity":true,"parts":[{"kind":"block","x":0,"y":0,"w":120,"h":120}]})
		game.start_custom(map)
		await wait_for(func(): return game.cargo.objects[0].holder==0,"host pickup")
		await frames(8)
		var a = game.actors[0]
		a.set_crouch(false)
		a.position = Vector2(1000,840)
		var item = game.cargo.objects[0]
		item.hold_height = a.height
		item.body.position = game.cargo.carry_position(item,a)
		item.carrier_position = a.position
		game.cargo.sync(item)
		await wait_for(func(): return item.holder==-1,"host sees hanging guest release")
		await wait_for(func(): return a.position.y>930,"released guest falls to proper floor")
		game.load_level(0)
		await wait_for(func(): return game.cargo.objects[0].holder==0,"second host pickup")
		await wait_for(func(): return game.cargo.objects[0].holder==-1 and game.cargo.objects[0].body.velocity.x>650,"host sees directionless throw")
		await wait_for(func(): return game.cargo.objects[0].body.position.x>540,"authoritative crate clears head")
		await wait_for(func(): return game.mode==game.Mode.LOBBY,"guest completed")
	else:
		game.lan.join("127.0.0.1")
		await wait_for(func(): return game.lan.last_frame>0,"first snapshot")
		await pickup()
		await wait_for(func(): return game.actors[0].position.x>950,"hanging pose synchronized")
		key(KEY_S,true)
		await frames(2)
		await tap(KEY_PERIOD)
		key(KEY_S,false)
		await wait_for(func(): return game.cargo.objects[0].holder==-1,"guest can release while hanging")
		await wait_for(func(): return game.lan.epoch==2 and game.lan.last_frame>0,"second round")
		await pickup()
		await tap(KEY_PERIOD)
		await wait_for(func(): return game.cargo.objects[0].holder==-1 and game.cargo.objects[0].body.velocity.x>650,"guest throws facing without direction")
		await wait_for(func(): return game.cargo.objects[0].body.position.x>540,"guest crate clears head")
		await frames(6)
		game.title()
		await frames(10)
	game.soundtrack.shutdown()
	OS.delay_msec(180)
	await process_frame
	print("FAILURES ",failed)
	quit(failed)
