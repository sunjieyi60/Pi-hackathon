extends SceneTree
var game
var bad := 0
var shots := false

func _initialize():
	set_meta("test_input",true)
	call_deferred("run")

func frames(n):
	for i in n:
		await physics_frame

func key(code,pressed):
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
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


func check(ok,msg):
	if not ok:
		bad += 1
	print("PASS " if ok else "FAIL ",msg," ",game.level," ",game.mode," ",game.actors.map(func(a):return a.position))

func capture(tag):
	if shots:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://v4_"+tag+".png")

func click(i):
	var point = game.ui.buttons[i].get_global_rect().get_center()
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		root.push_input(event,true)
	await frames(3)

func retry_case():
	game.pause_game()
	game.ui.buttons[1].pressed.emit()
	await frames(2)

func hold(code,n):
	key(code,true)
	await frames(n)
	key(code,false)


func run():
	shots = DisplayServer.get_name() != "headless"
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await frames(5)
	game = current_scene
	check(game.mode==game.Mode.TITLE,"title")
	await tap(KEY_ENTER)
	game.prefs.flags.select = true
	await click(0)
	check(game.ui.buttons.size()==7,"select")
	await click(6)
	await play_old(1)
	check(game.mode==game.Mode.PLAY and game.actors[0].visible,"stand")
	key(KEY_RIGHT,true)
	key(KEY_A,true)
	await frames(42)
	check(game.actors[0].position.x<340 and game.actors[1].position.x>1580,"standing blocked")
	key(KEY_DOWN,true)
	key(KEY_S,true)
	await frames(43)
	key(KEY_DOWN,false)
	key(KEY_S,false)
	await frames(5)
	check(game.actors.all(func(a):return a.crouched),"still crouched")
	check(game.art.fades[0]>0.95 and game.art.fades[1]>0.95,"hint in")
	await capture("crawl")
	await frames(62)
	key(KEY_UP,true)
	release_full_jump(KEY_UP)
	await tap(KEY_W)
	await frames(29)
	check(game.art.fades[0]==0 and game.art.fades[1]==0,"hint out")
	await frames(13)
	key(KEY_RIGHT,false)
	key(KEY_A,false)
	check(game.mode==game.Mode.FADE,"meet")
	await frames(40)
	await play_old(2)
	check(game.level==2,"next")
	await test_head_timing()
	await tap(KEY_2)
	await frames(2)
	await tap(KEY_UP)
	await frames(22)
	var normal = 810-game.actors[0].position.y
	await retry_case()
	await hold(KEY_D,55)
	check(game.actors[1].position.x<547,"solid")
	await retry_case()
	await stack()
	await capture("stack")
	await tap(KEY_UP)
	await frames(12)
	var ratio = (810-game.actors[0].position.y)/normal
	print("height ratio ",ratio)
	check(abs(ratio-1.0/3)<0.03 and game.actors[1].position.y<690,"loaded jump")
	await retry_case()
	await stack()
	key(KEY_D,true)
	await tap(KEY_W)
	await frames(83)
	key(KEY_D,false)
	check(game.mode==game.Mode.FADE,"split goals")
	await frames(40)
	await play_old(3)
	check(game.level==3,"third")
	await tap(KEY_3)
	await stack()
	key(KEY_D,true)
	await tap(KEY_W)
	await frames(19)
	key(KEY_D,false)
	await frames(35)
	key(KEY_S,true)
	await hold(KEY_RIGHT,16)
	await frames(12)
	check(game.helper==-1,"ground too far")
	await capture("help")
	await tap(KEY_UP)
	await frames(15)
	check(game.helper==1,"grab")
	await capture("lift")
	await frames(42)
	key(KEY_S,false)
	check(game.actors[0].position.y<591,"lifted")
	key(KEY_D,true)
	key(KEY_RIGHT,true)
	await frames(74)
	key(KEY_D,false)
	key(KEY_RIGHT,false)
	check(game.mode==game.Mode.FADE,"common")
	await frames(45)
	await play_old(4)
	check(game.level==4,"fourth")
	await tap(KEY_4)
	await test_spring_timing()
	await hold(KEY_D,16)
	await frames(10)
	check(game.actors[1].position.y>950,"wrong spring")
	await retry_case()
	await hold(KEY_LEFT,44)
	await frames(42)
	check(game.actors[0].velocity.y<0,"blue spring")
	await hold(KEY_RIGHT,45)
	await frames(36)
	check(game.actors[0].position.y<396 and game.actors[0].position.x>1310,"return")
	await retry_case()
	await tap(KEY_F)
	await frames(135)
	await tap(KEY_F)
	await tap(KEY_ESCAPE)
	var energy = game.actors[1].energy
	await frames(15)
	check(game.actors[1].energy==energy,"pause")
	await click(0)
	await frames(40)
	var partial: float = game.actors[1].energy
	check(partial>energy and partial<game.seconds and absf(partial-energy-43.0/60*game.seconds/game.refill_seconds)<0.08,"partial refill")
	await tap(KEY_F)
	check(game.actors[1].remaining<=partial+0.02 and game.actors[1].remaining>partial-0.1,"reuse")
	await frames(ceili(partial*60)+15)
	check(game.actors[1].remaining==0 and game.actors[1].energy<1,"empty then recharge")
	await frames(ceili(game.refill_seconds*60)+10)
	check(game.actors[1].energy==game.seconds,"full recharge")
	await retry_case()
	await frames(3)
	key(KEY_A,true)
	await tap(KEY_W)
	await frames(29)
	key(KEY_A,false)
	await frames(42)
	check(game.actors[1].position.y<510,"middle spring")
	await tap(KEY_F)
	key(KEY_LEFT,true)
	await frames(27)
	await tap(KEY_UP)
	await frames(53)
	key(KEY_LEFT,false)
	check(game.actors[0].supported,"bridge")
	await capture("bridge")
	key(KEY_LEFT,true)
	await tap(KEY_UP)
	await frames(52)
	key(KEY_LEFT,false)
	await frames(6)
	check(game.actors[0].position.y<396 and game.actors[0].position.x<610,"left bank")
	key(KEY_DOWN,true)
	key(KEY_A,true)
	await tap(KEY_F)
	await frames(39)
	key(KEY_A,false)
	await frames(29)
	await capture("spring")
	await frames(17)
	check(game.helper==0,"spring catch")
	await frames(45)
	key(KEY_DOWN,false)
	check(game.actors[1].position.y<396,"rescued")
	key(KEY_A,true)
	key(KEY_LEFT,true)
	await frames(40)
	key(KEY_A,false)
	key(KEY_LEFT,false)
	check(game.mode==game.Mode.FADE,"fourth finish")
	await frames(45)
	await play_old(5)
	check(game.level==5,"fifth")
	await new_lessons()
	await test_reel()
	print("FAILURES ",bad)
	game.soundtrack.shutdown()
	OS.delay_msec(180)
	await process_frame
	quit(bad)

