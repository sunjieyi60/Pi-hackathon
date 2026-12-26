extends CharacterBody2D

const HALF := 32.0
const HEIGHT := 84.0
const PLANK := 65.0
# Seconds before landing on a teammate and after losing head contact.
var tuning
var jump_request := 0.0
var head_window := 0.0

func clear_head_jump():
	jump_request = 0
	head_window = 0

# Movement is held, other actions are rising edges for a single physics tick.
const LEFT = 1
const RIGHT = 2
const DOWN = 4
const JUMP = 8
const LOCK = 16
const WAVE = 32
const HOOK = 64
const REEL = 128
const HOLD_JUMP = 256
const HELD = HOLD_JUMP | LEFT | RIGHT | DOWN | REEL
const EDGES = JUMP | LOCK | WAVE | HOOK
var keys := 0
var jump_age := -1.0
var boost_axis := Vector2.ZERO
var boost_auto := false
var boost_force := Vector2.ZERO
var boost_auto_force := 0.0
var rule_scales := {}
var terrain_mask := 1

# CharacterBody2D keeps slide contacts internally. A restored snapshot must
# use its own contact until the next real slide replaces that cached result.
var restored_floor := -1

func grounded_now() -> bool:
	return restored_floor>0 if restored_floor>=0 else is_on_floor()

func slide_step():
	restored_floor = -1
	move_and_slide()

func accelerate(dt: float):
	var force := boost_force
	if boost_auto:
		var motion := velocity
		if grounded_now() and motion.y>0: motion.y = 0
		force += motion.normalized()*boost_auto_force
	if force.is_zero_approx(): return
	var direction := force.normalized()
	# Limit only the added component. A spring or wave can be faster.
	var room := maxf(0,tuning.boost_limit-velocity.dot(direction))
	velocity += direction*minf(room,force.length()*dt)
	if absf(direction.x)>0.001: momentum = true

func trim_jump(dt: float):
	if jump_age<0: return
	if velocity.y>=0 or launched or remaining>0:
		jump_age = -1
		return
	if not using(HOLD_JUMP):
		var fraction := smoothstep(0.0,tuning.full_hold,jump_age)
		velocity.y *= lerpf(sqrt(tuning.min_jump),1.0,fraction)
		jump_age = -1
	else:
		jump_age += dt
		if jump_age>=tuning.full_hold: jump_age = -1

func hurtbox() -> Rect2:
	var inset: float = tuning.hurt_inset
	return Rect2(position-Vector2(HALF,height),Vector2(2*HALF,height)).grow(-inset)


static func read_network_keys() -> int:
	return read_keys("blue") | read_keys("pink")

static func read_keys(team: String) -> int:
	var value := 0
	if Input.is_action_pressed(team+"_left"): value |= LEFT
	if Input.is_action_pressed(team+"_right"): value |= RIGHT
	if Input.is_action_pressed(team+"_down"): value |= DOWN
	if Input.is_action_pressed(team+"_jump"): value |= HOLD_JUMP
	if Input.is_action_just_pressed(team+"_jump"): value |= JUMP
	if Input.is_action_just_pressed(team+"_lock"): value |= LOCK
	if Input.is_action_just_pressed(team+"_wave"): value |= WAVE
	var hook_key := "blue_hook" if team=="blue" else "hook"
	if Input.is_action_pressed(hook_key): value |= REEL
	if Input.is_action_just_pressed(hook_key):
		value |= HOOK
	return value

func using(bit: int) -> bool:
	return (keys & bit)!=0

func move_axis() -> float:
	return float(using(RIGHT))-float(using(LEFT))

var prefix: String
var tint: Color
var remaining := 0.0
var duration := 0.0
var supported := false
var facing := 1
var stride := 0.0

func _init(team: String, color: Color, spawn: Vector2):
	prefix = team
	tint = color
	position = spawn
	facing = 1 if team == "blue" else -1
	terrain_mask = 1 | (4 if team=="blue" else 8)
	collision_layer = 2
	collision_mask = terrain_mask | 2
	platform_floor_layers = 0
	platform_on_leave = PLATFORM_ON_LEAVE_DO_NOTHING
	hit = CollisionShape2D.new()
	hit.shape = RectangleShape2D.new()
	hit.shape.size = Vector2(HALF * 2, HEIGHT)
	hit.position.y = -HEIGHT / 2
	add_child(hit)

var energy := 0.0
var launched := false
var momentum := false
var wave_timer := 0.0
var wave_age := 1.0

func can_stand() -> bool:
	return not crouched or not test_move(global_transform,Vector2.UP*(HEIGHT-height))

