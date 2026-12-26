extends RefCounted

const Chats = preload("res://chat_schema.gd")
const VERSION := 18
const EXTRAS := ["gem","anchor","lesson","chat"]
const ZONES := ["boost","no_pink","no_blue","pink_skill","blue_skill","rules"]
const PAINT := ["distance","collapse","block","platform","spring","spike","background"]
const TARGETS := ["block","platform","spring","spike"]
const LIMIT := 65536
const DEFAULT_SIZE := Vector2(1920,1080)
const MAX_SIDE := 65536
const KINDS := ["block","blue_spawn","pink_spawn","goal","blue_goal","pink_goal","spring","spike","platform","decor","background","boost","no_pink","no_blue","pink_skill","blue_skill","checkpoint","gem","anchor","lesson","collapse","distance","chat","rules","object"]
const ART := ["decor","background"]
const TERRAIN := ["block","platform","collapse","distance"]
const NORMALS := [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]
const NAMES := ["砖块","小蓝起点","小粉起点","共同终点","小蓝终点","小粉终点","弹簧","尖刺","平台","装饰","背景","BOOST","NO PINK","NO BLUE","PINK SKILL","BLUE SKILL","检查点","水晶之心","场景锚点","教学提示","坍塌板","距离板","会话点","规则区域","组合物体"]
const RULES := {
 "wave_force":"奉献力度", "wave_radius":"奉献范围", "recoil_ratio":"奉献反作用",
 "wave_cooldown":"奉献冷却", "speed":"移动速度", "jump":"跳跃初速度",
 "gravity":"重力", "seconds":"坚定不移时长", "refill_seconds":"坚定不移恢复时间"
}
const POWERS := [1250,1390,1630]

static func encode(items: Array,extent := DEFAULT_SIZE,scenery := "",floating := 0,bg := "",narration := {}) -> String:
	return JSON.stringify({"narration":narration,"bg":bg,"floating":floating,"theme":scenery,"version":VERSION,"width":int(extent.x),"height":int(extent.y),"items":items})

static func valid_paint(value) -> bool:
	return value is String and (value=="" or (value.length()==6 and value.is_valid_hex_number(false) and Color.html_is_valid(value)))

static func scalar(value,low: float,high: float) -> bool:
	return (value is float or value is int) and is_finite(value) and value>=low and value<=high

static func number(value) -> bool:
	return (value is float or value is int) and is_finite(value) and absf(value)<=MAX_SIDE and value==floor(value)

