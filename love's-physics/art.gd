extends Node2D
const CarryFeedback = preload("res://carry_feedback.gd")

@onready var game = get_parent()
var paths := preload("res://spring_path.gd").new()
# Trigger point, caption baseline, radius, player (blue=0), verb, action indices.
const LESSONS := {
	1:[
		[Vector2(369,700),Vector2(231,523),197,0,"蹲行",[3,1]],
		[Vector2(1551,700),Vector2(1689,523),197,1,"蹲行",[3,0]],
		[Vector2(741,700),Vector2(687,453),142,0,"跳跃",[2]],
		[Vector2(1179,700),Vector2(1233,453),142,1,"跳跃",[2]]],
	2:[[Vector2(870,772),Vector2(779,492),355,1,"踩头跳",[2,2]]],
	3:[[Vector2(1080,590),Vector2(1208,416),247,1,"拉手",[3]]],
	4:[[Vector2(960,794),Vector2(959,603),325,1,"坚定不移",[4]]],
	5:[[Vector2(840,805),Vector2(743,532),233,1,"奉献",[5]]],
	6:[[Vector2(838,435),Vector2(676,270),204,1,"悬空牵手",[4,3]]],
	7:[[Vector2(650,650),Vector2(488,431),242,1,"钩锁 / 松绳",[6]],
		[Vector2(950,750),Vector2(960,974),320,1,"摆荡",[0,1]],
		[Vector2(960,340),Vector2(1200,295),145,0,"收绳",[6]]]
}
var fades := PackedFloat32Array()

func reset():
	fades.resize(game.data.get("lessons",LESSONS.get(game.level,[])).size())
	fades.fill(0)

func active_lesson(lesson: Array) -> Array:
	if lesson.size()<7 or (lesson[3]!=-1 and lesson[6]!=2): return lesson
	var result := lesson.duplicate()
	if lesson[6]==2:
		result[3] = int(game.actors[1].position.y<game.actors[0].position.y)
	elif lesson[6]==1 and game.swinger>=0:
		result[3] = game.swinger
	else:
		result[3] = int(game.actors[1].position.distance_to(lesson[0])<game.actors[0].position.distance_to(lesson[0]))
	return result

func update_hint(dt: float):
	var lessons: Array = game.data.get("lessons",LESSONS.get(game.level,[]))
	for i in lessons.size():
		var lesson := active_lesson(lessons[i])
		var actor = game.actors[lesson[3]]
		var near: bool = actor.position.distance_to(lesson[0])<lesson[2]
		var rule: int = lesson[6] if lesson.size()>6 else int(lesson[4]=="摆荡")
		if rule==2: near = near and actor.position.y<=lesson[0].y+1 and game.actors[1-lesson[3]].position.y>lesson[0].y+20
		if rule==1: near = near and game.swinger==lesson[3]
		fades[i] = move_toward(fades[i],1.0 if near else 0.0,dt*game.hint_rate)

func binding(lesson: Array) -> String:
	var parts := PackedStringArray()
	for j in lesson[5].size():
		var index: int = lesson[5][j]
		var role: int = lesson[8][j] if lesson.size()>8 and lesson[8].size()>j else 2
		var actor: int = [0,1,lesson[3],1-lesson[3]][role]
		var side: int = 1-actor
		if game.lan.active(): side = int(game.prefs.flags.net_blue)
		var key: String = game.prefs.hook(side) if index==6 else game.prefs.caption(game.prefs.action(side,index))
		parts.append(key)
	return "　".join(parts)

