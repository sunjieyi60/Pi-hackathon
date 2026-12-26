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
	items.append({"kind":"distance","x":700,"y":650,"w":300,"h":40,"distance":500,"disappear_far":true})
	var doc=game.Maps.decode(game.Maps.encode(items))
	check(not doc.has("error") and doc.items[-1].disappear_far,"mode persisted")
	game.start_custom(doc.items)
	await frames(3)
	check(game.distance_boards[0].active,"near visible")
	game.actors[1].position=Vector2(660,840)
	game.update_distance_boards()
	check(game.distance_boards[0].active,"equal visible")
	game.actors[1].position=Vector2(661,840)
	game.update_distance_boards()
	check(not game.distance_boards[0].active,"strict greater disappears")
	game.actors[0].position=Vector2(800,680)
	game.actors[1].position=Vector2(900,840)
	game.update_distance_boards()
	check(not game.distance_boards[0].active,"near blocked stays absent")
	game.actors[0].position=Vector2(600,840)
	game.update_distance_boards()
	check(game.distance_boards[0].active,"near clear restores")
	print("FAILURES ",failed)
	quit(failed)
