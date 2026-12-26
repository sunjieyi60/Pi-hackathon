extends RefCounted
const Maps = preload("res://map_format.gd")
var game
var objects: Array = []

func pickable(source: Dictionary) -> bool:
	if not source.get("pickable",true): return false
	for part in source.parts:
		if part.kind=="object" and not pickable(part): return false
	return true

func held_by(who: int):
	for item in objects:
		if item.holder==who: return item
	return null

func setup(owner_game):
	game = owner_game
	objects.clear()
	for source in game.data.get("objects",[]):
		var body := CharacterBody2D.new()
		body.position = Vector2(source.x,source.y)
		body.collision_layer = 16
		body.collision_mask = 1|4|8|16
		body.platform_floor_layers = 0
		body.platform_on_leave = CharacterBody2D.PLATFORM_ON_LEAVE_DO_NOTHING
		var item := {"body":body,"source":source,"holder":-1,"release_from":-1,"hint":0.0,"parts":[],"bindings":[],"styles":[],"solids":[],"boards":[],"origin":body.position,"home":body.position}
		game.world.add_child(body)
		objects.append(item)
		var parts := gather(source.parts,body.position,source.get("passable",false))
		for part in parts: add_part(item,part)
		if not item.solids.any(func(w): return not w.get_meta("cargo_passable",false)): body.collision_mask &= ~2
		if body.get_child_count()==0:
			# Regions and decorations have a positional body but no solid shape.
			# Keep them out of physical collisions, pickup rays and restoration.
			body.collision_layer = 0
			body.collision_mask = 0
		for other in objects:
			if other==item: continue
			for wall in other.solids:
				body.add_collision_exception_with(wall)
			for wall in item.solids:
				other.body.add_collision_exception_with(wall)
		sync(item)
	game.spring_timers.resize(game.data.get("springs",[]).size())
	game.spring_timers.fill(0)

func gather(parts: Array,offset: Vector2,passable: bool) -> Array:
	var flat := []
	for source in parts:
		var part: Dictionary = source.duplicate(true)
		part.x += offset.x
		part.y += offset.y
		if part.kind=="object":
			flat.append_array(gather(part.parts,Vector2(part.x,part.y),passable or part.get("passable",false)))
		else:
			part._passable = passable
			flat.append(part)
	return flat

func add_shape(body: CollisionObject2D,rect: Rect2) -> CollisionShape2D:
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = rect.size
	shape.position = rect.get_center()
	body.add_child(shape)
	return shape

func bind_array(item: Dictionary,key: String,part):
	var index: int = game.data[key].size()
	game.data[key].append(part.duplicate(true) if part is Dictionary or part is Array else part)
	item.bindings.append([key,index,part.duplicate(true) if part is Dictionary or part is Array else part])

func add_part(item: Dictionary,part: Dictionary):
	var rect := Maps.bounds(part)
	item.parts.append(part)
	if part.kind in Maps.TERRAIN:
		var land := Maps.terrain(part)
		bind_array(item,"land",land)
		var physical := Maps.collider(land)
		var shape := add_shape(item.body,Rect2(physical.position-item.origin,physical.size))
		shape.set_meta("cargo_part",part)
		var wall = game.make_land(land)
		wall.set_meta("cargo_passable",part._passable)
		item.solids.append(wall)
		item.body.add_collision_exception_with(wall)
		if part._passable: wall.collision_layer = 0
		for board in game.collapsing+game.distance_boards:
			if board.body==wall:
				item.boards.append([board,physical,part._passable])
	elif part.kind in Maps.ZONES:
		part._cargo = objects.size()-1
		bind_array(item,"zones",part)
	elif part.kind in Maps.ART:
		bind_array(item,"items",part)
	elif part.kind=="anchor":
		bind_array(item,"anchors",Vector2(part.x,part.y+42))
	elif part.kind in ["spring","spike"]:
		var packed: Array = [part.x,part.y,part.get("color",-1)]
		if part.kind=="spring": packed.append(part.power)
		packed.append(part.get("rotation",0))
		if part.kind=="spring": packed.append(part.get("fixed_power",false))
		packed.append(part.get("w",72))
		packed.append(part.get("h",36))
		bind_array(item,"springs" if part.kind=="spring" else "spikes",packed)
		for style in ["skins","paints","strengths"]:
			var field: String = {"skins":"skin","paints":"paint","strengths":"flat"}[style]
			if part.has(field): item.styles.append([style,Vector2(part.x,part.y),part[field],Vector2(part.x,part.y)])

