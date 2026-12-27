extends ColorRect

const ROWS := ["向左","向右","跳跃","蹲下 / 伸手","坚定不移","奉献","钩锁 / 收绳"]
const SUFFIX := ["left","right","jump","down","lock","wave","hook"]
var cleared := false
const FLAGS := {"select":"允许选关","springs":"弹簧轨迹","circle":"钩锁范围圈","link":"可钩锁连线","net_blue":"联机提示采用小蓝键位"}
const SYMBOLS := {KEY_LEFT:"←",KEY_RIGHT:"→",KEY_UP:"↑",KEY_DOWN:"↓",KEY_COMMA:",",KEY_PERIOD:".",KEY_SLASH:"/",KEY_SPACE:"空格",KEY_ESCAPE:"Esc",KEY_TAB:"Tab"}
var path := "user://controls.cfg"
var defaults := {}
var keys := {}
var flags := {"select":false,"springs":true,"circle":true,"link":true,"net_blue":false}
var draft := {}
var options := {}
var audio_draft := {}
var audio_sliders := {}
var audio_labels := {}
var capture := ""
var buttons := {}
var message: Label
var pages := []
var tabs := []
var menu_actions := []
var reset_buttons := []
var reset_dialog: ConfirmationDialog
var reset_kind := ""
var block_tick := false
@onready var game = get_parent().get_parent()

func action(side: int,index: int) -> String:
	if side==0 and index==6: return "hook"
	return ("pink_" if side==0 else "blue_")+SUFFIX[index]

func _ready():
	hide()
	color = Color("faf5e8")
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
		cleared = cfg.get_value("progress","cleared",false)==true
		var used := []
		var candidate := {}
		for id in defaults:
			var code = cfg.get_value("keys",id,defaults[id])
			if not code is int or code<=0 or code in used or reserved(code): break
			candidate[id] = code
			used.append(code)
		if candidate.size()==defaults.size(): keys = candidate
		for id in FLAGS:
			var state = cfg.get_value("display",id,(id!="select" or cleared) and id!="net_blue")
			flags[id] = state if state is bool else ((id!="select" or cleared) and id!="net_blue")
	for bus in game.audio.DEFAULTS:
		var v = cfg.get_value("audio",bus,game.audio.DEFAULTS[bus])
		game.audio.volumes[bus] = clampf(float(v),0,1) if (v is int or v is float) and is_finite(float(v)) else game.audio.DEFAULTS[bus]
	game.audio.apply(game.audio.volumes)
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
	audio_draft = game.audio.volumes.duplicate()
	draft = keys.duplicate()
	options = flags.duplicate()
	capture = ""
	if buttons.is_empty(): build()
	switch_page(0)
	show()

func switch_page(index: int):
	capture = ""
	for i in 3:
		pages[i].visible = i==index
		tabs[i].text = ("·  " if i==index else "")+["键位设置","游戏设置","声音设置"][i]+("  ·" if i==index else "")
	message.text = "点击按键后按下新键。已有按键将互换，1–7 用于旧版关卡切换。" if index==0 else "通关后默认开启选关。联机时由房主选关，指示选项只影响本机。" if index==1 else ""
	refresh()

func build():
	var ui = game.editor
	ui.label(self,"设置",166,99,260,52)
	for i in 3:
		pages.append(Control.new())
		add_child(pages[i])
		tabs.append(ui.button(self,["键位设置","游戏设置","声音设置"][i],93,260+i*92,250,switch_page.bind(i)))
	ui.label(pages[0],"双人操作",465,165,270,30)
	ui.label(pages[0],"小粉",840,165,210,30).add_theme_color_override("font_color",game.PINK.darkened(0.16))
	ui.label(pages[0],"小蓝",1080,165,210,30).add_theme_color_override("font_color",game.BLUE.darkened(0.15))
	for i in 7:
		var y := 232+84*i
		ui.label(pages[0],ROWS[i],465,y+10,295,28)
		for side in 2:
			var id := action(side,i)
			buttons[id] = ui.button(pages[0],"",760+240*side,y,220,listen.bind(id))
	ui.label(pages[0],"通用操作",1310,165,500,30)
	var names := ["重试（长按 2 秒）","暂停","按键说明"]
	var shared := ["restart","pause_game","show_keys"]
	for i in 3:
		ui.label(pages[0],names[i],1310,242+84*i,260,28)
		buttons[shared[i]] = ui.button(pages[0],"",1600,232+84*i,205,listen.bind(shared[i]))
	ui.label(pages[1],"选关与游戏内指示",436,206,500,34)
	var y := 266
	for id in FLAGS:
		ui.label(pages[1],FLAGS[id],436,y+10,490,30)
		buttons[id] = ui.button(pages[1],"",1230,y,244,toggle.bind(id))
		y += 86
	for kind in ["统计","成就"]:
		var b = ui.button(pages[1],"重置"+kind,436+reset_buttons.size()*400,730,350,confirm_records_reset.bind(kind))
		reset_buttons.append(b)
	ui.label(pages[2],"音量设置",436,206,1100,34)
	var audio_names := {"Master":"主音量","SFX":"音效音量","UI":"界面音量","Music":"音乐音量"}
	var row := 0
	for bus in game.audio.DEFAULTS:
		var y_audio := 300+row*115
		ui.label(pages[2],audio_names[bus],436,y_audio,300,30)
		var slider := HSlider.new()
		slider.position = Vector2(780,y_audio)
		slider.size = Vector2(620,52)
		slider.min_value = 0
		slider.max_value = 1
		slider.step = 0.01
		slider.value_changed.connect(preview_volume.bind(bus))
		slider.drag_ended.connect(func(changed):
			if changed: game.audio.ui("ui_confirm"))
		pages[2].add_child(slider)
		audio_sliders[bus] = slider
		audio_labels[bus] = ui.label(pages[2],"",1470,y_audio,200,30)
		row += 1
	message = ui.label(self,"",435,871,1374,25)
	menu_actions = [ui.button(self,"恢复默认",98,626,240,reset),
		ui.button(self,"取消",98,718,240,cancel),ui.button(self,"保存设置",98,810,240,save)]
	for b in tabs+buttons.values()+menu_actions:
		game.ui.plain(b)
	for b in menu_actions: b.size.y = 54
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _draw():
	draw_line(Vector2(388,145),Vector2(388,925),Color("ded4bc"),2,true)
	for y in [145,925]:
		preload("res://title_art.gd").star(self,Vector2(388,y),12,Color("c99846"))

