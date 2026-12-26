extends Control

var narration := {}
var chat_editor := preload("res://chat_editor.gd").new()
const Maps = preload("res://map_format.gd")
const PAPER := Color("faf9f6")
const INK := Color("393e4b")
const ACCENT := Color("345db6")
const BOARD := Rect2(340,144,1152,810)
const SCALE := 0.6
const Tiles = preload("res://tile_library.gd")
const Valley = preload("res://valley.gd")
var palette := preload("res://palette.gd").new()
var flat_drag := false
var flat := 0
var flat_slider := HSlider.new()
var flat_label: Label
var edit_lesson: Button
var group_button: Button
var selected_skin := ""
var scenery := ""
var bg := ""
var brush := ""
var zone_page := false
var boost_angle := -1.0
var boost_acceleration := -1.0
var boost_targets := 7
const BOOST_ANGLES := [-1,0,90,180,270]
var directions := []
var direction_title: Label
var zone_help := Control.new()
var power_label: Label
var base_tab: Button
var zone_tab: Button
var swatches := []
var target_tint := -1
const Worlds = preload("res://worlds.gd")
var floating := 0
var lock_background := false
var grid := true
var snap := true
var raw_cursor := Vector2.ZERO
var raw_anchor := Vector2.ZERO
var animate_grass := true
var wind := 0.0
var source_tiles := []
var templates_dir := "user://templates"
const COLORS := [Color("4389f9"),Color("ff648a"),Color("677182")]
var tools := ["移动"] + Maps.NAMES.slice(0,8) + ["橡皮擦","平台","装饰","背景"] + Maps.NAMES.slice(11,Maps.NAMES.size()-1)
const SAMPLE := [
	{"kind":"block","x":0,"y":840,"w":1920,"h":240},
	{"kind":"blue_spawn","x":160,"y":840},{"kind":"pink_spawn","x":320,"y":840},
	{"kind":"goal","x":1680,"y":840}]
var directory := "user://maps"
var browser_actions := []
var items := SAMPLE.duplicate(true)
var extent := Maps.DEFAULT_SIZE
var zoom := SCALE
var pan := Vector2.ZERO
var pan_start := Vector2.ZERO
var panning := false
var canvas := Control.new()
var selected := []
var clipboard := []
var history := []
var future := []
var tool := 1
var tint := -1
var power := 0
var angle := 0
var rotate_button: Button
var strength := LineEdit.new()
var paths := preload("res://spring_path.gd").new()
var properties := Control.new()
var coordinates := []
var property_labels := []
var selection_title: Label
var draft_power := false
var manual := false
var file_name := ""
var saved := Maps.encode(SAMPLE)
var field: LineEdit
var status: Label
var buttons := []
var colors := []
var powers := []
var dragging := false
var anchor := Vector2.ZERO
var cursor := Vector2.ZERO
var moving := -1
var resizing := false
var over := false
var modal: ColorRect
var in_browser := false
var testing := false
var game

func _ready():
	game = get_parent().get_parent()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	DirAccess.make_dir_recursive_absolute(directory)
	DirAccess.make_dir_recursive_absolute(templates_dir)
	canvas.position = BOARD.position
	canvas.size = BOARD.size
	canvas.texture_filter = TEXTURE_FILTER_NEAREST
	canvas.clip_contents = true
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.draw.connect(draw_map)
	for spec in [["地图尺寸",40,size_dialog],["适配 (F)",202,fit_map],["主线地图",364,story_list],["世界模板",526,ask_template],["存为模板",688,save_template],["编辑器设置",850,settings]]:
		var b := button(self,spec[0],spec[1],101,152,spec[2])
		b.add_theme_font_size_override("font_size",22)
		b.size.y = 37
	label(self,"地图编辑器",40,32,265,40)
	field = LineEdit.new()
	field.placeholder_text = "输入地图名"
	field.max_length = 36
	field.position = Vector2(308,28)
	field.size = Vector2(386,68)
	style(field,29)
	add_child(field)
	button(self,"新建",720,28,138,ask_new)
	button(self,"打开",872,28,138,open_list)
	button(self,"保存",1024,28,138,save_map)
	button(self,"校验",1176,28,138,validate_map)
	button(self,"试玩",1328,28,216,play,true)
	button(self,"返回标题",1560,28,320,exit_editor)
	palette.attach(self)
	flat_label = label(palette,"",0,636,144,21)
	flat_slider.position = Vector2(140,633)
	flat_slider.size = Vector2(142,40)
	flat_slider.max_value = 100
	flat_slider.step = 1
	flat_slider.tooltip_text = "0% 原材质，100% 纯色轮廓"
	flat_slider.add_theme_color_override("font_color",INK)
	palette.add_child(flat_slider)
	flat_slider.value_changed.connect(change_flat)
	flat_slider.drag_started.connect(func(): flat_drag = true)
	flat_slider.drag_ended.connect(func(changed):
		flat_drag = false
		if changed: save_flat())
	edit_lesson = button(self,"编辑教学提示",1520,590,360,func(): lesson_dialog(selected_item(),false),true)
	edit_lesson.size.y = 58
	edit_lesson.hide()
	base_tab = button(self,"物件",1520,99,176,page.bind(false))
	zone_tab = button(self,"区域",1704,99,176,page.bind(true))
	for tab in [base_tab,zone_tab]:
		tab.add_theme_font_size_override("font_size",22)
		tab.size.y = 39
	for i in 2:
		var b := button(self,"背景色" if i==0 else "纯色笔刷",1020+i*236,101,220,choose_paint.bind(i))
		b.size.y = 37
		b.add_theme_font_size_override("font_size",21)
		b.draw.connect(draw_swatch.bind(b,i))
		swatches.append(b)
	var slots := [0,2,4,5,6,8,9,7,10,1,3,11,12,2,4,5,6,7,8,10,11,9,12,13,16,14]
	for i in tools.size():
		var slot: int = slots[i]
		var b := button(self,tools[i],1520+slot%2*184,144+floori(slot/2.0)*46,176,select_tool.bind(i))
		b.add_theme_font_size_override("font_size",23)
		b.size.y = 40
		if i<13:
			b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
			b.draw.connect(tool_symbol.bind(b,i))
		else:
			b.add_theme_font_size_override("font_size",21)
			b.size.y = 40
			if i==13: b.size.x = 360
			if i==18: b.text = "检查点"
		buttons.append(b)
	var narrator_button := button(self,"章节叙事",1704,512,176,func(): game.narration.edit(self))
	narrator_button.size.y = 40
	narrator_button.add_theme_font_size_override("font_size",21)
	group_button = button(self,"组合物体",1704,466,176,group_selection)
	group_button.size.y = 40
	group_button.add_theme_font_size_override("font_size",22)
	rotate_button = button(self,"旋转 ↑ (R)",1704,462,176,turn)
	rotate_button.add_theme_font_size_override("font_size",23)
	rotate_button.size.y = 46

	for i in 3:
		colors.append(button(self,["小蓝","小粉","双方"][i],1520+i*122,518,116,pick_color.bind(i)))
		colors[-1].size.y = 46
	power_label = label(self,"弹力   px/s",1520,580,175,24)
	strength.position = Vector2(1696,570)
	strength.size = Vector2(184,48)
	strength.alignment = HORIZONTAL_ALIGNMENT_CENTER
	strength.max_length = 5
	strength.text = str(int(game.center_launch))
	style(strength,26)
	add_child(strength)
	strength.text_changed.connect(func(_v): manual = true; draft_power = true; refresh())
	strength.text_submitted.connect(func(_v): apply_strength(); strength.release_focus())
	strength.focus_exited.connect(apply_strength)
	for i in 3:
		powers.append(button(self,["标准","较高","高"][i],1520+i*122,628,116,pick_power.bind(i)))
		powers[-1].size.y = 46
	strength.tooltip_text = "弹力 1–4000，回车确认"
	button(self,"撤销",1520,910,176,undo)
	button(self,"重做",1704,910,176,redo)
	properties.position = Vector2(1520,680)
	properties.size = Vector2(360,225)
	add_child(properties)
	selection_title = label(properties,"",0,0,360,22)
	for i in 4:
		var x := (i%2)*184
		var y := 38+floori(i/2.0)*55
		property_labels.append(label(properties,["X","Y","宽","高"][i],x,y+7,40,23))
		var field_ := LineEdit.new()
		field_.position = Vector2(x+40,y)
		field_.size = Vector2(136,48)
		style(field_,25)
		field_.text_submitted.connect(func(_v): apply_position())
		properties.add_child(field_)
		coordinates.append(field_)
	var apply := button(properties,"应用位置",0,150,360,apply_position)
	apply.size.y = 54
	properties.hide()
	status = label(self,"",40,994,1830,24)
	direction_title = label(self,"加速方向　·　R 切换",1520,558,360,24)
	for i in BOOST_ANGLES.size():
		var b := button(self,["跟随","↑","→","↓","←"][i],1520+(0 if i==0 else 96+(i-1)*68),588,88 if i==0 else 60,pick_direction.bind(BOOST_ANGLES[i]))
		b.size.y = 38
		directions.append(b)
	zone_help.position = Vector2(34,144)
	zone_help.size = Vector2(284,810)
	zone_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(zone_help)
	label(zone_help,"区域规则",0,0,270,29)
	for i in 6:
		var y := 74+i*119
		var head := label(zone_help,tools[13+i] if i<5 else "CHECKPOINT",0,y,280,24)
		if i<5: head.add_theme_color_override("font_color",Color(game.Zones.COLORS[Maps.ZONES[i]]))
		var note := label(zone_help,["持续加速，离开停止施力\n可跟随移动或固定方向","小粉触碰死亡\n小蓝可以通过","小蓝触碰死亡\n小粉可以通过","仅小粉可释放\n坚定不移和奉献","仅小蓝可释放\n坚定不移和奉献","双方经过才激活\n死亡后两人一同复活"][i],0,y+36,280,22)
		note.modulate.a = 0.82
	page(false)
	fit_map()
	refresh()

func page(zones: bool):
	zone_page = zones
	highlight(base_tab,not zones)
	highlight(zone_tab,zones)
	for i in buttons.size(): buttons[i].visible = i in [0,9] or (i>=13)==zones
	rotate_button.visible = not zones
	if tool not in [0,9] and (tool>=13)!=zones: select_tool(13 if zones else 1)
	else: refresh()

func draw_swatch(b: Button,i: int):
	var value := bg if i==0 else brush
	b.draw_rect(Rect2(10,8,22,22),Color(value) if value!="" else Color.WHITE)
	b.draw_rect(Rect2(10,8,22,22),INK,false,1)
	if value=="": b.draw_line(Vector2(10,30),Vector2(32,8),Color("dd5577"),2)

func choose_paint(index: int):
	var panel := make_modal()
	var value := bg if index==0 else brush
	label(panel,"地图背景色" if index==0 else "纯色笔刷　·　不改变生效对象",56,36,935,36)
	var picker := ColorPicker.new()
	picker.edit_alpha = false
	picker.presets_visible = false
	picker.sampler_visible = false
	picker.color = Color(value) if value!="" else Color("faf9f6" if index==0 else "444854")
	picker.position = Vector2(56,118)
	picker.size = Vector2(534,593)
	panel.add_child(picker)
	for i in 4:
		var c: Color = [COLORS[0],COLORS[1],Color("444854"),Color("faf9f6")][i]
		var b := button(panel,["小蓝","小粉","深灰","米白"][i],648,142+i*94,318,func(): picker.color=c)
		b.draw.connect(func(): b.draw_rect(Rect2(18,15,36,36),c))
	button(panel,"恢复默认",648,546,318,set_paint.bind(index,""))
	button(panel,"取消",58,740,300,close_modal)
	button(panel,"应用颜色",648,740,318,func(): set_paint(index,picker.color.to_html(false)),true)

