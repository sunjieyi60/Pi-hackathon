extends CanvasLayer

var seen := {}
var participants := {}
var point_inside := {}
var waves := 0
var restricted := 0
var colored := 0
var serial := 0
var received_serial := -1
var entry_fired := false
var seconds := 2.4
var waiting := []
var lines := []
var active_id := ""
var hook_x := [0.0,0.0]
var release_candidate := [{},{}]
var line_index := 0
var elapsed := 0.0
var age := 0.0
var rest := 0.0
var root := Control.new()
var card := PanelContainer.new()
var speaker := Label.new()
var words := Label.new()
@onready var game = get_parent()

func _ready():
	layer = 18
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	card.offset_left = 300
	card.offset_right = -300
	card.offset_top = -140
	card.offset_bottom = -40
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(row)
	row.add_child(speaker)
	row.add_child(words)
	for label in [speaker,words]:
		label.add_theme_font_override("font",game.ui.font)
		label.add_theme_font_size_override("font_size",30)
		label.add_theme_color_override("font_outline_color",Color("232938"))
		label.add_theme_constant_override("outline_size",5)
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	speaker.custom_minimum_size.x = 0
	words.custom_minimum_size.x = 0
	words.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_color_override("font_color",Color("faf9f6"))
	for node in root.find_children("*","Control",true,false): node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.hide()

func new_visit():
	seen.clear()
	participants.clear()
	waves = 0
	restricted = 0
	colored = 0
	age = 0
	reset_view()

func reset_view():
	waiting.clear()
	lines.clear()
	active_id = ""
	hook_x = [0.0,0.0]
	release_candidate = [{},{}]
	point_inside.clear()
	entry_fired = false
	received_serial = -1
	rest = 0
	card.hide()

func request(event: String,actor := 0):
	if game.lan.is_guest() or game.actors.size()!=2: return
	actor = clampi(actor,0,1)
	if event=="hook":
		hook_x[actor] = game.actors[actor].position.x
		release_candidate[actor] = {}
	if event=="release": release_candidate[actor] = {"x":hook_x[actor]}
	if event=="land" and not release_candidate[actor].is_empty() and game.terrain_floor(game.actors[actor]):
		if absf(game.actors[actor].position.x-float(release_candidate[actor].x))>=140: request("release_land",actor)
		release_candidate[actor] = {}
	if event=="wave":
		waves |= 1<<actor
		if waves==3: request("wave_both",actor)
	for scene in game.data.get("chats",[]):
		if scene.trigger!=event: continue
		if seen.has(scene.id) and (scene.once or age-float(seen[scene.id])<scene.cooldown): continue
		if scene.id==active_id or waiting.any(func(item): return item.id==scene.id): continue
		if scene.scope=="near" and game.actors[actor].position.distance_to(Vector2(scene.x,scene.y))>scene.radius: continue
		if scene.who in [0,1] and scene.who!=actor: continue
		if scene.who==2 and event not in ["point","wave_both","restricted_both","colored_both","checkpoint","distance"]:
			participants[scene.id] = int(participants.get(scene.id,0)) | (1<<actor)
			if participants[scene.id]!=3: continue
		if waiting.size()>=16: continue
		var resolved := []
		for line in scene.lines:
			var who: int = line.speaker if line.speaker in [0,1,4] else actor if line.speaker==2 else 1-actor
			resolved.append({"speaker":who,"text":line.text})
		seen[scene.id] = age
		participants[scene.id] = 0
		waiting.append({"id":scene.id,"lines":resolved,"seconds":scene.seconds,"expires":age+20})

func scan_points():
	for scene in game.data.get("chats",[]):
		if scene.trigger!="point": continue
		var near := []
		for a in game.actors: near.append(a.position.distance_to(Vector2(scene.x,scene.y))<=scene.radius)
		var inside: bool = near[0] and near[1] if scene.who==2 else near[scene.who] if scene.who in [0,1] else near[0] or near[1]
		if inside and not point_inside.get(scene.id,false):
			var actor: int = scene.who if scene.who in [0,1] else 0 if near[0] else 1
			request("point",actor)
		point_inside[scene.id] = inside

func safe() -> bool:
	if game.actors.size()!=2 or game.helper>=0 or game.holder>=0: return false
	for a in game.actors:
		if not a.is_on_floor() or a.remaining>0 or absf(a.velocity.y)>8: return false
	return game.ropes[0].is_empty() and game.ropes[1].is_empty()

func _process(dt: float):
	var active: bool = game.mode==game.Mode.PLAY and not game.prefs.visible and not game.lan.loading
	card.visible = active and not lines.is_empty()
	if not active: return
	age += dt
	rest = maxf(0,rest-dt)
	if not game.lan.is_guest():
		if age>=0.5:
			if not entry_fired:
				entry_fired = true
				request("entry",0)
				request("entry",1)
			scan_points()
		if lines.is_empty() and rest<=0 and not waiting.is_empty() and safe():
			var next: Dictionary = waiting.pop_front()
			start(next.lines,next.seconds,next.id)
			if game.lan.is_host():
				serial += 1
				reveal.rpc_id(game.lan.partner,game.lan.epoch,serial,next.id,next.lines,next.seconds)
	if lines.is_empty(): return
	elapsed += dt
	card.modulate.a = clampf(elapsed/0.16,0,1)
	var duration: float = maxf(seconds,1.2+lines[line_index].text.length()*0.06)
	if elapsed>=duration:
		line_index += 1
		elapsed = 0
		if line_index>=lines.size():
			if active_id!="": seen[active_id] = age
			active_id = ""
			lines.clear()
			rest = 8
			card.hide()
		else: render_line()

func start(script: Array,pace := 2.4,id := ""):
	active_id = id
	seconds = pace
	lines = script.duplicate(true)
	line_index = 0
	elapsed = 0
	render_line()

func render_line():
	var who: int = lines[line_index].speaker
	speaker.text = "旁白" if who==4 else "小蓝" if who==0 else "小粉"
	speaker.add_theme_color_override("font_color",Color("687362") if who==4 else game.BLUE.lightened(0.25) if who==0 else game.PINK.lightened(0.25))
	words.text = lines[line_index].text
	words.custom_minimum_size.x = minf(1100,words.get_theme_font("font").get_string_size(words.text,HORIZONTAL_ALIGNMENT_LEFT,-1,30).x+8)

@rpc("authority","call_remote","reliable")
func reveal(epoch: int,sequence: int,id: String,script: Array,pace: float):
	if not game.lan.is_guest() or epoch!=game.lan.epoch or sequence<=received_serial: return
	if script.is_empty() or script.size()>12 or not is_finite(pace) or pace<1 or pace>8: return
	for line in script:
		if not line is Dictionary or line.get("speaker") not in [0,1,4] or not line.get("text") is String or line.text.length()>80: return
	received_serial = sequence
	seen[id] = age
	start(script,pace,id)
