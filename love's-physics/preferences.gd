extends ColorRect

const ROWS := ["向左","向右","跳跃","蹲下 / 伸手","坚定不移","奉献","钩锁 / 收绳"]
const SUFFIX := ["left","right","jump","down","lock","wave","hook"]
const FLAGS := {"springs":"弹簧轨迹","circle":"钩锁范围圈","link":"可钩锁连线"}
const SYMBOLS := {KEY_LEFT:"←",KEY_RIGHT:"→",KEY_UP:"↑",KEY_DOWN:"↓",KEY_COMMA:",",KEY_PERIOD:".",KEY_SLASH:"/",KEY_SPACE:"空格",KEY_ESCAPE:"Esc",KEY_TAB:"Tab"}
var path := "user://controls.cfg"
var defaults := {}
var keys := {}
var flags := {"springs":true,"circle":true,"link":true}
var draft := {}
var options := {}
var capture := ""
var buttons := {}
var message: Label
var pages := []
var tabs := []
var block_tick := false
@onready var game = get_parent().get_parent()

func action(side: int,index: int) -> String:
	if side==0 and index==6: return "hook"
	return ("pink_" if side==0 else "blue_")+SUFFIX[index]

func _ready():
	hide()
	color = Color("faf9f6")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 7:
		for side in 2:
			var id := action(side,i)
			defaults[id] = InputMap.action_get_events(id)[0].physical_keycode
	for id in ["restart","pause_game"]:
		defaults[id] = InputMap.action_get_events(id)[0].physical_keycode
	defaults["show_keys"] = KEY_TAB
	if not InputMap.has_action("show_keys"): InputMap.add_action("show_keys")
	if get_tree().has_meta("test_input"):
		keys = defaults.duplicate()
		apply_keys()
	else: load_local()

func load_local():
	var cfg := ConfigFile.new()
	keys = defaults.duplicate()
	if cfg.load(path)==OK:
		var used := []
		var candidate := {}
		for id in defaults:
			var code = cfg.get_value("keys",id,defaults[id])
			if not code is int or code<=0 or code in used or reserved(code): break
			candidate[id] = code
			used.append(code)
		if candidate.size()==defaults.size(): keys = candidate
		for id in FLAGS:
			var state = cfg.get_value("display",id,true)
			flags[id] = state if state is bool else true
	apply_keys()

func apply_keys():
	for id in keys:
		var event := InputEventKey.new()
		event.physical_keycode = keys[id]
		InputMap.action_erase_events(id)
		InputMap.action_add_event(id,event)

func key_name(code: int) -> String:
	return SYMBOLS.get(code,OS.get_keycode_string(code))

func caption(id: String) -> String:
	return key_name(keys[id])

func hook(side: int) -> String:
	var code: int = keys[action(side,6)]
	return "[ "+key_name(code)+" ]" if code in [KEY_PERIOD,KEY_COMMA] else key_name(code)

func reserved(code: int) -> bool:
	return code>=KEY_1 and code<=KEY_7

func open():
	draft = keys.duplicate()
	options = flags.duplicate()
	capture = ""
	if buttons.is_empty(): build()
	switch_page(0)
	show()

func switch_page(index: int):
	capture = ""
	for i in 2:
		pages[i].visible = i==index
		game.editor.highlight(tabs[i],i==index)
	message.text = "点击按键后按下新键。已有按键将互换，1–7 保留给选关。" if index==0 else "显示选项只影响本机。切换页面会保留未保存的更改。"
	refresh()

func build():
	var ui = game.editor
	ui.label(self,"设置",190,54,600,50)
	for i in 2:
		pages.append(Control.new())
		add_child(pages[i])
		tabs.append(ui.button(self,["键位设置","游戏设置"][i],700+i*278,54,250,switch_page.bind(i)))
	ui.label(pages[0],"双人操作",190,165,270,30)
	ui.label(pages[0],"小粉",550,165,210,30).add_theme_color_override("font_color",game.PINK.darkened(0.16))
	ui.label(pages[0],"小蓝",830,165,210,30).add_theme_color_override("font_color",game.BLUE.darkened(0.15))
	for i in 7:
		var y := 232+84*i
		ui.label(pages[0],ROWS[i],190,y+10,295,28)
		for side in 2:
			var id := action(side,i)
			buttons[id] = ui.button(pages[0],"",476+280*side,y,244,listen.bind(id))
	ui.label(pages[0],"通用操作",1150,165,500,30)
	var names := ["重试（长按 2 秒）","暂停","按键说明"]
	var shared := ["restart","pause_game","show_keys"]
	for i in 3:
		ui.label(pages[0],names[i],1150,242+84*i,260,28)
		buttons[shared[i]] = ui.button(pages[0],"",1470,232+84*i,244,listen.bind(shared[i]))
	ui.label(pages[1],"游戏内指示",436,206,500,34)
	var y := 302
	for id in FLAGS:
		ui.label(pages[1],FLAGS[id],436,y+10,490,30)
		buttons[id] = ui.button(pages[1],"",1230,y,244,toggle.bind(id))
		y += 112
	message = ui.label(self,"",190,839,1550,25)
	ui.button(self,"恢复默认",190,925,240,reset)
	ui.button(self,"取消",1150,925,244,cancel)
	ui.button(self,"保存设置",1470,925,244,save,true)

func refresh():
	for id in draft:
		buttons[id].text = "请按键…" if id==capture else key_name(draft[id])
		game.editor.highlight(buttons[id],id==capture)
	for id in options:
		buttons[id].text = "开启" if options[id] else "关闭"
		game.editor.highlight(buttons[id],options[id])

func reset():
	draft = defaults.duplicate()
	for id in FLAGS: options[id] = true
	capture = ""
	message.text = "已恢复默认值，保存后生效。"
	refresh()

func toggle(id: String):
	capture = ""
	options[id] = not options[id]
	refresh()

func listen(id: String):
	capture = id if capture!=id else ""
	message.text = "按下希望绑定的按键，再点当前按钮取消选键。"
	refresh()

func handle(event: InputEventKey):
	if not event.pressed or event.echo: return
	var code := event.physical_keycode if event.physical_keycode else event.keycode
	if capture=="":
		if code==KEY_ESCAPE or code==keys.pause_game: cancel()
		return
	if code==0 or reserved(code):
		message.text = "1–7 为选关快捷键，请换一个键。"
		return
	var old = draft.find_key(code)
	if old!=null and old!=capture:
		draft[old] = draft[capture]
		message.text = "已交换两个动作的按键，保存后生效。"
	else:
		message.text = "按键已更新，保存后生效。"
	draft[capture] = code
	capture = ""
	refresh()

func cancel():
	hide()
	capture = ""
	block_tick = true

func save():
	var cfg := ConfigFile.new()
	for id in draft: cfg.set_value("keys",id,draft[id])
	for id in options: cfg.set_value("display",id,options[id])
	if cfg.save(path)!=OK:
		message.text = "写入失败，请检查存档目录后重试。"
		return
	keys = draft.duplicate()
	flags = options.duplicate()
	apply_keys()
	game.art.queue_redraw()
	cancel()
