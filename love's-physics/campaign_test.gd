extends SceneTree
const Maps = preload("res://map_format.gd")
var game
var ed
var failed := 0

func _initialize():
	set_meta("test_input",true)
	call_deferred("run")

func frames(n):
	for i in n: await physics_frame

func check(ok,label):
	if not ok: failed += 1
	print("PASS " if ok else "FAIL ",label)

func shot(tag):
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/"+tag+".png")

func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await frames(5)
	game = current_scene
	game.prefs.path = "res://.godot/campaign_check.cfg"
	check(not game.prefs.flags.select,"default locked")
	game.select_level()
	check(game.chapter==1 and game.mode==game.Mode.PLAY,"first chapter starts directly")
	game.title()
	game.prefs.flags.select = true
	game.select_level()
	await frames(4)
	await shot("chapters")
	check(game.ui.buttons.size()==10,"chapter picker")
	game.ui.buttons[8].pressed.emit()
	check(game.ui.buttons.size()==10,"legacy picker")
	game.title()
	for n in range(1,9):
		game.load_chapter(n)
		await frames(34)
		await shot("chapter"+str(n))
		var data: Dictionary = game.data
		var flags = data.zones.filter(func(z): return z.kind=="checkpoint")
		check(data.extent==Vector2(7000,2000) and data.gems.size() in [1,2,3] and flags.size()==2,"size and extras "+str(n))
		var valid := Maps.check(data.items)
		check(valid=="","map "+str(n)+" "+valid)
		var p := Vector2(flags[0].x,flags[0].y)
		game.actors[0].position = p
		await frames(3)
		check(game.checkpoint==Vector2.ZERO,"single")
		game.actors[0].position = p+Vector2(-130,0)
		game.actors[1].position = p
		await frames(3)
		check(game.checkpoint==p,"both")
		for j in data.gems.size():
			game.actors[0].position = data.gems[j]+Vector2(0,42)
			game.actors[0].velocity = Vector2.ZERO
			await frames(2)
			check(game.crystals==(2<<j)-1 and game.counter_time>0,"reward")
		game.actors[0].position.y=2110
		await frames(45)
		check(game.crystals>0 and game.actors[1].position.distance_to(p)<55,"respawn")
		game.pause_game()
		await frames(2)
		if n==1: await shot("heart_pause")
		game.retry_now()
		check(game.crystals==0 and game.checkpoint==Vector2.ZERO,"retry")
		for i in 2: game.actors[i].position = data.goal+Vector2(40-80*i,0)
		await frames(48)
		if n==8:
			check(game.mode==game.Mode.RESULT,"whole-round settlement")
			game.settlement.proceed()
		check((n<8 and game.chapter==n+1) or (n==8 and game.mode==game.Mode.CHOICE),"finish "+str(n))
	check(game.prefs.cleared and game.prefs.flags.select,"unlock")
	game.prefs.flags.select=false
	game.prefs.load_local()
	check(game.prefs.flags.select,"persistent")
	game.title()
	for gap in [[3,1120,560,1380],[3,2630,640,1380],[3,5860,680,1160],[4,5650,620,805],[5,2550,610,1100],[6,6140,610,810],[7,5960,660,865],[8,5370,670,850]]:
		await swing_test(gap)
	print("FAILURES ",failed)
	quit(failed)

func swing_test(gap):
	var x = gap[1]
	var y = gap[3]
	game.load_chapter(gap[0])
	var a = game.actors[0]
	a.position=Vector2(x-15,y)
	game.actors[1].position=Vector2(x-170,y)
	await frames(4)
	Input.action_press("blue_right")
	Input.action_press("blue_jump")
	Input.action_press("blue_hook")
	await frames(2)
	Input.action_release("blue_hook")
	check(game.swinger==0,"attach "+str(gap))
	for k in 85:
		if k==18: Input.action_release("blue_jump")
		if k==35: Input.action_press("blue_hook")
		if k==36: Input.action_release("blue_hook")
		if k%10==0 and x==1120: print(k," ",a.position," ",a.velocity)
		if a.position.x>x+gap[2]+46 or a.position.y>y+240: break
		await frames(1)
	Input.action_release("blue_hook")
	Input.action_release("blue_right")
	Input.action_release("blue_jump")
	await frames(16)
	check(a.position.x>=x+gap[2]-30 and a.position.y<=y+1,"swing "+str(gap)+" "+str(a.position))
