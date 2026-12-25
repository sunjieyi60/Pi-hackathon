extends Node2D

@onready var game = get_parent()
var foreground := false
const LESSONS := ["相遇","依靠","回应","坚定","奉献","信任","平衡","留白","靠近","给予","换位","默契"]

func glint(at: Vector2,c: Color,r: float):
	draw_circle(at,r*2.2,Color(c,0.12),true,-1,true)
	draw_circle(at,r,c,true,-1,true)

func cues():
	var b = game.actors[0]
	var p = game.actors[1]
	var pulse := 0.5+0.5*sin(b.clock*4)
	# Contact compresses a small, shared line in the riders' colours.
	for i in 2:
		var a = game.actors[i]
		var peer = game.actors[1-i]
		if a.supported and peer.remaining<=0:
			var contact: Vector2 = peer.position-Vector2(0,peer.height)
			draw_line(contact-Vector2(17,0),contact+Vector2(17,0),Color(a.tint,0.7),4,true)
			if game.level in [5,10]:
				var t := fmod(peer.clock,1.1)/1.1
				draw_arc(peer.position-Vector2(0,42),34+54*t,0,TAU,48,Color(peer.tint,0.65*(1-t)),3,true)
		if game.can_hook(i):
			var end: Vector2 = peer.position-Vector2(0,42)
			var start: Vector2 = a.position-Vector2(0,42)
			for k in 3:
				var t := fmod(a.clock*0.62+k/3.0,1.0)
				glint(start.lerp(end,t),Color(peer.tint,sin(t*PI)*0.76),2.8)
		if a.arm!=Vector2.ZERO and game.helper<0 and game.holder<0 and not game.album.hugging:
			draw_arc(a.position+a.arm,13+6*pulse,0,TAU,28,Color(a.tint,0.46),2,true)
	if game.level==3 and p.position.x>1060 and b.position.x<1060 and game.helper<0:
		var edge := Vector2(1060,590)
		draw_arc(edge,14+4*pulse,PI,PI*1.5,14,Color(game.PINK,0.8),4,true)
		if p.position.x<1140 and not p.crouched:
			glint(edge+Vector2(-11,20+5*pulse),game.BLUE,4)
	if game.level==4 and p.velocity.y<0 and p.position.x>850 and p.position.x<1070:
		var apex := clampf(1.0-absf(p.velocity.y)/550.0,0,1)
		draw_line(p.position+Vector2(-64,-84),p.position+Vector2(64,-84),Color(game.PINK,apex*0.65),5,true)
	if game.level==6 and game.holder>=0:
		var lower = game.actors[1-game.holder]
		if lower.remaining<=0:
			var outline := StyleBoxFlat.new()
			outline.draw_center = false
			outline.border_color = Color(lower.tint,0.2+0.35*pulse)
			outline.set_border_width_all(3)
			outline.set_corner_radius_all(21)
			draw_style_box(outline,Rect2(lower.position-Vector2(65,84),Vector2(130,84)))
		var mid: Vector2 = (b.position+p.position)*0.5-Vector2(0,37)
		draw_arc(mid,21,0,TAU,40,Color("dbcbd5"),3,true)
		draw_arc(mid,21,-PI/2,-PI/2+TAU*clampf(game.linked_time/0.4,0,1),40,game.PINK,4,true)
	if game.level in [11,12]:
		var origin: Vector2 = game.camera.position+Vector2(-867,-443)
		for i in 2:
			var active: bool = game.journey.view==i
			var c: Color = game.actors[i].tint
			var at := origin+Vector2(i*34,0)
			draw_circle(at,12,c,active,-1 if active else 3,true)
		if game.journey.blocked>0:
			var safe := Vector2(1040,697)
			draw_line(safe-Vector2(118,0),safe+Vector2(118,0),Color("e4b775",0.45+0.5*pulse),6,true)

