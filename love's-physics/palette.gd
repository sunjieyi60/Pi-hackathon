extends Control

const Tiles = preload("res://tile_library.gd")
const PAGE := 28
var ed
var section := 0
var page := 0
var ids := []
var kind := ""
var sections := {}
var filter: Button
var only_used := false
var cells := []
var heading: Label
var counter: Label
var current: Label
var clear_button: Button

func attach(editor):
	ed = editor
	position = Vector2(32,144)
	size = Vector2(284,810)
	ed.add_child(self)
	arrow(0,0,func(): switch(-1))
	arrow(236,0,func(): switch(1))
	heading = ed.label(self,"",50,5,184,26)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in PAGE:
		var b: Button = ed.button(self,"",i%4*72,62+floori(i/4.0)*72,66,pick.bind(i))
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = TEXTURE_FILTER_NEAREST
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		icon.position = Vector2(7,7)
		icon.size = Vector2(52,52)
		b.add_child(icon)
		cells.append(b)
	arrow(0,574,func(): turn_page(-1))
	arrow(236,574,func(): turn_page(1))
	counter = ed.label(self,"",50,579,184,24)
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	current = ed.label(self,"",0,636,284,20)
	current.clip_text = true
	clear_button = ed.button(self,"纯色",0,680,284,ed.choose_skin.bind(""))
	clear_button.size.y = 56
	filter = ed.button(self,"模板用图",0,748,284,toggle_filter)
	filter.size.y = 58
	refresh()

func arrow(x,y,action):
	var b: Button = ed.button(self,"‹" if x==0 else "›",x,y,48,action)
	b.size.y = 48

func toggle_filter():
	only_used = not only_used
	rebuild()

func rebuild():
	kind = ed.palette_kind()
	ed.highlight(filter,only_used)
	sections = Tiles.catalog(kind).duplicate()
	if only_used:
		var used: Array = ed.Worlds.backdrop_ids(ed.scenery) if kind=="background" else []
		var source: Array = ed.source_tiles if not ed.source_tiles.is_empty() else ed.items
		for t in source:
			var id: String = t.get("skin","")
			if id!="" and id not in used and Tiles.accepts(kind,id): used.append(id)
		sections = {"模板用图":used}
	if sections.is_empty(): sections = {"请选类型":[]}
	section = 0
	for i in sections.size():
		if ed.selected_skin in sections.values()[i]:
			section = i
			break
	switch(0)
	if ed.selected_skin in ids: turn_page(floori(ids.find(ed.selected_skin)/float(PAGE)))

func switch(delta: int):
	section = posmod(section+delta,sections.size())
	heading.text = sections.keys()[section]
	ids = sections[heading.text]
	page = 0
	turn_page(0)

func turn_page(delta: int):
	var pages := maxi(1,ceili(float(ids.size())/PAGE))
	page = posmod(page+delta,pages)
	counter.text = "%d / %d" % [page+1,pages]
	if ids.is_empty(): counter.text = "暂无图块"
	for i in PAGE:
		var j := page*PAGE+i
		var b: Button = cells[i]
		b.visible = j<ids.size()
		if b.visible:
			b.tooltip_text = ids[j]
			b.get_child(0).texture = Tiles.deck_texture(ids[j]) if kind=="platform" else Tiles.image(ids[j])
	refresh()

func pick(i: int):
	ed.choose_skin(ids[page*PAGE+i])

func refresh():
	if kind!=ed.palette_kind() or sections.is_empty():
		rebuild()
		return
	clear_button.disabled = kind in ["","decor"] or kind in ed.Maps.ZONES or kind=="checkpoint"
	clear_button.text = "请选择图像" if kind=="decor" else "纯色"
	current.text = "当前  " + ("纯色" if ed.selected_skin=="" else ed.selected_skin)
	ed.highlight(clear_button,ed.selected_skin=="")
	for b in cells:
		ed.highlight(b,b.tooltip_text==ed.selected_skin)
