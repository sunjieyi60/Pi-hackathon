extends Node
# This node owns only the end-of-run choices. Gameplay remains on the host.
const THEMES := ["爱是包容","爱是支持","爱是帮助","爱是坚定","爱是奉献","爱是牵挂","爱是信任"]
var completed := PackedInt32Array()
var picks := [-1,-1]
var confirmed := [false,false]
var released := false
var record := {}
var cards := ConfigFile.new()
var path := "user://postcards.cfg"
@onready var game = get_parent()
@onready var ui = game.ui
@onready var lan = game.lan

func _ready():
	if FileAccess.file_exists(path):
		cards.load(path)

func finish():
	if completed.is_empty():
		game.title()
		return
	if lan.is_host():
		open_choices.rpc_id(lan.partner,lan.epoch,completed)
	show_choices()

@rpc("authority","call_remote","reliable")
func open_choices(epoch: int,levels: PackedInt32Array):
	if not lan.is_guest() or epoch!=lan.epoch or levels.is_empty(): return
	for n in levels:
		if n<1 or n>(8 if game.chapter else THEMES.size()): return
	completed = levels
	show_choices()

func show_choices():
	if game.chapter==8: game.prefs.unlock()
	game.mode = game.Mode.CHOICE
	game.art.hide()
	game.world.hide()
	lan.reset_controls()
	picks = [-1,-1]
	confirmed = [false,false]
	record = {}
	released = false
	render()

func caption(n: int) -> String:
	return "%02d　%s" % [n, game.Campaign.NAMES[n-1] if game.chapter else THEMES[n-1]]

func render():
	ui.menu(["跳过"],[leave])
	ui.buttons[0].position.y = 815
	ui.note("丘比特　·　一路走来，你最喜欢哪一关？",155,46)
	ui.note("左右翻看，向下确认。揭晓前再按一次向下可以改选。",260,30)
	for i in 2:
		var team := "blue" if i==0 else "pink"
		var text := "小蓝" if i==0 else "小粉"
		for suffix in ["_left","_right","_down"]: text += "　"+game.prefs.caption(team+suffix)
		if lan.active() and i==int(lan.is_host()): text += "　（你）"
		var label = ui.note(text,425,38)
		label.position.x = 250 if i==0 else 1030
		label.size.x = 640
		label.add_theme_color_override("font_color",game.BLUE if i==0 else game.PINK)
		var choice := "请翻看"
		if confirmed[i]: choice = "选好了"
		elif picks[i]>=0: choice = caption(completed[picks[i]])
		var value = ui.note(choice,535,42)
		value.position.x = label.position.x
		value.size.x = 640

func tick():
	if Input.is_action_just_pressed("pause_game"):
		leave()
		return
	if not released:
		for team in ["blue","pink"]:
			for key in ["_left","_right","_down"]:
				if Input.is_action_pressed(team+key): return
		released = true
		return
	for i in 2:
		if lan.is_host() and i==0: continue
		var team := "blue" if i==0 else "pink"
		for action in ["_left","_right","_down"]:
			if Input.is_action_just_pressed(team+action):
				var move := -1 if action=="_left" else 1 if action=="_right" else 0
				if lan.is_guest():
					submit.rpc_id(1,lan.epoch,move)
				else:
					choose(i,move)
				break
		if game.mode!=game.Mode.CHOICE: return

@rpc("any_peer","call_remote","reliable")
func submit(epoch: int,move: int):
	if not lan.from_guest() or epoch!=lan.epoch or game.mode!=game.Mode.CHOICE: return
	if move==2: leave()
	elif move in [-1,0,1]: choose(0,move)

func choose(i: int,move: int):
	if move==0:
		if picks[i]<0: return
		confirmed[i] = not confirmed[i]
	elif not confirmed[i]:
		if picks[i]<0: picks[i] = 0 if move>0 else completed.size()-1
		else: picks[i] = posmod(picks[i]+move,completed.size())
	if confirmed[0] and confirmed[1]:
		var id := str(int(Time.get_unix_time_from_system()*1000000))
		if lan.is_host(): reveal.rpc_id(lan.partner,lan.epoch,picks,id)
		save(id)
	else:
		if lan.is_host(): update.rpc_id(lan.partner,lan.epoch,picks,confirmed)
		render()

