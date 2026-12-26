extends Node

const Content = preload("res://story_content.gd")
const Icons = preload("res://achievement_icons.gd")

# Stable IDs survive wording changes. Only the host observes gameplay events.
var definitions := {}
var unlocked := {}
var enabled := {}
var popup := preload("res://reward_card.gd").new()
var spring_time := [-100.0,-100.0]
var hook_origin := [0.0,0.0]
var released := [{},{}]
var distance_modes := 0
var colored := 0
var collected := {}
var fresh := {}
var path := "user://achievements.cfg"
var failed := false
var links := 0
var bounced := 0
var pricked := 0
var waves := 0
var held := [0.0,0.0]
var extra := 0
@onready var game = get_parent()

func _ready():
	for n in range(1,9):
		define("clear_%d"%n,n,"一起走过 · "+game.Campaign.NAMES[n-1],"两人一起抵达终点")
		define("gems_%d"%n,n,"把心带回家","收集本关全部水晶之心")
		define("perfect_%d"%n,n,"You jump, I jump" if n==4 else "默契满分","从关卡起点出发，无失败、全水晶通关")
	define("meet",1,"一见钟情","走到一起，终于不用隔屏想念")
	define("shoulder",1,"肩得住","让搭档踩着你的头再跳一次")
	define("steady",2,"钉子户","作为搭档的绳索支点，连续固定 4 秒")
	define("support",2,"互帮互助","连接固定中的搭档时收集一颗水晶")
	define("links",3,"剪不断理还乱","本次关卡中成功挂绳五次")
	define("pin",3,"放心放手","成功钩住场景锚点")
	define("bounce",4,"第二件半价","本次关卡中，两人都被弹簧弹起", "弹簧也有双人优惠。")
	define("wave",5,"扶‘腰’直上九万里","奉献成功推动搭档")
	define("exchange",5,"双向奔赴","本次关卡中，两人都成功奉献一次")
	define("zone",6,"换位思考","本次关卡中，两人都进入过限制自身技能的区域，再通关")
	define("spikes",7,"双人刺身","本次关卡中，两个人都扎过地刺","一人一份，谁也别替谁吃。")
	define("final",8,"我在这里","本次关卡中完成踩头跳、搭档钩锁和奉献，再一起通关")
	for chapter in Content.CHAPTERS:
		for id in Content.CHAPTERS[chapter].rewards:
			var d: Dictionary = Content.CHAPTERS[chapter].rewards[id].duplicate(true)
			d.chapter = int(chapter)
			d.hint = ""
			definitions[id] = d
			enabled[id] = true
	if not get_tree().has_meta("test_input"):
		var cfg := ConfigFile.new()
		if cfg.load(path)==OK:
			for id in definitions:
				if cfg.get_value("unlocked",id,false)==true: unlocked[id] = true
	add_child(popup)

func define(id: String,n: int,title: String,description: String,hint := ""):
	definitions[id] = {"chapter":n,"title":title,"description":description,"hint":hint}

func save():
	if get_tree().has_meta("test_input") and not path.begins_with("/tmp/"): return
	var cfg := ConfigFile.new()
	for id in unlocked: cfg.set_value("unlocked",id,true)
	if cfg.save(path)!=OK: push_warning("成就保存失败，本次运行仍保留收集记录")

func award(id: String,notify := true):
	if not definitions.has(id) or (notify and not enabled.has(id)): return
	if notify and definitions[id].chapter==game.chapter and not game.editor.testing:
		collected[id] = true
		game.settlement.earned[id] = true
		if not unlocked.has(id): game.settlement.firsts[id] = true
		if not unlocked.has(id): fresh[id] = true
	if unlocked.has(id): return
	unlocked[id] = true
	save()
	if game.lan.is_host(): receive.rpc_id(game.lan.partner,game.lan.epoch,[id],false)
	if not notify: return
	game.audio.event("achievement")
	popup.offer(id)
	extra = popup.shown.size()-1

@rpc("authority","call_remote","reliable")
func receive(epoch: int,ids: Array,silent: bool):
	if not game.lan.is_guest() or epoch!=game.lan.epoch: return
	for id in ids:
		if id is String: award(id,not silent)


var zones_seen := 0
var finale := 0
func reset(death: bool):
	held = [0.0,0.0]
	spring_time = [-100.0,-100.0]
	hook_origin = [0.0,0.0]
	released = [{},{}]
	if death:
		failed = true
		return
	failed = false
	links = 0
	bounced = 0
	pricked = 0
	waves = 0
	zones_seen = 0
	finale = 0
	distance_modes = 0
	colored = 0

