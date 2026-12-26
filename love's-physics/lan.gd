extends Node

const Player = preload("res://player.gd")
const VERSION := 20 + Maps.VERSION*1000
const Maps = preload('res://map_format.gd')
enum Role { OFFLINE, HOST, GUEST }
var role := Role.OFFLINE
var peer: ENetMultiplayerPeer
var partner := 0
var epoch := 0
var loading := false
var timeout := 0.0
var silence := 0.0
var host_done := false
var guest_done := false
var held := 0
var edges := 0
var frame := 0
var last_frame := -1
var last_input := -1
var pending: Array = []
var samples: Array = []
var smooth_steps := 0
var pause_request := -1
var restart := false
@onready var game = get_parent()

func _ready():
	multiplayer.peer_connected.connect(on_peer)
	multiplayer.peer_disconnected.connect(on_left)
	multiplayer.connection_failed.connect(on_failure)
	multiplayer.server_disconnected.connect(on_failure)
	# Snapshots are sampled after the parent's physics step.
	process_physics_priority = 10

func active() -> bool:
	return role!=Role.OFFLINE

func is_guest() -> bool:
	return role==Role.GUEST

func is_host() -> bool:
	return role==Role.HOST

func reset_controls():
	host_done = false
	guest_done = false
	held = 0
	edges = 0
	silence = 0
	restart = false
	pause_request = -1
	last_input = -1
	last_frame = -1
	pending.clear()
	samples.clear()
	smooth_steps = 0

func close():
	if not active():
		return
	role = Role.OFFLINE
	partner = 0
	epoch = 0
	loading = false
	timeout = 0
	reset_controls()
	peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	peer = null

func host():
	if active(): return
	peer = ENetMultiplayerPeer.new()
	if peer.create_server(game.lan_port,1)!=OK:
		game.lobby("无法创建房间，请检查 UDP "+str(game.lan_port)+" 端口是否已占用")
		return
	role = Role.HOST
	multiplayer.multiplayer_peer = peer
	var ips := PackedStringArray()
	for ip in IP.get_local_addresses():
		if "." in ip and ":" not in ip and not ip.begins_with("127.") and not ip.begins_with("169.254."):
			ips.append(ip)
	if ips.is_empty(): ips.append("127.0.0.1（仅本机）")
	game.waiting("等待小蓝加入 · 你是小粉\n房主地址　"+"　".join(ips.slice(0,4)))

func join(ip: String):
	if active(): return
	if not ip.is_valid_ip_address() or ":" in ip:
		game.lobby("请输入房主的 IPv4 地址")
		return
	peer = ENetMultiplayerPeer.new()
	if peer.create_client(ip,game.lan_port)!=OK:
		game.lobby("无法连接，请检查地址和网络")
		return
	role = Role.GUEST
	timeout = game.connect_timeout
	multiplayer.multiplayer_peer = peer
	game.waiting("正在连接 "+ip)

func on_peer(id: int):
	if is_host():
		partner = id
		timeout = game.ready_timeout
	elif is_guest() and id==1:
		partner = 1
		hello.rpc_id(1,VERSION)

func on_left(id: int):
	if is_host() and id==partner:
		on_failure()

func on_failure():
	if active():
		partner = 0
		game.lost_connection.call_deferred("连接已断开，请检查房间与网络后重新连接")

func from_guest() -> bool:
	return is_host() and partner>1 and multiplayer.get_remote_sender_id()==partner

@rpc("any_peer","call_remote","reliable")
func hello(version: int):
	if not from_guest() or game.mode!=game.Mode.LOBBY: return
	if version!=VERSION:
		game.lost_connection("版本不一致，请使用同一份工程")
		return
	timeout = 0
	welcome.rpc_id(partner)
	game.select_level()

@rpc("authority","call_remote","reliable")
func welcome():
	if is_guest():
		timeout = 0
		game.waiting("已加入 · 你是小蓝，等待小粉选关\n两套键位均可用，按 "+game.prefs.caption("show_keys")+" 查看操作")

func round_source(n: int) -> Dictionary:
	if n!=0: return {"source":""}
	var source := Maps.encode(game.custom.items,game.custom.extent,game.custom.theme,game.custom.floating,game.custom.bg)
	var doc := Maps.decode(source)
	if doc.has("error"): return {"error":"地图格式检查失败："+doc.error}
	var error := Maps.check(doc.items,doc.floating)
	if not error.is_empty(): return {"error":"地图可玩性检查失败："+error}
	# Serialize the validated document so both peers load identical defaults.
	return {"source":Maps.encode(doc.items,doc.extent,doc.theme,doc.floating,doc.bg)}

