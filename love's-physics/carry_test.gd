extends SceneTree
var game
var failures := 0
const Maps = preload("res://map_format.gd")
func _initialize():
	set_meta("test_input",true)
	call_deferred("run")
func frames(n: int):
	for i in n: await physics_frame
func check(ok: bool,label: String):
	print("PASS " if ok else "FAIL ",label)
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
	items[1].x = 360
	items[2].x = 1200
	items.append({"kind":"object","x":450,"y":770,"w":60,"h":70,"gravity":true,"passable":false,"pickable":true,"parts":[{"kind":"block","x":0,"y":0,"w":60,"h":70},{"kind":"boost","x":0,"y":0,"w":60,"h":70,"rotation":90,"acceleration":1000,"targets":1}]})
	var decoded := Maps.decode(Maps.encode(items))
	check(not decoded.has("error"),"group save round trip")
	check(Maps.check(decoded.items)=="","group geometry validation")
	game.start_custom(decoded.items)
	await frames(8)
	game.set_physics_process(false)
	var cargo = game.cargo
	var item = cargo.objects[0]
	var a = game.actors[0]
	check(cargo.objects.size()==1 and game.data.land.size()==2 and game.data.zones.size()==1,"components compiled into collision and zone")
	a.keys = a.DOWN|a.HOOK
	cargo.interact()
	check(item.holder==0 and cargo.held_by(0)==item,"down interaction picks up")
	check(not a.using(a.HOOK) and not game.can_hook(0),"carrying blocks grappling")
	var position: Vector2 = item.body.position
	a.position.x += 30
	cargo.tick(1.0/60)
	check(item.body.position.x>position.x+29,"held object follows carrier")
	check(absf(game.data.zones[0].x-item.body.position.x)<0.01,"component zone follows object")
	a.keys = a.DOWN|a.HOOK
	cargo.interact()
	check(item.holder==-1,"down interaction puts down")
	a.keys = a.DOWN|a.HOOK
	cargo.interact()
	check(item.holder==0,"pick up again")
	a.keys = a.RIGHT|a.HOOK
	cargo.interact()
	check(item.holder==-1 and item.body.velocity.x>700,"direction interaction throws")
	var start: Vector2 = item.body.position
	for i in 5:
		cargo.tick(1.0/60)
		await physics_frame
	check(item.body.position.x>start.x+30,"thrown object moves")
	game.set_physics_process(true)
	await frames(35)
	check(item.body.position.y<850,"object collides with floor")
	game.set_physics_process(false)
	var packet: Array = cargo.packet()
	item.body.position = Vector2.ZERO
	cargo.restore(packet)
	check(item.body.position==packet[0][0],"network object pose restore")
	game.data.zones = [{"kind":"boost","x":0,"y":0,"w":1920,"h":1080,"rotation":90,"acceleration":1200,"targets":4}]
	item.body.velocity = Vector2.ZERO
	cargo.tick(1.0/60)
	check(item.body.velocity.x>0,"BOOST targets objects")
	a.velocity = Vector2.ZERO
	game.Zones.before(game,0,1.0/60)
	a.accelerate(1.0/60)
	check(a.velocity==Vector2.ZERO,"object-only BOOST excludes players")
	var collapse_items = game.editor.SAMPLE.duplicate(true)
	collapse_items[0] = {"kind":"collapse","x":0,"y":840,"w":1920,"h":240,"fall_delay":0.8,"restore_delay":1.0}
	collapse_items.append({"kind":"object","x":600,"y":740,"w":60,"h":60,"gravity":true,"parts":[{"kind":"block","x":0,"y":0,"w":60,"h":60}]})
	game.start_custom(collapse_items)
	await frames(4)
	game.set_physics_process(false)
	var tile = game.collapsing[0]
	tile.time = -1
	for actor in game.actors: actor.position = Vector2(actor.position.x,200)
	for i in 50:
		game.cargo.tick(1.0/60)
		game.update_collapse(1.0/60)
		await physics_frame
	check(tile.time>=0 or tile.down,"object triggers neutral collapse board")
	tile.team = 0
	tile.time = -1
	tile.down = false
	for i in 4:
		game.update_collapse(1.0/60)
		await physics_frame
	check(tile.time<0,"object does not trigger colored collapse board")
	# Build through the actual editor multi-selection operation.
	var ed = game.editor
	ed.enter()
	ed.items = items.slice(0,4).duplicate(true)
	ed.items.append({"kind":"block","x":500,"y":700,"w":60,"h":60})
	ed.items.append({"kind":"boost","x":500,"y":700,"w":60,"h":60,"targets":4})
	ed.select_tool(0)
	ed.selected = [4,5]
	ed.group_selection()
	check(ed.items[-1].kind=="object" and ed.items[-1].parts.size()==2,"editor multi-select grouping")
	check(ed.modal!=null,"editor object properties open")
	await capture("carry_object_properties")
	ed.close_modal()
	ed.select_tool(25)
	check(ed.colors.all(func(b): return not b.visible),"target buttons do not cover rule tool")
	await capture("carry_rule_tools")
	ed.select_tool(13)
	ed.boost_dialog({})
	await capture("carry_boost_targets")
	ed.close_modal()
	# Properties and component restrictions must survive runtime compilation.
	var detailed = game.editor.SAMPLE.duplicate(true)
	detailed.append({"kind":"object","x":600,"y":550,"w":200,"h":100,"gravity":false,"pickable":false,"parts":[{"kind":"block","x":0,"y":0,"w":40,"h":40,"color":0},{"kind":"platform","x":100,"y":50,"w":100,"h":20,"rotation":90}]})
	game.start_custom(detailed)
	game.set_physics_process(false)
	var specific = game.cargo.objects[0]
	check(specific.solids[0].collision_layer==4 and specific.solids[1].get_child(0).one_way_collision and specific.solids[1].get_child(0).rotation>1.5,"component color and one-way orientation preserved")
	check(specific.body.get_child_count()==2 and specific.body.get_child(0).shape.size==Vector2(40,40),"compound collision follows parts")
	var fixed_position: Vector2 = specific.body.position
	for i in 4:
		game.cargo.tick(1.0/60)
		await physics_frame
	check(specific.body.position==fixed_position,"gravity can be disabled")
	game.actors[0].position = Vector2(550,590)
	game.actors[0].keys = game.Player.DOWN|game.Player.HOOK
	game.cargo.interact()
	check(specific.holder==-1,"unpickable attribute honored")
	detailed[-1].pickable = true
	detailed[-1].passable = true
	game.start_custom(detailed)
	game.set_physics_process(false)
	specific = game.cargo.objects[0]
	check(specific.solids.all(func(w): return w.collision_layer==0) and (specific.body.collision_mask&2)==0,"player pass-through covers every solid component")
	var nested = detailed.duplicate(true)
	nested[-1].passable = false
	nested[-1].parts = [{"kind":"object","x":0,"y":0,"w":200,"h":100,"passable":true,"gravity":false,"parts":[{"kind":"block","x":0,"y":0,"w":40,"h":40}]}]
	var nested_doc := Maps.decode(Maps.encode(nested))
	check(not nested_doc.has("error"),"nested object saves")
	game.start_custom(nested_doc.items)
	game.set_physics_process(false)
	check(game.cargo.objects[0].solids[0].collision_layer==0 and not game.cargo.objects[0].body.get_child(0).disabled,"nested pass-through does not remove physical shape")
	game.cargo.objects[0].source.parts[0].pickable = false
	check(not game.cargo.pickable(game.cargo.objects[0].source),"nested unpickable component limits the whole object")
	var blockers = game.editor.SAMPLE.duplicate(true)
	blockers.append({"kind":"block","x":330,"y":690,"w":160,"h":40})
	blockers.append({"kind":"object","x":450,"y":770,"w":60,"h":70,"gravity":true,"parts":[{"kind":"block","x":0,"y":0,"w":60,"h":70}]})
	game.start_custom(blockers)
	game.set_physics_process(false)
	game.actors[0].position = Vector2(360,840)
	game.actors[0].keys = game.Player.DOWN|game.Player.HOOK
	game.cargo.interact()
	check(game.cargo.objects[0].holder==-1,"ceiling prevents embedded pickup")
	var before: Array = game.custom.objects.duplicate(true)
	game.load_level(0)
	check(game.data.land.size()==3 and game.custom.objects==before,"retry rebuilds without duplicate components or changing authored map")
	var dual = game.editor.SAMPLE.duplicate(true)
	dual[1].x = 160
	dual[2].x = 1200
	for x in [250,1290]:
		dual.append({"kind":"object","x":x,"y":770,"w":60,"h":70,"gravity":false,"parts":[{"kind":"block","x":0,"y":0,"w":60,"h":70}]})
	game.start_custom(dual)
	game.set_physics_process(false)
	for actor in game.actors: actor.keys = game.Player.DOWN|game.Player.HOOK
	game.cargo.interact()
	check(game.cargo.objects[0].holder==0 and game.cargo.objects[1].holder==1,"both players carry independent objects simultaneously")
	var no_gravity = game.editor.SAMPLE.duplicate(true)
	no_gravity.append({"kind":"object","x":400,"y":400,"w":100,"h":100,"gravity":false,"parts":[{"kind":"rules","x":0,"y":0,"w":100,"h":100,"rules":{"wave_force":150},"target":-1}]})
	var only_zone := Maps.decode(Maps.encode(no_gravity))
	game.start_custom(only_zone.items)
	game.set_physics_process(false)
	check(game.cargo.objects[0].body.get_child_count()==0 and game.cargo.objects[0].body.collision_layer==0 and game.data.land.size()==1 and game.data.zones.size()==1,"zone-only movable object retains a region without adding player terrain")
	print("FAILURES ",failures)
	game.soundtrack.shutdown()
	OS.delay_msec(180)
	await process_frame
	quit(failures)
