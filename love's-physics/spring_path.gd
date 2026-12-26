extends RefCounted

const Maps = preload("res://map_format.gd")
const Player = preload("res://player.gd")
const HALF := Vector2(Player.HALF,Player.HEIGHT*0.5)
var cache := {}
var surfaces := []
var signature := 0
var extent := Vector2.ZERO

func prepare(land: Array,size: Vector2,game):
	var key := hash([land,size,game.gravity,game.air_drag,game.terminal,Engine.physics_ticks_per_second])
	if key==signature and extent==size: return
	signature = key
	extent = size
	cache.clear()
	surfaces.clear()
	for p in land:
		var n: Vector2 = Maps.NORMALS[int(p[5]/90.0)] if p.size()>4 and p[4] else Vector2.ZERO
		# Sweep the character center against surfaces expanded by the standing half-size.
		var r := Maps.collider(p)
		surfaces.append([Rect2(r.position-HALF,r.size+HALF*2),n,p[7] if p.size()>7 else -1])

func contact(start: Vector2,delta: Vector2,team := -1) -> float:
	var hit := 1.0
	for surface in surfaces:
		if team!=-1 and surface[2] not in [-1,team]: continue
		var r: Rect2 = surface[0]
		var n: Vector2 = surface[1]
		if n!=Vector2.ZERO and (delta.dot(n)>=0 or start.dot(n)<Maps.face(r,n)-0.001): continue
		if start.x<=r.position.x and delta.x<=0 or start.x>=r.end.x and delta.x>=0: continue
		if start.y<=r.position.y and delta.y<=0 or start.y>=r.end.y and delta.y>=0: continue
		var enter := 0.0
		var leave := hit
		for axis in 2:
			if is_zero_approx(delta[axis]): continue
			var a := (r.position[axis]-start[axis])/delta[axis]
			var b := (r.end[axis]-start[axis])/delta[axis]
			enter = maxf(enter,minf(a,b))
			leave = minf(leave,maxf(a,b))
		if enter<leave: hit = enter
	return hit

func trace(pos: Vector2,deg: int,v: float,game,team := -1) -> PackedVector2Array:
	var key := Vector4(pos.x,pos.y,deg+team*360,v)
	if cache.has(key): return cache[key]
	var n: Vector2 = Maps.NORMALS[int(deg/90.0)]
	var center := pos+n*HALF
	var offset := center-pos
	var points := PackedVector2Array([pos])
	var dt := 1.0/Engine.physics_ticks_per_second
	var velocity := n*v
	if deg in [0,180]:
		# Straight launch to apex / first obstruction. The line tracks the contact point.
		var travel := minf(pos.y,game.launch_distance(v)) if deg==0 else extent.y-pos.y
		var delta := n*travel
		points.append(pos+delta*contact(center,delta,team))
	else:
		# Same integration order as Player.walk with no directional input.
		for tick in 4096:
			velocity.x = move_toward(velocity.x,0,game.air_drag*dt)
			velocity.y = minf(game.terminal,velocity.y+game.gravity*dt)
			var delta := velocity*dt
			var fraction := contact(center,delta,team)
			center += delta*fraction
			var edge := center.x<=HALF.x or center.x>=extent.x-HALF.x or center.y>=extent.y
			center.x = clampf(center.x,HALF.x,extent.x-HALF.x)
			center.y = minf(center.y,extent.y)
			points.append(center-offset)
			if edge or fraction<1: break
	if cache.size()>512: cache.clear()
	cache[key] = points
	return points

static func draw_path(canvas: CanvasItem,points: PackedVector2Array,color: Color,width: float,dashed: bool):
	if points.size()<2: return
	if not dashed:
		canvas.draw_polyline(points,color,width,true)
		var tangent := (points[-1]-points[-2]).normalized().orthogonal()*12
		canvas.draw_line(points[-1]-tangent,points[-1]+tangent,color,width,true)
		return
	var phase := 0.0
	for i in range(1,points.size()):
		var delta := points[i]-points[i-1]
		var length := delta.length()
		var along := 0.0
		while along<length:
			var span := minf(length-along,12.0-fmod(phase,12.0))
			if phase<12:
				var a := points[i-1]+delta*(along/length)
				canvas.draw_line(a,a+delta*(span/length),color,width,true)
			along += span
			phase = fmod(phase+span,24.0)
