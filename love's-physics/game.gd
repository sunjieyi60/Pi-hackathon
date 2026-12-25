extends Node2D

const Player = preload("res://player.gd")
const Art = preload("res://art.gd")
const BLUE := Color("4389f9")
const PINK := Color("ff648a")
## 水平速度，像素/秒
@export var speed := 450.0
## 起跳速度，像素/秒
@export var jump := 845.0
## 重力，像素/秒²
@export var gravity := 2100.0
## 下落速度上限，像素/秒
@export var terminal := 1250.0
## 固化时长，秒
@export_range(0.5,15,0.1) var seconds := 6.0
@export var crouch_speed := 175.0
## 台沿向下最大拉取距离（脚底高度差）
@export var reach_height := 138.0
@export var reach_width := 124.0
@export var pull_seconds := 0.56

## 从空槽恢复至满槽所需秒数
@export_range(1,30,0.5) var refill_seconds := 9.0
## 弹簧竖直初速度（像素/秒）
@export var center_launch := 1250.0
@export var left_launch := 1390.0
@export var right_launch := 1630.0

## 每个弹簧从弹起到下次可触发的间隔（秒）
@export_range(0.1,5.0,0.05) var spring_cooldown := 0.5
## 奉献冲击波半径（像素）、中心速度增量（像素/秒）
@export var wave_radius := 430.0
@export var wave_force := 1750.0
## 命中时施放者反向速度增量与目标速度增量的比值
@export_range(0,1,0.05) var recoil_ratio := 0.5
@export var wave_cooldown := 0.5
## 最大钩锁距离（像素）、摆荡输入加速度（像素/秒²）
@export var hook_range := 530.0
@export var swing_accel := 1250.0
## 支点收放绳速度（像素/秒）和最短绳长（像素）
@export_range(40,800,10) var reel_speed := 240.0
@export_range(108,300,1) var min_rope := 112.0
# Extra tuning values used by the player, editor and network.
var head_buffer := 0.12
var head_grace := 0.10
var loaded_ratio := 0.3333333333333333
var air_control := 1550.0
var air_drag := 180.0
var land_brake := 2400.0
var lock_min_energy := 0.25
var hold_width := 58.0
var hold_height := 154.0
var link_seconds := 0.4
var swing_limit := 1900.0
var fade_seconds := 0.55
var hint_rate := 3.5
var stride_rate := 16.0
var idle_rate := 3.4
var idle_amplitude := 2.4
var pose_speed := 340.0
var editor_snap := 20
var editor_grid := 40
var editor_zoom := 1.2
var editor_history := 100
var lan_port := 24567
var connect_timeout := 10.0
var ready_timeout := 8.0
var input_timeout := 0.2
const SPRING_HALF_WIDTH := 36.0
var spring_timers: Array[float] = []

# 地形依次是左、右、顶面、可选厚度。弹簧依次是中心、表面、玩家编号。
const LEVELS := [
	{"land":[[0,790,700],[790,1130,585],[1130,1920,700],
		[370,595,360,280],[1325,1550,360,280]],
	"spawn":[Vector2(160,700),Vector2(1760,700)]},
	{"land":[[0,1060,810],[1060,1920,590]],
	"spawn":[Vector2(610,810),Vector2(310,810)],
	"goals":[Vector2(942,810),Vector2(1580,590)]},
	{"land":[[0,1060,810],[1060,2140,590]],
	"spawn":[Vector2(640,810),Vector2(330,810)],"goal":Vector2(1720,590)},
	{"land":[[0,610,395],[610,850,955],[850,1070,840],[1070,1310,955],[1310,1920,395]],
	"spawn":[Vector2(1570,395),Vector2(1130,955)],"goal":Vector2(240,395),
	"springs":[[960,840,1],[675,955,1],[1245,955,0]]},
	{"land":[[0,1060,850],[1060,1920,450]],
	"spawn":[Vector2(425,850),Vector2(785,850)],
	"goals":[Vector2(1470,450),Vector2(785,850)]},
	{"land":[[0,255,595],[385,840,435,38],[255,1920,755]],
	"spawn":[Vector2(1220,755),Vector2(770,435)],"goal":Vector2(1630,755)},
	{"land":[[0,680,650],[888,1032,340,30],[1300,1920,650]],
	"spawn":[Vector2(960,340),Vector2(500,650)],
	"goals":[Vector2(960,340),Vector2(1610,650)]}
]
const Interface = preload("res://interface.gd")
enum Mode { TITLE, SELECT, PLAY, PAUSE, FADE, LOBBY, CHOICE, CARD, EDITOR }
const Maps = preload('res://map_format.gd')
var editor := preload('res://map_editor.gd').new()
var custom := {}
var album := preload("res://album.gd").new()
var lan := preload("res://lan.gd").new()
var mode := Mode.TITLE
var level := 0
var data: Dictionary
var world: Node2D
var world_width := 0.0
var actors: Array = []
var art := Art.new()
var camera := Camera2D.new()
var ui := Interface.new()
var intro := 0.0
var fade := 0.0
var destination := 0
var helper := -1
var pull_time := 0.0
var origin: Vector2
var landing: Vector2
var brace: Vector2
var holder := -1
var swinger := -1
var rope_length := 0.0
var original_rope := 0.0
var linked_time := 0.0
var goal_ready := false