func stack():
	await hold(KEY_RIGHT,44 if game.level==2 else 40)
	key(KEY_D,true)
	await frames(37 if game.level==2 else 34)
	await tap(KEY_W)
	await frames(45)
	key(KEY_D,false)
	await frames(5)
	check(game.actors[1].supported,"head")

func test_head_timing():
	# Arrange a descending rider about five ticks above an ascending partner.
	for i in [0,1]:
		await tap(KEY_2)
		var rider = game.actors[i]
		var base = game.actors[1-i]
		base.position = Vector2(650,650)
		base.velocity.y = -210
		rider.position = Vector2(650,522)
		rider.velocity.y = 300
		await frames(1)
		await tap(KEY_UP if i==0 else KEY_W)
		await frames(7)
		check(rider.velocity.y < -600,"early head jump "+str(i))
		await frames(4)
		check(rider.head_window==0 and rider.jump_request==0,"one jump per tap")
	await tap(KEY_2)
	var rider = game.actors[1]
	var base = game.actors[0]
	base.position = Vector2(650,650)
	base.velocity.y = -210
	rider.position = Vector2(705,522)
	rider.velocity.y = 300
	await frames(7)
	check(rider.supported,"contact near apex")
	await hold(KEY_D,4)
	check(not rider.supported and rider.head_window>0,"left moving head")
	await tap(KEY_W)
	check(rider.velocity.y < -700,"late head jump")
	await tap(KEY_2)
	rider = game.actors[1]
	rider.position = Vector2(610,566)
	await frames(1)
	await tap(KEY_W)
	await frames(26)
	check(rider.supported and rider.velocity.y==0,"too early expires")


