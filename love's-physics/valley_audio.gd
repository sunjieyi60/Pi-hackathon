extends Node

const SOUNDS := [preload("res://assets/audio/CloudSteps.mp3")]
var players := []
@onready var game = get_parent()

func _ready():
	for sound in SOUNDS:
		var player := AudioStreamPlayer.new()
		player.stream = sound
		player.bus = &"Music"
		player.volume_db = -8
		add_child(player)
		players.append(player)
	players[0].stream.loop = true

func _process(_dt):
	if game.mode not in [game.Mode.PLAY,game.Mode.FADE,game.Mode.PAUSE] or game.data.get("theme","")!="valley":
		if players[0].playing or players[0].stream_paused:
			for p in players:
				p.stream_paused = false
				p.stop()
		return
	for p in players: p.stream_paused = game.mode==game.Mode.PAUSE
	if game.mode==game.Mode.PAUSE: return
	if not players[0].playing: players[0].play()
