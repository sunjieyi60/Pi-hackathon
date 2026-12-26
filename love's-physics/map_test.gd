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
	await tap_key(KEY_ENTER)
	ed = game.editor
	ed.directory = "res://.godot/test_maps"
	DirAccess.make_dir_recursive_absolute(ed.directory)
	await click(find_button(game.ui,"地图编辑器"))
	check(ed.visible and game.mode==game.Mode.EDITOR,"open editor")
	await draw_item(1,Vector2(600,480),Vector2(1040,560))
	check(ed.items.size()==5 and ed.items[-1].w==440,"drag block")
	await draw_item(0,Vector2(700,500),Vector2(740,500))
	check(ed.items[-1].x==640,"move block")
	ed.undo()
	check(ed.items[-1].x==600,"undo")
	ed.redo()
	check(ed.items[-1].x==640,"redo")
	await draw_item(0,Vector2(1075,555),Vector2(1140,580))
	check(ed.items[-1].w==500 and ed.items[-1].h==100,"corner resize")
	ed.undo()
	await draw_item(9,Vector2(880,520),Vector2(880,520))
	check(ed.items.size()==4,"erase")
	ed.undo()
	await click(ed.buttons[7])
	await click(ed.colors[0])
	await draw_item(7,Vector2(540,830),Vector2(540,830))
	await click(ed.colors[1])
	await draw_item(8,Vector2(1160,830),Vector2(1160,830))
	await click(ed.colors[2])
	await draw_item(8,Vector2(1160,820),Vector2(1160,820))
	check(ed.items[-1].color==-1 and ed.items.size()==7,"recolor")
	ed.undo()
	await draw_item(7,Vector2(860,470),Vector2(860,470))
	check(ed.items.size()==8 and ed.items[-1].color==-1 and ed.items[-1].y==480,"pad snapping")
	check(ed.validate_map(),"valid common")
	await shot("editor")
	var base: Array = ed.items.duplicate(true)
	ed.field.text = "校验地图"
	ed.file_name = ed.field.text
	await click(find_button(ed,"保存"))
	var file := "res://.godot/test_maps/校验地图.json"
	check(FileAccess.file_exists(file),"disk save")
	ed.new_map()
	await click(find_button(ed,"打开"))
	var list = ed.modal.find_children("*","ItemList",true,false)[0]
	list.select(0)
	await click(find_button(ed.modal,"打开"))
	check(ed.items==base,"disk read")
	await draw_item(5,Vector2(1360,840),Vector2(1360,840))
	check(not ed.validate_map(),"missing split")
	await draw_item(6,Vector2(1680,840),Vector2(1680,840))
	check(ed.validate_map(),"valid split")
	var bad: Array = ed.items.duplicate(true)
	bad.append(base[3])
	check(Maps.check(bad)!="","mixed goals")
	bad = base.duplicate(true)
	bad[2].x = 160
	check(Maps.check(bad)!="","overlap")
	bad = base.duplicate(true)
	bad[2].y = 680
	check(Maps.check(bad)!="","floating")
	bad = base.duplicate(true)
	bad[0].skin = "grass_01"
	check(Maps.decode(Maps.encode(bad)).items[0].skin=="grass_01","skin id")
	bad[0].skin = "../script"
	check(Maps.decode(Maps.encode(bad)).has("error"),"invalid skin")
	check(Maps.decode("{}").has("error"),"invalid file")
	check(Maps.hit([100,100,-1],1,Rect2(68,16,64,84)) and not Maps.hit([100,100,0],1,Rect2(68,16,64,84)),"neutral and colored damage")
	await click(find_button(ed,"试玩"))
	await frames(40)
	check(game.level==0 and game.actors.size()==2 and game.data.has("goals"),"split preview")
	await shot("playing")
	game.pause_game()
	await click(find_button(game.ui,"返回编辑器"))
	check(ed.visible and ed.items.size()==9,"pause to edit")
	await click(find_button(ed,"试玩"))
	await frames(5)
	game.actors[1].position = Vector2(540,840)
	await frames(4)
	check(game.actors[1].velocity.y==0,"wrong spring color")
	game.actors[1].position = Vector2(860,480)
	await frames(4)
	check(game.actors[1].velocity.y < -900,"neutral spring")
	game.actors[0].position = Vector2(540,840)
	await frames(4)
	check(game.actors[0].velocity.y < -900,"blue spring")
	game.actors[1].position = Vector2(1160,840)
	game.actors[1].velocity = Vector2.ZERO
	await frames(4)
	check(game.mode==game.Mode.FADE,"spike death")
	await frames(ceili((game.fade_seconds+0.55)*Engine.physics_ticks_per_second)+5)
	check(game.level==0 and game.actors[1].position.x==320,"spike restart")
	game.actors[1].position = game.data.goals[0]
	game.actors[0].position = game.data.goals[1]
	await frames(4)
	check(game.mode==game.Mode.PLAY,"swapped goals")
	for i in 2: game.actors[i].position = game.data.goals[i]
	await frames(42)
	check(ed.visible and ed.items.size()==9 and game.chapter==0,"preview return")
	ed.exit_editor()
	game.prefs.flags.select = true
	await click(game.ui.buttons[0])
	await click(game.ui.buttons[-1])
	list = ed.modal.find_children("*","ItemList",true,false)[0]
	list.select(0)
	await frames(3)
	await shot("browser")
	await click(find_button(ed.modal,"开始游戏"))
	await frames(8)
	check(game.data.has("goal") and game.level==0 and not ed.testing,"load saved map")
	for i in 2: game.actors[i].position = game.data.goal+Vector2(40-80*i,0)
	await frames(43)
	check(ed.in_browser and ed.visible,"common win")
	ed.cancel()
	game.title()
	ed.enter()
	ed.new_map()
	await draw_item(1,Vector2(0,840),Vector2(1920,1080))
	await draw_item(2,Vector2(160,840),Vector2(160,840))
	await draw_item(3,Vector2(320,840),Vector2(320,840))
	await draw_item(4,Vector2(1680,840),Vector2(1680,840))
	check(ed.validate_map(),"from scratch")
	await click(find_button(ed,"试玩"))
	await frames(3)
	Input.action_press("blue_right")
	Input.action_press("pink_right")
	await frames(214)
	Input.action_release("blue_right")
	Input.action_release("pink_right")
	await frames(45)
	check(ed.visible and game.mode==game.Mode.EDITOR,"playthrough by movement")
	await test_large_map()
	await test_guides()
	await test_properties()
	await test_preferences()
	await test_retry()
	game.soundtrack.shutdown()
	await process_frame
	OS.delay_msec(180)
	print("FAILURES ",failed)
	quit(failed)

