extends SceneTree
const Maps = preload("res://map_format.gd")
var game
var ed
var failed := 0

func _initialize():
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
	mouse(ed.BOARD.position+a*ed.SCALE,true)
	mouse(ed.BOARD.position+b*ed.SCALE,false)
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
	await frames(43)
	check(game.level==0 and game.actors[1].position.x==320,"spike restart")
	game.actors[1].position = game.data.goals[0]
	game.actors[0].position = game.data.goals[1]
	await frames(4)
	check(game.mode==game.Mode.PLAY,"swapped goals")
	for i in 2: game.actors[i].position = game.data.goals[i]
	await frames(42)
	check(ed.visible and ed.items.size()==9 and game.album.completed.is_empty(),"preview return")
	ed.exit_editor()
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
	await draw_item(2,Vector2(160,820),Vector2(160,820))
	await draw_item(3,Vector2(320,820),Vector2(320,820))
	await draw_item(4,Vector2(1680,820),Vector2(1680,820))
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
	check(ed.extent==Vector2(5760,3240) and ed.zoom==0.25,"map resize")
	ed.undo()
	check(ed.extent==Maps.DEFAULT_SIZE,"undo map resize")
	ed.redo()
	var origin: Vector2 = ed.BOARD.position
	var mid := origin+Vector2(400,300)
	mouse(mid,true,MOUSE_BUTTON_WHEEL_UP)
	mouse(mid,false,MOUSE_BUTTON_WHEEL_UP)
	check(ed.zoom>0.25 and ((mid-origin-ed.pan)/ed.zoom).distance_to(Vector2(1600,1200))<0.01,"wheel around pointer")
	var start: Vector2 = ed.pan
	mouse(mid,true,MOUSE_BUTTON_MIDDLE)
	motion(mid+Vector2(80,60))
	mouse(mid+Vector2(80,60),false,MOUSE_BUTTON_MIDDLE)
	check(ed.pan.distance_to(start+Vector2(80,60))<0.01,"middle pan")
	ed.fit_map()
	await click(ed.buttons[0])
	mouse(origin+Vector2(20,160),true)
	mouse(origin+Vector2(110,205),false)
	await frames(3)
	check(ed.selected.size()==2,"select both spawns")
	mouse(origin+Vector2(40,200),true)
	mouse(origin+Vector2(90,200),false)
	check(ed.items[1].x==360 and ed.items[2].x==520,"group move")
	ed.undo()
	check(ed.items[1].x==160 and ed.items[2].x==320,"group undo")
	mouse(origin+Vector2(0,130),true)
	mouse(origin+Vector2(500,300),false)
	await shortcut(KEY_C)
	motion(origin+Vector2(1160,630))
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
	motion(origin+Vector2(720,360))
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
