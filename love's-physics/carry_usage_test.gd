extends SceneTree
var game
var failures := 0
func _initialize():
	set_meta("test_input",true)
	call_deferred("run")
func frames(n: int):
	for i in n: await physics_frame
func check(ok: bool,label: String):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
func scene(parts: Array,passable := false):
	var items = game.editor.SAMPLE.duplicate(true)
	items[1].x = 400
	items[2].x = 1400
	items.append({"kind":"object","x":480,"y":700,"w":180,"h":120,"gravity":false,"passable":passable,"parts":parts})
	game.start_custom(items)
	game.set_physics_process(false)
	await frames(2)
	var a = game.actors[0]
	a.keys = game.Player.DOWN|game.Player.HOOK
	game.cargo.interact()
	check(game.cargo.objects[0].holder==0,"pickup fixture")
	return game.cargo.objects[0]
func run():
	change_scene_to_file("res://main.tscn")
	await frames(5)
	game = current_scene
	var item = await scene([{"kind":"boost","x":0,"y":0,"w":180,"h":120,"rotation":90,"acceleration":1000,"targets":2}])
	var a = game.actors[0]
	var b = game.actors[1]
	b.position = item.body.position+Vector2(90,100)
	await frames(2)
	a.position.x += 10
	game.cargo.tick(1.0/60)
	check(absf(a.position.x-410)<0.1 and absf(item.body.position.x-320)<0.1,"player inside held region does not immobilize carrier")
	game.Zones.before(game,1,1.0/60)
	check(b.boost_force.x>999,"occupied moving region still affects player")
	item = await scene([{"kind":"block","x":0,"y":0,"w":180,"h":120}],true)
	a = game.actors[0]
	b = game.actors[1]
	b.position = item.body.position+Vector2(90,100)
	await frames(2)
	a.position.x += 10
	game.cargo.tick(1.0/60)
	check(absf(a.position.x-410)<0.1,"pass-through held solid does not treat player as obstruction")
	item = await scene([{"kind":"block","x":0,"y":0,"w":180,"h":120,"color":0}])
	a = game.actors[0]
	b = game.actors[1]
	b.position = item.body.position+Vector2(90,100)
	await frames(2)
	a.position.x += 10
	game.cargo.tick(1.0/60)
	check(absf(a.position.x-410)<0.1,"unaffected player does not obstruct colored part")
	item = await scene([{"kind":"platform","x":0,"y":0,"w":180,"h":20}])
	a = game.actors[0]
	b = game.actors[1]
	b.position = item.body.position+Vector2(90,0)
	await frames(2)
	a.position.x += 10
	game.cargo.tick(1.0/60)
	check(absf(a.position.x-410)<0.1,"standing on held platform does not immobilize carrier")
	check(absf(b.position.x-410)<0.1,"rider follows held platform horizontally")
	var before: float = b.position.y
	a.position.y -= 10
	game.cargo.tick(1.0/60)
	check(absf(b.position.y-before+10)<0.1 and absf(a.position.y-830)<0.1,"rider follows held platform vertically")
	var ceiling_y: float = b.position.y-b.height-24
	game.make_land([200,700,ceiling_y,20])
	await frames(2)
	a.position.y -= 10
	game.cargo.tick(1.0/60)
	check(absf(a.position.y-830)<0.1,"real ceiling above rider still blocks safely")
	item = await scene([{"kind":"block","x":0,"y":0,"w":180,"h":120}])
	a = game.actors[0]
	b = game.actors[1]
	b.position = item.body.position+Vector2(90,100)
	await frames(2)
	a.position.x += 10
	game.cargo.tick(1.0/60)
	check(absf(a.position.x-400)<0.1,"solid part still cannot be moved inside affected player")
	item = await scene([{"kind":"platform","x":0,"y":0,"w":180,"h":20}])
	a = game.actors[0]
	b = game.actors[1]
	b.position = item.body.position+Vector2(90,70)
	await frames(2)
	a.position.x += 10
	game.cargo.tick(1.0/60)
	check(absf(a.position.x-410)<0.1,"player passing from platform underside does not immobilize carrier")
	print("FAILURES ",failures)
	game.soundtrack.shutdown()
	OS.delay_msec(180)
	await process_frame
	quit(failures)