# Only plain, bounded geometry is accepted. A skin is an opaque catalog key.
static func decode(source: String,depth := 0) -> Dictionary:
	var bad := {"error":"文件损坏、版本不支持或地图数据越界"}
	if depth>4: return bad
	if source.length()>LIMIT or source.to_utf8_buffer().size()>LIMIT: return bad
	var doc = JSON.parse_string(source)
	if not doc is Dictionary or not number(doc.get("version")) or int(doc.version) not in [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,VERSION] or not doc.get("items") is Array: return bad
	if doc.items.size()>256: return bad
	var extent := DEFAULT_SIZE
	if doc.version>=2:
		if not number(doc.get("width")) or not number(doc.get("height")): return bad
		if doc.width<(320 if depth==0 else 20) or doc.height<(240 if depth==0 else 20): return bad
		extent = Vector2(doc.width,doc.height)
	var bg = doc.get("bg","")
	if not valid_paint(bg): return bad
	var scenery = doc.get("theme","")
	if scenery not in ["","valley","frost","candy","dusk","story1","story2","story3","story4","story5","story6","story7","story8"]: return bad
	var floating = doc.get("floating",0)
	if not number(floating) or floating<0 or floating>7: return bad
	var items := []
	for raw in doc.items:
		if not raw is Dictionary or not raw.get("kind") in KINDS: return bad
		if not number(raw.get("x")) or not number(raw.get("y")): return bad
		var t := {"kind":raw.kind,"x":int(raw.x),"y":int(raw.y)}
		var skin = raw.get("skin","")
		if not skin is String or skin.length()>48 or (skin!="" and not skin.is_valid_ascii_identifier()): return bad
		if t.kind=="chat":
			var conversation := Chats.decode(raw)
			if conversation.is_empty(): return {"error":"会话配置无效：需要有效 ID、1–12 句对白与正确的触发设置"}
			t.merge(conversation)
		if t.kind=="object":
			for key in ["w","h"]:
				if not number(raw.get(key)) or raw[key]<20: return bad
				t[key] = int(raw[key])
			for key in ["gravity","passable","pickable"]:
				var value = raw.get(key,key!="passable")
				if not value is bool: return bad
				t[key] = value
			if not raw.get("parts") is Array or raw.parts.is_empty(): return bad
			var nested := decode(encode(raw.parts,Vector2(t.w,t.h),"",7),depth+1)
			if nested.has("error"): return bad
			t.parts = nested.items
			for part in t.parts:
				if part.kind not in TERRAIN+ZONES+ART+["spring","spike","anchor","object"]: return bad
		if t.kind=="rules":
			var who = raw.get("target",-1)
			if not number(who) or int(who) not in [-1,0,1]: return bad
			t.target = int(who)
			var rules = raw.get("rules",{})
			if not rules is Dictionary: return bad
			t.rules = {}
			for key in rules:
				if key not in RULES or not scalar(rules[key],0 if key in ["wave_force","recoil_ratio"] else 1,1000): return bad
				t.rules[key] = float(rules[key])
		if t.kind=="boost":
			var targets = raw.get("targets",7)
			if not number(targets) or int(targets)<0 or int(targets)>7: return bad
			t.targets = int(targets)
			if raw.has("acceleration"):
				if not scalar(raw.acceleration,0,50000): return bad
				t.acceleration = float(raw.acceleration)
			if raw.has("rotation"):
				if not scalar(raw.rotation,0,360): return bad
				t.rotation = fposmod(float(raw.rotation),360)
		if t.kind=="distance":
			var threshold = raw.get("distance",500)
			if not number(threshold) or threshold<1 or threshold>MAX_SIDE: return bad
			t.distance = int(threshold)
			var disappear = raw.get("disappear_far",false)
			if not disappear is bool: return bad
			if disappear: t.disappear_far = true
		if t.kind=="collapse":
			var once = raw.get("one_shot",false)
			if not once is bool: return bad
			if once: t.one_shot = true
			for key in ["fall_delay","restore_delay"]:
				var delay = raw.get(key,1 if key=="fall_delay" else 3)
				if not (delay is float or delay is int) or not is_finite(delay) or delay<0.1 or delay>120: return bad
				t[key] = float(delay)
		if skin!="":
			t.skin = skin
			var flat = raw.get("flat",0)
			if not number(flat) or flat<0 or flat>100: return bad
			if flat: t.flat = int(flat)
		if t.kind=="lesson":
			var text = raw.get("text")
			if not text is String or text.strip_edges()=="" or text.length()>64 or "\n" in text: return bad
			t.text = text
			for key in ["dx","dy","radius","who","rule"]:
				var value = raw.get(key,{"dx":0,"dy":160,"radius":300,"who":-1,"rule":0}[key])
				if not number(value): return bad
				t[key] = int(value)
			if not Rect2(Vector2.ZERO,extent).has_point(Vector2(t.x+t.dx,t.y+t.dy)): return bad
			if t.who not in [-1,0,1] or t.radius<1 or t.radius>4096 or t.rule not in [0,1,2]: return bad
			var actions = raw.get("actions",[])
			if not actions is Array or actions.size()>8: return bad
			var content = raw.get("content","")
			if not content is String or content.length()>300: return bad
			t.content = content
			var roles = raw.get("roles",[])
			if not roles is Array or roles.size()>8: return bad
			t.roles = []
			for role in roles:
				if not number(role) or int(role) not in [0,1,2,3]: return bad
				t.roles.append(int(role))
			t.actions = []
			for action in actions:
				if not number(action) or action<0 or action>6: return bad
				t.actions.append(int(action))
		var paint = raw.get("paint","")
		if not valid_paint(paint): return bad
		if paint!="" and t.kind in PAINT: t.paint = paint
		if t.kind in TERRAIN and raw.has("color"):
			if not number(raw.color) or int(raw.color) not in [-1,0,1]: return bad
			t.color = int(raw.color)
		if t.kind in TERRAIN or t.kind in ART or t.kind in ZONES:
			if not number(raw.get("w")) or not number(raw.get("h")) or raw.w<20 or raw.h<20: return bad
			t.w = int(raw.w)
			t.h = int(raw.h)
		if t.kind in ["platform","spring","spike","decor","background"]:
			var angle = raw.get("rotation",0)
			if not number(angle) or int(angle) not in [0,90,180,270]: return bad
			if angle!=0 or t.kind=="boost": t.rotation = int(angle)
		if t.kind in ["spring","spike"]:
			for key in ["w","h"]:
				var size_value = raw.get(key,72 if key=="w" else 36)
				if not number(size_value) or size_value<20 or size_value>2048: return bad
				t[key] = int(size_value)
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
	var narration = doc.get("narration",{})
	if not narration is Dictionary: return bad
	if not narration.is_empty():
		if not narration.get("title") is String or narration.title.length()>80 or not narration.get("pages") is Array or narration.pages.size()>12: return bad
		for page in narration.pages:
			if not page is String or page.strip_edges().is_empty() or page.length()>400: return bad
	return {"narration":narration,"items":items,"extent":extent,"theme":scenery,"floating":int(floating),"bg":bg}

