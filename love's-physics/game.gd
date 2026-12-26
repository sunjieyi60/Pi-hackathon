extends Node2D

const Player = preload("res://player.gd")
const Art = preload("res://art.gd")
const BLUE := Color("4389f9")
const PINK := Color("ff648a")
## 水平速度，像素/秒
@export var speed := 450.0
## 起跳速度，像素/秒
var min_jump := 0.36
var full_hold := 0.25
var hurt_inset := 7.0
var boost_accel := 3600.0
var boost_limit := 900.0
var carry_reach := 110.0
var throw_speed := 780.0
var throw_inherit := 0.35
var object_brake := 1200.0
const Campaign = preload("res://campaign.gd")
var chapter := 0
var story_changes := ConfigFile.new()
var story_path := "res://maps"
var touches := {}
var crystals := 0
var shine := {}
var counter_time := 0.0
var chime := AudioStreamPlayer.new()
var fixed_anchor := Vector2.ZERO
var checkpoint := Vector2.ZERO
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
## 支点收放绳速度（像素/秒）和最短绳长（像素）
@export_range(40,800,10) var reel_speed := 240.0
@export_range(108,300,1) var min_rope := 112.0
# Extra tuning values used by the player, editor and network.
var head_buffer := 0.12
var head_grace := 0.10
var loaded_ratio := 0.3333333333333333
var air_control := 1550.0
var air_drag := 180.0
var land_brake := 2400.0
var lock_min_energy := 0.25
var hold_width := 58.0
var hold_height := 154.0
var link_seconds := 0.4
var swing_limit := 1900.0
var fade_seconds := 0.55
var hint_rate := 3.5
var stride_rate := 16.0
var idle_rate := 3.4
var idle_amplitude := 2.4
var pose_speed := 340.0
var editor_snap := 20
var editor_grid := 40
var editor_zoom := 1.2
var editor_history := 100
var lan_port := 24567
var connect_timeout := 10.0
var ready_timeout := 8.0
var input_timeout := 0.2
const SPRING_HALF_WIDTH := 36.0
var spring_timers: Array[float] = []

# 地形依次是左、右、顶面、可选厚度。弹簧依次是中心、表面、玩家编号。
const LEVELS := [
	{"land":[[0,790,700],[790,1130,585],[1130,1920,700],
		[370,595,360,280],[1325,1550,360,280]],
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
	"spawn":[Vector2(1220,755),Vector2(770,435)],"goal":Vector2(1630,755)},
	{"land":[[0,680,650],[888,1032,340,30],[1300,1920,650]],
	"spawn":[Vector2(960,340),Vector2(500,650)],
	"goals":[Vector2(960,340),Vector2(1610,650)]}
]
const Interface = preload("res://interface.gd")
enum Mode { TITLE, SELECT, PLAY, PAUSE, FADE, LOBBY, CARD, EDITOR, RESULT }
const Maps = preload('res://map_format.gd')
var editor := preload('res://map_editor.gd').new()
var custom := {}
var settlement := preload("res://settlement.gd").new()
var narration := preload("res://chapter_narration.gd").new()
var chat := preload("res://story_chat.gd").new()
var stats := preload("res://coop_stats.gd").new()
var achievements := preload("res://achievements.gd").new()
var cargo := preload("res://carry_objects.gd").new()
var lan := preload("res://lan.gd").new()
var mode := Mode.TITLE
var level := 0
var data: Dictionary
var world: Node2D
var world_width := 0.0
var actors: Array = []
var art := Art.new()
var camera := Camera2D.new()
var ui := Interface.new()
var demo := preload("res://title_demo.gd").new()
var entrance := 0.0
var stage_name := ""
var intro := 0.0
var fade := 0.0
var destination := 0
var helper := -1
var pull_time := 0.0
var origin: Vector2
var landing: Vector2
var brace: Vector2
var holder := -1
var ropes := [{},{}]
var collapsing := []
var distance_boards := []
var death_time := 0.0
var dying := false
var spring_side_retention := 0.28
var swinger := -1
var rope_length := 0.0
var original_rope := 0.0
var linked_time := 0.0
var goal_ready := false
var prefs := preload("res://preferences.gd").new()
var show_keys := false
const RETRY_TIME := 2.0
var retry_elapsed := 0.0
var retry_latched := false
var retry_meter := Control.new()
var tips := preload("res://key_tips.gd").new()

const Relay = preload("res://relay.gd")
const Zones = preload("res://zones.gd")
const Valley = preload("res://valley.gd")
var audio := preload("res://coop_audio.gd").new()
var soundtrack := preload("res://game_audio.gd").new()

func _ready():
	get_tree().set_auto_accept_quit(false)
	audio.name = "SoundEffects"
	add_child(audio)
	add_child(soundtrack)
	preload("res://tuning.gd").load_settings(self)
	add_child(camera)
	chime.stream = preload("res://assets/audio/glass_002.ogg")
	chime.volume_db = -6
	chime.bus = "SFX"
	add_child(chime)
	add_child(art)
	add_child(ui)
	ui.add_child(editor)
	ui.add_child(tips)
	ui.add_child(retry_meter)
	retry_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	retry_meter.draw.connect(draw_retry)
	ui.add_child(prefs)
	tips.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lan.name = "Lan"
	add_child(lan)
	achievements.name = "Achievements"
	chat.name = "StoryChat"
	add_child(narration)
	add_child(chat)
	add_child(achievements)
	stats.name = "CoopStats"
	add_child(stats)
	settlement.name = "Settlement"
	add_child(settlement)
	title(true)

var quitting := false

