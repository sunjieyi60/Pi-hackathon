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
	for g in [[2,2680,710,1100],[2,4970,790,870],[5,6100,660,740],[3,4790,760,1160],[8,3140,780,1140]]:
		await crossing(g)
	for g in [[1,1570,1380,0],[1,4040,1160,1],[1,6140,920,0],[2,980,1380,0],[2,3930,1100,1],[3,3770,1380,0],[5,1260,1380,0],[5,3700,1100,1],[5,5520,1030,0],[6,3710,1380,1],[6,5840,1095,0],[7,3050,1380,0],[7,5630,1150,0],[8,900,1380,0],[8,4740,1140,1],[8,6390,850,0]]:
		await wall(g)
	for g in [[4,910,1380],[4,3420,1100],[7,1140,1380],[7,3860,1150],[8,1450,1140]]:
		for i in 2: await lanes(g,i)
	await pad_climb(1,2640,1380,2760,1100)
	await pad_climb(0,5150,1100,5260,805)
	game.load_chapter(6)
	var a = game.actors[0]
	a.position = Vector2(1730,1380)
	await frames(3)
	await walk(0,1920)
	await leap(0,2650)
	check(a.position.x>=2440 and a.position.y<=1381,"boost "+str(a.position))
	for n in range(1,9):
		game.load_chapter(n)
		for j in game.data.gems.size(): await heart(n,j)
	game.chime.stop()
	await frames(80)
	print("FAILURES ",failed)
	quit(failed)

func walk(i,x):
	var a = game.actors[i]
	var sign_x := 1 if a.position.x<x else -1
	var key = ["blue_","pink_"][i]+("right" if sign_x>0 else "left")
	Input.action_press(key)
	for j in 90:
		if (x-a.position.x)*sign_x<=3 or game.mode!=game.Mode.PLAY: break
		await frames(1)
	Input.action_release(key)
	await frames(2)

func tap(key):
	Input.action_press(key)
	await frames(2)
	Input.action_release(key)
	await frames(1)

func leap(i,x,delay:=0):
	var key = ["blue_jump","pink_jump"][i]
	Input.action_press(key)
	await frames(delay)
	await walk(i,x)
	Input.action_release(key)
	await frames(25)

func crossing(g):
	var x = g[1]
	var w = g[2]
	var y = g[3]
	var swinging = g[0] in [3,8]
	game.load_chapter(g[0])
	var a = game.actors[0]
	var b = game.actors[1]
	a.position = Vector2(x+14,y)
	b.position = Vector2(x+w/2,y+320)
	await frames(46 if swinging else 34)
	await tap("pink_lock")
	await shot("basin"+str(x))
	if swinging:
		Input.action_press("blue_jump")
		Input.action_press("blue_right")
		await tap("blue_hook")
		check(game.swinger==0 and game.fixed_anchor==Vector2.ZERO,"partner hook")
		await frames(17)
		Input.action_release("blue_jump")
		Input.action_press("hook")
		await frames(25)
		await tap("blue_hook")
		Input.action_release("hook")
		await frames(10)
		Input.action_release("blue_right")
		await frames(12)
	else:
		await leap(0,x+w/2+43)
		check(a.on_head(b),"frozen step "+str(g)+" "+str(a.position)+" "+str(b.position))
		await leap(0,x+w+60)
	check(a.position.x>x+w-25 and a.position.y<y+1,"cross "+str(g)+" "+str(a.position))
	if game.mode!=game.Mode.PLAY: return
	for k in 60:
		if a.is_on_floor() and not a.momentum: break
		await frames(1)
	await walk(0,x+w+38)
	Input.action_press("blue_down")
	await tap("pink_lock")
	await frames(16)
	await walk(1,x+w-52)
	await frames(84)
	Input.action_release("blue_down")
	check(b.position.x>x+w and b.position.y<=y+1,"recovery "+str(g)+" "+str(a.position)+" "+str(b.position))

func wall(g):
	game.load_chapter(g[0])
	var x = g[1]
	var y = g[2]
	var i = g[3]
	var a = game.actors[i]
	var b = game.actors[1-i]
	var top = y
	for p in game.data.land:
		if p[0]==x: top=p[2]
	a.position=Vector2(x-34,y)
	b.position=Vector2(x-127,y)
	await frames(4)
	await leap(1-i,x-34,7)
	await frames(15)
	if y-top>260:
		await tap(["blue_wave","pink_wave"][i])
		await frames(15)
		await walk(1-i,x+42)
		await frames(68)
	else:
		await leap(1-i,x+42,15)
		await frames(14)
	if b.position.x>x+50: await walk(1-i,x+46)
	var key = ["blue_down","pink_down"][1-i]
	Input.action_press(key)
	await frames(6)
	await full_jump(i)
	await frames(40)
	Input.action_release(key)
	check(a.position.x>x and b.position.x>x and absf(a.position.y-top)<1,"wall "+str(g)+" "+str(a.position)+" "+str(b.position))

func full_jump(i):
	var key = ["blue_jump","pink_jump"][i]
	Input.action_press(key)
	await frames(21)
	Input.action_release(key)

func lanes(g,i):
	game.load_chapter(g[0])
	var x=g[1]
	var a=game.actors[i]
	a.position=Vector2(x-23,g[2])
	await frames(4)
	await leap(i,x+363)
	await leap(i,x+850)
	await leap(i,x+1140)
	check(a.position.x>=x+1090 and absf(a.position.y-g[2])<1,"lanes "+str(g)+" "+str(i)+" "+str(a.position))

func heart(n,j):
	game.load_chapter(n)
	var p = game.data.gems[j]
	var y = 2000
	for land in game.data.land:
		if land[0]<=p.x and land[1]>=p.x and land[2]>p.y: y=minf(y,land[2])
	game.actors[0].position = Vector2(p.x,y)
	game.actors[1].position = Vector2(p.x-91,y)
	await frames(4)
	await leap(1,p.x,7)
	await frames(18)
	await full_jump(1)
	check(game.crystals==(1<<j),"heart "+str(n)+" "+str(j))
	if n==1: await shot("crystal")

func pad_climb(i,pad,y,edge,top):
	game.load_chapter(4)
	var a=game.actors[i]
	var b=game.actors[1-i]
	a.position=Vector2(pad,y)
	b.position=Vector2(pad-120,y)
	await frames(22)
	await walk(i,edge+39)
	await frames(55)
	await walk(1-i,edge-36)
	var key=["blue_down","pink_down"][i]
	Input.action_press(key)
	await frames(5)
	await full_jump(1-i)
	await frames(45)
	Input.action_release(key)
	check(absf(a.position.y-top)<1 and absf(b.position.y-top)<1,"team spring "+str(i)+" "+str(a.position)+" "+str(b.position))