func draw_lessons():
	var lessons: Array = game.data.get("lessons",LESSONS.get(game.level,[]))
	var font: Font = game.ui.font
	for i in lessons.size():
		if fades[i]<=0: continue
		var lesson := active_lesson(lessons[i])
		if lesson.size()>7 and not lesson[7].is_empty():
			draw_multiline_string(font,lesson[1]+Vector2(-350,65),lesson[7],HORIZONTAL_ALIGNMENT_CENTER,700,26,-1,Color("45475b",fades[i]))
		if lesson[5].is_empty():
			var width_text := minf(minf(850,game.data.extent.x-16),font.get_string_size(lesson[4],HORIZONTAL_ALIGNMENT_LEFT,-1,30).x+4)
			var left := clampf(lesson[1].x-width_text/2,8,game.data.extent.x-width_text-8)
			draw_multiline_string(font,Vector2(left,lesson[1].y),lesson[4],HORIZONTAL_ALIGNMENT_CENTER,width_text,30,-1,Color("45475b",fades[i]))
			continue
		var pos: Vector2 = lesson[1]
		var caption := binding(lesson)
		var c := Color("316fc9") if lesson[3]==0 else Color("d54572")
		var width := font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,30).x+32
		var label: String = lesson[4]
		var title_width := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,30).x
		var start := pos-Vector2((title_width+width+16)*0.5,0)
		if game.level==0:
			var bound: float = game.data.extent.x-16
			if title_width+width+16>minf(bound,880):
				var line_width := minf(bound,850)
				var x := clampf(pos.x-line_width/2,8,bound+8-line_width)
				draw_multiline_string(font,Vector2(x,pos.y),label+"  "+caption,HORIZONTAL_ALIGNMENT_CENTER,line_width,30,-1,Color("45475b",fades[i]))
				continue
			start.x = clampf(start.x,8,bound+8-title_width-width-16)
		var key_box := Rect2(start+Vector2(title_width+16,-37),Vector2(width,51))
		var box := StyleBoxFlat.new()
		box.bg_color = Color(c,0.09*fades[i])
		box.set_corner_radius_all(10)
		box.set_border_width_all(2)
		box.border_color = Color(c,0.55*fades[i])
		draw_style_box(box,key_box)
		draw_string(font,start,label,HORIZONTAL_ALIGNMENT_LEFT,-1,30,Color("45475b",fades[i]))
		draw_string(font,key_box.position+Vector2(0,37),caption,HORIZONTAL_ALIGNMENT_CENTER,width,30,Color(c,fades[i]))

