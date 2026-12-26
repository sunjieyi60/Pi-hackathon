extends Control

const Maps = preload("res://map_format.gd")
const PAPER := Color("faf9f6")
const INK := Color("393e4b")
const ACCENT := Color("345db6")
const BOARD := Rect2(340,144,1152,810)
const SCALE := 0.6
const Tiles = preload("res://tile_library.gd")
const Valley = preload("res://valley.gd")
var palette := preload("res://palette.gd").new()
var selected_skin := ""
var scenery := ""
const Worlds = preload("res://worlds.gd")
var floating := 0
var lock_background := false
var grid := true
var snap := true
var animate_grass := true
var wind := 0.0
var source_tiles := []
var templates_dir := "user://templates"
const COLORS := [Color("4389f9"),Color("ff648a"),Color("677182")]
var tools := ["移动"] + Maps.NAMES.slice(0,8) + ["橡皮擦","平台","装饰","背景"]
const SAMPLE := [
	{"kind":"block","x":0,"y":840,"w":1920,"h":240},
	{"kind":"blue_spawn","x":160,"y":840},{"kind":"pink_spawn","x":320,"y":840},
	{"kind":"goal","x":1680,"y":840}]
var directory := "user://maps"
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
	for spec in [["地图尺寸",40,size_dialog],["适配 (F)",232,fit_map],["世界模板",424,ask_template],["存为模板",616,save_template],["编辑器设置",808,settings]]:
		var b := button(self,spec[0],spec[1],101,180,spec[2])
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
	label(self,"放置工具",1520,100,300,24)
	label(self,"先选右侧类型，再选左侧图块",1020,104,470,22)
	var slots := [0,2,4,5,6,8,9,7,10,1,3,11,12]
	for i in tools.size():
		var slot: int = slots[i]
		var b := button(self,tools[i],1520+slot%2*184,144+floori(slot/2.0)*52,176,select_tool.bind(i))
		b.add_theme_font_size_override("font_size",23)
		b.size.y = 46
		b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.draw.connect(tool_symbol.bind(b,i))
		buttons.append(b)
	rotate_button = button(self,"旋转 ↑ (R)",1704,462,176,turn)
	rotate_button.add_theme_font_size_override("font_size",23)
	rotate_button.size.y = 46

	for i in 3:
		colors.append(button(self,["小蓝","小粉","双方"][i],1520+i*122,518,116,pick_color.bind(i)))
		colors[-1].size.y = 46
	label(self,"弹力   px/s",1520,580,175,24)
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
	fit_map()
	refresh()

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
		selection_title.text = "选中 · "+Maps.NAMES[Maps.KINDS.find(t.kind)]
		for i in 4:
			var key = ["x","y","w","h"][i]
			coordinates[i].editable = t.has(key)
			coordinates[i].visible = t.has(key)
			property_labels[i].visible = t.has(key)
			coordinates[i].text = str(t.get(key,"—"))
		if t.kind in ["platform","spring","spike"]: angle = t.get("rotation",0)
		if t.has("color"): tint = t.color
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

func turn():
	angle = (angle+90)%360
	rotate_button.text = "旋转 "+["↑","→","↓","←"][int(angle/90.0)]+" (R)"
	if tool==0 and not selected.is_empty():
		var next := items.duplicate(true)
		var keep := selected.duplicate()
		for i in selected:
			if next[i].kind in ["platform","spring","spike"]:
				var deg: int = (next[i].get("rotation",0)+90)%360
				if deg: next[i].rotation = deg
				else: next[i].erase("rotation")
		commit(next)
		selected = keep
		sync_inspector()
	else: select_tool(tool if tool in [7,8,10] else 7)
	redraw()

func configure(t: Dictionary):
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
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func highlight(b: Button,active: bool,color := ACCENT):
	b.add_theme_stylebox_override("normal",box(color if active else Color("e9edf2")))
	b.add_theme_color_override("font_color",Color.WHITE if active else INK)

func refresh():
	palette.refresh()
	for i in buttons.size(): highlight(buttons[i],tool==i)
	for i in 3:
		highlight(colors[i],i==posmod(tint,3),COLORS[i].darkened(0.16))
		highlight(powers[i],not manual and i==power)
	redraw()

