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
	game.load_chapter(3)
	game.actors[0].position=Vector2(1380,1250)
	game.actors[1].position=Vector2(1400,1260)
	await frames(2)
	Input.action_press("blue_hook")
	Input.action_press("hook")
	await frames(2)
	Input.action_release("blue_hook")
	Input.action_release("hook")
	check(not game.ropes[0].is_empty() and not game.ropes[1].is_empty(),"overlapping attach")
	for i in 50:
		await frames(1)
		if game.ropes[0].is_empty() or game.ropes[1].is_empty(): break
	check(not game.ropes[0].is_empty() and not game.ropes[1].is_empty(),"no false ground detach")
	check(game.actors[0].position.distance_to(game.actors[1].position)>45,"soft separation")
	check(game.actors[0].velocity.length()<game.swing_limit+1 and game.actors[1].velocity.length()<game.swing_limit+1,"bounded motion")
	var items=game.editor.SAMPLE.duplicate(true)
	items.append({"kind":"distance","x":700,"y":650,"w":300,"h":40,"distance":500})
	var doc=game.Maps.decode(game.Maps.encode(items))
	check(not doc.has("error") and game.Maps.check(doc.items)=="","distance map roundtrip")
	game.start_custom(doc.items)
	await frames(3)
	check(not game.distance_boards[0].active and game.distance_boards[0].body.collision_layer==0,"inactive nearby")
	game.actors[1].position=Vector2(1600,840)
	await frames(3)
	check(game.distance_boards[0].active and game.distance_boards[0].body.collision_layer!=0,"active far")
	game.actors[0].position=Vector2(800,560)
	game.actors[0].velocity=Vector2.ZERO
	await frames(30)
	check(absf(game.actors[0].position.y-650)<1,"distance board supports")
	game.actors[1].position=Vector2(900,840)
	await frames(15)
	check(not game.distance_boards[0].active and game.actors[0].position.y>650,"disappear and fall")
	game.actors[0].position=Vector2(800,680)
	game.actors[0].velocity=Vector2.ZERO
	game.actors[1].position=Vector2(1600,840)
	game.update_distance_boards()
	check(not game.distance_boards[0].active,"occupied cannot restore")
	game.actors[0].position=Vector2(800,650)
	game.update_distance_boards()
	check(game.distance_boards[0].active,"standing on surface allows restore")
	game.distance_boards[0].active=false
	game.distance_boards[0].body.collision_layer=0
	game.actors[0].position=Vector2(160,840)
	var obstacle=StaticBody2D.new()
	var collision=CollisionShape2D.new()
	collision.shape=RectangleShape2D.new()
	collision.shape.size=Vector2(40,40)
	obstacle.position=Vector2(800,670)
	obstacle.add_child(collision)
	game.world.add_child(obstacle)
	await frames(2)
	check(not game.distance_boards[0].active,"solid obstacle blocks restore")
	obstacle.queue_free()
	await frames(3)
	check(game.distance_boards[0].active,"restore after obstacle removed")
	var ed=game.editor
	ed.enter()
	ed.restore(doc.items,"distance")
	ed.selected=[4]
	ed.sync_inspector()
	check(ed.edit_lesson.text=="距离阈值设置","inspector")
	ed.distance_dialog(ed.items[4])
	await frames(2)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/distance_editor.png")
	ed.hide()
	var warning_items=ed.SAMPLE.duplicate(true)
	warning_items.append({"kind":"collapse","x":600,"y":660,"w":400,"h":40,"fall_delay":2.0,"restore_delay":1.0})
	game.start_custom(warning_items)
	game.actors[0].position=Vector2(780,660)
	await frames(65)
	check(not game.collapsing[0].down and game.collapsing[0].time>0 and game.collapsing[0].time<1.1,"countdown animation state")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/collapse_warning.png")
	await frames(60)
	check(game.collapsing[0].down,"warning ends at collapse")
	print("FAILURES ",failed)
	quit(failed)
