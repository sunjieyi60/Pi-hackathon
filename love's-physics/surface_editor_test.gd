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
	var ed=game.editor
	ed.enter()
	ed.restore(ed.SAMPLE.duplicate(true)+[{"kind":"block","x":613,"y":537,"w":207,"h":73}],"snap")
	ed.zoom=1
	ed.snap=true
	check(ed.snap_point(Vector2(618,540))==Vector2(613,537),"off grid surface priority")
	check(ed.snap_point(Vector2(300,300))==Vector2(300,300).snapped(Vector2.ONE*game.editor_snap),"grid fallback")
	var correction=ed.snap_rect(Rect2(407,540,200,70),[],"block")
	check(correction.x==6 and correction.y == 0,"rectangle surfaces")
	ed.selected=[4]
	ed.raw_anchor=Vector2(613,537)
	ed.raw_cursor=Vector2(613,537)
	check(ed.group_delta()==Vector2.ZERO,"ignore self")
	ed.snap=false
	check(ed.snap_point(Vector2(618,540))==Vector2(618,540),"disabled snap")
	ed.snap=true
	ed.items.append({"kind":"decor","x":900,"y":600,"w":180,"h":80,"skin":"sky_tree"})
	ed.select_tool(0)
	ed.selected=[5]
	ed.sync_inspector()
	var center=ed.Maps.bounds(ed.items[5]).get_center()
	ed.turn()
	check(ed.items[5].rotation==90 and ed.items[5].w==80 and ed.Maps.bounds(ed.items[5]).get_center()==center,"rotate decor around center")
	var doc=game.Maps.decode(game.Maps.encode(ed.items))
	check(not doc.has("error") and doc.items[5].rotation==90,"rotation saved")
	ed.play()
	await frames(5)
	check(game.mode==game.Mode.PLAY,"rotated map playable")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/rotated_decor.png")
	print("FAILURES ",failed)
	quit(failed)
