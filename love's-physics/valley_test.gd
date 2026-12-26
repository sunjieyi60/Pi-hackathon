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
	await click(find_button(game.ui,"地图编辑器"))
	await click(ed.palette.cells[1])
	await draw_item(1,Vector2(200,400),Vector2(800,500))
	check(ed.items[-1].get("skin")=="base_22","textured block")
	await click(ed.buttons[11])
	ed.palette.switch(1)
	await click(ed.palette.cells[ed.palette.ids.find("sky_tree")])
	await draw_item(11,Vector2(400,180),Vector2(540,400))
	check(ed.items[-1].kind=="decor" and ed.items[-1].skin=="sky_tree","tree placement")
	await draw_item(0,Vector2(440,260),Vector2(440,260))
	await click(ed.palette.cells[ed.palette.ids.find("sky_treeOrange")])
	check(ed.items[-1].skin=="sky_treeOrange","repaint decoration")
	await shot("tiles")
	var count := 0
	for i in ed.Tiles.GROUPS.size():
		for id in ed.Tiles.group(i):
			if i>0: count+=1
			if not ed.Tiles.image(id): check(false,id)
	print("Tile count ",count)
	await test_catalog()
	await click(find_button(ed,"世界模板"))
	ed.modal.find_children("*","ItemList",true,false)[0].select(0)
	await shot("worlds")
	await click(find_button(ed,"使用模板"))
	await click(find_button(ed,"确认"))
	await frames(4)
	for t in ed.items:
		if t.has("skin") and not ed.Tiles.image(t.skin): check(false,t.skin)
	var doc := Maps.decode(Maps.encode(ed.items,ed.extent,ed.scenery))
	check(doc.has("items") and Maps.check(doc.items)=="" and doc.theme=="valley","validate template")
	ed.select_tool(10)
	await frames(3)
	await shot("template")
	var initial_wind: float = ed.wind
	await frames(12)
	check(ed.wind>initial_wind,"sway preview")
	ed.fit_map()
	ed.write_map("res://.godot/valley_test.json","valley_test")
	var stored := Maps.decode(FileAccess.get_file_as_string("res://.godot/valley_test.json"))
	check(stored==doc,"saved template round trip")
	ed.play()
	await frames(42)
	check(game.data.theme=="valley" and game.data.land[0][6]=="base_22","template preview")
	game.pause_game()
	await click(find_button(game.ui,"返回编辑器"))
	ed.exit_editor()
	game.editor.browse()
	await frames(4)
	await shot("choose")
	var archive_list: ItemList = ed.modal.find_children("*","ItemList",true,false)[0]
	archive_list.select(archive_list.item_count-11+2)
	archive_list.item_activated.emit(archive_list.item_count-11+2)
	await frames(42)
	check(game.soundtrack.track=="gentle" and game.soundtrack.players[game.soundtrack.active].playing,"music")
	await shot("valley")
	game.pause_game()
	await frames(3)
	check(game.soundtrack.players[game.soundtrack.active].stream_paused,"music pause")
	game.resume()
	await frames(4)
	await walk(0,1110)
	await jump(0)
	await walk(0,1810)
	await walk(1,1110)
	await jump(1)
	await walk(1,1620)
	await shot("river")
	await walk(0,2730)
	await jump(0)
	await walk(0,3375)
	await walk(1,2730)
	await jump(1)
	await walk(1,3120)
	await climb(1,3420,620)
	await walk(1,5850)
	await walk(0,5650)
	await shot("autumn")
	await walk(1,7010)
	await walk(0,6840)
	check(game.actors[0].position.y<541 and game.actors[1].position.y<541,"both springs")
	await walk(1,8955)
	await walk(0,8700)
	await shot("snow")
	await climb(0,9000,600)
	await walk(0,10480)
	await walk(1,10330)
	await frames(50)
	check(game.mode==game.Mode.EDITOR and ed.in_browser and game.soundtrack.track=="title","complete valley")
	# Allow the audio mixer to retire the last effect before an accelerated test exits.
	await create_timer(0.25,true,false,true).timeout
	if DisplayServer.get_name()=="headless": OS.delay_msec(160)
	await frames(3)
	print("FAILURES ",failed)
	game.soundtrack.shutdown()
	OS.delay_msec(180)
	await process_frame
	quit(failed)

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