func event(kind: String,i := 0):
	game.chat.request("distance" if kind in ["distance_far","distance_near"] else kind,i)
	if game.chapter==0 or game.editor.testing or game.lan.is_guest(): return
	match kind:
		"head":
			game.chat.request("head",i)
			finale |= 1
			if game.chapter==1: award("shoulder")
		"hook":
			hook_origin[i] = game.actors[i].position.x
			released[i] = {}
			links += 1
			if game.ropes[i].get("pin",Vector2.ZERO)==Vector2.ZERO: finale |= 2
			if game.chapter==3 and links>=5: award("links")
		"spring":
			spring_time[i] = game.intro
			bounced |= 1<<i
			if game.chapter==4 and bounced==3: award("bounce")
		"spike":
			pricked |= 1<<i
			if game.chapter==7 and pricked==3: award("spikes")
		"wave":
			finale |= 4
			waves |= 1<<i
			if game.chapter==5:
				award("wave")
				if waves==3:
					award("exchange")
					game.chat.request("wave_both",i)
		"gem": game.chat.request("gem",i)
		"grasp":
			game.chat.request("grasp",i)
			if game.chapter==2 and game.actors[i].remaining>0: award("support")
		"brake":
			if game.chapter==2 and game.intro-spring_time[i]<=2.5:
				award("steady")
				game.chat.request("brake",i)
		"release":
			if game.chapter==3: released[i] = {"x":hook_origin[i]}
		"land":
			if game.chapter==3 and not released[i].is_empty() and game.terrain_floor(game.actors[i]):
				if absf(game.actors[i].position.x-float(released[i].x))>=140:
					award("pin")
					game.chat.request("release_land",i)
				released[i] = {}
		"distance_near", "distance_far":
			distance_modes |= 1 if kind=="distance_far" else 2
			game.chat.request("distance",i)
		"checkpoint":
			game.chat.request("checkpoint",i)
			if game.chapter==4 and distance_modes==3: award("distance")
			if game.chapter==7 and colored==3: award("see")

func tick(dt: float):
	if game.chapter==0 or game.editor.testing: return
	if game.chapter==1 and game.actors[0].position.distance_to(game.actors[1].position)<115: award("meet")
	for i in 2:
		var a = game.actors[i]
		if game.chapter==7 and a.is_on_floor():
			for j in a.get_slide_collision_count():
				var collision = a.get_slide_collision(j)
				var body = collision.get_collider()
				if collision.get_normal().y< -0.65 and body is StaticBody2D and body.get_meta("team",-1)==i: colored |= 1<<i
		var tether: bool = not game.ropes[1-i].is_empty() and game.ropes[1-i].get("pin",Vector2.ZERO)==Vector2.ZERO
		held[i] = held[i]+dt if a.remaining>0 and tether else 0.0
		for zone in game.data.get("zones",[]):
			if zone.kind==("pink_skill" if i==0 else "blue_skill") and game.Maps.bounds(zone).intersects(game.Zones.body(a)): zones_seen |= 1<<i
	if zones_seen==3: game.chat.request("restricted_both")
	if colored==3: game.chat.request("colored_both")
	var total: int = game.data.get("gems",[]).size()
	if total>0 and game.crystals==((1<<total)-1): award("gems_%d"%game.chapter)

func finish():
	if game.chapter==0 or game.editor.testing: return
	tick(0)
	award("clear_%d"%game.chapter)
	var total: int = game.data.get("gems",[]).size()
	if not failed and total>0 and game.crystals==((1<<total)-1): award("perfect_%d"%game.chapter)
	if game.chapter==6 and zones_seen==3: award("zone")
	if game.chapter==8 and finale==7: award("final")

func browse(n := 1):
	var paused: bool = game.mode==game.Mode.PAUSE
	if not paused: game.mode = game.Mode.CARD
	game.ui.menu([],[],paused)
	var count := 0
	for id in enabled:
		if definitions[id].chapter==n and unlocked.has(id): count += 1
	var ids := []
	for id in enabled:
		if definitions[id].chapter==n: ids.append(id)
	game.ui.note("%02d · %s　成就 %d / %d"%[n,game.Campaign.NAMES[n-1],count,ids.size()],80,44)
	var old := 0
	for id in unlocked:
		if definitions.has(id) and not enabled.has(id) and definitions[id].chapter==n: old += 1
	if old>0:
		game.ui.add_button("过往纪念 · %d"%old,browse_legacy.bind(n),90)
		game.ui.buttons[-1].position.x = 1490
		game.ui.buttons[-1].size = Vector2(300,65)
		game.ui.buttons[-1].add_theme_font_size_override("font_size",26)
	for j in ids.size():
		var id: String = ids[j]
		var d: Dictionary = definitions[id]
		var got: bool = unlocked.has(id)
		var hidden: bool = d.hint!="" and not got
		var icon := Icons.view("secret" if hidden else id,98,not got and not hidden)
		icon.position = Vector2(390,188+j*120)
		game.ui.panel.add_child(icon)
		game.ui.extra.append(icon)
		var title = game.ui.note(("已收集　" if got else "未收集　")+("？？？" if hidden else d.title),200+j*120,32)
		title.position.x = 530
		title.size.x = 1180
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var detail = game.ui.note(d.hint if hidden else d.description,245+j*120,25)
		detail.position.x = 530
		detail.size.x = 1180
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	game.ui.add_button("上一关",browse.bind(wrapi(n-1,1,9)),920)
	game.ui.buttons[-1].position.x = 250
	game.ui.add_button("返回",game.pause_game if paused else game.title,920)
	game.ui.add_button("下一关",browse.bind(wrapi(n+1,1,9)),920)
	game.ui.buttons[-1].position.x = 1260

func browse_legacy(n: int):
	var paused: bool = game.mode==game.Mode.PAUSE
	if not paused: game.mode = game.Mode.CARD
	game.ui.menu([],[],paused)
	game.ui.note("过往纪念 · "+game.Campaign.NAMES[n-1],80,42)
	var j := 0
	for id in unlocked:
		if not definitions.has(id) or enabled.has(id) or definitions[id].chapter!=n: continue
		var d: Dictionary = definitions[id]
		game.ui.note(d.title,220+j*105,31)
		game.ui.note("之前已经收集，继续替你留着。",265+j*105,23)
		j += 1
	game.ui.add_button("返回本关成就",browse.bind(n),920)
