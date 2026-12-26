extends CanvasLayer

const Icons = preload("res://achievement_icons.gd")
var root := Control.new()
var card := PanelContainer.new()
var icon: TextureRect
var chapter := Label.new()
var title := Label.new()
var detail := Label.new()
var additional := Label.new()
var progress := ProgressBar.new()
var shown := {}
var primary := ""
var remaining := 0.0
var age := 0.0
@onready var game = get_parent().get_parent()

func _ready():
	layer = 20
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	card.offset_left = -558
	card.offset_right = -30
	card.offset_top = 30
	card.offset_bottom = 168
	var style := StyleBoxFlat.new()
	style.bg_color = Color("fffdf7")
	style.border_color = Color("d8d8c9")
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	card.add_theme_stylebox_override("panel",style)
	var margin := MarginContainer.new()
	for edge in ["left","right"]: margin.add_theme_constant_override("margin_"+edge,16)
	for edge in ["top","bottom"]: margin.add_theme_constant_override("margin_"+edge,12)
	card.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",16)
	margin.add_child(row)
	icon = Icons.view("secret",72)
	icon.custom_minimum_size = Vector2(72,72)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",3)
	row.add_child(column)
	for label in [chapter,title,detail,additional]:
		label.add_theme_font_override("font",game.ui.font)
		label.add_theme_color_override("font_color",Color("393e4b"))
		column.add_child(label)
	chapter.add_theme_font_size_override("font_size",16)
	chapter.add_theme_color_override("font_color",Color("71806a"))
	title.add_theme_font_size_override("font_size",26)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.add_theme_font_size_override("font_size",19)
	additional.add_theme_font_size_override("font_size",16)
	additional.add_theme_color_override("font_color",Color("71806a"))
	column.add_child(progress)
	progress.show_percentage = false
	progress.custom_minimum_size.y = 3
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("9eae93")
	progress.add_theme_stylebox_override("fill",fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("efeee6")
	progress.add_theme_stylebox_override("background",bg)
	for node in root.find_children("*","Control",true,false): node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.hide()

func offer(id: String):
	var awards = get_parent()
	if remaining<=0 or (primary!="" and awards.definitions[primary].chapter!=awards.definitions[id].chapter):
		shown.clear()
		primary = id
		remaining = 3.4
		age = 0
	shown[id] = true
	if int(awards.definitions[id].get("priority",0))>int(awards.definitions[primary].get("priority",0)): primary = id
	var d: Dictionary = awards.definitions[primary]
	chapter.text = "%02d · %s　共同收集"%[d.chapter,game.Campaign.NAMES[d.chapter-1]]
	title.text = d.title
	detail.text = d.get("flavor",d.description)
	icon.texture = Icons.texture(d.get("icon",primary))
	additional.text = "另有 %d 项，已放进成就册"%(shown.size()-1) if shown.size()>1 else ""
	additional.visible = shown.size()>1

func _process(dt: float):
	var active: bool = game.mode in [game.Mode.PLAY,game.Mode.FADE] and not game.prefs.visible
	card.visible = remaining>0 and active
	if not active: return
	remaining = maxf(0,remaining-dt)
	age += dt
	card.modulate.a = minf(clampf(age/0.18,0,1),clampf(remaining/0.25,0,1))
	progress.value = remaining/3.4*100
