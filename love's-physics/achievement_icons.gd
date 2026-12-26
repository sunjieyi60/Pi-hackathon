extends RefCounted

# Generated atlas is kept intact; regions isolate each illustration without resampling.
const ATLAS_PATH := "res://assets/achievements/atlas.png"
const SPECIAL := ["meet","shoulder","steady","support","links","pin","bounce","wave","exchange","zone","spikes","final","secret"]
const ROW_Y := [208,397,590,785,970,1168,1375]
const ROW_H := [170,168,170,165,178,170,160]
static var cache := {}
static var atlas: Texture2D
static var muted_shader: Shader

static func index(id: String) -> int:
	id = {"distance":"clear_4","see":"clear_7"}.get(id,id)
	const SLOTS := {"ledge":24,"duo_lock":26,"hanging":27,"three_pins":28,"reel":29,
		"near_far":30,"crumble":34,"bridge":31,"amplified":32,"carry_pair":33,
		"throw_pair":35,"mobile_pad":13,"clean_six":21}
	if SLOTS.has(id): return SLOTS[id]
	for prefix in ["clear_","gems_","perfect_"]:
		if id.begins_with(prefix):
			var n := int(id.trim_prefix(prefix))
			if n in range(1,9): return ["clear_","gems_","perfect_"].find(prefix)*8+n-1
	var n := SPECIAL.find(id)
	return 24+n if n>=0 else -1

static func texture(id: String) -> Texture2D:
	var slot := index(id)
	if slot<0: return null
	if cache.has(id): return cache[id]
	if atlas==null:
		atlas = load(ATLAS_PATH) as Texture2D
		if atlas==null: return null
	var icon := AtlasTexture.new()
	icon.atlas = atlas
	var row := slot/6
	icon.region = Rect2((slot%6)*158,ROW_Y[row],158,ROW_H[row])
	icon.filter_clip = true
	cache[id] = icon
	return icon

static func view(id: String,size: float,locked := false) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture(id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size = Vector2.ONE*size
	if locked:
		if muted_shader==null:
			muted_shader = Shader.new()
			muted_shader.code = "shader_type canvas_item; void fragment(){ vec4 p=texture(TEXTURE,UV); float g=dot(p.rgb,vec3(0.299,0.587,0.114)); COLOR=vec4(vec3(g),p.a*0.50); }"
		var material := ShaderMaterial.new()
		material.shader = muted_shader
		icon.material = material
	return icon