func _draw():
	if game.data.is_empty() or game.actors.is_empty():
		return
	if foreground:
		draw_foreground()
		return
	for p in game.data.land:
		draw_rect(Rect2(p[0],p[2],p[1]-p[0],p[3] if p.size()>3 else 900),Color("444854"))
	if game.level==7 and game.goal_ready:
		draw_rect(Rect2(1032,455,268,26),Color("aa7899"))
	if game.data.has("goals"):
		for i in 2:
			heart(game.data.goals[i],Color("b1aaba") if game.level==7 and i==0 and not game.goal_ready else game.actors[i].tint)
	elif game.data.has("goal"):
		heart(game.data.goal,Color("e6657f") if game.goal_ready else Color("b1aaba"))
		if not game.goal_ready and game.level==6:
			var g: Vector2 = game.data.goal
			draw_line(g-Vector2(110,7),g+Vector2(-110+220*clampf(game.linked_time/0.4,0,1),-7),game.PINK,7)
	if game.level==4:
		for i in game.data.springs.size():
			var pad = game.data.springs[i]
			var c: Color = game.actors[pad[2]].tint
			var half: float = game.SPRING_HALF_WIDTH
			var remaining: float = game.spring_timers[i]
			var elapsed: float = game.spring_cooldown-remaining
			var ready := 1.0-smoothstep(0.0,0.45,remaining)
			var kick := 1.0-smoothstep(0.0,0.18,elapsed)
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
		var stretch := clampf((start.distance_to(end)/maxf(game.rope_length,1)-1)/0.20,0,1)
		var control := (start+end)*0.5+Vector2.DOWN*(18*(1-stretch)+slack*0.68)
		var curve := PackedVector2Array()
		for j in 21:
			var t := j/20.0
			curve.append(start.lerp(control,t).lerp(control.lerp(end,t),t))
		draw_polyline(curve,Color("60647c").lerp(Color("d36386"),stretch),6-2*stretch,true)
	for i in 2:
		var a = game.actors[i]
		if game.lan.active() and i==int(game.lan.is_host()) and not game.can_hook(i) and game.swinger!=i:
			draw_string(game.ui.font,a.position-Vector2(56,112),"我",HORIZONTAL_ALIGNMENT_CENTER,112,24,a.tint.darkened(0.21))
		if a.wave_age<0.32:
			var progress: float = a.wave_age/0.32
			draw_arc(a.position-Vector2(0,a.height/2),game.wave_radius*sqrt(progress),0,TAU,80,Color(a.tint,1-progress),8,true)

func draw_foreground():
	if game.mode==game.Mode.PLAY:
		cues()
		if Input.is_key_pressed(KEY_H):
			game.draw_controls(self)

	if game.level==10 and not game.goal_ready:
		for i in 2:
			var pos: Vector2 = game.actors[i].position+Vector2(0,21)
			draw_line(pos-Vector2(38,0),pos+Vector2(38,0),Color("55506a"),6,true)
			draw_line(pos-Vector2(38,0),pos+Vector2(-38+76*game.journey.lamp[i]/260.0,0),Color("ffcd71"),6,true)
	if game.album.hugging:
		heart_mark((game.actors[0].position+game.actors[1].position)/2-Vector2(0,100),game.PINK)
	if game.mode==game.Mode.FADE:
		if game.destination>game.level and game.fade>=game.reveal_duration():
			draw_memory(game.level,game.album.stats)
			return

func heart(g: Vector2,color: Color):
	draw_rect(Rect2(g.x-110,g.y-7,220,7),color)
	var points := PackedVector2Array()
	for i in 64:
		var t := i*TAU/64
		points.append(g+Vector2(0,-132)+Vector2(16*pow(sin(t),3),-13*cos(t)+5*cos(2*t)+2*cos(3*t)+cos(4*t))*1.8)
	draw_colored_polygon(points,color)

func heart_mark(center: Vector2,c: Color):
	draw_circle(center+Vector2(-7,-4),9,c)
	draw_circle(center+Vector2(7,-4),9,c)
	draw_colored_polygon(PackedVector2Array([center+Vector2(-15,0),center+Vector2(15,0),center+Vector2(0,16)]),c)

func draw_memory(n: int,stats: Dictionary):
	var box := StyleBoxFlat.new()
	box.bg_color = Color("fffcf7")
	box.set_corner_radius_all(36)
	box.shadow_size = 20
	box.shadow_color = Color(0.1,0.1,0.25,0.12)
	var center: Vector2 = game.camera.position
	draw_rect(Rect2(center-Vector2(1400,900),Vector2(2800,1800)),Color(0.12,0.13,0.22,0.53))
	draw_style_box(box,Rect2(center-Vector2(460,286),Vector2(920,572)))
	for side in [-1,1]:
		draw_arc(center+Vector2(side*26,-158),37,0,TAU,60,game.BLUE if side<0 else game.PINK,6,true)
	heart_mark(center-Vector2(0,158),Color("e87286"))
	for j in 12:
		var pos := center+Vector2((j-5.5)*26,226)
		draw_circle(pos,6 if j==n-1 else 4,Color("d75779") if j==n-1 else Color("dcd7d6"))
	draw_string(game.ui.font,center+Vector2(-450,-18),"%02d   /   %s" % [n,LESSONS[n-1]],HORIZONTAL_ALIGNMENT_CENTER,900,50,Color("414557"))
	draw_string(game.ui.font,center+Vector2(-450,102),game.album.highlight(n,stats),HORIZONTAL_ALIGNMENT_CENTER,900,31,Color("91506a"))
