extends Node

const Icons = preload("res://achievement_icons.gd")

# Stable IDs survive wording changes. Only the host observes gameplay events.
var definitions := {}
var unlocked := {}
var collected := {}
var fresh := {}
var path := "user://achievements.cfg"
var failed := false
var pins := {}
var board_types := 0
var carriers := 0
var throwers := 0
var lock_mask := 0
var toast: Label
var toast_icon: TextureRect
var lifetime := 0.0
var extra := 0
var secret_toast := false
@onready var game = get_parent()

func _ready():
	var clear_titles := ["终于碰面","稳稳接住","松开也能抵达","刚好的距离","各自的落点","在谷底相见"]
	var endings := ["一起走过低廊，抵达右侧高台","越过弹簧和尖刺，一起站上终点","穿过悬空锚点，落在同一岸","穿过距离板，一起抵达下方的终点","小粉与小蓝分别站上自己的终点","从两侧出发，在中央下方的爱心处会合"]
	var gem_titles := ["初见的心","针尖上的光","云端来信","一高一低","赠你的星光"]
	var perfect_titles := ["第一步就合拍","毫发无伤","一气呵成","分寸不差","完美配合"]
	for n in range(1,game.Campaign.COUNT+1):
		define("clear_%d"%n,n,clear_titles[n-1],endings[n-1])
		if n<6:
			define("gems_%d"%n,n,gem_titles[n-1],"收齐「%s」里的水晶之心"%game.Campaign.NAMES[n-1])
			define("perfect_%d"%n,n,perfect_titles[n-1],"从起点到终点，两人都没有死亡并收齐水晶")
	define("shoulder",1,"借我一点高度","从搭档头顶起跳一次")
	define("ledge",1,"手给我","从台沿伸手，成功把搭档拉上岸")
	define("duo_lock",2,"轮到我了","两人各使用一次坚定不移")
	define("hanging",2,"悬在你掌心","固定在空中，向下伸手抓住搭档")
	define("three_pins",3,"星间连线","两人合计钩住三个不同的场景锚点")
	define("reel",3,"拉近一点","作为搭档的锚点，实际缩短一次绳子")
	define("near_far",4,"若即若离","分别踩上需要靠近和需要分开的距离板")
	define("crumble",4,"脚下生风","踩上坍塌板，在它消失前起跳")
	define("bridge",5,"借道而行","举起物体，让搭档站在上面")
	define("amplified",5,"加倍奉献","在奉献力度增至 225% 的区域内成功弹出搭档")
	define("carry_pair",6,"一起搬家","小蓝和小粉各举起一件物体")
	define("throw_pair",6,"你来我往","小蓝和小粉各扔出一次物体，放下不计")
	define("mobile_pad",6,"随身弹簧","举起带粉色弹簧的组合物体","右边有件能弹跳的行李，试试把它带走。")
	define("clean_six",6,"心有灵犀","两人都没有死亡，在谷底会合")
	if not get_tree().has_meta("test_input"):
		var cfg := ConfigFile.new()
		if cfg.load(path)==OK:
			for id in definitions:
				if cfg.get_value("unlocked",id,false)==true: unlocked[id] = true
	toast = Label.new()
	toast.position = Vector2(480,50)
	toast.size = Vector2(960,90)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_font_override("font",game.ui.font)
	toast.add_theme_font_size_override("font_size",30)
	toast.add_theme_color_override("font_color",Color("393e4b"))
	var box := StyleBoxFlat.new()
	box.bg_color = Color("faf5e8")
	box.content_margin_top = 14
	box.content_margin_bottom = 14
	box.set_corner_radius_all(16)
	toast.add_theme_stylebox_override("normal",box)
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	layer.add_child(toast)
	toast_icon = Icons.view("secret",74)
	toast_icon.position = Vector2(-85,0)
	toast.add_child(toast_icon)
	toast.hide()

func define(id: String,n: int,title: String,description: String,hint := ""):
	definitions[id] = {"chapter":n,"title":title,"description":description,"hint":hint}

func save():
	if get_tree().has_meta("test_input"): return
	var cfg := ConfigFile.new()
	cfg.load(path)
	for id in unlocked: cfg.set_value("unlocked",id,true)
	if cfg.save(path)!=OK: push_warning("成就保存失败，本次运行仍保留收集记录")

func award(id: String,notify := true):
	if not definitions.has(id): return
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
	var hidden: bool = definitions[id].hint!=""
	if lifetime<=0:
		extra = 0
		secret_toast = hidden
		toast.text = "成就解锁　·　"+definitions[id].title
		toast_icon.texture = Icons.texture(id)
		lifetime = 4
	else:
		extra += 1
		if hidden and not secret_toast:
			toast.text = "成就解锁　·　"+definitions[id].title
			toast_icon.texture = Icons.texture(id)
			secret_toast = true
			lifetime = 4
	toast.tooltip_text = "另有 %d 项成就"%extra

@rpc("authority","call_remote","reliable")
func receive(epoch: int,ids: Array,silent: bool):
	if not game.lan.is_guest() or epoch!=game.lan.epoch: return
	for id in ids:
		if id is String: award(id,not silent)

