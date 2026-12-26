extends SceneTree
var game
var failed := 0
func _initialize():
	set_meta("test_input",true)
	call_deferred("run")
func frames(n):
	for i in n: await physics_frame
func check(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failed+=1
func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await frames(5)
	game=current_scene
	var ed=game.editor
	ed.enter()
	var items=ed.SAMPLE.duplicate(true)
	items.append({"kind":"collapse","x":620,"y":690,"w":380,"h":35,"fall_delay":1.0,"restore_delay":3.0})
	items.append({"kind":"distance","x":1100,"y":640,"w":420,"h":35,"distance":500})
	ed.restore(items,"UI 与纹路")
	for kind in ["distance","collapse","boost"]:
		if kind=="boost": ed.select_tool(13)
		else:
			ed.page(true)
			ed.select_tool(0)
			ed.selected = [5 if kind=="distance" else 4]
			ed.sync_inspector()
		await frames(3)
		var controls: Array = [ed.edit_lesson,ed.direction_title,ed.rotate_button,ed.properties]
		controls.append_array(ed.colors)
		controls.append_array(ed.directions)
		for i in controls.size():
			if not controls[i].is_visible_in_tree(): continue
			for j in range(i+1,controls.size()):
				if controls[j].is_visible_in_tree():
					check(not controls[i].get_global_rect().intersects(controls[j].get_global_rect()),kind+" no overlap "+str(i)+" "+str(j))
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/ui_"+kind+".png")
	ed.play()
	game.actors[1].position=Vector2(1700,840)
	await frames(45)
	check(game.distance_boards[0].active,"distance texture active")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/board_patterns.png")
	print("FAILURES ",failed)
	quit(failed)