func test_spring_timing():
	var pink = game.actors[1]
	pink.position = Vector2(1023,840) # 36 px pad half-width + 32 px body half-width - 6 px inset
	await frames(3)
	check(game.spring_timers[0]==0,"outside smaller pad")
	pink.position = Vector2(960,840)
	await frames(3)
	check(game.spring_timers[0]>0.4 and game.spring_timers[1]==0,"independent cooldown")
	await tap(KEY_ESCAPE)
	var left = game.spring_timers[0]
	await frames(12)
	check(game.spring_timers[0]==left,"paused spring")
	await tap(KEY_ESCAPE)
	pink.position = Vector2(960,840)
	pink.velocity = Vector2.ZERO
	await frames(10)
	check(pink.is_on_floor() and game.spring_timers[0]>0,"no immediate bounce")
	await frames(19)
	check(pink.velocity.y<0 and game.spring_timers[0]>0.3,"bounce after cooldown")
	await retry_case()
	check(game.spring_timers==[0.0,0.0,0.0],"restart clears cooldown")

func new_lessons():
	await test_skills()
	await tap(KEY_5)
	await frames(5)
	key(KEY_RIGHT,true)
	await tap(KEY_UP)
	await frames(46)
	key(KEY_RIGHT,false)
	await frames(6)
	check(game.actors[0].supported,"wave setup")
	await tap(KEY_Q)
	await frames(9)
	await capture("wave")
	await hold(KEY_RIGHT,90)
	check(game.mode==game.Mode.FADE,"wave finish")
	await frames(43)
	await play_old(6)
	check(game.level==6,"sixth")
	await tap(KEY_6)
	game.actors[0].position = Vector2(1590,755)
	game.actors[1].position = Vector2(1670,755)
	await frames(5)
	check(not game.goal_ready and game.mode==game.Mode.PLAY,"locked goal")
	await retry_case()
	await hold(KEY_D,25)
	await tap(KEY_F)
	key(KEY_S,true)
	await hold(KEY_LEFT,35)
	await tap(KEY_UP)
	await frames(26)
	check(game.holder==1,"catch")
	await capture("catch")
	await tap(KEY_SLASH)
	await frames(6)
	check(game.actors[0].remaining>0 and game.holder==1,"lock while held")
	await capture("dual")
	await frames(23)
	key(KEY_S,false)
	check(game.mode==game.Mode.PLAY and game.goal_ready,"sixth unlocked")
	await tap(KEY_SLASH)
	await hold(KEY_RIGHT,87)
	check(game.at_goal(0) and game.mode==game.Mode.PLAY,"one at goal")
	await capture("lit")
	await tap(KEY_F)
	await hold(KEY_D,86)
	check(game.mode==game.Mode.FADE,"hand finish")
	await frames(45)
	await play_old(7)
	check(game.level==7,"seventh")
	await tap(KEY_7)
	await tap(KEY_SLASH)
	await hold(KEY_D,18)
	await frames(20)
	check(game.can_hook(1),"hook prompt")
	await capture("hook")
	key(KEY_D,true)
	await frames(16)
	await tap(KEY_E)
	check(game.swinger==1,"hook")
	var longest := 0.0
	for i in 31:
		await frames(1)
		longest = maxf(longest,game.actors[1].position.distance_to(game.actors[0].position))
	check(longest<=game.rope_length+0.5,"rope length")
	await capture("swing")
	var v: Vector2 = game.actors[1].velocity
	await tap(KEY_E)
	check(game.swinger==-1 and v.y<0 and game.actors[1].velocity.distance_to(v)<100,"release momentum")
	for tick in 100:
		if game.mode==game.Mode.FADE:
			break
		await frames(1)
	key(KEY_D,false)
	check(game.mode==game.Mode.FADE,"rope finish")
	await frames(50)
	check(game.mode==game.Mode.EDITOR and game.editor.in_browser,"last archive returns to browser")
	game.title()

func play_old(n:int):
	check(game.editor.in_browser and game.editor.visible,"custom archive visible")
	var list: ItemList = game.editor.modal.find_children("*","ItemList",true,false)[0]
	var index := list.item_count-8+n
	list.select(index)
	list.item_activated.emit(index)
	await frames(4)