func set_paint(index: int,value: String):
	close_modal()
	if index==0:
		commit(items,extent,value)
	else:
		brush = value
		selected_skin = ""
		if selected_item().get("kind","") in Maps.PAINT:
			change_selected({"paint":value,"skin":""})
		else: refresh()
	redraw()

func tool_symbol(b: Button,i: int):
	var c := Color.WHITE if tool==i or b.is_hovered() else INK
	var pos := Vector2(29,23)
	match i:
		0:
			for n in Maps.NORMALS:
				b.draw_line(pos,pos+n*16,c,3)
				for sign_ in [-1,1]: b.draw_line(pos+n*16,pos+n*9+n.orthogonal()*5*sign_,c,3)
		1:
			for v in [Vector2(-16,-12),Vector2(1,-12),Vector2(-16,1),Vector2(1,1)]:
				b.draw_rect(Rect2(pos+v,Vector2(15,11)),c)
		12:
			b.draw_circle(pos+Vector2(8,-8),5,c)
			b.draw_polyline(PackedVector2Array([pos+Vector2(-16,10),pos+Vector2(-6,-5),pos+Vector2(0,5),pos+Vector2(6,0),pos+Vector2(15,10)]),c,3)
		11:
			b.draw_circle(pos-Vector2(0,5),12,c)
			b.draw_line(pos,pos+Vector2(0,16),c,4)
		10:
			b.draw_line(pos+Vector2(-16,-8),pos+Vector2(16,-8),c,5)
			b.draw_dashed_line(pos+Vector2(-16,6),pos+Vector2(16,6),c,2,4)
		2,3:
			var tint_: Color = COLORS[i-2]
			b.draw_circle(pos-Vector2(0,6),8,tint_)
			b.draw_line(pos+Vector2(-11,10),pos+Vector2(11,10),tint_,8)
		4,5,6:
			var flag: Color = c if i==4 else COLORS[i-5]
			b.draw_line(pos+Vector2(-9,15),pos-Vector2(9,14),c,3)
			b.draw_colored_polygon(PackedVector2Array([pos-Vector2(8,14),pos+Vector2(15,-7),pos+Vector2(-8,2)]),flag)
		7:
			b.draw_polyline(PackedVector2Array([pos+Vector2(-14,13),pos+Vector2(12,6),pos-Vector2(12,2),pos+Vector2(12,-9)]),c,3,true)
			b.draw_line(pos-Vector2(15,13),pos+Vector2(15,-13),c,4)
		8:
			for x in [-10,6]:
				b.draw_colored_polygon(PackedVector2Array([pos+Vector2(x-7,11),pos+Vector2(x+1,-13),pos+Vector2(x+9,11)]),c)
		9:
			b.draw_line(pos+Vector2(-9,9),pos+Vector2(9,-9),c,15,true)
			b.draw_line(pos+Vector2(-14,15),pos+Vector2(15,15),c,3)

func selected_item() -> Dictionary:
	if tool==0 and selected.size()==1 and selected[0]>=0 and selected[0]<items.size(): return items[selected[0]]
	return {}

func sync_inspector():
	var t := selected_item()
	properties.visible = not t.is_empty()
	if not t.is_empty():
		selected_skin = t.get("skin","")
		flat = t.get("flat",0)
		selection_title.text = "选中 · "+Maps.NAMES[Maps.KINDS.find(t.kind)]
		for i in 4:
			var key = ["x","y","w","h"][i]
			coordinates[i].editable = (t.has(key) and not (t.kind=="object" and i>=2)) or (t.kind in ["spring","spike"] and i>=2)
			coordinates[i].visible = coordinates[i].editable
			property_labels[i].visible = coordinates[i].editable
			coordinates[i].text = str(t.get(key,(72 if i==2 else 36) if t.kind in ["spring","spike"] and i>=2 else "—"))
		if t.kind=="boost":
			boost_angle = t.get("rotation",-1)
			boost_acceleration = t.get("acceleration",-1)
			boost_targets = t.get("targets",7)
		if t.kind in ["platform","spring","spike","decor","background"]: angle = t.get("rotation",0)
		if t.kind in Maps.TERRAIN: target_tint = t.get("color",-1)
		elif t.has("color"): tint = t.color
		if t.kind in Maps.PAINT: brush = t.get("paint","")
		if t.kind=="spring":
			manual = t.get("fixed_power",false) or t.power not in Maps.POWERS
			power = Maps.POWERS.find(t.power)
			strength.text = str(t.power if manual else int(game.spring_speed(t.power)))
			draft_power = false
	rotate_button.text = "旋转 "+["↑","→","↓","←"][int(angle/90.0)]+" (R)"
	refresh()

func change_selected(update: Dictionary):
	if selected_item().is_empty(): return
	var keep := selected.duplicate()
	var next := items.duplicate(true)
	next[keep[0]].merge(update,true)
	for key in ["skin","paint"]:
		if next[keep[0]].get(key,"")=="" : next[keep[0]].erase(key)
	if not next[keep[0]].has("skin") or not next[keep[0]].get("flat",0): next[keep[0]].erase("flat")
	if commit(next): say("属性已更新　·　Ctrl + Z 撤销")
	selected = keep
	sync_inspector()

func apply_position():
	if selected_item().is_empty(): return
	var update := {}
	for i in 4:
		if not coordinates[i].editable: continue
		var value: String = coordinates[i].text
		if not value.is_valid_int() or (i>=2 and value.to_int()<20):
			say("坐标须为整数，宽高至少 20 像素",true)
			return
		if i>=2 and selected_item().kind in ["spring","spike"] and value.to_int()>2048:
			say("弹簧和尖刺的宽高上限为 2048 像素",true)
			return
		update[["x","y","w","h"][i]] = value.to_int()
	change_selected(update)
	for input in coordinates: input.release_focus()

func apply_strength():
	if not draft_power: return
	draft_power = false
	if not strength.text.is_valid_int() or strength.text.to_int()<1 or strength.text.to_int()>4000:
		say("请输入 1 到 4000 之间的整数弹力",true)
		sync_inspector()
		return
	if selected_item().get("kind")=="spring":
		change_selected({"power":strength.text.to_int(),"fixed_power":true})
	elif tool!=7: select_tool(7)

func pick_direction(value: float):
	boost_angle = value
	if tool==0 and selected_item().get("kind","")=="boost":
		var next := items.duplicate(true)
		var keep := selected.duplicate()
		if value<0: next[selected[0]].erase("rotation")
		else: next[selected[0]].rotation = value
		commit(next)
		selected = keep
		sync_inspector()
	else: refresh()

func turn():
	if palette_kind()=="boost":
		pick_direction(BOOST_ANGLES[(BOOST_ANGLES.find(boost_angle)+1)%5])
		return
	if zone_page and tool!=0: return
	angle = (angle+90)%360
	rotate_button.text = "旋转 "+["↑","→","↓","←"][int(angle/90.0)]+" (R)"
	if tool==0 and not selected.is_empty():
		var next := items.duplicate(true)
		var keep := selected.duplicate()
		for i in selected:
			if next[i].kind=="boost":
				var value: int = BOOST_ANGLES[(BOOST_ANGLES.find(next[i].get("rotation",-1))+1)%5]
				if value<0: next[i].erase("rotation")
				else: next[i].rotation=value
			elif next[i].kind in ["platform","spring","spike","decor","background"]:
				if next[i].kind in Maps.ART:
					var center := Maps.bounds(next[i]).get_center()
					var width: int = next[i].w
					next[i].w = next[i].h
					next[i].h = width
					next[i].x = roundi(center.x-next[i].w/2.0)
					next[i].y = roundi(center.y-next[i].h/2.0)
				var deg: int = (next[i].get("rotation",0)+90)%360
				if deg: next[i].rotation = deg
				else: next[i].erase("rotation")
		commit(next)
		selected = keep
		sync_inspector()
	else: select_tool(tool if tool in [7,8,10,11,12] else 7)
	redraw()

func configure(t: Dictionary):
	if not t.has("w"): t.w = 72
	if not t.has("h"): t.h = 36
	t.color = tint
	if angle: t.rotation = angle
	else: t.erase("rotation")
	if t.kind=="spring":
		t.power = strength.text.to_int() if manual else Maps.POWERS[power]
		if manual: t.fixed_power = true
		else: t.erase("fixed_power")

func style(c: Control,size: int):
	c.add_theme_font_override("font",game.ui.font)
	c.add_theme_font_size_override("font_size",size)
	c.add_theme_color_override("font_color",INK)
	if c is LineEdit:
		c.add_theme_color_override("caret_color",INK)
		c.add_theme_color_override("font_placeholder_color",Color("777f90"))
		c.add_theme_stylebox_override("normal",box(Color("edf0f4")))

