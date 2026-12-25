extends Control

const Maps = preload("res://map_format.gd")
const PAPER := Color("faf9f6")
const INK := Color("393e4b")
const ACCENT := Color("345db6")
const BOARD := Rect2(40,144,1440,810)
const SCALE := 0.75
const COLORS := [Color("4389f9"),Color("ff648a"),Color("677182")]
const TOOLS := ["移动"] + Maps.NAMES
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
	canvas.position = BOARD.position
	canvas.size = BOARD.size
	canvas.clip_contents = true
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.draw.connect(draw_map)
	for spec in [["地图尺寸",40,size_dialog],["适配 (F)",232,fit_map]]:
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
	label(self,"放置工具",1520,137,300,28)
	for i in TOOLS.size():
		buttons.append(button(self,TOOLS[i],1520+i%2*184,192+floori(i/2.0)*76,176,select_tool.bind(i)))
	buttons.append(button(self,"橡皮擦",1704,496,176,select_tool.bind(9)))
	label(self,"触发对象",1520,582,340,26)
	for i in 3:
		colors.append(button(self,["小蓝","小粉","双方"][i],1520+i*122,628,116,pick_color.bind(i)))
	label(self,"弹簧力度",1520,713,340,26)
	for i in 3:
		powers.append(button(self,["标准","较高","高"][i],1520+i*122,758,116,pick_power.bind(i)))
	button(self,"撤销",1520,888,176,undo)
	button(self,"重做",1704,888,176,redo)
	status = label(self,"",40,974,1830,28)
	refresh()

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
	for i in buttons.size(): highlight(buttons[i],tool==i)
	for i in 3:
		highlight(colors[i],i==posmod(tint,3),COLORS[i].darkened(0.16))
		highlight(powers[i],i==power)
	redraw()

func select_tool(i: int):
	tool = i
	if i!=0: selected.clear()
	dragging = false
	field.release_focus()
	refresh()
	say(["空白处框选，Shift 加选，拖动多选物件，单选拖右下角缩放。","按住左键拖出平台，右键删除。网格 %d px，位置吸附 %d px。" % [game.editor_grid,game.editor_snap],"点击平台顶面放置小蓝起点","点击平台顶面放置小粉起点","放置共同终点会替换分色终点，可撤销","请给小蓝、小粉各放一个终点，替换共同终点可撤销","请给小蓝、小粉各放一个终点，替换共同终点可撤销","选择对象和力度，点击台面放置或点击已有弹簧修改","触碰同色或无色尖刺会重试。点击已有尖刺可修改触发对象。","点击删除物件，Ctrl + Z 撤销"][i])

func pick_color(i: int):
	tint = -1 if i==2 else i
	select_tool(tool if tool in [7,8] else 7)

func pick_power(i: int):
	power = i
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

func new_map():
	selected.clear()
	extent = Maps.DEFAULT_SIZE
	fit_map()
	items = []
	history.clear()
	future.clear()
	field.text = ""
	file_name = ""
	saved = Maps.encode(items,extent)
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

func write_map(path: String,title: String):
	var source := Maps.encode(items,extent)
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
	file_name = title
	field.text = title
	saved = source
	var err := Maps.check(items)
	say("已保存　"+title if err=="" else "草稿已保存　·　"+err,err!="")

func browse():
	enter()
	in_browser = true
	open_list()

func open_list():
	var panel := make_modal()
	label(panel,"自制地图" if in_browser else "打开地图",58,40,920,43)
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
	var files := DirAccess.get_files_at(directory)
	files.sort()
	for file in files:
		if file.ends_with(".json"): list.add_item(file.get_basename())
	var note := label(panel,"请选择一张地图" if list.item_count else "尚无地图，请从标题进入地图编辑器保存一张",58,600,924,25)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var use_map = func():
		if list.get_selected_items().is_empty(): return
		var title := list.get_item_text(list.get_selected_items()[0])
		var f := FileAccess.open(directory.path_join(title+".json"),FileAccess.READ)
		if not f or f.get_length()>Maps.LIMIT:
			note.text = "无法读取或文件超过 64 KiB"
			return
		var doc := Maps.decode(f.get_as_text())
		if doc.has("error"):
			note.text = doc.error
			return
		if in_browser:
			var err := Maps.check(doc.items)
			if err!="":
				note.text = "草稿不可游玩　·　"+err
				return
			close_modal()
			hide()
			game.start_custom(doc.items,doc.extent)
		elif Maps.encode(items,extent)!=saved:
			confirm("打开地图会替换当前未保存的修改，继续吗？",restore.bind(doc.items,title,doc.extent))
		else: restore(doc.items,title,doc.extent)
	list.item_activated.connect(func(_i): use_map.call())
	button(panel,"返回",58,708,200,cancel)
	button(panel,"地图文件夹",284,708,300,func(): OS.shell_open(ProjectSettings.globalize_path(directory)))
	button(panel,"开始游戏" if in_browser else "打开",610,708,372,use_map,true)