func motion(pt: Vector2):
	var e := InputEventMouseMotion.new()
	e.position = pt
	root.push_input(e,true)

func shortcut(code):
	var e := InputEventKey.new()
	e.keycode = code
	e.ctrl_pressed = true
	e.pressed = true
	root.push_input(e,true)
	e.pressed = false
	root.push_input(e,true)
	await frames(2)

func test_large_map():
	await click(find_button(ed,"地图尺寸"))
	var dim = ed.modal.find_children("*","LineEdit",true,false)
	dim[0].text = "5760"
	dim[1].text = "3240"
	await click(find_button(ed.modal,"应用并适配"))
	check(ed.extent==Vector2(5760,3240) and is_equal_approx(ed.zoom,0.2),"map resize")
	ed.undo()
	check(ed.extent==Maps.DEFAULT_SIZE,"undo map resize")
	ed.redo()
	var origin: Vector2 = ed.BOARD.position+ed.pan
	var mid := origin+0.8*Vector2(400,300)
	mouse(mid,true,MOUSE_BUTTON_WHEEL_UP)
	mouse(mid,false,MOUSE_BUTTON_WHEEL_UP)
	check(ed.zoom>0.2 and ((mid-ed.BOARD.position-ed.pan)/ed.zoom).distance_to(Vector2(1600,1200))<0.01,"wheel around pointer")
	var start: Vector2 = ed.pan
	mouse(mid,true,MOUSE_BUTTON_MIDDLE)
	motion(mid+Vector2(80,60))
	mouse(mid+Vector2(80,60),false,MOUSE_BUTTON_MIDDLE)
	check(ed.pan.distance_to(start+Vector2(80,60))<0.01,"middle pan")
	ed.fit_map()
	await click(ed.buttons[0])
	mouse(origin+0.8*Vector2(20,160),true)
	mouse(origin+0.8*Vector2(110,205),false)
	await frames(3)
	check(ed.selected.size()==2,"select both spawns")
	mouse(origin+0.8*Vector2(40,200),true)
	mouse(origin+0.8*Vector2(90,200),false)
	check(ed.items[1].x==360 and ed.items[2].x==520,"group move")
	ed.undo()
	check(ed.items[1].x==160 and ed.items[2].x==320,"group undo")
	mouse(origin+0.8*Vector2(0,130),true)
	mouse(origin+0.8*Vector2(500,300),false)
	await shortcut(KEY_C)
	motion(origin+0.8*Vector2(1160,630))
	await shortcut(KEY_V)
	check(ed.items.size()==5 and ed.selected.size()==1 and ed.items[-1].x>3000,"paste across screens without duplicating markers")
	check(not ed.set_extent(Maps.DEFAULT_SIZE),"prevent cropping")
	await shot("wide")
	await shortcut(KEY_Z)
	check(ed.items.size()==4,"undo paste")
	ed.redo()
	var pad := {"kind":"spring","x":480,"y":840,"color":-1,"power":1390,"skin":"pad_neutral"}
	ed.commit(ed.items+[pad])
	ed.selected = [0,5]
	await shortcut(KEY_C)
	motion(origin+0.8*Vector2(720,360))
	await shortcut(KEY_V)
	check(ed.selected.size()==2 and ed.items[-1].skin=="pad_neutral" and ed.items[-1].x-ed.items[-2].x==480,"group paste with properties")
	ed.undo()
	ed.undo()
	var doc := Maps.decode(Maps.encode(ed.items,ed.extent))
	check(doc.extent==ed.extent and doc.items==ed.items,"large map roundtrip")
	ed.field.text = "校验地图"
	ed.file_name = ed.field.text
	await click(find_button(ed,"保存"))
	ed.new_map()
	await click(find_button(ed,"打开"))
	ed.modal.find_children("*","ItemList",true,false)[0].select(0)
	await click(find_button(ed.modal,"打开"))
	check(ed.extent==doc.extent and ed.items==doc.items,"large file reopened")
	check(Maps.decode('{"version":1,"items":[]}').extent==Maps.DEFAULT_SIZE,"v1 fallback")
	check(Maps.decode('{"version":2,"width":9999999,"height":400,"items":[]}').has("error"),"size limit")
	ed.play()
	await frames(5)
	for i in 2:
		game.actors[i].position = Vector2(4600+160*i,ed.items[-1].y)
	await frames(6)
	check(game.world_width==5760 and game.camera.position.y>1700 and game.camera.position.x>3900 and game.mode==game.Mode.PLAY,"wide camera and floor")
	game.actors[0].position = Vector2(160,840)
	await frames(2)
	check(game.camera.zoom.x<0.5,"fit distant pair")
	game.actors[0].position.y = 3400
	await frames(2)
	check(game.mode==game.Mode.FADE,"fall beyond custom height")