func _ready():
	preload("res://tuning.gd").load_settings(self)
	add_child(camera)
	add_child(art)
	add_child(ui)
	ui.add_child(editor)
	lan.name = "Lan"
	add_child(lan)
	album.name = "Album"
	add_child(album)
	title()

func title():
	lan.close()
	editor.hide()
	album.completed.clear()
	mode = Mode.TITLE
	if world:
		world.free()
		world = null
	actors.clear()
	art.hide()
	if album.cards.has_section("runs") and not album.cards.get_section_keys("runs").is_empty():
		ui.menu(["开始","局域网双人","我们的收藏","地图编辑器","退出"],[select_level,lobby,album.browse,editor.enter,get_tree().quit])
	else:
		ui.menu(["开始","局域网双人","地图编辑器","退出"],[select_level,lobby,editor.enter,get_tree().quit])

func lobby(message := ""):
	lan.close()
	mode = Mode.LOBBY
	ui.room(message,lan.host,lan.join,title)

func waiting(message: String):
	mode = Mode.LOBBY
	ui.menu(["取消"],[lobby])
	ui.note(message,215,34)

func lost_connection(message: String):
	title()
	lobby(message)

func select_level():
	mode = Mode.SELECT
	var names := []
	var actions := []
	for i in LEVELS.size():
		names.append("%02d" % (i+1))
		actions.append(load_level.bind(i+1))
	ui.menu(names,actions)
	ui.add_button("自制地图",editor.browse,489)
	ui.buttons[-1].position.x = 1270
	if lan.is_host():
		ui.note("已连接 · 你是小粉　请选择关卡",2,28)

func pause_game():
	mode = Mode.PAUSE
	ui.menu(["继续","回到标题" if not lan.active() else "离开房间"],[request_resume,title],true)
	if level==0 and editor.testing:
		ui.menu(["继续","返回编辑器"],[request_resume,editor.enter],true)
	elif level==0 and not lan.active():
		ui.menu(["继续","自制地图","回到标题"],[request_resume,editor.browse,title],true)
	if lan.active() and lan.partner>0:
		var link = lan.peer.get_peer(lan.partner)
		if link:
			var ping = link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
			ui.note(("房主 · 小粉" if lan.is_host() else "客人 · 小蓝")+"　　往返延迟 %d ms" % ping,285,32)
	lan.sync_pause(true)

func request_resume():
	if lan.is_guest():
		lan.request_pause(false)
	else:
		resume()

func resume():
	ui.clear_menu()
	mode = Mode.PLAY
	lan.sync_pause(false)

func start_custom(items: Array,extent := Maps.DEFAULT_SIZE):
	custom = Maps.build(items,extent)
	load_level(0)

func load_level(n: int):
	if world:
		world.free()
	level = n
	data = custom if n==0 else LEVELS[n-1]
	mode = Mode.PLAY
	helper = -1
	holder = -1
	swinger = -1
	reset_rope()
	linked_time = 0
	goal_ready = level!=6
	intro = 0
	fade = 0
	ui.begin()
	spring_timers.resize(data.get("springs",[]).size())
	spring_timers.fill(0.0)
	art.reset()
	art.show()
	world = Node2D.new()
	add_child(world)
	world_width = data.extent.x if level==0 else 0
	for p in data.land:
		world_width = maxf(world_width,p[1])
		var floor_body := StaticBody2D.new()
		floor_body.collision_layer = 1
		floor_body.collision_mask = 0
		var shape := CollisionShape2D.new()
		shape.shape = RectangleShape2D.new()
		var depth: float = p[3] if p.size()>3 else 900
		shape.shape.size = Vector2(p[1]-p[0],depth)
		shape.position = Vector2((p[0]+p[1])*0.5,p[2]+depth/2)
		floor_body.add_child(shape)
		world.add_child(floor_body)
	actors = [Player.new("blue",BLUE,data.spawn[0]),Player.new("pink",PINK,data.spawn[1])]
	for a in actors:
		a.tuning = self
		a.energy = seconds
		world.add_child(a)
	follow()
	lan.start_round(n)

