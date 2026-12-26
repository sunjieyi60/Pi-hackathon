extends SceneTree
# Run in two independent Godot processes with -- host and -- guest.
var game
var host := false
var failed := 0
# Optional localhost-only impairment, enabled with -- guest delay.
const PORT := 24613
var relay := PacketPeerUDP.new()
var client := 0
var transit: Array = []
var count := [0,0]
var dropped := [0,0]

func pump():
	var now := Time.get_ticks_msec()
	while relay.get_available_packet_count():
		var packet := relay.get_packet()
		var source := relay.get_packet_port()
		var side := int(source==PORT)
		if side==0: client = source
		count[side] += 1
		if count[side]%20==0 and game.mode==game.Mode.PLAY:
			dropped[side] += 1
			continue
		var delay: int = [33,39,44,35,47][count[side]%5]
		transit.append([now+delay,client if side else PORT,packet])
	while not transit.is_empty() and now>=transit.front()[0]:
		var item = transit.pop_front()
		relay.set_dest_address("127.0.0.1",item[1])
		relay.put_packet(item[2])

func _initialize():
	set_meta("test_input",true)
	host = OS.get_cmdline_user_args().has("host")
	call_deferred("run")

func frames(n):
	for i in n:
		await physics_frame

func expect(condition: Callable,label: String):
	for i in 600:
		if condition.call():
			print("PASS ",label)
			return
		await physics_frame
	print("FAIL ",label," state ",game.mode," round ",game.lan.epoch)
	failed += 1
	quit(1)
	await physics_frame

func run():
	create_timer(45).timeout.connect(func(): print("FAIL timeout");quit(1))
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await frames(5)
	game = current_scene
	game.lan_port = PORT
	if not host and OS.get_cmdline_user_args().has("delay"):
		if relay.bind(PORT+1,"127.0.0.1")!=OK:
			quit(1)
			return
		game.lan_port = PORT+1
		process_frame.connect(pump)
	game.prefs.path = "res://.godot/lan_check_%s.cfg" % ("host" if host else "guest")
	game.prefs.flags.select = true
	game.album.path = ""
	game.album.cards = ConfigFile.new()
	game.ui.buttons[1].pressed.emit()
	if host:
		game.ui.buttons[0].pressed.emit()
		await expect(func(): return game.mode==game.Mode.SELECT,"joined")
	else:
		game.ui.field.text = "127.0.0.1"
		game.ui.buttons[1].pressed.emit()
	if host:
		var items = game.editor.SAMPLE.duplicate(true)
		items[0].w = 5760
		items[2].x = 2000
		# Exercise tap deduplication across reordered reliable and fast inputs.
		game.lan.receive_input(12,0,12,game.Player.HOOK)
		game.lan.receive_input(11,0,11,game.Player.JUMP)
		if game.lan.take_input()!=(game.Player.JUMP|game.Player.HOOK): failed += 1
		game.lan.receive_input(13,0,12,game.Player.HOOK)
		if game.lan.take_input()!=0: failed += 1
		game.start_custom(items,Vector2(5760,1080))
		await expect(func(): return not game.lan.loading,"ready")
		Input.action_press("pink_right")
		await expect(func(): return game.mode==game.Mode.PAUSE,"guest finished motion")
		Input.action_release("pink_right")
		print("final host positions ",game.actors[0].position,game.actors[1].position)
		var report := FileAccess.open("res://.godot/feel_positions.bin",FileAccess.WRITE)
		report.store_var([game.actors[0].position,game.actors[1].position])
		report.close()
		if failed: print("FAIL input ordering")
		await expect(func(): return game.mode==game.Mode.LOBBY,"guest left")
		quit(failed)
		return
	await expect(func(): return game.lan.last_frame>0,"synced")
	await frames(12)
	var blue = game.actors[0]
	for batch in [1,4]:
		# Deliberately deliver several snapshots in a burst on the guest.
		multiplayer_poll = false
		var start: Vector2 = blue.position
		var previous := start
		var pink_x: float = game.actors[1].position.x
		var remote_stalls := 0
		var first := -1
		var stalls := 0
		var jump := -1
		var jump_event := -1
		var biggest := 0.0
		Input.action_press("blue_right")
		for i in 108:
			if i%batch==0: game.multiplayer.poll()
			if i==36: Input.action_release("blue_right")
			if i==52: Input.action_press("blue_jump")
			if jump_event<0 and Input.is_action_just_pressed("blue_jump"): jump_event = i-51
			if i==65: Input.action_release("blue_jump")
			await physics_frame
			if first<0 and blue.position.x>start.x: first = i+1
			if i>=8 and i<36:
				if absf(blue.position.x-previous.x)<0.01: stalls += 1
				if absf(game.actors[1].position.x-pink_x)<0.01: remote_stalls += 1
				biggest = maxf(biggest,absf(blue.position.x-previous.x))
			if jump<0 and blue.position.y<start.y-1: jump = i-51
			previous = blue.position
			pink_x = game.actors[1].position.x
		multiplayer_poll = true
		await frames(12)
		print("batch=",batch," move_ticks=",first," jump_ticks=",jump," engine_edge=",jump_event," stalls=",stalls," remote_stalls=",remote_stalls," max_step=",biggest," delta=",blue.position-start)
		if first!=1 or jump!=jump_event or jump<1 or jump>2 or stalls!=0 or remote_stalls!=0 or absf(blue.position.y-start.y)>1: failed += 1
	game.lan.request_pause(true)
	await expect(func(): return game.mode==game.Mode.PAUSE,"pause confirmed")
	await frames(30)
	print("final guest positions ",blue.position,game.actors[1].position)
	var positions = FileAccess.open("res://.godot/feel_positions.bin",FileAccess.READ).get_var()
	for i in 2:
		if game.actors[i].position.distance_to(positions[i])>0.1: failed += 1
	if not game.lan.history.is_empty() or game.lan.predicted: failed += 1
	if relay.is_bound(): print("dropped=",dropped," of ",count)
	game.title()
	await frames(15)
	print("FAIL network feel" if failed else "PASS network feel")
	quit(failed)
