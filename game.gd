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
@export_range(60,450) var rope_stiffness := 210.0
@export_range(2,40) var rope_damping := 17.0
const SPRING_HALF_WIDTH := 36.0
var spring_timers: Array[float] = []

# 地形依次是左、右、顶面、可选厚度。弹簧依次是中心、表面、玩家编号。
const LEVELS := [
	{"land":[[0,790,700],[790,1130,585],[1130,1920,700]],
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
	"spawn":[Vector2(770,435),Vector2(1220,755)],"goal":Vector2(1630,755)},
	{"land":[[0,680,650],[888,1032,340,30],[1300,1920,650]],
	"spawn":[Vector2(960,340),Vector2(500,650)],
	"goals":[Vector2(1445,650),Vector2(1740,650)]},
	{"land":[[0,600,700],[1260,1920,700]],"spawn":[Vector2(150,700),Vector2(340,700)],"goal":Vector2(1670,700)},
	{"land":[[0,580,700],[795,1400,700],[1590,1920,700]],"spawn":[Vector2(100,700),Vector2(485,700)],"goal":Vector2(1750,700)},
	{"land":[[0,1060,850],[1060,1920,450]],"spawn":[Vector2(425,850),Vector2(785,850)],"goal":Vector2(1640,450)},
	{"land":[[0,480,700],[920,1160,700],[1570,1920,700]],"spawn":[Vector2(120,700),Vector2(300,700)],"goal":Vector2(1730,700)},
	{"land":[[0,600,700],[1260,1920,700]],"spawn":[Vector2(140,700),Vector2(385,700)],"goal":Vector2(1690,700)}
]
const Interface = preload("res://interface.gd")
enum Mode { TITLE, SELECT, PLAY, PAUSE, FADE, LOBBY, CHOICE, CARD }
var album := preload("res://album.gd").new()
var lan := preload("res://lan.gd").new()
var mode := Mode.TITLE
var level := 0
var data: Dictionary
var world: Node2D
var world_width := 0.0
var actors: Array = []
var art := Art.new()
var overlay := Art.new()
var story := preload("res://story.gd").new()
var journey := preload("res://journey.gd").new()
var tab_held := false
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
var linked_time := 0.0
func reveal_duration() -> float:
	return 7.05 if level==12 else 2.1

var swung := false
var bridge: StaticBody2D
var goal_ready := false

func _ready():
	add_child(camera)
	add_child(art)
	add_child(journey)
	overlay.foreground = true
	overlay.z_index = 4
	add_child(overlay)
	story.z_index = 5
	add_child(story)
	add_child(ui)
	lan.name = "Lan"
	add_child(lan)
	album.name = "Album"
	add_child(album)
	title()

func title():
	lan.close()
	album.completed.clear()
	mode = Mode.TITLE
	story.hide()
	if world:
		world.free()
		world = null
	actors.clear()
	art.hide()
	overlay.hide()
	journey.hide()
	if album.cards.has_section("runs") or album.cards.has_section("quality_cards"):
		ui.menu(["开始","局域网双人","我们的收藏","退出"],[select_level,lobby,album.browse,get_tree().quit])
	else:
		ui.menu(["开始","局域网双人","退出"],[select_level,lobby,get_tree().quit])

	ui.note("等你回港",97,56)
	ui.note("灯塔熄了。雾里，还有一条船没回来。",193,29)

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
	story.last = 0
	album.new_run()
	var names := []
	var actions := []
	for i in LEVELS.size():
		names.append("%02d　%s" % [i+1,Art.LESSONS[i] if album.unlocked(i+1) else "· · ·"])
		actions.append(load_level.bind(i+1))
	ui.menu(names,actions)
	for i in ui.buttons.size():
		ui.buttons[i].position = Vector2(515+(i%2)*475,155+floori(i/2.0)*140)
	ui.note("初遇  01 – 07　　　　同行  08 – 12",65,36)
	ui.note("按住 H 查看操作　　Esc 暂停",1000,25)
	if lan.is_host():
		ui.note("小粉　·　WASD 移动与跳蹲　Q 奉献　E 钩锁　F 固定",2,28)

func controls() -> Array:
	var rows := ["A D  移动    W  跳    S  蹲下 / 伸手","← →  移动    ↑  跳    ↓  蹲下 / 伸手"]
	if level>=4:
		rows[0] += "    F  固定"
		rows[1] += "    /  固定"
	if level>=5:
		rows[0] += "    Q  冲击"
		rows[1] += "    ,  冲击"
	if level>=7:
		rows[0] += "    E  挂绳 / 松绳"
		rows[1] += "    .  挂绳 / 松绳"
	if level in [11,12]:
		for i in 2: rows[i] += "    Tab  视角"
	if lan.active(): return [rows[0]]
	return ["小粉    "+rows[0],"小蓝    "+rows[1]]

