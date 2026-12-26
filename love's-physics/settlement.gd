extends Node

const Icons = preload("res://achievement_icons.gd")
const INTERACTIONS := ["hands","locks","heads","head_jumps","hooks","reels","rescues","waves"]
var journey := {}
var visited := {}
var stages := []
var completed_chapters := 0
var earned := {}
var firsts := {}
var snapshot := {}
var target := 0
var shown_epoch := -1
@onready var game = get_parent()

# Choose from recorded facts, never infer a personality or assign blame.
static func message(chapter: int,facts: Dictionary,gems: int,total: int) -> String:
	var blue: Dictionary = facts.players[0]
	var pink: Dictionary = facts.players[1]
	var prefix := ""
	if facts.deaths>0:
		prefix = "重新出发了 %d 次，"%facts.deaths
	if facts.waves>0 and blue.waves>0 and pink.waves>0:
		return prefix+"你们把 %d 次向前的力量送给彼此，原来双向奔赴也能这样被看见。"%facts.waves
	if facts.rescues>0:
		return prefix+"你们 %d 次把对方拉上岸，这一路最安心的落点，是有人伸出的手。"%facts.rescues
	if chapter==2 and facts.locks>0:
		return prefix+"你们为彼此坚定了 %d 次，有人愿意停在原地，另一个人就多了一份向前的勇气。"%facts.locks
	if chapter in [3,4] and facts.reels>0:
		return prefix+"你们 %d 次把绳索收近，走过的距离再远，也记得把彼此拉回身边。"%facts.reels
	if facts.hand_time>=1:
		return prefix+"你们仍相牵了 %d 秒，路上的每一秒，都有人和你一起走。"%int(facts.hand_time)
	if facts.head_jumps>0:
		return prefix+"你们借彼此的肩膀起跳了 %d 次，那些一个人够不到的高度，后来有了两个人的答案。"%facts.head_jumps
	if facts.hooks>0:
		return prefix+"你们把信任系上了 %d 次，放手跃向远处时，也留下了一份牵挂。"%facts.hooks
	if facts.hands>0:
		return prefix+"你们 %d 次伸手接住彼此，相遇之后的每一步，都开始有了回应。"%facts.hands
	if facts.waves>0:
		return prefix+"你们送出了 %d 次向前的力量，愿意给出的那一刻，也让彼此走得更远。"%facts.waves
	if facts.locks>0:
		return prefix+"你们为彼此停留了 %d 次，坚定也可以是一种温柔的回答。"%facts.locks
	if total>0 and gems==total:
		return prefix+"你们把 %d 颗水晶之心一起带到了终点，绕过的远路，也成了共同珍藏的风景。"%gems
	if facts.deaths>0:
		return prefix+"你们最终还是一起到了这里，值得记住的是每一次愿意再试一次。"
	if facts.time>=60:
		return "这一路用了 %d 分 %d 秒，你们把同一个终点，走成了一段共同拥有的时间。"%[int(facts.time)/60,int(facts.time)%60]
	return "这一路用了 %d 秒，你们一起抵达了终点，愿下一段路，也有人与你并肩。"%int(facts.time)

func reset():
	snapshot = {}
	shown_epoch = -1

func reset_journey():
	reset()
	journey = game.stats.bag()
	visited.clear()
	stages.clear()
	completed_chapters = 0
	earned.clear()
	firsts.clear()

func visit():
	if journey.is_empty(): journey = game.stats.bag()
	visited[game.stats.key] = {"chapter":game.chapter,"label":game.stats.level_label(),
		"awards":game.achievements.visible_ids(game.chapter,game.data) if game.chapter>0 else []}

func is_final(destination: int) -> bool:
	return not game.editor.testing and game.chapter==game.Campaign.COUNT and destination==1 and completed_chapters==game.Campaign.FULL_MASK

func remember_level():
	if game.chapter in range(1,game.Campaign.COUNT+1): completed_chapters |= 1<<(game.chapter-1)
	var total: int = game.data.get("gems",[]).size()
	var gems := 0
	for j in total:
		if game.crystals & (1<<j): gems += 1
	stages.append({"chapter":game.chapter,"label":game.stats.level_label(),"facts":game.stats.run.duplicate(true),"gems":gems,"gem_total":total})

