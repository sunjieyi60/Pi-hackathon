extends RefCounted

const Schema = preload("res://chat_schema.gd")
var editor
var original := {}
var draft := {}
var placing := false
var name_field: LineEdit
var trigger: OptionButton
var who: OptionButton
var scope: OptionButton
var radius: SpinBox
var cooldown: SpinBox
var seconds: SpinBox
var once: CheckBox
var rows: VBoxContainer
var preview: Label
var error: Label
var add: Button
var selected_line := 0

func open(ed,t: Dictionary,is_new: bool):
	editor = ed
	original = t.duplicate(true)
	draft = t.duplicate(true)
	placing = is_new
	selected_line = 0
	var panel = ed.make_modal()
	ed.label(panel,"旁白编排" if draft.lines.all(func(line): return line.speaker==4) else "会话点",60,28,200,39)
	ed.label(panel,"到点触发或交互触发，建议每组 2–4 句。",260,43,720,21)
	name_field = LineEdit.new()
	name_field.name = "ChatTitle"
	name_field.position = Vector2(60,91)
	name_field.size = Vector2(920,54)
	name_field.max_length = 32
	name_field.text = draft.title
	name_field.placeholder_text = "会话名称，只在编辑器里显示"
	ed.style(name_field,26)
	panel.add_child(name_field)
	ed.label(panel,"什么时候说",60,163,440,23)
	ed.label(panel,"谁来触发",530,163,440,23)
	trigger = ed.lesson_choice(panel,60,198,445,Schema.TITLES,Schema.TRIGGERS.find(draft.trigger))
	trigger.name = "ChatTrigger"
	who = ed.lesson_choice(panel,530,198,450,["任一角色","小蓝","小粉","两人都满足"],draft.who+1)
	who.name = "ChatWho"
	for field in [trigger,who]: field.size.y = 52
	ed.label(panel,"作用范围",60,267,610,23)
	ed.label(panel,"标记半径",720,267,260,23)
	scope = ed.lesson_choice(panel,60,300,620,["仅在这个会话点附近","整张地图内发生都可以"],int(draft.scope=="map"))
	scope.size.y = 48
	radius = SpinBox.new()
	radius.name = "ChatRadius"
	radius.position = Vector2(720,300)
	radius.size = Vector2(260,48)
	radius.min_value = 16
	radius.max_value = 4096
	radius.step = 1
	radius.suffix = " px"
	radius.value = draft.radius
	ed.style(radius,24)
	panel.add_child(radius)
	once = CheckBox.new()
	once.name = "ChatOnce"
	once.position = Vector2(60,365)
	once.size = Vector2(450,40)
	once.text = "本次游玩只说一次"
	for state in ["font_pressed_color","font_hover_color","font_hover_pressed_color"]: once.add_theme_color_override(state,editor.INK)
	once.button_pressed = draft.once
	ed.style(once,21)
	panel.add_child(once)
	ed.label(panel,"重复间隔",320,370,100,19)
	cooldown = SpinBox.new()
	cooldown.name = "ChatCooldown"
	cooldown.position = Vector2(425,360)
	cooldown.size = Vector2(90,48)
	cooldown.min_value = 3
	cooldown.max_value = 600
	cooldown.step = 1
	cooldown.suffix = " s"
	cooldown.value = draft.cooldown
	cooldown.editable = not once.button_pressed
	ed.style(cooldown,21)
	panel.add_child(cooldown)
	once.toggled.connect(func(enabled): cooldown.editable = not enabled)
	ed.label(panel,"每句至少显示",530,370,200,22)
	seconds = SpinBox.new()
	seconds.name = "ChatSeconds"
	seconds.position = Vector2(750,360)
	seconds.size = Vector2(230,48)
	seconds.min_value = 1
	seconds.max_value = 8
	seconds.step = 0.1
	seconds.suffix = " s"
	seconds.value = draft.seconds
	ed.style(seconds,24)
	panel.add_child(seconds)
	for spin in [radius,cooldown,seconds]:
		ed.style(spin.get_line_edit(),23)
		spin.get_line_edit().add_theme_color_override("font_uneditable_color",Color("848a82"))
		spin.get_line_edit().add_theme_stylebox_override("read_only",ed.box(Color("efeee9")))
	scope.add_theme_color_override("font_disabled_color",Color("7a807b"))
	scope.add_theme_stylebox_override("disabled",ed.box(Color("efeee9")))
	var scroll := ScrollContainer.new()
	scroll.name = "ChatLines"
	scroll.position = Vector2(60,430)
	scroll.size = Vector2(920,220)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",8)
	scroll.add_child(rows)
	add = ed.button(panel,"＋ 加一句",60,662,190,add_line)
	add.size.y = 48
	preview = ed.label(panel,"",270,660,710,22)
	preview.size.y = 62
	preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview.max_lines_visible = 2
	preview.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	error = ed.label(panel,"",60,718,920,22)
	error.add_theme_color_override("font_color",Color("b5303b"))
	ed.button(panel,"取消",60,762,250,ed.close_modal)
	ed.button(panel,"应用会话",655,762,325,apply,true)
	trigger.item_selected.connect(trigger_changed)
	scope.item_selected.connect(func(_i): radius.editable = scope.selected==0)
	who.tooltip_text = "到达：两人同时在范围内；交互：两人分别完成过这类交互。"
	trigger_changed(trigger.selected)
	rebuild()
	name_field.grab_focus()

