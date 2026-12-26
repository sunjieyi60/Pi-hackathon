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

func mouse(point: Vector2,pressed: bool,which := MOUSE_BUTTON_LEFT):
	var event := InputEventMouseButton.new()
	event.button_index = which
	event.position = point
	event.pressed = pressed
	root.push_input(event,true)

func click(control):
	var pos = control.get_global_rect().get_center()
	mouse(pos,true)
	mouse(pos,false)
	await frames(3)

func draw_item(index,a,b):
	await click(ed.buttons[index])
	mouse(ed.BOARD.position+ed.pan+a*ed.zoom,true)
	mouse(ed.BOARD.position+ed.pan+b*ed.zoom,false)
	await frames(3)

func find_button(node,title):
	for c in node.get_children():
		if c is Button and c.text==title and c.is_visible_in_tree(): return c
		var found = find_button(c,title)
		if found: return found
	return null

func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await frames(4)
	game = current_scene
	ed = game.editor
	game.title()
	await test_rules()
	await test_editor()
	game.title()
	game.editor.browse()
	await frames(4)
	var archive_list: ItemList = ed.modal.find_children("*","ItemList",true,false)[0]
	archive_list.select(archive_list.item_count-11+3)
	archive_list.item_activated.emit(archive_list.item_count-11+3)
	await frames(42)
	await shot("relay")
	var relay: Dictionary = game.Relay.build()
	var doc := Maps.decode(Maps.encode(relay.items,relay.extent,"",0,relay.bg))
	check(not doc.has("error") and Maps.check(doc.items)=="","valid long map")
	for i in 2:
		await walk(i,900)
		Input.action_press(action(i,"jump"))
		await frames(1)
		Input.action_release(action(i,"jump"))
		await walk(i,1560 if i==0 else 1360)
	await shot("launch")
	for i in 2:
		await walk(i,1790)
		await jump(i)
		await walk(i,2710 if i==0 else 2530)
	check(game.checkpoint.x==2510,"boost jump and flag")
	await shot("lanes")
	await walk(0,3730)
	await walk(1,2810)
	await jump(1)
	await walk(1,3540)
	await walk(0,3770)
	await jump(0)
	await walk(0,5330)
	await walk(1,5010)
	await jump(1)
	await walk(1,5727)
	await walk(0,5450)
	await shot("pink_skill")
	await wave_climb(1,5760,555)
	await walk(0,6957)
	await walk(1,6680)
	await shot("blue_skill")
	await wave_climb(0,6990,270)
	await walk(1,9380)
	await walk(0,9120)
	await jump(0)
	await walk(0,9500)
	await frames(20)
	await shot("route")
	await walk(0,9530)
	Input.action_press("blue_jump")
	await frames(1)
	Input.action_release("blue_jump")
	await walk(0,9970)
	await jump(0)
	await walk(0,10340)
	await jump(0)
	await walk(0,11150)
	await walk(1,9470)
	await jump(1)
	await walk(1,9900)
	await jump(1)
	await walk(1,10320)
	await jump(1)
	await walk(1,11000)
	await shot("last")
	for i in 2:
		await walk(i,11200)
		await jump(i)
		await walk(i,11820 if i==0 else 11670)
	await frames(50)
	check(game.mode==game.Mode.EDITOR and ed.in_browser,"relay complete")
	print("FAILURES ",failed)
	quit(failed)