static func normal(t: Dictionary) -> Vector2:
	if t.kind=="boost": return Vector2.UP.rotated(deg_to_rad(float(t.get("rotation",0))))
	return NORMALS[int(t.get("rotation",0)/90.0)]

static func occupied(t: Dictionary,items: Array) -> bool:
	for old in items:
		if old.kind=="chat" and t.kind=="chat": continue
		if old.kind in EXTRAS or t.kind in EXTRAS or old.kind in ART or t.kind in ART or old.kind in ZONES or t.kind in ZONES or old.kind=="object" or t.kind=="object":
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
		"gem","anchor","lesson","chat": return Rect2(t.x-28,t.y-28,56,56)
		"checkpoint": return Rect2(t.x-80,t.y-120,160,120)
		"block","platform","collapse","distance","decor","background","boost","no_pink","no_blue","pink_skill","blue_skill","rules","object": return Rect2(t.x,t.y,t.w,t.h)
		"spring","spike":
			var n := normal(t)
			var height: float = t.get("h",36)
			var half := n.abs()*height/2+n.orthogonal().abs()*float(t.get("w",72))/2
			return Rect2(Vector2(t.x,t.y)+n*height/2-half,half*2)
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
	return [t.x,t.x+t.w,t.y,t.h,t.kind=="platform",t.get("rotation",0),t.get("skin",""),t.get("color",-1),t.get("paint",""),t.get("flat",0),t.get("fall_delay",0.0),t.get("restore_delay",3.0),t.get("distance",0),t.get("one_shot",false),t.get("disappear_far",false)]

static func free_placement(kind: String,mask: int) -> bool:
	var flag := 1 if kind.ends_with("_spawn") else 2 if kind in ["spring","spike"] else 4 if kind.ends_with("goal") else 0
	return (flag & mask)!=0

static func check(items: Array,floating := 0) -> String:
	items = expanded(items)
	var count := {}
	var ground := []
	var solid := []
	var markers := []
	var forbidden := []
	var chat_ids := {}
	for t in items:
		count[t.kind] = count.get(t.kind,0)+1
		if t.kind=="chat":
			if Chats.decode(t).is_empty(): return "请补全会话内容与触发设置"
			if chat_ids.has(t.id): return "会话 ID 重复，请复制为新的会话点"
			chat_ids[t.id] = true
		if t.kind in ["no_blue","no_pink"]: forbidden.append(t)
		if t.kind in TERRAIN:
			ground.append([bounds(t),t.get("color",-1)])
			solid.append([collider(terrain(t)),t.get("color",-1)])
		elif t.kind not in ART and t.kind not in ZONES and t.kind not in EXTRAS: markers.append(t)
	if count.get("chat",0)>16: return "每张地图最多设置 16 组会话"
	if count.get("gem",0)>3: return "每关最多放置 3 颗水晶之心"
	if ground.is_empty() and (floating & 5)!=5: return "请先拖出至少一块砖块或平台"
	if count.get("blue_spawn",0)!=1 or count.get("pink_spawn",0)!=1: return "需要小蓝和小粉各一个起点"
	var goals := [count.get("goal",0),count.get("blue_goal",0),count.get("pink_goal",0)]
	if goals!=[1,0,0] and goals!=[0,1,1]: return "请选择一个共同终点，或蓝、粉各一个终点，不能混用"
	for i in markers.size():
		var t = markers[i]
		var r := bounds(t)
		var label := "%s（%d, %d）" % [NAMES[KINDS.find(t.kind)],t.x,t.y]
		if t.kind=="checkpoint":
			for danger in forbidden:
				var side := 40 if danger.kind=="no_blue" else -40
				if bounds(danger).intersects(Rect2(t.x+side-32,t.y-84,64,84)):
					return label+" 复活位置与禁区重叠"
		var n := normal(t)
		var axis := Vector2(n.y,n.x).abs()
		var base := Vector2(t.x,t.y).dot(n)
		var surface := []
		var team: int = 0 if t.kind.begins_with("blue_") else 1 if t.kind.begins_with("pink_") else t.get("color",-1)
		for entry in solid:
			if team!=-1 and entry[1]!=-1 and team!=entry[1]: continue
			var wall: Rect2 = entry[0]
			if wall.intersects(r): return label+" 与地形重叠，请留出空间"
			if t.kind=="spring" and n==Vector2.UP and wall.intersects(Rect2(t.x-32,t.y-84,64,84)):
				return label+" 上方空间不足"
		for entry in ground:
			if entry[1]!=-1 and entry[1]!=team: continue
			var b: Rect2 = entry[0]
			if face(b,n)==base: surface.append(Vector2(b.position.dot(axis),b.end.dot(axis)))
		var left := r.position.dot(axis)
		surface.sort_custom(func(a,b):return a.x<b.x)
		for span in surface:
			if span.x<=left: left = maxf(left,span.y)
		if left<r.end.dot(axis) and not free_placement(t.kind,floating): return label+" 背面需要完整的砖块或平台支撑"
		for j in i:
			if r.intersects(bounds(markers[j])): return label+" 与其他标记重叠"
	return ""