func box(c: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(10)
	b.content_margin_left = 10
	b.content_margin_right = 10
	return b

func label(parent,text: String,x: int,y: int,w: int,size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.position = Vector2(x,y)
	l.size.x = w
	style(l,size)
	parent.add_child(l)
	return l

func button(parent,text: String,x: int,y: int,w: int,action: Callable,active := false) -> Button:
	var b := Button.new()
	b.text = text
	b.position = Vector2(x,y)
	b.size = Vector2(w,66)
	b.focus_mode = Control.FOCUS_NONE
	style(b,27)
	highlight(b,active)
	b.add_theme_stylebox_override("hover",box(Color("506798")))
	b.add_theme_stylebox_override("pressed",box(INK))
	b.add_theme_color_override("font_hover_color",Color.WHITE)
	b.mouse_entered.connect(func(): game.audio.ui("ui_hover"))
	b.pressed.connect(func(): game.audio.ui("ui_confirm"))
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func highlight(b: Button,active: bool,color := ACCENT):
	b.add_theme_stylebox_override("normal",box(color if active else Color("e9edf2")))
	b.add_theme_color_override("font_color",Color.WHITE if active else INK)

func refresh():
	var kind := palette_kind()
	var material := selected_skin!="" and kind!=""
	flat_label.visible = material
	flat_slider.visible = material
	palette.current.visible = not material
	flat_slider.set_value_no_signal(flat)
	flat_label.text = "纯色化 %d%%" % flat
	edit_lesson.visible = (kind in ["lesson","collapse","distance","rules","object","chat"] and tool==0) or kind=="boost"
	edit_lesson.position.y = 632 if kind=="boost" else 590
	edit_lesson.size.y = 42 if kind=="boost" else 58
	edit_lesson.text = "物体属性 / 拆分" if kind=="object" else "BOOST 属性" if kind=="boost" else "区域规则设置" if kind=="rules" else "距离阈值设置" if kind=="distance" else "坍塌时间设置" if kind=="collapse" else "编辑会话" if kind=="chat" else "编辑教学提示"
	var show_help := kind in Maps.EXTRAS or kind in Maps.ZONES or kind=="checkpoint" or (zone_page and kind=="")
	direction_title.visible = kind=="boost"
	for i in directions.size():
		directions[i].visible = kind=="boost"
		highlight(directions[i],BOOST_ANGLES[i]==boost_angle)
	rotate_button.visible = not zone_page and not show_help
	palette.visible = not show_help
	zone_help.visible = show_help
	group_button.visible = zone_page or selected.size()>1 or kind=="object"
	group_button.disabled = selected.is_empty()
	for control in colors: control.visible = kind in Maps.TARGETS+["collapse","distance"]
	for control in powers+[strength,power_label]: control.visible = kind=="spring"
	palette.refresh()
	for b in swatches: b.queue_redraw()
	for i in buttons.size(): highlight(buttons[i],tool==i)
	for i in 3:
		highlight(colors[i],i==posmod(target_tint if palette_kind() in Maps.TERRAIN else tint,3),COLORS[i].darkened(0.16))
		highlight(powers[i],not manual and i==power)
	redraw()

func palette_kind() -> String:
	if tool==0: return selected_item().get("kind","")
	if tool==9: return ""
	return Maps.KINDS[tool-1 if tool<9 else tool-2]

func select_tool(i: int):
	if i not in [0,9] and zone_page!=(i>=13): page(i>=13)
	strength.release_focus()
	tool = i
	if i!=0: selected.clear()
	if not Tiles.accepts(palette_kind(),selected_skin): selected_skin=""
	dragging = false
	field.release_focus()
	sync_inspector()
	if i==24:
		say("点击放置会话点：可以到达触发，也可以绑定牵手、挂绳、取水晶等交互。")
		return
	if i==25:
		say("拖出规则区域，仅编辑器可见。移动工具选中后设置角色和参数百分比。")
		return
	if i==23:
		say("拖出距离板，两人间距达到阈值后变为实体。选中后可设置距离。")
		return
	if i==22:
		say("拖出坍塌板，移动工具选中后可设置坍塌与恢复秒数。")
		return
	if i>=13:
		say(["拖出持续加速区，按 R 切换跟随移动或固定方向。","小粉触碰即死亡，小蓝可以通过。","小蓝触碰即死亡，小粉可以通过。","仅小粉可释放坚定不移和奉献。","仅小蓝可释放坚定不移和奉献。","点击双方可站立的台面放置检查点，双方经过才激活。","点击放置水晶之心，每关最多 3 颗。","点击放置固定钩锁锚点。","点击文字出现的位置，再编辑提示内容和触发条件。"][i-13])
		return
	say(["空白处框选，Shift 加选，拖动多选物件，单选拖右下角缩放。","按住左键拖出砖块，右键删除。网格 %d px，位置吸附 %d px。" % [game.editor_grid,game.editor_snap],"点击砖块或平台顶面放置小蓝起点","点击砖块或平台顶面放置小粉起点","放置共同终点会替换分色终点，可撤销","请给小蓝、小粉各放一个终点，替换共同终点可撤销","请给小蓝、小粉各放一个终点，替换共同终点可撤销","选择对象和力度，点击台面放置或点击已有弹簧修改","触碰同色或无色尖刺会重试。点击已有尖刺可修改触发对象。","点击删除物件，Ctrl + Z 撤销","拖出单向平台，箭头指向阻挡面，按 R 旋转。","左侧选择图像，点击放置或拖出装饰范围。装饰无碰撞。","选择背景图，拖出范围。背景在所有物件后方。"][i])

	if Maps.free_placement(palette_kind(),floating):
		say("已允许悬空放置，点击地图定位，不吸附台面。")

func pick_color(i: int):
	if palette_kind() in Maps.TERRAIN:
		target_tint = -1 if i==2 else i
		if not selected_item().is_empty(): change_selected({"color":target_tint})
		else: refresh()
		return
	tint = -1 if i==2 else i
	if selected_item().has("color"):
		change_selected({"color":tint})
		return
	select_tool(tool if tool in [7,8] else 7)

func pick_power(i: int):
	power = i
	manual = false
	strength.text = str(int(game.spring_speed(Maps.POWERS[i])))
	if selected_item().get("kind")=="spring":
		change_selected({"power":Maps.POWERS[i],"fixed_power":false})
		return
	select_tool(7)

func say(text: String,error := false):
	status.text = text
	status.add_theme_color_override("font_color",Color("bd3a51") if error else INK)

func enter(message := ""):
	game.mode = game.Mode.EDITOR
	game.ui.begin()
	game.ui.veil.color.a = 0
	game.art.hide()
	if game.world: game.world.hide()
	in_browser = false
	testing = false
	dragging = false
	panning = false
	close_modal()
	show()
	select_tool(tool)
	if message!="": say(message)

func exit_editor():
	hide()
	game.title()

func ask_new():
	confirm("新建空白地图？当前未保存的修改将丢失。",new_map)

func story_list():
	var panel := make_modal()
	label(panel,"主线地图",60,42,920,42)
	label(panel,"默认主线读取maps/ 中对应的主线 JSON；应用修改会写回该文件。",60,128,930,26)
	for i in game.Campaign.COUNT:
		var title := "%02d　%s" % [i+1,game.Campaign.NAMES[i]]
		button(panel,title,60+470*(i%2),220+110*floori(i/2.0),446,func():
			if Maps.encode(items,extent,scenery,floating,bg,narration)!=saved:
				confirm("打开主线副本将替换当前未保存的修改，继续吗？",load_story.bind(i+1))
			else: load_story(i+1))
	button(panel,"返回",60,718,235,close_modal)
	if scenery.begins_with("story") and int(scenery.trim_prefix("story"))<=game.Campaign.COUNT:
		var index := int(scenery.trim_prefix("story"))
		button(panel,"应用到主线 %02d" % index,633,718,347,func():
			confirm("将当前地图写入 主线 JSON 第 %02d 关？" % index,apply_story.bind(index,false)),true)

func apply_story(index: int,revert: bool):
	if not revert and not validate_map(): return
	var source := "" if revert else Maps.encode(items,extent,scenery,floating,bg,narration)
	if not game.save_chapter(index,source):
		say("未能保存主线修改，请检查地图格式、文件大小和写入权限。",true)
		return
	if not revert: saved = source
	say("已恢复原版主线，画布仍保留修改。" if revert else "已写入 主线 JSON 第 %02d 关　·　联机使用房主地图。" % index)

func load_story(index: int):
	var doc: Dictionary = game.chapter_data(index)
	if doc.has("error"):
		say(str(doc.error),true)
		return
	restore(doc.items,"主线 %02d %s" % [index,game.Campaign.NAMES[index-1]],doc.extent,doc.theme,doc.floating,doc.bg,doc.get("narration",{}))
	file_name = ""
	select_tool(0)
	say("主线副本　·　普通保存到自制地图；「应用到主线」写回maps/ 中对应的主线 JSON。")

func ask_template():
	open_list(true)

func load_template(doc: Dictionary,title: String):
	restore(doc.items,title,doc.extent,doc.theme,doc.floating,doc.get("bg",""),doc.get("narration",{}))
	file_name = ""
	zoom = SCALE
	pan = Vector2(0,maxf(0,(BOARD.size.y-extent.y*zoom)/2))
	select_tool(1)
	say("正在编辑模板副本　·　按 F 查看全图，左下可筛选模板用图。")

func save_template():
	var panel := make_modal()
	label(panel,"存为模板",64,90,880,40)
	var input := LineEdit.new()
	style(input,30)
	input.placeholder_text = "模板名称"
	input.max_length = 36
	input.text = field.text
	input.position = Vector2(64,240)
	input.size = Vector2(910,76)
	panel.add_child(input)
	input.grab_focus()
	var note := label(panel,"保留地图、世界风格和悬空放置设置。原地图不受影响。",64,365,910,25)
	button(panel,"取消",64,640,260,close_modal)
	button(panel,"保存模板",635,640,340,func():
		var title := input.text.strip_edges()
		if not title.is_valid_filename() or title.begins_with(".") or title.ends_with("."):
			note.text = "请输入有效的模板名称"
			return
		var path := templates_dir.path_join(title+".json")
		if FileAccess.file_exists(path):
			confirm("覆盖同名的个人模板？",write_map.bind(path,title,true))
		else:
			close_modal()
			write_map(path,title,true)
	,true)

func settings():
	var panel := make_modal()
	label(panel,"编辑器设置",60,34,900,40)
	label(panel,"悬空放置　·　随地图及模板保存，开启后取消表面吸附",60,110,930,25)
	label(panel,"工作区　·　仅本次运行生效",60,380,930,25)
	var opts := []
	for i in 7:
		var y := 158+i*72+(74 if i>=3 else 0)
		var enabled: bool = [floating&1!=0,floating&2!=0,floating&4!=0,grid,snap,animate_grass,lock_background][i]
		label(panel,["出生点","弹簧与尖刺","终点（两人同时进入区域）","显示网格","网格吸附","花草动画预览","锁定背景（方便框选）"][i],60,y+10,660,27)
		var btn := button(panel,"开启" if enabled else "关闭",736,y,230,func(): pass)
		btn.size.y = 60
		opts.append(enabled)
		highlight(btn,enabled)
		btn.pressed.connect(func():
			opts[i] = not opts[i]
			btn.text = "开启" if opts[i] else "关闭"
			highlight(btn,opts[i]))
	button(panel,"取消",60,746,260,close_modal)
	button(panel,"应用设置",666,746,300,func():
		floating = int(opts[0])+int(opts[1])*2+int(opts[2])*4
		grid = opts[3]
		snap = opts[4]
		animate_grass = opts[5]
		lock_background = opts[6]
		if lock_background:
			selected = selected.filter(func(i): return items[i].kind!="background")
			sync_inspector()
		close_modal()
		redraw()
		validate_map()
	,true)

func change_flat(value: float):
	flat = roundi(value)
	flat_label.text = "纯色化 %d%%" % flat
	if not flat_drag: save_flat()
	redraw()

func save_flat():
	if selected_item().has("skin") and selected_item().get("flat",0)!=flat:
		change_selected({"flat":flat})

func choose_skin(id: String):
	if id!="" and not Tiles.accepts(palette_kind(),id): return
	if id=="" and palette_kind()=="decor":
		say("装饰需要图像，按 Delete 可删除装饰。",true)
		return
	selected_skin = id
	if not selected_item().is_empty():
		change_selected({"skin":id,"paint":brush if id=="" else "","flat":flat})
	else: refresh()

func new_map():
	bg = ""
	brush = ""
	target_tint = -1
	floating = 0
	source_tiles = []
	palette.only_used = false
	palette.sections = {}
	selected_skin = ""
	scenery = ""
	selected.clear()
	extent = Maps.DEFAULT_SIZE
	fit_map()
	items = []
	history.clear()
	future.clear()
	field.text = ""
	file_name = ""
	saved = Maps.encode(items,extent,scenery,floating,bg,narration)
	select_tool(1)

func make_modal() -> Control:
	close_modal()
	field.release_focus()
	dragging = false
	modal = ColorRect.new()
	add_child(modal)
	modal.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	modal.color = PAPER if in_browser else Color(0.14,0.17,0.23,0.52)
	var panel := ColorRect.new()
	panel.color = PAPER
	panel.position = Vector2(440,120)
	panel.size = Vector2(1040,840)
	modal.add_child(panel)
	return panel

func close_modal():
	browser_actions.clear()
	if is_instance_valid(modal):
		modal.hide()
		modal.queue_free()
	modal = null

func confirm(text: String,action: Callable):
	var panel := make_modal()
	label(panel,text,65,270,930,32)
	button(panel,"取消",200,465,270,close_modal)
	button(panel,"确认",570,465,270,func(): close_modal(); action.call(),true)

func save_map():
	field.release_focus()
	var title := field.text.strip_edges()
	if not title.is_valid_filename() or title.begins_with(".") or title.ends_with(".") or title.length()>36:
		say("请先输入有效地图名，最多 36 个字符，不含路径符号",true)
		return
	var path := directory.path_join(title+".json")
	if FileAccess.file_exists(path) and title!=file_name:
		confirm("已经存在同名地图。确认覆盖该文件？",write_map.bind(path,title))
	else: write_map(path,title)

func write_map(path: String,title: String,as_template := false):
	var source := Maps.encode(items,extent,scenery,floating,bg,narration)
	if Maps.decode(source).has("error"):
		say("超出地图数据限制，无法保存",true)
		return
	var f := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f or not f.store_string(source):
		say("无法写入地图，请检查目录权限",true)
		return
	f.close()
	if DirAccess.rename_absolute(path+".tmp",path)!=OK:
		say("保存失败，请检查文件是否被占用",true)
		return
	if as_template:
		source_tiles = items.duplicate(true)
		palette.rebuild()
		say("已保存模板　·　"+title)
		return
	file_name = title
	field.text = title
	saved = source
	var err := Maps.check(items,floating)
	say("已保存　"+title if err=="" else "草稿已保存　·　"+err,err!="")

func browse():
	enter()
	in_browser = true
	open_list()

func open_list(templates := false):
	var folder := templates_dir if templates else directory
	var panel := make_modal()
	var heading := label(panel,"世界模板" if templates else "自制地图" if in_browser else "打开地图",58,40,920,43)
	var list := ItemList.new()
	list.position = Vector2(58,125)
	list.size = Vector2(924,462)
	style(list,30)
	list.add_theme_stylebox_override("panel",box(Color("edf0f4")))
	list.add_theme_constant_override("v_separation",12)
	for key in ["selected","selected_focus","hovered_selected","hovered_selected_focus"]:
		list.add_theme_stylebox_override(key,box(ACCENT))
	list.add_theme_color_override("font_selected_color",Color.WHITE)
	list.add_theme_color_override("font_hovered_color",INK)
	list.add_theme_color_override("font_hovered_selected_color",Color.WHITE)
	panel.add_child(list)
	if templates:
		for i in Worlds.NAMES.size():
			list.add_item(Worlds.NAMES[i]+"　　 ·　"+Worlds.DETAILS[i])
	var files := DirAccess.get_files_at(folder)
	files.sort()
	for file in files:
		if file.ends_with(".json"): list.add_item(("我的　·　" if templates else "")+file.get_basename())
	var first_bundled := list.item_count
	if not templates:
		var names: Array = game.archive_names()
		for i in (names.size() if in_browser else 4):
			list.add_item("内置　·　"+names[i])
	var note := label(panel,"选中模板后载入独立副本，可继续编辑或另存地图。" if templates else "请选择一张地图" if list.item_count else "尚无地图，请从标题进入地图编辑器保存一张",58,600,924,25)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var use_map = func():
		if list.get_selected_items().is_empty(): return
		var index := list.get_selected_items()[0]
		if not templates and index>=first_bundled:
			var bundled := index-first_bundled
			if in_browser:
				close_modal()
				hide()
				game.play_archive(bundled)
			elif bundled<2:
				var level: Dictionary = game.chapter_data(7+bundled)
				var load_copy := load_template.bind(level,game.archive_names()[bundled])
				if Maps.encode(items,extent,scenery,floating,bg,narration)!=saved:
					confirm("打开地图会替换当前未保存的修改，继续吗？",load_copy)
				else: load_copy.call()
			else:
				confirm("载入副本将替换当前画布，继续吗？",load_template.bind(Worlds.built_in(0 if bundled==2 else 4),game.archive_names()[bundled]))
			return
		if templates and index<Worlds.NAMES.size():
			confirm("载入模板将替换当前画布，继续吗？",load_template.bind(Worlds.built_in(index),Worlds.NAMES[index]))
			return
		var title := list.get_item_text(index)
		if templates: title = title.trim_prefix("我的　·　")
		var f := FileAccess.open(folder.path_join(title+".json"),FileAccess.READ)
		if not f or f.get_length()>Maps.LIMIT:
			note.text = "无法读取或文件超过 64 KiB"
			return
		var doc := Maps.decode(f.get_as_text())
		if doc.has("error"):
			note.text = doc.error
			return
		if templates:
			confirm("载入模板将替换当前画布，继续吗？",load_template.bind(doc,title))
		elif in_browser:
			var err := Maps.check(doc.items,doc.floating)
			if err!="":
				note.text = "草稿不可游玩　·　"+err
				return
			close_modal()
			hide()
			game.start_custom(doc.items,doc.extent,doc.theme,false,doc.floating,doc.bg,doc.get("narration",{}),title)
		elif Maps.encode(items,extent,scenery,floating,bg,narration)!=saved:
			confirm("打开地图会替换当前未保存的修改，继续吗？",restore.bind(doc.items,title,doc.extent,doc.theme,doc.floating,doc.get("bg",""),doc.get("narration",{})))
		else: restore(doc.items,title,doc.extent,doc.theme,doc.floating,doc.get("bg",""),doc.get("narration",{}))
	list.item_activated.connect(func(_i): use_map.call())
	if in_browser:
		panel.color = game.ui.PAPER
		modal.color = panel.color
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		list.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
		list.size.y = 426
		for state in ["selected","selected_focus","hovered_selected","hovered_selected_focus"]:
			list.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		for state in ["font_selected_color","font_hovered_selected_color"]:
			list.add_theme_color_override(state,Color("b26b21"))
		if list.item_count: list.select(0)
		note.position.y = 564
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		browser_actions = [button(panel,"开始游戏",350,650,340,use_map),
			button(panel,"地图文件夹",350,720,340,func(): OS.shell_open(ProjectSettings.globalize_path(folder))),
			button(panel,"返回",350,790,340,cancel)]
		for entry in browser_actions: game.ui.plain(entry)
		browser_actions[0].disabled = list.item_count==0
		list.grab_focus()
		return
	button(panel,"返回",58,708,200,cancel)
	button(panel,"模板文件夹" if templates else "地图文件夹",284,708,300,func(): OS.shell_open(ProjectSettings.globalize_path(folder)))
	button(panel,"使用模板" if templates else "开始游戏" if in_browser else "打开",610,708,372,use_map,true)

func restore(content: Array,title: String,new_size := Maps.DEFAULT_SIZE,new_theme := "",free_flags := 0,new_bg := "",new_narration := {}):
	narration = new_narration.duplicate(true)
	bg = new_bg
	brush = ""
	target_tint = -1
	floating = free_flags
	source_tiles = content.duplicate(true)
	palette.only_used = false
	palette.sections = {}
	scenery = new_theme
	selected_skin = ""
	selected.clear()
	extent = new_size
	fit_map()
	close_modal()
	items = content
	saved = Maps.encode(items,extent,scenery,floating,bg,narration)
	file_name = title
	field.text = title
	history.clear()
	future.clear()
	select_tool(0)
	validate_map()

func cancel():
	if in_browser:
		close_modal()
		hide()
		game.select_level()
	elif modal: close_modal()
	else: exit_editor()

func validate_map() -> bool:
	var err := Maps.check(items,floating)
	say("校验通过　·　请试玩确认能否通关" if err=="" else err,err!="")
	return err==""

func play():
	if not validate_map(): return
	testing = true
	game.chat.new_visit()
	hide()
	game.start_custom(items.duplicate(true),extent,scenery,false,floating,bg,narration,field.text.strip_edges())

func set_extent(value: Vector2) -> bool:
	if value.x<320 or value.y<240 or value.x>Maps.MAX_SIDE or value.y>Maps.MAX_SIDE: return false
	for t in items:
		if not Rect2(Vector2.ZERO,value).encloses(Maps.bounds(t)): return false
	commit(items,value)
	fit_map()
	return true

func size_dialog():
	var panel := make_modal()
	label(panel,"地图尺寸",80,85,820,46)
	label(panel,"单位为像素，修改范围不会缩放或裁剪物件。",80,180,880,30)
	var fields := []
	for i in 2:
		var x := 80+460*i
		label(panel,"宽度" if i==0 else "高度",x,290,360,28)
		var edit := LineEdit.new()
		edit.position = Vector2(x,350)
		edit.size = Vector2(398,76)
		style(edit,34)
		edit.text = str(int(extent[i]))
		edit.max_length = 6
		edit.select_all_on_focus = true
		panel.add_child(edit)
		fields.append(edit)
	var note := label(panel,"宽 320–65536，高 240–65536。推荐使用 %d 的倍数。" % game.editor_snap,80,490,900,27)
	button(panel,"取消",80,640,360,close_modal)
	button(panel,"应用并适配",540,640,398,func():
		if not fields[0].text.is_valid_int() or not fields[1].text.is_valid_int():
			note.text = "请输入整数宽度和高度"
		elif not set_extent(Vector2(int(fields[0].text),int(fields[1].text))):
			note.text = "尺寸超限或有物件超出新边界，请先移动物件"
		else:
			close_modal()
			say("尺寸已更新　·　滚轮缩放，中键平移，F 查看全图")
	,true)

func fit_map():
	zoom = minf(BOARD.size.x/extent.x,BOARD.size.y/extent.y)
	pan = (BOARD.size-extent*zoom)*0.5
	redraw()

func redraw():
	queue_redraw()
	canvas.queue_redraw()

func _unhandled_key_input(event):
	if not visible or modal or dragging or panning or get_viewport().gui_get_focus_owner() is LineEdit or not event.pressed or event.echo: return
	if event.ctrl_pressed:
		match event.keycode:
			KEY_Z: undo()
			KEY_Y: redo()
			KEY_S: save_map()
			KEY_C: copy_selected()
			KEY_V: paste()
			KEY_A:
				select_tool(0)
				selected = range(items.size()).filter(func(i): return not lock_background or items[i].kind!="background")
				sync_inspector()
				redraw()
			KEY_D:
				copy_selected()
				if not selected.is_empty(): paste(true)
	elif event.keycode==KEY_DELETE: delete_selected()
	elif event.keycode==KEY_F: fit_map()
	elif event.keycode==KEY_R: turn()

func commit(next: Array,new_size := extent,new_bg := bg) -> bool:
	if next==items and new_size==extent and new_bg==bg: return false
	var seen := {}
	for t in next:
		var r := Maps.bounds(t)
		if not Rect2(Vector2.ZERO,new_size).encloses(r):
			say("物件超出边界",true)
			return false
		var key = r if t.kind in Maps.TERRAIN else Vector2(t.x,t.y)
		if t.kind=="lesson" and not Rect2(Vector2.ZERO,new_size).has_point(Vector2(t.x+t.dx,t.y+t.dy)):
			say("教学提示的触发中心超出地图，请调整偏移。",true)
			return false
		if t.kind in Maps.EXTRAS or t.kind in Maps.ART or t.kind in Maps.ZONES: key = t.kind+str(r)
		if seen.has(key):
			say("该位置已有相同范围的物件，未重复放置",true)
			return false
		seen[key] = true
	if next.filter(func(t): return t.kind=="gem").size()>3:
		say("每关最多放置 3 颗水晶之心",true)
		return false
	if next.size()>256:
		say("每张地图最多 256 个物件",true)
		return false
	if game.mode==game.Mode.EDITOR: game.soundtrack.emit("place")
	history.append([items,extent,bg])
	bg = new_bg
	if history.size()>game.editor_history: history.pop_front()
	items = next
	extent = new_size
	selected.clear()
	properties.hide()
	future.clear()
	redraw()
	return true

func rewind(source: Array,target: Array,message: String):
	if source.is_empty(): return
	target.append([items,extent,bg])
	var state = source.pop_back()
	items = state[0]
	bg = state[2]
	for b in swatches: b.queue_redraw()
	if extent!=state[1]:
		extent = state[1]
		fit_map()
	selected.clear()
	properties.hide()
	dragging = false
	sync_inspector()
	say(message)
	redraw()

func undo():
	rewind(history,future,"已撤销")

func redo():
	rewind(future,history,"已重做")

func delete_selected():
	if selected.is_empty(): return
	var next := items.duplicate()
	selected.sort()
	selected.reverse()
	for i in selected: next.remove_at(i)
	commit(next)
	say("已移除所选物件　·　Ctrl + Z 撤销")

func copy_selected():
	if selected.is_empty():
		say("请用移动工具框选物件",true)
		return
	clipboard.clear()
	for i in selected: clipboard.append(items[i].duplicate(true))
	say("已复制 %d 个物件　·　移动鼠标到目标位置按 Ctrl + V" % clipboard.size())

func group_rect(group: Array) -> Rect2:
	var r := Maps.bounds(group[0])
	for t in group: r = r.merge(Maps.bounds(t))
	return r

func shifted(t: Dictionary,offset: Vector2) -> Dictionary:
	var out := t.duplicate()
	out.x += int(offset.x)
	out.y += int(offset.y)
	return out

func paste(duplicate_in_place := false):
	if clipboard.is_empty(): return
	var group := []
	for t in clipboard:
		if t.kind not in Maps.ZONES and t.kind not in ["chat","block","platform","collapse","distance","object","spring","spike","decor","background","checkpoint"]:
			var conflict := false
			for old in items:
				if old.kind==t.kind or (t.kind.ends_with("goal") and old.kind.ends_with("goal") and "goal" in [t.kind,old.kind]):
					conflict = true
					break
			if conflict: continue
		group.append(t)
	if group.is_empty():
		say("起点和终点需保持唯一，请移动现有标记",true)
		return
	if items.size()+group.size()>256:
		say("粘贴后会超过 256 个物件",true)
		return
	var r := group_rect(group)
	if r.size.x>extent.x or r.size.y>extent.y:
		say("地图容不下所选物件，请先扩大地图",true)
		return
	var at := cursor if over else (BOARD.size*0.5-pan)/zoom
	var offset := (at-r.get_center()).snapped(Vector2.ONE*(game.editor_snap if snap else 1))
	if duplicate_in_place or offset==Vector2.ZERO: offset = Vector2(40,40)
	offset = offset.clamp(-r.position,extent-r.end)
	var first := items.size()
	var next := items.duplicate()
	for t in group:
		var copy := shifted(t,offset)
		if copy.kind=="chat": copy.id = "chat_"+str(Time.get_ticks_usec())+"_"+str(next.size())
		next.append(copy)
	if next==items or (offset==Vector2.ZERO and group.all(func(t):return items.has(t))):
		say("原位已经有相同物件，请将鼠标移到空白处粘贴",true)
		return
	if not commit(next): return
	select_tool(0)
	selected = range(first,items.size())
	sync_inspector()
	say("已粘贴 %d 个物件" % group.size()+("，已跳过重复起点或终点" if group.size()!=clipboard.size() else ""))

func group_delta() -> Vector2:
	var delta := (raw_cursor-raw_anchor).snapped(Vector2.ONE*(game.editor_snap if snap else 1))
	if not selected.is_empty():
		var group := []
		for i in selected: group.append(items[i])
		var rect := group_rect(group)
		delta += snap_rect(Rect2(rect.position+delta,rect.size),selected,items[selected[0]].kind)
	for i in selected:
		var r := Maps.bounds(items[i])
		delta = delta.clamp(-r.position,extent-r.end)
	return delta

func finish_move():
	if moving<0:
		var rect := Rect2(anchor,cursor-anchor).abs()
		if rect.has_area():
			for i in items.size():
				if lock_background and items[i].kind=="background": continue
				if rect.intersects(Maps.bounds(items[i])) and not selected.has(i): selected.append(i)
	elif resizing:
		var keep := selected.duplicate()
		place(preview())
		selected = keep
	else:
		var next := items.duplicate()
		var keep := selected.duplicate()
		var delta := group_delta()
		for i in selected: next[i] = shifted(items[i],delta)
		commit(next)
		selected = keep
	sync_inspector()
	say("已选 %d 个物件　·　Shift 加选，Ctrl + C / V 复制粘贴，Delete 删除" % selected.size())

func layer_of(t: Dictionary) -> int:
	return -1 if t.kind=="background" else 0 if t.kind=="decor" else 1 if t.kind in Maps.TERRAIN else 2

func find_item(pos: Vector2) -> int:
	for layer in [2,1,0,-1]:
		if layer==-1 and lock_background: continue
		for i in range(items.size()-1,-1,-1):
			var t = items[i]
			if layer_of(t)!=layer: continue
			var hit := Maps.bounds(t).grow(3)
			if t.kind=="platform" and t.get("skin","")!="":
				hit = hit.merge(Maps.collider(Maps.terrain(t)).expand(Maps.collider(Maps.terrain(t)).get_center()-Maps.normal(t)*48))
			if t.kind in Maps.EXTRAS: hit = hit.grow(maxf(0,13.0/zoom-28))
			if hit.has_point(pos): return i
	return -1

func preview() -> Dictionary:
	if tool==0:
		if not dragging or moving<0: return {}
		var moved: Dictionary = items[moving].duplicate()
		if resizing and moved.kind!="object":
			moved.w = maxi(20,int(cursor.x)-moved.x)
			moved.h = maxi(20,int(cursor.y)-moved.y)
			return moved
		moved.x += int(cursor.x-anchor.x)
		moved.y += int(cursor.y-anchor.y)
		return moved
	if tool==9: return {}
	if tool in [1,10,11,12,22,23] or palette_kind() in Maps.ZONES:
		if not dragging: return {}
		var a := anchor.min(cursor)
		var block := {"kind":"platform" if tool==10 else "block","x":int(a.x),"y":int(a.y),"w":maxi(20,absi(int(cursor.x-anchor.x))),"h":maxi(20,absi(int(cursor.y-anchor.y)))}
		if palette_kind() in Maps.ZONES:
			block.kind = palette_kind()
			if block.kind=="boost":
				if boost_angle>=0: block.rotation = boost_angle
				if boost_acceleration>=0: block.acceleration = boost_acceleration
				block.targets = boost_targets
			if block.kind=="rules":
				block.target = -1
				block.rules = {}
			return block
		if tool==23:
			block.kind = "distance"
			block.distance = 500
		if tool==22:
			block.kind = "collapse"
			block.fall_delay = 1.0
			block.restore_delay = 3.0
		if block.kind in Maps.TERRAIN and tool in [1,10,22,23] and target_tint!=-1: block.color = target_tint
		if tool in [11,12]:
			if not Tiles.image(selected_skin) and (tool==11 or brush==""): return {}
			block.kind = "decor" if tool==11 else "background"
			if anchor==cursor and selected_skin!="":
				var native := Tiles.image(selected_skin).get_size()
				var size_ := (native*minf(240.0/maxf(native.x,native.y),4.0)).round()
				block.w = maxi(20,int(size_.x))
				block.h = maxi(20,int(size_.y))
		if selected_skin!="":
			block.skin = selected_skin
			if flat: block.flat = flat
		elif brush!="" and block.kind in Maps.PAINT: block.paint = brush
		if tool in [10,11,12] and angle:
			block.rotation = angle
			if tool in [11,12] and anchor==cursor and angle%180:
				var width: int = block.w
				block.w = block.h
				block.h = width
		if tool in [11,12] and anchor==cursor:
			var delta := snap_rect(Maps.bounds(block),[],block.kind)
			block.x += int(delta.x)
			block.y += int(delta.y)
		return block
	var t := {"kind":palette_kind(),"x":int(cursor.x),"y":int(cursor.y)}
	if selected_skin!="":
		t.skin = selected_skin
		if flat: t.flat = flat
	elif brush!="" and t.kind in Maps.PAINT: t.paint = brush
	if tool in [7,8]: configure(t)
	if t.kind=="chat": return preload("res://chat_schema.gd").fresh(t.x,t.y)
	if t.kind=="lesson": t.merge({"text":"教学提示","radius":300,"dx":0,"dy":mini(160,int(extent.y)-1-t.y),"who":-1,"actions":[],"rule":0})
	if t.kind in Maps.EXTRAS or Maps.free_placement(t.kind,floating): return t
	var n := Maps.normal(t)
	var axis := n.orthogonal().abs()
	var best := minf(32,12/maxf(zoom,0.1)) if snap else 0.0
	for b in items:
		if b.kind not in Maps.TERRAIN: continue
		var team: int = 0 if t.kind.begins_with("blue_") else 1 if t.kind.begins_with("pink_") else t.get("color",-1)
		if b.get("color",-1) not in [-1,team]: continue
		var rect := Maps.collider(Maps.terrain(b))
		if cursor.dot(axis)<rect.position.dot(axis) or cursor.dot(axis)>rect.end.dot(axis): continue
		var shift := Maps.face(rect,n)-cursor.dot(n)
		if absf(shift)<best:
			best = absf(shift)
			t.x = int(cursor.x+n.x*shift)
			t.y = int(cursor.y+n.y*shift)
	return t

func place(t: Dictionary):
	if tool in [11,12] and t.is_empty(): say("请先在左侧选择图像",true)
	if t.is_empty(): return
	if tool==7 and manual and (not strength.text.is_valid_int() or t.power<1 or t.power>4000):
		say("请输入 1 到 4000 之间的整数弹力",true)
		return
	if not (tool in [7,8] and moving>=0 and items[moving].kind==t.kind) and not Rect2(Vector2.ZERO,extent).encloses(Maps.bounds(t)):
		say("超出地图边界，请往内移动",true)
		return
	var next := items.duplicate()
	if t.kind=="chat" and tool!=0:
		chat_editor.open(self,t,true)
		return
	if tool==21:
		lesson_dialog(t,true)
		return
	if tool==0: next[moving] = t
	elif tool in [7,8] and moving>=0 and items[moving].kind==t.kind:
		var edited: Dictionary = items[moving].duplicate()
		configure(edited)
		if selected_skin!="":
			edited.skin = selected_skin
			if flat: edited.flat = flat
			else: edited.erase("flat")
			edited.erase("paint")
		elif brush!="":
			edited.paint = brush
			edited.erase("skin")
		next[moving] = edited
	else:
		if tool in [2,3,4,5,6]:
			for i in range(next.size()-1,-1,-1):
				var k = next[i].kind
				if k==t.kind or (tool==4 and k in ["blue_goal","pink_goal"]) or (tool in [5,6] and k=="goal"):
					next.remove_at(i)
		next.append(t)
	if not commit(next): return
	say("已放置　·　%d 个物件　　右键删除，Ctrl + Z 撤销，Ctrl + S 保存" % items.size())

func bounded_pan(value: Vector2) -> Vector2:
	# Keep the map reachable, with room to work on objects along its edges.
	var margin := Vector2(96,96)
	var far_edge := BOARD.size-extent*zoom-margin
	return value.clamp(far_edge.min(margin),far_edge.max(margin))

func zoom_at(position_: Vector2,factor: float):
	if not is_finite(factor) or factor<=0: return
	var local := position_-BOARD.position
	var point := (local-pan)/zoom
	zoom = clampf(zoom*factor,0.008,4.0)
	pan = local-point*zoom
	raw_cursor = point
	cursor = snap_point(point).clamp(Vector2.ZERO,extent)
	over = Rect2(Vector2.ZERO,extent).has_point(point)
	redraw()

func _gui_input(event):
	if modal: return
	# Trackpad gestures are not InputEventMouse events.
	if event is InputEventGesture:
		if dragging or panning or not BOARD.has_point(event.position): return
		if event is InputEventMagnifyGesture:
			zoom_at(event.position,event.factor)
		elif event is InputEventPanGesture:
			# macOS already supplies accelerated scrolling and momentum.
			# Do not amplify it or add a second layer of inertia.
			if not event.delta.is_finite(): return
			pan = bounded_pan(pan-event.delta.limit_length(64.0))
			raw_cursor = (event.position-BOARD.position-pan)/zoom
			cursor = snap_point(raw_cursor).clamp(Vector2.ZERO,extent)
			over = Rect2(Vector2.ZERO,extent).has_point(raw_cursor)
			redraw()
		else: return
		accept_event()
		return
	if not event is InputEventMouse: return
	var local: Vector2 = event.position-BOARD.position
	var point: Vector2 = (local-pan)/zoom
	over = BOARD.has_point(event.position) and Rect2(Vector2.ZERO,extent).has_point(point)
	raw_cursor = point
	cursor = snap_point(point).clamp(Vector2.ZERO,extent)
	redraw()
	if event is InputEventMouseMotion and panning:
		pan = bounded_pan(local-pan_start)
		cursor = ((local-pan)/zoom).snapped(Vector2.ONE*(game.editor_snap if snap else 1)).clamp(Vector2.ZERO,extent)
		return
	if not event is InputEventMouseButton: return
	if event.button_index==MOUSE_BUTTON_MIDDLE:
		panning = event.pressed and BOARD.has_point(event.position) and not dragging
		pan_start = local-pan
		field.release_focus()
		return
	if panning: return
	if not event.pressed:
		if dragging and event.button_index==MOUSE_BUTTON_LEFT:
			if tool==0: finish_move()
			else: place(preview())
			dragging = false
		return
	if not BOARD.has_point(event.position): return
	field.release_focus()
	strength.release_focus()
	for input in coordinates: input.release_focus()
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if dragging: return
		zoom_at(event.position,pow(game.editor_zoom,1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1))
		return
	if not over and tool!=0: return
	var index := find_item(point)
	if event.button_index==MOUSE_BUTTON_RIGHT or (tool==9 and event.button_index==MOUSE_BUTTON_LEFT):
		dragging = false
		if index>=0:
			selected = [index]
			delete_selected()
	elif event.button_index==MOUSE_BUTTON_LEFT:
		anchor = cursor
		raw_anchor = point
		moving = index
		if tool==0:
			if event.shift_pressed and index>=0:
				if selected.has(index): selected.erase(index)
				else: selected.append(index)
				sync_inspector()
				return
			if index<0:
				if not event.shift_pressed: selected.clear()
			elif not selected.has(index): selected = [index]
		resizing = tool==0 and selected.size()==1 and index>=0 and items[index].kind!="object" and items[index].has("w") and point.distance_to(Maps.bounds(items[index]).end)*zoom<18
		dragging = true

func _draw():
	if in_browser: return
	draw_rect(Rect2(Vector2.ZERO,size),PAPER)
	draw_string(game.ui.font,Vector2(340,980),"%d × %d　%.1f%%　滚轮/捏合缩放 · 双指/中键平移" % [extent.x,extent.y,zoom*100],HORIZONTAL_ALIGNMENT_LEFT,750,22,INK)
	draw_string(game.ui.font,Vector2(1110,980),"X %d　Y %d　　%d / 256" % [cursor.x,cursor.y,items.size()],HORIZONTAL_ALIGNMENT_RIGHT,380,22,INK)

func _process(dt):
	if not visible or in_browser or modal or not animate_grass: return
	wind += dt
	if items.any(func(t): return t.kind=="decor" and t.get("skin","") in Tiles.SWAY):
		canvas.queue_redraw()

func draw_map():
	if in_browser: return
	canvas.draw_rect(Rect2(Vector2.ZERO,BOARD.size),Color("dfe4eb"))
	canvas.draw_set_transform(pan,0,Vector2.ONE*zoom)
	var area := Rect2(Vector2.ZERO,extent)
	var view := area.intersection(Rect2(-pan/zoom,BOARD.size/zoom))
	if not view.has_area(): return
	canvas.draw_rect(view,Color(bg) if bg!="" else Color.WHITE)
	if scenery!="" and bg=="":
		Worlds.sky(canvas,view,extent,scenery)
		var gray := Color("dfe4eb")
		var outer := Rect2(-pan/zoom,BOARD.size/zoom)
		canvas.draw_rect(Rect2(outer.position,Vector2(outer.size.x,view.position.y-outer.position.y)),gray)
		canvas.draw_rect(Rect2(outer.position.x,view.end.y,outer.size.x,outer.end.y-view.end.y),gray)
		canvas.draw_rect(Rect2(outer.position.x,view.position.y,view.position.x-outer.position.x,view.size.y),gray)
		canvas.draw_rect(Rect2(view.end.x,view.position.y,outer.end.x-view.end.x,view.size.y),gray)
	if grid:
		var step: int = game.editor_grid
		while step*zoom<12: step *= 5
		for x in range(ceili(view.position.x/step)*step,ceili(view.end.x),step):
			canvas.draw_line(Vector2(x,view.position.y),Vector2(x,view.end.y),Color("47628c33") if scenery!="" else Color("d7deea") if x%(step*5)==0 else Color("edf0f5"),1/zoom)
		for y in range(ceili(view.position.y/step)*step,ceili(view.end.y),step):
			canvas.draw_line(Vector2(view.position.x,y),Vector2(view.end.x,y),Color("47628c33") if scenery!="" else Color("d7deea") if y%(step*5)==0 else Color("edf0f5"),1/zoom)
	var delta := group_delta() if dragging and moving>=0 and tool==0 else Vector2.ZERO
	var geometry := []
	var scene := items.duplicate()
	if tool==0:
		for i in selected: scene[i] = preview() if dragging and resizing else shifted(items[i],delta)
	for t in scene:
		if t.kind in Maps.TERRAIN: geometry.append(Maps.terrain(t))
	if dragging and tool in [1,10]: geometry.append(Maps.terrain(preview()))
	paths.prepare(geometry,extent,game)
	var outlines := []
	for layer in [-1,0,1,2]:
		for i in items.size():
			var t: Dictionary = items[i]
			if layer_of(t)!=layer: continue
			if tool==0 and selected.has(i):
				t = preview() if dragging and resizing else shifted(t,delta)
				outlines.append(Maps.bounds(t))
				if t.has("skin") and selected.size()==1:
					t = t.duplicate()
					t.flat = flat
			if t.kind=="spring" or view.intersects(Maps.bounds(t).grow(60)): paint(t)
	for r in outlines: canvas.draw_rect(r,ACCENT,false,3/zoom)
	if dragging and moving<0 and tool==0:
		var box_rect := Rect2(anchor,cursor-anchor).abs()
		canvas.draw_rect(box_rect,Color(ACCENT,0.12))
		canvas.draw_rect(box_rect,ACCENT,false,2/zoom)
	elif (over or dragging) and not modal and tool!=0:
		var t := preview()
		if not t.is_empty():
			var r := Maps.bounds(t)
			var valid := area.encloses(r)
			if valid: paint(t)
			canvas.draw_rect(r,ACCENT if valid else Color.CRIMSON,false,3/zoom)
		elif tool==9:
			var i := find_item(cursor)
			if i>=0: canvas.draw_rect(Maps.bounds(items[i]),Color.CRIMSON,false,3/zoom)
	canvas.draw_rect(area,Color("bac4d6"),false,1/zoom)

func paint(t: Dictionary):
	if t.kind=="object":
		for part in t.parts:
			var translated: Dictionary = part.duplicate(true)
			translated.x += t.x
			translated.y += t.y
			paint(translated)
		canvas.draw_rect(Maps.bounds(t),Color("91744e"),false,2)
		return
	if t.kind=="distance":
		var r := Maps.bounds(t)
		canvas.draw_rect(r,Color("a88c3950"))
		Tiles.board_pattern(canvas,"distance",r)
		canvas.draw_rect(r,Color("80651e"),false,3)
		canvas.draw_string(game.ui.font,r.position+Vector2(8,-12),("距离 > %d px 消失" if t.get("disappear_far",false) else "距离 ≥ %d px 出现") % t.get("distance",500),HORIZONTAL_ALIGNMENT_LEFT,-1,26,INK)
		var spawns := items.filter(func(item): return item.kind.ends_with("_spawn"))
		if spawns.size()==2 and t==selected_item():
			var a := Vector2(spawns[0].x,spawns[0].y)
			var b := Vector2(spawns[1].x,spawns[1].y)
			canvas.draw_dashed_line(a,b,ACCENT,3,12)
			canvas.draw_arc(a,t.get("distance",500),0,TAU,96,Color(ACCENT,0.35),2)
			canvas.draw_string(game.ui.font,(a+b)/2,"起点间距 %.0f px" % a.distance_to(b),HORIZONTAL_ALIGNMENT_LEFT,-1,25,INK)
		return
	var r := Maps.bounds(t)
	var pos := Vector2(t.x,t.y)
	if t.kind in Maps.EXTRAS:
		paint_extra(t,pos)
		return
	if t.kind in Maps.ZONES or t.kind=="checkpoint":
		game.Zones.draw(canvas,t,game.ui.font,Vector2.ZERO,scenery in ["story1","story2","story3","story4","story5","story6"],true)
		return
	var c: Color = Tiles.base_color(t,COLORS[2])
	var id: String = t.get("skin","")
	var textured := Tiles.image(id)!=null
	if textured and t.kind in ["block","collapse","distance"]:
		Tiles.fill(canvas,id,r,Rect2(-pan/zoom,BOARD.size/zoom),t.get("flat",0))
	if t.kind in Maps.ART:
		Tiles.scenery(canvas,t,r,wind,Transform2D(0,Vector2.ONE*zoom,0,pan))
		return
	if textured and t.kind in ["spring","spike"]:
		canvas.draw_set_transform(pan+pos*zoom,deg_to_rad(t.get("rotation",0)),Vector2.ONE*zoom)
		Tiles.stamp(canvas,id,Rect2(-float(t.get("w",72))/2,-t.get("h",36),t.get("w",72),t.get("h",36)),t.get("flat",0))
		canvas.draw_line(Vector2(-float(t.get("w",72))/2,-2),Vector2(float(t.get("w",72))/2,-2),c,4)
		canvas.draw_set_transform(pan,0,Vector2.ONE*zoom)
		if t.kind=="spike": return
	match t.kind:
		"block","platform","collapse","distance":
			if not textured and t.kind in ["block","collapse","distance"]: canvas.draw_rect(r,Tiles.base_color(t,Color("444854")))
			if t.kind=="platform":
				var strip := Maps.collider(Maps.terrain(t))
				if not textured: canvas.draw_rect(strip,Tiles.base_color(t,Color("43506c")))
				else: Tiles.platform(canvas,id,strip,t.get("rotation",0),Transform2D(0,Vector2.ONE*zoom,0,pan),t.get("flat",0))
				var n := Maps.normal(t)
				Tiles.arrows(canvas,strip,n)
			if t.kind=="collapse": Tiles.board_pattern(canvas,"collapse",r)
			if tool==0 and (t.kind in ["block","collapse","distance"] or t==selected_item()): canvas.draw_rect(Rect2(r.end-Vector2(18,18),Vector2(16,16)),Color("c3d7ff"))
		"spike": canvas.draw_colored_polygon(Maps.spike_points(t.x,t.y,t.get("rotation",0),t.get("w",72),t.get("h",36)),c)
		"spring":
			var deg: int = t.get("rotation",0)
			var v: float = game.spring_speed(t.power,t.get("fixed_power",false))
			var n := Maps.normal(t)
			if v>=1 and v<=4000:
				paths.draw_path(canvas,paths.trace(pos,deg,v,game,t.color),Color(c,0.8),2/zoom,false)
			canvas.draw_set_transform(pan+pos*zoom,deg_to_rad(deg),Vector2.ONE*zoom)
			if not textured: canvas.draw_polyline(PackedVector2Array([Vector2(-0.44*t.get("w",72),-0.11*t.get("h",36)),Vector2(0.33*t.get("w",72),-0.33*t.get("h",36)),Vector2(-0.33*t.get("w",72),-0.56*t.get("h",36)),Vector2(0.44*t.get("w",72),-0.83*t.get("h",36))]),c,6)
			if not textured: canvas.draw_line(Vector2(-float(t.get("w",72))/2,-t.get("h",36)),Vector2(float(t.get("w",72))/2,-t.get("h",36)),c,6)
			canvas.draw_set_transform(pan,0,Vector2.ONE*zoom)
			var text_at := pos+n*58+Vector2(-55,8)
			if n.x!=0: text_at = pos+n*80+Vector2(-55,-14)
			canvas.draw_string(game.ui.font,text_at,str(int(v)),HORIZONTAL_ALIGNMENT_CENTER,110,22,c)
		"blue_spawn","pink_spawn":
			canvas.draw_rect(r,COLORS[int(t.kind=="pink_spawn")])
			if textured: Tiles.stamp(canvas,id,r,t.get("flat",0))
			canvas.draw_string(game.ui.font,pos-Vector2(32,30),"起",HORIZONTAL_ALIGNMENT_CENTER,64,32,Color.WHITE)
		_:
			var color: Color = Color("e6657f") if t.kind=="goal" else COLORS[int(t.kind=="pink_goal")]
			canvas.draw_rect(r,Color(color,0.09))
			if textured: Tiles.stamp(canvas,id,Rect2(pos-Vector2(32,164),Vector2(64,64)),t.get("flat",0))
			canvas.draw_rect(Rect2(t.x-110,t.y-7,220,7),color)
			canvas.draw_string(game.ui.font,pos-Vector2(110,78),"共同终点" if t.kind=="goal" else "终点",HORIZONTAL_ALIGNMENT_CENTER,220,30,color)

func paint_extra(t: Dictionary,pos: Vector2):
	var scale_ := maxf(1,13.0/(zoom*28))
	match t.kind:
		"chat":
			if t==selected_item() and t.scope=="near":
				canvas.draw_circle(pos,t.radius,Color(ACCENT,0.07))
				canvas.draw_arc(pos,t.radius,0,TAU,72,ACCENT,2/zoom,true)
			canvas.draw_style_box(box(Color("6a8878")),Rect2(pos-Vector2(26,21)*scale_,Vector2(52,42)*scale_))
			canvas.draw_colored_polygon(PackedVector2Array([pos+Vector2(-10,18)*scale_,pos+Vector2(-8,32)*scale_,pos+Vector2(8,18)*scale_]),Color("6a8878"))
			for x in [-12,0,12]: canvas.draw_circle(pos+Vector2(x,0)*scale_,3*scale_,Color.WHITE)
			if zoom>0.29 or t==selected_item():
				canvas.draw_string(game.ui.font,pos+Vector2(-300,-39*scale_),t.title,HORIZONTAL_ALIGNMENT_CENTER,600,26,INK)
		"anchor":
			canvas.draw_circle(pos,27*scale_,Color("60431e"))
			canvas.draw_circle(pos,20*scale_,Color("ffce63"))
			canvas.draw_circle(pos,10*scale_,Color("60431e"))
		"gem":
			var points := PackedVector2Array()
			for v in [Vector2(0,-12),Vector2(14,-22),Vector2(28,-10),Vector2(24,5),Vector2(0,27),Vector2(-24,5),Vector2(-28,-10),Vector2(-14,-22),Vector2(0,-12)]:
				points.append(pos+v*scale_)
			canvas.draw_colored_polygon(points,Color("ffc63c"))
			canvas.draw_polyline(points,Color("60431e"),4*scale_,true)
		"lesson":
			var center := pos+Vector2(t.dx,t.dy)
			if t==selected_item() or tool==21 or (dragging and moving>=0 and items[moving].kind=="lesson"):
				canvas.draw_circle(center,t.radius,Color(ACCENT,0.07))
				canvas.draw_arc(center,t.radius,0,TAU,72,ACCENT,2/zoom,true)
				canvas.draw_dashed_line(pos,center,ACCENT,2/zoom,10/zoom)
				canvas.draw_circle(center,5/zoom,ACCENT)
			canvas.draw_circle(pos,27*scale_,ACCENT)
			canvas.draw_string(game.ui.font,pos+Vector2(-30,11)*scale_,"T",HORIZONTAL_ALIGNMENT_CENTER,60*scale_,int(34*scale_),Color.WHITE)
			if zoom>0.29 or t==selected_item():
				canvas.draw_string(game.ui.font,pos+Vector2(-320,-38*scale_),t.text,HORIZONTAL_ALIGNMENT_CENTER,640,30,INK)

func lesson_choice(panel,x,y,w,choices: Array,value: int) -> OptionButton:
	var menu := OptionButton.new()
	menu.position = Vector2(x,y)
	menu.size = Vector2(w,60)
	style(menu,25)
	menu.add_theme_stylebox_override("normal",box(Color("edf0f4")))
	menu.get_popup().add_theme_font_override("font",game.ui.font)
	menu.get_popup().add_theme_font_size_override("font_size",23)
	for choice in choices: menu.add_item(choice)
	menu.select(value)
	panel.add_child(menu)
	return menu

func lesson_dialog(t: Dictionary,placing: bool):
	if t.get("kind")=="chat":
		chat_editor.open(self,t,placing)
		return
	if t.get("kind")=="object":
		object_dialog(t)
		return
	if palette_kind()=="boost":
		boost_dialog(t)
		return
	if t.get("kind")=="rules":
		rules_dialog(t)
		return
	if t.get("kind")=="distance":
		distance_dialog(t)
		return
	if t.get("kind")=="collapse":
		collapse_dialog(t)
		return
	if t.is_empty(): return
	var panel := make_modal()
	label(panel,"教学提示",60,36,920,41)
	label(panel,"文字在标记处显示，进入触发范围淡入，离开后淡出。",60,105,920,25)
	var text := LineEdit.new()
	text.position = Vector2(60,165)
	text.size = Vector2(920,62)
	text.name = "LessonText"
	text.max_length = 64
	text.placeholder_text = "输入教学文字"
	text.text = "" if placing else t.text
	style(text,28)
	panel.add_child(text)
	label(panel,"触发角色",60,255,410,23)
	label(panel,"触发条件",530,255,420,23)
	var who := lesson_choice(panel,60,298,445,["任一角色","小蓝","小粉"],t.who+1)
	var rule := lesson_choice(panel,530,298,450,["靠近","摆荡时靠近","崖边牵手（自动选高处角色）"],t.rule)
	var fields := []
	for i in 3:
		var x := 60+i*315
		label(panel,["触发半径  1–4096","中心偏移 X  右为正","中心偏移 Y  下为正"][i],x,385,300,23)
		var input := LineEdit.new()
		input.position = Vector2(x,430)
		input.size = Vector2(290,56)
		style(input,25)
		input.name = ["Radius","OffsetX","OffsetY"][i]
		input.text = str([t.radius,t.dx,t.dy][i])
		panel.add_child(input)
		fields.append(input)
	var content := LineEdit.new()
	content.position = Vector2(60,495)
	content.size = Vector2(920,48)
	content.max_length = 300
	content.placeholder_text = "正文内容，可独立于标题填写"
	content.text = t.get("content","")
	style(content,23)
	panel.add_child(content)
	var choices := ["无","左移","右移","跳跃","蹲下 / 伸手","坚定不移","奉献","钩锁"]
	var actions := []
	var roles := []
	for i in 6:
		var x := 60+(i%2)*470
		var y := 552+floori(i/2.0)*48
		roles.append(lesson_choice(panel,x,y,208,["小蓝","小红","触发角色","非触发角色"],t.get("roles",[])[i] if t.get("roles",[]).size()>i else 2))
		actions.append(lesson_choice(panel,x+214,y,231,choices,t.actions[i]+1 if t.actions.size()>i else 0))
		roles[-1].size.y = 42
		actions[-1].size.y = 42
	var error := label(panel,"",60,694,920,23)
	error.add_theme_color_override("font_color",Color("b5303b"))
	button(panel,"取消",60,725,250,close_modal)
	button(panel,"应用提示",655,725,325,func():
		if text.text.strip_edges()=="":
			error.text = "请输入教学文字"
			return
		for input in fields:
			if not input.text.is_valid_int() or input.text.length()>7:
				error.text = "半径和偏移需要填写整数"
				return
		var out := t.duplicate(true)
		out.text = text.text.strip_edges()
		out.who = who.selected-1
		out.rule = rule.selected
		out.radius = int(fields[0].text)
		out.dx = int(fields[1].text)
		out.dy = int(fields[2].text)
		if out.radius<1 or out.radius>4096 or not Rect2(Vector2.ZERO,extent).has_point(Vector2(out.x+out.dx,out.y+out.dy)):
			error.text = "请将半径设为 1–4096，并确保触发中心位于地图内"
			return
		out.content = content.text
		out.actions = []
		out.roles = []
		for i in actions.size():
			if actions[i].selected>0:
				out.actions.append(actions[i].selected-1)
				out.roles.append(roles[i].selected)
		close_modal()
		if placing:
			if commit(items+[out]):
				select_tool(0)
				selected = [items.size()-1]
				sync_inspector()
		else: change_selected(out)
	,true)
	text.grab_focus()

func collapse_dialog(t: Dictionary):
	var panel := make_modal()
	label(panel,"坍塌板",60,50,900,40)
	var fields := []
	for i in 2:
		label(panel,["踩上后坍塌秒数","消失后恢复秒数（有人阻挡时等待）"][i],60,180+i*140,900,27)
		var input := LineEdit.new()
		input.position = Vector2(60,230+i*140)
		input.size = Vector2(900,60)
		input.text = str(t.get("fall_delay" if i==0 else "restore_delay",1 if i==0 else 3))
		style(input,28)
		panel.add_child(input)
		fields.append(input)
	var once := CheckButton.new()
	once.position = Vector2(60,485)
	once.size = Vector2(920,60)
	once.text = "一次性坍塌板（本次游玩不恢复）"
	once.button_pressed = t.get("one_shot",false)
	style(once,27)
	for state in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color","font_focus_color"]:
		once.add_theme_color_override(state,INK)
	panel.add_child(once)
	fields[1].editable = not once.button_pressed
	once.toggled.connect(func(value): fields[1].editable = not value)
	button(panel,"取消",60,650,250,close_modal)
	button(panel,"应用",660,650,320,func():
		for input in fields:
			if not input.text.is_valid_float() or float(input.text)<0.1 or float(input.text)>120: return
		close_modal()
		change_selected({"fall_delay":float(fields[0].text),"restore_delay":float(fields[1].text),"one_shot":once.button_pressed})
	,true)

# Compare actual surfaces after the ordinary grid fallback.
func snap_point(point: Vector2) -> Vector2:
	var result := point.snapped(Vector2.ONE*(game.editor_snap if snap else 1))
	if not snap: return result
	var threshold := minf(24,10/maxf(zoom,0.1))
	var best := Vector2.ONE*threshold
	for i in items.size():
		if dragging and selected.has(i): continue
		var t: Dictionary = items[i]
		if t.kind not in Maps.TERRAIN: continue
		var rect := Maps.collider(Maps.terrain(t))
		for axis in 2:
			var other := 1-axis
			if point[other]<rect.position[other]-threshold or point[other]>rect.end[other]+threshold: continue
			for edge in [rect.position[axis],rect.end[axis]]:
				var gap := absf(point[axis]-edge)
				if gap<best[axis]:
					best[axis] = gap
					result[axis] = edge
	return result

func snap_rect(rect: Rect2,exclude: Array,kind: String) -> Vector2:
	if not snap or kind in ["background","lesson","anchor","gem","chat"]: return Vector2.ZERO
	var threshold := minf(24,10/maxf(zoom,0.1))
	var best := Vector2.ONE*threshold
	var correction := Vector2.ZERO
	for i in items.size():
		if exclude.has(i): continue
		var t: Dictionary = items[i]
		if t.kind not in Maps.TERRAIN: continue
		var target := Maps.collider(Maps.terrain(t))
		for axis in 2:
			var other := 1-axis
			if rect.end[other]<target.position[other]-threshold or rect.position[other]>target.end[other]+threshold: continue
			for edge in [target.position[axis],target.end[axis]]:
				for moving_edge in [rect.position[axis],rect.end[axis]]:
					var gap: float = edge-moving_edge
					if absf(gap)<best[axis]:
						best[axis] = absf(gap)
						correction[axis] = gap
	return correction

func distance_dialog(t: Dictionary):
	var panel := make_modal()
	label(panel,"距离板",60,55,900,40)
	label(panel,"设置两人直线距离与板块显隐的关系。恢复时仍检查阻挡。",60,155,920,25)
	var mode := lesson_choice(panel,60,360,920,["距离 ≥ 阈值时出现","距离 > 阈值时消失"],int(t.get("disappear_far",false)))
	var field_ := LineEdit.new()
	field_.position = Vector2(60,250)
	field_.size = Vector2(920,65)
	field_.text = str(t.get("distance",500))
	style(field_,30)
	panel.add_child(field_)
	var error := label(panel,"",60,465,920,25)
	button(panel,"取消",60,650,250,close_modal)
	button(panel,"应用距离",660,650,320,func():
		if not field_.text.is_valid_int() or int(field_.text)<1 or int(field_.text)>65536:
			error.text = "请输入 1–65536 像素的整数距离"
			return
		close_modal()
		change_selected({"distance":int(field_.text),"disappear_far":mode.selected==1})
	,true)

func numeric_field(parent: Control,caption: String,value: String,x: float,y: float) -> LineEdit:
	label(parent,caption,x,y,440,23)
	var input := LineEdit.new()
	input.position = Vector2(x,y+32)
	input.size = Vector2(420,45)
	style(input,24)
	input.text = value
	parent.add_child(input)
	return input

func boost_dialog(t: Dictionary):
	var panel := make_modal()
	label(panel,"BOOST 属性",60,36,920,36)
	label(panel,"0° 向上，90° 向右，180° 向下，270° 向左。",60,110,920,24)
	var mode := lesson_choice(panel,60,175,920,["固定方向","跟随当前移动方向"],int(boost_angle<0))
	var angle_field := numeric_field(panel,"方向角度  0–359.9°",str(maxf(0,boost_angle)),60,265)
	var force_field := numeric_field(panel,"加速度  px/s²  0–50000",str(game.boost_accel if boost_acceleration<0 else boost_acceleration),530,265)
	label(panel,"作用对象",60,385,920,25)
	var targets := []
	for i in 3:
		var checkbox := CheckBox.new()
		checkbox.text = ["小蓝","小粉","物体"][i]
		checkbox.position = Vector2(60+i*305,430)
		checkbox.size = Vector2(280,55)
		checkbox.add_theme_font_size_override("font_size",26)
		checkbox.add_theme_color_override("font_color",INK)
		checkbox.add_theme_color_override("font_hover_color",ACCENT)
		checkbox.add_theme_color_override("font_pressed_color",INK)
		checkbox.button_pressed = (int(t.get("targets",boost_targets)) & (1<<i))!=0
		panel.add_child(checkbox)
		targets.append(checkbox)
	var error := label(panel,"",60,525,920,24)
	button(panel,"取消",60,725,250,close_modal)
	button(panel,"应用",655,725,325,func():
		if not angle_field.text.is_valid_float() or not force_field.text.is_valid_float():
			error.text = "请输入有效数字"
			return
		var deg := angle_field.text.to_float()
		var force := force_field.text.to_float()
		if not Maps.scalar(deg,0,359.9) or not Maps.scalar(force,0,50000):
			error.text = "角度为 0–359.9°，加速度为 0–50000"
			return
		boost_angle = -1.0 if mode.selected==1 else deg
		boost_acceleration = force
		boost_targets = int(targets[0].button_pressed)+int(targets[1].button_pressed)*2+int(targets[2].button_pressed)*4
		close_modal()
		if not t.is_empty():
			var next := items.duplicate(true)
			var keep := selected.duplicate()
			next[keep[0]].acceleration = force
			next[keep[0]].targets = boost_targets
			if boost_angle<0: next[keep[0]].erase("rotation")
			else: next[keep[0]].rotation = boost_angle
			commit(next)
			selected = keep
			sync_inspector()
		else: refresh()
	,true)

func rules_dialog(t: Dictionary):
	var panel := make_modal()
	label(panel,"区域规则 · 百分比",60,30,920,36)
	label(panel,"留空则不修改，100 为默认值。离开后恢复，重叠时后者覆盖。",60,85,920,23)
	var who := lesson_choice(panel,60,125,920,["双方","小蓝","小粉"],t.get("target",-1)+1)
	var fields := {}
	var index := 0
	for key in Maps.RULES:
		var value: String = str(t.get("rules",{}).get(key,""))
		var input := numeric_field(panel,Maps.RULES[key]+"  %",value,60+(index%2)*470,210+floori(index/2.0)*90)
		input.placeholder_text = "不修改"
		fields[key] = input
		index += 1
	var error := label(panel,"",60,680,920,23)
	button(panel,"取消",60,725,250,close_modal)
	button(panel,"应用规则",655,725,325,func():
		var rules := {}
		for key in fields:
			var value: String = fields[key].text.strip_edges()
			if value=="": continue
			if not value.is_valid_float() or not Maps.scalar(value.to_float(),0 if key in ["wave_force","recoil_ratio"] else 1,1000):
				error.text = "百分比为 1–1000，奉献力度和反作用可为 0"
				return
			rules[key] = value.to_float()
		close_modal()
		change_selected({"target":who.selected-1,"rules":rules})
	,true)

func group_selection():
	if selected.is_empty():
		say("先用移动工具框选要组成物体的部分",true)
		return
	var parts := []
	var bounds := Rect2()
	for index in selected:
		var t: Dictionary = items[index]
		if t.kind not in Maps.TERRAIN+Maps.ZONES+Maps.ART+["spring","spike","anchor","object"]:
			say("起点、终点、检查点、收集物和教学提示不能组成可移动物体",true)
			return
		var rect := Maps.bounds(t)
		bounds = rect if parts.is_empty() else bounds.merge(rect)
		parts.append(t.duplicate(true))
	for part in parts:
		part.x -= int(bounds.position.x)
		part.y -= int(bounds.position.y)
	var next := []
	for index in items.size():
		if index not in selected: next.append(items[index].duplicate(true))
	next.append({"kind":"object","x":int(bounds.position.x),"y":int(bounds.position.y),"w":maxi(20,int(bounds.size.x)),"h":maxi(20,int(bounds.size.y)),"gravity":true,"passable":false,"pickable":true,"parts":parts})
	var doc := Maps.decode(Maps.encode(next,extent,scenery,floating,bg))
	if doc.has("error"):
		say("组合失败："+doc.error,true)
		return
	if commit(doc.items):
		tool = 0
		selected = [items.size()-1]
		sync_inspector()
		object_dialog(selected_item())

func object_dialog(t: Dictionary):
	var panel := make_modal()
	label(panel,"组合物体",60,36,920,38)
	label(panel,"保留各部分限制。内部有不可举起物体时，整个组合不可举起。",60,110,920,24)
	var options := []
	for i in 3:
		var checkbox := CheckBox.new()
		checkbox.text = ["受重力影响","玩家可穿过（不改变区域和尖刺效果）","允许举起"][i]
		checkbox.position = Vector2(60,190+i*85)
		checkbox.size = Vector2(920,65)
		checkbox.add_theme_font_size_override("font_size",27)
		checkbox.add_theme_color_override("font_color",INK)
		checkbox.add_theme_color_override("font_hover_color",ACCENT)
		checkbox.add_theme_color_override("font_pressed_color",INK)
		checkbox.button_pressed = t.get(["gravity","passable","pickable"][i],i!=1)
		panel.add_child(checkbox)
		options.append(checkbox)
	button(panel,"拆分以编辑内部",60,490,920,func():
		var next := items.duplicate(true)
		next.remove_at(selected[0])
		for source in t.parts:
			var part: Dictionary = source.duplicate(true)
			part.x += t.x
			part.y += t.y
			next.append(part)
		close_modal()
		commit(next)
		sync_inspector())
	button(panel,"取消",60,725,250,close_modal)
	button(panel,"应用",655,725,325,func():
		close_modal()
		change_selected({"gravity":options[0].button_pressed,"passable":options[1].button_pressed,"pickable":options[2].button_pressed})
	,true)
