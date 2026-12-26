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
func item(x: int,y: int,w: int,h: int) -> Dictionary:
	return {"kind":"object","x":x,"y":y,"w":w,"h":h,"gravity":true,"parts":[{"kind":"block","x":0,"y":0,"w":w,"h":h}]}
func run():
	change_scene_to_file("res://main.tscn")
	await frames(5)
	game = current_scene
	var map = game.editor.SAMPLE.duplicate(true)
	map[1].x = 400
	map[2].x = 1400
	map.append(item(480,700,120,120))
	game.start_custom(map)
	game.set_physics_process(false)
	await frames(2)
	var a = game.actors[0]
	a.keys = a.DOWN|a.HOOK
	game.cargo.interact()
	var held = game.cargo.objects[0]
	check(held.holder==0,"pickup before overhang")
	game.make_land([440,650,746,220])
	await frames(2)
	a.position.y += 5
	game.cargo.tick(1.0/60)
	a.position.x -= 7
	game.cargo.tick(1.0/60)
	check(a.position.x<399,"hanging carrier keeps unobstructed horizontal movement")
	game.make_land([150,360,746,220])
	await frames(2)
	a.keys = a.DOWN|a.HOOK
	game.cargo.interact()
	check(held.holder==-1,"hanging carrier can release despite blocked side")
	# No direction now throws toward facing.
	game.start_custom(map)
	game.set_physics_process(false)
	await frames(2)
	a = game.actors[0]
	a.keys = a.DOWN|a.HOOK
	game.cargo.interact()
	held = game.cargo.objects[0]
	a.facing = -1
	a.keys = a.HOOK
	game.cargo.interact()
	check(held.holder==-1 and held.body.velocity.x< -700,"plain interaction throws toward facing")
	for side in [-1,1]:
		for width in [76,280]:
			var scene = game.editor.SAMPLE.duplicate(true)
			scene[1].x = 860
			scene[2].x = 1650
			scene.append(item(905,764,width,76))
			game.start_custom(scene)
			await frames(2)
			a = game.actors[0]
			a.keys = a.DOWN|a.HOOK
			game.cargo.interact()
			held = game.cargo.objects[0]
			var from: float = held.body.position.x
			a.facing = side
			for step in 26:
				a.keys = a.HOOK if step==0 else 0
				if width==280: a.keys |= a.LEFT if side<0 else a.RIGHT
				game.step_motion(1.0/60)
				await physics_frame
			check((held.body.position.x-from)*side>300 and a.position.y<=841,"horizontal clearance %d width %d"%[side,width])
	for scenario in 4:
		var carrying: bool = scenario%2==1
		var pressed = game.editor.SAMPLE.duplicate(true)
		pressed[1].x = 400
		pressed[2].x = 1400
		pressed.append(item(350,690,140,100))
		if carrying: pressed.append(item(620,700,60,40))
		if scenario>=2: pressed.append({"kind":"block","x":200,"y":650,"w":500,"h":20})
		game.start_custom(pressed)
		game.set_physics_process(false)
		await frames(2)
		a = game.actors[0]
		if carrying:
			var own = game.cargo.objects[1]
			own.holder = 0
			own.carrier_position = a.position
			own.body.position = game.cargo.carry_position(own,a)
			own.body.add_collision_exception_with(a)
			for wall in own.solids: wall.add_collision_exception_with(a)
			game.cargo.sync(own)
		var initial: Vector2 = a.position
		var deepest: float = a.position.y
		for step in 28:
			a.keys = a.RIGHT
			game.actors[1].keys = 0
			game.step_motion(1.0/60)
			for actor in game.actors: actor.animate(1.0/60)
			deepest = maxf(deepest,a.position.y)
			await physics_frame
		print("pressure ",scenario," ",initial," -> ",a.position," deepest ",deepest)
		check(a.position.x>initial.x+65,"escape pressure "+str(scenario))
		check(deepest<=841,"pressure never pushes player through floor "+str(scenario))
	for carrying in [false,true]:
		var falling = game.editor.SAMPLE.duplicate(true)
		falling[1].x = 400
		falling[2].x = 1400
		falling.append(item(350,350,140,100))
		if carrying: falling.append(item(480,800,60,40))
		game.start_custom(falling)
		game.set_physics_process(false)
		await frames(2)
		a = game.actors[0]
		if carrying:
			a.keys = a.DOWN|a.HOOK
			game.cargo.interact()
			check(game.cargo.objects[1].holder==0,"holding fixture before falling crate")
		var deepest: float = a.position.y
		for step in 70:
			a.keys = 0 if step<42 else a.RIGHT
			game.actors[1].keys = 0
			game.step_motion(1.0/60)
			for actor in game.actors: actor.animate(1.0/60)
			deepest = maxf(deepest,a.position.y)
			await physics_frame
		check(deepest<=841,"falling crate cannot crush into floor "+str(carrying))
		check(a.position.x>470,"walk out under resting crate "+str(carrying))
	game.soundtrack.shutdown()
	OS.delay_msec(180)
	await process_frame
	print("FAILURES ",failures)
	quit(failures)