func test_rules():
	var heights := []
	for held in [1,7,18,30]:
		game.load_level(2)
		await frames(4)
		var a = game.actors[0]
		var top: float = a.position.y
		Input.action_press("blue_jump")
		for j in 50:
			if j==held: Input.action_release("blue_jump")
			await frames(1)
			top=minf(top,a.position.y)
		heights.append(810-top)
	print("HEIGHTS ",heights)
	check(heights[0]>58 and heights[0]<80 and heights[0]<heights[1] and heights[1]<heights[2] and abs(heights[2]-177.1)<1 and heights[2]==heights[3],"variable jump")
	game.play_relay()
	await frames(4)
	var blue = game.actors[0]
	var pink = game.actors[1]
	blue.position=Vector2(2460,840)
	await frames(2)
	check(game.checkpoint==Vector2.ZERO,"one player cannot save")
	blue.position=Vector2(3150,840)
	pink.position=Vector2(2510,840)
	await frames(4)
	check(game.checkpoint.x==2510 and game.mode==game.Mode.PLAY,"immune and save")
	pink.position=Vector2(2974,840)
	await frames(3)
	check(game.mode==game.Mode.PLAY,"forgiving NO boundary")
	pink.position=Vector2(2980,840)
	await frames(3)
	check(game.mode==game.Mode.FADE,"NO pink")
	await frames(55)
	check(game.actors[0].position.x==2550 and game.actors[1].position.x==2470,"team respawn")
	game.retry_now()
	await frames(4)
	check(game.checkpoint==Vector2.ZERO and game.actors[0].position.x==390,"restart clears flag")
	blue=game.actors[0]
	pink=game.actors[1]
	blue.position=Vector2(5300,840)
	pink.position=Vector2(5500,840)
	for key in ["blue_lock","blue_wave","pink_lock","pink_wave"]: Input.action_press(key)
	await frames(2)
	for key in ["blue_lock","blue_wave","pink_lock","pink_wave"]: Input.action_release(key)
	check(blue.remaining==0 and blue.wave_timer==0 and pink.remaining>0 and pink.wave_timer>0,"pink skill only")
	game.retry_now()
	await frames(3)
	blue=game.actors[0]
	pink=game.actors[1]
	blue.position=Vector2(6600,555)
	pink.position=Vector2(6800,555)
	for key in ["blue_lock","blue_wave","pink_lock","pink_wave"]: Input.action_press(key)
	await frames(2)
	for key in ["blue_lock","blue_wave","pink_lock","pink_wave"]: Input.action_release(key)
	check(pink.remaining==0 and pink.wave_timer==0 and blue.remaining>0 and blue.wave_timer>0,"blue skill only")
	game.retry_now()
	await frames(4)
	blue=game.actors[0]
	blue.position=Vector2(1780,840)
	await frames(2)
	var v1: float = blue.velocity.x
	await frames(4)
	check(v1>0 and blue.velocity.x>v1+100,"sustained right acceleration")
	blue.position=Vector2(1550,840)
	var v2: float = blue.velocity.x
	await frames(2)
	check(blue.velocity.x<v2,"exit stops acceleration")
	blue.position=Vector2(1780,840)
	var v3: float = blue.velocity.x
	await frames(2)
	check(blue.velocity.x>v3,"instant reentry")
	blue.position=Vector2(4100,840)
	await frames(2)
	check(game.mode==game.Mode.FADE,"NO blue")
	game.play_relay()
	await frames(3)
	var idle = game.actors[0]
	game.data.zones.append({"kind":"boost","x":300,"y":700,"w":160,"h":140})
	await frames(8)
	check(idle.velocity.x==0 and abs(idle.position.x-390)<0.1,"follow idle")
	for angle in [-1,0,90,180,270]:
		var items: Array = ed.SAMPLE.duplicate(true)
		var field := {"kind":"boost","x":20,"y":100,"w":1100,"h":740}
		if angle>=0: field.rotation = angle
		items.append(field)
		var doc := Maps.decode(Maps.encode(items))
		check(doc.items[-1]==field,"save direction "+str(angle))
		game.start_custom(doc.items)
		blue=game.actors[0]
		blue.position=Vector2(600,450)
		if angle==-1: Input.action_press("blue_left")
		await frames(8)
		if angle==-1: Input.action_release("blue_left")
		var n := Vector2.LEFT if angle==-1 else Maps.normal(field)
		check(blue.velocity.dot(n)>100,"boost axis "+str(angle))
		if angle==90:
			await frames(10)
			check(blue.velocity.x<=game.boost_limit and blue.velocity.x>850,"limit")
	game.title()

