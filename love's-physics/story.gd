extends Node2D
# One travelling conversation. The host chooses the beat, each device draws its own keys.
@onready var g = get_parent()
const CHAT := [
	[[1,"灯塔怎么灭了？我爸的船还在海上。"],[0,"潮快涨了。咱们得赶到塔顶。"]],
	[[0,"你认得他那条船吗？"],[1,"红帆，歪烟囱。隔着雾我也认得。"]],
	[[1,"以前他一进港，我就在这儿等。"],[0,"他在船上看得见你吗？"]],
	[[0,"风把旧栈桥吹断了。"],[1,"难怪他每回都绕这么远。"]],
	[[1,"你怎么知道塔顶还有盏手摇灯？"],[0,"小时候，我拧坏过它。"]],
	[[0,"下面的水涨到第三级了。"],[1,"我小时候，站那儿刚好够着他的手。"]],
	[[1,"雾里那一点红……"],[0,"看见了。还在礁石外头打转。"]],
	[[0,"你爸的船，晚上怎么认路？"],[1,"他等岸上闪两下短的，再闪一下长的。"]],
	[[1,"我有点看不清你了。"],[0,"在呢。你听，左边那串脚步声。"]],
	[[0,"这盏灯只能照到山腰。"],[1,"够了。塔顶那盏才是给他的。"]],
	[[1,"你说拧坏的那盏，后来呢？"],[0,"你爸修好了。还偷偷教了我那串灯号。"]],
	[[0,"两只灯柄。原来他一个人够不着。"],[1,"以前另一只，一直是我妈在摇。"]]
]
const REPLY := [
	[1,"我知道一条近路！"],[1,"那根歪烟囱！我看见了。"],
	[1,"看得见。他总把帽子举得老高。"],[0,"呼……差点连鞋都丢了。"],
	[1,"你？难怪他藏了好久的扳手。"],[1,"嗯。就是这样牵着的。"],
	[1,"天黑了。他还在等我们。"],[0,"两短，一长。我记住了。"],
	[1,"听到了。你走路一深一浅的。"],[1,"窗户亮了！塔就在上面。"],
	[1,"怪不得。他说那天多了个小徒弟。"],[1,"爸，我们到啦。"]
]
const ENDING := [[0,"两短……一长。"],[1,"看那边，红帆！"],[1,"他回了。两短，一长。"]]
var last := 0
var retry := false
var beat := -1
var age := 0.0
var elapsed := 0.0
var answered := false
var pending := false
var spoken := false
var used := {}
var help_boxes: Array[Rect2] = []

func reset(n: int):
	retry = last==n
	last = n
	age = 0
	elapsed = 0
	beat = -1
	answered = false
	pending = false
	spoken = false
	used.clear()
	queue_redraw()

func event() -> bool:
	var b = g.actors[0]
	var p = g.actors[1]
	match g.level:
		1: return absf(p.position.x-b.position.x)<490
		2: return p.position.x>1060
		3: return g.helper>=0 or (p.position.x>1060 and b.position.x>1060)
		4: return g.helper>=0
		5: return b.position.x>1060
		6: return g.holder>=0
		7: return g.goal_ready
		8: return minf(p.position.x,b.position.x)>1230
		9: return g.journey.distance<=160
		10: return g.goal_ready
		11: return g.goal_ready
		12: return g.goal_ready
	return false

func advance(dt: float):
	elapsed += dt
	age += dt
	if not answered and event(): pending = true
	if beat>=0 and age<2.65: return
	beat = -1
	if not retry and not spoken and elapsed>=0.5:
		spoken = true
		say(0)
	elif not retry and spoken and not used.has("second"):
		used.second = true
		say(1)
	elif pending and not answered and (not retry or g.level in [6,7,9,10,12]):
		answered = true
		say(2)

func say(index: int):
	beat = index
	age = 0

func _draw():
	if g.actors.is_empty() or g.mode not in [g.Mode.PLAY,g.Mode.FADE]: return
	help_boxes.clear()
	if g.mode==g.Mode.FADE:
		if g.destination<=g.level or g.fade>=g.reveal_duration(): return
		if g.level==12:
			harbour(g.fade)
			var turn := mini(2,int(g.fade/2.35))
			chat(ENDING[turn],fmod(g.fade,2.35),2.35)
		else:
			var line = REPLY[g.level-1] if used.has("second") else CHAT[g.level-1][1]
			if not answered or beat==2: chat(line,g.fade,2.1)
		return
	if Input.is_key_pressed(KEY_H): return
	if beat>=0:
		var line = REPLY[g.level-1] if beat==2 else CHAT[g.level-1][beat]
		chat(line,age,2.65)
	if g.actors[0].clock>0.48: invitations()

