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
	await tap(KEY_ENTER)
	game.prefs.path = "res://.godot/lan_check_%s.cfg" % ("host" if host else "guest")
	game.prefs.flags.select = true
	game.ui.buttons[1].pressed.emit()
	if host:
		game.ui.buttons[0].pressed.emit()
		await expect(func(): return game.mode==game.Mode.SELECT,"joined")
	else:
		game.ui.field.text = "127.0.0.1"
		game.ui.buttons[1].pressed.emit()
	var keys := ["1","3","2","4","5","6","7","8"]
	var source_cfg := ConfigFile.new()
	source_cfg.load("user://campaign.cfg")
	if host: game.story_changes = source_cfg
	else: game.story_changes = ConfigFile.new()
	for i in keys.size():
		var n := int(keys[i])
		if host: game.load_chapter(n)
		await expect(func(): return game.chapter==(n if n<=6 else 0) and game.lan.epoch==i+1 and not game.lan.loading,"real edited chapter "+str(n))
		var original = game.Campaign.build(n)
		var expected_doc = game.Maps.decode(source_cfg.get_value("maps",keys[i])) if source_cfg.has_section_key("maps",keys[i]) else {"items":original.items,"extent":original.extent,"theme":original.theme,"floating":original.floating,"bg":original.bg}
		var expected_source = game.Maps.encode(expected_doc.items,expected_doc.extent,expected_doc.theme,expected_doc.floating,expected_doc.bg)
		expected_doc = game.Maps.decode(expected_source)
		expected_source = game.Maps.encode(expected_doc.items,expected_doc.extent,expected_doc.theme,expected_doc.floating,expected_doc.bg)
		var actual_source = game.Maps.encode(game.custom.items,game.custom.extent,game.custom.theme,game.custom.floating,game.custom.bg)
		var actual_doc = game.Maps.decode(actual_source)
		actual_source = game.Maps.encode(actual_doc.items,actual_doc.extent,actual_doc.theme,actual_doc.floating,actual_doc.bg)
		if expected_source!=actual_source:
			print("FAIL map differs")
			quit(1)
		print("PASS full map matches ",n)
		await frames(35)
		if host:
			game.lan.return_to_maps()
			game.select_level()
		else: await expect(func(): return game.mode==game.Mode.LOBBY,"waiting")
		await frames(20)
	await frames(10)
	game.title()
	game.soundtrack.shutdown()
	await process_frame
	OS.delay_msec(180)
	print("FAILURES ",failed)
	quit(failed)
