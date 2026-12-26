extends Node

const Player = preload("res://player.gd")
const VERSION := 27
# Keep replay bounded even when the connection stalls (200 ms at 60 Hz).
const MAX_REPLAY := 12
const EDGE_ECHO := 3
enum Field {
	HELPER, HOLDER, LINKED, GOAL, SPRINGS, VEIL, FLAG, CRYSTALS, TOUCHES,
	FADING, ROPES, DYING, DEATH_TIME, COLLAPSE, DISTANCE, LIFT, CARGO
}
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
var history: Array = []
var last_press := {}
var echo_frame := -1
var echo_mask := 0
var consumed := -1
var stream := 0
var predicted := false
var stale_ticks := 0
var offsets := [Vector2.ZERO,Vector2.ZERO]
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
	stream = 0
	reset_prediction()

func reset_prediction():
	pending.clear()
	history.clear()
	echo_frame = -1
	echo_mask = 0
	last_press.clear()
	consumed = -1
	predicted = false
	stale_ticks = 0
	offsets.fill(Vector2.ZERO)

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
	var source := Maps.encode(game.custom.items,game.custom.extent,game.custom.theme,game.custom.floating,game.custom.bg,game.custom.get("narration",{}))
	var doc := Maps.decode(source)
	if doc.has("error"): return {"error":"地图格式检查失败："+doc.error}
	var error := Maps.check(doc.items,doc.floating)
	if not error.is_empty(): return {"error":"地图可玩性检查失败："+error}
	# Serialize the validated document so both peers load identical defaults.
	return {"source":Maps.encode(doc.items,doc.extent,doc.theme,doc.floating,doc.bg,doc.narration)}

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
	begin.rpc_id(partner,epoch,n,false,payload.source,game.chapter,game.crystals)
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
			game.custom.narration = doc.narration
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

func guest_controls(dt: float):
	if partner!=1: return
	if Input.is_action_just_pressed("pause_game") and game.mode!=game.Mode.FADE:
		request_pause(game.mode==game.Mode.PLAY)
	var playing: bool = game.mode==game.Mode.PLAY and (pending.is_empty() or not pending[0][Field.FADING])
	var keys := 0
	if playing:
		keys = Player.read_network_keys()
		held = keys & Player.HELD
		if keys & Player.EDGES:
			echo_frame = frame
			echo_mask = keys & Player.EDGES
			press.rpc_id(1,epoch,stream,frame,keys)
		# Echo recent taps on the movement channel so a retransmit on the
		# reliable channel doesn't stall a jump or delay a rope release.
		if frame-echo_frame>EDGE_ECHO: echo_mask = 0
		direction.rpc_id(1,epoch,stream,frame,held,echo_frame,echo_mask)
		peer.host.flush()
	reconcile(dt,keys,playing)

func simulate(dt: float,keys: int):
	game.actors[0].keys = keys
	game.actors[1].keys &= Player.HELD
	game.step_motion(dt,true)
	for actor in game.actors: actor.animate(dt)

func reconcile(dt: float,keys: int,playing: bool):
	# Undo the previous render correction before doing any physics.
	var shown := [game.actors[0].position,game.actors[1].position]
	for i in 2: game.actors[i].position -= offsets[i]
	stale_ticks += 1
	if not pending.is_empty():
		stale_ticks = 0
		var ack: int = pending[3]
		apply_sample(pending[0],pending[1],pending[2])
		pending.clear()
		while not history.is_empty() and history.front()[0]<=ack:
			history.pop_front()
		if playing:
			for input in history:
				simulate(dt,input[1])
		else:
			history.clear()
		# Compare at the same input tick, before integrating the new input.
		# Large relocations and transitions must never glide across the map.
		for i in 2:
			var error: Vector2 = shown[i]-game.actors[i].position
			offsets[i] = error if predicted and playing and error.length()<150 else Vector2.ZERO
		predicted = playing
	if playing:
		if predicted and stale_ticks<MAX_REPLAY:
			simulate(dt,keys)
		history.append([frame,keys])
		if history.size()>MAX_REPLAY: history.pop_front()
	for i in 2:
		offsets[i] *= exp(-dt*(24.0 if i==0 else 16.0))
		if offsets[i].length_squared()<0.01: offsets[i] = Vector2.ZERO
		game.actors[i].position += offsets[i]
	if playing: game.art.update_hint(dt)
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
		stream += 1
		show_pause.rpc_id(partner,epoch,stream,value)

@rpc("authority","call_remote","reliable")
func show_pause(number: int,generation: int,value: bool):
	if not is_guest() or epoch!=number: return
	stream = generation
	reset_prediction()
	if value: game.pause_game()
	else: game.resume()

func accept_input(number: int,generation: int) -> bool:
	return from_guest() and not loading and epoch==number and generation==stream and game.mode==game.Mode.PLAY

