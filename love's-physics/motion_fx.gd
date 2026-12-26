extends RefCounted
const Motif = preload("res://title_art.gd")
const GOLD := Color("ffbe35")
const LIGHT := Color("fff6be")
const INK := Color("58364a")
var bits := []
var previous := []
var contact := false
var steps := [0.0,0.0]

func reset():
	bits.clear()
	bits_wave.clear()
	previous.clear()
	steps = [0.0,0.0]
	contact = false

func burst(pos:Vector2,color:Color,count:int,kind:int,direction:=0.0):
	for j in count:
		var v := Vector2((j+0.5)/count*2-1,-1).normalized()*(85+fmod(j*73.5,123))
		if kind==0: v.x -= direction*100
		if kind==1: v.x *= 1.8
		if kind==2: v.y *= 1.4
		if bits.size()>=108: bits.pop_front()
		bits.append({"p":pos,"v":v,"c":color,"kind":kind,"time":0.0,"life":0.28+kind*0.16+(j%3)*0.04})

# Observe final poses once, outside the network replay loop.
func tick(g,dt:float):
	bits_wave.clear()
	for j in range(bits.size()-1,-1,-1):
		var bit: Dictionary = bits[j]
		bit.time += dt
		if bit.time>=bit.life: bits.remove_at(j)
	var current := []
	for i in 2:
		var a = g.actors[i]
		var ground: bool = a.grounded_now() or a.supported
		current.append([a.position,ground,a.jump_age,a.remaining])
		if previous.is_empty(): continue
		var old: Array = previous[i]
		if a.jump_age>=0 and (old[2]<0 or old[2]>a.jump_age):
			burst(old[0],a.tint,8,1)
		elif ground and not old[1]:
			burst(a.position,a.tint,5,1)
		elif ground and a.velocity.x!=0:
			steps[i] += minf(absf(a.position.x-old[0].x),48)
			if steps[i]>=48:
				steps[i] = 0
				burst(a.position-Vector2(18*a.facing,3),a.tint,2,0,a.facing)
		if a.remaining>0 and old[3]<=0: burst(a.position-Vector2(0,50),a.tint,8,2)
		if a.wave_age<0.55:
			var u: float = a.wave_age/0.55
			for k in 12:
				var vec := Vector2.RIGHT.rotated(k*TAU/12+u*0.22)
				var p: Vector2 = a.position-Vector2(0,a.height/2)+vec*g.wave_radius*(sqrt(minf(1,a.wave_age/0.32))*0.92+0.12*u)
				bits_wave.append([p,Color(a.tint,1-u),9+u*12])
	previous = current
	var grip: int = maxi(g.holder,g.helper)
	if grip>=0 and not contact:
		var actor = g.actors[grip]
		burst(actor.position+actor.arm,Color("e38448"),6,2)
	contact = grip>=0

var bits_wave := []
func draw(c):
	for bit in bits:
		var t: float = bit.time
		var u: float = t/bit.life
		var p: Vector2 = bit.p+bit.v*t+Vector2.DOWN*(55 if bit.kind==2 else 400)*t*t
		var color := Color(bit.c,0.84*(1-u))
		match bit.kind:
			0: c.draw_circle(p,5*(1-u),color)
			1: Motif.star(c,p,9*(1-u),color)
			2: Motif.heart(c,p,10*(1-u)+3,color,2.5)
	for w in bits_wave: Motif.heart(c,w[0],w[2],w[1],3)