func palette_kind() -> String:
	if tool==0: return selected_item().get("kind","")
	if tool==9: return ""
	return Maps.KINDS[tool-1 if tool<9 else tool-2]

func select_tool(i: int):
	strength.release_focus()
	tool = i
	if i!=0: selected.clear()
	if not Tiles.accepts(palette_kind(),selected_skin): selected_skin=""
	dragging = false
	field.release_focus()
	sync_inspector()
	say(["空白处框选，Shift 加选，拖动多选物件，单选拖右下角缩放。","按住左键拖出砖块，右键删除。网格 %d px，位置吸附 %d px。" % [game.editor_grid,game.editor_snap],"点击砖块或平台顶面放置小蓝起点","点击砖块或平台顶面放置小粉起点","放置共同终点会替换分色终点，可撤销","请给小蓝、小粉各放一个终点，替换共同终点可撤销","请给小蓝、小粉各放一个终点，替换共同终点可撤销","选择对象和力度，点击台面放置或点击已有弹簧修改","触碰同色或无色尖刺会重试。点击已有尖刺可修改触发对象。","点击删除物件，Ctrl + Z 撤销","拖出单向平台，箭头指向阻挡面，按 R 旋转。","左侧选择图像，点击放置或拖出装饰范围。装饰无碰撞。","选择背景图，拖出范围。背景在所有物件后方。"][i])

	if Maps.free_placement(palette_kind(),floating):
		say("已允许悬空放置，点击地图定位，不吸附台面。")

func pick_color(i: int):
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

func ask_template():
	open_list(true)

func load_template(doc: Dictionary,title: String):
	restore(doc.items,title,doc.extent,doc.theme,doc.floating)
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

func choose_skin(id: String):
	if id!="" and not Tiles.accepts(palette_kind(),id): return
	if id=="" and palette_kind() in Maps.ART:
		say("装饰需要图像，按 Delete 可删除装饰。",true)
		return
	selected_skin = id
	if not selected_item().is_empty():
		change_selected({"skin":id})
	else: refresh()

func new_map():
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
	saved = Maps.encode(items,extent,scenery,floating)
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
	var source := Maps.encode(items,extent,scenery,floating)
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
	label(panel,"世界模板" if templates else "自制地图" if in_browser else "打开地图",58,40,920,43)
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
	var note := label(panel,"选中模板后载入独立副本，可继续编辑或另存地图。" if templates else "请选择一张地图" if list.item_count else "尚无地图，请从标题进入地图编辑器保存一张",58,600,924,25)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var use_map = func():
		if list.get_selected_items().is_empty(): return
		var index := list.get_selected_items()[0]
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
			game.start_custom(doc.items,doc.extent,doc.theme,false,doc.floating)
		elif Maps.encode(items,extent,scenery,floating)!=saved:
			confirm("打开地图会替换当前未保存的修改，继续吗？",restore.bind(doc.items,title,doc.extent,doc.theme,doc.floating))
		else: restore(doc.items,title,doc.extent,doc.theme,doc.floating)
	list.item_activated.connect(func(_i): use_map.call())
	button(panel,"返回",58,708,200,cancel)
	button(panel,"模板文件夹" if templates else "地图文件夹",284,708,300,func(): OS.shell_open(ProjectSettings.globalize_path(folder)))
	button(panel,"使用模板" if templates else "开始游戏" if in_browser else "打开",610,708,372,use_map,true)

func restore(content: Array,title: String,new_size := Maps.DEFAULT_SIZE,new_theme := "",free_flags := 0):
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
	saved = Maps.encode(items,extent,scenery,floating)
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
	hide()
	game.start_custom(items.duplicate(true),extent,scenery,false,floating)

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