func quit_game():
	if quitting: return
	quitting = true
	for button in ui.buttons: button.disabled = true
	soundtrack.shutdown()
	# Let the audio mixer release playback resources before closing the tree.
	await get_tree().create_timer(0.2,true,false,true).timeout
	get_tree().quit()

func _notification(what: int):
	if what==NOTIFICATION_WM_CLOSE_REQUEST: quit_game()

func _exit_tree():
	stats.save()
	chime.stop()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		var code: int = event.keycode if event.keycode else event.physical_keycode
		if mode==Mode.TITLE and not demo.menu:
			if code in [KEY_ENTER,KEY_KP_ENTER]:
				demo.menu = true
				demo.age = maxf(demo.age,1.84)
				demo.impact = true
				ui.panel.show()
				soundtrack.emit("ui_press")
			get_viewport().set_input_as_handled()
			return
		var browser: bool = mode==Mode.EDITOR and editor.in_browser and editor.visible
		if not prefs.visible and (browser or mode in [Mode.TITLE,Mode.LOBBY,Mode.SELECT,Mode.CARD,Mode.RESULT,Mode.PAUSE]) and ui.navigate(code):
			get_viewport().set_input_as_handled()
			return
	if prefs.visible and event is InputEventKey:
		prefs.handle(event)
		get_viewport().set_input_as_handled()
		return
	if mode==Mode.PLAY and event.is_action_pressed("show_keys"):
		show_keys = not show_keys
		get_viewport().set_input_as_handled()

var rule_readouts: Array[Label] = []

func update_rule_readouts():
	if rule_readouts.is_empty():
		for i in 2:
			var note := Label.new()
			note.position = Vector2(24 if i==1 else 1530,105)
			note.size = Vector2(366,0)
			note.add_theme_font_override("font",ui.font)
			note.add_theme_font_size_override("font_size",23)
			note.add_theme_color_override("font_color",PINK if i==1 else BLUE)
			note.add_theme_color_override("font_outline_color",Color(0.08,0.08,0.12,0.8))
			note.add_theme_constant_override("outline_size",3)
			note.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ui.add_child(note)
			rule_readouts.append(note)
	for i in 2:
		var lines := PackedStringArray()
		if mode==Mode.PLAY and actors.size()==2:
			for key in Maps.RULES:
				if not actors[i].rule_scales.has(key): continue
				var percent: float = actors[i].rule_scales[key]
				if not is_equal_approx(percent,100.0):
					lines.append("%s %s%%" % [Maps.RULES[key],str(int(percent)) if percent==floorf(percent) else String.num(percent,2)])
		rule_readouts[i].text = ("小粉" if i==1 else "小蓝")+"\n"+"\n".join(lines)
		rule_readouts[i].visible = not lines.is_empty()

func _process(dt):
	update_rule_readouts()
	tips.visible = mode==Mode.PLAY and show_keys
	retry_meter.visible = mode==Mode.PLAY
	if mode!=Mode.PLAY: return
	art.wind += dt
	art.effects.tick(self,dt)
	if entrance>0 and not lan.loading:
		entrance = maxf(0,entrance-dt)
		retry_meter.queue_redraw()
	cargo.update_feedback(dt)
	if counter_time>0:
		counter_time = maxf(0,counter_time-dt)
		retry_meter.queue_redraw()
	for j in shine.keys():
		if shine[j]<0.89 and shine[j]+dt>=0.89: soundtrack.emit("gem_echo")
		shine[j] += dt
		if shine[j]>1.18: shine.erase(j)
	for i in 2:
		var a = actors[i]
		var edge := ledge(i)
		a.dot_hint = Vector2.ZERO
		var goal := 0.0
		if not edge.is_empty():
			var side: float = edge[1]
			if a.crouched:
				a.dot_hint = wall_dot(edge[0],edge[2],side,i)
			elif absf(actors[1-i].position.x-edge[0])<220:
				goal = side
		a.offer = move_toward(a.offer,goal,dt*2.3)

func title(boot := false):
	narration.root.hide()
	chat.new_visit()
	audio.stop_gameplay()
	stats.leave()
	settlement.reset_journey()
	chime.stop()
	editor.testing = false
	prefs.hide()
	show_keys = false
	lan.close()
	editor.hide()
	mode = Mode.TITLE
	demo.start(self,boot)
	var names := ["开始","局域网双人","关卡成就","同行足迹","地图编辑器","设置","退出"]
	var actions := [select_level,lobby,achievements.browse,stats.browse,editor.enter,prefs.open,quit_game]
	ui.title_menu(names,actions)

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

func chapter_file(n: int) -> String:
	var matches := []
	for name in DirAccess.get_files_at(story_path):
		if name.begins_with("主线 %02d "%n) and name.ends_with(".json"):
			matches.append(name)
	if matches.size()!=1: return ""
	return story_path.path_join(matches[0])

func chapter_data(n: int) -> Dictionary:
	var path := chapter_file(n)
	if path.is_empty(): return {"error":"maps/ 中需要唯一的主线 %02d 地图 JSON"%n}
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null: return {"error":"无法读取主线地图："+path}
	var doc := Maps.decode(file.get_as_text())
	if doc.has("error"): return doc
	var problem := Maps.check(doc.items,doc.floating)
	if problem!="": return {"error":"第 %02d 关："%n+problem}
	var result := Maps.build(doc.items,doc.extent,"story"+str(n),doc.floating,doc.bg)
	result.narration = doc.narration
	result.chapter = n
	result.local_edit = true
	return result

