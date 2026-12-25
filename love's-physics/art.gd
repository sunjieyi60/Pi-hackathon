extends Node2D

@onready var game = get_parent()
var alpha := 0.0
var hint := 0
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

func hook_prompt(i: int) -> String:
	var key := "E 或 [ . ]" if game.lan.active() else ("[ . ]" if i==0 else "E")
	if game.swinger==1-i: return "按住 "+key+" 收绳"
	if game.swinger==i: return key+" 松绳"
	if game.can_hook(i): return key+" 钩锁"
	return ""

func _draw():
	if game.data.is_empty() or game.actors.is_empty():
		return
	for p in game.data.land:
		draw_rect(Rect2(p[0],p[2],p[1]-p[0],p[3] if p.size()>3 else 900),Color("444854"))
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
		draw_colored_polygon(game.Maps.spike_points(spike[0],spike[1]),color)
	if game.data.has("springs"):
		for i in game.data.springs.size():
			var pad = game.data.springs[i]
			var c: Color = Color("677182") if pad[2]==-1 else game.actors[pad[2]].tint
			var half: float = game.SPRING_HALF_WIDTH
			var remaining: float = game.spring_timers[i]
			var elapsed: float = game.spring_cooldown-remaining
			var ready := 1.0-smoothstep(0.0,game.spring_cooldown*0.9,remaining)
			var kick := 1.0-smoothstep(0.0,minf(0.18,game.spring_cooldown),elapsed)
			var h := lerpf(8,18,ready)+19*kick
			c = c.lerp(Color("b4b5be"),0.65*(1-ready)*(1-kick))
			draw_set_transform(Vector2(pad[0],pad[1]))
			for x in [-18,18]:
				var points := PackedVector2Array()
				for j in 5:
					points.append(Vector2(x+(-6 if j%2 else 6),-j*h/4))
				draw_polyline(points,c,3,true)
			draw_line(Vector2(-half,-h),Vector2(half,-h),c,6)
			draw_line(Vector2(-half,-2),Vector2(half,-2),c,4)
		draw_set_transform(Vector2.ZERO)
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
			draw_string(game.ui.font,pos+Vector2(-750,i*51),HINTS[hint][i],HORIZONTAL_ALIGNMENT_CENTER,1500,38 if i==0 else 31,Color(colors[i],alpha))

func heart(g: Vector2,color: Color):
	draw_rect(Rect2(g.x-110,g.y-7,220,7),color)
	var points := PackedVector2Array()
	for i in 64:
		var t := i*TAU/64
		points.append(g+Vector2(0,-132)+Vector2(16*pow(sin(t),3),-13*cos(t)+5*cos(2*t)+2*cos(3*t)+cos(4*t))*1.8)
	draw_colored_polygon(points,color)
