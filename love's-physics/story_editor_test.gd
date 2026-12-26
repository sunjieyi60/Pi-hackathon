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
	game.title()
	ed = game.editor
	await click(find_button(game.ui,"地图编辑器"))
	await click(find_button(ed,"主线地图"))
	await shot("story_list")
	await click(find_button(ed,"03　放手"))
	check(ed.scenery=="story3" and ed.items.size()>15,"chapter via menu")
	await shot("story_edit")
	game.story_path = "res://.godot/editor_campaign.cfg"
	ed.commit(ed.items,ed.extent,"efe8df")
	await click(find_button(ed,"主线地图"))
	await click(find_button(ed,"应用到主线 03"))
	await click(find_button(ed,"确认"))
	game.story_changes.clear()
	check(game.story_changes.load(game.story_path)==OK,"load applied map")
	game.load_chapter(3)
	check(game.chapter==3 and game.data.bg=="efe8df" and game.data.anchors.size()==9,"main uses edited map")
	ed.enter()
	await click(find_button(ed,"主线地图"))
	await click(find_button(ed,"恢复原版 03"))
	await click(find_button(ed,"确认"))
	check(game.chapter_data(3).bg==game.Campaign.PAPER[2] and ed.bg=="efe8df","restore retains work")
	for i in range(1,7):
		ed.load_story(i)
		var source = Maps.encode(ed.items,ed.extent,ed.scenery,ed.floating,ed.bg)
		var doc = Maps.decode(source)
		check(not doc.has("error") and Maps.check(doc.items)=="","validate "+str(i))
		if doc.has("error"): continue
		var result = Maps.build(doc.items,doc.extent,doc.theme,doc.floating,doc.bg)
		var original = game.Campaign.build(i)
		var normalized = Maps.decode(Maps.encode(original.items,original.extent,original.theme,original.floating,original.bg))
		check(doc.items==normalized.items,"editor roundtrip "+str(i))
		original = Maps.build(normalized.items,normalized.extent,normalized.theme,normalized.floating,normalized.bg)
		for key in ["gems","anchors","lessons","spawn","goal","goals","land","springs","spikes","objects","zones"]:
			check(result.get(key)==original.get(key),"same "+str(i)+" "+key)
		ed.play()
		await frames(5)
		check(game.mode==game.Mode.PLAY and game.chapter==0 and game.data.gems==original.gems,"independent preview")
		ed.enter()
	ed.new_map()
	ed.restore(ed.SAMPLE.duplicate(true),"demo")
	await click(ed.zone_tab)
	await draw_item(19,Vector2(680,640),Vector2(680,640))
	check(ed.items[-1].kind=="gem","place heart")
	await draw_item(20,Vector2(920,400),Vector2(920,400))
	check(ed.items[-1].kind=="anchor","place anchor")
	await draw_item(21,Vector2(240,580),Vector2(240,580))
	check(ed.modal!=null,"prompt opens")
	var inputs = ed.modal.find_children("*","LineEdit",true,false)
	inputs[0].text="在这里按住跳跃"
	ed.modal.find_child("Radius",true,false).text="345"
	ed.modal.find_child("OffsetY",true,false).text="200"
	await frames(3)
	await shot("edit_prompt")
	await click(find_button(ed,"应用提示"))
	check(ed.items[-1].kind=="lesson" and ed.items[-1].radius==345,"save text")
	await click(ed.edit_lesson)
	inputs = ed.modal.find_children("*","LineEdit",true,false)
	inputs[0].text="轻按小跳，长按高跳"
	await click(find_button(ed,"应用提示"))
	check(ed.items[-1].text=="轻按小跳，长按高跳","edit text")
	await shot("edit_trigger")
	await draw_item(0,Vector2(680,640),Vector2(840,600))
	check(ed.items[4].x==840,"move heart")
	await click(ed.base_tab)
	await draw_item(0,Vector2(800,900),Vector2(800,900))
	ed.choose_skin("base_2")
	await frames(2)
	var start = ed.flat_slider.get_global_rect()
	mouse(start.position+Vector2(20,18),true)
	mouse(start.position+Vector2(20,18),false)
	await frames(2)
	check(ed.items[0].get("flat",0)>0,"slider click")
	ed.flat_slider.value = 48
	await frames(2)
	check(ed.items[0].get("flat")==48,"adjust material")
	await shot("edit_flat")
	ed.select_tool(10)
	for i in 4:
		ed.angle = i*90
		ed.place({"kind":"platform","x":540+i*300,"y":430,"w":220 if i%2==0 else 36,"h":36 if i%2==0 else 250,"rotation":i*90})
	ed.write_map("res://.godot/story_editor_demo.json","demo")
	var doc = Maps.decode(FileAccess.get_file_as_string("res://.godot/story_editor_demo.json"))
	check(doc.items[0].flat==48 and doc.items[6].text=="轻按小跳，长按高跳","disk round trip")
	ed.restore(doc.items,"demo",doc.extent,doc.theme,doc.floating,doc.bg)
	ed.play()
	await frames(50)
	check(game.art.fades[0]>0.9,"hint appears")
	await shot("editor_game")
	game.actors[0].position=game.data.gems[0]+Vector2(0,42)
	game.actors[1].position=Vector2(1300,840)
	await frames(40)
	check(game.crystals==1 and game.art.fades[0]<0.1,"custom gem and fade")
	game.actors[0].position=Vector2(160,840)
	await frames(45)
	check(game.art.fades[0]>0.9,"hint reappears")
	game.chime.stop()
	ed.enter()
	ed.restore(ed.SAMPLE.duplicate(true),"materials")
	for i in 3:
		ed.select_tool(1)
		ed.place({"kind":"block","x":180+550*i,"y":460,"w":460,"h":192,"skin":"base_2","flat":i*50})
		ed.select_tool(10)
		ed.place({"kind":"platform","x":180+550*i,"y":350,"w":460,"h":40,"skin":"base_48","flat":i*50})
	ed.play()
	check(game.mode==game.Mode.PLAY,"material test map valid")
	await frames(48)
	await shot("material_levels")
	if DisplayServer.get_name()!="headless":
		var im := root.get_texture().get_image()
		var counts := []
		for i in 3:
			var unique := {}
			for x in range(210+550*i,590+550*i,2):
				for y in range(471,639,2):
					unique[im.get_pixel(int(x*im.get_width()/1920.0),int(y*im.get_height()/1080.0)).to_html()] = true
			counts.append(unique.size())
		print("MATERIAL COLORS ",counts)
		check(counts[0]>1 and counts[1]>1 and counts[2]==1,"flat endpoint")
	await frames(12)
	game.soundtrack.shutdown()
	await process_frame
	OS.delay_msec(180)
	print("FAILURES ",failed)
	quit(failed)