func draw_controls(layer: Node2D):
	var rows := controls()
	var top := camera.position-Vector2(0,460)
	layer.draw_rect(Rect2(top-Vector2(810,0),Vector2(1620,rows.size()*49+28)),Color(0.13,0.15,0.21,0.92))
	for i in rows.size():
		layer.draw_string(ui.font,top+Vector2(-800,48+i*49),rows[i],HORIZONTAL_ALIGNMENT_CENTER,1600,29,Color.WHITE)

func pause_game():
	mode = Mode.PAUSE
	ui.menu(["继续","回到标题" if not lan.active() else "离开房间"],[request_resume,title],true)
	ui.note("游戏中按住 H 查看操作",695,26)
	var rows := controls()
	for i in rows.size(): ui.note(rows[i],766+i*58,30)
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

func load_level(n: int):
	if world:
		world.free()
	level = n
	data = LEVELS[n-1]
	mode = Mode.PLAY
	helper = -1
	holder = -1
	swinger = -1
	linked_time = 0
	swung = false
	goal_ready = level not in [6,7,10,11,12]
	album.new_attempt()
	intro = 0
	fade = 0
	ui.begin()
	spring_timers.resize(data.get("springs",[]).size())
	spring_timers.fill(0.0)
	story.reset(n)
	story.show()
	art.show()
	overlay.show()
	journey.show()
	world = Node2D.new()
	add_child(world)
	world_width = 0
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
		a.energy = seconds
		a.z_index = 2
		world.add_child(a)
	journey.reset()
	follow()
	lan.start_round(n)

func open_bridge():
	if goal_ready: return
	goal_ready = true
	bridge = StaticBody2D.new()
	var surface := CollisionShape2D.new()
	surface.shape = RectangleShape2D.new()
	surface.shape.size = Vector2(268,26)
	bridge.position = Vector2(1166,468)
	bridge.add_child(surface)
	world.add_child(bridge)
	art.queue_redraw()
	overlay.queue_redraw()
	story.queue_redraw()

func follow():
	for i in 2:
		actors[i].look_at_partner(actors[1-i],level,get_physics_process_delta_time())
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
	overlay.queue_redraw()
	story.queue_redraw()

func at_goal(i: int) -> bool:
	var delta: Vector2 = actors[i].position - (data.goals[i] if data.has("goals") else data.goal)
	return absf(delta.x) <= 110 and absf(delta.y) < 1

func transition(target: int):
	if target==level+1:
		album.collect()
	if target==level+1 and not album.completed.has(level):
		album.completed.append(level)
	mode = Mode.FADE
	destination = target
	fade = 0

func _physics_process(dt):
	lan.tick(dt)
	var tab := Input.is_key_pressed(KEY_TAB)
	if tab and not tab_held and mode==Mode.PLAY and level in [11,12]:
		if lan.is_guest(): lan.request_view.rpc_id(1,lan.epoch,journey.revision)
		else: journey.change_view(journey.revision)
	tab_held = tab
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
		var delay := reveal_duration() + 2.4 if destination>level else 0.0
		art.queue_redraw()
		overlay.queue_redraw()
		story.queue_redraw()
		ui.veil.color.a = smoothstep(delay+0.05,delay+0.55,fade)
		if fade >= delay+0.55:
			if destination > LEVELS.size():
				album.finish()
				ui.panel.modulate.a = 0
				ui.panel.create_tween().tween_property(ui.panel,"modulate:a",1.0,0.45)
			else:
				load_level(destination)
		return
	if mode != Mode.PLAY:
		return
	for n in range(1,8):
		if Input.is_action_just_pressed("level_" + str(n)):
			load_level(n)
			return
	if Input.is_action_just_pressed("restart"):
		load_level(level)
		return
	actors[0].keys = lan.take_input() if lan.is_host() else Player.read_keys(lan.layout(0))
	actors[1].keys = Player.read_keys(lan.layout(1))
	for a in actors:
		if level<4: a.keys &= ~Player.LOCK
		if level<5: a.keys &= ~Player.WAVE
		if level<7: a.keys &= ~Player.HOOK
	intro += dt
	for j in spring_timers.size():
		spring_timers[j] = maxf(0.0,spring_timers[j]-dt)
	ui.veil.color.a = 1-smoothstep(0,0.55,intro)
	for a in actors:
		a.update_lock(dt,seconds,refill_seconds,helper<0)
		a.wave_timer = maxf(0,a.wave_timer-dt)
		a.wave_age += dt
	if helper >= 0:
		lift(dt)
	else:
		update_links()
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
			if a.position.y > 1165:
				transition(level)
				return
			if level==4:
				spring(i)
		if holder<0 and swinger<0:
			try_reach()
		if helper<0:
			hold_hands()
	if level>=8: journey.tick(dt)
	album.track(dt)
	story.advance(dt)
	for a in actors:
		a.animate(dt)
	if level == 1:
		var d: Vector2 = (actors[0].position - actors[1].position).abs()
		if d.x <= Player.HALF*2+0.5 and d.y <= 84.5:
			transition(2)
	elif level==7 and not goal_ready:
		if swung and actors[1].is_on_floor() and actors[1].position.x>=1300:
			open_bridge()
	elif not goal_ready and level==6:
		if holder>=0 and actors[1-holder].remaining>0 and actors[holder].position.y<550:
			linked_time += dt
			goal_ready = linked_time>=0.4-0.00001
		else:
			linked_time = 0
	elif goal_ready and at_goal(0) and at_goal(1):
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
		album.count_event("pull")
		low.position = landing
		high.arm = Vector2.ZERO
		low.arm = Vector2.ZERO
		helper = -1