func start_round(n: int):
	if not is_host() or partner<=1: return
	var payload := round_source(n)
	if payload.has("error"):
		loading = false
		reject_screen("房主地图无法发送："+payload.error)
		return
	epoch += 1
	reset_controls()
	loading = true
	timeout = game.ready_timeout
	begin.rpc_id(partner,epoch,n,game.mode==game.Mode.OPENING,payload.source,game.chapter,game.crystals)
	game.achievements.receive.rpc_id(partner,epoch,game.achievements.unlocked.keys(),true)
	game.stats.sync(true)

func reject_screen(reason: String):
	loading = false
	timeout = 0
	game.opening.hide()
	if game.world: game.world.hide()
	game.art.hide()
	game.mode = game.Mode.SELECT if is_host() else game.Mode.LOBBY
	if is_host():
		game.ui.menu(["重新选关","离开房间"],[game.select_level,game.title])
	else:
		game.ui.menu(["离开房间"],[game.title])
	game.ui.note(reason,170,26)

@rpc("any_peer","call_remote","reliable")
func reject_map(number: int,reason: String):
	if not from_guest() or number!=epoch: return
	reject_screen("客机无法加载房主地图："+reason.left(180))

func return_to_maps():
	if is_host() and partner>1:
		wait_for_map.rpc_id(partner,epoch)

@rpc("authority","call_remote","reliable")
func wait_for_map(number: int):
	if is_guest() and epoch==number:
		reset_controls()
		game.world.hide()
		game.art.hide()
		game.waiting("等待小粉再次选关")

@rpc("authority","call_remote","reliable")
func begin(number: int,n: int,story: bool,source: String,chapter: int,mask: int):
	if not is_guest() or number<=epoch or n<0 or n>game.LEVELS.size(): return
	epoch = number
	reset_controls()
	if n==0:
		var doc := Maps.decode(source)
		var problem: String = doc.get("error","")
		if problem.is_empty(): problem = Maps.check(doc.items,doc.floating)
		if not problem.is_empty():
			reject_map.rpc_id(1,epoch,problem)
			reject_screen("房主地图加载失败："+problem+"。请确认双方使用同一版本工程。")
			return
		if chapter in range(1,9):
			game.custom = Maps.build(doc.items,doc.extent,doc.theme,doc.floating,doc.bg)
			game.custom.chapter = chapter
			game.load_level(0,false,story)
		else: game.start_custom(doc.items,doc.extent,doc.theme,false,doc.floating,doc.bg)
		game.crystals = mask
	else: game.load_level(n,false,story)
	ready_for_play.rpc_id(1,epoch)

@rpc("any_peer","call_remote","reliable")
func ready_for_play(number: int):
	if from_guest() and epoch==number:
		loading = false
		timeout = 0

# Each client owns its comic timing. Only the phase barriers travel over ENet.
func opening_done(phase: int):
	if not active():
		game.opening.enter_phase(phase+1)
	elif is_guest():
		finished_phase.rpc_id(1,epoch,phase)
	else:
		host_done = true
		check_phase(phase)

@rpc("any_peer","call_remote","reliable")
func finished_phase(number: int,phase: int):
	if not from_guest() or epoch!=number or game.mode!=game.Mode.OPENING or game.opening.phase!=phase: return
	guest_done = true
	check_phase(phase)

func check_phase(phase: int):
	if not host_done or not guest_done: return
	host_done = false
	guest_done = false
	next_phase.rpc_id(partner,epoch,phase+1)
	game.opening.enter_phase(phase+1)

@rpc("authority","call_remote","reliable")
func next_phase(number: int,phase: int):
	if is_guest() and epoch==number and game.mode==game.Mode.OPENING and phase==game.opening.phase+1:
		game.opening.enter_phase(phase)

func tick(dt: float):
	if not active(): return
	frame += 1
	if timeout>0:
		timeout -= dt
		if timeout<=0:
			game.lost_connection("连接超时，请检查地址、网络及 UDP "+str(game.lan_port))
			return
	if not is_host() or loading: return
	silence += dt
	if silence>game.input_timeout: held = 0
	if restart and game.mode in [game.Mode.PLAY,game.Mode.PAUSE]:
		game.load_level(game.level)
		return
	if pause_request==1 and game.mode==game.Mode.PLAY:
		game.pause_game()
	elif pause_request==0 and game.mode==game.Mode.PAUSE:
		game.resume()
	pause_request = -1