func save_chapter(n: int,source: String) -> bool:
	var path := chapter_file(n)
	if path.is_empty() or source.is_empty(): return false
	var doc := Maps.decode(source)
	if doc.has("error") or Maps.check(doc.items,doc.floating)!="": return false
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file==null: return false
	file.store_string(source)
	file.close()
	return DirAccess.rename_absolute(path+".tmp",path)==OK

func load_chapter(n: int,story := false):
	var loaded := chapter_data(n)
	if loaded.has("error"):
		mode = Mode.SELECT
		ui.menu(["返回选关"],[select_level])
		ui.note(str(loaded.error),300,28)
		return
	custom = loaded
	load_level(0,false,story)

func select_level():
	if not prefs.flags.select:
		load_chapter(1)
		return
	mode = Mode.SELECT
	ui.menu([],[])
	ui.note("主线",57,53)
	for i in Campaign.COUNT:
		ui.add_button("%02d　%s" % [i+1,Campaign.NAMES[i]],load_chapter.bind(i+1),0)
	ui.add_button("自制地图",editor.browse,0)
	ui.column(0,186,112,41)

# Bundled entries are independent of the user's files, even for identical names.
func archive_names() -> Array:
	var names := ["我认为","我爱你",Valley.TITLE,Relay.TITLE]
	for i in LEVELS.size():
		names.append("旧版 %02d　%s" % [i+1,Campaign.LEGACY_NAMES[i]])
	return names

func play_archive(index:int):
	match index:
		0,1: load_chapter(index+7)
		2: play_valley()
		3: play_relay()
		_: load_level(index-3)

func pause_game():
	stats.flush()
	mode = Mode.PAUSE
	retry_elapsed = 0.0
	retry_meter.queue_redraw()
	var names := ["继续","重试","成就","同行足迹","设置"]
	var actions := [request_resume,retry_now,achievements.browse.bind(maxi(1,chapter)),stats.browse.bind(chapter),prefs.open]
	if level==0 and editor.testing:
		names.append("返回编辑器")
		actions.append(editor.enter)
	else:
		if chapter==0 and not lan.active():
			names.append("自制地图")
			actions.append(editor.browse)
		names.append("离开房间" if lan.active() else "回到标题")
		actions.append(title)
	ui.menu(names,actions,true)
	for j in ui.buttons.size():
		ui.buttons[j].position.y = 290+j*108
		ui.buttons[j].size.y = 90
	if not data.get("gems",[]).is_empty(): ui.note(count_text(),196,32)
	if lan.active() and lan.partner>0:
		var link = lan.peer.get_peer(lan.partner)
		if link:
			var ping = link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
			ui.note(("房主 · 小粉" if lan.is_host() else "客人 · 小蓝")+"　　往返延迟 %d ms" % ping,133,32)
	lan.sync_pause(true)

func retry_now():
	if mode not in [Mode.PLAY,Mode.PAUSE]: return
	if lan.is_guest():
		lan.request_retry()
	else:
		load_level(level)

func update_retry(dt: float) -> bool:
	var pressed := Input.is_action_pressed("restart")
	if not pressed: retry_latched = false
	if mode!=Mode.PLAY or not pressed or retry_latched or lan.loading:
		if retry_elapsed>0:
			retry_elapsed = 0
			retry_meter.queue_redraw()
		return false
	retry_elapsed += dt
	retry_meter.queue_redraw()
	if retry_elapsed+0.00001<RETRY_TIME: return false
	retry_latched = true
	retry_elapsed = 0.0
	retry_now()
	return true

func count_text() -> String:
	var count := 0
	for j in data.gems.size():
		if crystals & (1<<j): count += 1
	return "水晶之心　%d / %d" % [count,data.gems.size()]

func collect(mask: int):
	for j in data.get("gems",[]).size():
		if mask & ~crystals & (1<<j):
			shine[j] = 0.0
			counter_time = 2.6
			audio.event("gem")
	crystals = mask

func draw_retry():
	if mode==Mode.PLAY:
		art.effects.hud(self,retry_meter)
	if retry_elapsed<0.12 or mode!=Mode.PLAY: return
	var label := prefs.caption("restart")+"  重试　%.1f s" % (RETRY_TIME-retry_elapsed)
	retry_meter.draw_rect(Rect2(808,960,304,80),Color("252d43dd"))
	retry_meter.draw_string(ui.font,Vector2(808,1008),label,HORIZONTAL_ALIGNMENT_CENTER,304,25,Color.WHITE)
	retry_meter.draw_rect(Rect2(808,1033,304*retry_elapsed/RETRY_TIME,7),PINK)

func request_resume():
	if lan.is_guest():
		lan.request_pause(false)
	else:
		resume()

func resume():
	prefs.hide()
	ui.clear_menu()
	mode = Mode.PLAY
	lan.sync_pause(false)

func play_relay():
	start_custom(Relay.build().items,Relay.SIZE,"",true,0,Relay.BG)

func play_valley():
	start_custom(Valley.build(),Valley.SIZE,"valley",true)

func start_custom(items: Array,extent := Maps.DEFAULT_SIZE,scenery := "",featured := false,floating := 0,bg := "",opening_narration := {},display_name := ""):
	custom = Maps.build(items,extent,scenery,floating,bg)
	custom.narration = opening_narration.duplicate(true)
	custom.featured = featured
	custom.display_name = display_name
	load_level(0)