func follow():
	if level==0:
		var a: Vector2 = actors[0].position
		var b: Vector2 = actors[1].position
		var span := (a-b).abs()+Vector2(240,320)
		var factor := maxf(1.0,maxf(span.x/1920.0,span.y/1080.0))
		var half := Vector2(960,540)*factor
		var center := (a+b)*0.5-Vector2(0,50)
		for axis in 2:
			var edge: float = data.extent[axis]
			center[axis] = edge*0.5 if edge<=half[axis]*2 else clampf(center[axis],half[axis],edge-half[axis])
		camera.zoom = Vector2.ONE/factor
		center.y = minf(center.y,minf(a.y,b.y)+half.y-135)
		camera.position = center.round()
		camera.force_update_scroll()
		art.queue_redraw()
		return
	var left := minf(actors[0].position.x,actors[1].position.x)
	var right := maxf(actors[0].position.x,actors[1].position.x)
	var half_width := maxf(960, (right-left)*0.5 + 110)
	camera.zoom = Vector2.ONE * (960.0 / half_width)
	var center := clampf(right - 610, right - half_width + 110, left + half_width - 110)
	if half_width == 960:
		center = clampf(center,960,world_width-960)
	camera.position = Vector2(round(center),540)
	camera.force_update_scroll()
	art.queue_redraw()

func at_goal(i: int) -> bool:
	var delta: Vector2 = actors[i].position - (data.goals[i] if data.has("goals") else data.goal)
	return absf(delta.x) <= 110 and absf(delta.y) < 1

func transition(target: int):
	if level!=0 and target==level+1 and not album.completed.has(level):
		album.completed.append(level)
	mode = Mode.FADE
	destination = target
	fade = 0

func _physics_process(dt):
	lan.tick(dt)
	if mode==Mode.EDITOR:
		if Input.is_action_just_pressed("pause_game"): editor.cancel()
		return
	if mode==Mode.CHOICE:
		album.tick()
		return
	if lan.is_guest() and mode in [Mode.PLAY,Mode.PAUSE,Mode.FADE]:
		lan.guest_controls()
		return
	if lan.loading:
		return
	if mode==Mode.TITLE and Input.is_key_pressed(KEY_L):
		lobby()
		return
	if Input.is_action_just_pressed("pause_game"):
		match mode:
			Mode.SELECT, Mode.LOBBY, Mode.CARD: title()
			Mode.PLAY: pause_game()
			Mode.PAUSE: resume()
		return
	if mode == Mode.FADE:
		fade += dt
		ui.veil.color.a = smoothstep(0.05,fade_seconds,fade)
		if fade >= fade_seconds:
			if level==0 and destination==1:
				if editor.testing: editor.enter("试玩成功　·　已返回编辑器")
				else:
					lan.return_to_maps()
					editor.browse()
			elif destination > LEVELS.size():
				album.finish()
				ui.panel.modulate.a = 0
				ui.panel.create_tween().tween_property(ui.panel,"modulate:a",1.0,0.45)
			else:
				load_level(destination)
		return
	if mode != Mode.PLAY:
		return
	for n in range(1,LEVELS.size()+1):
		if level!=0 and Input.is_action_just_pressed("level_" + str(n)):
			load_level(n)
			return
	if Input.is_action_just_pressed("restart"):
		load_level(level)
		return
	actors[0].keys = lan.take_input() if lan.is_host() else Player.read_keys("blue")
	actors[1].keys = Player.read_network_keys() if lan.is_host() else Player.read_keys("pink")
	intro += dt
	for j in spring_timers.size():
		spring_timers[j] = maxf(0.0,spring_timers[j]-dt)
	ui.veil.color.a = 1-smoothstep(0,fade_seconds,intro)
	for a in actors:
		a.update_lock(dt,seconds,refill_seconds,helper<0)
		a.wave_timer = maxf(0,a.wave_timer-dt)
		a.wave_age += dt
	if helper >= 0:
		lift(dt)
	else:
		update_links(dt)
		for i in 2:
			if actors[i].using(Player.WAVE):
				send_wave(i)
		# Resolve the lower body first, independent of colour.
		var lower := 0 if actors[0].position.y >= actors[1].position.y else 1
		for i in [lower,1-lower]:
			var a = actors[i]
			if holder>=0:
				continue
			if swinger==i:
				swing(dt)
			else:
				a.walk(dt,actors[1-i],speed,crouch_speed,gravity,jump,terminal)
			a.position.x = clampf(a.position.x,32,world_width-32)
			if a.position.y > (data.extent.y+85 if level==0 else 1165):
				transition(level)
				return
			if not spring_timers.is_empty():
				spring(i)
		if holder<0 and swinger<0:
			try_reach()
		if helper<0:
			hold_hands()
	if level==0:
		for i in 2:
			var a = actors[i]
			var body := Rect2(a.position-Vector2(Player.HALF,a.height),Vector2(2*Player.HALF,a.height))
			for spike in data.spikes:
				if Maps.hit(spike,i,body):
					transition(0)
					return
	art.update_hint(dt)
	for a in actors:
		a.animate(dt)
	if level == 1:
		var d: Vector2 = (actors[0].position - actors[1].position).abs()
		if d.x <= Player.HALF*2+0.5 and d.y <= 84.5:
			transition(2)
	elif not goal_ready:
		if holder>=0 and actors[1-holder].remaining>0 and actors[holder].position.y<550:
			linked_time += dt
			goal_ready = linked_time>=link_seconds-0.00001
		else:
			linked_time = 0
	elif at_goal(0) and at_goal(1):
		transition(level+1)
	follow()