func sync(item: Dictionary):
	item.body.force_update_transform()
	var offset: Vector2 = item.body.position-item.origin
	for style in item.styles:
		if game.data[style[0]].get(style[3])==style[2]: game.data[style[0]].erase(style[3])
		style[3] = style[1]+offset
		game.data[style[0]][style[3]] = style[2]
	for binding in item.bindings:
		var key: String = binding[0]
		var original = binding[2]
		if original is Dictionary:
			var live: Dictionary = game.data[key][binding[1]]
			live.x = original.x+offset.x
			live.y = original.y+offset.y
		elif original is Vector2:
			var previous: Vector2 = game.data[key][binding[1]]
			game.data[key][binding[1]] = original+offset
			for rope in game.ropes:
				if not rope.is_empty() and rope.pin!=Vector2.ZERO and rope.pin==previous: rope.pin = original+offset
			game.restore_rope_view()
		else:
			var live: Array = game.data[key][binding[1]]
			if key=="land":
				live[0] = original[0]+offset.x
				live[1] = original[1]+offset.x
				live[2] = original[2]+offset.y
			else:
				live[0] = original[0]+offset.x
				live[1] = original[1]+offset.y
	for wall in item.solids:
		wall.position = offset
		wall.force_update_transform()
		if wall.get_meta("cargo_passable",false): wall.collision_layer = 0
	for entry in item.boards:
		entry[0].rect = Rect2(entry[1].position+offset,entry[1].size)
		if entry[2]: entry[0].body.collision_layer = 0
	# Missing and inactive component boards also stop colliding with the world.
	for index in item.solids.size():
		var shape = item.body.get_child(index)
		var wall = item.solids[index]
		var inactive: bool = wall.process_mode==Node.PROCESS_MODE_DISABLED
		for entry in item.boards:
			if entry[0].body==wall and entry[0].has("active") and not entry[0].active: inactive = true
		if shape.disabled!=inactive: shape.disabled = inactive

func rectangle(item: Dictionary) -> Rect2:
	return Rect2(item.body.position,Vector2(item.source.w,item.source.h))

func obstructed(rect: Rect2) -> bool:
	for item in objects:
		for shape in item.body.get_children():
			if shape is CollisionShape2D and shape.has_meta("cargo_part") and not shape.disabled and Rect2(item.body.position+shape.position-shape.shape.size/2,shape.shape.size).intersects(rect): return true
	return false

func standing_on(wall: StaticBody2D) -> bool:
	for item in objects:
		if item.holder>=0: continue
		for i in item.body.get_slide_collision_count():
			var hit = item.body.get_slide_collision(i)
			if hit.get_collider()==wall and hit.get_normal().y< -0.65: return true
	return false