func load_level(n: int,death := false,story := false):
	audio.reset_round()
	chat.reset_view()
	settlement.reset()
	ropes = [{},{}]
	collapsing.clear()
	distance_boards.clear()
	dying = false
	if not death or n!=0:
		checkpoint = Vector2.ZERO
		crystals = 0
	touches.clear()
	shine.clear()
	counter_time = 0
	retry_elapsed = 0.0
	retry_latched = Input.is_action_pressed("restart")
	retry_meter.queue_redraw()
	prefs.hide()
	if world:
		world.free()
	level = n
	data = (custom if n==0 else LEVELS[n-1]).duplicate(true)
	chapter = data.get("chapter",0)
	achievements.reset(death)
	stats.begin()
	mode = Mode.PLAY
	helper = -1
	holder = -1
	swinger = -1
	reset_rope()
	linked_time = 0
	goal_ready = level!=6
	intro = 0
	fade = 0
	ui.begin()
	var start: Array = data.spawn if checkpoint==Vector2.ZERO else [checkpoint+Vector2(40,0),checkpoint-Vector2(40,0)]
	spawn_world(start)
	stage_name = "自制地图"
	if chapter>0: stage_name = Campaign.NAMES[chapter-1]
	elif n>0: stage_name = Campaign.LEGACY_NAMES[n-1]
	elif data.get("featured",false): stage_name = Valley.TITLE if data.theme=="valley" else Relay.TITLE
	elif not data.get("display_name","").is_empty(): stage_name = data.display_name.left(20)
	elif data.theme.begins_with("story"): stage_name = Campaign.NAMES[int(data.theme.trim_prefix("story"))-1]
	entrance = 0 if death else 2.65
	soundtrack.reset_scene()
	follow()
	lan.start_round(n)
	if checkpoint==Vector2.ZERO: narration.begin(data.get("narration",{}))

func spawn_world(start:Array):
	spring_timers.resize(data.get("springs",[]).size())
	spring_timers.fill(0.0)
	art.reset()
	art.show()
	world = Node2D.new()
	add_child(world)
	world_width = data.extent.x if level==0 else 0
	for p in data.land:
		world_width = maxf(world_width,p[1])
		make_land(p)
	actors = [Player.new("blue",BLUE,start[0]),Player.new("pink",PINK,start[1])]
	for a in actors:
		a.tuning = self
		a.energy = seconds
		world.add_child(a)
	cargo.setup(self)

func make_land(p: Array) -> StaticBody2D:
	var floor_body := StaticBody2D.new()
	var team: int = p[7] if p.size()>7 else -1
	floor_body.set_meta("team",team)
	floor_body.collision_layer = 1 if team==-1 else 4<<team
	floor_body.collision_mask = 0
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	var rect := Maps.collider(p)
	shape.position = rect.get_center()
	shape.shape.size = rect.size
	if p.size()>4 and p[4]:
		shape.one_way_collision = true
		shape.one_way_collision_margin = 2
		shape.rotation = deg_to_rad(p[5])
		if p[5] in [90,270]: shape.shape.size = Vector2(rect.size.y,rect.size.x)
	floor_body.add_child(shape)
	world.add_child(floor_body)
	if p.size()>12 and p[12]>0:
		distance_boards.append({"body":floor_body,"rect":rect,"threshold":p[12],"disappear_far":p[14] if p.size()>14 else false,"active":false,"layer":floor_body.collision_layer})
		floor_body.collision_layer = 0
	if p.size()>10 and p[10]>0:
		collapsing.append({"body":floor_body,"rect":rect,"delay":p[10],"restore":p[11],"time":-1.0,"down":false,"fall_age":0.0,"once":p[13] if p.size()>13 else false,"team":team})
	return floor_body

func follow():
	if level==0:
		var a: Vector2 = actors[0].position
		var b: Vector2 = actors[1].position
		var span := (a-b).abs()+Vector2(240,320)
		var factor := maxf(1.0,maxf(span.x/1920.0,span.y/1080.0))
		var half := Vector2(960,540)*factor
		var center := (a+b)*0.5-Vector2(0,50)
		for axis in 2:
			var edge: float = data.extent[axis]
			center[axis] = edge*0.5 if edge<=half[axis]*2 else clampf(center[axis],half[axis],edge-half[axis])
		camera.zoom = Vector2.ONE/factor
		center.y = minf(center.y,minf(a.y,b.y)+half.y-135)
		camera.position = center.round()
		camera.force_update_scroll()
		art.queue_redraw()
		return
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

func at_goal(i: int) -> bool:
	var delta: Vector2 = actors[i].position - (data.goals[i] if data.has("goals") else data.goal)
	if Maps.free_placement("goal",data.get("floating",0)):
		return absf(delta.x)<=110 and delta.y>=-164 and delta.y<=actors[i].height
	return absf(delta.x) <= 110 and absf(delta.y) < 1

func transition(target: int,fallen := 0):
	if mode!=Mode.PLAY: return
	if target!=level and chapter==6 and data.get("chats",[]).any(func(scene): return scene.id=="c06_together"):
		chat.scan_points()
		if chat.active_id=="c06_together" or chat.waiting.any(func(scene): return scene.id=="c06_together"):
			return
	if target!=level:
		if chapter==Campaign.COUNT and not editor.testing:
			prefs.unlock()
			lan.unlock_partner()
		achievements.finish()
		stats.finish()
		if not editor.testing:
			settlement.remember_level()
			if settlement.is_final(target): settlement.capture(target)
		audio.event("ending" if settlement.is_final(target) else "clear")
	else:
		stats.death(fallen)
		audio.event("death")
	dying = target==level
	death_time = 0
	if dying:
		achievements.failed = true
		for a in actors: a.hide()
		art.queue_redraw()
	mode = Mode.FADE
	destination = target
	fade = 0