func tap_key(code):
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await frames(1)
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await frames(2)

func test_guides():
	ed.enter()
	ed.restore(ed.SAMPLE.duplicate(true),"")
	await draw_item(10,Vector2(60,720),Vector2(460,760))
	check(ed.items[-1].kind=="platform","one way editor")
	await draw_item(1,Vector2(520,240),Vector2(600,680))
	var count: int = ed.items.size()
	for j in 3:
		await draw_item(1,Vector2(520,240),Vector2(600,680))
	check(ed.items.size()==count,"no repeated brick")
	var old := JSON.stringify({"version":2,"width":1920,"height":1080,"items":[ed.items[-1],ed.items[-1]]})
	check(Maps.decode(old).items.size()==1,"v2 repeated blocks consolidated")
	var conflict: Array = ed.items.duplicate(true)
	conflict.append(ed.items[-1].duplicate())
	check(not ed.commit(conflict) and ed.items.size()==count,"duplicate paste rejected")
	await click(ed.buttons[7])
	await click(ed.rotate_button)
	ed.strength.text = "977"
	ed.strength.text_changed.emit("977")
	await draw_item(7,Vector2(614,400),Vector2(614,400))
	check(ed.items[-1].rotation==90 and ed.items[-1].power==977 and ed.items[-1].x==600,"wall snap custom speed")
	await draw_item(8,Vector2(610,600),Vector2(610,600))
	check(ed.validate_map(),"rotated mounts")
	var doc := Maps.decode(Maps.encode(ed.items))
	check(doc.items==ed.items,"rotation round trip")
	ed.select_tool(0)
	await frames(2)
	await shot("devices")
	ed.play()
	await frames(42)
	await tap_key(KEY_TAB)
	check(game.show_keys and game.tips.visible,"tab expand")
	var original: Vector2 = game.actors[0].position
	game.actors[0].position = Vector2(110,440)
	await frames(10)
	check(game.tips.overlap(0) and game.tips.opacity[0]<0.5 and game.tips.opacity[1]>0.8,"tips fade without moving")
	game.actors[0].position = original
	await shot("keys")
	await tap_key(KEY_TAB)
	check(not game.show_keys and not game.tips.visible,"tab collapse")
	Input.action_press("blue_jump")
	await frames(25)
	Input.action_release("blue_jump")
	check(game.actors[0].position.y<710,"jump through")
	await frames(45)
	check(absf(game.actors[0].position.y-720)<1 and game.actors[0].is_on_floor(),"land on one way")
	game.actors[0].position = Vector2(632,440)
	await frames(3)
	check(game.actors[0].velocity.x>800,"wall launch")
	game.actors[0].position = Vector2(642,640)
	game.actors[0].velocity = Vector2.ZERO
	await frames(2)
	check(game.mode==game.Mode.FADE,"wall spike death")
	for deg in [0,90,180,270]:
		var n: Vector2 = Maps.NORMALS[int(deg/90.0)]
		var pos := Vector2(900,450)
		var face_center := pos-n*40
		var b := {"kind":"block","x":int(face_center.x)-40,"y":int(face_center.y)-40,"w":80,"h":80}
		var spring := {"kind":"spring","x":900,"y":450,"color":-1,"power":888,"rotation":deg}
		var level: Array = ed.SAMPLE.duplicate(true)
		level.append(b)
		level.append(spring)
		check(Maps.check(level)=="","mount %d"%deg)
		game.start_custom(level)
		var blue = game.actors[0]
		blue.position = pos+Vector2(0,42)+n*(32 if n.x!=0 else 42)
		await frames(3)
		check(blue.velocity.dot(n)>710,"impulse %d"%deg)
		if deg==0:
			var peak: float = blue.position.y
			for i in 32:
				await frames(1)
				peak = minf(peak,blue.position.y)
			check(absf(450-peak-game.launch_distance(888))<1,"discrete apex")
		var body := Rect2(pos+n*25-Vector2(8,8),Vector2(16,16))
		check(Maps.hit([900,450,0,deg],0,body) and not Maps.hit([900,450,0,deg],1,body),"spike face %d"%deg)
	var all_on_platform: Array = ed.SAMPLE.duplicate(true)
	all_on_platform[0].kind = "platform"
	all_on_platform.append({"kind":"spring","x":600,"y":840,"color":-1,"power":1122})
	all_on_platform.append({"kind":"spike","x":880,"y":840,"color":0})
	check(Maps.check(all_on_platform)=="","platform supports markers")
	game.start_custom(all_on_platform,Vector2(1920,1080))
	await frames(45)
	check(game.actors[0].is_on_floor() and game.actors[1].is_on_floor(),"spawn on platform")
	game.actors[0].position.x = 600
	await frames(3)
	check(game.actors[0].velocity.y< -950,"platform spring")
	game.load_level(3)
	game.actors[1].position = Vector2(1100,590)
	game.actors[0].position = Vector2(1000,810)
	await frames(48)
	check(game.actors[1].offer< -0.8 and game.helper<0 and game.actors[1].arm==Vector2.ZERO,"passive gesture only")
	Input.action_press("pink_down")
	await frames(15)
	check(game.actors[1].dot_hint.distance_to(Vector2(1060,590+game.reach_height))<1,"ledge threshold")
	await shot("reach")
	Input.action_release("pink_down")
	game.load_level(7)
	await tap_key(KEY_SLASH)
	await frames(40)
	var high = game.actors[0]
	var low = game.actors[1]
	low.position = high.position+Vector2(-300,-90)
	check(not game.can_hook(1),"cannot hook above")
	await tap_key(KEY_E)
	check(game.swinger==-1,"blocked input above")
	low.position = high.position+Vector2(-300,130)
	low.velocity = Vector2.ZERO
	await frames(3)
	check(game.can_hook(1),"can hook below")
	await shot("hookrange")
	await tap_key(KEY_E)
	low.position = high.position+Vector2(-300,-80)
	low.velocity = Vector2.ZERO
	await frames(3)
	check(game.swinger==1,"connected rope may cross above")
	game.load_level(1)
	game.actors[0].position.x = 40
	game.actors[1].position.x = 1880
	await frames(40)
	await shot("border")