func fits(item: Dictionary,position: Vector2,who: int,riders: Array = []) -> bool:
	var excluded: Array[RID] = [item.body.get_rid()]
	if who>=0: excluded.append(game.actors[who].get_rid())
	for wall in item.solids: excluded.append(wall.get_rid())
	for shape in item.body.get_children():
		# Only actual terrain can obstruct carrying. Region-only objects
		# have no physical shape.
		if not shape is CollisionShape2D or shape.disabled or not shape.has_meta("cargo_part"): continue
		var part: Dictionary = shape.get_meta("cargo_part")
		var query := PhysicsShapeQueryParameters2D.new()
		var world_interior := RectangleShape2D.new()
		world_interior.size = shape.shape.size-Vector2.ONE*0.2
		query.shape = world_interior
		query.transform = Transform2D(0,position+shape.position)
		query.exclude = excluded
		query.collision_mask = 1|4|8
		if not game.get_world_2d().direct_space_state.intersect_shape(query,1).is_empty(): return false
		if part._passable: continue
		var player_exclusions := excluded.duplicate()
		for i in 2:
			var a = game.actors[i]
			var allowed_side := true
			if part.kind=="platform":
				var normal := Maps.normal(part)
				var current := Rect2(item.body.position+shape.position-shape.shape.size/2,shape.shape.size)
				var player_body: Rect2 = game.Zones.body(a)
				var nearest: float = player_body.get_center().dot(normal)-player_body.size.dot(normal.abs())/2
				allowed_side = nearest>=Maps.face(current,normal)-2
			if i in riders or part.get("color",-1) not in [-1,i] or not allowed_side:
				player_exclusions.append(a.get_rid())
		query.exclude = player_exclusions
		query.collision_mask = 2
		query.margin = 0
		# Merely resting on a top surface is allowed. This small inset removes
		# contact tolerance without allowing a solid to be placed inside a body.
		var interior := RectangleShape2D.new()
		interior.size = shape.shape.size-Vector2.ONE*0.2
		query.shape = interior
		if not game.get_world_2d().direct_space_state.intersect_shape(query,1).is_empty(): return false
	return true

func riders_on(item: Dictionary) -> Array:
	var riders := []
	for index in item.solids.size():
		var wall = item.solids[index]
		var shape = item.body.get_child(index)
		if shape.disabled or wall.collision_layer==0: continue
		var part: Dictionary = shape.get_meta("cargo_part")
		if part.kind=="platform" and part.get("rotation",0)!=0: continue
		var top: Vector2 = item.body.position+shape.position-shape.shape.size/2
		for i in 2:
			if i==item.holder or i in riders: continue
			var a = game.actors[i]
			if (wall.collision_layer & a.terrain_mask)==0 or a.velocity.y< -1: continue
			if absf(a.position.y-top.y)<2 and a.position.x+game.Player.HALF>top.x and a.position.x-game.Player.HALF<top.x+shape.shape.size.x:
				riders.append(i)
	return riders

func riders_fit(item: Dictionary,riders: Array,motion: Vector2) -> bool:
	for i in riders:
		var a = game.actors[i]
		var previous: Array = a.get_collision_exceptions()
		for wall in item.solids: a.add_collision_exception_with(wall)
		var blocked: bool = a.test_move(a.global_transform,motion)
		for wall in item.solids:
			if wall not in previous: a.remove_collision_exception_with(wall)
		if blocked: return false
	return true

func pickup_candidate(who: int):
	var a = game.actors[who]
	if held_by(who)!=null or a.remaining>0 or game.helper>=0 or game.holder>=0 or not game.ropes[who].is_empty(): return null
	var nearest = null
	var distance: float = game.carry_reach
	for item in objects:
		if item.holder>=0 or not pickable(item.source): continue
		var near: Vector2 = a.position-Vector2(0,a.height/2)
		var bounds := rectangle(item)
		var gap: float = near.distance_to(near.clamp(bounds.position,bounds.end))
		if gap>=distance: continue
		var ray := PhysicsRayQueryParameters2D.create(near,near.clamp(bounds.position,bounds.end),1|4|8|16)
		ray.exclude = [a.get_rid()]
		var hit = game.get_world_2d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit.collider!=item.body and hit.collider not in item.solids: continue
		if not fits(item,carry_position(item,a),who): continue
		nearest = item
		distance = gap
	return nearest

func update_feedback(dt: float):
	if objects.is_empty(): return
	var nearby := []
	for who in 2:
		var item = pickup_candidate(who)
		if item!=null and item not in nearby: nearby.append(item)
	for item in objects:
		item.hint = move_toward(item.hint,1.0 if item in nearby else 0.0,dt*5)