func hook_prompt(i: int) -> String:
	var key: String = game.prefs.hook(1-i)
	if game.lan.active(): key = game.prefs.hook(int(game.prefs.flags.net_blue))
	if game.swinger==1-i and game.fixed_anchor==Vector2.ZERO: return "按住 "+key+" 收绳"
	if not game.ropes[i].is_empty(): return key+" 松绳"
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
		if game.prefs.flags.link and game.partner_hook(1-i):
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
	var story: int = int(game.data.get("theme","").trim_prefix("story")) if game.data.get("theme","").begins_with("story") else 0
	var valley: bool = game.data.get("theme","")=="valley"
	if game.data.get("bg","")!="": draw_rect(view,Color(game.data.bg))
	elif game.level==0: Worlds.sky(self,view,game.data.extent,game.data.theme)
	for layer in ["background","decor","spawn"]:
		for t in game.data.get("items",[]):
			if t.kind==layer and view.intersects(game.Maps.bounds(t)):
				Tiles.scenery(self,t,game.Maps.bounds(t),wind)
			elif layer=="spawn" and t.kind.ends_with("_spawn") and t.has("skin"):
				Tiles.stamp(self,t.skin,game.Maps.bounds(t),t.get("flat",0))
	for p in game.data.land:
		var rect := Rect2(p[0],p[2],p[1]-p[0],p[3] if p.size()>3 else 900)
		if not rect.grow(60).intersects(view): continue
		var missing := false
		for tile in game.collapsing:
			if tile.rect==game.Maps.collider(p) and tile.down:
				missing = true
				draw_collapsed_board(rect,p,tile)
		if missing: continue
		if p.size()>12 and p[12]>0:
			var active := false
			for board in game.distance_boards:
				if board.rect==game.Maps.collider(p): active = board.active
			if not active:
				draw_distance_guide(rect,p[12],false,p[14] if p.size()>14 else false)
				continue
		var warning := -1.0
		for tile in game.collapsing:
			if tile.rect==game.Maps.collider(p) and not tile.down and tile.time>=0:
				warning = clampf(1.0-tile.time/tile.delay,0,1)
		if warning>=0:
			var elapsed: float = warning*p[10]
			var shake := Vector2(sin(elapsed*69)*(0.7+2.4*warning),sin(elapsed*91)*warning*1.2)
			draw_set_transform(shake)
		var amount: int = p[9] if p.size()>9 else 0
		var tint: Color = [game.BLUE,game.PINK,Color("444854")][p[7]] if p.size()>7 else Color("444854")
		if p.size()>8 and p[8]!="": tint=Color(p[8])
		if p.size()>4 and p[4] and p.size()>8 and p[6]=="" and (p[7]!=-1 or p[8]!=""):
			draw_rect(game.Maps.collider(p),tint)
		elif p.size()>4 and p[4]:
			Tiles.platform(self,p[6] if p.size()>6 else "",game.Maps.collider(p),p[5],Transform2D.IDENTITY,amount)
		elif p.size()>6 and Tiles.image(p[6]):
			Tiles.fill(self,p[6],rect,view,amount)
		else:
			draw_rect(rect,tint)
		if p.size()>12 and p[12]>0: draw_distance_guide(rect,p[12],true,p[14] if p.size()>14 else false)
		if p.size()>10 and p[10]>0: Tiles.board_pattern(self,"collapse",rect)
		if p.size()>12 and p[12]>0: Tiles.board_pattern(self,"distance",rect)
		if p.size()>5 and p[4]: Tiles.arrows(self,game.Maps.collider(p),game.Maps.NORMALS[int(p[5]/90.0)])
		if warning>=0:
			draw_set_transform(Vector2.ZERO)
			collapse_debris(rect,warning,float(p[10]))
	for t in game.data.get("zones",[]):
		if view.intersects(game.Maps.bounds(t)): game.Zones.draw(self,t,game.ui.font,game.checkpoint,story in range(1,7))
		if t.kind=="checkpoint":
			var foot := Vector2(t.x,t.y)
			var seen := 3 if game.checkpoint==foot else int(game.touches.get(foot,0))
			for i in 2:
				draw_circle(foot+Vector2(16+26*i,-128),8,Color("3c5740"),bool(seen & (1<<i)),-1 if seen & (1<<i) else 3,true)
	if game.data.has("gems"): draw_rewards()
	if game.data.has("goals"):
		for i in 2:
			heart(game.data.goals[i],game.actors[i].tint)
	elif game.data.has("goal"):
		heart(game.data.goal,(Color("996014") if story in range(1,7) else Color("e6657f")) if game.goal_ready else Color("b1aaba"))
		if not game.goal_ready:
			var g: Vector2 = game.data.goal
			draw_line(g-Vector2(110,7),g+Vector2(-110+220*clampf(game.linked_time/game.link_seconds,0,1),-7),game.PINK,7)
	for spike in game.data.get("spikes",[]):
		var color: Color = Color("677182") if spike[2]==-1 else game.actors[spike[2]].tint
		var pos := Vector2(spike[0],spike[1])
		if game.data.get("paints",{}).has(pos): color = Color(game.data.paints[pos])
		if Tiles.image(skin_at(pos)):
			draw_set_transform(pos,deg_to_rad(spike[3]))
			Tiles.stamp(self,skin_at(pos),Rect2(-float(spike[4])/2,-spike[5],spike[4],spike[5]) if spike.size()>4 else Rect2(-36,-36,72,36),game.data.get("strengths",{}).get(pos,0))
			draw_line(Vector2(-float(spike[4])/2 if spike.size()>4 else -36,-2),Vector2(float(spike[4])/2 if spike.size()>4 else 36,-2),color,4)
			draw_set_transform(Vector2.ZERO)
			continue
		if false: team_mark(pos-Vector2(0,72),spike[2])
		draw_colored_polygon(game.Maps.spike_points(spike[0],spike[1],spike[3],spike[4] if spike.size()>4 else 72,spike[5] if spike.size()>5 else 36),color)
	if game.data.has("springs"):
		if game.prefs.flags.springs: paths.prepare(game.data.land,Vector2(game.world_width,game.data.extent.y if game.level==0 else 1080),game)
		for i in game.data.springs.size():
			var pad = game.data.springs[i]
			var c: Color = Color("677182") if pad[2]==-1 else game.actors[pad[2]].tint
			if valley and pad[2]==-1: c = Color("43326a")
			if game.data.get("paints",{}).has(Vector2(pad[0],pad[1])): c = Color(game.data.paints[Vector2(pad[0],pad[1])])
			var half: float = float(pad[6])/2 if pad.size()>6 else game.SPRING_HALF_WIDTH
			var remaining: float = game.spring_timers[i]
			var elapsed: float = game.spring_cooldown-remaining
			var ready := 1.0-smoothstep(0.0,game.spring_cooldown*0.9,remaining)
			var kick := 1.0-smoothstep(0.0,minf(0.18,game.spring_cooldown),elapsed)
			var h: float = (lerpf(8,18,ready)+19*kick)*(float(pad[7])/36 if pad.size()>7 else 1)
			c = c.lerp(Color("b4b5be"),0.65*(1-ready)*(1-kick))
			var deg: int = pad[4] if pad.size()>4 else 0
			var pos := Vector2(pad[0],pad[1])
			if game.prefs.flags.springs:
				draw_set_transform(Vector2.ZERO)
				paths.draw_path(self,paths.trace(pos,deg,game.pad_speed(pad,i),game,pad[2]),Color(c,0.28),3,true)
			draw_set_transform(pos,deg_to_rad(deg))
			if false: team_mark(Vector2(0,-70),pad[2])
			if valley and pad[2]==-1:
				draw_rect(Rect2(-half,-h,half*2,h),Color("fff0a8"))
			if Tiles.image(skin_at(pos)):
				Tiles.stamp(self,skin_at(pos),Rect2(-half,-h*1.6,half*2,h*1.6),game.data.get("strengths",{}).get(pos,0))
				draw_line(Vector2(-half,-2),Vector2(half,-2),c,4)
				continue
			for x in [-18,18]:
				var points := PackedVector2Array()
				for j in 5:
					points.append(Vector2((x+(-6 if j%2 else 6))*half/36,-j*h/4))
				draw_polyline(points,c,3,true)
			draw_line(Vector2(-half,-h),Vector2(half,-h),c,6)
			draw_line(Vector2(-half,-2),Vector2(half,-2),c,4)
		draw_set_transform(Vector2.ZERO)
	if valley and game.data.bg=="": Valley.foreground(self,view)
	outside_map()
	if game.dying:
		for a in game.actors:
			var center: Vector2 = a.position-Vector2(0,42)
			var t := minf(1,game.death_time/0.7)
			for j in 14:
				var offset := Vector2.RIGHT.rotated(j*TAU/14)*(18+150*t)
				draw_arc(center+offset,4+12*t,0,TAU,18,Color(a.tint,1-t),3,true)
		return
	if game.mode==game.Mode.OPENING: return
	CarryFeedback.draw(self,game.cargo,wind,view)
	draw_guides()
	for i in 2:
		if game.ropes[i].is_empty(): continue
		var rope: Dictionary = game.ropes[i]
		var start: Vector2 = (game.actors[1-i].position if rope.pin==Vector2.ZERO else rope.pin)-Vector2(0,42)
		var end: Vector2 = game.actors[i].position-Vector2(0,42)
		var slack := maxf(0,rope.length-start.distance_to(end))
		draw_polyline(PackedVector2Array([start,(start+end)*0.5+Vector2(0,slack*0.55),end]),Color("565e74"),5,true)
	for i in 2:
		var a = game.actors[i]
		if game.lan.active() and i==int(game.lan.is_host()) and not game.can_hook(i) and game.swinger!=i:
			draw_string(game.ui.font,a.position-Vector2(56,112),"我",HORIZONTAL_ALIGNMENT_CENTER,112,24,a.tint.darkened(0.21))
		if a.wave_age<0.32:
			var progress: float = a.wave_age/0.32
			draw_arc(a.position-Vector2(0,a.height/2),game.wave_radius*sqrt(progress),0,TAU,80,Color(a.tint,1-progress),8,true)
		var prompt := hook_prompt(i) if game.level==7 or story>=3 or not game.data.get("anchors",[]).is_empty() else ""
		if not prompt.is_empty() and (game.level!=7 or (fades[0]<0.1 and fades[2]<0.1)):
			var offset := 147 if game.swinger==1-i else 114
			draw_string(game.ui.font,a.position-Vector2(150,offset),prompt,HORIZONTAL_ALIGNMENT_CENTER,300,26,a.tint.darkened(0.21))
	draw_lessons()

