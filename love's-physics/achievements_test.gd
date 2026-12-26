extends SceneTree
var game
var failures := 0
func _initialize():
	set_meta("test_input",true)
	call_deferred("run")
func check(ok: bool,label: String):
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ",label)
func run():
	create_timer(20).timeout.connect(func(): print("FAIL timeout");quit(1))
	change_scene_to_file("res://main.tscn")
	for i in 5: await physics_frame
	game = current_scene
	game.set_physics_process(false)
	var a = game.achievements
	check(a.enabled.size()==28,"merged six-chapter reward catalog")
	for id in a.enabled:
		check(a.Icons.texture(a.definitions[id].get("icon",id))!=null,"active icon "+id)
	game.load_chapter(4)
	game.crystals = (1<<game.data.gems.size())-1
	a.failed = true
	a.finish()
	check(a.unlocked.has("gems_4") and not a.unlocked.has("perfect_4"),"failed run cannot earn perfect")
	check(not a.unlocked.has("clear_4"),"ordinary completion no longer grants repetitive badge")
	a.reset(false)
	a.finish()
	check(a.unlocked.has("perfect_4"),"clean full collection earns distance challenge")
	var count: int = a.popup.shown.size()
	a.award("perfect_4")
	check(a.popup.shown.size()==count,"duplicate unlock does not stack popup")
	game.load_chapter(3)
	var actor = game.actors[0]
	actor.position = Vector2(1000,1200)
	game.ropes[0] = {"pin":Vector2(1400,1068),"length":500.0,"original":500.0}
	a.event("hook",0)
	game.activate_rope(0)
	game.detach(true)
	game.store_rope(0)
	game.restore_rope_view()
	actor.position = Vector2(1800,1380)
	actor.velocity = Vector2(0,100)
	actor.move_and_slide()
	a.event("land",0)
	check(a.unlocked.has("pin"),"manual release followed by actual distant landing earns letting go")
	a.unlocked["clear_1"] = true
	for n in range(1,9):
		a.browse(n)
		check(game.ui.buttons.size()==(4 if n==1 else 3),"compact album navigation %d"%n)
	a.browse_legacy(1)
	check(game.ui.buttons.size()==1 and a.unlocked.has("clear_1"),"old collection remains accessible")
	game.title()
	game.soundtrack.shutdown()
	await process_frame
	OS.delay_msec(180)
	print("Results: ",failures," failed")
	quit(1 if failures>0 else 0)
