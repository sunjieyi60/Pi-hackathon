extends Node

const SOUNDS := [preload("res://assets/audio/CloudSteps.mp3"),
	preload("res://assets/audio/pluck_001.ogg"),preload("res://assets/audio/pluck_002.ogg"),
	preload("res://assets/audio/drop_001.ogg"),preload("res://assets/audio/glass_002.ogg"),
	preload("res://assets/audio/confirmation_002.ogg")]
var players := []
var previous := [false,false,false,false,false]
@onready var game = get_parent()

func _ready():
	for sound in SOUNDS:
		var player := AudioStreamPlayer.new()
		player.stream = sound
		player.volume_db = -15 if players.is_empty() else -12
		add_child(player)
		players.append(player)
	players[0].stream.loop = true

func _process(_dt):
	if game.mode not in [game.Mode.PLAY,game.Mode.FADE,game.Mode.PAUSE] or game.data.get("theme","")!="valley":
		if players[0].playing or players[0].stream_paused:
			for p in players:
				p.stream_paused = false
				p.stop()
			previous.fill(false)
		return
	for p in players: p.stream_paused = game.mode==game.Mode.PAUSE
	if game.mode==game.Mode.PAUSE: return
	if not players[0].playing: players[0].play()
	var events := [game.actors[0].velocity.y < -100,game.actors[1].velocity.y < -100,
		game.spring_timers.any(func(t): return t>0),game.helper>=0,
		game.mode==game.Mode.FADE and game.destination==1]
	for i in events.size():
		if events[i] and not previous[i]: players[i+1].play()
	previous = events
