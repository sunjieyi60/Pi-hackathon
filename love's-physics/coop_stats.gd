extends Node

# Facts are independent of achievements. Stable IDs and seconds are stored on disk.
const METRICS := ["time","hands","hand_time","locks","lock_time","heads","head_jumps","hooks","rope_time","reels","reel_time","rescues","waves","deaths","clears"]
const CAPTIONS := {
	"hands":"伸手相牵", "locks":"为你坚定", "heads":"借你肩膀", "head_jumps":"踩肩起跳",
	"hooks":"把信任交给绳索", "reels":"把你拉近", "rescues":"拉你上岸", "waves":"为你奉献"}
const MEANINGS := [
	"第一次伸出手，距离就有了答案。", "有时不动，是为了让你走得更远。",
	"敢于放手，因为知道还有依靠。", "走不同的路，也可以抵达同一个地方。",
	"给你向前的力量，也接住自己的后退。", "走进彼此的处境，才懂得怎样相助。",
	"放下先入为主，看见真实的你。", "一路学会的事，最后都成为一句我爱你。"]
var path := "user://coop_stats.cfg"
var total := bag()
var levels := {}
var journeys := []
var key := ""
var run := {}
var finished := false
var head_contact := [false,false]
var reeling := [false,false]
var test_mode := false
var dirty := false
var save_clock := 0.0
var net_clock := 0.0
var network_levels := {}
var network_id := str(Time.get_ticks_usec())
var network_seq := 0
var remote_id := ""
var remote_seq := -1
var remote_levels := {}
@onready var game = get_parent()

static func bag() -> Dictionary:
	var result := {"players":[{},{}]}
	for metric in METRICS:
		result[metric] = 0.0
		for i in 2: result.players[i][metric] = 0.0
	return result

func _ready():
	test_mode = get_tree().has_meta("test_input")
	if not test_mode: load_local()

func clean(raw) -> Dictionary:
	var result := bag()
	if not raw is Dictionary: return result
	for metric in METRICS:
		var v = raw.get(metric,0.0)
		if (v is float or v is int) and is_finite(float(v)) and v>=0: result[metric] = float(v)
	var players = raw.get("players",[])
	if players is Array and players.size()==2:
		for i in 2:
			if not players[i] is Dictionary: continue
			for metric in METRICS:
				var v = players[i].get(metric,0.0)
				if (v is float or v is int) and is_finite(float(v)) and v>=0: result.players[i][metric] = float(v)
	return result

func clean_entry(entry: Dictionary) -> Dictionary:
	var result := {"id":str(entry.get("id","")),"at":str(entry.get("at","")),"stats":clean(entry.get("stats",{}))}
	var memory = entry.get("memory",{})
	if memory is Dictionary and not memory.is_empty(): result.memory = memory.duplicate(true)
	return result

func load_local():
	var cfg := ConfigFile.new()
	if cfg.load(path)!=OK: return
	total = clean(cfg.get_value("stats","total",{}))
	journeys.clear()
	var memories = cfg.get_value("stats","journeys",[])
	if memories is Array:
		for memory in memories:
			if memory is Dictionary: remember_journey(memory)
	dirty = false
	var saved = cfg.get_value("stats","levels",{})
	if not saved is Dictionary: return
	levels.clear()
	for id in saved:
		var row = saved[id]
		if not id is String or not row is Dictionary: continue
		levels[id] = {"label":str(row.get("label",id)),"stats":clean(row.get("stats",{})),"last":clean(row.get("last",{})),"best":0.0,"history":[]}
		var history = row.get("history",[])
		if history is Array:
			for entry in history:
				if entry is Dictionary and entry.get("id") is String:
					levels[id].history.append(clean_entry(entry))
		var best = row.get("best",0.0)
		if (best is int or best is float) and is_finite(float(best)) and best>=0: levels[id].best = float(best)

func save():
	if not dirty or (test_mode and not path.begins_with("/tmp/")): return
	var cfg := ConfigFile.new()
	cfg.set_value("stats","version",2)
	cfg.set_value("stats","journeys",journeys)
	cfg.set_value("stats","total",total)
	cfg.set_value("stats","levels",levels)
	if cfg.save(path)==OK:
		dirty = false
		save_clock = 0
	else: push_warning("同行记录暂时无法写入，内存记录保留并稍后重试")

