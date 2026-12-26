extends CanvasLayer

const PAPER := Color("faf5e8")
const INK := Color("243048")
const TitleArt = preload("res://title_art.gd")
var veil := ColorRect.new()
var splash := TitleArt.new()
var panel := ColorRect.new()
var font := SystemFont.new()
var buttons: Array[Button] = []
var field: LineEdit
var extra: Array[Control] = []
var selected: Button
var clock := 0.0
@onready var game = get_parent()

func _ready():
	RenderingServer.set_default_clear_color(PAPER)
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
	font.font_weight = 700
	add_child(veil)
	add_child(splash)
	add_child(panel)
	for rect in [veil,panel]:
		rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.color = PAPER
	panel.draw.connect(ornament)

func ornament():
	if game.mode==game.Mode.TITLE: return
	for side in [-1,1]:
		var center := Vector2(960+side*1100,540)
		for i in 3:
			panel.draw_arc(center,290+55*i,0,TAU,100,Color(INK,0.08),2,true)
			var p := center+Vector2(-side,0).rotated(side*(0.48-i*0.47+0.1*sin(clock*0.5)))*(290+55*i)
			TitleArt.star(panel,p,13,Color("bd914a",0.55))

func clear_menu():
	selected = null
	splash.hide()
	panel.modulate.a = 1
	for item in extra:
		item.hide()
		item.queue_free()
	extra.clear()
	for button in buttons:
		button.hide()
		button.queue_free()
	buttons.clear()
	panel.hide()

func menu(names: Array, actions: Array, paused := false):
	clear_menu()
	if not paused: veil.color.a = 0
	panel.color = Color(PAPER,0.91 if paused else 1.0)
	panel.show()
	for i in names.size():
		add_button(names[i],actions[i],499+(i-(names.size()-1)*0.5)*99)

func title_menu(names:Array,actions:Array):
	menu(names,actions)
	panel.color = Color.TRANSPARENT
	splash.show()
	panel.visible = game.demo.menu
	for i in buttons.size():
		var b := buttons[i]
		b.size.y = 73
		b.position.y = 389+(8-buttons.size())*38+i*78
		b.add_theme_font_size_override("font_size",43)

func column(first:int,y:float,step:float,size_:int):
	for i in range(first,buttons.size()):
		var b := buttons[i]
		b.add_theme_font_size_override("font_size",size_)
		b.size = Vector2(560,step-3)
		b.position = Vector2(680,y+step*(i-first))

func plain(b:Button):
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font",font)
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.mouse_entered.connect(func():
		if b.is_visible_in_tree() and not b.disabled: choose(b))
	b.add_theme_color_override("font_disabled_color",Color("8a8c8b"))
	style_text(b,false)

func style_text(b:Button,active:bool):
	var dark: bool = game.mode==game.Mode.TITLE and b.get_parent()==panel
	var color := Color("fff8df") if dark else INK
	if active:
		color = Color("abffc0").lerp(Color("ffe663"),0.5+0.5*sin(clock*16))
	b.add_theme_constant_override("outline_size",10 if dark or active else 0)
	b.add_theme_color_override("font_outline_color",Color("17213c"))
	for key in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color"]:
		b.add_theme_color_override(key,color)

func choose(b:Button):
	if is_instance_valid(selected) and selected!=b: style_text(selected,false)
	selected = b
	style_text(b,true)

func available() -> Array:
	if game.prefs.visible: return game.prefs.entries()
	if game.editor.visible and game.editor.in_browser: return game.editor.browser_actions.filter(func(b):return not b.disabled)
	return buttons.filter(func(b):return b.is_visible_in_tree() and not b.disabled)

func _process(dt):
	clock += dt
	if splash.visible:
		splash.queue_redraw()
		panel.modulate.a = smoothstep(0,1,game.demo.reveal)
	if not panel.visible and not game.prefs.visible and not (game.editor.visible and game.editor.in_browser): return
	if not splash.visible: panel.queue_redraw()
	var list := available()
	if not list.is_empty():
		if not is_instance_valid(selected) or not list.has(selected): choose(list[0])
		else: style_text(selected,true)

func navigate(code:int) -> bool:
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is ItemList: return false
	var list := available()
	if list.is_empty(): return false
	var i := list.find(selected)
	if code in [KEY_UP,KEY_DOWN,KEY_W,KEY_S]:
		var step := -1 if code in [KEY_UP,KEY_W] else 1
		choose(list[wrapi(maxi(i,0)+step,0,list.size())])
		game.soundtrack.emit("ui_hover")
	elif code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		list[maxi(i,0)].pressed.emit()
	else: return false
	return true

func add_button(title: String, action: Callable, y: float):
	var b := Button.new()
	panel.add_child(b)
	b.text = title
	b.size = Vector2(410,82)
	b.position = Vector2(755,y)
	b.add_theme_font_size_override("font_size",40)
	plain(b)
	b.mouse_entered.connect(func(): get_parent().audio.ui("ui_hover"))
	b.pressed.connect(func(): get_parent().audio.ui("ui_confirm"))
	b.pressed.connect(action)
	buttons.append(b)

func begin():
	clear_menu()
	veil.color.a = 1.0

func note(content: String, y: int, size: int):
	var label := Label.new()
	label.text = content
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",font)
	label.add_theme_color_override("font_color",INK)
	label.add_theme_font_size_override("font_size",size)
	label.position = Vector2(50,y)
	label.size.x = 1820
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)
	extra.append(label)
	return label

func room(message: String, host: Callable, join: Callable, back: Callable):
	menu(["创建房间 · 小粉","加入房间 · 小蓝","返回"],[host,func(): join.call(field.text.strip_edges()),back])
	note("局域网双人",75,52)
	note("同一可信网络内，房主创建房间，另一位输入房主的 IPv4 地址",172,30)
	field = LineEdit.new()
	field.placeholder_text = "房主 IPv4 地址"
	field.max_length = 15
	field.add_theme_font_override("font",font)
	field.add_theme_font_size_override("font_size",34)
	field.position = Vector2(690,246)
	field.size = Vector2(540,68)
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.text_submitted.connect(func(ip): join.call(ip.strip_edges()))
	panel.add_child(field)
	extra.append(field)
	note(message,870,31)