func commit(next: Array,new_size := extent) -> bool:
	if next==items and new_size==extent: return false
	var seen := {}
	for t in next:
		var r := Maps.bounds(t)
		if not Rect2(Vector2.ZERO,new_size).encloses(r):
			say("物件超出边界",true)
			return false
		var key = r if t.kind in Maps.TERRAIN else Vector2(t.x,t.y)
		if t.kind in Maps.ART: key = t.kind+str(r)
		if seen.has(key):
			say("该位置已有相同范围的物件，未重复放置",true)
			return false
		seen[key] = true
	if next.size()>256:
		say("每张地图最多 256 个物件",true)
		return false
	history.append([items,extent])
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
	target.append([items,extent])
	var state = source.pop_back()
	items = state[0]
	if extent!=state[1]:
		extent = state[1]
		fit_map()
	selected.clear()
	properties.hide()
	dragging = false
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
		if t.kind not in ["block","platform","spring","spike","decor","background"]:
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
	for t in group: next.append(shifted(t,offset))
	if next==items or (offset==Vector2.ZERO and group.all(func(t):return items.has(t))):
		say("原位已经有相同物件，请将鼠标移到空白处粘贴",true)
		return
	if not commit(next): return
	select_tool(0)
	selected = range(first,items.size())
	sync_inspector()
	say("已粘贴 %d 个物件" % group.size()+("，已跳过重复起点或终点" if group.size()!=clipboard.size() else ""))

func group_delta() -> Vector2:
	var delta := cursor-anchor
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
			if hit.has_point(pos): return i
	return -1

func preview() -> Dictionary:
	if tool==0:
		if not dragging or moving<0: return {}
		var moved: Dictionary = items[moving].duplicate()
		if resizing:
			moved.w = maxi(20,int(cursor.x)-moved.x)
			moved.h = maxi(20,int(cursor.y)-moved.y)
			return moved
		moved.x += int(cursor.x-anchor.x)
		moved.y += int(cursor.y-anchor.y)
		return moved
	if tool==9: return {}
	if tool in [1,10,11,12]:
		if not dragging: return {}
		var a := anchor.min(cursor)
		var block := {"kind":"platform" if tool==10 else "block","x":int(a.x),"y":int(a.y),"w":maxi(20,absi(int(cursor.x-anchor.x))),"h":maxi(20,absi(int(cursor.y-anchor.y)))}
		if tool in [11,12]:
			if not Tiles.image(selected_skin): return {}
			block.kind = "decor" if tool==11 else "background"
			if anchor==cursor:
				var native := Tiles.image(selected_skin).get_size()
				var size_ := (native*minf(240.0/maxf(native.x,native.y),4.0)).round()
				block.w = maxi(20,int(size_.x))
				block.h = maxi(20,int(size_.y))
		if selected_skin!="": block.skin = selected_skin
		if tool==10 and angle: block.rotation = angle
		return block
	var t := {"kind":Maps.KINDS[tool-1],"x":int(cursor.x),"y":int(cursor.y)}
	if selected_skin!="": t.skin = selected_skin
	if tool in [7,8]: configure(t)
	if Maps.free_placement(t.kind,floating): return t
	var n := Maps.normal(t)
	var axis := n.orthogonal().abs()
	var best := 61.0
	for b in items:
		if b.kind not in Maps.TERRAIN: continue
		var rect := Maps.bounds(b)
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
	if tool==0: next[moving] = t
	elif tool in [7,8] and moving>=0 and items[moving].kind==t.kind:
		var edited: Dictionary = items[moving].duplicate()
		configure(edited)
		if selected_skin!="": edited.skin = selected_skin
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

func _gui_input(event):
	if modal or not event is InputEventMouse: return
	var local: Vector2 = event.position-BOARD.position
	var point: Vector2 = (local-pan)/zoom
	over = BOARD.has_point(event.position) and Rect2(Vector2.ZERO,extent).has_point(point)
	cursor = point.snapped(Vector2.ONE*(game.editor_snap if snap else 1)).clamp(Vector2.ZERO,extent)
	redraw()
	if event is InputEventMouseMotion and panning:
		pan = local-pan_start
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
		zoom = clampf(zoom*pow(game.editor_zoom,1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1),0.008,4.0)
		pan = local-point*zoom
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
		resizing = tool==0 and selected.size()==1 and index>=0 and items[index].has("w") and point.distance_to(Maps.bounds(items[index]).end)*zoom<18
		dragging = true

