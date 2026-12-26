extends RefCounted

const VERSION := 6
const LIMIT := 65536
const DEFAULT_SIZE := Vector2(1920,1080)
const MAX_SIDE := 65536
const KINDS := ["block","blue_spawn","pink_spawn","goal","blue_goal","pink_goal","spring","spike","platform","decor","background"]
const ART := ["decor","background"]
const TERRAIN := ["block","platform"]
const NORMALS := [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]
const NAMES := ["砖块","小蓝起点","小粉起点","共同终点","小蓝终点","小粉终点","弹簧","尖刺","平台","装饰","背景"]
const POWERS := [1250,1390,1630]

static func encode(items: Array,extent := DEFAULT_SIZE,scenery := "",floating := 0) -> String:
	return JSON.stringify({"floating":floating,"theme":scenery,"version":VERSION,"width":int(extent.x),"height":int(extent.y),"items":items})

static func number(value) -> bool:
	return (value is float or value is int) and is_finite(value) and absf(value)<=MAX_SIDE and value==floor(value)

# Only plain, bounded geometry is accepted. A skin is an opaque catalog key.
static func decode(source: String) -> Dictionary:
	var bad := {"error":"文件损坏、版本不支持或地图数据越界"}
	if source.length()>LIMIT or source.to_utf8_buffer().size()>LIMIT: return bad
	var doc = JSON.parse_string(source)
	if not doc is Dictionary or not number(doc.get("version")) or int(doc.version) not in [1,2,3,4,5,VERSION] or not doc.get("items") is Array: return bad
	if doc.items.size()>256: return bad
	var extent := DEFAULT_SIZE
	if doc.version>=2:
		if not number(doc.get("width")) or not number(doc.get("height")): return bad
		if doc.width<320 or doc.height<240: return bad
		extent = Vector2(doc.width,doc.height)
	var scenery = doc.get("theme","")
	if scenery not in ["","valley","frost","candy","dusk"]: return bad
	var floating = doc.get("floating",0)
	if not number(floating) or floating<0 or floating>7: return bad
	var items := []
	for raw in doc.items:
		if not raw is Dictionary or not raw.get("kind") in KINDS: return bad
		if not number(raw.get("x")) or not number(raw.get("y")): return bad
		var t := {"kind":raw.kind,"x":int(raw.x),"y":int(raw.y)}
		var skin = raw.get("skin","")
		if not skin is String or skin.length()>48 or (skin!="" and not skin.is_valid_ascii_identifier()): return bad
		if skin!="": t.skin = skin
		if t.kind in TERRAIN or t.kind in ART:
			if not number(raw.get("w")) or not number(raw.get("h")) or raw.w<20 or raw.h<20: return bad
			t.w = int(raw.w)
			t.h = int(raw.h)
		if t.kind in ["platform","spring","spike"]:
			var angle = raw.get("rotation",0)
			if not number(angle) or int(angle) not in [0,90,180,270]: return bad
			if angle!=0: t.rotation = int(angle)
		if t.kind in ["spring","spike"]:
			if not number(raw.get("color")) or int(raw.color) not in [-1,0,1]: return bad
			t.color = int(raw.color)
			if t.kind=="spring":
				if not number(raw.get("power")) or raw.power<1 or raw.power>4000: return bad
				t.power = int(raw.power)
				if raw.get("fixed_power",false)==true or t.power not in POWERS: t.fixed_power = true
		if not Rect2(Vector2.ZERO,extent).encloses(bounds(t)): return bad
		if occupied(t,items):
			if not items.has(t): return {"error":"同一位置的物件冲突，请检查地图"}
			continue
		items.append(t)
	return {"items":items,"extent":extent,"theme":scenery,"floating":int(floating)}

static func normal(t: Dictionary) -> Vector2:
	return NORMALS[int(t.get("rotation",0)/90.0)]

static func occupied(t: Dictionary,items: Array) -> bool:
	for old in items:
		if old.kind in ART or t.kind in ART:
			if old.kind==t.kind and bounds(old)==bounds(t): return true
			continue
		if t.kind in TERRAIN and old.kind in TERRAIN:
			if bounds(t)==bounds(old): return true
		elif t.kind not in TERRAIN and old.kind not in TERRAIN and t.x==old.x and t.y==old.y:
			return true
	return false

static func face(rect: Rect2,n: Vector2) -> float:
	return rect.get_center().dot(n)+rect.size.dot(n.abs())*0.5

static func bounds(t: Dictionary) -> Rect2:
	match t.kind:
		"block","platform","decor","background": return Rect2(t.x,t.y,t.w,t.h)
		"spring","spike":
			var n := normal(t)
			var half := Vector2(36,36)-n.abs()*18
			return Rect2(Vector2(t.x,t.y)+n*18-half,half*2)
		"blue_spawn","pink_spawn": return Rect2(t.x-32,t.y-84,64,84)
		_: return Rect2(t.x-110,t.y-164,220,164)

