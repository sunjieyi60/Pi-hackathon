extends Node
const ActionSounds = preload("res://action_sounds.gd")
# Sound is observed once per displayed frame, outside network input replay.
const TRACKS := {
	"title":"res://assets/audio/FirstLetter.mp3",
	"gentle":"res://assets/audio/CloudSteps.mp3",
	"adventure":"res://assets/audio/TimeForAdventure.mp3"
}
const MUSIC_DB := {"title":-5.0,"gentle":-10.0,"adventure":-14.0}
# file, gain in dB, minimum interval per emitter
const EVENTS := {
	"ui_hover":["tick_002",-31,0.09], "ui_press":["click_001",-17,0.07],
	"jump":["actions/jump_0",-13,0.12], "head":["actions/head_0",-14,0.12],
	"land":["actions/land_stone_0",-13,0.15],
	"step0":["actions/step_stone_0",-24,0.18], "step1":["actions/step_stone_0",-24,0.18],
	"lock":["actions/lock_0",-13,0.18], "unlock":["actions/unlock_0",-20,0.18],
	"wave":["actions/wave_0",-12,0.35], "hook":["actions/hook_0",-17,0.18],
	"release":["actions/release_0",-23,0.18], "reel":["actions/reel_0",-30,0.3],
	"hand":["actions/hand_0",-20,0.2], "hand_release":["actions/hand_release_0",-25,0.2],
	"spring":["actions/spring_0",-14,0.3], "boost":["actions/boost_0",-24,0.5],
	"pickup":["actions/pickup_0",-18,0.15], "putdown":["actions/putdown_0",-17,0.15],
	"throw":["actions/throw_0",-20,0.15], "object_land":["actions/object_land_0",-16,0.2],
	"collapse":["actions/collapse_0",-16,0.15], "board":["actions/board_0",-24,0.15],
	"checkpoint":["confirmation_002",-13,0.5], "gem":["glass_002",-7,0.08],
	"death":["actions/death_0",-13,0.5], "clear":["confirmation_002",-11,0.5],
	"page":["open_001",-24,0.15], "portal":["phaseJump1",-20,0.3],
	"meteor":["impactSoft_medium_000",-11,0.2], "place":["drop_001",-23,0.07]
}
var players: Array[AudioStreamPlayer] = []
var voices: Array[AudioStreamPlayer] = []
var streams := {}
var counts := {}
var cooldown := {}
var settings := {"master":85.0,"music":70.0,"sfx":80.0}
var track := ""
var active := 0
var mixing := false
var mix_age := 0.0
var mix_duration := 1.4
var from_gain := 0.0
var previous := {}
var world_id := 0
var last_mode := -1
var phase := -1
var page := -1
var meteors := [false,false]
var step_distance := [0.0,0.0]
var fall_peak := [0.0,0.0]
var variants := {}
var recent := {}
var step_index := [0,0]
var clock := 0.0
var shutting_down := false
@onready var game = get_parent()

func _ready():
	for bus in ["Music","SFX"]:
		if AudioServer.get_bus_index(bus)<0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,bus)
			AudioServer.set_bus_send(AudioServer.bus_count-1,"Master")
	var master := AudioServer.get_bus_index("Master")
	var limited := false
	for i in AudioServer.get_bus_effect_count(master):
		if AudioServer.get_bus_effect(master,i) is AudioEffectLimiter: limited = true
	if not limited:
		var limiter := AudioEffectLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(master,limiter)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -80
		add_child(p)
		players.append(p)
	for i in 16:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		voices.append(p)
	for key in EVENTS:
		var path := audio_path(EVENTS[key][0])
		if not streams.has(path): streams[path] = load(path)
	for family in ActionSounds.VARIANTS:
		for name in ActionSounds.VARIANTS[family]:
			var path := audio_path(name)
			if not streams.has(path): streams[path] = load(path)
	apply_volumes(settings)
	game.audio.apply(game.audio.volumes)
	get_tree().node_added.connect(watch_button)

func apply_volumes(values: Dictionary):
	for key in settings:
		var value: float = clampf(float(values.get(key,settings[key])),0,100)
		settings[key] = value
		var bus := AudioServer.get_bus_index({"master":"Master","music":"Music","sfx":"SFX"}[key])
		AudioServer.set_bus_mute(bus,value<=0)
		AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(0.0001,value/100.0)))

func watch_button(node: Node):
	if node is BaseButton:
		node.mouse_entered.connect(func():
			if node.is_visible_in_tree() and not node.disabled: emit("ui_hover"))
		node.pressed.connect(func():
			if not node.disabled: emit("ui_press"))

func audio_path(name: String) -> String:
	return "res://assets/audio/"+name+(".wav" if name.begins_with("actions/") else ".ogg")

func priority(event: String) -> int:
	if event in ["ui_hover","step0","step1","reel","place"]: return 0
	if event in ["death","clear","gem","checkpoint"]: return 3
	return 2 if event in ["wave","spring","lock","hook","jump","head"] else 1