func chat(line: Array,t: float,duration: float):
	var alpha := smoothstep(0,0.16,t)*(1-smoothstep(duration-0.35,duration,t))
	var who: int = line[0]
	var actor = g.actors[who]
	var other = g.actors[1-who]
	var ink: Color = actor.tint.darkened(0.32)
	var w: float = g.ui.font.get_string_size(line[1],HORIZONTAL_ALIGNMENT_LEFT,-1,29).x+52
	var center: Vector2 = g.camera.position
	var x := clampf(actor.position.x,center.x-932+w/2,center.x+932-w/2)
	var y: float = actor.position.y-226+6*(1-alpha)
	if absf(other.position.x-x)<w/2+42 and other.position.y<actor.position.y:
		y = minf(y,other.position.y-220)
	y = maxf(36,y)
	var r := Rect2(x-w/2,y,w,64)
	help_boxes.append(r.grow(16))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1,1,1,0.97*alpha)
	style.shadow_size = 8
	style.shadow_color = Color(0.15,0.16,0.27,0.10*alpha)
	style.set_corner_radius_all(23)
	draw_style_box(style,r)
	var tip := Vector2(clampf(actor.position.x,r.position.x+26,r.end.x-26),r.end.y)
	draw_circle(tip+Vector2(0,6),6,Color(actor.tint,alpha),true,-1,true)
	draw_string(g.ui.font,r.position+Vector2(0,42),line[1],HORIZONTAL_ALIGNMENT_CENTER,w,29,Color(ink,alpha))

# The leader ends on the relevant hand, ledge or mechanism. Never trace a solution route.
func key_at(i: int,point: Vector2,key: String,side := 1):
	if i>=0 and g.lan.active() and i!=int(g.lan.is_host()): return
	var text: String = g.lan.key_label(i,key)
	var tint: Color = g.actors[i].tint if i>=0 else Color("8368ad")
	var w: float = maxf(48,g.ui.font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x+26)
	var r: Rect2
	var found := false
	for off in [Vector2(side*100,-69),Vector2(-side*100,-69),Vector2(side*126,45),Vector2(-side*126,45),Vector2(side*170,-14)]:
		r = Rect2(point+off-Vector2(w/2,21),Vector2(w,42))
		if absf(r.get_center().x-g.camera.position.x)>938-w/2 or r.position.y<18 or r.end.y>1050: continue
		var clash := false
		for rect in help_boxes:
			if rect.intersects(r): clash = true
		for actor in g.actors:
			if Rect2(actor.position-Vector2(60,105),Vector2(120,112)).intersects(r): clash = true
		if not clash:
			found = true
			break
	if not found: return
	help_boxes.append(r.grow(10))
	var opacity := 0.78+0.12*sin(g.actors[0].clock*3)
	var tip := r.get_center()
	var elbow := Vector2(point.x+signf(tip.x-point.x)*minf(54,absf(point.y-tip.y)),tip.y)
	draw_polyline(PackedVector2Array([point,elbow,tip]),Color(tint,opacity),2.5,true)
	draw_circle(point,4,tint,true,-1,true)
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(12)
	style.set_border_width_all(2)
	style.bg_color = Color(1,1,1,0.96)
	style.border_color = Color(tint,opacity)
	draw_style_box(style,r)
	draw_string(g.ui.font,r.position+Vector2(0,30),text,HORIZONTAL_ALIGNMENT_CENTER,w,25,tint.darkened(0.26))