func capture(destination: int):
	if not is_final(destination) or not snapshot.is_empty(): return
	target = destination
	var facts: Dictionary = journey.duplicate(true)
	var total := 0
	var gems := 0
	for stage in stages:
		total += stage.gem_total
		gems += stage.gems
	var available := []
	for visit in visited.values(): available.append_array(visit.awards)
	var awards := []
	for id in game.achievements.definitions:
		var d: Dictionary = game.achievements.definitions[id]
		if id not in available and not earned.has(id): continue
		var got: bool = earned.has(id)
		var hidden: bool = d.hint!="" and not got and not game.achievements.unlocked.has(id)
		awards.append({"id":id,"title":"？？？" if hidden else d.title,"earned":got,"fresh":firsts.has(id),"hidden":hidden})
	var id: String = game.stats.network_id+"_"+str(Time.get_ticks_usec())
	snapshot = {"chapter_mask":completed_chapters,"journey_id":id,"chapter":game.chapter,"label":"这一局 · 我们一起走过","facts":facts,"gems":gems,"gem_total":total,"awards":awards,"stages":stages.duplicate(true),"quote":message(game.Campaign.COUNT,facts,gems,total)}
	game.stats.remember_journey({"id":id,"at":Time.get_datetime_string_from_system(false,true),"memory":snapshot})
	game.stats.flush()

func open():
	if snapshot.is_empty() or snapshot.get("chapter_mask",0)!=game.Campaign.FULL_MASK or game.lan.is_guest(): return
	show_page()
	if game.lan.is_host(): reveal.rpc_id(game.lan.partner,game.lan.epoch,snapshot)

@rpc("authority","call_remote","reliable")
func reveal(epoch: int,record: Dictionary):
	if not game.lan.is_guest() or epoch!=game.lan.epoch or epoch==shown_epoch: return
	if record.is_empty() or not record.has_all(["journey_id","stages","facts","chapter","awards","quote","label","gems","gem_total"]): return
	if record.get("chapter_mask",0)!=game.Campaign.FULL_MASK: return
	shown_epoch = epoch
	snapshot = record.duplicate(true)
	game.stats.remember_journey({"id":snapshot.journey_id,"at":Time.get_datetime_string_from_system(false,true),"memory":snapshot})
	game.stats.save()
	show_page()

func note(text: String,x: float,y: int,width: float,size: int) -> Label:
	var label = game.ui.note(text,y,size)
	label.position.x = x
	label.size.x = width
	return label

func panel(rect: Rect2,color: Color):
	var card := Panel.new()
	card.position = rect.position
	card.size = rect.size
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(20)
	card.add_theme_stylebox_override("panel",style)
	game.ui.panel.add_child(card)
	game.ui.extra.append(card)

func show_page(award_page := 0):
	game.mode = game.Mode.RESULT
	game.art.hide()
	if game.world: game.world.hide()
	game.lan.reset_controls()
	game.ui.menu([],[])
	var chapter: int = snapshot.chapter
	game.ui.panel.color = Color(game.Campaign.PAPER[chapter-1]) if chapter in range(1,game.Campaign.COUNT+1) else game.ui.PAPER
	var facts: Dictionary = snapshot.facts
	note("我们一起走过",100,35,1720,24)
	note(snapshot.label,100,76,1720,48)
	note("走过 %d 段路，把这一路的回应留在这里。"%snapshot.stages.size(),100,145,1720,25)
	game.ui.add_button("逐关足迹",show_stages.bind(0),55)
	game.ui.buttons[-1].position.x = 1490
	game.ui.buttons[-1].size = Vector2(280,65)
	game.ui.buttons[-1].add_theme_font_size_override("font_size",27)
	panel(Rect2(160,201,1600,126),Color(1,1,1,0.65))
	var quote := note("「 "+snapshot.quote+" 」",215,222,1490,30)
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quote.size.y = 90
	quote.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for i in 3:
		var x := 190+i*525
		note(["一起走过","重新出发 · 死亡次数","带回的水晶之心"][i],x,351,490,24)
		note([game.stats.duration(facts.time),str(int(facts.deaths)),"%d / %d"%[snapshot.gems,snapshot.gem_total]][i],x,389,490,43)
	note("小蓝跌倒 %d 次　·　小粉跌倒 %d 次"%[facts.players[0].deaths,facts.players[1].deaths],600,451,720,21)
	panel(Rect2(160,494,1600,210),Color(1,1,1,0.45))
	for j in INTERACTIONS.size():
		var metric: String = INTERACTIONS[j]
		var x := 175+(j%4)*398
		var y := 507+(j/4)*91
		note(game.stats.CAPTIONS[metric],x,y,390,23)
		var blue := note("小蓝 %d"%facts.players[0][metric],x+25,y+37,160,26)
		blue.add_theme_color_override("font_color",game.BLUE.darkened(0.25))
		var pink := note("小粉 %d"%facts.players[1][metric],x+205,y+37,160,26)
		pink.add_theme_color_override("font_color",game.PINK.darkened(0.25))
	note("拉手相伴 %s　·　为你停留 %s　·　绳索相连 %s　·　收绳靠近 %s"%[game.stats.duration(facts.hand_time),game.stats.duration(facts.lock_time),game.stats.duration(facts.rope_time),game.stats.duration(facts.reel_time)],120,714,1680,22)
	var earned := 0
	var fresh := 0
	for award in snapshot.awards:
		if award.earned: earned += 1
		if award.fresh: fresh += 1
	var pages: int = maxi(1,ceili(snapshot.awards.size()/6.0))
	award_page = clampi(award_page,0,pages-1)
	note("本局成就 %d / %d　首次解锁 %d 项　·　第 %d / %d 页"%[earned,snapshot.awards.size(),fresh,award_page+1,pages] if not snapshot.awards.is_empty() else "这一局的纪念",120,757,1680,25)
	var visible_awards: Array = snapshot.awards.slice(award_page*6,award_page*6+6)
	var width := 250
	var start: float = 960-visible_awards.size()*width/2.0
	for j in visible_awards.size():
		var award: Dictionary = visible_awards[j]
		var x: float = start+j*width
		var icon := Icons.view("secret" if award.hidden else award.id,76,not award.earned and not award.hidden)
		icon.position = Vector2(x+(width-76)/2.0,799)
		game.ui.panel.add_child(icon)
		game.ui.extra.append(icon)
		var label := note(("首次 · " if award.fresh else "达成 · " if award.earned else "未达成 · ")+award.title,x+5,881,width-10,20)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size.y = 62
	if pages>1:
		for direction in [-1,1]:
			game.ui.add_button("‹" if direction<0 else "›",show_page.bind(award_page+direction),811)
			game.ui.buttons[-1].position.x = 80 if direction<0 else 1760
			game.ui.buttons[-1].size = Vector2(80,70)
			game.ui.buttons[-1].disabled = award_page+direction<0 or award_page+direction>=pages
	if snapshot.awards.is_empty(): note("没有预设成就的地方，也留下了你们一起走过的足迹。",180,841,1560,26)
	footer()