func emit(event: String,who := -1,strength := 0.5,material := "stone"):
	if shutting_down or not EVENTS.has(event): return
	# The reliable cooperative cue channel already renders these events.
	if event in ["ui_hover","ui_press","jump","head","land","lock","unlock","wave","hook","release","reel","hand","spring","checkpoint","gem","death","clear"]: return
	var key := event+str(who)
	if clock<float(cooldown.get(key,-1)): return
	var voice: AudioStreamPlayer = voices[0]
	var available := false
	for p in voices:
		if not p.playing:
			voice = p
			available = true
			break
	if not available:
		for p in voices:
			if int(p.get_meta("priority",0))<int(voice.get_meta("priority",0)) or (p.get_meta("priority",0)==voice.get_meta("priority",0) and float(p.get_meta("started",0))<float(voice.get_meta("started",0))):
				voice = p
		if priority(event)<int(voice.get_meta("priority",0)): return
	cooldown[key] = clock+float(EVENTS[event][2])
	var family: String = "step_"+material if event in ["step0","step1"] else ("heavy_" if strength>0.65 else "land_")+material if event=="land" else event
	var cursor: int = int(variants.get(family+str(who),0))
	var name: String = EVENTS[event][0]
	if ActionSounds.VARIANTS.has(family):
		var choices: Array = ActionSounds.VARIANTS[family]
		name = choices[cursor%choices.size()]
		variants[family+str(who)] = cursor+1
	voice.stop()
	voice.stream = streams[audio_path(name)]
	var gain: float = lerpf(-5.0,1.0,clampf(strength,0,1)) if event in ["land","object_land","wave","spring","meteor"] else 0.0
	voice.volume_db = float(EVENTS[event][1])+gain
	voice.pitch_scale = (1.01 if who==0 else 0.99 if who==1 else 1.0)*[1.0,0.985,1.015][cursor%3]
	voice.set_meta("priority",priority(event))
	voice.set_meta("started",clock)
	voice.play()
	counts[event] = int(counts.get(event,0))+1
	recent[event] = {"file":name,"gain":voice.volume_db,"strength":strength,"material":material}

func surface(a) -> String:
	if a.supported: return "cloth"
	for p in game.data.get("land",[]):
		var rect: Rect2 = game.Maps.collider(p)
		if p.size()>7 and p[7] not in [-1,0 if a.prefix=="blue" else 1]: continue
		if absf(a.position.y-rect.position.y)>5 or a.position.x+game.Player.HALF<rect.position.x or a.position.x-game.Player.HALF>rect.end.x: continue
		var id: String = str(p[6]).to_lower() if p.size()>6 else ""
		if "snow" in id or "ice" in id or "frost" in id: return "snow"
		if "wood" in id or "bridge" in id or "plank" in id: return "wood"
		if "grass" in id or "dirt" in id: return "grass"
		return "stone"
	return "stone"

func desired_track() -> String:
	if game.mode in [game.Mode.TITLE,game.Mode.SELECT,game.Mode.LOBBY,game.Mode.EDITOR,game.Mode.OPENING,game.Mode.RESULT,game.Mode.CHOICE,game.Mode.CARD]: return "title"
	if game.mode==game.Mode.PAUSE: return track if track!="" else "gentle"
	if game.chapter==8: return "title"
	if game.chapter>=4 or (game.chapter==0 and game.level>=4 and game.data.get("theme","")!="valley"): return "adventure"
	return "gentle"

func start_track(key: String,duration := 1.4):
	var old: AudioStreamPlayer = players[active]
	var next := 1-active
	var player: AudioStreamPlayer = players[next]
	player.stop()
	if not streams.has(TRACKS[key]): streams[TRACKS[key]] = load(TRACKS[key])
	player.stream = streams[TRACKS[key]]
	# Two voices overlap the original short clips and their faded endings.
	player.stream.loop = false
	player.volume_db = -80
	player.play()
	from_gain = db_to_linear(old.volume_db) if old.playing else 0.0
	active = next
	track = key
	mix_age = 0
	mix_duration = duration
	mixing = true

func update_music(dt: float):
	var desired := desired_track()
	if track!=desired: start_track(desired)
	var paused: bool = game.mode==game.Mode.PAUSE or (game.prefs!=null and game.prefs.visible)
	for player in players: player.stream_paused = paused
	if paused: return
	if mixing:
		mix_age += dt
		var u := smoothstep(0,mix_duration,mix_age)
		var gain := db_to_linear(float(MUSIC_DB[track]))
		players[active].volume_db = linear_to_db(maxf(0.0001,gain*sqrt(u)))
		players[1-active].volume_db = linear_to_db(maxf(0.0001,from_gain*sqrt(1-u)))
		if u>=1:
			players[1-active].stop()
			mixing = false
	elif not players[active].playing:
		start_track(track)
	elif players[active].get_playback_position()>=players[active].stream.get_length()-1.8:
		start_track(track,1.8)

func actor_state(a) -> Dictionary:
	return {"jump":a.jump_age,"air":a.airborne,"lock":a.remaining,"wave":a.wave_age,
		"boost":a.boost_auto or not a.boost_axis.is_zero_approx(),"supported":a.supported,
		"position":a.position,"velocity":a.velocity}