func identity() -> String:
	if game.chapter: return "chapter_%d"%game.chapter
	if game.level: return "legacy_%d"%game.level
	return "custom_"+game.Maps.encode(game.custom.items,game.custom.extent,game.custom.theme,game.custom.floating,game.custom.bg).sha256_text()

func level_label() -> String:
	if game.chapter: return "%02d · %s"%[game.chapter,game.Campaign.NAMES[game.chapter-1]]
	if game.level: return "旧版 %02d"%game.level
	return "自制地图 · "+key.trim_prefix("custom_").left(6)

func ensure(id: String,label: String):
	if not levels.has(id): levels[id] = {"label":label,"stats":bag(),"last":bag(),"best":0.0,"history":[]}

func begin():
	head_contact = [false,false]
	reeling = [false,false]
	if game.editor.testing:
		leave()
		return
	var id := identity()
	if id!=key or finished or run.is_empty():
		flush()
		key = id
		game.chat.new_visit()
		game.achievements.collected.clear()
		game.achievements.fresh.clear()
		run = bag()
		finished = false
	game.settlement.visit()
	ensure(key,level_label())
	if not network_levels.has(key): network_levels[key] = {"label":level_label(),"stats":bag()}

func leave():
	flush()
	key = ""
	run = {}
	finished = false
	remote_id = ""
	remote_seq = -1
	remote_levels.clear()

func valid() -> bool:
	return key!="" and not run.is_empty() and not finished and not game.editor.testing and not game.lan.is_guest()

func add(metric: String,amount: float,i := -1):
	if not valid() or amount<=0: return
	for target in [total,levels[key].stats,run,network_levels[key].stats,game.settlement.journey]:
		target[metric] += amount
		if i in [0,1]: target.players[i][metric] += amount
	dirty = true

func event(kind: String,i := -1):
	if kind in METRICS: add(kind,1,i)

func reel(i: int,active: bool,dt: float):
	if not valid(): return
	if active:
		if not reeling[i]: event("reels",i)
		add("reel_time",dt,i)
	reeling[i] = active

# Called once before movement, so even a fatal frame belongs to this run.
func tick(dt: float):
	if not valid() or game.mode!=game.Mode.PLAY or game.prefs.visible or game.lan.loading: return
	add("time",dt)
	if game.holder>=0 or game.helper>=0:
		add("hand_time",dt,game.holder if game.holder>=0 else game.helper)
	for i in 2:
		var a = game.actors[i]
		if a.remaining>0: add("lock_time",dt,i)
		if not game.ropes[i].is_empty(): add("rope_time",dt,i)
		else: reeling[1-i] = false
		var contact: bool = a.on_head(game.actors[1-i]) or a.supported
		if contact and not head_contact[i]: event("heads",i)
		head_contact[i] = contact
	save_clock += dt
	net_clock += dt
	if save_clock>=5: save()
	if net_clock>=1: sync()

func death(mask := 0):
	if not valid(): return
	event("deaths") # One failed shared attempt, even if both touch the hazard.
	for i in 2:
		if not (mask & (1<<i)): continue
		for target in [total,levels[key].stats,run,network_levels[key].stats,game.settlement.journey]:
			target.players[i].deaths += 1
	flush()

func finish():
	if not valid(): return
	event("clears")
	finished = true
	levels[key].last = run.duplicate(true)
	levels[key].history.append({"id":network_id+"_"+str(Time.get_ticks_usec()),"at":Time.get_datetime_string_from_system(false,true),"stats":run.duplicate(true)})
	var best: float = levels[key].best
	if best<=0 or run.time<best: levels[key].best = run.time
	flush()

func flush():
	save()
	sync()

func sync(initial := false):
	if not game.lan.is_host() or game.lan.partner<=1: return
	network_seq += 1
	net_clock = 0
	var record: Dictionary = {}
	if levels.has(key):
		record = {"last":levels[key].last,"history":levels[key].history.slice(-1)}
	if not game.settlement.snapshot.is_empty() and not journeys.is_empty(): record.journey = journeys[-1]
	receive.rpc_id(game.lan.partner,game.lan.epoch,network_id,network_seq,network_levels,key,run,finished,record,initial)