func try_reach():
	for i in 2:
		var high = actors[i]
		var low = actors[1-i]
		high.arm = Vector2.ZERO
		if not high.crouched or not high.is_on_floor():
			continue
		var delta: Vector2 = low.position-high.position
		var side := signf(delta.x)
		if delta.y < 25:
			continue
		for p in data.land:
			var edge: float = p[1] if side > 0 else p[0]
			if absf(high.position.y-p[2])>1 or absf(high.position.x-edge)>72:
				continue
			if (low.position.x-edge)*side < Player.HALF-1:
				continue
			high.facing = int(side)
			high.arm = Vector2(edge-high.position.x+side*12,20+sin(high.clock*5)*4)
			if low.remaining>0 or delta.y>reach_height or absf(delta.x)>reach_width or absf(low.position.x-edge)>78:
				continue
			helper = i
			pull_time = 0
			origin = low.position
			brace = high.position
			landing = Vector2(edge-side*44,p[2])
			for a in actors:
				a.velocity = Vector2.ZERO
				a.supported = false
				a.clear_head_jump()
			low.set_crouch(false)
			return

func lift(dt):
	var high = actors[helper]
	var low = actors[1-helper]
	pull_time += dt
	var t := clampf(pull_time/maxf(0.1,pull_seconds),0,1)
	# Lift clear of the wall before moving onto the ledge.
	low.position.y = lerpf(origin.y,landing.y-22,smoothstep(0.08,0.72,t))+22*smoothstep(0.8,1,t)
	low.position.x = lerpf(origin.x,landing.x,smoothstep(0.72,1,t))
	high.position.x = lerpf(brace.x,landing.x-high.facing*77,smoothstep(0.06,0.76,t))
	var grip: Vector2 = (low.position-high.position)*0.5 + Vector2(0,-44)
	high.arm = high.arm.lerp(grip,smoothstep(0,0.12,t))
	low.arm = high.position+high.arm-low.position
	if t >= 1:
		low.position = landing
		high.arm = Vector2.ZERO
		low.arm = Vector2.ZERO
		helper = -1

# Saved maps keep stable preset IDs even when a designer retunes launch speeds.
func spring_speed(preset: int) -> float:
	return [center_launch,left_launch,right_launch][Maps.POWERS.find(preset)]

func spring(i: int):
	var a = actors[i]
	if a.remaining>0 or not a.is_on_floor() or a.velocity.y<0:
		return
	for j in data.springs.size():
		var pad = data.springs[j]
		if (pad[2]!=-1 and i!=pad[2]) or spring_timers[j]>0.00001:
			continue
		if absf(a.position.x-pad[0])<=SPRING_HALF_WIDTH and absf(a.position.y-pad[1])<1:
			spring_timers[j] = spring_cooldown
			a.set_crouch(false)
			a.velocity.y = -spring_speed(pad[3]) if pad.size()>3 else -[center_launch,left_launch,right_launch][j]
			a.launched = true
			return

