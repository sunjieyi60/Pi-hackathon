extends SceneTree
var game
var host := false
var failed := 0
func _initialize():
	set_meta("test_input",true)
	host = OS.get_cmdline_user_args().has("host")
	call_deferred("run")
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
	create_timer(18).timeout.connect(func(): print("FAIL timeout");quit(1))
	change_scene_to_file("res://main.tscn")
	for i in 5: await physics_frame
	game = current_scene
	game.lan_port = 24615
	game.prefs.flags.select = true
	game.album.path = ""
	if host:
		game.lan.host()
		await wait_for(func(): return game.mode==game.Mode.SELECT,"joined")
		var items = game.editor.SAMPLE.duplicate(true)
		items.append({"kind":"rules","x":40,"y":500,"w":500,"h":340,"target":0,"rules":{"wave_force":200.0,"seconds":150.0}})
		items.append({"kind":"boost","x":800,"y":500,"w":100,"h":340,"rotation":37.5,"acceleration":1234.5})
		game.start_custom(items)
		await wait_for(func(): return game.actors[0].remaining>0,"remote lock")
		await wait_for(func(): return game.actors[0].duration==game.seconds*1.5,"host applies regional duration")
		await wait_for(func(): return game.mode==game.Mode.LOBBY,"guest completed")
	else:
		game.lan.join("127.0.0.1")
		await wait_for(func(): return game.lan.last_frame>0,"snapshot")
		await wait_for(func(): return game.data.zones.size()==2 and game.data.zones[0].rules.wave_force==200.0 and game.data.zones[1].rotation==37.5 and game.data.zones[1].acceleration==1234.5,"new zone fields transferred")
		await wait_for(func(): return game.actors[0].rule_scales.get("wave_force",0)==200.0 and game.actors[1].rule_scales.is_empty(),"guest applies role rules")
		await wait_for(func(): return game.rule_readouts[0].visible and game.rule_readouts[0].text.contains("200%") and not game.rule_readouts[1].visible,"guest colored HUD")
		var event := InputEventKey.new()
		event.physical_keycode = KEY_F
		event.keycode = KEY_F
		event.pressed = true
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await physics_frame
		event = event.duplicate()
		event.pressed = false
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await wait_for(func(): return game.actors[0].remaining>0 and game.actors[0].duration==game.seconds*1.5,"predicted and confirmed lock duration")
		for i in 15: await physics_frame
		game.title()
		for i in 10: await physics_frame
	print("FAILURES ",failed)
	quit(failed)
