extends SceneTree

var failed := 0
var ed

func _initialize():
	set_meta("test_input",true)
	call_deferred("run")

func check(ok: bool,label: String):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failed += 1

func pinch(at: Vector2,factor: float):
	var event := InputEventMagnifyGesture.new()
	event.position = ed.get_global_transform_with_canvas()*at
	event.factor = factor
	root.push_input(event,true)

func swipe(at: Vector2,delta: Vector2):
	var event := InputEventPanGesture.new()
	event.position = ed.get_global_transform_with_canvas()*at
	event.delta = delta
	root.push_input(event,true)

func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	for i in 5: await physics_frame
	ed = current_scene.editor
	ed.enter()
	for i in 2: await process_frame
	var at: Vector2 = ed.BOARD.position+Vector2(430,370)
	var initial: float = ed.zoom
	var anchor: Vector2 = (at-ed.BOARD.position-ed.pan)/ed.zoom
	var history: int = ed.history.size()
	var items: Array = ed.items.duplicate(true)
	pinch(at,1.25)
	check(is_equal_approx(ed.zoom,initial*1.25),"viewport dispatches native pinch to editor")
	check(((at-ed.BOARD.position-ed.pan)/ed.zoom).is_equal_approx(anchor),"pinch preserves map point beneath cursor")
	pinch(at,0.8)
	check(is_equal_approx(ed.zoom,initial),"inverse pinch restores zoom")
	var old_pan: Vector2 = ed.pan
	swipe(at,Vector2(2,-3))
	check(ed.pan.is_equal_approx(old_pan-Vector2(2,-3)),"two finger swipe uses one to one movement")
	check(is_equal_approx(ed.zoom,initial),"swipe does not zoom")
	check(ed.items==items and ed.history.size()==history,"gestures do not edit map or undo history")
	old_pan = ed.pan
	pinch(Vector2(300,980),1.5)
	swipe(Vector2(300,980),Vector2.ONE)
	check(ed.pan==old_pan and is_equal_approx(ed.zoom,initial),"outside canvas ignores gestures")
	ed.make_modal()
	pinch(at,1.5)
	swipe(at,Vector2.ONE)
	check(ed.pan==old_pan and is_equal_approx(ed.zoom,initial),"dialog blocks background gestures")
	ed.close_modal()
	ed.dragging = true
	pinch(at,1.5)
	swipe(at,Vector2.ONE)
	check(ed.pan==old_pan and is_equal_approx(ed.zoom,initial),"object drag blocks gestures")
	ed.dragging = false
	pinch(at,10000)
	check(is_equal_approx(ed.zoom,4.0),"pinch upper zoom limit")
	pinch(at,0.000001)
	check(is_equal_approx(ed.zoom,0.008),"pinch lower zoom limit")
	pinch(at,0.0)
	check(is_equal_approx(ed.zoom,0.008),"invalid factor ignored")
	ed.zoom = initial
	ed.pan = old_pan
	var wheel := InputEventMouseButton.new()
	wheel.position = ed.get_global_transform_with_canvas()*at
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	root.push_input(wheel,true)
	check(is_equal_approx(ed.zoom,initial*current_scene.editor_zoom),"existing mouse wheel zoom retained")
	ed.zoom = 1.0
	ed.pan = Vector2(-100,-100)
	old_pan = ed.pan
	swipe(at,Vector2(10000,10000))
	check(ed.pan.distance_to(old_pan)<=64.01,"large gesture cannot jump more than 64 pixels")
	for i in 100: swipe(at,Vector2(10000,10000))
	check(ed.pan.is_equal_approx(ed.bounded_pan(Vector2(-1e9,-1e9))),"repeated momentum stops at far map edges")
	for i in 100: swipe(at,Vector2(-10000,-10000))
	check(ed.pan.is_equal_approx(Vector2(96,96)),"opposite momentum stops at near map edges")
	old_pan = ed.pan
	swipe(at,Vector2(4,3))
	check(ed.pan.is_equal_approx(old_pan-Vector2(4,3)),"reversing at edge responds immediately")
	ed.fit_map()
	for i in 100: swipe(at,Vector2(10000,10000))
	var map_rect := Rect2(ed.pan,ed.extent*ed.zoom)
	check(map_rect.intersects(Rect2(Vector2.ZERO,ed.BOARD.size)),"fit view cannot be panned completely off map")
	print("FAILURES ",failed)
	current_scene.soundtrack.shutdown()
	for voice in current_scene.audio.voices: voice.stop()
	await process_frame
	OS.delay_msec(180)
	quit(failed)
