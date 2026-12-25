extends CharacterBody2D

const HALF := 32.0
const HEIGHT := 84.0
const PLANK := 65.0
# Seconds before landing on a teammate and after losing head contact.
const HEAD_BUFFER := 0.12
const HEAD_GRACE := 0.10
var jumped_from_head := false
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
const HELD = LEFT | RIGHT | DOWN
const EDGES = JUMP | LOCK | WAVE | HOOK
var keys := 0

static func read_keys(team: String) -> int:
	var value := 0
	if Input.is_action_pressed(team+"_left"): value |= LEFT
	if Input.is_action_pressed(team+"_right"): value |= RIGHT
	if Input.is_action_pressed(team+"_down"): value |= DOWN
	if Input.is_action_just_pressed(team+"_jump"): value |= JUMP
	if Input.is_action_just_pressed(team+"_lock"): value |= LOCK
	if Input.is_action_just_pressed(team+"_wave"): value |= WAVE
	if Input.is_action_just_pressed("blue_hook" if team=="blue" else "hook"):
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
var glance := Vector2.ZERO
var reach_preview := Vector2.ZERO
var stride := 0.0

func _init(team: String, color: Color, spawn: Vector2):
	prefix = team
	tint = color
	position = spawn
	facing = 1 if team == "blue" else -1
	collision_layer = 2
	collision_mask = 3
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
	duration = seconds
	if allow and using(LOCK):
		if remaining>0:
			remaining = 0
		elif energy>=minf(0.25,seconds) and can_stand():
			set_crouch(false)
			remaining = energy
			velocity = Vector2.ZERO
			launched = false
			momentum = false
	if remaining>0:
		clear_head_jump()
		energy = maxf(0,energy-dt)
		remaining = energy
	else:
		energy = minf(seconds,energy+dt*seconds/refill)

func on_head(other) -> bool:
	var reach := HALF + (PLANK if other.remaining>0 else HALF)
	return absf(position.x-other.position.x)<reach and absf(position.y-other.position.y+other.height)<0.6

func walk(dt: float, other, speed: float, slow: float, gravity: float, jump: float, terminal: float):
	if remaining > 0:
		return
	supported = on_head(other)
	var grounded := (is_on_floor() or supported) and not launched
	var pressed := using(JUMP)
	jump_request = HEAD_BUFFER if pressed else maxf(0,jump_request-dt)
	head_window = maxf(0,head_window-dt)
	if launched or (is_on_floor() and not supported and head_window<=0):
		clear_head_jump()
	var head_jump := jump_request>0 and (supported or head_window>0)
	var loaded: bool = other.on_head(self) and other.velocity.y>=0
	var duck := grounded and using(DOWN)
	if duck or can_stand():
		set_crouch(duck)
	var axis := move_axis()
	if momentum:
		if axis:
			velocity.x = move_toward(velocity.x,axis*speed,dt*1550)
		else:
			velocity.x = move_toward(velocity.x,0,dt*180)
	else:
		velocity.x = axis*(slow if crouched else speed)
	if velocity.x:
		facing = signi(int(velocity.x))
		stride += dt*16
	velocity.y = minf(terminal, velocity.y+gravity*dt)
	if ((grounded and pressed) or head_jump) and can_stand():
		jumped_from_head = head_jump
		clear_head_jump()
		set_crouch(false)
		# Height scales with speed squared. Account for one half physics step.
		var half_step := gravity*dt*0.5
		velocity.y = -((jump+half_step)/sqrt(3.0)-half_step) if loaded else -jump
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
			collision_mask = 1
	var old_y := position.y
	move_and_slide()
	collision_mask = 3
	if is_on_floor() and momentum:
		velocity.x = move_toward(velocity.x,axis*speed,dt*2400)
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
	if not supported and is_on_floor():
		for i in get_slide_collision_count():
			var hit_info := get_slide_collision(i)
			if hit_info.get_normal().y < -0.9:
				if hit_info.get_collider()==other:
					supported = true
				else:
					clear_head_jump()
				break
	if supported and velocity.y>=0:
		head_window = HEAD_GRACE

var hit: CollisionShape2D
var height := HEIGHT
var crouched := false
var arm := Vector2.ZERO
var clock := 0.0
var pose := HEIGHT
var squash := 0.0
var airborne := false
var fall_speed := 0.0
var impact_age := 1.0
var amplitude := 0.0

func impact(speed: float):
	if speed<200: return
	impact_age = 0
	amplitude = clampf(speed*0.016,5,17)

func set_crouch(value: bool):
	if value == crouched:
		return
	crouched = value
	height = 49.0 if value else HEIGHT
	hit.shape.size.y = height
	hit.position.y = -height/2

