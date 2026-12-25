extends SceneTree
# Run in two independent Godot processes with -- host and -- guest.
var game
var host := false
var timer := 0
var failed := 0

func _initialize():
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
	for i in 840:
		if condition.call():
			print("PASS ",label)
			return
		await physics_frame
	print("FAIL ",label," state ",game.mode," round ",game.lan.epoch)
	failed += 1
	quit(1)
	await physics_frame

func run():
	create_timer(70).timeout.connect(func(): print("FAIL timeout");quit(1))
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await frames(5)
	game = current_scene
	game.album.path = ""
	game.album.cards = ConfigFile.new()
	game.ui.buttons[1].pressed.emit()
	if host:
		game.ui.buttons[0].pressed.emit()
		await expect(func(): return game.mode==game.Mode.SELECT,"joined")
		game.ui.buttons[4].pressed.emit()
		await expect(func(): return game.lan.epoch==1 and not game.lan.loading,"ready")
		await expect(func(): return game.actors[0].position.x>490,"guest motion")
		await expect(func(): return game.actors[0].remaining>0,"remote lock")
		await tap(KEY_F)
		await expect(func(): return game.mode==game.Mode.PAUSE,"guest pause")
		await frames(10)
		game.ui.buttons[0].pressed.emit()
		await expect(func(): return game.lan.epoch==2 and not game.lan.loading,"guest restart")
		await expect(func(): return game.actors[0].supported,"remote head contact")
		await tap(KEY_Q)
		await expect(func(): return game.level==6,"cross-level")
		await expect(func(): return not game.lan.loading,"sixth ready")
		await frames(25)
		for i in 10:
			await tap(KEY_R)
			await expect(func(): return game.lan.epoch==4+i and not game.lan.loading,"repeat restart")
		await tap(KEY_7)
		await expect(func(): return game.level==7 and not game.lan.loading,"final ready")
		game.swung = true
		game.actors[0].position = game.data.goals[0]
		game.actors[1].position = game.data.goals[1]
		await expect(func(): return game.level==8 and not game.lan.loading,"night chapter")
		await frames(12)
		game.load_level(12)
		await expect(func(): return not game.lan.loading,"lighthouse ready")
		game.journey.switches = 2
		game.actors[0].position = Vector2(1640,700)
		game.actors[1].position = Vector2(1740,700)
		await expect(func(): return game.mode==game.Mode.CHOICE,"end question")
		await frames(8)
		await tap(KEY_D)
		await tap(KEY_S)
		await expect(func(): return game.mode==game.Mode.CARD and game.album.record.blue==12 and game.album.record.pink==5,"host choices")
		await frames(12)
		game.ui.buttons[0].pressed.emit()
		await expect(func(): return game.mode==game.Mode.SELECT,"rematch")
		game.ui.buttons[10].pressed.emit()
		await expect(func(): return game.level==11 and game.journey.view==1,"guest tab")
		await tap(KEY_S)
		await expect(func(): return game.journey.switches==2,"host lever")
		await expect(func(): return game.mode==game.Mode.LOBBY and not game.lan.active(),"guest left")
		game.title()
		game.load_level(2)
		await tap(KEY_UP)
		await expect(func(): return game.actors[0].velocity.y<0,"local controls restored")
	else:
		game.ui.field.text = "127.0.0.1"
		game.ui.buttons[1].pressed.emit()
		await expect(func(): return game.level==5 and game.lan.last_frame>0,"level snapshot")
		key(KEY_RIGHT,true)
		await tap(KEY_SLASH)
		await frames(9)
		key(KEY_RIGHT,false)
		await expect(func(): return game.actors[0].position.x==425 and game.actors[0].remaining==0,"legacy guest controls ignored")
		await expect(func(): return game.lan.key_label(0,"←→↑↓/,.")=="ADWSFQE","guest prompts")
		key(KEY_D,true)
		await frames(14)
		key(KEY_D,false)
		await tap(KEY_F)
		await expect(func(): return game.actors[0].remaining>0 and game.actors[1].remaining>0,"both locked")
		await tap(KEY_ESCAPE)
		await expect(func(): return game.mode==game.Mode.PAUSE,"pause")
		await expect(func(): return game.mode==game.Mode.PLAY,"resume")
		await tap(KEY_R)
		await expect(func(): return game.lan.epoch==2 and game.lan.last_frame>0,"fresh epoch")
		key(KEY_D,true)
		await tap(KEY_W)
		await frames(46)
		key(KEY_D,false)
		await expect(func(): return game.actors[0].velocity.y < -850,"wave received")
		key(KEY_D,true)
		await expect(func(): return game.level==6 and game.lan.last_frame>0,"synced sixth")
		key(KEY_D,false)
		await expect(func(): return game.level==7 and game.goal_ready and game.mode==game.Mode.FADE and game.destination==8,"bridge and reveal")
		await expect(func(): return game.level==12 and game.fade>3.7,"shared ending")
		await expect(func(): return game.mode==game.Mode.CHOICE,"question")
		await frames(6)
		await tap(KEY_A)
		await tap(KEY_S)
		await expect(func(): return game.mode==game.Mode.CARD and game.album.record.blue==12 and game.album.record.pink==5,"guest choices")
		await expect(func(): return game.level==11 and game.lan.last_frame>0,"rejoined")
		await expect(func(): return game.album.unlocked(7) and game.album.unlocked(5),"received qualities")
		await tap(KEY_TAB)
		await expect(func(): return game.journey.view==1 and game.journey.switches==2,"shared switch")
		game.title()
	await frames(10)
	print("FAILURES ",failed)
	quit(failed)