func test_properties():
	ed.enter()
	var content: Array = ed.SAMPLE.duplicate(true)
	content.append({"kind":"block","x":400,"y":200,"w":100,"h":520})
	content.append({"kind":"spring","x":500,"y":420,"rotation":90,"power":1210,"fixed_power":true,"color":0})
	content.append({"kind":"platform","x":860,"y":380,"w":60,"h":340})
	ed.restore(content,"selection")
	await draw_item(0,Vector2(520,420),Vector2(520,420))
	check(ed.properties.visible and ed.strength.text=="1210" and ed.angle==90 and ed.tint==0,"inspect spring")
	await click(ed.colors[1])
	check(ed.selected==[5] and ed.tool==0 and ed.items[5].color==1,"edit selected tint")
	ed.strength.grab_focus()
	ed.strength.text = "1425"
	ed.strength.text_changed.emit("1425")
	await tap_key(KEY_ENTER)
	check(ed.items[5].power==1425 and ed.items[5].fixed_power,"edit selected speed")
	await click(ed.rotate_button)
	check(ed.items[5].rotation==180 and ed.selected==[5],"edit selected direction")
	ed.undo()
	check(ed.items[5].rotation==90 and ed.items[5].power==1425,"undo property")
	await draw_item(0,Vector2(880,460),Vector2(880,460))
	await click(ed.rotate_button)
	check(ed.tool==0 and ed.items[6].rotation==90,"rotate platform")
	ed.coordinates[0].text = "900"
	await click(find_button(ed,"应用位置"))
	check(ed.items[6].x==900 and ed.items[6].w==60,"edit coordinates")
	var loaded := Maps.decode(Maps.encode(ed.items))
	check(loaded.items[6].rotation==90,"platform round trip")
	await click(ed.rotate_button)
	await click(ed.rotate_button)
	await draw_item(0,Vector2(520,420),Vector2(520,420))
	await shot("inspector")
	var points: PackedVector2Array = ed.paths.trace(Vector2(500,420),90,1425,game)
	check(points.size()>3 and points[-1].y>420 and absf(points[-1].x-836)<0.5,"arc hits oriented barrier")
	game.start_custom(ed.items,ed.extent)
	ed.hide()
	var a = game.actors[1]
	a.position = Vector2(532,462)
	await frames(18)
	check(absf(a.position.x-868)<1,"real arc stops at barrier")
	check(absf(a.position.x-32-points[-1].x)<1,"preview matches wall contact")
	var path = ed.paths
	path.prepare([[600,1100,360,40,false,0]],ed.extent,game)
	var vertical = path.trace(Vector2(820,720),0,1450,game)
	check(is_equal_approx(vertical[-1].y,484.0),"ceiling limits trajectory")
	path.prepare([[600,1100,360,40,true,0]],ed.extent,game)
	check(path.trace(Vector2(820,720),0,1450,game)[-1].y<360,"trajectory passes one way")
	for deg in [0,90,180,270]:
		var world: Array = ed.SAMPLE.duplicate(true)
		world.append({"kind":"platform","x":820,"y":360,"w":160,"h":160,"rotation":deg})
		game.start_custom(world)
		var body = game.actors[0]
		var n: Vector2 = Maps.NORMALS[int(deg/90.0)]
		var face := Vector2(900,440)+n*80
		var half := Vector2(32,42)
		body.position = face+n*(half.dot(n.abs())+15)+Vector2(0,42)
		await frames(1)
		var stop = body.move_and_collide(-n*50)
		check(stop!=null,"solid face %d"%deg)
		body.position = face-n*(half.dot(n.abs())+15)+Vector2(0,42)
		var pass_through = body.move_and_collide(n*130)
		check(pass_through==null,"pass face %d"%deg)
	check(game.wall_dot(980,360,1)==Vector2.ZERO,"no dot on empty side")
	game.data.land = [[200,400,350,40,false,0]]
	check(game.wall_dot(400,350,1)==Vector2(400,389),"dot clamped to short wall")