func update_lock(dt: float, seconds: float, refill: float, allow: bool):
	var was_fixed := remaining>0
	if duration>0 and not is_equal_approx(duration,seconds):
		energy *= seconds/duration
		remaining *= seconds/duration
	duration = seconds
	if allow and using(LOCK):
		if remaining>0:
			remaining = 0
		elif energy>=minf(tuning.lock_min_energy,seconds) and can_stand():
			if not is_on_floor() and velocity.length()>=900: tuning.achievements.event("brake",0 if prefix=="blue" else 1)
			set_crouch(false)
			remaining = energy
			tuning.chat.request("lock",0 if prefix=="blue" else 1)
			tuning.stats.event("locks",0 if prefix=="blue" else 1)
			tuning.audio.event("lock_on",0 if prefix=="blue" else 1)
			tuning.achievements.event("lock",0 if prefix=="blue" else 1)
			jump_age = -1
			boost_axis = Vector2.ZERO
			boost_auto = false
			velocity = Vector2.ZERO
			launched = false
			momentum = false
	if remaining>0:
		clear_head_jump()
		energy = maxf(0,energy-dt)
		remaining = energy
	else:
		energy = minf(seconds,energy+dt*seconds/refill)
	if was_fixed and remaining<=0: tuning.audio.event("lock_off",0 if prefix=="blue" else 1)

func on_head(other) -> bool:
	var reach := HALF + (PLANK if other.remaining>0 else HALF)
	return absf(position.x-other.position.x)<reach and absf(position.y-other.position.y+other.height)<0.6

func walk(dt: float, other, speed: float, slow: float, gravity: float, jump: float, terminal: float):
	if remaining > 0:
		return
	supported = on_head(other)
	var grounded := (grounded_now() or supported) and not launched
	var pressed := using(JUMP)
	jump_request = tuning.head_buffer if pressed else maxf(0,jump_request-dt)
	head_window = maxf(0,head_window-dt)
	if launched or (grounded_now() and not supported and head_window<=0):
		clear_head_jump()
	var head_jump := jump_request>0 and (supported or head_window>0)
	var loaded: bool = other.on_head(self) and other.velocity.y>=0
	var duck := grounded and using(DOWN)
	if duck or can_stand():
		set_crouch(duck)
	var axis := move_axis()
	if momentum:
		var coasting := (boost_axis.x!=0 or boost_auto) and axis*velocity.x>=0 and absf(velocity.x)>=speed
		if not coasting:
			var rate: float = tuning.air_control if axis else tuning.air_drag
			velocity.x = move_toward(velocity.x,axis*speed,dt*rate)
	else:
		velocity.x = axis*(slow if crouched else speed)
	if velocity.x:
		facing = signi(int(velocity.x))
		stride += dt*tuning.stride_rate
	trim_jump(dt)
	velocity.y = minf(terminal, velocity.y+gravity*dt)
	if ((grounded and pressed) or head_jump) and can_stand():
		tuning.achievements.event("jump",0 if prefix=="blue" else 1)
		if head_jump:
			tuning.achievements.event("head",0 if prefix=="blue" else 1)
			tuning.stats.event("head_jumps",0 if prefix=="blue" else 1)
		tuning.audio.event("head_jump" if head_jump else "jump",0 if prefix=="blue" else 1)
		clear_head_jump()
		set_crouch(false)
		# Height scales with speed squared. Account for one half physics step.
		jump_age = 0.0
		var half_step := gravity*dt*0.5
		velocity.y = -((jump+half_step)*sqrt(tuning.loaded_ratio)-half_step) if loaded else -jump
	accelerate(dt)
	launched = false
	if supported and other.velocity.y<0 and velocity.y>=0:
		# The moving support already supplied this frame's vertical displacement.
		velocity.y = 0
		move_and_collide(Vector2(velocity.x*dt,0))
		record_support(other)
		return
	var carry: bool = loaded and velocity.y<0 and other.remaining<=0
	if carry:
		# Move the rider first. A ceiling blocks the pair together.
		var obstruction = other.move_and_collide(Vector2.UP*(-velocity.y*dt))
		if obstruction:
			velocity.y = 0
		else:
			collision_mask = terrain_mask
	var old_y := position.y
	slide_step()
	collision_mask = terrain_mask | 2
	if grounded_now() and momentum and boost_axis.x==0 and not boost_auto:
		velocity.x = move_toward(velocity.x,axis*speed,dt*tuning.land_brake)
		momentum = not is_equal_approx(velocity.x,axis*speed)
	# Only the overhang of the frozen platform needs a one-way contact.
	var top: float = other.position.y-other.height
	if other.remaining>0 and old_y<=top+0.1 and position.y>=top and absf(position.x-other.position.x)<PLANK+HALF:
		position.y = top
		velocity.y = 0
	record_support(other)

func record_support(other):
	supported = on_head(other)
	# The falling support may already have moved away within this tick.
	if not supported and grounded_now():
		for i in get_slide_collision_count():
			var hit_info := get_slide_collision(i)
			if hit_info.get_normal().y < -0.9:
				if hit_info.get_collider()==other:
					supported = true
				else:
					clear_head_jump()
				break
	if is_on_floor():
		for j in get_slide_collision_count():
			var collision := get_slide_collision(j)
			var body = collision.get_collider()
			var side := 0 if prefix=="blue" else 1
			if collision.get_normal().y< -0.65 and body is StaticBody2D and body.get_meta("team",-1)==side:
				tuning.chat.colored |= 1<<side
				if tuning.chat.colored==3: tuning.chat.request("colored_both",side)
	if supported and velocity.y>=0:
		head_window = tuning.head_grace

