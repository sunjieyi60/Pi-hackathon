extends SceneTree
const Schema = preload("res://chat_schema.gd")
const Maps = preload("res://map_format.gd")
var game
var failed := 0
func _initialize():
	set_meta("test_input",true)
	call_deferred("run")
func frames(n: int):
	for i in n: await physics_frame
func check(ok: bool,label: String):
	if not ok: failed += 1
	print("PASS " if ok else "FAIL ",label)
func run():
	create_timer(20).timeout.connect(func(): print("FAIL timeout");quit(1))
	change_scene_to_file("res://main.tscn")
	await frames(5)
	game = current_scene
	var ed = game.editor
	ed.enter()
	ed.restore(ed.SAMPLE.duplicate(true),"chat fixture",Vector2(1920,1080),"",0,"")
	ed.select_tool(24)
	check(ed.palette_kind()=="chat" and ed.buttons[24].visible,"chat point tool in editor")
	var item := Schema.fresh(700,700)
	ed.chat_editor.open(ed,item,true)
	var ui = ed.chat_editor
	ui.name_field.text = "站这里说两句"
	ui.set_words("等等，我还没站稳。",0)
	ui.set_speaker(2,0)
	ui.add_line()
	ui.set_words("好，那我等你。",2)
	ui.move_line(2,-1)
	ui.remove_line(2)
	ui.trigger.select(0)
	ui.who.select(3)
	ui.radius.get_line_edit().grab_focus()
	ui.radius.get_line_edit().text = "180"
	ui.apply()
	await frames(2)
	check(ed.modal==null and ed.items.size()==5,"apply new conversation commits item and closes modal")
	var saved: Dictionary = ed.items[-1].duplicate(true)
	check(saved.radius==180,"typed radius commits without Enter or focus loss")
	check(saved.kind=="chat" and saved.who==2 and saved.lines.size()==2 and saved.lines[0].speaker==2,"editor saves participant and reordered lines")
	var encoded := Maps.encode(ed.items,ed.extent,ed.scenery,ed.floating,ed.bg)
	var decoded := Maps.decode(encoded)
	check(not decoded.has("error") and decoded.items[-1]==saved,"JSON round trip retains all conversation fields: "+str(decoded.get("error","OK")))
	if decoded.has("error"):
		print(saved)
		quit(1)
		return
	check(Maps.check(decoded.items)=="","chat point needs no physical platform support")
	ed.lesson_dialog(ed.items[-1],false)
	check(ui.radius.value==180,"reopened editor shows typed radius")
	ui.radius.get_line_edit().text = "220"
	ui.apply()
	check(ed.items[-1].radius==220,"existing point saves manually edited radius")
	ed.lesson_dialog(ed.items[-1],false)
	ui.name_field.text = "交互后再说"
	ui.trigger.select(Schema.TRIGGERS.find("grasp"))
	ui.trigger_changed(ui.trigger.selected)
	ui.scope.select(1)
	ui.who.select(0)
	ui.once.button_pressed = false
	ui.cooldown.get_line_edit().text = "7"
	ui.seconds.get_line_edit().text = "3.7"
	ui.apply()
	await frames(2)
	check(ed.modal==null and ed.items[-1].trigger=="grasp" and not ed.items[-1].once and ed.items[-1].cooldown==7,"editing existing point saves event and repeat settings")
	var edited: Dictionary = ed.items[-1].duplicate(true)
	check(is_equal_approx(edited.seconds,3.7),"typed duration commits without Enter")
	ed.undo()
	check(ed.items[-1].trigger=="point","dialogue edit participates in undo")
	ed.redo()
	check(ed.items[-1]==edited,"dialogue edit participates in redo")
	var folder := "/tmp/physics-chat-editor-test"
	DirAccess.make_dir_recursive_absolute(folder)
	ed.directory = folder
	ed.file_name = "会话存读测试"
	ed.field.text = ed.file_name
	ed.save_map()
	var disk := Maps.decode(FileAccess.get_file_as_string(folder.path_join(ed.file_name+".json")))
	check(not disk.has("error") and disk.items[-1]==edited,"editor saves conversation to actual JSON file")
	ed.lesson_dialog(ed.items[-1],false)
	ui.set_words("取消时不要保存这句。",0)
	ed.close_modal()
	check(ed.items[-1]==edited,"cancel discards unsaved dialogue edits")
	ed.selected = [ed.items.size()-1]
	ed.copy_selected()
	ed.paste(true)
	check(ed.items.size()==6 and ed.items[-1].id!=ed.items[-2].id,"copy creates independent stable dialogue ID")
	check(ed.items[-1].lines==ed.items[-2].lines,"copy preserves conversation text")
	var invalid: Array = ed.SAMPLE.duplicate(true)
	var bad := Schema.fresh(600,700)
	bad.lines[0].text = ""
	invalid.append(bad)
	check(Maps.decode(Maps.encode(invalid)).has("error"),"empty dialogue rejected")
	bad.lines[0].text = "有内容"
	bad.lines[0].speaker = 9
	check(Maps.decode(Maps.encode(invalid)).has("error"),"unknown speaker rejected")
	bad.lines[0].speaker = 0
	bad.trigger = "execute_code"
	check(Maps.decode(Maps.encode(invalid)).has("error"),"unknown interaction rejected")
	bad.trigger = "point"
	invalid.append(bad.duplicate(true))
	var duplicate: Dictionary = Maps.decode(Maps.encode(invalid))
	check(not duplicate.has("error") and Maps.check(duplicate.items).contains("ID"),"duplicate IDs rejected by map validation")
	var point := Schema.fresh(700,700)
	point.who = 2
	point.radius = saved.radius
	var event := Schema.fresh(700,700)
	event.id = "grasp_local"
	event.trigger = "grasp"
	event.radius = 150
	event.lines = [{"speaker":2,"text":"我接住了。"},{"speaker":3,"text":"那我上来。"}]
	game.start_custom(ed.SAMPLE.duplicate(true)+[point,event])
	game.set_physics_process(false)
	game.chat.new_visit()
	game.actors[0].position = Vector2(700,700)
	game.actors[1].position = Vector2(1200,700)
	game.chat.scan_points()
	check(game.chat.waiting.is_empty(),"both-participant point waits for partner")
	game.actors[1].position = Vector2(890,700)
	game.chat.scan_points()
	check(game.chat.waiting.is_empty(),"outside edited radius does not trigger")
	game.actors[1].position = Vector2(870,700)
	game.chat.scan_points()
	check(game.chat.waiting.size()==1,"both arrivals trigger one group")
	game.chat.scan_points()
	check(game.chat.waiting.size()==1,"remaining inside does not retrigger")
	game.chat.new_visit()
	game.actors[0].position = Vector2(1200,700)
	game.achievements.event("grasp",0)
	check(game.chat.waiting.is_empty(),"interaction outside local scope ignored")
	game.actors[0].position = Vector2(700,700)
	game.actors[1].position = Vector2(760,700)
	game.achievements.event("grasp",1)
	check(game.chat.waiting.size()==1 and game.chat.waiting[0].lines[0].speaker==1,"custom map interaction binds actual actor")
	game.chat.new_visit()
	event.once = false
	event.cooldown = 3
	game.data.chats = [event]
	game.chat.request("grasp",0)
	game.chat.waiting.clear()
	game.chat.request("grasp",0)
	check(game.chat.waiting.is_empty(),"repeat interval blocks immediate replay")
	game.chat.age += 4
	game.chat.request("grasp",0)
	check(game.chat.waiting.size()==1,"repeat enabled scene plays after interval")
	game.chat.reset_view()
	check(game.chat.seen.has(event.id),"checkpoint reset preserves once or cooldown history")
	for n in range(1,9):
		var data: Dictionary = game.chapter_data(n)
		check(data.chats.size() in [2,3],"main map has editable JSON conversations %d"%n)
	game.title()
	print("Results: ",failed," failed")
	quit(1 if failed>0 else 0)