func _draw():
	if in_browser: return
	draw_rect(Rect2(Vector2.ZERO,size),PAPER)
	draw_string(game.ui.font,Vector2(340,980),"%d × %d　　%.1f%%　　滚轮缩放 · 中键平移" % [extent.x,extent.y,zoom*100],HORIZONTAL_ALIGNMENT_LEFT,700,22,INK)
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
	canvas.draw_rect(view,Color.WHITE)
	if scenery!="":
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
	var r := Maps.bounds(t)
	var pos := Vector2(t.x,t.y)
	var c: Color = COLORS[t.get("color",-1)]
	var id: String = t.get("skin","")
	var textured := Tiles.image(id)!=null
	if textured and t.kind=="block":
		Tiles.fill(canvas,id,r,Rect2(-pan/zoom,BOARD.size/zoom))
	if t.kind in Maps.ART:
		Tiles.scenery(canvas,t,r,wind,Transform2D(0,Vector2.ONE*zoom,0,pan))
		return
	if textured and t.kind in ["spring","spike"]:
		canvas.draw_set_transform(pan+pos*zoom,deg_to_rad(t.get("rotation",0)),Vector2.ONE*zoom)
		Tiles.draw(canvas,id,Rect2(-36,-36,72,36))
		canvas.draw_line(Vector2(-36,-2),Vector2(36,-2),c,4)
		canvas.draw_set_transform(pan,0,Vector2.ONE*zoom)
		if t.kind=="spike": return
	match t.kind:
		"block","platform":
			if not textured and t.kind=="block": canvas.draw_rect(r,Color("444854"))
			if t.kind=="platform":
				var strip := Maps.collider(Maps.terrain(t))
				Tiles.platform(canvas,id,strip,t.get("rotation",0),Transform2D(0,Vector2.ONE*zoom,0,pan))
				var n := Maps.normal(t)
				var pt := strip.get_center()-n*15
				canvas.draw_polyline(PackedVector2Array([pt-n.orthogonal()*9,pt+n*8,pt+n.orthogonal()*9]),ACCENT,3,true)
			if tool==0 and (t.kind=="block" or t==selected_item()): canvas.draw_rect(Rect2(r.end-Vector2(18,18),Vector2(16,16)),Color("c3d7ff"))
		"spike": canvas.draw_colored_polygon(Maps.spike_points(t.x,t.y,t.get("rotation",0)),c)
		"spring":
			var deg: int = t.get("rotation",0)
			var v: float = game.spring_speed(t.power,t.get("fixed_power",false))
			var n := Maps.normal(t)
			if v>=1 and v<=4000:
				paths.draw_path(canvas,paths.trace(pos,deg,v,game),Color(c,0.8),2/zoom,false)
			canvas.draw_set_transform(pan+pos*zoom,deg_to_rad(deg),Vector2.ONE*zoom)
			if not textured: canvas.draw_polyline(PackedVector2Array([Vector2(-32,-4),Vector2(24,-12),Vector2(-24,-20),Vector2(32,-30)]),c,6)
			if not textured: canvas.draw_line(Vector2(-36,-34),Vector2(36,-34),c,6)
			canvas.draw_set_transform(pan,0,Vector2.ONE*zoom)
			var text_at := pos+n*58+Vector2(-55,8)
			if n.x!=0: text_at = pos+n*80+Vector2(-55,-14)
			canvas.draw_string(game.ui.font,text_at,str(int(v)),HORIZONTAL_ALIGNMENT_CENTER,110,22,c)
		"blue_spawn","pink_spawn":
			canvas.draw_rect(r,COLORS[int(t.kind=="pink_spawn")])
			if textured: Tiles.draw(canvas,id,r)
			canvas.draw_string(game.ui.font,pos-Vector2(32,30),"起",HORIZONTAL_ALIGNMENT_CENTER,64,32,Color.WHITE)
		_:
			var color: Color = Color("e6657f") if t.kind=="goal" else COLORS[int(t.kind=="pink_goal")]
			canvas.draw_rect(r,Color(color,0.09))
			if textured: Tiles.draw(canvas,id,Rect2(pos-Vector2(32,164),Vector2(64,64)))
			canvas.draw_rect(Rect2(t.x-110,t.y-7,220,7),color)
			canvas.draw_string(game.ui.font,pos-Vector2(110,78),"共同终点" if t.kind=="goal" else "终点",HORIZONTAL_ALIGNMENT_CENTER,220,30,color)