func _physics_process(dt):
	lan.tick(dt)
	if prefs.visible or prefs.block_tick:
		prefs.block_tick = false
		return
	if update_retry(dt): return
	if mode==Mode.EDITOR:
		if Input.is_action_just_pressed("pause_game"): editor.cancel()
		return
	if mode==Mode.RESULT: return
	if lan.is_guest() and mode in [Mode.PLAY,Mode.PAUSE,Mode.FADE]:
		lan.guest_controls(dt)
		return
	if lan.loading:
		return
	if mode==Mode.TITLE:
		if demo.menu and Input.is_key_pressed(KEY_L): lobby()
		else: demo.tick(self,dt)
		return
	if Input.is_action_just_pressed("pause_game"):
		match mode:
			Mode.SELECT, Mode.LOBBY, Mode.CARD: title()
			Mode.PLAY: pause_game()
			Mode.PAUSE: resume()
		return
	if mode == Mode.FADE:
		fade += dt
		death_time = fade
		art.queue_redraw()
		ui.veil.color = Color(0,0,0,smoothstep(0.35 if dying else 0.05,fade_seconds+(0.55 if dying else 0),fade))
		if fade >= fade_seconds+(0.55 if dying else 0):
			if not dying and settlement.is_final(destination):
				settlement.open()
			else: advance_after_clear(destination)
		return
	if mode != Mode.PLAY:
		return
	for n in range(1,LEVELS.size()+1):
		if level!=0 and Input.is_action_just_pressed("level_" + str(n)):
			load_level(n)
			return
	stats.tick(dt)
	actors[0].keys = lan.take_input() if lan.is_host() else Player.read_keys("blue")
	actors[1].keys = Player.read_network_keys() if lan.is_host() else Player.read_keys("pink")
	intro += dt
	ui.veil.color = Color(0,0,0,1-smoothstep(0,fade_seconds,intro))
	if not step_motion(dt): return
	if level==0:
		var hit_spike := 0
		for i in 2:
			var a = actors[i]
			var body: Rect2 = a.hurtbox()
			for spike in data.spikes:
				if Maps.hit(spike,i,body):
					achievements.event("spike",i)
					hit_spike |= 1<<i
		if hit_spike:
			transition(0,hit_spike)
			return
		if Zones.after(self):
			var blocked := 0
			for zone in data.zones:
				if zone.kind in ["no_pink","no_blue"]:
					var who := int(zone.kind=="no_pink")
					if Maps.bounds(zone).intersects(actors[who].hurtbox()): blocked |= 1<<who
			transition(0,blocked)
			return
	if data.has("gems"):
		for j in data.gems.size():
			if crystals & (1<<j): continue
			for actor in actors:
				if Zones.body(actor).grow(21).has_point(data.gems[j]):
					achievements.event("gem",actors.find(actor))
					collect(crystals | (1<<j))
					break
	achievements.tick(dt)
	art.update_hint(dt)
	for a in actors:
		a.animate(dt)
	if level == 1:
		var d: Vector2 = (actors[0].position - actors[1].position).abs()
		if d.x <= Player.HALF*2+0.5 and d.y <= 84.5:
			transition(2)
	elif not goal_ready:
		if holder>=0 and actors[1-holder].remaining>0 and actors[holder].position.y<550:
			linked_time += dt
			goal_ready = linked_time>=link_seconds-0.00001
		else:
			linked_time = 0
	elif at_goal(0) and at_goal(1):
		transition(level+1)
	follow()

# Guest replay shares the actual movement physics. Only the host advances
# board state, death, collectibles, checkpoints and level transitions.
func step_motion(dt: float,predicting := false) -> bool:
	cargo.prepare_players()
	for j in spring_timers.size():
		spring_timers[j] = maxf(0.0,spring_timers[j]-dt)
	if not predicting:
		update_collapse(dt)
		update_distance_boards()
	for i in 2:
		var a = actors[i]
		Zones.before(self,i,dt)
		a.update_lock(dt,Zones.value(a,"seconds",seconds),Zones.value(a,"refill_seconds",refill_seconds),helper<0)
		a.wave_timer = maxf(0,a.wave_timer-dt)
		a.wave_age += dt
	cargo.interact()
	if helper >= 0:
		lift(dt)
	else:
		update_links(dt)
		for i in 2:
			if actors[i].using(Player.WAVE):
				send_wave(i)
		# Resolve the lower body first, independent of colour.
		var lower := 0 if actors[0].position.y >= actors[1].position.y else 1
		for i in [lower,1-lower]:
			var a = actors[i]
			if holder>=0:
				continue
			if not ropes[i].is_empty():
				activate_rope(i)
				swing(dt)
				store_rope(i)
				restore_rope_view()
			else:
				a.walk(dt,actors[1-i],Zones.value(a,"speed",speed),Zones.value(a,"speed",crouch_speed),Zones.value(a,"gravity",gravity),Zones.value(a,"jump",jump),terminal)
			a.position.x = clampf(a.position.x,32,world_width-32)
			if not predicting and a.position.y > (data.extent.y+85 if level==0 else 1165):
				var fallen := 0
				for j in 2:
					if actors[j].position.y>(data.extent.y+85 if level==0 else 1165): fallen |= 1<<j
				transition(level,fallen)
				return false
			if not spring_timers.is_empty():
				spring(i)
		if holder<0 and swinger<0:
			try_reach()
		if helper<0:
			hold_hands()
	cargo.tick(dt)
	return true

