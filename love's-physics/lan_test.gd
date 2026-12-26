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

func release_full_jump(code):
	await frames(18)
	key(code,false)

func tap(code):
	key(code,true)
	if code in [KEY_UP,KEY_W]:
		release_full_jump(code)
		await frames(2)
		return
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
	game.prefs.path = "res://.godot/lan_check_%s.cfg" % ("host" if host else "guest")
	game.prefs.flags.select = true
	game.album.path = ""
	game.album.cards = ConfigFile.new()
	game.ui.buttons[1].pressed.emit()
	if host:
		game.ui.buttons[0].pressed.emit()
		await expect(func(): return game.mode==game.Mode.SELECT,"joined")
		game.ui.buttons[8].pressed.emit()
		game.ui.buttons[4].pressed.emit()
		await expect(func(): return game.lan.epoch==1 and not game.lan.loading,"ready")
		await expect(func(): return game.actors[0].position.x>490,"guest motion")
		await expect(func(): return game.actors[0].remaining>0,"remote lock")
		await tap(KEY_F)
		await expect(func(): return game.mode==game.Mode.PAUSE,"guest pause")
		await frames(25)
		await expect(func(): return game.prefs.flags.circle and game.prefs.flags.springs,"host indicators unaffected")
		game.ui.buttons[0].pressed.emit()
		await expect(func(): return game.lan.epoch==2 and not game.lan.loading,"guest restart")
		await expect(func(): return game.actors[0].supported,"remote head contact")
		await tap(KEY_Q)
		await expect(func(): return game.level==6,"cross-level")
		await expect(func(): return not game.lan.loading,"sixth ready")
		await frames(25)
		for i in 10:
			game.pause_game()
			game.ui.buttons[1].pressed.emit()
			await expect(func(): return game.lan.epoch==4+i and not game.lan.loading,"repeat restart")
		await tap(KEY_7)
		await expect(func(): return game.level==7 and not game.lan.loading,"final ready")
		game.actors[1].position = game.data.goals[1]
		await expect(func(): return game.mode==game.Mode.CHOICE,"end question")
		await frames(8)
		await tap(KEY_D)
		await tap(KEY_S)
		await expect(func(): return game.mode==game.Mode.CARD and game.album.record.blue==7 and game.album.record.pink==5,"host choices")
		await frames(12)
		game.ui.buttons[0].pressed.emit()
		await expect(func(): return game.mode==game.Mode.SELECT,"rematch")
		var custom: Array = game.editor.SAMPLE.duplicate(true)
		custom.append({"kind":"spike","x":760,"y":840,"color":1})
		custom.append({"kind":"spring","x":960,"y":840,"color":-1,"power":1390})
		custom.append({"kind":"platform","x":2040,"y":760,"w":500,"h":60,"rotation":180})
		custom.append({"kind":"block","x":2700,"y":480,"w":100,"h":480})
		custom.append({"kind":"spring","x":2800,"y":680,"color":0,"power":977,"rotation":90,"fixed_power":true})
		custom.append({"kind":"spike","x":2700,"y":600,"color":-1,"rotation":270})
		custom.append({"kind":"checkpoint","x":525,"y":840})
		custom.append({"kind":"boost","rotation":270,"x":2700,"y":340,"w":220,"h":80})
		custom.append({"kind":"no_pink","x":1050,"y":140,"w":160,"h":220})
		custom.append({"kind":"block","x":1240,"y":200,"w":150,"h":120,"color":1,"paint":"444854"})
		custom.append({"kind":"rules","x":3000,"y":2000,"w":220,"h":200,"target":0,"rules":{"wave_force":250.0}})
		custom.append({"kind":"boost","x":3240,"y":2000,"w":220,"h":200,"rotation":37.5,"acceleration":1234.5})
		custom.append({"kind":"decor","skin":"sky_tree","x":120,"y":680,"w":80,"h":160})
		game.start_custom(custom,Vector2(5760,3240),"valley",false,1,"feebec")
		await expect(func(): return game.lan.epoch==16 and not game.lan.loading,"guest custom restart")
		await frames(10)
		game.actors[0].position = Vector2(510,840)
		game.actors[1].position = Vector2(590,840)
		await frames(4)
		game.actors[0].position = Vector2(450,840)
		game.actors[1].position = Vector2(525,840)
		await frames(8)
		game.actors[1].position = Vector2(760,840)
		await expect(func(): return game.lan.epoch==17 and not game.lan.loading,"host spike restart")
		await frames(10)
		game.actors[0].position = Vector2(600,150)
		game.actors[1].position = Vector2(600,470)
		await expect(func(): return game.actors[0].remaining>0,"guest anchor")
		await tap(KEY_PERIOD)
		await expect(func(): return game.swinger==1 and game.rope_length<game.original_rope-55,"remote reel")
		await expect(func(): return game.rope_length==game.original_rope and game.swinger==1,"remote restore")
		await tap(KEY_E)
		await expect(func(): return game.actors[0].remaining==0,"guest unlocked")
		for i in 2: game.actors[i].position = game.data.goal+Vector2(40-80*i,0)
		await expect(func(): return game.mode==game.Mode.EDITOR and game.editor.in_browser,"custom win")
		await frames(10)
		game.editor.cancel()
		game.ui.buttons[0].pressed.emit()
		await expect(func(): return game.mode==game.Mode.OPENING,"host starts comic after rematch")
		for panel in 7: await tap(KEY_SPACE)
		await expect(func(): return game.mode==game.Mode.PLAY,"host resumes after landing")
		await expect(func(): return game.mode==game.Mode.LOBBY and not game.lan.active(),"guest left")
		game.title()
		game.load_level(2)
		await tap(KEY_UP)
		await expect(func(): return game.actors[0].velocity.y<0,"local controls restored")
	else:
		game.ui.field.text = "127.0.0.1"
		game.ui.buttons[1].pressed.emit()
		await expect(func(): return game.level==5 and game.lan.last_frame>0,"level snapshot")
		key(KEY_D,true)
		await frames(14)
		key(KEY_D,false)
		await tap(KEY_F)
		await expect(func(): return game.actors[0].remaining>0 and game.actors[1].remaining>0,"both locked")
		await tap(KEY_ESCAPE)
		await expect(func(): return game.mode==game.Mode.PAUSE,"pause")
		game.prefs.open()
		game.prefs.toggle("circle")
		game.prefs.toggle("springs")
		game.prefs.save()
		await expect(func(): return not game.prefs.flags.circle and not game.prefs.flags.springs and game.prefs.flags.link,"guest local indicators")
		await expect(func(): return game.mode==game.Mode.PLAY,"resume")
		key(KEY_R,true)
		await frames(122)
		key(KEY_R,false)
		await expect(func(): return game.lan.epoch==2 and game.lan.last_frame>0,"fresh epoch")
		key(KEY_RIGHT,true)
		await tap(KEY_UP)
		await frames(46)
		key(KEY_RIGHT,false)
		await expect(func(): return game.actors[0].velocity.y < -850,"wave received")
		key(KEY_RIGHT,true)
		await expect(func(): return game.level==6 and game.lan.last_frame>0,"synced sixth")
		key(KEY_RIGHT,false)
		await expect(func(): return game.mode==game.Mode.CHOICE,"question")
		await frames(6)
		await tap(KEY_LEFT)
		await tap(KEY_DOWN)
		await expect(func(): return game.mode==game.Mode.CARD and game.album.record.blue==7 and game.album.record.pink==5,"guest choices")
		await expect(func(): return game.level==0 and game.lan.last_frame>0 and game.world_width==5760 and game.data.extent.y==3240 and game.data.springs[0][3]==1390 and game.data.spikes[0][2]==1,"received custom geometry")
		await expect(func(): return game.data.theme=="valley" and game.data.items[-1].skin=="sky_tree" and game.data.floating==1,"network scenery and support rules")
		await expect(func(): return game.data.land[1][4] and game.data.land[1][5]==180 and game.data.springs[1].slice(3)==[977,90,true,72,36] and game.data.spikes[1][3]==270,"network one-way and rotated devices")
		key(KEY_R,true)
		await frames(122)
		key(KEY_R,false)
		await expect(func(): return game.lan.epoch==17 and game.lan.last_frame>0,"custom synced restart")
		await expect(func(): return game.data.bg=="feebec" and game.data.land[-1][7]==1 and game.data.zones.size()==5 and game.data.zones[3].rules.wave_force==250.0 and game.data.zones[3].target==0 and game.data.zones[4].rotation==37.5 and game.data.zones[4].acceleration==1234.5 and game.data.zones[1].rotation==270 and game.checkpoint.x==525,"checkpoint zones paint")
		await expect(func(): return game.actors[0].position.y<230,"anchor setup")
		await tap(KEY_F)
		await expect(func(): return game.swinger==1,"host hook")
		var binding = game.prefs.hook(int(game.prefs.flags.net_blue))
		await expect(func(): return game.art.hook_prompt(0)=="按住 "+binding+" 收绳" and game.art.hook_prompt(1)==binding+" 松绳","network key preference")
		key(KEY_E,true)
		await expect(func(): return game.rope_length<game.original_rope-70,"guest sees reel")
		key(KEY_E,false)
		await expect(func(): return game.swinger==-1,"host detached")
		await tap(KEY_F)
		await expect(func(): return game.mode==game.Mode.LOBBY and game.lan.active(),"waiting after win")
		await expect(func(): return game.mode==game.Mode.OPENING,"guest starts comic after rematch")
		for panel in 7: await tap(KEY_SPACE)
		await expect(func(): return game.chapter==1 and game.lan.last_frame>0,"rejoined")
		game.title()
	await frames(10)
	print("FAILURES ",failed)
	quit(failed)