func interact():
	for who in 2:
		var a = game.actors[who]
		var held = held_by(who)
		var hook: bool = a.using(a.HOOK)
		if held!=null:
			a.keys &= ~a.HOOK
			if not hook: continue
			var direction := Vector2(a.move_axis(),int(a.using(a.DOWN))-int(a.using(a.HOLD_JUMP)))
			var dropping: bool = a.using(a.DOWN) and direction.x==0 and not a.using(a.HOLD_JUMP)
			if direction.is_zero_approx(): direction = Vector2(a.facing,0)
			var target: Vector2 = held.body.position
			if dropping:
				# A blocked side must never prevent releasing an item. Prefer a
				# clear side, otherwise leave it exactly where it is.
				for side in [a.facing,-a.facing]:
					var candidate: Vector2 = a.position+Vector2(side*(40+held.source.w/2.0)-held.source.w/2.0,-held.source.h-3)
					if fits(held,candidate,who) and not held.body.test_move(held.body.global_transform,candidate-held.body.position):
						target = candidate
						break
			held.body.position = target
			held.holder = -1
			held.release_from = who if not dropping and direction.y==0 else -1
			if not dropping: game.achievements.event("throw",who)
			held.body.velocity = Vector2.ZERO if dropping else direction.normalized()*game.throw_speed+a.velocity*game.throw_inherit
			held.body.remove_collision_exception_with(a)
			for wall in held.solids:
				var index: int = held.solids.find(wall)
				var shape = held.body.get_child(index)
				set_ignore(wall,who,part_rect(held,shape).grow(0.2).intersects(game.Zones.body(a)))
			sync(held)
		elif hook and a.using(a.DOWN):
			# Crouch-interaction consumes the hook command even if nothing is in reach.
			a.keys &= ~a.HOOK
			if a.remaining>0 or game.helper>=0 or game.holder>=0 or not game.ropes[who].is_empty(): continue
			var nearest = pickup_candidate(who)
			if nearest==null: continue
			var target := carry_position(nearest,a)
			if not fits(nearest,target,who): continue
			nearest.holder = who
			nearest.release_from = -1
			game.achievements.event("pickup",who)
			nearest.carrier_position = a.position
			nearest.carrier_crouched = a.crouched
			nearest.hold_height = a.height
			nearest.body.add_collision_exception_with(a)
			nearest.body.velocity = Vector2.ZERO
			for wall in nearest.solids: wall.add_collision_exception_with(a)
			nearest.body.position = target
			sync(nearest)

func carry_position(item: Dictionary,a) -> Vector2:
	var height: float = maxf(a.height,item.get("hold_height",a.height)) if item.holder>=0 else a.height
	return a.position-Vector2(item.source.w/2.0,height+item.source.h+10)

# While a horizontal throw clears its owner, a head contact cancels only
# downward motion. Leave walls, other players and all other contacts to the sweep.
func slide_over_thrower(item:Dictionary,dt:float):
	var who: int = item.release_from
	if who<0: return
	var body: CharacterBody2D = item.body
	var bounds: Rect2 = game.Zones.body(game.actors[who])
	var extent := rectangle(item)
	if absf(body.velocity.x)<0.01 or extent.end.x<=bounds.position.x or extent.position.x>=bounds.end.x:
		item.release_from = -1
		return
	if body.velocity.y<=0: return
	for shape in body.get_children():
		if not shape is CollisionShape2D or not applies_to_player(item,shape,who): continue
		var rect := part_rect(item,shape)
		var sweep := rect.merge(Rect2(rect.position+Vector2(body.velocity.x*dt,0),rect.size))
		if sweep.end.x<=bounds.position.x or sweep.position.x>=bounds.end.x: continue
		var gap := bounds.position.y-rect.end.y
		if gap>=-0.1: body.velocity.y = minf(body.velocity.y,maxf(0,gap-0.5)/dt)