# Shared edge geometry. The passive gesture never changes collision or starts a lift.
func wall_dot(x: float,top: float,side: float,team := -1) -> Vector2:
	var target := top+reach_height
	var best := top
	for p in data.land:
		if team>=0 and p.size()>7 and p[7] not in [-1,team]: continue
		var wall := Maps.collider(p)
		if absf((wall.end.x if side>0 else wall.position.x)-x)>0.1: continue
		if wall.position.y>target or wall.end.y<=top: continue
		var y := minf(target,wall.end.y-1)
		if y<=best: continue
		var exposed := true
		for neighbor in data.land:
			if team>=0 and neighbor.size()>7 and neighbor[7] not in [-1,team]: continue
			if Maps.collider(neighbor).has_point(Vector2(x+side,y)):
				exposed = false
				break
		if exposed: best = y
	return Vector2(x,best) if best>top else Vector2.ZERO

func ledge(i: int) -> Array:
	if helper>=0 or holder>=0 or swinger>=0: return []
	var high = actors[i]
	var low = actors[1-i]
	var delta: Vector2 = low.position-high.position
	if high.remaining>0 or delta.y<25 or absf(delta.x)<1: return []
	var side := signf(delta.x)
	for p in data.land:
		if p.size()>7 and p[7] not in [-1,i]: continue
		if p.size()>4 and p[4] and p[5]!=0: continue
		var edge: float = p[1] if side>0 else p[0]
		if absf(high.position.y-p[2])>1 or absf(high.position.x-edge)>72: continue
		if (low.position.x-edge)*side<Player.HALF-1: continue
		if (high.position.x-edge)*side>Player.HALF: continue
		return [edge,side,p[2]]
	return []

func try_reach():
	for i in 2:
		var high = actors[i]
		var low = actors[1-i]
		high.arm = Vector2.ZERO
		if not high.crouched or not high.grounded_now(): continue
		var info := ledge(i)
		if info.is_empty(): continue
		var edge: float = info[0]
		var side: float = info[1]
		var delta: Vector2 = low.position-high.position
		high.facing = int(side)
		high.arm = Vector2(edge-high.position.x+side*12,20+sin(high.clock*5)*4)
		if low.remaining>0 or delta.y>reach_height or absf(delta.x)>reach_width or absf(low.position.x-edge)>78:
			continue
		helper = i
		stats.event("hands",i)
		achievements.event("grasp",i)
		audio.event("grasp",i)
		pull_time = 0
		origin = low.position
		brace = high.position
		landing = Vector2(edge-side*44,info[2])
		for a in actors:
			a.velocity = Vector2.ZERO
			a.jump_age = -1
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
		low.position = landing
		high.arm = Vector2.ZERO
		low.arm = Vector2.ZERO
		stats.event("rescues",helper)
		audio.event("lift",helper)
		achievements.event("lift",helper)
		helper = -1

# Saved maps keep stable preset IDs even when a designer retunes launch speeds.
func spring_speed(preset: int,fixed := false) -> float:
	var slot := Maps.POWERS.find(preset)
	if fixed or slot<0: return float(preset)
	return [center_launch,left_launch,right_launch][slot]

func pad_speed(pad: Array,j: int) -> float:
	if pad.size()==3: return [center_launch,left_launch,right_launch][j]
	return spring_speed(pad[3],pad.size()>5 and pad[5])

func launch_distance(v: float) -> float:
	# walk() updates velocity before displacement. Count positive ascent ticks.
	var dt := 1.0/Engine.physics_ticks_per_second
	var ticks := floorf(v/(gravity*dt))
	return maxf(0,ticks*dt*(v-gravity*dt*(ticks+1)*0.5))

func spring(i: int):
	var a = actors[i]
	if a.remaining>0: return
	for j in data.springs.size():
		var pad = data.springs[j]
		if (pad[2]!=-1 and i!=pad[2]) or spring_timers[j]>0.00001: continue
		var deg: int = pad[4] if pad.size()>4 else 0
		var n: Vector2 = Maps.NORMALS[int(deg/90.0)]
		var pad_half: float = float(pad[6])/2 if pad.size()>6 else SPRING_HALF_WIDTH
		var pad_height: float = float(pad[7]) if pad.size()>7 else 36.0
		var center: Vector2 = a.position-Vector2(0,a.height/2)
		var gap: Vector2 = center-Vector2(pad[0],pad[1])
		var half := Vector2(Player.HALF,a.height/2)
		var distance := gap.dot(n)-half.dot(n.abs())
		if Maps.free_placement("spring",data.get("floating",0)):
			if distance< -maxf(1,-a.velocity.dot(n)/Engine.physics_ticks_per_second) or distance>maxf(18,pad_height) or a.velocity.dot(n)>0: continue
			if absf(gap.dot(n.orthogonal()))>pad_half+half.dot(n.orthogonal().abs())+6: continue
		elif deg==0:
			if distance< -12 or distance>maxf(20,pad_height) or a.velocity.y< -1 or absf(gap.x)>pad_half+Player.HALF-6: continue
		else:
			if distance< -12 or distance>maxf(22,pad_height) or a.velocity.dot(n)>gravity/Engine.physics_ticks_per_second+0.1: continue
			if absf(gap.dot(n.orthogonal()))>=pad_half+half.dot(n.orthogonal().abs())+6: continue
		spring_timers[j] = spring_cooldown
		if a.can_stand(): a.set_crouch(false)
		if not ropes[i].is_empty():
			activate_rope(i)
			detach()
			store_rope(i)
			restore_rope_view()
		var v := pad_speed(pad,j)
		a.velocity = a.velocity.slide(n)*spring_side_retention+n*v
		if n.x!=0: a.momentum = true
		a.launched = true
		achievements.event("spring",i)
		audio.event("spring",i)
		a.clear_head_jump()
		return