func heart(g: Vector2,color: Color):
	if game.Maps.free_placement("goal",game.data.get("floating",0)):
		draw_rect(Rect2(g.x-110,g.y-164,220,164),Color(color,0.16))
		draw_rect(Rect2(g.x-110,g.y-164,220,164),Color(color,0.7),3)
	draw_rect(Rect2(g.x-110,g.y-7,220,7),color)
	if Tiles.image(skin_at(g)):
		Tiles.stamp(self,skin_at(g),Rect2(g-Vector2(32,164),Vector2(64,64)),game.data.get("strengths",{}).get(g,0))
		return
	var points := PackedVector2Array()
	for i in 64:
		var t := i*TAU/64
		points.append(g+Vector2(0,-132)+Vector2(16*pow(sin(t),3),-13*cos(t)+5*cos(2*t)+2*cos(3*t)+cos(4*t))*1.8)
	draw_colored_polygon(points,color)

func team_mark(pos: Vector2,team: int):
	draw_string(game.ui.font,pos-Vector2(30,0),"蓝" if team==0 else "粉",HORIZONTAL_ALIGNMENT_CENTER,60,24,Color("39352e"))

func draw_rewards():
	var gold := Color("c78112")
	var ink := Color("5c4119")
	for pin in game.data.anchors:
		var center: Vector2 = pin-Vector2(0,42)
		if game.prefs.flags.circle:
			draw_arc(center,game.hook_range,0,PI,96,Color(ink,0.12+0.04*sin(wind*4)),3,true)
		for i in 2:
			if game.prefs.flags.link and game.socket(i)==pin and not game.partner_hook(i):
				draw_dashed_line(center,game.actors[i].position-Vector2(0,42),Color(ink,0.36),3,13)
		draw_circle(center,29,ink)
		draw_circle(center,23,Color("ffce63"))
		draw_circle(center,13,ink)
		draw_circle(center,6,Color("fff7da"))
	for j in game.data.gems.size():
		var pos: Vector2 = game.data.gems[j]
		if game.shine.has(j):
			var t: float = game.shine[j]/0.65
			draw_arc(pos,16+88*t,0,TAU,48,Color(gold,1-t),5,true)
			for i in 12:
				var d := Vector2.RIGHT.rotated(i*TAU/12)
				draw_line(pos+d*(15+85*t),pos+d*(36+100*t),Color(ink if i%2 else gold,1-t),5,true)
		elif (game.crystals & (1<<j))==0:
			pos.y += 5*sin(wind*3+j)
			var points := PackedVector2Array()
			for v in [Vector2(0,-12),Vector2(14,-22),Vector2(28,-10),Vector2(24,5),Vector2(0,27),Vector2(-24,5),Vector2(-28,-10),Vector2(-14,-22),Vector2(0,-12)]:
				points.append(pos+v)
			draw_colored_polygon(points,Color("ffc63c"))
			draw_polyline(points,ink,4,true)
			draw_polyline(PackedVector2Array([points[7],points[4],points[1]]),gold,3)
			draw_line(points[2],points[6],Color.WHITE,3)

