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
	var items=game.editor.SAMPLE.duplicate(true)
	items.append({"kind":"collapse","x":600,"y":660,"w":400,"h":40,"fall_delay":0.3,"restore_delay":0.3,"color":0})
	var doc=game.Maps.decode(game.Maps.encode(items))
	check(not doc.has("error"),"normal board saved")
	game.start_custom(doc.items)
	game.actors[1].position=Vector2(780,660)
	await frames(12)
	check(game.collapsing[0].time==-1 and not game.collapsing[0].down,"pink cannot trigger blue board")
	game.actors[0].position=Vector2(780,660)
	game.actors[0].velocity=Vector2.ZERO
	await frames(23)
	check(game.collapsing[0].down and game.collapsing[0].fall_age<0.32,"blue triggers falling stage")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/collapse_falling.png")
	game.actors[0].position=Vector2(200,840)
	await frames(25)
	check(not game.collapsing[0].down,"reusable restores")
	items[-1].one_shot=true
	var once=game.Maps.decode(game.Maps.encode(items))
	check(not once.has("error") and once.items[-1].one_shot,"one shot saved")
	game.start_custom(once.items)
	game.actors[0].position=Vector2(780,660)
	await frames(25)
	game.actors[0].position=Vector2(200,840)
	await frames(100)
	check(game.collapsing[0].down,"one shot stays absent")
	game.load_level(0)
	check(not game.collapsing[0].down,"retry resets one shot")
	game.start_custom(doc.items)
	game.actors[0].position=Vector2(780,660)
	await frames(25)
	game.actors[0].position=Vector2(780,690)
	game.actors[0].energy=5
	game.actors[0].remaining=5
	await frames(35)
	check(game.collapsing[0].down,"blocked reusable keeps outline")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/collapse_outline.png")
	game.editor.enter()
	game.editor.collapse_dialog(once.items[-1])
	await frames(2)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/collapse_options.png")
	print("FAILURES ",failed)
	quit(failed)