func test_skills():
	await tap(KEY_5)
	await tap(KEY_COMMA)
	check(game.actors[1].velocity.x>0,"blue wave")
	var far: float = game.actors[1].velocity.x
	await frames(4)
	await tap(KEY_COMMA)
	check(game.actors[0].wave_age>0.04,"wave cooldown")
	await frames(30)
	await tap(KEY_COMMA)
	check(game.actors[0].wave_age<0.04,"wave ready")
	await retry_case()
	game.actors[0].position.x = 680
	await tap(KEY_COMMA)
	check(game.actors[1].velocity.x>far+500,"wave falloff")
	check(game.actors[0].velocity.x<0,"wave recoil")
	await retry_case()
	game.actors[0].position=Vector2(685,620)
	game.actors[1].position=Vector2(785,620)
	game.send_wave(0)
	check((game.actors[0].velocity+game.actors[1].velocity*game.recoil_ratio).length()<0.01,"air recoil ratio")
	await retry_case()
	await tap(KEY_SLASH)
	await tap(KEY_COMMA)
	check(game.actors[0].velocity==Vector2.ZERO and game.actors[1].velocity.x>0,"anchored no recoil")
	await retry_case()
	game.actors[0].position.x=200
	await tap(KEY_COMMA)
	check(game.actors[0].velocity==Vector2.ZERO,"miss no recoil")
	await retry_case()
	await tap(KEY_F)
	await tap(KEY_COMMA)
	check(game.actors[0].velocity==Vector2.ZERO,"immune no recoil")
	await tap(KEY_6)
	await tap(KEY_F)
	key(KEY_S,true)
	await frames(3)
	check(game.actors[1].arm==Vector2.ZERO,"solid ledge blocks hand")
	key(KEY_S,false)
	await tap(KEY_5)
	await tap(KEY_F)
	await tap(KEY_PERIOD)
	check(game.swinger==0,"reverse hook")
	game.actors[1].energy=0.02
	await frames(4)
	check(game.swinger==-1,"anchor expires")
	await tap(KEY_7)
	await tap(KEY_SLASH)
	await tap(KEY_E)
	check(game.swinger==-1,"out of range")
	await hold(KEY_D,34)
	await tap(KEY_E)
	await frames(6)
	await tap(KEY_SLASH)
	check(game.swinger==-1,"anchor release")
	await retry_case()
	await tap(KEY_SLASH)
	await hold(KEY_D,15)
	await tap(KEY_W)
	await frames(7)
	await tap(KEY_E)
	check(game.swinger==1,"hook above ground")
	await frames(50)
	check(game.actors[1].is_on_floor() and game.swinger==-1,"ground release")

func test_reel():
	for anchor in 2:
		game.load_level(5)
		var high = game.actors[anchor]
		var low = game.actors[1-anchor]
		high.position = Vector2(600,150)
		low.position = Vector2(600,470)
		await tap(KEY_SLASH if anchor==0 else KEY_F)
		var locked_at: Vector2 = high.position
		var anchor_key := KEY_PERIOD if anchor==0 else KEY_E
		var swing_key := KEY_E if anchor==0 else KEY_PERIOD
		var labels := ["[ . ]","E"]
		check(game.art.hook_prompt(1-anchor)==labels[1-anchor]+" 钩锁","local hook label")
		await tap(anchor_key)
		check(game.swinger==-1,"anchor cannot hook teammate remotely")
		await tap(swing_key)
		check(game.art.hook_prompt(anchor)=="按住 "+labels[anchor]+" 收绳" and game.art.hook_prompt(1-anchor)==labels[1-anchor]+" 松绳","local rope labels")
		var length: float = game.original_rope
		check(game.swinger==1-anchor and length>300,"rope start")
		key(anchor_key,true)
		await frames(32)
		check(game.swinger==1-anchor and game.rope_length<length-60 and low.position.y<420 and high.position==locked_at,"reel both colors")
		await frames(42)
		check(absf(game.rope_length-game.min_rope)<0.1,"minimum length")
		key(anchor_key,false)
		await frames(20)
		check(game.swinger==1-anchor and game.rope_length>game.min_rope and game.rope_length<length,"gradual restore")
		await frames(50)
		check(is_equal_approx(game.rope_length,length),"original length")
		await tap(swing_key)
		check(game.swinger==-1 and game.original_rope==0,"tap release")