@rpc("authority","call_remote","reliable")
func update(epoch: int,indices: Array,flags: Array):
	if not lan.is_guest() or epoch!=lan.epoch or game.mode!=game.Mode.CHOICE: return
	picks = indices
	confirmed = flags
	render()

@rpc("authority","call_remote","reliable")
func reveal(epoch: int,indices: Array,id: String):
	if not lan.is_guest() or epoch!=lan.epoch or game.mode!=game.Mode.CHOICE: return
	picks = indices
	save(id)

func save(id: String):
	game.mode = game.Mode.CARD
	var blue := completed[picks[0]]
	var pink := completed[picks[1]]
	record = {"id":id,"blue":blue,"pink":pink,"blue_label":caption(blue),"pink_label":caption(pink)}
	store_card()

func store_card():
	cards.set_value("runs",record.id,record)
	var ok := path.is_empty() or cards.save(path)==OK
	if not ok: cards.erase_section_key("runs",record.id)
	display(record)
	if not ok:
		ui.menu(["重试保存","返回标题"],[store_card,game.title])
		ui.note("未能写入收藏　"+record.blue_label+"　·　"+record.pink_label,220,36)

func display(card: Dictionary):
	var items := ["返回标题"]
	var actions := [game.title]
	if lan.is_host():
		items.push_front("再次选关")
		actions.push_front(leave)
	elif not lan.active():
		items.push_front("空白技能卡")
		actions.push_front(draft)
	ui.menu(items,actions)
	for button in ui.buttons: button.position.y += 220
	ui.note("我们的收藏",118,50)
	ui.note("小蓝　"+card.blue_label+"　　　　小粉　"+card.pink_label,295,42)
	ui.note("同一个选择，你们想起的是同一件事吗？" if card.blue==card.pink else "愿意讲讲，你想到的是哪一刻吗？",430,32)
	if lan.is_guest(): ui.note("等待房主再次选关，返回标题将离开房间",570,26)

func browse(offset := 0):
	game.mode = game.Mode.CARD
	var ids := cards.get_section_keys("runs")
	var index := posmod(ids.size()-1-offset,ids.size())
	display(cards.get_value("runs",ids[index]))
	ui.note("第 %d 次同行　/　共 %d 次" % [index+1,ids.size()],205,28)
	if ids.size()>1:
		ui.buttons[0].position.y += 125
		ui.buttons[1].position.y += 125
		ui.add_button("上一张",browse.bind(offset+1),560)

func draft():
	game.mode = game.Mode.CARD
	ui.menu(["保存草稿","返回标题"],[save_draft,game.title])
	for button in ui.buttons: button.position.y += 300
	ui.note("空白技能卡　·　本机草稿",75,42)
	var prompts := ["希望同伴感受到什么？","用哪些动作？两个人如何分工？","成功时能看到什么反馈？","怎样复位？试玩时观察什么？"]
	for i in prompts.size():
		ui.note(prompts[i],162+i*135,28)
		var input := LineEdit.new()
		input.position = Vector2(360,212+i*135)
		input.size = Vector2(1200,60)
		input.add_theme_font_override("font",ui.font)
		input.add_theme_font_size_override("font_size",30)
		input.max_length = 120
		input.text = cards.get_value("draft",str(i),"")
		ui.panel.add_child(input)
		ui.extra.append(input)

func save_draft():
	var i := 0
	for item in ui.extra:
		if item is LineEdit:
			cards.set_value("draft",str(i),item.text)
			i += 1
	ui.buttons[0].text = "已保存" if path.is_empty() or cards.save(path)==OK else "写入失败，重试"

func leave():
	if lan.is_guest():
		submit.rpc_id(1,lan.epoch,2)
	elif lan.is_host():
		back_to_room.rpc_id(lan.partner,lan.epoch)
		completed.clear()
		game.select_level()
	else:
		game.title()

@rpc("authority","call_remote","reliable")
func back_to_room(epoch: int):
	if lan.is_guest() and epoch==lan.epoch:
		completed.clear()
		game.waiting("已加入 · 你是小蓝，等待小粉选关")
