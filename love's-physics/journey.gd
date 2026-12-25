extends Node2D
# Only the host advances puzzle state. Clients render a copy of the same flags.
@onready var g = get_parent()
var decks := []
var solid := false
var warning := 0.0
var view := 0
var switches := 0
var revision := 0
var cooldown := 0.0
var blocked := 0.0
var lamp := [260.0,260.0]
var gift := [0.0,0.0]
var expires := [0.0,0.0]
var together := 0.0
var night: ColorRect
var distance := 0.0
const MERGE_DISTANCE := 160.0
const LIGHT_RANGE := 540.0
var closeness := 0.0
var fusion := 0.0
var particle_clock := 0.0
var changes := {}
var radii := Vector2(260,260)
var glow := 0.0

func reset():
	decks.clear()
	solid = false
	warning = 0
	view = 0
	switches = 0
	revision = 0
	cooldown = 0
	blocked = 0
	together = 0
	particle_clock = 0
	changes.clear()
	radii = Vector2(260,260)
	glow = 0
	lamp = [260.0,260.0]
	gift = [0.0,0.0]
	expires = [0.0,0.0]
	distance = g.actors[0].position.distance_to(g.actors[1].position)
	night = null
	if g.level in [8,12]:
		add_deck(Rect2(600,700,660,28),-1)
	if g.level==10:
		for j in 3: add_deck(Rect2(650+j*135,745-j*105,142,22),2)
	if g.level==11:
		add_deck(Rect2(480,700,440,26),1)
		add_deck(Rect2(1160,700,410,26),0)
	if g.level in [9,10,12]:
		night = ColorRect.new()
		night.mouse_filter = Control.MOUSE_FILTER_IGNORE
		night.position = Vector2(-1200,-600)
		night.size = Vector2(4400,2400)
		night.material = ShaderMaterial.new()
		night.material.shader = preload("res://night.gdshader")
		g.world.add_child(night)
	refresh()

func add_deck(rect: Rect2,kind: int):
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = rect.size
	shape.one_way_collision = true
	body.position = rect.get_center()
	body.add_child(shape)
	g.world.add_child(body)
	decks.append([rect,kind,body])

func active(kind: int) -> bool:
	if kind==-1: return solid
	if kind==2: return switches!=0
	return view==kind

func on_deck(a,deck: Array) -> bool:
	var r: Rect2 = deck[0]
	return absf(a.position.y-r.position.y)<1 and a.position.x>r.position.x-31 and a.position.x<r.end.x+31

func change_view(expected: int):
	if g.level not in [11,12] or g.mode!=g.Mode.PLAY or revision!=expected or cooldown>0: return
	for deck in decks:
		if deck[1]==view:
			for a in g.actors:
				if on_deck(a,deck) and (a.position.x>deck[0].position.x+31 and a.position.x<deck[0].end.x-31):
					blocked = 1.4
					return
	view = 1-view
	revision += 1
	cooldown = 0.4
	refresh()

func emit_wave(i: int,hit: bool):
	if g.level!=10: return
	var spent := minf(55,lamp[i]-95)
	lamp[i] -= spent
	if hit and spent>0:
		if gift[1-i]<110: g.album.count_event("light")
		gift[1-i] = minf(110,gift[1-i]+spent)
		expires[1-i] = 4.0

func station(i: int) -> Vector2:
	if g.level==10: return Vector2(1320,450)
	if g.level==12: return Vector2(1410,700)
	return Vector2(1020 if i==0 else 345,700)

func at_switch(i: int) -> bool:
	if g.level==10:
		if i!=0: return false
	elif g.level in [11,12]:
		if view!=i or (g.level==12 and i==0): return false
	else: return false
	return not (switches & (1<<i)) and g.actors[i].position.distance_to(station(i))<90

func tick(dt: float):
	var a = g.actors[0]
	var b = g.actors[1]
	distance = a.position.distance_to(b.position)
	cooldown = maxf(0,cooldown-dt)
	blocked = maxf(0,blocked-dt)
	if g.level in [8,12]:
		if not solid:
			solid = distance>=300 and distance<=520
		elif distance<280 or distance>540:
			warning += dt
			if warning>=0.35-0.00001:
				solid = false
				warning = 0
		else: warning = 0
		if solid and distance>=300 and distance<=520 and (on_deck(a,decks[0]) or on_deck(b,decks[0])):
			g.album.streak += dt
			g.album.stats.rhythm = maxf(g.album.stats.rhythm,g.album.streak)
		else: g.album.streak = 0
	if night and distance<=MERGE_DISTANCE:
		g.album.count_event("shared_time",dt)
	together = together+dt if distance<=160 else 0.0
	for i in 2:
		if at_switch(i) and g.actors[i].using(g.Player.DOWN) and g.actors[i].is_on_floor():
			switches |= 1<<i
			g.album.count_event("lever")
		if g.level==10:
			expires[i] = maxf(0,expires[i]-dt)
			if expires[i]<=0: gift[i] = 0.0
			if together>=1 or g.actors[i].position.distance_to(Vector2(285,850))<95:
				lamp[i] = minf(260,lamp[i]+55*dt)
	match g.level:
		8: g.goal_ready = true
		9: g.goal_ready = true
		10: g.goal_ready = switches==1
		11: g.goal_ready = switches==3
		12: g.goal_ready = switches==2
	refresh()

func _physics_process(dt: float):
	if g.mode!=g.Mode.PLAY or g.level<7 or g.lan.loading: return
	particle_clock += dt
	if g.level==7 and g.goal_ready and not changes.has(7):
		changes[7] = [true,particle_clock]
	queue_redraw()
	if night:
		# Use displayed positions on both machines, including interpolated guest poses.
		update_light(dt)