func crystal(c,p:Vector2,scale_:float,t:float):
	c.draw_set_transform(p,0,Vector2.ONE*scale_)
	for k in 3: c.draw_circle(Vector2.ZERO,35+k*6+3*sin(t*4),Color(GOLD,0.105))
	var points := PackedVector2Array([Vector2(0,-12),Vector2(14,-22),Vector2(28,-10),Vector2(24,5),Vector2(0,27),Vector2(-24,5),Vector2(-28,-10),Vector2(-14,-22),Vector2(0,-12)])
	c.draw_colored_polygon(points,GOLD)
	c.draw_colored_polygon(PackedVector2Array([points[3],points[4],points[5]]),Color("e57624"))
	c.draw_colored_polygon(PackedVector2Array([points[1],points[4],points[7]]),Color("ffea8c"))
	c.draw_polyline(points,INK,4,true)
	c.draw_line(points[2],points[6],Color.WHITE,3,true)
	Motif.star(c,Vector2(-16,-15),10+4*sin(t*6),Color.WHITE)
	c.draw_set_transform(Vector2.ZERO)

func reward(c,p:Vector2,age:float):
	var t := minf(age/0.92,1)
	for i in 2:
		var u := clampf((t-i*0.12)*1.4,0,1)
		c.draw_arc(p,16+130*(1-pow(1-u,3)),0,TAU,64,Color(GOLD if i==0 else Color.WHITE,1-u),8*(1-u)+1,true)
	for i in 24:
		var d := Vector2.RIGHT.rotated(i*TAU/24+t*0.2)
		var q := p+d*(27+(88+i%5*20)*(1-pow(1-t,3)))+Vector2.DOWN*t*t*88
		var size_ := (1-t)*(10+i%5)
		if size_<0.4: continue
		Motif.star(c,q,size_+2,Color("c67722",1-t))
		Motif.star(c,q,size_,Color(LIGHT if i%2 else Color.WHITE,1-t))

func hud(g,c):
	if g.entrance>0:
		var t: float = 2.65-g.entrance
		var a := smoothstep(0.12,0.65,t)*(1-smoothstep(1.75,2.65,t))
		var p := Vector2(360,566+16*(1-smoothstep(0,0.65,t))-13*smoothstep(1.75,2.65,t))
		var raw: float = g.ui.font.get_string_size(g.stage_name,HORIZONTAL_ALIGNMENT_LEFT,-1,70).x
		var size_ := mini(70,floori(70*1100/maxf(1,raw)))
		var width: float = g.ui.font.get_string_size(g.stage_name,HORIZONTAL_ALIGNMENT_LEFT,-1,size_).x*0.5
		c.draw_string_outline(g.ui.font,p,g.stage_name,HORIZONTAL_ALIGNMENT_CENTER,1200,size_,14,Color("232640",a))
		c.draw_string(g.ui.font,p,g.stage_name,HORIZONTAL_ALIGNMENT_CENTER,1200,size_,Color("fff4d8",a))
		for side in [-1,1]:
			var point := p+Vector2(600+side*(width+48+12*a),-26)
			Motif.star(c,point,19,Color("44314a",a))
			Motif.star(c,point,13,Color(GOLD,a))
	if g.counter_time<=0: return
	var a := minf(1,g.counter_time*3)
	var age: float = 2.6-g.counter_time
	var pulse := sin(clampf((age-0.79)*3,0,1)*PI)
	var end := Vector2(57,49)
	c.draw_string_outline(g.ui.font,Vector2(98,61),g.count_text(),HORIZONTAL_ALIGNMENT_LEFT,-1,31,9,Color(INK,a))
	c.draw_string(g.ui.font,Vector2(98,61),g.count_text(),HORIZONTAL_ALIGNMENT_LEFT,-1,31,Color(LIGHT,a))
	if a>0.05: crystal(c,end,0.68*a+0.4*pulse,age)
	for j in g.shine:
		var start: Vector2 = (g.data.gems[j]-g.camera.position)*g.camera.zoom+Vector2(960,540)
		var u := smoothstep(0.18,0.92,g.shine[j])
		if u>=1: continue
		for k in range(7,-1,-1):
			var t := maxf(0,u-0.023*k)
			var p := start.lerp(end,t)-Vector2.DOWN*minf(180,start.y*0.47)*sin(PI*t)
			if k==0: crystal(c,p,1.52-t*0.82,age)
			elif t>0: Motif.star(c,p,14-k,Color(GOLD,1-k/9.0))