@rpc("authority","call_remote","reliable")
func receive(epoch: int,stream: String,seq: int,rows: Dictionary,current: String,current_run: Dictionary,done: bool,record: Dictionary,_initial: bool):
	if not game.lan.is_guest() or epoch!=game.lan.epoch: return
	if stream==remote_id and seq<=remote_seq: return
	var baseline: bool = remote_id!=stream
	for id in rows:
		var row = rows[id]
		if not id is String or not row is Dictionary: continue
		var incoming := clean(row.get("stats",{}))
		ensure(id,str(row.get("label",id)))
		if not baseline:
			var previous := clean(remote_levels.get(id,{}))
			for metric in METRICS:
				var diff: float = maxf(0,incoming[metric]-previous[metric])
				total[metric] += diff
				levels[id].stats[metric] += diff
				for i in 2:
					var delta: float = maxf(0,incoming.players[i][metric]-previous.players[i][metric])
					total.players[i][metric] += delta
					levels[id].stats.players[i][metric] += delta
		remote_levels[id] = incoming
	remote_id = stream
	remote_seq = seq
	key = current
	run = clean(current_run)
	finished = done
	if not baseline and done and levels.has(key) and not record.is_empty():
		levels[key].last = clean(record.get("last",{}))
		var t: float = levels[key].last.time
		if t>0 and (levels[key].best<=0 or t<levels[key].best): levels[key].best = t
		var history = record.get("history",[])
		if not baseline and history is Array and not history.is_empty():
			var latest = history[-1]
			if latest is Dictionary and latest.get("id") is String:
				var exists: bool = levels[key].history.any(func(item): return item.id==latest.id)
				if not exists: levels[key].history.append(clean_entry(latest))
				else:
					for j in levels[key].history.size():
						if levels[key].history[j].id==latest.id: levels[key].history[j] = clean_entry(latest)
	if not baseline and record.get("journey") is Dictionary: remember_journey(record.journey)
	dirty = true
	save()

func remember_journey(entry: Dictionary):
	if not entry.get("id") is String or not entry.get("memory") is Dictionary: return
	if not entry.memory.has_all(["journey_id","facts","stages","awards","quote"]): return
	if journeys.any(func(item): return item.id==entry.id): return
	journeys.append(entry.duplicate(true))
	dirty = true

static func duration(seconds: float) -> String:
	var t := maxi(0,int(seconds))
	return "%02d:%02d:%02d"%[t/3600,(t/60)%60,t%60]

func browse(page := 0):
	var paused: bool = game.mode==game.Mode.PAUSE
	if not paused: game.mode = game.Mode.CARD
	var ui = game.ui
	ui.menu([],[],paused)
	var id := "chapter_%d"%page
	var row: Dictionary = levels.get(id,{"stats":bag(),"last":bag(),"best":0.0,"history":[]})
	var facts: Dictionary = total if page==0 else row.stats
	ui.note("一路同行 · 我们的足迹" if page==0 else "%02d · %s"%[page,game.Campaign.NAMES[page-1]],58,44)
	ui.note("每一次伸手，都算数。" if page==0 else MEANINGS[page-1],125,28)
	ui.note("一起走过　%s　　重新出发　%d 次　　携手抵达　%d 次"%[duration(facts.time),facts.deaths,facts.clears],190,30)
	ui.note("小蓝跌倒 %d 次　·　小粉跌倒 %d 次"%[facts.players[0].deaths,facts.players[1].deaths],235,23)
	var j := 0
	for metric in CAPTIONS:
		var label = ui.note("%s　%d 次"%[CAPTIONS[metric],facts[metric]],280+(j/2)*105,29)
		label.position.x = 160 if j%2==0 else 1010
		label.size.x = 750
		var detail = ui.note("小蓝 %d　·　小粉 %d"%[facts.players[0][metric],facts.players[1][metric]],322+(j/2)*105,22)
		detail.position.x = label.position.x
		detail.size.x = 750
		j += 1
	ui.note("拉手相伴 %s　·　为你停留 %s　·　绳索相连 %s　·　收绳靠近 %s"%[duration(facts.hand_time),duration(facts.lock_time),duration(facts.rope_time),duration(facts.reel_time)],730,25)
	if page>0:
		var last := "尚未通关" if row.stats.clears<=0 else "上次通关 %s · 失败 %d 次　最快 %s"%[duration(row.last.time),row.last.deaths,duration(row.best)]
		ui.note(last,790,26)
		ui.add_button("通关记录",history.bind(page,0),60)
		if key==id and not run.is_empty() and not finished: ui.note("这次同行　%s · 失败 %d 次"%[duration(run.time),run.deaths],824,23)
	else:
		ui.note("累计本机实际游玩；暂停、菜单不计时。自制地图也计入总计。",805,24)
		ui.add_button("整局纪念",journey_history.bind(0),60)
	ui.add_button("上一页",browse.bind(wrapi(page-1,0,game.Campaign.COUNT+1)),930)
	ui.add_button("返回",game.pause_game if paused else game.title,930)
	ui.add_button("下一页",browse.bind(wrapi(page+1,0,game.Campaign.COUNT+1)),930)
	ui.column(0,855,54,28)