func footer():
	var next_label := "重新选关" if game.lan.active() else "回到标题"
	if game.lan.is_guest(): next_label = "等待小粉继续"
	game.ui.add_button(next_label,proceed,967)
	game.ui.buttons[-1].disabled = game.lan.is_guest()
	if game.lan.active(): game.ui.add_button("离开房间",game.title,1010)
	game.ui.column(game.ui.buttons.size()-(2 if game.lan.active() else 1),948,62,29)

func show_stages(page := 0):
	if game.mode!=game.Mode.RESULT: return
	game.ui.menu([],[])
	game.ui.panel.color = Color("faf5e8")
	note("每一段，都算数",100,65,1720,46)
	note("本局逐关足迹 · 总用时包含途中的失败与重试",100,135,1720,25)
	var rows: Array = snapshot.stages.slice(page*4,page*4+4)
	for j in rows.size():
		var row: Dictionary = rows[j]
		var facts: Dictionary = row.facts
		var y := 180+j*143
		panel(Rect2(160,y,1600,140),Color(1,1,1,0.7))
		note(row.label,175,y+12,510,30)
		note("用时 %s　·　死亡 %d 次　·　水晶 %d / %d"%[game.stats.duration(facts.time),facts.deaths,row.gems,row.gem_total],670,y+17,1060,28)
		note("相牵 %d 次　·　固定 %d 次　·　踩肩起跳 %d 次　·　挂绳 %d 次　·　收绳 %d 次　·　奉献 %d 次"%[facts.hands,facts.locks,facts.head_jumps,facts.hooks,facts.reels,facts.waves],180,y+78,1560,23)
	for direction in [-1,1]:
		game.ui.add_button("上一页" if direction<0 else "下一页",show_stages.bind(page+direction),872)
		game.ui.buttons[-1].position.x = 400 if direction<0 else 1200
		game.ui.buttons[-1].size = Vector2(320,52)
		game.ui.buttons[-1].add_theme_font_size_override("font_size",27)
		game.ui.buttons[-1].disabled = page+direction<0 or (page+direction)*4>=snapshot.stages.size()
	game.ui.add_button("返回总结",show_page.bind(0),872)
	game.ui.buttons[-1].position.x = 800
	game.ui.buttons[-1].size = Vector2(320,52)
	game.ui.buttons[-1].add_theme_font_size_override("font_size",27)
	game.ui.column(0,767,57,27)
	footer()

func proceed():
	if game.mode!=game.Mode.RESULT or game.lan.is_guest(): return
	game.mode = game.Mode.FADE # Consume the button before routing, even for the final room.
	var destination := target
	reset_journey()
	game.advance_after_clear(destination)