func animate(dt):
	clock += dt
	var flying := not (is_on_floor() or supported or remaining>0)
	if airborne and not flying and remaining<=0:
		impact(fall_speed)
	fall_speed = maxf(velocity.y,0)
	airborne = flying
	impact_age += dt
	squash = amplitude*sin(impact_age*29)*exp(-impact_age*10) if impact_age<0.32 else 0.0
	var target := height + sin(clock*3.4)*2.4
	if velocity.x and not flying:
		target += 3*cos(2*stride)
	if flying:
		target += 5 if velocity.y < 0 else -3
	pose = move_toward(pose,target,dt*340)
	queue_redraw()

func look_at_partner(partner,level: int,dt: float):
	var delta: Vector2 = partner.position-position
	var idle: bool = velocity.length()<1 and not airborne and remaining<=0
	var look := Vector2.ZERO
	var preview := Vector2.ZERO
	if idle and absf(delta.y)>65 and absf(delta.x)<620:
		look = delta.normalized()*6-Vector2(facing*6,0)
		if level in [3,4] and delta.y>90 and absf(delta.x)<240 and arm==Vector2.ZERO and not crouched:
			var side := signf(delta.x)
			preview = Vector2(side*16,14)*(0.5+0.5*sin(clock*3))
	glance = glance.lerp(look,1-exp(-9*dt))
	reach_preview = reach_preview.lerp(preview,1-exp(-12*dt))

func _draw():
	var ink := Color("272b39")
	if remaining>0:
		var block := StyleBoxFlat.new()
		block.bg_color = tint
		block.set_corner_radius_all(21)
		draw_style_box(block,Rect2(-PLANK,-HEIGHT,PLANK*2,HEIGHT))
		draw_line(Vector2(-46,-72),Vector2(46,-72),Color(1,1,1,0.26),5,true)
		draw_line(Vector2(-46,-72),Vector2(-46+92*remaining/duration,-72),Color.WHITE,5,true)
		for side in [-1,1]:
			var eye := Vector2(side*13,-43)
			draw_line(eye-Vector2(5,0),eye+Vector2(5,0),ink,4,true)
		draw_arc(Vector2(0,-36),6,0.2,PI-0.2,12,ink,3,true)
		if arm!=Vector2.ZERO:
			draw_line(Vector2(0,-20),arm,tint,13,true)
			draw_circle(arm,8,tint)
		return
	var h := pose-squash
	var step := sin(stride)*9 if velocity.x else 0.0
	if airborne: step = 9.0*facing
	for side in [-1,1]:
		draw_circle(Vector2(side*(15+step),-9-maxf(0,step*side)),9,tint)
	var body := StyleBoxFlat.new()
	body.bg_color = tint
	body.set_corner_radius_all(24)
	draw_style_box(body,Rect2(-32-squash*0.38,-h,64+squash*0.76,h-12))
	for side in [-1,1]:
		var shoulder := Vector2(side*24,-h*0.42)
		var hand := Vector2(side*33-step,-h*0.37)
		if arm != Vector2.ZERO and side == (1 if arm.x>=0 else -1):
			hand = arm
		elif side*reach_preview.x>0:
			hand += reach_preview
		elif airborne:
			hand = Vector2(side*43,-h*0.64-velocity.y*0.022)
		draw_line(shoulder,hand,tint,13,true)
		draw_circle(hand,8,tint)
		var eye := Vector2(side*10+facing*6,-h*0.64)+glance
		if fmod(clock+(0.7 if prefix=="pink" else 0.0),3.6)<0.12:
			draw_line(eye-Vector2(4,0),eye+Vector2(4,0),ink,4,true)
		else:
			draw_circle(eye,4.5,ink)
	if energy<duration-0.001:
		draw_line(Vector2(-30,-h-13),Vector2(30,-h-13),Color("d9dbe1"),5)
		draw_line(Vector2(-30,-h-13),Vector2(-30+60*energy/duration,-h-13),tint,5)

# Guest renders authoritative poses without running a second physics simulation.
func pose_packet() -> Array:
	return [position, velocity, facing, crouched, remaining, duration, energy,
		wave_age, wave_timer, supported, arm, pose, squash, airborne, stride, clock]

func display_pose(packet: Array, weight: float):
	position = position.lerp(packet[0],weight)
	velocity = packet[1]
	facing = packet[2]
	set_crouch(packet[3])
	remaining = packet[4]
	duration = packet[5]
	energy = packet[6]
	wave_age = packet[7]
	wave_timer = packet[8]
	supported = packet[9]
	arm = arm.lerp(packet[10],weight) if packet[10]!=Vector2.ZERO else Vector2.ZERO
	pose = packet[11]
	squash = packet[12]
	airborne = packet[13]
	stride = packet[14]
	clock = packet[15]
	queue_redraw()
