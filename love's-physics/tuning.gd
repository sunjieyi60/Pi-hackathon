extends RefCounted

# Only these numeric fields may be updated. Their defaults live in game.gd.
const FIELDS := {
	"CARRY_REACH":["carry_reach",20,300],
	"THROW_SPEED":["throw_speed",1,4000],
	"THROW_VELOCITY_INHERIT":["throw_inherit",0,1],
	"OBJECT_GROUND_BRAKE":["object_brake",0,10000],
	"MIN_JUMP_RATIO":["min_jump",0.1,1],
	"FULL_JUMP_HOLD":["full_hold",0.05,0.4],
	"HAZARD_INSET":["hurt_inset",0,15],
	"BOOST_ACCEL":["boost_accel",1,16000],
	"BOOST_LIMIT":["boost_limit",1,4000],
	"MOVE_SPEED": ["speed", 1, 3000],
	"CROUCH_SPEED": ["crouch_speed", 1, 3000],
	"JUMP_SPEED": ["jump", 1, 4000],
	"GRAVITY": ["gravity", 1, 10000],
	"FALL_SPEED_LIMIT": ["terminal", 1, 5000],
	"HEAD_JUMP_BUFFER": ["head_buffer", 0, 1],
	"HEAD_JUMP_GRACE": ["head_grace", 0, 1],
	"LOADED_JUMP_HEIGHT_RATIO": ["loaded_ratio", 0.01, 1],
	"AIR_CONTROL_ACCEL": ["air_control", 0, 10000],
	"AIR_DRAG": ["air_drag", 0, 10000],
	"LAND_BRAKE": ["land_brake", 1, 20000],
	"LOCK_DURATION": ["seconds", 0.5, 15],
	"LOCK_REFILL_TIME": ["refill_seconds", 1, 30],
	"LOCK_MIN_ENERGY": ["lock_min_energy", 0.01, 15],
	"PULL_HEIGHT": ["reach_height", 25, 600],
	"PULL_WIDTH": ["reach_width", 1, 600],
	"PULL_TIME": ["pull_seconds", 0.1, 5],
	"HOLD_WIDTH": ["hold_width", 1, 300],
	"HOLD_HEIGHT": ["hold_height", 84, 500],
	"LEVEL_06_HOLD_TIME": ["link_seconds", 0.05, 15],
	"SPRING_STANDARD": ["center_launch", 1, 4000],
	"SPRING_MEDIUM": ["left_launch", 1, 4000],
	"SPRING_HIGH": ["right_launch", 1, 4000],
	"SPRING_COOLDOWN": ["spring_cooldown", 0.1, 5],
	"WAVE_RADIUS": ["wave_radius", 1, 3000],
	"WAVE_FORCE": ["wave_force", 0, 5000],
	"WAVE_RECOIL_RATIO": ["recoil_ratio", 0, 1],
	"WAVE_COOLDOWN": ["wave_cooldown", 0, 10],
	"HOOK_RANGE": ["hook_range", 1, 4000],
	"SWING_ACCEL": ["swing_accel", 0, 10000],
	"SWING_SPEED_LIMIT": ["swing_limit", 1, 6000],
	"REEL_SPEED": ["reel_speed", 40, 800],
	"MIN_ROPE_LENGTH": ["min_rope", 108, 300],
	"LEVEL_FADE_TIME": ["fade_seconds", 0.1, 5],
	"HINT_FADE_RATE": ["hint_rate", 0.1, 30],
	"WALK_ANIMATION_RATE": ["stride_rate", 1, 80],
	"IDLE_ANIMATION_RATE": ["idle_rate", 0, 30],
	"IDLE_AMPLITUDE": ["idle_amplitude", 0, 10],
	"POSE_SPEED": ["pose_speed", 10, 3000],
	"EDITOR_SNAP": ["editor_snap", 1, 200],
	"EDITOR_GRID": ["editor_grid", 1, 400],
	"EDITOR_ZOOM_FACTOR": ["editor_zoom", 1.01, 3],
	"EDITOR_HISTORY": ["editor_history", 1, 500],
	"LAN_PORT": ["lan_port", 1024, 65535],
	"LAN_CONNECT_TIMEOUT": ["connect_timeout", 1, 120],
	"LAN_READY_TIMEOUT": ["ready_timeout", 1, 120],
	"LAN_INPUT_TIMEOUT": ["input_timeout", 0.05, 5],}

static func load_settings(game: Node):
	var path := "res://.env"
	if not OS.has_feature("editor"):
		path = OS.get_executable_path().get_base_dir().path_join(".env")
	if not FileAccess.file_exists(path): return
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null:
		push_warning("无法读取 "+path+"，使用默认参数")
		return
	for issue in apply_text(game,file.get_as_text()):
		push_warning(".env "+issue)

static func apply_text(game: Node,source: String) -> PackedStringArray:
	var errors := PackedStringArray()
	var seen := {}
	var line_no := 0
	for raw in source.trim_prefix(String.chr(0xfeff)).split("\n"):
		line_no += 1
		var line := raw.get_slice("#",0).strip_edges()
		if line.is_empty(): continue
		var pair := line.split("=",true,1)
		var key := pair[0].strip_edges()
		var prefix := "第 %d 行 " % line_no
		if pair.size()!=2 or not FIELDS.has(key):
			errors.append(prefix+"格式错误或参数名未知")
			continue
		if seen.has(key):
			errors.append(prefix+key+" 重复，保留首次有效设置")
			continue
		var entry: Array = FIELDS[key]
		var text := pair[1].strip_edges()
		var integer := typeof(game.get(entry[0]))==TYPE_INT
		if not text.is_valid_float() or (integer and not text.is_valid_int()):
			errors.append(prefix+key+" 需要有效数字"+("（整数）" if integer else ""))
			continue
		var value := text.to_float()
		if not is_finite(value) or value<entry[1] or value>entry[2]:
			errors.append(prefix+key+" 超出范围 [%s, %s]" % [entry[1],entry[2]])
			continue
		seen[key] = true
		if integer: game.set(entry[0],int(value))
		else: game.set(entry[0],value)
	return errors
