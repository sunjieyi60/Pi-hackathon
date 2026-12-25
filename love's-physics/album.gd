extends Node
# This node owns only the end-of-run choices. Gameplay remains on the host.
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
		if n<1 or n>game.Art.LESSONS.size(): return
	completed = levels
	show_choices()

func show_choices():
	game.mode = game.Mode.CHOICE
	game.art.hide()
	game.overlay.hide()
	game.story.hide()
	game.journey.hide()
	game.world.hide()
	lan.reset_controls()
	picks = [-1,-1]
	confirmed = [false,false]
	record = {}
	released = false
	render()

func caption(n: int) -> String:
	return "%02d　%s" % [n, game.Art.LESSONS[n-1]]

func render():
	ui.menu(["跳过"],[leave])
	ui.buttons[0].position.y = 815
	ui.note(summary(totals),683,30)
	ui.note("红帆回港了。",90,33)
	ui.note("你最想留下哪一幕？",169,46)
	ui.note("A / D 翻看，S 确认。揭晓前再按 S 可以改选。" if lan.active() else "左右翻看，向下确认。揭晓前再按一次向下可以改选。",260,30)
	for i in 2:
		var text: String = ("小蓝　" if i==0 else "小粉　")+lan.key_label(i,"←  →  ↓" if i==0 else "A  D  S")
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
		for team in (["pink"] if lan.active() else ["blue","pink"]):
			for key in ["_left","_right","_down"]:
				if Input.is_action_pressed(team+key): return
		released = true
		return
	for i in 2:
		if lan.active() and i!=int(lan.is_host()): continue
		var team: String = lan.layout(i)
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
	if not cards.has_section("runs"):
		qualities(int(cards.get_section_keys("quality_cards")[0]))
		return
	var ids := cards.get_section_keys("runs")
	var index := posmod(ids.size()-1-offset,ids.size())
	display(cards.get_value("runs",ids[index]))
	ui.note("第 %d 次同行　/　共 %d 次" % [index+1,ids.size()],205,28)
	if ids.size()>1:
		ui.add_button("上一张",browse.bind(offset+1),566)
		ui.buttons[2].position.x = 307
		ui.buttons[0].position.x = 1203
		ui.buttons[0].position.y = 566

	if cards.has_section("quality_cards"):
		ui.add_button("品质卡册",qualities.bind(int(cards.get_section_keys("quality_cards")[0])),944)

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

var stats := {}
var totals := {}
var hugging := false
var hug_time := 0.0
var hug_latch := false
var streak := 0.0
var saved := true

func blank() -> Dictionary:
	return {"time":0.0,"hands":0.0,"hug":0,"wave":0,"pull":0,"light":0,"lever":0,"rhythm":0.0,"support":0.0,"jump":0,"swing":0.0,"shared_time":0.0,"moving":false,"meet":0.0}

func new_run():
	completed.clear()
	totals = blank()

func new_attempt():
	if totals.is_empty(): totals = blank()
	stats = blank()
	hugging = false
	hug_latch = false
	hug_time = 0
	streak = 0

func count_event(key: String,amount=1):
	stats[key] += amount
	totals[key] += amount

func track(dt: float):
	count_event("time",dt)
	if game.swung and not game.goal_ready: count_event("swing",dt)
	if game.level==1:
		if game.actors[0].velocity.x or game.actors[1].velocity.x: stats.moving = true
		if stats.moving: stats.meet += dt
	if game.holder>=0: count_event("hands",dt)
	var a = game.actors[0]
	var b = game.actors[1]
	for i in 2:
		var rider = game.actors[i]
		if rider.supported and game.actors[1-i].remaining>0: count_event("support",dt)
		if rider.jumped_from_head: count_event("jump")
		rider.jumped_from_head = false
	var dx: float = b.position.x-a.position.x
	var close: bool = absf(dx)<=80 and absf(a.position.y-b.position.y)<2
	if not close: hug_latch = false
	var ready: bool = close and a.facing*dx>0 and b.facing*dx<0 and game.helper<0 and game.holder<0 and game.swinger<0
	for i in 2:
		var actor = game.actors[i]
		ready = ready and actor.remaining<=0 and actor.is_on_floor() and actor.using(game.Player.DOWN) and actor.move_axis()==0 and not game.journey.at_switch(i)
	hug_time = hug_time+dt if ready else 0.0
	hugging = hug_time>=0.6-0.00001
	if hugging:
		a.arm = Vector2(dx/2,-23)
		b.arm = Vector2(-dx/2,-23)
		if not hug_latch:
			count_event("hug")
			hug_latch = true

func unlocked(n: int) -> bool:
	return cards.has_section_key("quality_cards",str(n))

func summary(values: Dictionary) -> String:
	if values.is_empty(): return ""
	return "同行 %.1f 秒　牵手 %.1f 秒　拥抱 %d 次　奉献 %d 次" % [values.time,values.hands,values.hug,values.wave]

func highlight(n: int,v: Dictionary) -> String:
	if not saved: return "未能写入磁盘，本次记录暂存于内存"
	if v.is_empty(): return ""
	match n:
		1: return "走了 %.1f 秒，我们碰面了" % v.get("meet",v.time)
		2:
			if v.jump: return "借着你的肩膀，跳了 %d 次" % v.jump
		3:
			if v.pull: return "成功拉起彼此 %d 次" % v.pull
		4:
			if v.support>0: return "有 %.1f 秒，你是我的落脚点" % v.support
		5:
			if v.wave: return "把力量送给对方 %d 次" % v.wave
		6: return "在半空牵了 %.1f 秒的手" % v.hands
		7:
			if v.get("swing",0)>0: return "从挂绳到落地，过了 %.1f 秒" % v.swing
		8: return "桥上最合拍的 %.1f 秒" % v.rhythm
		9:
			if v.get("shared_time",0)>0: return "共用一束光，走了 %.1f 秒" % v.shared_time
		10:
			if v.light: return "有 %d 次，光从你身上飞向我" % v.light
		11: return "从两个视角，打开了 %d 个机关" % v.lever
		12: return "同行 %.1f 秒，再一次站到了一起" % v.time
	return "一起走了 %.1f 秒" % v.time

func collect():
	store_quality(game.level,stats)
	if lan.is_host(): receive_quality.rpc_id(lan.partner,lan.epoch,game.level,stats,totals)

@rpc("authority","call_remote","reliable")
func receive_quality(epoch: int,n: int,result: Dictionary,run: Dictionary):
	if not lan.is_guest() or epoch!=lan.epoch or game.level!=n: return
	stats = result
	totals = run
	store_quality(n,stats)

func store_quality(n: int,result: Dictionary):
	var times: int = cards.get_value("quality_cards",str(n),{}).get("times",0)
	cards.set_value("quality_cards",str(n),{"times":times+1,"stats":result.duplicate()})
	saved = path.is_empty() or cards.save(path)==OK

func qualities(n := 1):
	game.mode = game.Mode.CARD
	ui.menu(["上一张","下一张","返回标题"],[qualities.bind(posmod(n-2,12)+1),qualities.bind(n%12+1),game.title])
	for i in 3:
		ui.buttons[i].position = Vector2(305+i*455,790)
	ui.note("品质卡册   /   %02d    ·    12" % n,115,32)
	if not unlocked(n):
		ui.note("这段路，等你们一起走。",430,44)
		return
	var item = cards.get_value("quality_cards",str(n))
	ui.note(caption(n),250,58)
	ui.note(highlight(n,item.stats),414,34)
	ui.note(summary(item.stats),552,28)
	ui.note("最近一次通关　·　共同行走过 %d 次" % item.times,620,26)