func restore(content: Array,title: String,new_size := Maps.DEFAULT_SIZE):
	selected.clear()
	extent = new_size
	fit_map()
	close_modal()
	items = content
	saved = Maps.encode(items,extent)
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
	var err := Maps.check(items)
	say("校验通过　·　请试玩确认能否通关" if err=="" else err,err!="")
	return err==""

func play():
	if not validate_map(): return
	testing = true
	hide()
	game.start_custom(items.duplicate(true),extent)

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
	if not visible or modal or dragging or panning or field.has_focus() or not event.pressed or event.echo: return
	if event.ctrl_pressed:
		match event.keycode:
			KEY_Z: undo()
			KEY_Y: redo()
			KEY_S: save_map()
			KEY_C: copy_selected()
			KEY_V: paste()
			KEY_A:
				select_tool(0)
				selected = range(items.size())
				redraw()
			KEY_D:
				copy_selected()
				if not selected.is_empty(): paste(true)
	elif event.keycode==KEY_DELETE: delete_selected()
	elif event.keycode==KEY_F: fit_map()

func commit(next: Array,new_size := extent):
	if next==items and new_size==extent: return
	if next.size()>256:
		say("每张地图最多 256 个物件",true)
		return
	history.append([items,extent])
	if history.size()>game.editor_history: history.pop_front()
	items = next
	extent = new_size
	selected.clear()
	future.clear()
	redraw()

func rewind(source: Array,target: Array,message: String):
	if source.is_empty(): return
	target.append([items,extent])
	var state = source.pop_back()
	items = state[0]
	if extent!=state[1]:
		extent = state[1]
		fit_map()
	selected.clear()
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
		if t.kind not in ["block","spring","spike"]:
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
	var offset := (at-r.get_center()).snapped(Vector2.ONE*game.editor_snap)
	if duplicate_in_place or offset==Vector2.ZERO: offset = Vector2(40,40)
	offset = offset.clamp(-r.position,extent-r.end)
	var first := items.size()
	var next := items.duplicate()
	for t in group: next.append(shifted(t,offset))
	if next==items or (offset==Vector2.ZERO and group.all(func(t):return items.has(t))):
		say("原位已经有相同物件，请将鼠标移到空白处粘贴",true)
		return
	commit(next)
	select_tool(0)
	selected = range(first,items.size())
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
	say("已选 %d 个物件　·　Shift 加选，Ctrl + C / V 复制粘贴，Delete 删除" % selected.size())

func find_item(pos: Vector2) -> int:
	for block in [false,true]:
		for i in range(items.size()-1,-1,-1):
			var t = items[i]
			if (t.kind=="block")==block and Maps.bounds(t).grow(3).has_point(pos): return i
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
	if tool==1:
		if not dragging: return {}
		var a := anchor.min(cursor)
		return {"kind":"block","x":int(a.x),"y":int(a.y),"w":maxi(20,absi(int(cursor.x-anchor.x))),"h":maxi(20,absi(int(cursor.y-anchor.y)))}
	var t := {"kind":Maps.KINDS[tool-1],"x":int(cursor.x),"y":int(cursor.y)}
	var best := 61
	for b in items:
		if b.kind=="block" and t.x>=b.x and t.x<=b.x+b.w and absi(b.y-int(cursor.y))<best:
			best = absi(b.y-int(cursor.y))
			t.y = b.y
	if tool in [7,8]: t.color = tint
	if tool==7: t.power = Maps.POWERS[power]
	return t

func place(t: Dictionary):
	if t.is_empty(): return
	if not (tool in [7,8] and moving>=0 and items[moving].kind==t.kind) and not Rect2(Vector2.ZERO,extent).encloses(Maps.bounds(t)):
		say("超出地图边界，请往内移动",true)
		return
	var next := items.duplicate()
	if tool==0: next[moving] = t
	elif tool in [7,8] and moving>=0 and items[moving].kind==t.kind:
		var edited: Dictionary = items[moving].duplicate()
		edited.color = tint
		if tool==7: edited.power = Maps.POWERS[power]
		next[moving] = edited
	else:
		if tool in [2,3,4,5,6]:
			for i in range(next.size()-1,-1,-1):
				var k = next[i].kind
				if k==t.kind or (tool==4 and k in ["blue_goal","pink_goal"]) or (tool in [5,6] and k=="goal"):
					next.remove_at(i)
		next.append(t)
	commit(next)
	say("已放置　·　%d 个物件　　右键删除，Ctrl + Z 撤销，Ctrl + S 保存" % items.size())