func test_editor():
	ed.enter()
	await frames(3)
	await click(ed.swatches[0])
	await shot("picker")
	ed.set_paint(0,"ffe7ee")
	await click(ed.buttons[1])
	await click(ed.colors[0])
	ed.set_paint(1,"ff648a")
	await draw_item(1,Vector2(600,400),Vector2(940,500))
	check(ed.items[-1].paint=="ff648a" and ed.items[-1].color==0,"blue only pink appearance")
	await click(ed.zone_tab)
	await draw_item(13,Vector2(120,640),Vector2(360,820))
	await click(ed.directions[1])
	await draw_item(13,Vector2(420,640),Vector2(560,820))
	await click(ed.directions[2])
	await draw_item(13,Vector2(640,640),Vector2(840,820))
	await shot("boost_tools")
	check(not ed.items[-3].has("rotation") and ed.items[-2].rotation==0 and ed.items[-1].rotation==90,"editor direction buttons")
	await draw_item(0,Vector2(700,700),Vector2(700,700))
	ed.turn()
	check(ed.items[-1].rotation==180,"rotate selected boost")
	await click(ed.directions[0])
	check(not ed.items[-1].has("rotation"),"restore follow")
	await click(ed.directions[2])
	await draw_item(14,Vector2(1020,620),Vector2(1260,840))
	await draw_item(18,Vector2(740,840),Vector2(740,840))
	await shot("zones")
	var doc := Maps.decode(Maps.encode(ed.items,ed.extent,"",0,ed.bg))
	check(doc.bg==ed.bg and doc.items==ed.items and Maps.check(doc.items)=="","zones and paint round trip")
	ed.play()
	await frames(3)
	game.actors[0].position=Vector2(680,270)
	game.actors[1].position=Vector2(820,270)
	await frames(55)
	check(abs(game.actors[0].position.y-400)<1 and abs(game.actors[1].position.y-840)<1,"paint independent collision")
	var blue = game.actors[0]
	blue.position=Vector2(800,840)
	check(not Maps.hit([860,840,-1,0],0,blue.hurtbox()) and Maps.hit([860,840,-1,0],0,game.Zones.body(blue)),"forgiving spike edge")
	ed.exit_editor()

func action(i,suffix):
	return ["blue_","pink_"][i]+suffix

func walk(i,x):
	var key = action(i,"right")
	Input.action_press(key)
	for j in 400:
		if game.actors[i].position.x>=x: break
		await frames(1)
	Input.action_release(key)
	if game.actors[i].position.x<x:
		print("BLOCKED ",x," ",game.actors[0].position,game.actors[1].position)
		quit(1)
	await frames(2)

func jump(i):
	Input.action_press(action(i,"jump"))
	release_jump(i)
	await frames(1)

func release_jump(i):
	await frames(18)
	Input.action_release(action(i,"jump"))

func wave_climb(source,x,y):
	var i: int = 1-source
	await frames(10)
	await jump(i)
	await walk(i,x-33)
	await frames(24)
	check(game.actors[i].supported,"head support")
	await shot("skill_"+str(source))
	Input.action_press(action(source,"wave"))
	await frames(1)
	Input.action_release(action(source,"wave"))
	await frames(1)
	check(game.actors[i].velocity.y < -1200,"assisted launch")
	await frames(15)
	await walk(i,x+40)
	await frames(70)
	Input.action_press(action(i,"left"))
	for j in 80:
		if game.actors[i].position.x<=x+44: break
		await frames(1)
	Input.action_release(action(i,"left"))
	await shot("lift_"+str(source))
	Input.action_press(action(i,"down"))
	await frames(12)
	await jump(1-i)
	await frames(55)
	Input.action_release(action(i,"down"))
	await frames(10)
	check(abs(game.actors[1-i].position.y-y)<1,"pull partner")