var hit: CollisionShape2D
var height := HEIGHT
var crouched := false
var offer := 0.0
var dot_hint := Vector2.ZERO
var arm := Vector2.ZERO
var clock := 0.0
var pose := HEIGHT
var squash := 0.0
var airborne := false

func set_crouch(value: bool):
	if value == crouched:
		return
	crouched = value
	height = 49.0 if value else HEIGHT
	hit.shape.size.y = height
	hit.position.y = -height/2

var last_fall_speed := 0.0

func animate(dt):
	clock += dt
	var flying := not (grounded_now() or supported or remaining>0)
	if airborne and not flying and remaining<=0:
		squash = 12
		tuning.achievements.event("land",0 if prefix=="blue" else 1)
		if last_fall_speed>120: tuning.audio.event("land",0 if prefix=="blue" else 1,clampf(last_fall_speed/900.0,0.3,1.0))
	if flying: last_fall_speed = maxf(0,velocity.y)
	airborne = flying
	squash = move_toward(squash,0,dt*90)
	var target: float = height + sin(clock*tuning.idle_rate)*tuning.idle_amplitude
	if velocity.x and not flying:
		target += 3*cos(2*stride)
	if flying:
		target += 5 if velocity.y < 0 else -3
	pose = move_toward(pose,target,dt*tuning.pose_speed)
	queue_redraw()

func _draw():
	var locked := remaining>0
	var h := HEIGHT if locked else pose-squash
	var ink := Color("272b39")
	var step := 0.0
	if not locked:
		step = sin(stride)*9 if velocity.x else 0.0
		if airborne:
			step = 9.0*facing
	for side in [-1,1]:
		draw_circle(Vector2(side*(15+step),-9-maxf(0,step*side)),9,tint)
	var body := StyleBoxFlat.new()
	body.bg_color = tint
	body.set_corner_radius_all(6 if locked else 24)
	draw_style_box(body,Rect2(-32,-h,64,h-12))
	for side in [-1,1]:
		var shoulder := Vector2(side*24,-h*0.42)
		var hand := Vector2(side*33-step,-h*0.37)
		if arm != Vector2.ZERO and side == (1 if arm.x>=0 else -1):
			hand = arm
		elif offer*side>0 and not locked:
			hand = hand.lerp(Vector2(side*57,-6+2*sin(clock*3)),absf(offer))
		elif airborne and not locked:
			hand = Vector2(side*43,-h*0.64-velocity.y*0.022)
		draw_line(shoulder,hand,tint,13,true)
		draw_circle(hand,8,tint)
		var eye := Vector2(side*10+facing*6,-h*0.64)
		if locked or fmod(clock+(0.7 if prefix=="pink" else 0.0),3.6)<0.12:
			draw_line(eye-Vector2(4,0),eye+Vector2(4,0),ink,4,true)
		else:
			draw_circle(eye,4.5,ink)
	if not locked and energy<duration-0.001:
		draw_line(Vector2(-30,-h-13),Vector2(30,-h-13),Color("d9dbe1"),5)
		draw_line(Vector2(-30,-h-13),Vector2(-30+60*energy/duration,-h-13),tint,5)
	if locked:
		draw_line(Vector2(-PLANK,-80),Vector2(PLANK,-80),tint,9)
		draw_line(Vector2(-PLANK,-80),Vector2(-PLANK+2*PLANK*remaining/duration,-80),Color.WHITE,4)

# Guest renders authoritative poses without running a second physics simulation.
func pose_packet() -> Array:
	var floor_kind := 2 if tuning.terrain_floor(self) else int(grounded_now())
	return [position, velocity, facing, crouched, remaining, duration, energy,
		wave_age, wave_timer, supported, arm, pose, squash, airborne, stride, clock,
		jump_age, jump_request, head_window, launched, momentum, floor_kind, keys & HELD]

func restore_pose(packet: Array):
	position = packet[0]
	velocity = packet[1]
	facing = packet[2]
	set_crouch(packet[3])
	remaining = packet[4]
	duration = packet[5]
	energy = packet[6]
	wave_age = packet[7]
	wave_timer = packet[8]
	supported = packet[9]
	arm = packet[10]
	pose = packet[11]
	squash = packet[12]
	airborne = packet[13]
	stride = packet[14]
	clock = packet[15]
	jump_age = packet[16]
	jump_request = packet[17]
	head_window = packet[18]
	launched = packet[19]
	momentum = packet[20]
	restored_floor = packet[21]
	keys = packet[22]
	queue_redraw()
