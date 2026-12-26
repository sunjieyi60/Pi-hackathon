extends CanvasLayer

const PAPER := Color("faf9f6")
const INK := Color("393e4b")
var veil := ColorRect.new()

var panel := ColorRect.new()
var font := SystemFont.new()
var buttons: Array[Button] = []
var field: LineEdit
var extra: Array[Control] = []

func _ready():
	RenderingServer.set_default_clear_color(PAPER)
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
	font.font_weight = 600
	for rect in [veil,panel]:
		add_child(rect)
		rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.color = PAPER
func clear_menu():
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
	if not paused:
		veil.color.a = 0
	panel.color = Color(PAPER,0.86 if paused else 1.0)
	panel.show()
	for i in names.size():
		add_button(names[i],actions[i],489+(i-(names.size()-1)*0.5)*138)

func add_button(title: String, action: Callable, y: float):
	var button := Button.new()
	panel.add_child(button)
	button.text = title
	button.size = Vector2(410,102)
	button.position = Vector2(755,y)
	button.add_theme_font_override("font",font)
	button.add_theme_font_size_override("font_size",46)
	for state in ["normal","hover","pressed","focus"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(16)
		style.bg_color = Color.TRANSPARENT if state=="focus" else INK if state=="hover" or state=="pressed" else Color("eeefef")
		button.add_theme_stylebox_override(state,style)
		button.add_theme_color_override("font_"+state+"_color",Color.WHITE if state in ["hover","pressed"] else INK)
	button.add_theme_color_override("font_color",INK)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_entered.connect(func(): get_parent().audio.ui("ui_hover"))
	button.pressed.connect(func(): get_parent().audio.ui("ui_confirm"))
	button.pressed.connect(action)
	buttons.append(button)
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
