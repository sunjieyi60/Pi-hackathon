extends SceneTree
var g
var failures := 0
var seen := {}
func _initialize():
	set_meta("test_input",true)
	call_deferred("run")
func check(value:bool,label:String):
	if not value: failures+=1
	print("PASS " if value else "FAIL ",label)
func frame(n:int):
	for i in n: await physics_frame
func shot(name_:String):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.resize(960,540,Image.INTERPOLATE_LANCZOS)
	image.save_png("res://.godot/show_"+name_+".png")
func tap(code:int):
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await frame(1)
func run():
	change_scene_to_file("res://main.tscn")
	await frame(4)
	g = current_scene
	check(not g.ui.panel.visible and not g.demo.menu,"enter gate")
	if DisplayServer.get_name()=="headless":
		for j in 2240:
			var actors: Array = g.actors
			if j%60==0 and OS.is_stdout_verbose(): print(g.demo.shot," ",g.demo.elapsed," ",actors[0].position," ",actors[1].position," ",g.swinger," ",g.helper," ",g.cargo.packet())
			if g.demo.shot==0 and actors[0].position.x>1000: seen.crossed=true
			if actors[1].on_head(actors[0]): seen.head=true
			if g.helper>=0: seen.lift=true
			if g.swinger>=0:
				if g.fixed_anchor==Vector2.ZERO: seen.partner=true
				else: seen.pin=true
			if g.spring_timers.max()>0: seen.spring=true
			for item in g.cargo.objects:
				if item.holder>=0: seen.pickup=true
				if item.holder==1: seen.caught=true
				if item.holder<0 and absf(item.body.velocity.x)>500: seen.throwing=true
			if actors[0].wave_age<0.2 and actors[1].momentum: seen.wave=true
			await frame(1)
		for key in ["head","lift","pin","partner","spring","pickup","throwing","wave","crossed","caught"]: check(seen.has(key),key)
		check(g.stats.key=="" and g.chapter==0 and not g.lan.active(),"inactive progress")
	else:
		await frame(147)
		await shot("splash")
		await frame(95)
		await shot("lift")
		g.demo.cut(g,1)
		await frame(162)
		await shot("rope")
	await tap(KEY_ENTER)
	await frame(28)
	check(g.ui.panel.visible and g.mode==g.Mode.TITLE,"open menu only")
	await shot("menu")
	await tap(KEY_DOWN)
	check(g.ui.selected==g.ui.buttons[1],"keyboard selection")
	await tap(KEY_UP)
	g.prefs.flags.select=true
	await tap(KEY_ENTER)
	await frame(5)
	check(g.mode==g.Mode.SELECT,"keyboard confirm")
	await shot("select")
	g.load_chapter(1)
	await frame(55)
	await shot("chapter")
	await frame(115)
	check(g.entrance==0,"chapter fades")
	g.data.gems[0] = g.actors[0].position+Vector2(270,-148)
	g.collect(1)
	await frame(23)
	await shot("gem")
	check(g.counter_time>0 and g.shine.has(0),"gem feedback")
	await frame(38)
	check(g.soundtrack.counts.get("gem_echo",0)==1,"gem arrival chime")
	g.pause_game()
	await frame(5)
	await shot("pause")
	g.prefs.open()
	await frame(5)
	await shot("settings")
	g.prefs.cancel()
	g.achievements.lifetime = 0
	for i in range(2,9):
		g.load_chapter(i)
		await frame(42)
		g.entrance=0
		g.retry_meter.queue_redraw()
		await shot("chapter"+str(i))
	g.soundtrack.shutdown()
	await process_frame
	OS.delay_msec(180)
	print("FAILURES ",failures)
	quit(int(failures>0))
