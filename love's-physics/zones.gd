extends RefCounted

const Maps = preload("res://map_format.gd")
const COLORS := {"boost":"168774","no_pink":"da335e","no_blue":"2261cb","pink_skill":"ca4085","blue_skill":"345bc5"}

static func body(a) -> Rect2:
	return Rect2(a.position-Vector2(32,a.height),Vector2(64,a.height))

static func value(a,key: String,base: float) -> float:
	return base*float(a.rule_scales.get(key,100.0))/100.0

static func before(game,i: int,_dt: float):
	var a = game.actors[i]
	a.rule_scales.clear()
	a.boost_force = Vector2.ZERO
	a.boost_auto_force = 0.0
	a.boost_axis = Vector2.ZERO
	a.boost_auto = false
	for t in game.data.get("zones",[]):
		if not Maps.bounds(t).intersects(body(a)): continue
		if t.kind=="rules" and t.get("target",-1) in [-1,i]:
			a.rule_scales.merge(t.get("rules",{}),true)
		if t.kind=="boost" and (int(t.get("targets",7)) & (1<<i))!=0:
			var force: float = t.get("acceleration",game.boost_accel)
			if t.has("rotation"):
				a.boost_force += Maps.normal(t)*force
				a.boost_axis += Maps.normal(t)
			else:
				a.boost_auto = true
				a.boost_auto_force += force
		if t.kind==("pink_skill" if i==0 else "blue_skill"):
			game.chat.restricted |= 1<<i
			if game.chat.restricted==3: game.chat.request("restricted_both",i)
			a.keys &= ~a.WAVE
			if a.remaining<=0: a.keys &= ~a.LOCK

static func after(game) -> bool:
	var flag: Vector2 = game.checkpoint
	for t in game.data.zones:
		var r := Maps.bounds(t)
		if t.kind=="checkpoint":
			var pos := Vector2(t.x,t.y)
			if pos==flag: continue
			var seen := int(game.touches.get(pos,0))
			for i in 2:
				if r.intersects(body(game.actors[i])): seen |= 1<<i
			game.touches[pos] = seen
			if seen==3:
				flag = pos
				game.touches.clear()
		elif t.kind in ["no_pink","no_blue"]:
			if r.intersects(game.actors[int(t.kind=="no_pink")].hurtbox()): return true
	if flag!=game.checkpoint:
		game.audio.event("checkpoint")
		game.achievements.event("checkpoint")
	game.checkpoint = flag
	return false

# Reusable transparent tiles, rasterized once. Repetition never stretches the motifs.
static var textures := {}

static func tile(key: String,w: int,h: int,svg: String) -> Texture2D:
	if not textures.has(key):
		var img := Image.new()
		var source := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" fill="white">%s</svg>' % [w,h,svg]
		if img.load_svg_from_string(source)!=OK: return null
		textures[key] = ImageTexture.create_from_image(img)
	return textures[key]

static func motif(kind: String,angle: float) -> Texture2D:
	if kind=="boost":
		if angle<0:
			return tile("flow",48,48,'<path d="M24 3l8 9h-5v7h-6v-7h-5zM45 24l-9 8v-5h-7v-6h7v-5zM24 45l-8-9h5v-7h6v7h5zM3 24l9-8v5h7v6h-7v5z"/>')
		return tile("jet"+str(angle),48,48,'<g transform="rotate(%s 24 24)"><path d="M7 21L24 5l17 16v9L24 15 7 30z"/><path opacity=".55" d="M7 36l17-16 17 16v8L24 29 7 44z"/></g>' % angle)
	if kind.begins_with("no_"):
		var cross := '<path d="M-8-12L0-4 8-12 12-8 4 0 12 8 8 12 0 4-8 12-12 8-4 0-12-8Z"/>'
		return tile("danger",72,60,'<g transform="translate(18 15)">'+cross+'</g><g transform="translate(54 45)">'+cross+'</g><path opacity=".55" d="M52 13h4v4h-4zM16 43h4v4h-4z"/>')
	var emblem := '<path d="M0 13L-14-1V-8L-9-13H-4L0-9 4-13H9L14-8V-1Z"/>' if kind=="pink_skill" else '<path fill-rule="evenodd" d="M0-17L15 0 0 17-15 0Z M0-9L-8 0 0 9 8 0Z"/><path d="M0-4L4 0 0 4-4 0Z"/>'
	return tile(kind,104,84,'<g transform="translate(26 21)">'+emblem+'</g><path d="M78 49L81 60 92 63 81 66 78 77 75 66 64 63 75 60Z"/><path opacity=".55" d="M22 62h8v2h-8zM25 59h2v8h-2zM76 19h4v4h-4z"/>')