func trigger_changed(index: int):
	var point: bool = Schema.TRIGGERS[index]=="point"
	var entry: bool = Schema.TRIGGERS[index]=="entry"
	if point: scope.select(0)
	if entry: scope.select(1)
	scope.disabled = point or entry
	radius.editable = scope.selected==0

func rebuild():
	for row in rows.get_children():
		row.hide()
		row.queue_free()
	for i in draft.lines.size():
		var row := HBoxContainer.new()
		row.name = "Line"+str(i)
		row.add_theme_constant_override("separation",6)
		rows.add_child(row)
		var speaker := OptionButton.new()
		speaker.custom_minimum_size = Vector2(155,48)
		for title in ["小蓝","小粉","触发者","另一人","旁白"]: speaker.add_item(title)
		speaker.select(draft.lines[i].speaker)
		editor.style(speaker,22)
		speaker.add_theme_stylebox_override("normal",editor.box(Color("edf0f4")))
		speaker.add_theme_stylebox_override("hover",editor.box(Color("dbe2ec")))
		speaker.add_theme_color_override("font_hover_color",editor.INK)
		speaker.get_popup().add_theme_font_override("font",editor.game.ui.font)
		speaker.get_popup().add_theme_font_size_override("font_size",22)
		row.add_child(speaker)
		speaker.item_selected.connect(set_speaker.bind(i))
		var words := LineEdit.new()
		words.name = "Words"
		words.custom_minimum_size.y = 48
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.text = draft.lines[i].text
		words.max_length = 80
		words.placeholder_text = "这句想说什么？"
		editor.style(words,23)
		row.add_child(words)
		words.text_changed.connect(set_words.bind(i))
		words.focus_entered.connect(select_line.bind(i))
		for action in ["↑","↓","删"]:
			var button := Button.new()
			button.text = action
			button.custom_minimum_size = Vector2(42,48)
			editor.style(button,22)
			button.add_theme_stylebox_override("normal",editor.box(Color("e9edf2")))
			button.add_theme_stylebox_override("hover",editor.box(Color("dbe2ec")))
			button.add_theme_stylebox_override("disabled",editor.box(Color("f0f0ec")))
			button.add_theme_color_override("font_disabled_color",Color("b4b8b2"))
			button.add_theme_color_override("font_hover_color",editor.INK)
			row.add_child(button)
			if action=="删": button.pressed.connect(remove_line.bind(i))
			else:
				var step := -1 if action=="↑" else 1
				button.disabled = i+step<0 or i+step>=draft.lines.size()
				button.pressed.connect(move_line.bind(i,step))
	add.disabled = draft.lines.size()>=12
	refresh_preview()

func set_speaker(value: int,index: int):
	draft.lines[index].speaker = value
	selected_line = index
	refresh_preview()

func set_words(value: String,index: int):
	draft.lines[index].text = value
	selected_line = index
	refresh_preview()

func select_line(index: int):
	selected_line = index
	refresh_preview()

func refresh_preview():
	if draft.lines.is_empty():
		preview.text = "加一句，就可以开始写。"
		return
	selected_line = clampi(selected_line,0,draft.lines.size()-1)
	var line: Dictionary = draft.lines[selected_line]
	preview.text = "预览 · "+["小蓝","小粉","触发者","另一人","旁白"][line.speaker]+"："+line.text

func add_line():
	if draft.lines.size()>=12: return
	var last: int = draft.lines[-1].speaker if not draft.lines.is_empty() else 1
	draft.lines.append({"speaker":4 if last==4 else 1-last if last<2 else 5-last,"text":""})
	selected_line = draft.lines.size()-1
	rebuild()

func move_line(index: int,step: int):
	var line: Dictionary = draft.lines[index]
	draft.lines.remove_at(index)
	draft.lines.insert(index+step,line)
	selected_line = index+step
	rebuild()

func remove_line(index: int):
	draft.lines.remove_at(index)
	rebuild()

func apply():
	# Commit typed text even when Apply is clicked before Enter/focus loss.
	for spin in [radius,cooldown,seconds]:
		if spin.editable: spin.apply()
	var out := original.duplicate(true)
	out.title = name_field.text.strip_edges()
	out.trigger = Schema.TRIGGERS[trigger.selected]
	out.scope = "near" if scope.selected==0 else "map"
	out.radius = int(radius.value)
	out.who = who.selected-1
	out.once = once.button_pressed
	out.seconds = seconds.value
	out.cooldown = cooldown.value
	out.lines = draft.lines.duplicate(true)
	var validated := Schema.decode(out)
	if validated.is_empty():
		error.text = "请填写会话名称和 1–12 句非空对白，每句最多 80 字。"
		return
	out.merge(validated,true)
	if placing:
		if editor.commit(editor.items+[out]):
			editor.close_modal()
			editor.select_tool(0)
			editor.selected = [editor.items.size()-1]
			editor.sync_inspector()
	else:
		if editor.selected.size()!=1: return
		var index: int = editor.selected[0]
		var next: Array = editor.items.duplicate(true)
		next[index] = out
		if editor.commit(next):
			editor.close_modal()
			editor.selected = [index]
			editor.sync_inspector()