func guest_controls():
	if partner!=1: return
	if Input.is_action_just_pressed("pause_game") and game.mode!=game.Mode.FADE:
		request_pause(game.mode==game.Mode.PLAY)
	if game.mode==game.Mode.PLAY:
		var keys := Player.read_network_keys()
		var next := keys & Player.HELD
		if frame%2==0 or next!=held:
			held = next
			direction.rpc_id(1,epoch,frame,held)
		if keys & Player.EDGES:
			press.rpc_id(1,epoch,frame,keys)
	# Pace incoming pairs on the physics clock. A packet arriving one tick
	# early no longer replaces an interpolation that is still in progress.
	if not samples.is_empty() and (smooth_steps==0 or samples.size()>2):
		var sample: Array = samples.pop_front()
		apply_sample(sample[0],sample[1],sample[2],sample[3])
	if smooth_steps>0:
		for i in 2:
			game.actors[i].display_pose(pending[i],1.0/smooth_steps)
		smooth_steps -= 1
		game.follow()

func request_retry():
	if partner==1: command.rpc_id(1,epoch,2)

func request_pause(value: bool):
	command.rpc_id(1,epoch,int(value))

@rpc("any_peer","call_remote","reliable")
func command(number: int,value: int):
	if not from_guest() or loading or epoch!=number: return
	if value==2 and game.mode in [game.Mode.PLAY,game.Mode.PAUSE]:
		restart = true
	elif value in [0,1]:
		pause_request = value

func sync_pause(value: bool):
	if value: game.stats.flush()
	if is_host() and partner>1:
		held = 0
		edges = 0
		show_pause.rpc_id(partner,epoch,value)

@rpc("authority","call_remote","reliable")
func show_pause(number: int,value: bool):
	if not is_guest() or epoch!=number: return
	if value: game.pause_game()
	else: game.resume()

func accept_input(number: int) -> bool:
	return from_guest() and not loading and epoch==number and game.mode==game.Mode.PLAY

@rpc("any_peer","call_remote","unreliable_ordered",1)
func direction(number: int,seq: int,mask: int):
	if not accept_input(number) or seq<=last_input: return
	last_input = seq
	held = mask & Player.HELD
	silence = 0

@rpc("any_peer","call_remote","reliable")
func press(number: int,seq: int,mask: int):
	if not accept_input(number): return
	edges |= mask & Player.EDGES
	if seq>=last_input:
		held = mask & Player.HELD
		last_input = seq
		silence = 0

func take_input() -> int:
	var value := held | edges
	edges = 0
	return value

func _physics_process(_dt):
	if not is_host() or partner<=1 or loading or frame%2!=0: return
	if game.mode not in [game.Mode.PLAY,game.Mode.FADE,game.Mode.PAUSE]: return
	var state := [game.helper,game.holder,game.swinger,game.rope_length,game.linked_time,
		game.goal_ready,PackedFloat32Array(game.spring_timers),game.art.fades,game.ui.veil.color.a,
		game.mode==game.Mode.FADE,game.original_rope,game.checkpoint,game.crystals,game.touches.duplicate(),game.fixed_anchor,game.ropes.duplicate(true),game.dying,game.death_time,game.collapsing.map(func(t): return [t.down,t.time,t.fall_age]),game.distance_boards.map(func(t): return t.active)]
	snapshot.rpc_id(partner,epoch,frame,state,game.actors[0].pose_packet(),game.actors[1].pose_packet())

@rpc("authority","call_remote","unreliable_ordered",2)
func snapshot(number: int,seq: int,state: Array,blue: Array,pink: Array):
	if game.mode not in [game.Mode.PLAY,game.Mode.PAUSE,game.Mode.FADE]: return
	if not is_guest() or epoch!=number or seq<=last_frame or game.actors.size()!=2: return
	var steps := 1 if last_frame<0 or game.mode==game.Mode.PAUSE else 2
	last_frame = seq
	if steps==1 or state[9]:
		samples.clear()
		apply_sample(state,blue,pink,steps)
	else:
		samples.append([state,blue,pink,steps])
		if samples.size()>3: samples.pop_front()

func apply_sample(state: Array,blue: Array,pink: Array,steps: int):
	smooth_steps = steps
	game.helper = state[0]
	game.holder = state[1]
	game.swinger = state[2]
	game.rope_length = state[3]
	game.original_rope = state[10]
	game.checkpoint = state[11]
	game.collect(state[12])
	game.touches = state[13]
	game.fixed_anchor = state[14]
	game.ropes = state[15]
	game.dying = state[16]
	game.death_time = state[17]
	for i in mini(game.distance_boards.size(),state[19].size()): game.distance_boards[i].active = state[19][i]
	for i in mini(game.collapsing.size(),state[18].size()):
		game.collapsing[i].down = state[18][i][0]
		game.collapsing[i].time = state[18][i][1]
		game.collapsing[i].fall_age = state[18][i][2]
	for a in game.actors: a.visible = not game.dying
	game.linked_time = state[4]
	game.goal_ready = state[5]
	game.spring_timers.assign(Array(state[6]))
	game.art.fades = state[7]
	game.ui.veil.color = Color(0,0,0,state[8])
	if state[9]: game.mode = game.Mode.FADE
	pending = [blue,pink]
