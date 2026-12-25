extends Node

const Player = preload("res://player.gd")
const PORT := 24567
const VERSION := 5
enum Role { OFFLINE, HOST, GUEST }
var role := Role.OFFLINE
var peer: ENetMultiplayerPeer
var partner := 0
var epoch := 0
var loading := false
var timeout := 0.0
var silence := 0.0
var held := 0
var edges := 0
var frame := 0
var last_frame := -1
var last_input := -1
var pending: Array = []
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

# Role determines who receives input. Layout only selects the physical keys.
func layout(i: int) -> String:
	return "blue" if i==0 and not active() else "pink"

func key_label(i: int,keys: String) -> String:
	if i!=0 or not active(): return keys
	return keys.replace("←","A").replace("→","D").replace("↑","W").replace("↓","S").replace("/","F").replace(",","Q").replace(".","E")

func is_guest() -> bool:
	return role==Role.GUEST

func is_host() -> bool:
	return role==Role.HOST

func reset_controls():
	held = 0
	edges = 0
	silence = 0
	restart = false
	pause_request = -1
	last_input = -1
	last_frame = -1
	pending.clear()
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
	if peer.create_server(PORT,1)!=OK:
		game.lobby("无法创建房间，请检查 UDP 24567 端口是否已占用")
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
	if peer.create_client(ip,PORT)!=OK:
		game.lobby("无法连接，请检查地址和网络")
		return
	role = Role.GUEST
	timeout = 10
	multiplayer.multiplayer_peer = peer
	game.waiting("正在连接 "+ip)

func on_peer(id: int):
	if is_host():
		partner = id
		timeout = 8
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
		game.waiting("已加入 · 你是小蓝，等待小粉选关\nA D 移动　W 跳　S 伸手　Q 奉献　E 钩锁　F 固定")

func start_round(n: int):
	if not is_host() or partner<=1: return
	epoch += 1
	reset_controls()
	loading = true
	timeout = 8
	begin.rpc_id(partner,epoch,n)

@rpc("authority","call_remote","reliable")
func begin(number: int,n: int):
	if not is_guest() or number<=epoch or n<1 or n>game.LEVELS.size(): return
	epoch = number
	reset_controls()
	game.load_level(n)
	ready_for_play.rpc_id(1,epoch)

@rpc("any_peer","call_remote","reliable")
func ready_for_play(number: int):
	if from_guest() and epoch==number:
		loading = false
		timeout = 0

func tick(dt: float):
	if not active(): return
	frame += 1
	if timeout>0:
		timeout -= dt
		if timeout<=0:
			game.lost_connection("连接超时，请检查地址、网络及 UDP 24567")
			return
	if not is_host() or loading: return
	silence += dt
	if silence>0.2: held = 0
	if restart and game.mode==game.Mode.PLAY:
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
		if Input.is_action_just_pressed("restart"):
			command.rpc_id(1,epoch,2)
		var keys := Player.read_keys(layout(0))
		var next := keys & Player.HELD
		if frame%2==0 or next!=held:
			held = next
			direction.rpc_id(1,epoch,frame,held)
		if keys & Player.EDGES:
			press.rpc_id(1,epoch,frame,keys)
	if smooth_steps>0:
		for i in 2:
			game.actors[i].display_pose(pending[i],1.0/smooth_steps)
		smooth_steps -= 1
		game.follow()

func request_pause(value: bool):
	command.rpc_id(1,epoch,int(value))

@rpc("any_peer","call_remote","reliable")
func command(number: int,value: int):
	if not from_guest() or loading or epoch!=number: return
	if value==2 and game.mode==game.Mode.PLAY:
		restart = true
	elif value in [0,1]:
		pause_request = value

func sync_pause(value: bool):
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
		game.goal_ready,game.spring_timers,game.story.beat,game.story.age,game.ui.veil.color.a,
		game.mode==game.Mode.FADE,game.destination,game.fade,game.journey.packet(),game.album.hugging,game.story.answered,game.story.used.has("second")]
	snapshot.rpc_id(partner,epoch,frame,state,game.actors[0].pose_packet(),game.actors[1].pose_packet())

@rpc("authority","call_remote","unreliable_ordered",2)
func snapshot(number: int,seq: int,state: Array,blue: Array,pink: Array):
	if game.mode not in [game.Mode.PLAY,game.Mode.PAUSE,game.Mode.FADE]: return
	if not is_guest() or epoch!=number or seq<=last_frame or game.actors.size()!=2: return
	smooth_steps = 1 if last_frame<0 or game.mode==game.Mode.PAUSE else 2
	last_frame = seq
	game.helper = state[0]
	game.holder = state[1]
	game.swinger = state[2]
	game.rope_length = state[3]
	game.linked_time = state[4]
	if game.level==7 and state[5]: game.open_bridge()
	game.goal_ready = state[5]
	game.journey.receive(state[13])
	game.album.hugging = state[14]
	game.destination = state[11]
	game.fade = state[12]
	game.spring_timers.assign(state[6])
	game.story.beat = state[7]
	game.story.age = state[8]
	game.story.answered = state[15]
	if state[16]: game.story.used.second = true
	game.ui.veil.color.a = state[9]
	if state[10]: game.mode = game.Mode.FADE
	pending = [blue,pink]

@rpc("any_peer","call_remote","reliable")
func request_view(number: int,revision: int):
	if accept_input(number): game.journey.change_view(revision)