func climb(i,x,y):
	await frames(10)
	await jump(i)
	await walk(i,x-34)
	await frames(24)
	check(game.actors[i].supported,"head support")
	await jump(i)
	await walk(i,x+40)
	await frames(38)
	Input.action_press(action(i,"down"))
	await frames(12)
	await jump(1-i)
	await frames(55)
	Input.action_release(action(i,"down"))
	await frames(10)
	check(abs(game.actors[1-i].position.y-y)<1,"pull partner")

func test_catalog():
	ed.templates_dir = "res://.godot/template_tests"
	DirAccess.make_dir_recursive_absolute(ed.templates_dir)
	await click(ed.buttons[10])
	check(ed.selected_skin=="" and "base_22" not in ed.palette.ids,"no block in platform catalog")
	await click(ed.palette.cells[0])
	await draw_item(10,Vector2(840,400),Vector2(1240,440))
	check(ed.items[-1].skin=="base_48","native deck")
	await click(ed.buttons[12])
	await click(ed.palette.cells[0])
	await draw_item(12,Vector2(0,0),Vector2(1920,1080))
	check(ed.items[-1].kind=="background" and Maps.check(ed.items)=="","background independent")
	await click(find_button(ed,"编辑器设置"))
	for i in 3: await click(find_button(ed.modal,"关闭"))
	await click(find_button(ed.modal,"关闭"))
	await shot("editor_settings")
	await click(find_button(ed,"应用设置"))
	check(ed.floating==7,"all three support settings")
	check(ed.lock_background and ed.find_item(Vector2(50,50))==-1,"locked background skipped")
	ed.field.text="test_copy"
	await click(find_button(ed,"存为模板"))
	await click(find_button(ed,"保存模板"))
	if ed.modal: await click(find_button(ed,"确认"))
	var stored := Maps.decode(FileAccess.get_file_as_string(ed.templates_dir+"/test_copy.json"))
	check(stored.floating==7 and stored.items==ed.items,"saved personal template")
	ed.new_map()
	await click(find_button(ed,"世界模板"))
	ed.modal.find_children("*","ItemList",true,false)[0].select(ed.Worlds.NAMES.size())
	await click(find_button(ed,"使用模板"))
	await click(find_button(ed,"确认"))
	check(ed.floating==7 and ed.items==stored.items and ed.file_name=="","open independent copy")
	await click(ed.buttons[10])
	await click(ed.palette.filter)
	check(ed.palette.ids==["base_48"],"template deck filter")
	await click(ed.palette.filter)
	for i in range(1,4):
		var world: Dictionary = ed.Worlds.built_in(i)
		check(Maps.check(world.items)=="" and not Maps.decode(Maps.encode(world.items,world.extent,world.theme)).has("error"),world.theme)
		ed.load_template(world,"test")
		ed.select_tool(10)
		await frames(5)
		await shot("edit_"+world.theme)
		ed.select_tool(12)
		await click(ed.palette.filter)
		check("sky_cloudLayer2" in ed.palette.ids,"theme scenery filter "+world.theme)
		await click(ed.palette.filter)
		ed.play()
		await frames(40)
		await shot(world.theme)
		for side in 2:
			for ledge in [[925,2880],[780,1130,2020,2980],[1970,2750]][i-1]:
				await walk(side,ledge)
				await jump(side)
			await walk(side,3640 if side==0 else 3480)
		await frames(52)
		check(ed.visible and game.mode==game.Mode.EDITOR,"finish "+world.theme)
	var floating := [
		{"kind":"blue_spawn","x":240,"y":250},{"kind":"pink_spawn","x":800,"y":250},
		{"kind":"spring","x":240,"y":600,"color":-1,"power":1250},
		{"kind":"goal","x":1500,"y":540}]
	check(Maps.check(floating,7)=="" and Maps.check(floating,5)!="" and Maps.check(floating,3)!="" and Maps.check(floating,6)!="","independent support checks")
	ed.restore(floating,"test",Maps.DEFAULT_SIZE,"",7)
	ed.play()
	await frames(37)
	check(game.actors[0].velocity.y<0 and game.spring_timers[0]>0,"air spring")
	game.actors[0].position=Vector2(1440,450)
	game.actors[1].position=Vector2(1550,450)
	await frames(4)
	check(game.mode==game.Mode.FADE,"air goal")
	await frames(50)