func tick(dt: float):
	for index in objects.size():
		var item = objects[index]
		var body: CharacterBody2D = item.body
		if item.holder>=0:
			var actor = game.actors[item.holder]
			var desired: Vector2 = actor.position
			var accepted: Vector2 = item.get("carrier_position",actor.position)
			if not follow_holder(item,actor,desired):
				if not actor.crouched and item.get("carrier_crouched",false):
					actor.set_crouch(item.carrier_crouched)
					actor.hit.force_update_transform()
				if not follow_holder(item,actor,desired):
					# Slide along the unobstructed axis. Do not zero all input
					# and gravity just because one part of the cargo is blocked.
					var x_target := Vector2(desired.x,accepted.y)
					if follow_holder(item,actor,x_target): accepted = x_target
					else: actor.velocity.x = 0
					var y_target := Vector2(accepted.x,desired.y)
					if follow_holder(item,actor,y_target): accepted = y_target
					else: actor.velocity.y = 0
					actor.position = accepted
					item.carrier_position = accepted
			actor.force_update_transform()
			actor.hit.force_update_transform()
			actor.arm = Vector2(actor.facing*16,-actor.height-8)
			body.velocity = Vector2.ZERO
		else:
			if item.source.get("gravity",true): body.velocity.y = minf(game.terminal,body.velocity.y+game.gravity*dt)
			var force := Vector2.ZERO
			for zone in game.data.zones:
				if zone.kind!="boost" or int(zone.get("targets",7))&4==0 or zone.get("_cargo",-1)==index: continue
				if not Maps.bounds(zone).intersects(rectangle(item)): continue
				force += (Maps.normal(zone) if zone.has("rotation") else body.velocity.normalized())*float(zone.get("acceleration",game.boost_accel))
			if not force.is_zero_approx():
				var axis := force.normalized()
				body.velocity += axis*minf(force.length()*dt,maxf(0,game.boost_limit-body.velocity.dot(axis)))
			if body.is_on_floor() and force.is_zero_approx(): body.velocity.x = move_toward(body.velocity.x,0,game.object_brake*dt)
			var before: Vector2 = body.position
			var riders := riders_on(item)
			slide_over_thrower(item,dt)
			var fraction := player_fraction(item,body.velocity*dt,riders)
			body.velocity *= fraction
			body.move_and_slide()
			var travel: Vector2 = body.position-before
			if overlaps_player(item,body.position,riders) or not riders_fit(item,riders,travel):
				body.position = before
				body.velocity = Vector2.ZERO
			else:
				for i in riders:
					game.actors[i].position += travel
					game.actors[i].force_update_transform()
				if fraction<0.999: body.velocity = Vector2.ZERO
			if body.position.y>game.data.get("extent",Vector2(game.world_width,1080)).y+1000 or body.position.x< -1000 or body.position.x>game.world_width+1000 or body.position.y< -2000:
				body.position = item.home
				body.velocity = Vector2.ZERO
		sync(item)

func packet() -> Array:
	var state := []
	for item in objects: state.append([item.body.position,item.body.velocity,item.holder,item.release_from])
	return state

func restore(state: Array):
	for i in mini(state.size(),objects.size()):
		var item = objects[i]
		if item.holder!=state[i][2]:
			for who in 2:
				item.body.remove_collision_exception_with(game.actors[who])
				for wall in item.solids: wall.remove_collision_exception_with(game.actors[who])
		item.body.position = state[i][0]
		item.body.velocity = state[i][1]
		item.holder = state[i][2]
		item.release_from = state[i][3]
		if item.holder>=0:
			item.body.add_collision_exception_with(game.actors[item.holder])
			for wall in item.solids: wall.add_collision_exception_with(game.actors[item.holder])
		sync(item)

func part_rect(item: Dictionary,shape: CollisionShape2D,position := Vector2.INF) -> Rect2:
	var at: Vector2 = item.body.position if position==Vector2.INF else position
	return Rect2(at+shape.position-shape.shape.size/2,shape.shape.size)