func _gui_input(event):
	if modal or not event is InputEventMouse: return
	var local: Vector2 = event.position-BOARD.position
	var point: Vector2 = (local-pan)/zoom
	over = BOARD.has_point(event.position) and Rect2(Vector2.ZERO,extent).has_point(point)
	cursor = point.snapped(Vector2.ONE*game.editor_snap).clamp(Vector2.ZERO,extent)
	redraw()
	if event is InputEventMouseMotion and panning:
		pan = local-pan_start
		cursor = ((local-pan)/zoom).snapped(Vector2.ONE*game.editor_snap).clamp(Vector2.ZERO,extent)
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
				return
			if index<0:
				if not event.shift_pressed: selected.clear()
			elif not selected.has(index): selected = [index]
		resizing = tool==0 and selected.size()==1 and index>=0 and items[index].kind=="block" and point.distance_to(Maps.bounds(items[index]).end)*zoom<18
		dragging = true

func _draw():
	if in_browser: return
	draw_rect(Rect2(Vector2.ZERO,size),PAPER)
	draw_string(game.ui.font,Vector2(430,128),"%d × %d　　%.1f%%　　滚轮缩放 · 中键平移" % [extent.x,extent.y,zoom*100],HORIZONTAL_ALIGNMENT_LEFT,700,22,INK)
	draw_string(game.ui.font,Vector2(1100,128),"X %d　Y %d　　%d / 256" % [cursor.x,cursor.y,items.size()],HORIZONTAL_ALIGNMENT_RIGHT,380,22,INK)

func draw_map():
	if in_browser: return
	canvas.draw_rect(Rect2(Vector2.ZERO,BOARD.size),Color("dfe4eb"))
	canvas.draw_set_transform(pan,0,Vector2.ONE*zoom)
	var area := Rect2(Vector2.ZERO,extent)
	var view := area.intersection(Rect2(-pan/zoom,BOARD.size/zoom))
	if not view.has_area(): return
	canvas.draw_rect(view,Color.WHITE)
	var step: int = game.editor_grid
	while step*zoom<12: step *= 5
	for x in range(ceili(view.position.x/step)*step,ceili(view.end.x),step):
		canvas.draw_line(Vector2(x,view.position.y),Vector2(x,view.end.y),Color("d7deea") if x%(step*5)==0 else Color("edf0f5"),1/zoom)
	for y in range(ceili(view.position.y/step)*step,ceili(view.end.y),step):
		canvas.draw_line(Vector2(view.position.x,y),Vector2(view.end.x,y),Color("d7deea") if y%(step*5)==0 else Color("edf0f5"),1/zoom)
	var delta := group_delta() if dragging and moving>=0 and tool==0 else Vector2.ZERO
	var outlines := []
	for block in [true,false]:
		for i in items.size():
			var t: Dictionary = items[i]
			if (t.kind=="block")!=block: continue
			if tool==0 and selected.has(i):
				t = preview() if dragging and resizing else shifted(t,delta)
				outlines.append(Maps.bounds(t))
			if view.intersects(Maps.bounds(t).grow(60)): paint(t)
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
	match t.kind:
		"block":
			canvas.draw_rect(r,Color("444854"))
			if tool==0: canvas.draw_rect(Rect2(r.end-Vector2(18,18),Vector2(16,16)),Color("c3d7ff"))
		"spike": canvas.draw_colored_polygon(Maps.spike_points(t.x,t.y),c)
		"spring":
			canvas.draw_polyline(PackedVector2Array([pos+Vector2(-32,-4),pos+Vector2(24,-12),pos+Vector2(-24,-20),pos+Vector2(32,-30)]),c,6)
			canvas.draw_line(pos+Vector2(-36,-34),pos+Vector2(36,-34),c,6)
			canvas.draw_string(game.ui.font,pos-Vector2(55,48),str(game.spring_speed(t.power)),HORIZONTAL_ALIGNMENT_CENTER,110,22,c)
		"blue_spawn","pink_spawn":
			canvas.draw_rect(r,COLORS[int(t.kind=="pink_spawn")])
			canvas.draw_string(game.ui.font,pos-Vector2(32,30),"起",HORIZONTAL_ALIGNMENT_CENTER,64,32,Color.WHITE)
		_:
			var color: Color = Color("e6657f") if t.kind=="goal" else COLORS[int(t.kind=="pink_goal")]
			canvas.draw_rect(r,Color(color,0.09))
			canvas.draw_rect(Rect2(t.x-110,t.y-7,220,7),color)
			canvas.draw_string(game.ui.font,pos-Vector2(110,78),"共同终点" if t.kind=="goal" else "终点",HORIZONTAL_ALIGNMENT_CENTER,220,30,color)
