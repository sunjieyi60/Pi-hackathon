extends SceneTree
var game
var failures := 0
const Maps = preload("res://map_format.gd")
const Zones = preload("res://zones.gd")
func check(ok: bool,text: String):
	print("PASS " if ok else "FAIL ",text)
	if not ok: failures += 1
func frames(n: int):
	for i in n: await physics_frame
func _initialize():
	set_meta("test_input",true)
	call_deferred("run")
func capture(file: String):
	if not OS.get_cmdline_user_args().has("visual"): return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/"+file+".png")

func run():
	change_scene_to_file("res://main.tscn")
	await frames(5)
	game = current_scene
	game.set_physics_process(false)
	var items = game.editor.SAMPLE.duplicate(true)
	items.append({"kind":"rules","x":80,"y":600,"w":400,"h":240,"target":0,"rules":{"wave_force":200.0,"recoil_ratio":25.0,"speed":150.0}})
	items.append({"kind":"rules","x":81,"y":600,"w":398,"h":240,"target":-1,"rules":{"wave_radius":120.0}})
	items.append({"kind":"boost","x":600,"y":600,"w":120,"h":240,"rotation":37.5,"acceleration":1234.5})
	var doc := Maps.decode(Maps.encode(items))
	check(not doc.has("error") and doc.items[-1].rotation==37.5 and doc.items[-1].acceleration==1234.5,"round trip fractional BOOST and per-character rules")
	check(Maps.check(doc.items)=="","zones may overlap terrain and each other")
	var bad = items.duplicate(true)
	bad[-2].rules.gravity = -1
	check(Maps.decode(Maps.encode(bad)).has("error"),"invalid rule rejected")
	bad = items.duplicate(true)
	bad[-1].acceleration = -1
	check(Maps.decode(Maps.encode(bad)).has("error"),"invalid acceleration rejected")
	game.start_custom(doc.items)
	await frames(3)
	var a = game.actors[0]
	var b = game.actors[1]
	for i in 2: Zones.before(game,i,1.0/60)
	check(Zones.value(a,"wave_force",100)==200 and Zones.value(b,"wave_force",100)==100,"rules target only selected character")
	check(Zones.value(a,"wave_radius",100)==120 and Zones.value(b,"wave_radius",100)==120,"overlap merges distinct properties")
	game.update_rule_readouts()
	check(game.rule_readouts[0].visible and game.rule_readouts[0].text.contains("200%") and not game.rule_readouts[1].text.contains("200%"),"colored corner readouts show actual changes")
	check(game.rule_readouts[0].get_theme_color("font_color")==game.BLUE and game.rule_readouts[1].get_theme_color("font_color")==game.PINK,"readout colors distinguish characters")
	game.ui.veil.color.a = 0
	await capture("region_rules_hud")
	game.send_wave(0)
	var expected: float = game.wave_force*2*(1.0-160/(game.wave_radius*1.2))
	check(absf(b.velocity.x-expected)<0.01 and absf(a.velocity.x+expected*game.recoil_ratio*0.25)<0.01,"regional wave strength and recoil used in real impulse")
	a.position = Vector2(800,840)
	Zones.before(game,0,1.0/60)
	check(a.rule_scales.is_empty(),"leaving restores defaults")
	game.update_rule_readouts()
	check(not game.rule_readouts[0].visible,"leaving clears readout")
	a.position = Vector2(650,800)
	a.velocity = Vector2.ZERO
	Zones.before(game,0,1.0/60)
	a.accelerate(0.1)
	var expected_vector := Vector2.UP.rotated(deg_to_rad(37.5))*123.45
	check(a.velocity.distance_to(expected_vector)<0.01,"arbitrary direction and acceleration affect physics")
	check(Zones.motif("boost",37.5)!=null,"BOOST arrows support fractional rotation")
	game.data.zones = [{"kind":"boost","x":600,"y":600,"w":120,"h":240,"acceleration":222.0}]
	a.velocity = Vector2.RIGHT*100
	Zones.before(game,0,1.0/60)
	a.accelerate(0.1)
	check(absf(a.velocity.x-122.2)<0.01,"follow direction uses chosen acceleration")
	game.data.zones[0].acceleration = 0.0
	Zones.before(game,0,1.0/60)
	a.accelerate(0.1)
	check(absf(a.velocity.x-122.2)<0.01,"zero acceleration adds no speed")
	game.start_custom(doc.items)
	var ed = game.editor
	ed.items = doc.items.duplicate(true)
	ed.enter()
	ed.select_tool(25)
	check(ed.palette_kind()=="rules","editor rule tool available")
	ed.select_tool(0)
	ed.selected = [ed.items.size()-3]
	ed.sync_inspector()
	ed.lesson_dialog(ed.selected_item(),false)
	check(ed.modal!=null,"editor opens rule properties")
	await capture("region_rules_editor")
	ed.close_modal()
	ed.selected = [ed.items.size()-1]
	ed.sync_inspector()
	ed.lesson_dialog(ed.selected_item(),false)
	check(ed.modal!=null and ed.boost_angle==37.5,"editor opens BOOST properties and retains angle")
	await capture("region_boost_editor")
	ed.close_modal()
	await frames(3)
	print("FAILURES ",failures)
	quit(failures)