func applies_to_player(item: Dictionary,shape: CollisionShape2D,who: int) -> bool:
	if shape.disabled or not shape.has_meta("cargo_part"): return false
	var part: Dictionary = shape.get_meta("cargo_part")
	if part._passable or part.get("color",-1) not in [-1,who]: return false
	if part.kind=="platform":
		var normal := Maps.normal(part)
		var rect: Rect2 = game.Zones.body(game.actors[who])
		var nearest := rect.get_center().dot(normal)-rect.size.dot(normal.abs())/2
		if nearest<Maps.face(part_rect(item,shape),normal)-2: return false
	return true

func set_ignore(wall: StaticBody2D,who: int,enabled: bool):
	var bits: int = wall.get_meta("pressure_ignore",0)
	var had := (bits & (1<<who))!=0
	if enabled:
		if game.actors[who] not in wall.get_collision_exceptions(): wall.add_collision_exception_with(game.actors[who])
		bits |= 1<<who
	else:
		if had or game.actors[who] in wall.get_collision_exceptions():
			wall.remove_collision_exception_with(game.actors[who])
		bits &= ~(1<<who)
	wall.set_meta("pressure_ignore",bits)

func overlaps_player(item: Dictionary,position: Vector2,skip: Array = []) -> bool:
	for node in item.body.get_children():
		if not node is CollisionShape2D or not node.has_meta("cargo_part"): continue
		var rect := part_rect(item,node,position).grow(-0.15)
		for who in 2:
			if who in skip or who==item.holder or not applies_to_player(item,node,who): continue
			if rect.intersects(game.Zones.body(game.actors[who]).grow(-0.15)): return true
	return false

func player_fraction(item: Dictionary,motion: Vector2,riders: Array) -> float:
	var fraction := 1.0
	for node in item.body.get_children():
		if not node is CollisionShape2D or not node.has_meta("cargo_part"): continue
		for who in 2:
			if who in riders or not applies_to_player(item,node,who): continue
			var rect := part_rect(item,node).grow(-0.15)
			if rect.intersects(game.Zones.body(game.actors[who]).grow(-0.15)): return 0
			var query := PhysicsShapeQueryParameters2D.new()
			query.shape = node.shape
			query.transform = Transform2D(0,item.body.position+node.position)
			query.motion = motion
			query.margin = 0.1
			query.collision_mask = 2
			query.exclude = [game.actors[1-who].get_rid()]
			var cast: PackedFloat32Array = game.get_world_2d().direct_space_state.cast_motion(query)
			if cast.size()>=1: fraction = minf(fraction,cast[0])
	return fraction

func prepare_players():
	# Never use CharacterBody2D recovery to push a player out of a falling
	# object's duplicated terrain shape. Repair the object, or allow escape.
	for item in objects:
		if item.holder<0 and overlaps_player(item,item.body.position):
			repair_pressure(item)
	for item in objects:
		for index in item.solids.size():
			var wall = item.solids[index]
			var shape = item.body.get_child(index)
			var rect := part_rect(item,shape)
			for who in 2:
				var actor = game.actors[who]
				var bounds: Rect2 = game.Zones.body(actor)
				var was: bool = (int(wall.get_meta("pressure_ignore",0)) & (1<<who))!=0
				var pressure: bool = applies_to_player(item,shape,who) and bounds.get_center().y>=rect.get_center().y and rect.grow(-0.15).intersects(bounds.grow(-0.15))
				set_ignore(wall,who,item.holder==who or pressure or (was and rect.grow(-0.15).intersects(bounds.grow(-0.15))))