func sample() -> Dictionary:
	var actors := []
	for a in game.actors: actors.append(actor_state(a))
	return {"actors":actors,"ropes":game.ropes.map(func(r): return r.duplicate()),
		"hand":game.helper if game.helper>=0 else game.holder,
		"springs":game.spring_timers.duplicate(),"flag":game.checkpoint,
		"collapse":game.collapsing.map(func(t): return t.down),
		"distance":game.distance_boards.map(func(t): return t.active),
		"cargo":game.cargo.packet()}

func reset_scene():
	world_id = game.world.get_instance_id()
	previous = sample()
	step_distance.fill(0.0)
	fall_peak.fill(0.0)

func observe(dt: float):
	var mode: int = game.mode
	if mode!=last_mode:
		if mode==game.Mode.FADE: emit("death" if game.dying else "clear")
		elif mode==game.Mode.RESULT: emit("clear")
	last_mode = mode
	if mode==game.Mode.OPENING:
		if phase!=game.opening.phase:
			phase = game.opening.phase
			if phase==1:
				emit("portal")
				meteors.fill(false)
		if page!=game.opening.page:
			page = game.opening.page
			emit("page")
		if phase==1:
			for i in 2:
				if not meteors[i] and game.opening.elapsed>=1.47+i*0.14:
					emit("meteor",i)
					meteors[i] = true
		return
	phase = -1
	page = -1
	if mode!=game.Mode.PLAY or game.actors.size()!=2 or game.prefs.visible: return
	var id: int = game.world.get_instance_id()
	var now := sample()
	if id!=world_id:
		world_id = id
		previous = now
		step_distance.fill(0.0)
		fall_peak.fill(0.0)
		return
	for i in 2:
		var a = game.actors[i]
		var before: Dictionary = previous.actors[i]
		var state: Dictionary = now.actors[i]
		if state.jump>=0 and (before.jump<0 or state.jump<before.jump-0.01): emit("head" if state.supported or before.supported else "jump",i)
		if state.air: fall_peak[i] = maxf(fall_peak[i],maxf(0,a.velocity.y))
		var landed: bool = before.air and not state.air and a.remaining<=0
		if landed:
			var impact: float = maxf(fall_peak[i],maxf(0,before.velocity.y))
			if impact>=100: emit("land",i,clampf((impact-150)/1000,0,1),surface(a))
			fall_peak[i] = 0
		if state.lock>0 and before.lock<=0: emit("lock",i)
		if state.lock<=0 and before.lock>0: emit("unlock",i)
		if state.wave<before.wave and state.wave<0.15: emit("wave",i,clampf(game.Zones.value(a,"wave_force",game.wave_force)/maxf(1,game.wave_force)*0.65,0,1))
		if state.boost and not before.boost: emit("boost",i)
		if not state.air and state.lock<=0 and absf(a.velocity.x)>25 and not landed:
			var distance: float = absf(state.position.x-before.position.x)
			if distance<=maxf(48,absf(a.velocity.x)*dt*3+8):
				step_distance[i] += distance
			var stride := 86.0 if a.crouched else 105.0
			if step_distance[i]>=stride:
				step_distance[i] = fmod(step_distance[i],stride)
				emit("step"+str(step_index[i]%2),i,0.3 if a.crouched else 0.5,surface(a))
				step_index[i] += 1
		else: step_distance[i] = 0
		var was: Dictionary = previous.ropes[i]
		var rope: Dictionary = now.ropes[i]
		if was.is_empty() and not rope.is_empty(): emit("hook",i)
		elif not was.is_empty() and rope.is_empty(): emit("release",i)
		elif not was.is_empty() and not rope.is_empty() and rope.length<was.length-0.1 and absf(was.length-was.original)<0.1: emit("reel",i)
	if now.hand!=previous.hand:
		emit("hand" if now.hand>=0 else "hand_release")
	if now.flag!=previous.flag and now.flag!=Vector2.ZERO: emit("checkpoint")
	for i in mini(now.springs.size(),previous.springs.size()):
		if now.springs[i]>previous.springs[i]+0.01: emit("spring",i+10)
	for i in mini(now.collapse.size(),previous.collapse.size()):
		if now.collapse[i] and not previous.collapse[i]: emit("collapse",i+10)
	for i in mini(now.distance.size(),previous.distance.size()):
		if now.distance[i]!=previous.distance[i]: emit("board",i+10)
	for i in mini(now.cargo.size(),previous.cargo.size()):
		var before: Array = previous.cargo[i]
		var item: Array = now.cargo[i]
		if item[2]>=0 and before[2]<0: emit("pickup",item[2])
		elif item[2]<0 and before[2]>=0:
			emit("throw" if item[1].length()>100 else "putdown",before[2])
		elif item[2]<0 and before[1].y>100 and absf(item[1].y)<1: emit("object_land",i+10,clampf(before[1].y/maxf(1,game.terminal),0,1))
	previous = now

func _process(dt: float):
	clock += dt
	update_music(dt)
	observe(dt)

func shutdown():
	shutting_down = true
	set_process(false)
	for player in players+voices:
		player.stop()
		player.stream = null
	streams.clear()

func _exit_tree():
	shutdown()
