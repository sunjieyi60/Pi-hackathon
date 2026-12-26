extends SceneTree
var game
var failures := 0
func _initialize():
	set_meta("test_input",true)
	call_deferred("run")
func frames(n: int):
	for i in n: await physics_frame
func check(ok: bool,text: String):
	print("PASS " if ok else "FAIL ",text)
	if not ok: failures += 1
func capture(name: String):
	if not OS.get_cmdline_user_args().has("visual"): return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/"+name+".png")

func run():
	change_scene_to_file("res://main.tscn")
	await frames(5)
	game = current_scene
	var items = game.editor.SAMPLE.duplicate(true)
	items[1].x = 540
	items[2].x = 1500
	items.append({"kind":"object","x":500,"y":550,"w":300,"h":240,"gravity":false,"pickable":false,"parts":[{"kind":"boost","x":0,"y":0,"w":300,"h":240,"rotation":90,"targets":1,"acceleration":100}]})
	items.append({"kind":"object","x":600,"y":700,"w":140,"h":30,"gravity":false,"parts":[{"kind":"platform","x":0,"y":0,"w":140,"h":30}]})
	game.start_custom(items)
	game.set_physics_process(false)
	await frames(2)
	var region = game.cargo.objects[0]
	var platform = game.cargo.objects[1]
	check(platform.body.move_and_collide(Vector2(20,0),true)==null,"platform moves inside region object")
	check(region.body.move_and_collide(Vector2(20,0),true)==null,"region object moves through platform")
	game.make_land([800,850,700,100])
	await frames(2)
	check(platform.body.move_and_collide(Vector2(80,0),true)!=null,"real terrain still blocks platform")
	check(not game.cargo.obstructed(Rect2(510,560,20,20)),"region proxy does not block restoring boards")
	var a = game.actors[0]
	a.keys = game.Player.DOWN|game.Player.HOOK
	game.cargo.interact()
	check(platform.holder==0,"region does not block picking up platform inside")
	a.position.x += 20
	game.cargo.tick(1.0/60)
	check(absf(a.position.x-560)<0.1,"holding platform inside region allows walking")
	var ed = game.editor
	ed.enter()
	ed.select_tool(22)
	var no_overlap := true
	for button in ed.buttons+[ed.group_button]:
		if not button.visible: continue
		for color in ed.colors:
			if color.visible and button.get_rect().intersects(color.get_rect()): no_overlap = false
	check(no_overlap,"collapse target row does not overlap rule and group tools")
	await capture("carry_ui_targets_fixed")
	ed.select_tool(23)
	var distance_clear := true
	for button in ed.buttons+[ed.group_button]:
		if not button.visible: continue
		for color in ed.colors:
			if color.visible and button.get_rect().intersects(color.get_rect()): distance_clear = false
	check(distance_clear,"distance board target row also stays clear")
	var demo = game.editor.SAMPLE.duplicate(true)
	demo[1].x = 400
	demo[2].x = 1400
	demo.append({"kind":"object","x":490,"y":780,"w":120,"h":60,"gravity":false,"parts":[{"kind":"block","x":0,"y":0,"w":120,"h":60}]})
	game.start_custom(demo)
	ed.hide()
	game.set_physics_process(false)
	game.ui.veil.color.a = 0
	game.cargo.update_feedback(0.3)
	var available = game.cargo.objects[0]
	check(available.hint>0.9,"nearby available object gains corner cue")
	var Feedback = load("res://carry_feedback.gd")
	var rect := Rect2(10,20,120,60)
	var segments: Array = Feedback.stripes(rect,0.1)
	check(segments!=Feedback.stripes(rect,0.7),"diagonal light moves over time")
	var clipped := true
	for segment in segments:
		for point in segment:
			if not rect.grow(0.01).has_point(point): clipped = false
	check(clipped,"light segments clipped to component bounds")
	game.art.queue_redraw()
	await capture("carry_feedback_near")
	game.art.wind += 0.8
	game.art.queue_redraw()
	await capture("carry_feedback_motion")
	game.actors[0].position.x = 100
	game.cargo.update_feedback(0.3)
	check(available.hint==0,"corner cue fades when player leaves")
	available.source.pickable = false
	game.actors[0].position.x = 400
	game.cargo.update_feedback(0.3)
	check(available.hint==0,"unpickable object has no corner cue")
	print("FAILURES ",failures)
	game.soundtrack.shutdown()
	OS.delay_msec(180)
	await process_frame
	quit(failures)