func _process(dt):
	var active: bool = game.mode in [game.Mode.PLAY,game.Mode.FADE]
	toast.visible = lifetime>0 and active
	if active: lifetime = maxf(0,lifetime-dt)
	if toast.visible:
		var base := toast.text.split("\n")[0]
		toast.text = base+("\n另有 %d 项成就 · 在成就册查看"%extra if extra else "")

func reset(death: bool):
	if death:
		failed = true
		return
	failed = false
	pins.clear()
	board_types = 0
	carriers = 0
	throwers = 0
	lock_mask = 0

func event(kind: String,i := 0):
	if game.chapter==0 or game.editor.testing or game.lan.is_guest(): return
	match game.chapter:
		1:
			if kind=="head": award("shoulder")
			if kind=="lift": award("ledge")
		2:
			if kind=="lock":
				lock_mask |= 1<<i
				if lock_mask==3: award("duo_lock")
			if kind=="held": award("hanging")
		3:
			if kind=="hook":
				var pin: Vector2 = game.ropes[i].get("pin",Vector2.ZERO)
				if pin!=Vector2.ZERO:
					pins[pin] = true
					if pins.size()>=3: award("three_pins")
			if kind=="reel": award("reel")
		4:
			if kind=="jump":
				var actor = game.actors[i]
				for board in game.collapsing:
					if board.down or board.time<0 or board.team not in [-1,i]: continue
					if absf(actor.position.y-board.rect.position.y)<2 and absf(actor.position.x-board.rect.get_center().x)<board.rect.size.x/2+game.Player.HALF:
						award("crumble")
		5:
			if kind=="wave" and game.actors[i].rule_scales.get("wave_force",100.0)>=225.0: award("amplified")
		6:
			if kind=="pickup":
				carriers |= 1<<i
				if carriers==3: award("carry_pair")
				var item = game.cargo.held_by(i)
				if item!=null and item.parts.any(func(t):return t.kind=="spring" and t.get("color",-1)==1): award("mobile_pad")
			if kind=="throw":
				throwers |= 1<<i
				if throwers==3: award("throw_pair")

func tick(_dt: float):
	if game.chapter==0 or game.editor.testing or game.lan.is_guest(): return
	if game.chapter==4 and board_types!=3:
		for a in game.actors:
			if not a.is_on_floor(): continue
			for i in a.get_slide_collision_count():
				var hit = a.get_slide_collision(i)
				if hit.get_normal().y> -0.8: continue
				for board in game.distance_boards:
					if board.active and hit.get_collider()==board.body:
						board_types |= 2 if board.disappear_far else 1
						if board_types==3: award("near_far")
	if game.chapter==5:
		for item in game.cargo.objects:
			if item.holder>=0 and (1-item.holder) in game.cargo.riders_on(item): award("bridge")
	var total: int = game.data.get("gems",[]).size()
	if total>0 and game.crystals==((1<<total)-1): award("gems_%d"%game.chapter)

func finish():
	if game.chapter==0 or game.editor.testing or game.lan.is_guest(): return
	tick(0)
	award("clear_%d"%game.chapter)
	if failed: return
	var total: int = game.data.get("gems",[]).size()
	if game.chapter==6: award("clean_six")
	elif total>0 and game.crystals==((1<<total)-1): award("perfect_%d"%game.chapter)

func visible_ids(n:int,level:Dictionary) -> Array:
	var ids := []
	var parts: Array = game.Maps.expanded(level.items)
	var kinds := {}
	for item in parts: kinds[item.kind] = true
	for id in definitions:
		if definitions[id].chapter!=n: continue
		if not unlocked.has(id):
			if (id.begins_with("gems_") or id.begins_with("perfect_")) and not kinds.has("gem"): continue
			if id=="three_pins" and level.anchors.size()<3: continue
			if id=="crumble" and not kinds.has("collapse"): continue
			if id=="near_far" and not (parts.any(func(t): return t.kind=="distance" and t.get("disappear_far",false)) and parts.any(func(t): return t.kind=="distance" and not t.get("disappear_far",false))): continue
			if id=="amplified" and not parts.any(func(t): return t.kind=="rules" and t.rules.get("wave_force",100)>=225): continue
			if id in ["bridge","carry_pair","throw_pair","mobile_pad"] and level.objects.is_empty(): continue
			if id=="mobile_pad" and not level.objects.any(func(o): return game.Maps.expanded(o.parts).any(func(t):return t.kind=="spring" and t.get("color",-1)==1)): continue
		ids.append(id)
	return ids

func browse(n := 1):
	var paused: bool = game.mode==game.Mode.PAUSE
	if not paused: game.mode = game.Mode.CARD
	game.ui.menu([],[],paused)
	var ids := visible_ids(n,game.data if paused and n==game.chapter else game.chapter_data(n))
	var count := ids.filter(func(id): return unlocked.has(id)).size()
	game.ui.note("%02d · %s　成就 %d / %d"%[n,game.Campaign.NAMES[n-1],count,ids.size()],80,44)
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
	game.ui.add_button("上一关",browse.bind(wrapi(n-1,1,game.Campaign.COUNT+1)),920)
	game.ui.add_button("返回",game.pause_game if paused else game.title,920)
	game.ui.add_button("下一关",browse.bind(wrapi(n+1,1,game.Campaign.COUNT+1)),920)
	game.ui.column(0,864,66,31)
