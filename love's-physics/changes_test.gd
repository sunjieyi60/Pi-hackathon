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
	game.actors[0].position=Vector2(1350,1260)
	game.actors[1].position=Vector2(1460,1260)
	await frames(2)
	Input.action_press("blue_hook")
	Input.action_press("hook")
	await frames(2)
	Input.action_release("blue_hook")
	Input.action_release("hook")
	check(not game.ropes[0].is_empty() and not game.ropes[1].is_empty(),"two ropes")
	check(game.ropes[0].pin==game.ropes[1].pin,"shared anchor")
	await frames(8)
	Input.action_press("blue_hook")
	await frames(2)
	Input.action_release("blue_hook")
	check(game.ropes[0].is_empty() and not game.ropes[1].is_empty(),"independent release")
	var items=game.editor.SAMPLE.duplicate(true)
	items.append({"kind":"collapse","x":600,"y":660,"w":200,"h":40,"fall_delay":0.2,"restore_delay":0.3})
	items.append({"kind":"lesson","x":500,"y":450,"text":"标题","content":"正文","radius":500,"dx":0,"dy":200,"who":-1,"rule":0,"actions":[0,1,2,3,4,5],"roles":[0,1,2,3,0,1]})
	var doc=game.Maps.decode(game.Maps.encode(items))
	check(not doc.has("error"),"extended map round trip")
	game.start_custom(doc.items)
	game.actors[0].position=Vector2(690,660)
	await frames(20)
	check(game.collapsing[0].down and game.actors[0].position.y>660,"collapse and fall")
	game.actors[0].position=Vector2(690,690)
	game.actors[0].remaining=5
	game.actors[0].energy=5
	await frames(30)
	check(game.collapsing[0].down,"blocked restore")
	game.actors[0].position=Vector2(300,840)
	await frames(4)
	check(not game.collapsing[0].down,"restore")
	var binding=game.art.binding(game.art.active_lesson(game.data.lessons[0]))
	check(not "角色" in binding and not "小蓝" in binding and not "小红" in binding and binding.split("　").size()==6,"keys without role labels")
	game.transition(0)
	await frames(12)
	check(game.dying and not game.actors[0].visible,"death burst")
	await frames(90)
	check(game.mode==game.Mode.PLAY and game.actors[0].visible,"death restart")
	game.load_chapter(2)
	game.data.springs = [[300,1380,-1,1180,0,true]]
	game.spring_timers.resize(1)
	game.spring_timers[0] = 0.0
	game.actors[0].position=Vector2(337,1380)
	game.actors[0].velocity=Vector2(600,0)
	game.spring(0)
	check(game.actors[0].velocity.y< -1100 and absf(game.actors[0].velocity.x-168)<1,"spring wide contact and retained momentum")
	game.editor.enter()
	game.editor.lesson_dialog(doc.items[-1],false)
	await frames(2)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/new_lesson.png")
	var enlarged = game.Maps.decode(game.Maps.encode(game.editor.SAMPLE+[{"kind":"spring","x":650,"y":840,"color":-1,"power":1200,"w":200,"h":60},{"kind":"spike","x":1100,"y":840,"color":-1,"w":240,"h":100}]))
	check(not enlarged.has("error"),"size serialization")
	var wide = game.Maps.build(enlarged.items)
	check(wide.springs[0][6]==200 and wide.spikes[0][5]==100,"runtime sizes")
	check(game.Maps.hit(wide.spikes[0],0,Rect2(1000,800,12,12)),"wide spike hit")
	check(not game.Maps.hit([1100,840,-1,0],0,Rect2(1000,800,12,12)),"default spike clear")
	game.start_custom(enlarged.items)
	game.actors[0].position = Vector2(745,840)
	game.actors[0].velocity = Vector2.ZERO
	game.spring(0)
	check(game.actors[0].velocity.y< -1100,"wide spring trigger")
	game.editor.enter()
	game.editor.restore(enlarged.items,"sized")
	game.editor.selected = [game.editor.items.size()-1]
	game.editor.sync_inspector()
	check(game.editor.coordinates[2].text=="240" and game.editor.coordinates[3].text=="100","size inspector")
	print("FAILURES ",failed)
	quit(failed)