static func flag(c: CanvasItem,foot: Vector2,lit: bool):
	var ink := Color("116958") if lit else Color("4d4369")
	c.draw_rect(Rect2(foot-Vector2(16,6),Vector2(32,6)),ink)
	c.draw_line(foot,foot-Vector2(0,114),ink,6)
	c.draw_circle(foot-Vector2(0,114),6,ink)
	var cloth := tile("cloth",76,50,'<path d="M0 0H76L60 25 76 50H0Z"/>')
	c.draw_texture_rect(cloth,Rect2(foot+Vector2(0,-108),Vector2(76,50)),false,ink)
	if lit:
		c.draw_polyline(PackedVector2Array([foot+Vector2(16,-84),foot+Vector2(28,-72),foot+Vector2(48,-94)]),Color("b5ffdf"),6)
	else:
		var checks := tile("finish",20,20,'<path d="M0 0h10v10H0zM10 10h10v10H10z"/>')
		c.draw_texture_rect(checks,Rect2(foot+Vector2(8,-103),Vector2(50,40)),true,Color("fff5d9"))

static func draw(c: CanvasItem,t: Dictionary,font: Font,active := Vector2.ZERO,neutral := false,editing := false):
	if t.kind=="rules":
		if editing:
			var area := Maps.bounds(t)
			c.draw_rect(area,Color(0.55,0.35,0.8,0.12))
			c.draw_rect(area,Color("8864ac"),false,3)
			c.draw_string(font,area.position+Vector2(8,30),"规则区域 · "+["小蓝","小粉","双方"][posmod(t.get("target",-1),3)],HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color("684889"))
		return
	if t.kind=="checkpoint":
		var foot := Vector2(t.x,t.y)
		flag(c,foot,active==foot)
		return
	var r := Maps.bounds(t)
	var color := Color(COLORS[t.kind])
	if neutral and not t.kind=="boost": color = Color("995213" if t.kind.contains("pink") else "28594c")
	var deadly: bool = t.kind.begins_with("no_")
	var boost: bool = t.kind=="boost"
	var angle: float = t.get("rotation",-1)
	var pattern := motif(t.kind,angle)
	var edge := color.darkened(0.14)
	c.draw_rect(r,Color(color,0.16 if deadly else 0.14 if boost else 0.085))
	var opacity := 0.64 if boost else 0.43 if deadly else 0.25
	if minf(r.size.x,r.size.y)<42:
		var side := minf(r.size.x,r.size.y)-4
		var icon := Rect2(r.get_center()-Vector2.ONE*side/2,Vector2.ONE*side)
		c.draw_texture_rect(pattern,icon,false,Color(color,0.88))
	else:
		c.draw_texture_rect(pattern,r,true,Color(color,opacity))
	c.draw_rect(r.grow(-1.5),Color(edge,0.87),false,3)
	if deadly:
		var tape := tile("tape",24,10,'<path d="M-10 10L0 0H12L2 10ZM14 10L24 0H36L26 10Z"/>')
		for y in [r.position.y,r.end.y-9]:
			c.draw_texture_rect(tape,Rect2(r.position.x,y,r.size.x,9),true,edge)
	elif not boost:
		var arm := minf(22,minf(r.size.x,r.size.y)*0.35)
		for d in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
			var p: Vector2 = r.get_center()+d*(r.size/2-Vector2.ONE*3)
			c.draw_polyline(PackedVector2Array([p-Vector2(arm*d.x,0),p,p-Vector2(0,arm*d.y)]),edge,6)
	if r.size.x<72 or r.size.y<64: return
	var text: String = t.kind.replace("_"," ").to_upper()
	var size := clampi(int((r.size.x-16)/(text.length()*0.75)),11,23)
	var width := minf(r.size.x-6,ceilf(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x)+20)
	var h := size+10
	var pos := Vector2(roundf(r.get_center().x-width*0.5),r.position.y+(12 if deadly else 4))
	c.draw_rect(Rect2(pos,Vector2(width,h)),edge)
	c.draw_string(font,pos+Vector2(0,size+1),text,HORIZONTAL_ALIGNMENT_CENTER,width,size,Color.WHITE)
