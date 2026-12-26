extends Node2D

@onready var game = get_parent()
var alpha := 0.0
var hint := 0
var paths := preload("res://spring_path.gd").new()
const HINTS := [
	["爱是包容","按住 ↓  +  →  蹲行","按住 S  +  A  蹲行"],
	["爱是支持","站在蓝色爱心下，托住队友","D + W 跳上蓝色头顶，再按 W 跳上高台"],
	["爱是帮助","贴近墙边，按 ↑ 跳起接手","踩头登台，回到边缘按住 S 伸手"],
	["爱是坚定","← + ↑ 跳到粉色平台，再跳到左岸","跳上中间弹簧，接近最高点按 F 固定，再按解除"],
	["爱是帮助","在左岸边缘按住 ↓ 伸手","踩左侧粉色弹簧，按 A 靠向左墙"],
	["爱是鼓励","踩右侧蓝色弹簧，按 → 回到右岸",""],
	["爱是奉献","→ + ↑ 跳到小粉正上方，弹起后向右走","等小蓝站稳，按 Q 释放冲击波"],
	["爱是牵挂","走到小粉下方，↑ 跳起，被抓住后按 / 固化","向右走出平台，按 F 悬停，按住 S 等小蓝固化"],
	["爱是信任","按 / 固化，保持到小粉落地","走出边缘按 E，按 D 向右荡，上升时再按 E 松绳"],
	["终点已点亮","解除固化后，向右走到爱心下","松开 S，解除固化后一起到达终点"]
]

func reset():
	alpha = 0
	hint = -1

func update_hint(dt: float):
	var b: Vector2 = game.actors[0].position
	var p: Vector2 = game.actors[1].position
	var next := -1
	match game.level:
		1:
			if (b.x>204 and b.x<660) or (p.x<1716 and p.x>1260):
				next = 0
		2:
			if p.x<1180 and (b.x>690 or p.x>440):
				next = 1
		3:
			if b.x<1060 and (b.x>730 or p.x>440):
				next = 2
		4:
			if b.y>600:
				next = 5
			elif b.x<610 and p.y>396:
				next = 4
			elif b.x>610 and (b.x<1500 or p.x<1090):
				next = 3
		5:
			if b.y>451:
				next = 6
		6:
			next = 9 if game.goal_ready else 7
		7:
			if p.x<1320:
				next = 8
	if next!=hint and alpha<=0:
		hint = next
	alpha = move_toward(alpha,1.0 if next==hint and hint>=0 else 0.0,dt*game.hint_rate)

const KEY_TAGS := {"A":"pink_left","D":"pink_right","W":"pink_jump","S":"pink_down","F":"pink_lock","Q":"pink_wave","E":"hook","←":"blue_left","→":"blue_right","↑":"blue_jump","↓":"blue_down","/":"blue_lock"}

func hint_text(index: int,row: int) -> String:
	var output := ""
	for ch in HINTS[index][row]:
		output += game.prefs.caption(KEY_TAGS[ch]) if ch in KEY_TAGS else ch
	return output

func hook_prompt(i: int) -> String:
	var key: String = game.prefs.hook(1-i)
	if game.lan.active(): key = game.prefs.hook(0)+" 或 "+game.prefs.hook(1)
	if game.swinger==1-i: return "按住 "+key+" 收绳"
	if game.swinger==i: return key+" 松绳"
	if game.can_hook(i): return key+" 钩锁"
	return ""

func outside_map():
	var size := Vector2(game.world_width,1080)
	if game.level==0: size = game.data.extent
	var span: Vector2 = Vector2(1920,1080)/game.camera.zoom
	var view := Rect2(game.camera.position-span*0.5,span).grow(4)
	var gray := Color("d9dce1")
	if view.position.x<0: draw_rect(Rect2(view.position,Vector2(-view.position.x,span.y+8)),gray)
	if view.end.x>size.x: draw_rect(Rect2(size.x,view.position.y,view.end.x-size.x,span.y+8),gray)
	if view.position.y<0: draw_rect(Rect2(view.position,Vector2(span.x+8,-view.position.y)),gray)
	if view.end.y>size.y: draw_rect(Rect2(view.position.x,size.y,span.x+8,view.end.y-size.y),gray)