func history(chapter: int,offset := 0):
	var paused: bool = game.mode==game.Mode.PAUSE
	var ui = game.ui
	ui.menu([],[],paused)
	var entries: Array = levels.get("chapter_%d"%chapter,{}).get("history",[])
	ui.note("%02d · %s · 每一次抵达"%[chapter,game.Campaign.NAMES[chapter-1]],70,42)
	ui.note("走了多久、跌倒几次，都留在这里。",140,27)
	if entries.is_empty(): ui.note("还没有通关记录，等你们一起写下第一段。",430,32)
	for j in mini(5,maxi(0,entries.size()-offset)):
		var entry: Dictionary = entries[entries.size()-1-offset-j]
		var facts: Dictionary = entry.stats
		ui.note("%s　·　用时 %s　·　重新出发 %d 次"%[entry.at,duration(facts.time),facts.deaths],250+j*118,29)
		ui.note("相牵 %d 次 · 相伴 %s · 固定 %d 次 · 踩肩 %d 次 · 挂绳 %d 次 · 收绳 %d 次"%[facts.hands,duration(facts.hand_time),facts.locks,facts.heads,facts.hooks,facts.reels],295+j*118,23)
		if entry.has("memory"):
			var line = ui.note("「 "+str(entry.memory.get("quote",""))+" 」",330+j*118,20)
			line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ui.add_button("较新记录",history.bind(chapter,maxi(0,offset-5)),930)
	ui.buttons[-1].disabled = offset==0
	ui.add_button("返回足迹",browse.bind(chapter),930)
	ui.add_button("更早记录",history.bind(chapter,offset+5),930)
	ui.column(ui.buttons.size()-3,875,62,30)
	ui.buttons[-1].disabled = offset+5>=entries.size()

func journey_history(offset := 0):
	var paused: bool = game.mode==game.Mode.PAUSE
	if not paused: game.mode = game.Mode.CARD
	var ui = game.ui
	ui.menu([],[],paused)
	ui.note("整局纪念 · 我们一起走过",70,42)
	if journeys.is_empty(): ui.note("完整通关六关后，你们的故事会留在这里。",430,30)
	for j in mini(3,maxi(0,journeys.size()-offset)):
		var entry: Dictionary = journeys[journeys.size()-1-offset-j]
		var memory: Dictionary = entry.memory
		var facts: Dictionary = memory.facts
		ui.note("%s　·　共 %d 段路　·　用时 %s　·　死亡 %d 次"%[entry.at,memory.stages.size(),duration(facts.time),facts.deaths],235+j*210,28)
		var quote = ui.note("「 "+memory.quote+" 」",290+j*210,26)
		quote.position.x = 210
		quote.size = Vector2(1500,100)
		quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui.add_button("较新纪念",journey_history.bind(maxi(0,offset-3)),930)
	ui.buttons[-1].disabled = offset==0
	ui.add_button("返回足迹",browse.bind(0),930)
	ui.add_button("更早纪念",journey_history.bind(offset+3),930)
	ui.column(ui.buttons.size()-3,875,62,30)
	ui.buttons[-1].disabled = offset+3>=journeys.size()

func clear_local_records() -> bool:
	if game.mode!=game.Mode.TITLE or game.lan.active(): return false
	var cfg := ConfigFile.new()
	cfg.set_value("stats","version",2)
	cfg.set_value("stats","total",bag())
	cfg.set_value("stats","levels",{})
	cfg.set_value("stats","journeys",[])
	if cfg.save(path+".tmp")!=OK: return false
	if DirAccess.rename_absolute(path+".tmp",path)!=OK: return false
	total=bag()
	levels.clear()
	journeys.clear()
	key=""
	run={}
	finished=false
	head_contact=[false,false]
	reeling=[false,false]
	network_levels.clear()
	network_id=str(Time.get_ticks_usec())
	network_seq=0
	remote_id=""
	remote_seq=-1
	remote_levels.clear()
	dirty=false
	save_clock=0
	net_clock=0
	game.settlement.reset_journey()
	return true