func invitations():
	var b = g.actors[0]
	var p = g.actors[1]
	var x: float = b.position.x
	var y: float = p.position.x
	var j = g.journey
	if g.helper>=0 or g.album.hugging: return
	match g.level:
		1:
			if x<340: key_at(0,b.position-Vector2(26,36),"→",-1)
			elif x<790 and b.is_on_floor(): key_at(0,Vector2(790,585),"↑",-1)
			if y>1580: key_at(1,p.position+Vector2(26,-36),"A")
			elif y>1130 and p.is_on_floor(): key_at(1,Vector2(1130,585),"W")
		2,3:
			if p.supported: key_at(1,p.position-Vector2(0,70),"W")
			elif y<1060 and p.is_on_floor() and absf(y-x)<415: key_at(1,b.position-Vector2(0,84),"W",-1)
			elif g.level==3 and x<1060 and y>1060:
				if not p.crouched: key_at(1,Vector2(1060,590),"S")
				elif p.arm!=Vector2.ZERO: key_at(0,b.position-Vector2(0,78),"↑",-1)
		4:
			if x<610 and p.position.y>395 and not b.crouched: key_at(0,Vector2(610,395),"↓",-1)
			elif p.remaining>0 and x<610: key_at(1,p.position-Vector2(0,44),"F")
			elif p.remaining<=0 and y>840 and y<1080 and p.velocity.y<0: key_at(1,p.position-Vector2(0,84),"F")
			elif p.remaining>0 and x>610: key_at(0,p.position-Vector2(0,84),"↑",-1)
		5,10:
			if b.supported: key_at(1,p.position-Vector2(32,38),"Q",-1)
			elif x<1060 and b.is_on_floor(): key_at(0,p.position-Vector2(0,84),"↑",-1)
		6:
			if g.goal_ready:
				for i in 2:
					var a = g.actors[i]
					if a.remaining>0: key_at(i,a.position-Vector2(0,42),"/" if i==0 else "F",1 if i==0 else -1)
			elif g.holder>=0:
				var lower: int = 1-g.holder
				if g.actors[lower].remaining<=0: key_at(lower,g.actors[lower].position-Vector2(50,42),"/" if lower==0 else "F",-1)
			elif b.remaining<=0: key_at(0,Vector2(916,435),"/")
			elif b.arm==Vector2.ZERO: key_at(0,b.position,"↓")
			elif p.is_on_floor(): key_at(1,b.position+b.arm,"W",-1)
		7:
			if g.goal_ready:
				if b.remaining>0: key_at(0,b.position-Vector2(0,42),"/")
			elif b.remaining<=0: key_at(0,b.position-Vector2(0,42),"/")
			elif g.swinger==1:
				if p.velocity.y<0: key_at(1,p.position-Vector2(0,42),"E")
				else: key_at(1,p.position-Vector2(0,42),"D")
			elif g.can_hook(1): key_at(1,(b.position+p.position)/2-Vector2(0,42),"E")
			else: key_at(1,Vector2(680,650),"D",-1)
		11,12:
			if not g.goal_ready and j.blocked<=0 and (g.level==11 or minf(x,y)>1230):
				if (j.view==0 and not (j.switches&2)) or (g.level==11 and j.view==1 and j.switches&2 and minf(x,y)>920):
					key_at(-1,g.camera.position+Vector2(-833,-443),"Tab")
	if g.level in [10,11,12]:
		for i in 2:
			if j.at_switch(i): key_at(i,j.station(i)-Vector2(19,62),"↓" if i==0 else "S")

func flash(t: float) -> float:
	var glow := 0.0
	for span in [Vector2(0,0.38),Vector2(0.66,1.04),Vector2(1.35,2.45)]:
		glow += smoothstep(span.x,span.x+0.06,t)*(1-smoothstep(span.y-0.08,span.y,t))
	return glow

func harbour(t: float):
	# A real answer across the water: the red sail flashes back in the same rhythm.
	var sky := Color("17243e")
	var sea := Color("253a54")
	var gold := Color("ffda8d")
	var lit := flash(t-0.12)
	var answer := flash(t-3.68)
	var shore := Vector2(1660,406)
	var sail := Vector2(375+385*smoothstep(2.6,7,t),505+5*sin(t*3))
	draw_rect(Rect2(0,0,1920,1080),sky)
	for k in 66:
		draw_circle(Vector2(42+fmod(k*253.68,1836),60+fmod(k*k*31.6,375)),1+k%3,Color(1,0.93,0.74,0.38),true,-1,true)
	draw_rect(Rect2(0,568,1920,512),sea)
	for k in 58:
		var pos := Vector2(fmod(k*439.5,1920)+8*sin(t+k),580+fmod(k*137.4,474))
		draw_line(pos,pos+Vector2(35+k%63,0),Color(0.61,0.82,1,0.16),3,true)
	draw_colored_polygon(PackedVector2Array([Vector2(1300,1080),Vector2(1490,700),Vector2(1920,700),Vector2(1920,1080)]),Color("3a4559"))
	draw_colored_polygon(PackedVector2Array([shore+Vector2(-70,294),shore+Vector2(-39,35),shore+Vector2(39,35),shore+Vector2(70,294)]),Color("eee2d0"))
	draw_rect(Rect2(shore-Vector2(46,30),Vector2(92,67)),Color("ad635c"))
	draw_colored_polygon(PackedVector2Array([shore+Vector2(-60,-30),shore+Vector2(0,-74),shore+Vector2(60,-30)]),Color("df8068"))
	draw_colored_polygon(PackedVector2Array([shore,Vector2(0,257),Vector2(0,663)]),Color(gold,0.06+0.31*lit))
	draw_colored_polygon(PackedVector2Array([sail+Vector2(-88,35),sail+Vector2(104,35),sail+Vector2(68,76),sail+Vector2(-58,76)]),Color("c4aa86"))
	draw_line(sail+Vector2(0,34),sail-Vector2(0,102),Color("f6e9cf"),5,true)
	draw_line(sail+Vector2(46,33),sail+Vector2(60,-9),Color("a59da3"),16,true)
	draw_colored_polygon(PackedVector2Array([sail-Vector2(7,93),sail-Vector2(7,-22),sail+Vector2(-76,22)]),Color("ec675f"))
	for i in 2:
		var at := shore if i==0 else sail+Vector2(29,15)
		var f := lit if i==0 else answer
		for k in 7: draw_circle(at,20+k*14,Color(gold,f*0.052),true,-1,true)
		draw_circle(at,12+10*f,Color(gold,0.14+f*0.86),true,-1,true)