func draw_guides():
	for i in 2:
		var a = game.actors[i]
		var other = game.actors[1-i]
		if a.dot_hint!=Vector2.ZERO:
			draw_circle(a.dot_hint,9,Color.WHITE)
			draw_circle(a.dot_hint,6,other.tint)
		if a.remaining<=0: continue
		var center: Vector2 = a.position-Vector2(0,42)
		var pulse: float = 0.26+0.12*sin(a.clock*4)
		if game.prefs.flags.circle: draw_arc(center,game.hook_range,0,PI,96,Color(a.tint,pulse),3,true)
		if game.prefs.flags.link and game.can_hook(1-i):
			draw_line(center,other.position-Vector2(0,42),Color(a.tint,0.23),3,true)

const Worlds = preload("res://worlds.gd")
var wind := 0.0
const Valley = preload("res://valley.gd")
const Tiles = preload("res://tile_library.gd")

func _ready():
	texture_filter = TEXTURE_FILTER_NEAREST

func skin_at(pos: Vector2) -> String:
	return game.data.get("skins",{}).get(pos,"")

func _draw():
	if game.data.is_empty() or game.actors.is_empty():
		return
	var span: Vector2 = Vector2(1920,1080)/game.camera.zoom
	var view := Rect2(game.camera.position-span*0.5,span)
	var valley: bool = game.data.get("theme","")=="valley"
	if game.level==0: Worlds.sky(self,view,game.data.extent,game.data.theme)
	for layer in ["background","decor","spawn"]:
		for t in game.data.get("items",[]):
			if t.kind==layer and view.intersects(game.Maps.bounds(t)):
				Tiles.scenery(self,t,game.Maps.bounds(t),wind)
			elif layer=="spawn" and t.kind.ends_with("_spawn") and t.has("skin"):
				Tiles.draw(self,t.skin,game.Maps.bounds(t))
	for p in game.data.land:
		var rect := Rect2(p[0],p[2],p[1]-p[0],p[3] if p.size()>3 else 900)
		if not rect.grow(60).intersects(view): continue
		if p.size()>4 and p[4]:
			Tiles.platform(self,p[6] if p.size()>6 else "",game.Maps.collider(p),p[5])
		elif p.size()>6 and Tiles.image(p[6]):
			Tiles.fill(self,p[6],rect,view)
		else:
			draw_rect(rect,Color("444854"))
	if game.data.has("goals"):
		for i in 2:
			heart(game.data.goals[i],game.actors[i].tint)
	elif game.data.has("goal"):
		heart(game.data.goal,Color("e6657f") if game.goal_ready else Color("b1aaba"))
		if not game.goal_ready:
			var g: Vector2 = game.data.goal
			draw_line(g-Vector2(110,7),g+Vector2(-110+220*clampf(game.linked_time/game.link_seconds,0,1),-7),game.PINK,7)
	for spike in game.data.get("spikes",[]):
		var color: Color = Color("677182") if spike[2]==-1 else game.actors[spike[2]].tint
		var pos := Vector2(spike[0],spike[1])
		if Tiles.image(skin_at(pos)):
			draw_set_transform(pos,deg_to_rad(spike[3]))
			Tiles.draw(self,skin_at(pos),Rect2(-36,-36,72,36))
			draw_line(Vector2(-36,-2),Vector2(36,-2),color,4)
			draw_set_transform(Vector2.ZERO)
			continue
		draw_colored_polygon(game.Maps.spike_points(spike[0],spike[1],spike[3]),color)
	if game.data.has("springs"):
		if game.prefs.flags.springs: paths.prepare(game.data.land,Vector2(game.world_width,game.data.extent.y if game.level==0 else 1080),game)
		for i in game.data.springs.size():
			var pad = game.data.springs[i]
			var c: Color = Color("677182") if pad[2]==-1 else game.actors[pad[2]].tint
			if valley and pad[2]==-1: c = Color("43326a")
			var half: float = game.SPRING_HALF_WIDTH
			var remaining: float = game.spring_timers[i]
			var elapsed: float = game.spring_cooldown-remaining
			var ready := 1.0-smoothstep(0.0,game.spring_cooldown*0.9,remaining)
			var kick := 1.0-smoothstep(0.0,minf(0.18,game.spring_cooldown),elapsed)
			var h := lerpf(8,18,ready)+19*kick
			c = c.lerp(Color("b4b5be"),0.65*(1-ready)*(1-kick))
			var deg: int = pad[4] if pad.size()>4 else 0
			var pos := Vector2(pad[0],pad[1])
			if game.prefs.flags.springs:
				draw_set_transform(Vector2.ZERO)
				paths.draw_path(self,paths.trace(pos,deg,game.pad_speed(pad,i),game),Color(c,0.28),3,true)
			draw_set_transform(pos,deg_to_rad(deg))
			if valley and pad[2]==-1:
				draw_rect(Rect2(-half,-h,half*2,h),Color("fff0a8"))
			if Tiles.image(skin_at(pos)):
				Tiles.draw(self,skin_at(pos),Rect2(-half,-h*1.6,half*2,h*1.6))
				draw_line(Vector2(-half,-2),Vector2(half,-2),c,4)
				continue
			for x in [-18,18]:
				var points := PackedVector2Array()
				for j in 5:
					points.append(Vector2(x+(-6 if j%2 else 6),-j*h/4))
				draw_polyline(points,c,3,true)
			draw_line(Vector2(-half,-h),Vector2(half,-h),c,6)
			draw_line(Vector2(-half,-2),Vector2(half,-2),c,4)
		draw_set_transform(Vector2.ZERO)
	if valley: Valley.foreground(self,view)
	outside_map()
	draw_guides()
	if game.swinger>=0:
		var a = game.actors[game.swinger]
		var anchor = game.actors[1-game.swinger]
		var start: Vector2 = anchor.position-Vector2(0,42)
		var end: Vector2 = a.position-Vector2(0,42)
		var slack := maxf(0,game.rope_length-start.distance_to(end))
		var mid := (start+end)*0.5+Vector2(0,slack*0.55)
		draw_polyline(PackedVector2Array([start,mid,end]),Color("565e74"),5,true)
	for i in 2:
		var a = game.actors[i]
		if game.lan.active() and i==int(game.lan.is_host()) and not game.can_hook(i) and game.swinger!=i:
			draw_string(game.ui.font,a.position-Vector2(56,112),"我",HORIZONTAL_ALIGNMENT_CENTER,112,24,a.tint.darkened(0.21))
		if a.wave_age<0.32:
			var progress: float = a.wave_age/0.32
			draw_arc(a.position-Vector2(0,a.height/2),game.wave_radius*sqrt(progress),0,TAU,80,Color(a.tint,1-progress),8,true)
		var prompt := hook_prompt(i)
		if not prompt.is_empty():
			var offset := 147 if game.swinger==1-i else 114
			draw_string(game.ui.font,a.position-Vector2(150,offset),prompt,HORIZONTAL_ALIGNMENT_CENTER,300,26,a.tint.darkened(0.21))
	if alpha>0 and hint>=0:
		var colors := [Color("676b76"),Color("316fc9"),Color("d54572")]
		var pos: Vector2 = game.camera.position-Vector2(0,410)
		if game.level==7:
			pos = Vector2(455,115)
		for i in 3:
			draw_string(game.ui.font,pos+Vector2(-750,i*51),hint_text(hint,i),HORIZONTAL_ALIGNMENT_CENTER,1500,38 if i==0 else 31,Color(colors[i],alpha))

func heart(g: Vector2,color: Color):
	if game.Maps.free_placement("goal",game.data.get("floating",0)):
		draw_rect(Rect2(g.x-110,g.y-164,220,164),Color(color,0.16))
		draw_rect(Rect2(g.x-110,g.y-164,220,164),Color(color,0.7),3)
	draw_rect(Rect2(g.x-110,g.y-7,220,7),color)
	if Tiles.image(skin_at(g)):
		Tiles.draw(self,skin_at(g),Rect2(g-Vector2(32,164),Vector2(64,64)))
		return
	var points := PackedVector2Array()
	for i in 64:
		var t := i*TAU/64
		points.append(g+Vector2(0,-132)+Vector2(16*pow(sin(t),3),-13*cos(t)+5*cos(2*t)+2*cos(3*t)+cos(4*t))*1.8)
	draw_colored_polygon(points,color)