static func build(items: Array,extent := DEFAULT_SIZE,scenery := "",floating := 0,bg := "") -> Dictionary:
	var data := {"chats":[],"objects":[],"gems":[],"anchors":[],"lessons":[],"strengths":{},"zones":[],"paints":{},"bg":bg,"floating":floating,"theme":scenery,"skins":{},"extent":extent,"land":[],"spawn":[Vector2.ZERO,Vector2.ZERO],"springs":[],"spikes":[],"items":items}
	for t in items:
		var pos := Vector2(t.x,t.y)
		if t.kind=="object": data.objects.append(t)
		if t.kind in ZONES or t.kind=="checkpoint": data.zones.append(t)
		if t.has("skin") and t.has("flat") and t.kind not in TERRAIN and t.kind not in ART: data.strengths[pos]=t.flat
		if t.kind=="chat": data.chats.append(t.duplicate(true))
		if t.kind=="gem": data.gems.append(pos)
		if t.kind=="anchor": data.anchors.append(pos+Vector2(0,42))
		if t.kind=="lesson":
			data.lessons.append([pos+Vector2(t.dx,t.dy),pos,t.radius,t.who,t.text,t.actions,t.rule,t.get("content",""),t.get("roles",[])])
		if t.kind in ["spring","spike"] and t.has("paint"): data.paints[pos]=t.paint
		if t.has("skin") and t.kind not in TERRAIN and t.kind not in ART: data.skins[pos]=t.skin
		match t.kind:
			"block","platform","collapse","distance": data.land.append(terrain(t))
			"blue_spawn","pink_spawn": data.spawn[int(t.kind=="pink_spawn")] = pos
			"goal": data.goal = pos
			"blue_goal","pink_goal":
				if not data.has("goals"): data.goals = [Vector2.ZERO,Vector2.ZERO]
				data.goals[int(t.kind=="pink_goal")] = pos
			"spring": data.springs.append([t.x,t.y,t.color,t.power,t.get("rotation",0),t.get("fixed_power",false),t.get("w",72),t.get("h",36)])
			"spike": data.spikes.append([t.x,t.y,t.color,t.get("rotation",0),t.get("w",72),t.get("h",36)])
	return data

static func spike_points(x: float,y: float,angle := 0,width := 72.0,height := 36.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 3:
		points.append(Vector2(x-width/2+i*width/3,y))
		points.append(Vector2(x-width/3+i*width/3,y-height))
	points.append(Vector2(x+width/2,y))
	if angle:
		var origin := Vector2(x,y)
		for i in points.size(): points[i] = origin+(points[i]-origin).rotated(deg_to_rad(angle))
	return points

static func hit(spike: Array,player: int,body: Rect2) -> bool:
	if spike[2]!=-1 and spike[2]!=player: return false
	var n: Vector2 = NORMALS[int(spike[3]/90.0)] if spike.size()>3 else Vector2.UP
	var side := n.orthogonal()
	var delta := body.get_center()-Vector2(spike[0],spike[1])
	var sx: float = float(spike[4])/72 if spike.size()>4 else 1.0
	var sy: float = float(spike[5])/36 if spike.size()>5 else 1.0
	delta = side*delta.dot(side)/sx+n*delta.dot(n)/sy
	var depth := body.size.dot(n.abs())*0.5/sy
	var across := body.size.dot(side.abs())*0.5/sx
	var near := delta.dot(n)-depth
	if near>=36 or near+depth*2<=0: return false
	for i in 3:
		var dx := maxf(0,absf(delta.dot(side)-(i-1)*24)-across)
		if dx<12 and near<36-3*dx: return true
	return false

# Convert nested local part coordinates to world coordinates for validation.
static func expanded(items: Array,offset := Vector2.ZERO) -> Array:
	var result := []
	for source in items:
		var t: Dictionary = source.duplicate(true)
		t.x += int(offset.x)
		t.y += int(offset.y)
		if t.kind=="object": result.append_array(expanded(t.parts,Vector2(t.x,t.y)))
		else: result.append(t)
	return result