func receive_input(seq: int,mask: int,tap: int,buttons: int):
	# Reliable and movement channels can arrive in opposite order. A newer
	# hook, for example, must not suppress a delayed jump on a different key.
	if buttons and tap>=0 and tap<=seq:
		for bit in [Player.JUMP,Player.LOCK,Player.WAVE,Player.HOOK]:
			if buttons & bit and tap>last_press.get(bit,-1):
				last_press[bit] = tap
				edges |= bit
	if seq>last_input:
		last_input = seq
		held = mask & Player.HELD
		silence = 0

@rpc("any_peer","call_remote","unreliable_ordered",1)
func direction(number: int,generation: int,seq: int,mask: int,tap: int,buttons: int):
	if accept_input(number,generation):
		receive_input(seq,mask,tap,buttons)

@rpc("any_peer","call_remote","reliable")
func press(number: int,generation: int,seq: int,mask: int):
	if accept_input(number,generation):
		receive_input(seq,mask,seq,mask & Player.EDGES)

func take_input() -> int:
	consumed = last_input
	var value := held | edges
	edges = 0
	return value

func _physics_process(_dt):
	if not is_host() or partner<=1 or loading: return
	if game.mode not in [game.Mode.PLAY,game.Mode.FADE,game.Mode.PAUSE]: return
	if game.mode==game.Mode.PAUSE and frame%6!=0: return
	var boards := PackedFloat32Array()
	for tile in game.collapsing:
		boards.append(1.0 if tile.down else 0.0)
		boards.append(tile.time)
		boards.append(tile.fall_age)
	var active_boards := PackedByteArray()
	for tile in game.distance_boards: active_boards.append(int(tile.active))
	var lift := [game.pull_time,game.origin,game.brace,game.landing] if game.helper>=0 else []
	var state := [game.helper,game.holder,game.linked_time,game.goal_ready,
		PackedFloat32Array(game.spring_timers),game.ui.veil.color.a,
		game.checkpoint,game.crystals,game.touches,game.mode==game.Mode.FADE,
		game.ropes,game.dying,game.death_time,boards,active_boards,lift,game.cargo.packet()]
	snapshot.rpc_id(partner,epoch,stream,frame,consumed,state,game.actors[0].pose_packet(),game.actors[1].pose_packet())
	peer.host.flush()

@rpc("authority","call_remote","unreliable_ordered",2)
func snapshot(number: int,generation: int,seq: int,ack: int,state: Array,blue: Array,pink: Array):
	if game.mode not in [game.Mode.PLAY,game.Mode.PAUSE,game.Mode.FADE]: return
	if not is_guest() or epoch!=number or stream!=generation or seq<=last_frame or game.actors.size()!=2: return
	last_frame = seq
	# Network polling can produce a burst. Only reconcile the latest complete
	# world state per tick, never play an obsolete queue of snapshots.
	pending = [state,blue,pink,ack]

func apply_sample(state: Array,blue: Array,pink: Array):
	game.helper = state[Field.HELPER]
	game.holder = state[Field.HOLDER]
	game.linked_time = state[Field.LINKED]
	game.goal_ready = state[Field.GOAL]
	game.spring_timers.assign(Array(state[Field.SPRINGS]))
	game.ui.veil.color = Color(0,0,0,state[Field.VEIL])
	game.checkpoint = state[Field.FLAG]
	game.collect(state[Field.CRYSTALS])
	if state[Field.FADING]: game.mode = game.Mode.FADE
	game.touches = state[Field.TOUCHES]
	game.ropes = state[Field.ROPES]
	game.restore_rope_view()
	game.dying = state[Field.DYING]
	game.death_time = state[Field.DEATH_TIME]
	for i in mini(game.collapsing.size(),state[Field.COLLAPSE].size()/3):
		var tile = game.collapsing[i]
		var down: bool = state[Field.COLLAPSE][3*i]>0.5
		if tile.down!=down:
			tile.down = down
			tile.body.process_mode = Node.PROCESS_MODE_DISABLED if down else Node.PROCESS_MODE_INHERIT
		tile.time = state[Field.COLLAPSE][3*i+1]
		tile.fall_age = state[Field.COLLAPSE][3*i+2]
	for i in mini(game.distance_boards.size(),state[Field.DISTANCE].size()):
		var tile = game.distance_boards[i]
		var enabled := bool(state[Field.DISTANCE][i])
		if tile.active!=enabled:
			tile.active = enabled
			tile.body.collision_layer = tile.layer if enabled else 0
	if game.helper>=0:
		game.pull_time = state[Field.LIFT][0]
		game.origin = state[Field.LIFT][1]
		game.brace = state[Field.LIFT][2]
		game.landing = state[Field.LIFT][3]
	for a in game.actors: a.visible = not game.dying
	game.cargo.restore(state[Field.CARGO])
	game.actors[0].restore_pose(blue)
	game.actors[1].restore_pose(pink)
	game.cargo.rebase_holders()