func update_light(dt: float):
	var mat: ShaderMaterial = night.material
	var blue: Vector2 = g.actors[0].position-Vector2(0,42)
	var pink: Vector2 = g.actors[1].position-Vector2(0,42)
	var d := blue.distance_to(pink)
	closeness = 1.0-smoothstep(MERGE_DISTANCE,LIGHT_RANGE,d)
	fusion = 1.0-smoothstep(MERGE_DISTANCE,360.0,d)
	var mid := (blue+pink)*0.5
	var blend := 1.0-exp(-14.0*dt)
	radii = radii.lerp(Vector2(lamp[0]+gift[0],lamp[1]+gift[1]),blend)
	var shared := Vector2.ONE*(radii.x+radii.y)*0.5
	mat.set_shader_parameter("blue",blue.lerp(mid,fusion))
	mat.set_shader_parameter("pink",pink.lerp(mid,fusion))
	mat.set_shader_parameter("radii",radii.lerp(shared,fusion)*(1.0+closeness*0.86))
	mat.set_shader_parameter("warmth",closeness)
	glow = lerpf(glow,0.76 if g.level==10 and switches!=0 else 0.0,blend)
	mat.set_shader_parameter("daylight",glow)

func refresh():
	for d in decks:
		d[2].collision_layer = 1 if active(d[1]) else 0
		var id: int = d[2].get_instance_id()
		var visible_now := active(d[1])
		if not changes.has(id) or changes[id][0]!=visible_now:
			changes[id] = [visible_now,particle_clock]
	if night and particle_clock==0: update_light(0.0)
	queue_redraw()

func packet() -> Array:
	return [solid,warning,view,switches,revision,lamp,gift,distance,blocked]

func receive(x: Array):
	solid=x[0]
	warning=x[1]
	view=x[2]
	switches=x[3]
	revision=x[4]
	lamp=x[5]
	gift=x[6]
	distance=x[7]
	blocked=x[8]
	refresh()

# Closed-form particle paths avoid allocating nodes or sending particles over LAN.
func motes(r: Rect2,ink: Color,id: int,unstable: bool):
	if not changes.has(id): return
	var live: bool = changes[id][0]
	var age: float = particle_clock-changes[id][1]
	if not live and (age>0.48 or changes[id][1]==0): return
	var count := maxi(8,int(r.size.x/13))
	for j in count:
		var seed := j*2.39996+r.position.x*0.17
		var x := (j+0.5+0.35*sin(seed))/count
		var t := fposmod(particle_clock*(0.45+0.18*cos(seed))+j*0.618,1.0)
		var offset := Vector2(5*sin(seed+t*4),-6-t*(28+15*sin(seed)))
		var alpha := sin(PI*t)*0.68
		if not live or unstable:
			t = age/0.48 if not live else fposmod(3*particle_clock+j*0.618,1.0)
			offset = Vector2(19*sin(seed)*t,8+t*t*(39+21*cos(seed)))
			alpha = 0.86*(1-t)
		elif age<0.38:
			offset.y -= 50*pow(1-age/0.38,2)
		var pos := r.position+Vector2(x*r.size.x,0)+offset
		var size := 1.4+1.3*(1+cos(seed))
		draw_circle(pos,size*2.2,Color(ink,alpha*0.16),true,-1,true)
		draw_circle(pos,size,Color(ink,alpha),true,-1,true)

func _draw():
	if g.mode not in [g.Mode.PLAY,g.Mode.PAUSE,g.Mode.FADE] or g.level<7: return
	if g.level==7:
		if g.goal_ready: motes(Rect2(1032,455,268,26),Color("c984ae"),7,false)
		return
	for d in decks:
		var r: Rect2 = d[0]
		var kind: int = d[1]
		var c: Color = [g.BLUE,g.PINK,Color("e6ac54")][kind] if kind>=0 else Color("689a91")
		if warning>0: c = c.lerp(Color("ef7654"),0.85)
		motes(r,c,d[2].get_instance_id(),warning>0)
		if active(kind):
			draw_rect(r,c)
			for j in range(12,int(r.size.x)-4,27):
				draw_circle(r.position+Vector2(j,10),3,Color(1,1,1,0.6))
		elif kind==-1:
			draw_dashed_line(r.position,Vector2(r.end.x,r.position.y),Color("9caeb7"),3,10)
	if g.level==8:
		var spread := clampf((distance-180)*0.13,5,58)
		for sign_x in [-1,1]:
			draw_arc(Vector2(930+sign_x*spread,610),26,0,TAU,56,Color("558fcc") if sign_x<0 else Color("e65e85"),5,true)
	if g.level==10:
		draw_circle(Vector2(285,790),22,Color("ffcf70"))
		draw_line(Vector2(285,810),Vector2(285,850),Color("bc8740"),6)
	if g.level in [10,11,12]:
		var i := 0 if g.level==10 else view
		if g.level!=12 or i==1:
			var pos := station(i)-Vector2(0,10)
			var ink: Color = g.BLUE if i==0 else g.PINK
			var end := pos+Vector2(19 if switches&(1<<i) else -19,-52)
			draw_line(pos,end,ink,9,true)
			draw_circle(end,13,ink)
			draw_rect(Rect2(pos-Vector2(28,6),Vector2(56,16)),ink)
			if not (switches&(1<<i)):
				var pulse := 0.5+0.5*sin(particle_clock*4)
				draw_arc(end,18+pulse*6,0,TAU,32,Color(ink,0.38+0.28*pulse),2,true)