static func strip(rect: Rect2,deg: int) -> Rect2:
	var n: Vector2 = NORMALS[int(deg/90.0)]
	var trim := maxf(0,rect.size.dot(n.abs())-8)
	return Rect2(rect.position+n.max(Vector2.ZERO)*trim,rect.size-n.abs()*trim)

static func collider(p: Array) -> Rect2:
	var r := Rect2(p[0],p[2],p[1]-p[0],p[3] if p.size()>3 else 900)
	return strip(r,p[5]) if p.size()>4 and p[4] else r

static func terrain(t: Dictionary) -> Array:
	return [t.x,t.x+t.w,t.y,t.h,t.kind=="platform",t.get("rotation",0)]

static func free_placement(kind: String,mask: int) -> bool:
	var flag := 1 if kind.ends_with("_spawn") else 2 if kind in ["spring","spike"] else 4 if kind.ends_with("goal") else 0
	return (flag & mask)!=0

static func check(items: Array,floating := 0) -> String:
	var count := {}
	var ground := []
	var solid := []
	var markers := []
	for t in items:
		count[t.kind] = count.get(t.kind,0)+1
		if t.kind in TERRAIN:
			ground.append(bounds(t))
			solid.append(collider(terrain(t)))
		elif t.kind not in ART: markers.append(t)
	if ground.is_empty() and (floating & 5)!=5: return "请先拖出至少一块砖块或平台"
	if count.get("blue_spawn",0)!=1 or count.get("pink_spawn",0)!=1: return "需要小蓝和小粉各一个起点"
	var goals := [count.get("goal",0),count.get("blue_goal",0),count.get("pink_goal",0)]
	if goals!=[1,0,0] and goals!=[0,1,1]: return "请选择一个共同终点，或蓝、粉各一个终点，不能混用"
	for i in markers.size():
		var t = markers[i]
		var r := bounds(t)
		var label := "%s（%d, %d）" % [NAMES[KINDS.find(t.kind)],t.x,t.y]
		var n := normal(t)
		var axis := Vector2(n.y,n.x).abs()
		var base := Vector2(t.x,t.y).dot(n)
		var surface := []
		for wall in solid:
			if wall.intersects(r): return label+" 与地形重叠，请留出空间"
			if t.kind=="spring" and n==Vector2.UP and wall.intersects(Rect2(t.x-32,t.y-84,64,84)):
				return label+" 上方空间不足"
		for b in ground:
			if face(b,n)==base: surface.append(Vector2(b.position.dot(axis),b.end.dot(axis)))
		var left := r.position.dot(axis)
		surface.sort_custom(func(a,b):return a.x<b.x)
		for span in surface:
			if span.x<=left: left = maxf(left,span.y)
		if left<r.end.dot(axis) and not free_placement(t.kind,floating): return label+" 背面需要完整的砖块或平台支撑"
		for j in i:
			if r.intersects(bounds(markers[j])): return label+" 与其他标记重叠"
	return ""

static func build(items: Array,extent := DEFAULT_SIZE,scenery := "",floating := 0) -> Dictionary:
	var data := {"floating":floating,"theme":scenery,"skins":{},"extent":extent,"land":[],"spawn":[Vector2.ZERO,Vector2.ZERO],"springs":[],"spikes":[],"items":items}
	for t in items:
		var pos := Vector2(t.x,t.y)
		if t.has("skin") and t.kind not in TERRAIN and t.kind not in ART: data.skins[pos]=t.skin
		match t.kind:
			"block","platform": data.land.append(terrain(t)+[t.get("skin","")])
			"blue_spawn","pink_spawn": data.spawn[int(t.kind=="pink_spawn")] = pos
			"goal": data.goal = pos
			"blue_goal","pink_goal":
				if not data.has("goals"): data.goals = [Vector2.ZERO,Vector2.ZERO]
				data.goals[int(t.kind=="pink_goal")] = pos
			"spring": data.springs.append([t.x,t.y,t.color,t.power,t.get("rotation",0),t.get("fixed_power",false)])
			"spike": data.spikes.append([t.x,t.y,t.color,t.get("rotation",0)])
	return data

static func spike_points(x: float,y: float,angle := 0) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 3:
		points.append(Vector2(x-36+i*24,y))
		points.append(Vector2(x-24+i*24,y-36))
	points.append(Vector2(x+36,y))
	if angle:
		var origin := Vector2(x,y)
		for i in points.size(): points[i] = origin+(points[i]-origin).rotated(deg_to_rad(angle))
	return points

static func hit(spike: Array,player: int,body: Rect2) -> bool:
	if spike[2]!=-1 and spike[2]!=player: return false
	var n: Vector2 = NORMALS[int(spike[3]/90.0)] if spike.size()>3 else Vector2.UP
	var side := n.orthogonal()
	var delta := body.get_center()-Vector2(spike[0],spike[1])
	var depth := body.size.dot(n.abs())*0.5
	var across := body.size.dot(side.abs())*0.5
	var near := delta.dot(n)-depth
	if near>=36 or near+depth*2<=0: return false
	for i in 3:
		var dx := maxf(0,absf(delta.dot(side)-(i-1)*24)-across)
		if dx<12 and near<36-3*dx: return true
	return false