func repair_pressure(item: Dictionary):
	var target: Vector2 = item.body.position
	for attempt in 5:
		var rise := 0.0
		for node in item.body.get_children():
			if not node is CollisionShape2D or node.disabled: continue
			var rect := part_rect(item,node,target)
			for who in 2:
				if not applies_to_player(item,node,who): continue
				var bounds: Rect2 = game.Zones.body(game.actors[who])
				if rect.grow(-0.15).intersects(bounds.grow(-0.15)):
					rise = maxf(rise,rect.end.y-bounds.position.y+0.3)
			for other in objects:
				if other==item: continue
				for shape in other.body.get_children():
					if not shape is CollisionShape2D or shape.disabled: continue
					var bounds := part_rect(other,shape)
					if rect.grow(-0.15).intersects(bounds.grow(-0.15)):
						rise = maxf(rise,rect.end.y-bounds.position.y+0.3)
		if rise<=0: break
		target.y -= rise
	var candidates := [target]
	var cluster := Rect2()
	var occupied := false
	var escape_axis := 0.0
	for who in 2:
		var bounds: Rect2 = game.Zones.body(game.actors[who])
		for shape in item.body.get_children():
			if not shape is CollisionShape2D or not applies_to_player(item,shape,who): continue
			if part_rect(item,shape).grow(-0.15).intersects(bounds.grow(-0.15)):
				escape_axis += game.actors[who].move_axis()
				var held = held_by(who)
				if held!=null: bounds = bounds.merge(solid_extent(held))
				cluster = cluster.merge(bounds) if occupied else bounds
				occupied = true
	if occupied:
		var solid := solid_extent(item)
		var left: Vector2 = item.body.position+Vector2(cluster.position.x-solid.end.x-0.3,0)
		var right: Vector2 = item.body.position+Vector2(cluster.end.x-solid.position.x+0.3,0)
		if escape_axis>0 or (escape_axis==0 and left.distance_to(item.body.position)<right.distance_to(item.body.position)): candidates.append_array([left,right])
		else: candidates.append_array([right,left])
	for candidate in candidates:
		if candidate!=item.body.position and fits(item,candidate,-1) and repair_path_clear(item,candidate):
			item.body.position = candidate
			item.body.velocity = Vector2.ZERO
			sync(item)
			return

func solid_extent(item: Dictionary) -> Rect2:
	var total := Rect2()
	var initialized := false
	for shape in item.body.get_children():
		if not shape is CollisionShape2D or shape.disabled: continue
		var rect := part_rect(item,shape)
		total = total.merge(rect) if initialized else rect
		initialized = true
	return total

func repair_path_clear(item: Dictionary,target: Vector2) -> bool:
	for node in item.body.get_children():
		if not node is CollisionShape2D or node.disabled: continue
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = node.shape
		query.transform = Transform2D(0,item.body.position+node.position)
		query.motion = target-item.body.position
		query.collision_mask = 1|4|8|16
		var excluded: Array[RID] = [item.body.get_rid()]
		for wall in item.solids: excluded.append(wall.get_rid())
		query.exclude = excluded
		var cast: PackedFloat32Array = game.get_world_2d().direct_space_state.cast_motion(query)
		if cast.size()>0 and cast[0]<0.999: return false
	return true

func follow_holder(item: Dictionary,actor,position: Vector2) -> bool:
	var height: float = maxf(actor.height,item.get("hold_height",actor.height))
	var target := position-Vector2(item.source.w/2.0,height+item.source.h+10)
	var motion: Vector2 = target-item.body.position
	var riders := riders_on(item)
	if not fits(item,target,item.holder,riders) or not riders_fit(item,riders,motion): return false
	for who in riders:
		game.actors[who].position += motion
		game.actors[who].force_update_transform()
	item.body.position = target
	item.carrier_position = position
	item.carrier_crouched = actor.crouched
	item.hold_height = height
	actor.position = position
	return true

func rebase_holders():
	for actor in game.actors:
		actor.force_update_transform()
		actor.hit.force_update_transform()
	for item in objects:
		if item.holder>=0:
			item.carrier_position = game.actors[item.holder].position
			item.carrier_crouched = game.actors[item.holder].crouched
			item.hold_height = maxf(game.actors[item.holder].height,game.actors[item.holder].position.y-item.body.position.y-item.source.h-10)
	prepare_players()