func send_wave(i: int):
	var source = actors[i]
	var target = actors[1-i]
	if source.wave_timer>0.00001 or holder>=0:
		return
	source.wave_timer = Zones.value(source,"wave_cooldown",wave_cooldown)
	source.wave_age = 0
	var offset: Vector2 = target.position-source.position+Vector2(0,(source.height-target.height)/2)
	var distance := offset.length()
	var radius := Zones.value(source,"wave_radius",wave_radius)
	if distance>=radius or target.remaining>0:
		return
	var impulse := offset.normalized()*Zones.value(source,"wave_force",wave_force)*(1.0-distance/radius)
	if impulse.length()>0:
		achievements.event("wave",i)
		stats.event("waves",i)
		audio.event("wave",i)
	apply_impulse(target,impulse)
	if source.remaining<=0:
		apply_impulse(source,-impulse*Zones.value(source,"recoil_ratio",recoil_ratio))

func apply_impulse(target,impulse: Vector2):
	target.velocity += impulse
	target.momentum = true
	target.launched = true
	target.clear_head_jump()

func partner_hook(i: int) -> bool:
	if helper>=0 or holder>=0 or not ropes[i].is_empty():
		return false
	var a = actors[i]
	var anchor = actors[1-i]
	return a.remaining<=0 and anchor.remaining>0 and a.position.y>=anchor.position.y-0.1 and a.position.distance_to(anchor.position)<=hook_range

func socket(i: int) -> Vector2:
	if helper>=0 or holder>=0 or not ropes[i].is_empty() or actors[i].remaining>0: return Vector2.ZERO
	var origin_point: Vector2 = actors[i].position
	var best: float = hook_range
	var point := Vector2.ZERO
	for pin in data.get("anchors",[]):
		var d := origin_point.distance_to(pin)
		if origin_point.y>=pin.y and d<=best:
			best = d
			point = pin
	return point

func can_hook(i: int) -> bool:
	return cargo.held_by(i)==null and (partner_hook(i) or socket(i)!=Vector2.ZERO)

func rope_end(i: int) -> Vector2:
	return fixed_anchor if fixed_anchor!=Vector2.ZERO else actors[1-i].position

func reset_rope():
	fixed_anchor = Vector2.ZERO
	rope_length = 0
	original_rope = 0

func detach(manual := false):
	if manual and swinger>=0: achievements.event("release",swinger)
	if swinger>=0: audio.event("release",swinger)
	var a = actors[swinger]
	a.momentum = not a.grounded_now() and a.remaining<=0
	a.clear_head_jump()
	swinger = -1
	reset_rope()

func activate_rope(i: int):
	swinger = i
	fixed_anchor = ropes[i].get("pin",Vector2.ZERO)
	rope_length = ropes[i].get("length",0.0)
	original_rope = ropes[i].get("original",0.0)

func store_rope(i: int):
	ropes[i] = {} if swinger<0 else {"pin":fixed_anchor,"length":rope_length,"original":original_rope}

func restore_rope_view():
	swinger = -1
	reset_rope()
	for i in 2:
		if not ropes[i].is_empty():
			activate_rope(i)
			return

func update_links(dt):
	for a in actors: a.arm = Vector2.ZERO
	if holder>=0 and (actors[holder].remaining<=0 or not actors[holder].using(Player.DOWN)): holder = -1
	for i in 2:
		if ropes[i].is_empty(): stats.reel(1-i,false,dt)
		if not ropes[i].is_empty():
			activate_rope(i)
			if actors[i].using(Player.HOOK) or actors[i].remaining>0 or (fixed_anchor==Vector2.ZERO and actors[1-i].remaining<=0):
				detach(actors[i].using(Player.HOOK))
				stats.reel(1-i,false,dt)
			else:
				var pull: bool = fixed_anchor==Vector2.ZERO and actors[1-i].using(Player.REEL)
				var before_reel := rope_length
				rope_length = move_toward(rope_length,minf(min_rope,original_rope) if pull else original_rope,reel_speed*dt)
				stats.reel(1-i,pull and rope_length<before_reel-0.001,dt)
				if pull and rope_length<before_reel-0.001: audio.event("reel",1-i)
				if pull and rope_length<before_reel-0.001: achievements.event("reel",1-i)
			store_rope(i)
		elif actors[i].using(Player.HOOK) and can_hook(i):
			var pin := Vector2.ZERO if partner_hook(i) else socket(i)
			ropes[i] = {"pin":pin,"length":actors[i].position.distance_to(actors[1-i].position if pin==Vector2.ZERO else pin)}
			ropes[i].original = ropes[i].length
			achievements.event("hook",i)
			stats.event("hooks",i)
			audio.event("hook",i)
			actors[i].clear_head_jump()
	restore_rope_view()
	resolve_swing_pair(dt)

func terrain_floor(a) -> bool:
	if a.restored_floor>=0: return a.restored_floor==2
	if not a.is_on_floor(): return false
	for j in a.get_slide_collision_count():
		var hit = a.get_slide_collision(j)
		if hit.get_collider() is StaticBody2D and hit.get_normal().dot(Vector2.UP)>0.65: return true
	return false

func resolve_swing_pair(dt: float):
	var both: bool = not ropes[0].is_empty() and not ropes[1].is_empty()
	for i in 2:
		if both: actors[i].add_collision_exception_with(actors[1-i])
		else: actors[i].remove_collision_exception_with(actors[1-i])
	if not both: return
	var delta: Vector2 = actors[1].position-actors[0].position
	var scaled := delta/Vector2(64,84)
	if scaled.length()>=1: return
	var normal := delta.normalized() if delta.length()>0.1 else Vector2.RIGHT
	var approach: float = (actors[1].velocity-actors[0].velocity).dot(normal)
	var force := minf(160,maxf(0,-approach)*0.5+(1-scaled.length())*900*dt)
	actors[0].velocity -= normal*force
	actors[1].velocity += normal*force

