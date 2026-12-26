extends Node

# Reuse the project's local samples. Cues are physical feedback, never a score.
const SAMPLES := {
	"soft":preload("res://assets/audio/pluck_001.ogg"),
	"light":preload("res://assets/audio/pluck_002.ogg"),
	"bubble":preload("res://assets/audio/drop_001.ogg"),
	"glass":preload("res://assets/audio/glass_002.ogg"),
	"warm":preload("res://assets/audio/confirmation_002.ogg")}
# sample, pitch, gain dB, cooldown seconds, priority (higher survives a busy mix)
const CUES := {
	"ui_hover":["soft",1.30,-22.0,0.09,0],
	"ui_confirm":["light",1.03,-12.0,0.09,1],
	"jump":["soft",1.15,-13.0,0.10,0],
	"land":["bubble",0.63,-18.0,0.12,0],
	"head_jump":["bubble",1.20,-10.0,0.13,1],
	"lock_on":["soft",0.67,-9.0,0.15,1],
	"lock_off":["light",0.78,-17.0,0.15,0],
	"grasp":["bubble",0.94,-8.0,0.18,2],
	"lift":["light",1.18,-11.0,0.20,1],
	"hook":["light",1.43,-12.0,0.13,1],
	"release":["soft",1.53,-20.0,0.15,0],
	"reel":["soft",0.88,-25.0,0.18,0],
	"wave":["bubble",0.57,-9.0,0.30,2],
	"spring":["bubble",1.45,-9.0,0.20,2],
	"checkpoint":["warm",1.05,-8.0,0.65,3],
	"gem":["glass",1.0,-7.0,0.15,3],
	"death":["bubble",0.40,-13.0,0.65,3],
	"clear":["warm",1.14,-10.0,0.70,3],
	"achievement":["glass",0.85,-17.0,0.80,2],
	"ending":["warm",0.88,-7.0,1.00,4]}
const DEFAULTS := {"Master":0.85,"SFX":0.85,"UI":0.70,"Music":0.65}
const HEADROOM := {"Master":-4.0,"SFX":-4.0,"UI":-7.0,"Music":-12.0}
var volumes := DEFAULTS.duplicate()
var voices: Array[AudioStreamPlayer] = []
var cooldowns := {}
var clock := 0.0
var serial := 0
var received_serial := -1
var counts := {} # Bounded cue IDs, useful for playback regression checks.
@onready var game = get_parent()

func _ready():
	for bus in DEFAULTS:
		if AudioServer.get_bus_index(bus)<0:
			AudioServer.add_bus()
			var i := AudioServer.get_bus_count()-1
			AudioServer.set_bus_name(i,bus)
			AudioServer.set_bus_send(i,"Master")
	for i in 15:
		var player := AudioStreamPlayer.new()
		player.bus = &"UI" if i>=12 else &"SFX"
		player.set_meta("priority",0)
		player.set_meta("cue","")
		add_child(player)
		voices.append(player)
	apply(volumes)

func _exit_tree():
	for player in voices:
		player.stop()
		player.stream = null
	voices.clear()

func apply(values: Dictionary):
	for bus in DEFAULTS:
		var value = values.get(bus,DEFAULTS[bus])
		var v: float = clampf(float(value),0,1) if (value is int or value is float) and is_finite(float(value)) else DEFAULTS[bus]
		var index := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_mute(index,v<=0)
		AudioServer.set_bus_volume_db(index,HEADROOM[bus]+linear_to_db(maxf(0.0001,v*v)))

func _physics_process(dt: float):
	clock += dt

func _process(_dt: float):
	var paused: bool = game.mode==game.Mode.PAUSE or game.prefs.visible
	for i in 12: voices[i].stream_paused = paused

func reset_round():
	for i in 12:
		if voices[i].get_meta("cue","") not in ["clear","ending"]: voices[i].stop()
	cooldowns.clear()
	received_serial = -1

func stop_gameplay():
	for i in 12: voices[i].stop()
	cooldowns.clear()

func ui(kind: String):
	if kind in ["ui_hover","ui_confirm"]: play(kind)

func event(kind: String,side := -1,strength := 1.0):
	if game.lan.is_guest() or kind not in CUES: return
	if not play(kind,side,strength): return
	if game.lan.is_host() and game.lan.partner>1:
		serial += 1
		receive.rpc_id(game.lan.partner,game.lan.epoch,serial,kind,side,strength)

@rpc("authority","call_remote","reliable")
func receive(epoch: int,sequence: int,kind: String,side: int,strength: float):
	if not game.lan.is_guest() or epoch!=game.lan.epoch or sequence<=received_serial: return
	received_serial = sequence
	if game.mode==game.Mode.PAUSE or game.prefs.visible: return
	play(kind,side,strength)

func play(kind: String,side := -1,strength := 1.0) -> bool:
	if kind not in CUES: return false
	var cue: Array = CUES[kind]
	var key := kind+str(side)
	if clock<float(cooldowns.get(key,-100.0)): return false
	var is_ui := kind.begins_with("ui_")
	var first := 12 if is_ui else 0
	var last := 15 if is_ui else 12
	var player: AudioStreamPlayer
	for i in range(first,last):
		if not voices[i].playing:
			player = voices[i]
			break
	if player==null:
		var lowest := 100
		for i in range(first,last):
			var priority: int = voices[i].get_meta("priority",0)
			if priority<lowest:
				lowest = priority
				player = voices[i]
		if lowest>int(cue[4]): return false
		player.stop()
	player.stream_paused = false
	player.stream = SAMPLES[cue[0]]
	player.pitch_scale = cue[1]*(0.97 if side==0 else 1.03 if side==1 else 1.0)*randf_range(0.985,1.015)
	player.volume_db = cue[2]+linear_to_db(clampf(strength,0.15,1.0))
	player.set_meta("priority",cue[4])
	player.set_meta("cue",kind)
	player.play()
	cooldowns[key] = clock+float(cue[3])
	counts[kind] = int(counts.get(kind,0))+1
	return true
