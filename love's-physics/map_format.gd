extends RefCounted

const VERSION := 2
const LIMIT := 65536
const DEFAULT_SIZE := Vector2(1920,1080)
const MAX_SIDE := 65536
const KINDS := ["block","blue_spawn","pink_spawn","goal","blue_goal","pink_goal","spring","spike"]
const NAMES := ["平台","小蓝起点","小粉起点","共同终点","小蓝终点","小粉终点","弹簧","尖刺"]
const POWERS := [1250,1390,1630]

static func encode(items: Array,extent := DEFAULT_SIZE) -> String:
	return JSON.stringify({"version":VERSION,"width":int(extent.x),"height":int(extent.y),"items":items})

static func number(value) -> bool:
	return (value is float or value is int) and is_finite(value) and absf(value)<=MAX_SIDE and value==floor(value)

# Only plain, bounded geometry is accepted. A skin is an opaque catalog key.
static func decode(source: String) -> Dictionary:
	var bad := {"error":"文件损坏、版本不支持或地图数据越界"}
	if source.length()>LIMIT or source.to_utf8_buffer().size()>LIMIT: return bad
	var doc = JSON.parse_string(source)
	if not doc is Dictionary or not number(doc.get("version")) or int(doc.version) not in [1,VERSION] or not doc.get("items") is Array: return bad
	if doc.items.size()>256: return bad
	var extent := DEFAULT_SIZE
	if doc.version==VERSION:
		if not number(doc.get("width")) or not number(doc.get("height")): return bad
		if doc.width<320 or doc.height<240: return bad
		extent = Vector2(doc.width,doc.height)
	var items := []
	for raw in doc.items:
		if not raw is Dictionary or not raw.get("kind") in KINDS: return bad
		if not number(raw.get("x")) or not number(raw.get("y")): return bad
		var t := {"kind":raw.kind,"x":int(raw.x),"y":int(raw.y)}
		var skin = raw.get("skin","")
		if not skin is String or skin.length()>48 or (skin!="" and not skin.is_valid_ascii_identifier()): return bad
		if skin!="": t.skin = skin
		if t.kind=="block":
			if not number(raw.get("w")) or not number(raw.get("h")) or raw.w<20 or raw.h<20: return bad
			t.w = int(raw.w)
			t.h = int(raw.h)
		if t.kind in ["spring","spike"]:
			if not number(raw.get("color")) or int(raw.color) not in [-1,0,1]: return bad
			t.color = int(raw.color)
			if t.kind=="spring":
				if not number(raw.get("power")) or not int(raw.power) in POWERS: return bad
				t.power = int(raw.power)
		if not Rect2(Vector2.ZERO,extent).encloses(bounds(t)): return bad
		items.append(t)
	return {"items":items,"extent":extent}

static func bounds(t: Dictionary) -> Rect2:
	match t.kind:
		"block": return Rect2(t.x,t.y,t.w,t.h)
		"spring","spike": return Rect2(t.x-36,t.y-36,72,36)
		"blue_spawn","pink_spawn": return Rect2(t.x-32,t.y-84,64,84)
		_: return Rect2(t.x-110,t.y-164,220,164)

static func check(items: Array) -> String:
	var count := {}
	var ground := []
	var markers := []
	for t in items:
		count[t.kind] = count.get(t.kind,0)+1
		if t.kind=="block": ground.append(bounds(t))
		else: markers.append(t)
	if ground.is_empty(): return "请先拖出至少一块平台"
	if count.get("blue_spawn",0)!=1 or count.get("pink_spawn",0)!=1: return "需要小蓝和小粉各一个起点"
	var goals := [count.get("goal",0),count.get("blue_goal",0),count.get("pink_goal",0)]
	if goals!=[1,0,0] and goals!=[0,1,1]: return "请选择一个共同终点，或蓝、粉各一个终点，不能混用"
	for i in markers.size():
		var t = markers[i]
		var r := bounds(t)
		var label := "%s（%d, %d）" % [NAMES[KINDS.find(t.kind)],t.x,t.y]
		var surface := []
		for b in ground:
			if b.intersects(r): return label+" 与平台重叠，请留出空间"
			if b.position.y==t.y: surface.append(b)
			if t.kind=="spring" and b.intersects(Rect2(t.x-32,t.y-84,64,84)):
				return label+" 上方空间不足"
		var left := r.position.x
		surface.sort_custom(func(a,b):return a.position.x<b.position.x)
		for b in surface:
			if b.position.x<=left: left = maxf(left,b.end.x)
		if left<r.end.x: return label+" 底部需要完整的平台支撑"
		for j in i:
			if r.intersects(bounds(markers[j])): return label+" 与其他标记重叠"
	return ""

static func build(items: Array,extent := DEFAULT_SIZE) -> Dictionary:
	var data := {"extent":extent,"land":[],"spawn":[Vector2.ZERO,Vector2.ZERO],"springs":[],"spikes":[],"items":items}
	for t in items:
		var pos := Vector2(t.x,t.y)
		match t.kind:
			"block": data.land.append([t.x,t.x+t.w,t.y,t.h])
			"blue_spawn","pink_spawn": data.spawn[int(t.kind=="pink_spawn")] = pos
			"goal": data.goal = pos
			"blue_goal","pink_goal":
				if not data.has("goals"): data.goals = [Vector2.ZERO,Vector2.ZERO]
				data.goals[int(t.kind=="pink_goal")] = pos
			"spring": data.springs.append([t.x,t.y,t.color,t.power])
			"spike": data.spikes.append([t.x,t.y,t.color])
	return data

static func spike_points(x: float,y: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 3:
		points.append(Vector2(x-36+i*24,y))
		points.append(Vector2(x-24+i*24,y-36))
	points.append(Vector2(x+36,y))
	return points

static func hit(spike: Array,player: int,body: Rect2) -> bool:
	if spike[2]!=-1 and spike[2]!=player: return false
	if body.position.y>=spike[1] or body.end.y<=spike[1]-36: return false
	for i in 3:
		var tip: float = spike[0]-24+i*24
		var dx := absf(tip-clampf(tip,body.position.x,body.end.x))
		if dx<12 and body.end.y>spike[1]-36+3*dx: return true
	return false