func spring(i: int):
	var a = actors[i]
	if a.remaining>0 or not a.is_on_floor() or a.velocity.y<0:
		return
	for j in data.springs.size():
		var pad = data.springs[j]
		if i!=pad[2] or spring_timers[j]>0.00001:
			continue
		if absf(a.position.x-pad[0])<=SPRING_HALF_WIDTH and absf(a.position.y-pad[1])<1:
			spring_timers[j] = spring_cooldown
			a.set_crouch(false)
			a.impact(1300)
			a.velocity.y = -[center_launch,left_launch,right_launch][j]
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
	var hit: bool = distance<wave_radius and distance>0 and target.remaining<=0
	journey.emit_wave(i,hit)
	if not hit:
		return
	var impulse := offset.normalized()*wave_force*(1.0-distance/wave_radius)
	album.count_event("wave")
	apply_impulse(target,impulse)
	if source.remaining<=0 and recoil_ratio>0:
		apply_impulse(source,-impulse*recoil_ratio)

func apply_impulse(target,impulse: Vector2):
	target.impact(impulse.length())
	target.velocity += impulse
	target.momentum = true
	target.launched = true
	target.clear_head_jump()

func can_hook(i: int) -> bool:
	if level<7 or helper>=0 or holder>=0 or swinger>=0:
		return false
	var a = actors[i]
	var anchor = actors[1-i]
	return a.remaining<=0 and anchor.remaining>0 and a.position.distance_to(anchor.position)<=hook_range

func detach():
	var a = actors[swinger]
	a.momentum = not a.is_on_floor() and a.remaining<=0
	a.clear_head_jump()
	swinger = -1

func update_links():
	for a in actors:
		a.arm = Vector2.ZERO
	if holder>=0:
		var high = actors[holder]
		if high.remaining<=0 or not high.using(Player.DOWN):
			holder = -1
	if swinger>=0:
		if actors[swinger].using(Player.HOOK) or actors[1-swinger].remaining<=0 or actors[swinger].remaining>0:
			detach()
		return
	for i in 2:
		if actors[i].using(Player.HOOK) and can_hook(i):
			swinger = i
			if i==1: swung = true
			rope_length = actors[i].position.distance_to(actors[1-i].position)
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
		if holder<0 and absf(gap.x)<=58 and gap.y>=83 and gap.y<=154 and low.remaining<=0:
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
	a.velocity = a.velocity.limit_length(1900)
	if axis:
		a.facing = signi(int(axis))
	# Tension only: the spring never pushes the rider away from the anchor.
	var radial: Vector2 = a.position-anchor
	var normal := radial.normalized()
	var extension := radial.length()-rope_length
	if extension>0:
		var outward: float = a.velocity.dot(normal)
		var tension := maxf(0,rope_stiffness*extension+rope_damping*outward)
		a.velocity -= normal*tension*dt
	# A safety stop for extreme impulses, outside the normal spring travel.
	var predicted: Vector2 = radial+a.velocity*dt
	var limit := rope_length*1.30
	if predicted.length()>limit:
		a.velocity = (predicted.limit_length(limit)-radial)/dt
	a.move_and_slide()
	if a.is_on_floor() and not grounded:
		detach()