func update_distance_boards():
	if actors.size()!=2: return
	var separation: float = actors[0].position.distance_to(actors[1].position)
	for board in distance_boards:
		var was_active: bool = board.active
		var requested: bool = separation<=board.threshold if board.disappear_far else separation>=board.threshold
		if not requested: board.active = false
		elif not board.active and not board_obstructed(board): board.active = true
		board.body.collision_layer = board.layer if board.active else 0
		if intro>0.5 and board.active and not was_active:
			achievements.event("distance_near" if board.disappear_far else "distance_far")

func board_obstructed(board: Dictionary) -> bool:
	var interior: Rect2 = board.rect.grow(-0.5)
	for actor in actors:
		if Zones.body(actor).intersects(interior): return true
	var query := PhysicsShapeQueryParameters2D.new()
	var shape := RectangleShape2D.new()
	shape.size = interior.size
	query.shape = shape
	query.transform = Transform2D(0,interior.get_center())
	query.collision_mask = 15
	if cargo.obstructed(interior): return true
	var excluded: Array[RID] = [board.body.get_rid()]
	for actor in actors: excluded.append(actor.get_rid())
	query.exclude = excluded
	query.collide_with_areas = false
	return not get_world_2d().direct_space_state.intersect_shape(query,1).is_empty()

func update_collapse(dt: float):
	for tile in collapsing:
		if tile.down:
			tile.fall_age += dt
			tile.time -= dt
			var blocked := cargo.obstructed(tile.rect.grow(2))
			for a in actors:
				if Zones.body(a).intersects(tile.rect.grow(2)): blocked = true
			if tile.time<=0 and not blocked and not tile.once and tile.fall_age>=0.32:
				tile.down = false
				tile.time = -1.0
				tile.body.process_mode = Node.PROCESS_MODE_INHERIT
		else:
			if tile.team==-1 and tile.time<0 and cargo.standing_on(tile.body): tile.time = tile.delay
			for i in 2:
				if tile.team not in [-1,i]: continue
				var a = actors[i]
				if not a.is_on_floor(): continue
				if absf(a.position.y-tile.rect.position.y)<3 and a.position.x>tile.rect.position.x-25 and a.position.x<tile.rect.end.x+25:
					if tile.time<0: tile.time = tile.delay
			if tile.time>=0:
				tile.time -= dt
				if tile.time<=0:
					tile.down = true
					tile.fall_age = 0.0
					tile.time = tile.restore
					tile.body.process_mode = Node.PROCESS_MODE_DISABLED

func hold_hands():
	for i in 2:
		var high = actors[i]
		var low = actors[1-i]
		if high.remaining<=0 or not high.using(Player.DOWN):
			continue
		var gap: Vector2 = low.position-high.position
		var ray := PhysicsRayQueryParameters2D.create(high.position-Vector2(0,10),high.position+Vector2(0,58),high.terrain_mask)
		if holder<0 and not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		high.arm = Vector2(high.facing*12,56)
		if holder<0 and absf(gap.x)<=hold_width and gap.y>=83 and gap.y<=hold_height and low.remaining<=0:
			for j in 2:
				if not ropes[j].is_empty():
					activate_rope(j)
					detach()
					store_rope(j)
			restore_rope_view()
			holder = i
			stats.event("hands",i)
			achievements.event("grasp",i)
			audio.event("grasp",i)
			achievements.event("held",i)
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
	var anchor: Vector2 = rope_end(swinger)
	var axis: float = a.move_axis()
	var speed := Zones.value(a,"speed",self.speed)
	var gravity := Zones.value(a,"gravity",self.gravity)
	var jump := Zones.value(a,"jump",self.jump)
	var grounded: bool = terrain_floor(a)
	if grounded:
		a.velocity.x = axis*speed
		if a.using(Player.JUMP):
			a.velocity.y = -jump
			a.jump_age = 0
	else:
		a.velocity.x += axis*swing_accel*dt
	a.trim_jump(dt)
	a.velocity.y += gravity*dt
	a.accelerate(dt)
	a.velocity = a.velocity.limit_length(swing_limit)
	if axis:
		a.facing = signi(int(axis))
	# A slack rope exerts no force. Project only the excess radial motion.
	var predicted: Vector2 = a.position+a.velocity*dt-anchor
	if predicted.length()>rope_length:
		var allowed := predicted.limit_length(rope_length)
		a.velocity = (anchor+allowed-a.position)/dt
	a.slide_step()
	var radial: Vector2 = a.position-anchor
	# Do not accumulate impossible shortening when a solid blocks the pull.
	if radial.length()>rope_length:
		rope_length = minf(original_rope,radial.length())
	if radial.length()>=rope_length-0.1:
		var normal := radial.normalized()
		a.velocity -= normal*maxf(0,a.velocity.dot(normal))
	if terrain_floor(a) and not grounded:
		detach()


func advance_after_clear(target: int):
	if target==level:
		load_level(level,true)
	elif editor.testing:
		editor.enter("试玩成功　·　已返回编辑器")
	elif chapter>0 and chapter<Campaign.COUNT:
		load_chapter(chapter+1)
	else:
		settlement.reset_journey()
		lan.return_to_maps()
		if chapter==0:
			editor.browse()
		elif lan.is_host():
			select_level()
		else:
			title()