func send_wave(i: int):
	var source = actors[i]
	var target = actors[1-i]
	if source.wave_timer>0.00001 or holder>=0:
		return
	source.wave_timer = wave_cooldown
	source.wave_age = 0
	var offset: Vector2 = target.position-source.position+Vector2(0,(source.height-target.height)/2)
	var distance := offset.length()
	if distance>=wave_radius or target.remaining>0:
		return
	var impulse := offset.normalized()*wave_force*(1.0-distance/wave_radius)
	apply_impulse(target,impulse)
	if source.remaining<=0 and recoil_ratio>0:
		apply_impulse(source,-impulse*recoil_ratio)

func apply_impulse(target,impulse: Vector2):
	target.velocity += impulse
	target.momentum = true
	target.launched = true
	target.clear_head_jump()

func can_hook(i: int) -> bool:
	if helper>=0 or holder>=0 or swinger>=0:
		return false
	var a = actors[i]
	var anchor = actors[1-i]
	return a.remaining<=0 and anchor.remaining>0 and a.position.distance_to(anchor.position)<=hook_range

func reset_rope():
	rope_length = 0
	original_rope = 0

func detach():
	var a = actors[swinger]
	a.momentum = not a.is_on_floor() and a.remaining<=0
	a.clear_head_jump()
	swinger = -1
	reset_rope()

func update_links(dt):
	for a in actors:
		a.arm = Vector2.ZERO
	if holder>=0:
		var high = actors[holder]
		if high.remaining<=0 or not high.using(Player.DOWN):
			holder = -1
	if swinger>=0:
		var anchor = actors[1-swinger]
		var release: bool = actors[swinger].using(Player.HOOK)
		var pull: bool = anchor.using(Player.REEL)
		if release or anchor.remaining<=0 or actors[swinger].remaining>0:
			detach()
			return
		var target := minf(min_rope,original_rope) if pull else original_rope
		rope_length = move_toward(rope_length,target,reel_speed*dt)
		return
	for i in 2:
		if actors[i].using(Player.HOOK) and can_hook(i):
			swinger = i
			rope_length = actors[i].position.distance_to(actors[1-i].position)
			original_rope = rope_length
			actors[i].clear_head_jump()
			return

func hold_hands():
	for i in 2:
		var high = actors[i]
		var low = actors[1-i]
		if high.remaining<=0 or not high.using(Player.DOWN):
			continue
		var gap: Vector2 = low.position-high.position
		var ray := PhysicsRayQueryParameters2D.create(high.position-Vector2(0,10),high.position+Vector2(0,58),1)
		if holder<0 and not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		high.arm = Vector2(high.facing*12,56)
		if holder<0 and absf(gap.x)<=hold_width and gap.y>=83 and gap.y<=hold_height and low.remaining<=0:
			if swinger>=0:
				detach()
			holder = i
			low.velocity = Vector2.ZERO
			low.momentum = false
			low.launched = false
			low.clear_head_jump()
		if holder==i:
			var grip := Vector2(gap.x*0.5,gap.y*0.5-37)
			high.arm = grip
			low.arm = grip-gap
			return

func swing(dt: float):
	var a = actors[swinger]
	var anchor: Vector2 = actors[1-swinger].position
	var axis: float = a.move_axis()
	var grounded: bool = a.is_on_floor()
	if grounded:
		a.velocity.x = axis*speed
		if a.using(Player.JUMP):
			a.velocity.y = -jump
	else:
		a.velocity.x += axis*swing_accel*dt
	a.velocity.y += gravity*dt
	a.velocity = a.velocity.limit_length(swing_limit)
	if axis:
		a.facing = signi(int(axis))
	# A slack rope exerts no force. Project only the excess radial motion.
	var predicted: Vector2 = a.position+a.velocity*dt-anchor
	if predicted.length()>rope_length:
		var allowed := predicted.limit_length(rope_length)
		a.velocity = (anchor+allowed-a.position)/dt
	a.move_and_slide()
	var radial: Vector2 = a.position-anchor
	# Do not accumulate impossible shortening when a solid blocks the pull.
	if radial.length()>rope_length:
		rope_length = minf(original_rope,radial.length())
	if radial.length()>=rope_length-0.1:
		var normal := radial.normalized()
		a.velocity -= normal*maxf(0,a.velocity.dot(normal))
	if a.is_on_floor() and not grounded:
		detach()
