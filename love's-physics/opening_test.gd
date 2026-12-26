extends SceneTree
const Maps = preload("res://map_format.gd")
var game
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

func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await frames(4)
	game = current_scene
	game.legacy_select()
	game.ui.buttons[0].pressed.emit()
	for id in [1,2,3,5,6,7,8]:
		await frames(46)
		check(game.opening.ORDER[game.opening.page]==id,"auto "+str(id))
		await shot("comic"+str(id))
		while game.opening.phase==0 and game.opening.ORDER[game.opening.page]==id:
			await frames(1)
	check(game.mode==game.Mode.OPENING and game.opening.phase==1,"automatic landing")
	await frames(69)
	await shot("comets")
	await frames(38)
	await shot("prone")
	await frames(37)
	await shot("rise")
	await frames(65)
	check(game.mode==game.Mode.PLAY and game.actors[1].visible,"control")
	game.retry_now()
	await frames(3)
	check(game.mode==game.Mode.PLAY,"no replay")
	for n in range(1,8):
		game.load_level(n)
		var lesson = game.art.LESSONS[n][0]
		var a = game.actors[lesson[3]]
		for j in 42:
			a.position = lesson[0]
			await frames(1)
		check(game.art.fades[0]>0.95,"near "+str(n))
		await shot("lesson"+str(n))
		for j in 42:
			a.position = Vector2(168,220)
			await frames(1)
		check(game.art.fades[0]==0,"far "+str(n))
		for j in 42:
			a.position=lesson[0]
			await frames(1)
		check(game.art.fades[0]>0.95,"return "+str(n))
	print("FAILURES ",failed)
	quit(failed)