func test_preferences():
	game.title()
	var prefs = game.prefs
	prefs.path = "res://.godot/test_preferences.cfg"
	await click(find_button(game.ui,"设置"))
	check(prefs.visible,"open settings")
	await click(prefs.buttons["pink_left"])
	await tap_key(KEY_D)
	check(prefs.draft.pink_left==KEY_D and prefs.draft.pink_right==KEY_A,"binding conflict swaps")
	await click(find_button(prefs,"恢复默认"))
	await click(prefs.buttons["blue_hook"])
	await tap_key(KEY_K)
	await click(prefs.buttons["pink_jump"])
	await tap_key(KEY_T)
	await click(prefs.buttons["show_keys"])
	await tap_key(KEY_H)
	await click(prefs.tabs[1])
	check(prefs.pages[1].visible and not prefs.pages[0].visible,"settings pages")
	for id in ["springs","link","circle"]: await click(prefs.buttons[id])
	await shot("prefs")
	await click(find_button(prefs,"保存设置"))
	check(not prefs.visible and not prefs.flags.circle and not prefs.flags.link and not prefs.flags.springs,"save independent guides")
	prefs.keys = {}
	prefs.load_local()
	check(prefs.keys.blue_hook==KEY_K and prefs.keys.show_keys==KEY_H and not prefs.flags.springs,"load local options")
	game.load_level(5)
	await frames(4)
	await tap_key(KEY_H)
	check(game.tips.visible and game.art.binding(game.art.LESSONS[2][0]).contains("T"),"rebound guide and lesson")
	await tap_key(KEY_F)
	await tap_key(KEY_K)
	check(game.swinger==0 and game.art.hook_prompt(0).contains("K"),"rebound hook")
	await tap_key(KEY_ESCAPE)
	await click(find_button(game.ui,"设置"))
	await click(prefs.tabs[1])
	await click(prefs.buttons["circle"])
	await click(find_button(prefs,"取消"))
	check(game.mode==game.Mode.PAUSE and not prefs.flags.circle,"cancel settings from pause")
	await click(find_button(game.ui,"设置"))
	await click(find_button(prefs,"恢复默认"))
	await click(find_button(prefs,"保存设置"))
	check(prefs.flags.springs and prefs.flags.circle and prefs.flags.link and prefs.keys.blue_hook==KEY_PERIOD,"defaults restored")

func test_retry():
	game.load_level(2)
	var initial = game.world
	Input.action_press("restart")
	await frames(110)
	check(game.world==initial and game.retry_elapsed>1.6,"hold under two seconds")
	Input.action_release("restart")
	await frames(3)
	check(game.retry_elapsed==0 and game.world==initial,"cancel retry")
	Input.action_press("restart")
	await frames(122)
	check(not is_instance_valid(initial) and game.level==2,"hold triggers restart")
	var once = game.world
	await frames(123)
	check(game.world==once,"one retry per hold")
	Input.action_release("restart")
	await frames(3)
	game.pause_game()
	await frames(3)
	await shot("pause")
	check(game.ui.buttons.all(func(b): return b.position.x==755),"centered pause")
	await click(game.ui.buttons[1])
	check(not is_instance_valid(once) and game.mode==game.Mode.PLAY,"instant menu retry")