func draw_distance_guide(rect: Rect2,threshold: float,active: bool,disappear_far := false):
	var c := Color("917123",0.85 if active else 0.25)
	if not active:
		draw_dashed_line(rect.position,Vector2(rect.end.x,rect.position.y),c,2,12)
	var d: float = game.actors[0].position.distance_to(game.actors[1].position)
	draw_string(game.ui.font,rect.position+Vector2(0,-16),"%.0f / %.0f px %s" % [d,threshold,"≤" if disappear_far else "≥"],HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,23,c)

func collapse_debris(rect: Rect2,progress: float,duration: float):
	var elapsed := progress*duration
	var count := clampi(ceili(rect.size.x/55),3,18)
	# Falling chips are derived from the countdown, so pausing freezes the warning.
	for i in count:
		var age := fposmod(elapsed+i*0.071,0.55)
		if age>elapsed: continue
		var x := rect.position.x+(i+0.5)/count*rect.size.x
		var drift := sin(float(i)*2.7)*age*19
		var pos := Vector2(x+drift,rect.end.y+4+160*age*age)
		var size := lerpf(2,4,progress)
		draw_set_transform(pos,age*(i%3-1)*4)
		draw_rect(Rect2(Vector2.ONE*(-size/2),Vector2(size,size)),Color("b7a77b",(1-age/0.55)*(0.6+0.4*progress)))
	draw_set_transform(Vector2.ZERO)
	draw_line(rect.position,Vector2(rect.end.x,rect.position.y),Color("e3bb66",0.3+0.5*progress),2+progress*2)

func draw_collapsed_board(rect: Rect2,p: Array,tile: Dictionary):
	if not tile.once:
		var c := Color("a69c82",0.5)
		var corners := [rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]
		for i in 4: draw_dashed_line(corners[i],corners[(i+1)%4],c,2,9)
	var t := clampf(tile.fall_age/0.32,0,1)
	if t>=1: return
	var falling := Rect2(rect.position+Vector2(0,60*t*t),rect.size)
	var tint := Color("444854")
	if p[7]>=0: tint = game.actors[p[7]].tint
	if p[8]!="": tint = Color(p[8])
	if p[6]!="" and Tiles.image(p[6]):
		Tiles.stamp(self,p[6],falling,int(p[9]),Color(1,1,1,1-t))
	else:
		draw_rect(falling,Color(tint,1-t))
	Tiles.board_pattern(self,"collapse",falling,1-t)
