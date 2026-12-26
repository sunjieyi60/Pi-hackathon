extends RefCounted

# A director sends ordinary key edges and held inputs to both Player instances.
# A cut is the only point at which the scenery and spawn positions are replaced.
const P = preload("res://player.gd")
const Maps = preload("res://map_format.gd")
const DURATION := 9.0
const SHOTS := 4
var shot := 0
var elapsed := 0.0
var last := -1.0
var age := 0.0
var menu := false
var impact := false
var reveal := 0.0

func start(g,boot:bool):
	age = 0.0 if boot else 2.0
	menu = not boot
	impact = not boot
	reveal = float(menu)
	cut(g,0)

func cut(g,index:int):
	shot = index
	elapsed = 0
	last = -1
	var spawn: Array
	var land: Array
	var pads: Array
	var pins: Array
	var parts := []
	match shot:
		0:
			spawn = [Vector2(350,918),Vector2(136,918)]
			land = [[0,630,918],[630,1380,708],[1440,2080,824],[2080,3200,732]]
			pads = [[1250,708],[1770,824]]
			pins = [[1650,432]]
		1:
			spawn = [Vector2(200,820),Vector2(1510,820)]
			land = [[0,336,820],[1450,3200,820],[336,1450,1070]]
			pads = [[1830,820]]
			pins = [[580,500],[1260,500]]
		2:
			spawn = [Vector2(1240,924),Vector2(1770,924)]
			land = [[0,600,780],[600,3200,924]]
			pads = [[1440,924],[2130,924]]
			pins = [[325,470]]
		_:
			spawn = [Vector2(142,896),Vector2(1460,896)]
			land = [[0,2200,896],[2200,3200,800]]
			pads = [[1710,896]]
			pins = [[420,450]]
			parts.append({"kind":"object","x":400,"y":820,"w":76,"h":76,
				"parts":[{"kind":"block","x":0,"y":0,"w":76,"h":76,"paint":"9766b3","color":-1}]})
	for p in land:
		parts.append({"kind":"block","x":p[0],"y":p[2],"w":p[1]-p[0],"h":1300-p[2],"paint":"1c2845","color":-1})
	for pad in pads:
		parts.append({"kind":"spring","x":pad[0],"y":pad[1],"power":1250,"color":-1,"paint":"ba592d"})
	for pin in pins:
		parts.append({"kind":"anchor","x":pin[0],"y":pin[1]})
	if g.world: g.world.free()
	g.data = Maps.build(parts,Vector2(3200,1080))
	g.data.spawn = spawn
	g.level = 0
	g.chapter = 0
	g.dying = false
	g.ropes = [{},{}]
	g.helper = -1
	g.holder = -1
	g.swinger = -1
	g.reset_rope()
	g.collapsing.clear()
	g.distance_boards.clear()
	g.spawn_world(spawn)
	g.camera.zoom = Vector2.ONE
	frame(g)

func frame(g):
	var mid: float = (g.actors[0].position.x+g.actors[1].position.x)*0.5
	g.camera.position = Vector2(clampf(mid+200,960,2240) if shot in [0,3] else 960,540)
	g.camera.force_update_scroll()
	g.art.queue_redraw()

func pulse(t:float) -> bool:
	return last<t and elapsed>=t

func run_to(a,x:float) -> int:
	if absf(a.position.x-x)<5: return 0
	return P.RIGHT if a.position.x<x else P.LEFT

func hop(t:float) -> int:
	if pulse(t): return P.JUMP|P.HOLD_JUMP
	return P.HOLD_JUMP if elapsed>t and elapsed<t+0.35 else 0

func direct(g):
	var b = g.actors[0]
	var p = g.actors[1]
	b.keys = 0
	p.keys = 0
	match shot:
		0:
			# Blue braces at the cliff. Pink jumps from Blue's head and offers a hand.
			b.keys = run_to(b,566)
			p.keys = run_to(p,550)|hop(0.67)
			if elapsed>1.52: p.keys = run_to(p,674)|hop(1.55)
			if elapsed>2.35:
				p.keys = P.DOWN if p.position.x<700 else 0
				b.keys = hop(2.75)
			if elapsed>3.65:
				p.keys = run_to(p,2470)|hop(4.24)|hop(7.6)
				b.keys = run_to(b,2320)|hop(5.65)|hop(7.7)
		1:
			for i in 2:
				var a = g.actors[i]
				var move := P.RIGHT if i==0 else P.LEFT
				var t := 0.65+i*0.38
				if elapsed>t: a.keys = move|hop(t)
				if pulse(t+0.36): a.keys |= P.HOOK
				if elapsed>t+0.39:
					a.keys = 0
					if absf(a.velocity.x)<280 and absf(a.position.x-g.data.anchors[i].x)<160:
						a.keys = P.RIGHT if a.velocity.x>0 else P.LEFT
		2:
			b.keys = run_to(b,1430)
			if elapsed>0.6: b.keys = 0
			if pulse(0.9): b.keys |= P.LOCK
			if elapsed>3 and elapsed<4: b.keys |= P.REEL
			if elapsed>1.35: p.keys = P.LEFT|hop(1.36)
			if pulse(1.58): p.keys |= P.HOOK
			if elapsed>1.6:
				p.keys = 0
				if absf(p.position.x-b.position.x)<100: p.keys = P.LEFT if p.velocity.x<0 else P.RIGHT
			if elapsed>6.45:
				if not g.ropes[1].is_empty(): p.keys = P.HOOK
				else: p.keys = run_to(p,1050)
				if b.remaining>0: b.keys = P.LOCK
				else: b.keys = run_to(b,1980)
		3:
			b.keys = run_to(b,350)
			if elapsed>0.65 and elapsed<1.18: b.keys = P.DOWN
			if pulse(0.85): b.keys |= P.HOOK
			if elapsed>=1.18:
				b.keys = run_to(b,650)
				if pulse(1.96): b.keys = P.RIGHT|P.HOLD_JUMP|P.HOOK
			if elapsed>2.8:
				p.keys = run_to(p,1320)
				if g.cargo.held_by(1)==null and elapsed<4.2:
					p.keys = run_to(p,1180)|P.DOWN
					if g.cargo.pickup_candidate(1)!=null: p.keys = P.DOWN|P.HOOK
				elif elapsed<4.2: p.keys = run_to(p,1360)
				elif pulse(4.25): p.keys = P.RIGHT|P.HOLD_JUMP|P.HOOK
			if elapsed>4.45:
				b.keys = run_to(b,1250)
				if pulse(6.0): p.keys = P.JUMP|P.HOLD_JUMP
				if pulse(6.09): b.keys |= P.WAVE
				if elapsed>6.1: p.keys = P.HOLD_JUMP|run_to(p,2520)|hop(7.95)
				if elapsed>6.4: b.keys = run_to(b,2060)

func tick(g,dt:float):
	age += dt
	reveal = move_toward(reveal,float(menu),dt*3.6)
	if not impact and age>=0.59:
		impact = true
		g.soundtrack.emit("meteor")
	if age<1.15: return
	elapsed += dt
	if elapsed>=DURATION: cut(g,(shot+1)%SHOTS)
	direct(g)
	last = elapsed
	g.step_motion(dt,true)
	for a in g.actors: a.animate(dt)
	g.art.wind += dt
	g.cargo.update_feedback(dt)
	g.art.effects.tick(g,dt)
	frame(g)