func entries() -> Array:
	return (tabs+menu_actions+buttons.values()+reset_buttons).filter(func(b):return b.is_visible_in_tree())

func refresh():
	for b in reset_buttons:
		b.disabled=game.mode!=game.Mode.TITLE or game.lan.active()
		b.tooltip_text="请在未联机的首页重置" if b.disabled else ""
	for bus in audio_sliders:
		audio_sliders[bus].set_value_no_signal(audio_draft[bus])
		audio_labels[bus].text = "静音" if audio_draft[bus]<=0 else "%d %%"%roundi(audio_draft[bus]*100)
	for id in draft:
		buttons[id].text = "请按键…" if id==capture else key_name(draft[id])
	for id in options:
		buttons[id].text = "开启" if options[id] else "关闭"

func reset():
	audio_draft = game.audio.DEFAULTS.duplicate()
	game.audio.apply(audio_draft)
	draft = defaults.duplicate()
	for id in FLAGS: options[id] = (id!="select" or cleared) and id!="net_blue"
	capture = ""
	message.text = "已恢复默认值，保存后生效。"
	refresh()

func toggle(id: String):
	capture = ""
	options[id] = not options[id]
	refresh()

func listen(id: String):
	capture = id if capture!=id else ""
	message.text = "按下希望绑定的按键，再点当前按键取消选键。"
	refresh()

func handle(event: InputEventKey):
	if is_instance_valid(reset_dialog) and reset_dialog.visible: return
	if not event.pressed or event.echo: return
	var code := event.physical_keycode if event.physical_keycode else event.keycode
	if capture=="":
		if code==KEY_ESCAPE or code==keys.pause_game: cancel()
		else: game.ui.navigate(code)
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
	game.audio.apply(game.audio.volumes)
	hide()
	capture = ""
	block_tick = true

func save():
	var cfg := ConfigFile.new()
	cfg.set_value("progress","cleared",cleared)
	for id in draft: cfg.set_value("keys",id,draft[id])
	for id in options: cfg.set_value("display",id,options[id])
	for bus in audio_draft: cfg.set_value("audio",bus,audio_draft[bus])
	if cfg.save(path)!=OK:
		message.text = "写入失败，请检查存档目录后重试。"
		return
	game.audio.volumes = audio_draft.duplicate()
	game.audio.apply(game.audio.volumes)
	keys = draft.duplicate()
	flags = options.duplicate()
	apply_keys()
	game.art.queue_redraw()
	cancel()

func unlock():
	if cleared: return
	cleared = true
	flags.select = true
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value("progress","cleared",true)
	cfg.set_value("display","select",true)
	if cfg.save(path)!=OK: push_warning("无法保存选关设置")

func preview_volume(value: float,bus: String):
	audio_draft[bus] = value
	game.audio.apply(audio_draft)
	audio_labels[bus].text = "静音" if value<=0 else "%d %%"%roundi(value*100)

func confirm_records_reset(kind: String):
	if game.mode!=game.Mode.TITLE or game.lan.active(): return
	capture=""
	reset_kind=kind
	if not is_instance_valid(reset_dialog):
		reset_dialog=ConfirmationDialog.new()
		reset_dialog.get_label().add_theme_font_override("font",game.ui.font)
		reset_dialog.get_label().add_theme_font_size_override("font_size",24)
		reset_dialog.get_ok_button().text="确认重置"
		reset_dialog.get_cancel_button().text="取消"
		reset_dialog.confirmed.connect(reset_records_confirmed)
		add_child(reset_dialog)
	reset_dialog.title="重置"+kind
	reset_dialog.dialog_text="清除本机全部游玩统计、逐关记录和整局纪念？\n成就保留。此操作无法撤销。" if kind=="统计" else "清除本机全部已解锁成就？\n游玩统计保留。此操作无法撤销。"
	reset_dialog.popup_centered(Vector2i(780,250))

func reset_records_confirmed():
	var ok: bool = game.stats.clear_local_records() if reset_kind=="统计" else game.achievements.clear_local_records()
	message.text="已重置"+reset_kind+"。" if ok else "重置失败，请回到未联机的首页重试，并检查存档目录。"
