extends RefCounted

# Only indexed textures are resolved; map files cannot supply resource paths.
const SHEETS := {
	"base":[preload("res://assets/tiles/base.png"),18],
	"stone":[preload("res://assets/tiles/stone.png"),18],
	"rock":[preload("res://assets/tiles/rock.png"),18],
	"marble":[preload("res://assets/tiles/marble.png"),18],
	"sand":[preload("res://assets/tiles/sand.png"),18],
	"food":[preload("res://assets/tiles/food.png"),18],
	"line":[preload("res://assets/tiles/line.png"),16],
	"backgrounds":[preload("res://assets/tiles/backgrounds.png"),24],
	"characters":[preload("res://assets/tiles/characters.png"),24]
}
const SKY := {
	"sky_backgroundCastles":preload("res://assets/sky/backgroundCastles.png"),
	"sky_backgroundColorDesert":preload("res://assets/sky/backgroundColorDesert.png"),
	"sky_backgroundColorFall":preload("res://assets/sky/backgroundColorFall.png"),
	"sky_backgroundColorForest":preload("res://assets/sky/backgroundColorForest.png"),
	"sky_backgroundColorGrass":preload("res://assets/sky/backgroundColorGrass.png"),
	"sky_backgroundDesert":preload("res://assets/sky/backgroundDesert.png"),
	"sky_backgroundEmpty":preload("res://assets/sky/backgroundEmpty.png"),
	"sky_backgroundForest":preload("res://assets/sky/backgroundForest.png"),
	"sky_bush1":preload("res://assets/sky/bush1.png"),
	"sky_bush2":preload("res://assets/sky/bush2.png"),
	"sky_bush3":preload("res://assets/sky/bush3.png"),
	"sky_bush4":preload("res://assets/sky/bush4.png"),
	"sky_bushAlt1":preload("res://assets/sky/bushAlt1.png"),
	"sky_bushAlt2":preload("res://assets/sky/bushAlt2.png"),
	"sky_bushAlt3":preload("res://assets/sky/bushAlt3.png"),
	"sky_bushAlt4":preload("res://assets/sky/bushAlt4.png"),
	"sky_bushOrange1":preload("res://assets/sky/bushOrange1.png"),
	"sky_bushOrange2":preload("res://assets/sky/bushOrange2.png"),
	"sky_bushOrange3":preload("res://assets/sky/bushOrange3.png"),
	"sky_bushOrange4":preload("res://assets/sky/bushOrange4.png"),
	"sky_cloud1":preload("res://assets/sky/cloud1.png"),
	"sky_cloud2":preload("res://assets/sky/cloud2.png"),
	"sky_cloud3":preload("res://assets/sky/cloud3.png"),
	"sky_cloud4":preload("res://assets/sky/cloud4.png"),
	"sky_cloud5":preload("res://assets/sky/cloud5.png"),
	"sky_cloud6":preload("res://assets/sky/cloud6.png"),
	"sky_cloud7":preload("res://assets/sky/cloud7.png"),
	"sky_cloud8":preload("res://assets/sky/cloud8.png"),
	"sky_cloudLayer1":preload("res://assets/sky/cloudLayer1.png"),
	"sky_cloudLayer2":preload("res://assets/sky/cloudLayer2.png"),
	"sky_cloudLayerB1":preload("res://assets/sky/cloudLayerB1.png"),
	"sky_cloudLayerB2":preload("res://assets/sky/cloudLayerB2.png"),
	"sky_fence":preload("res://assets/sky/fence.png"),
	"sky_fenceIron":preload("res://assets/sky/fenceIron.png"),
	"sky_groundLayer1":preload("res://assets/sky/groundLayer1.png"),
	"sky_groundLayer2":preload("res://assets/sky/groundLayer2.png"),
	"sky_hills":preload("res://assets/sky/hills.png"),
	"sky_hillsLarge":preload("res://assets/sky/hillsLarge.png"),
	"sky_house1":preload("res://assets/sky/house1.png"),
	"sky_house2":preload("res://assets/sky/house2.png"),
	"sky_houseAlt1":preload("res://assets/sky/houseAlt1.png"),
	"sky_houseAlt2":preload("res://assets/sky/houseAlt2.png"),
	"sky_houseSmall1":preload("res://assets/sky/houseSmall1.png"),
	"sky_houseSmall2":preload("res://assets/sky/houseSmall2.png"),
	"sky_houseSmallAlt1":preload("res://assets/sky/houseSmallAlt1.png"),
	"sky_houseSmallAlt2":preload("res://assets/sky/houseSmallAlt2.png"),
	"sky_mountainA":preload("res://assets/sky/mountainA.png"),
	"sky_mountainB":preload("res://assets/sky/mountainB.png"),
	"sky_mountainC":preload("res://assets/sky/mountainC.png"),
	"sky_mountains":preload("res://assets/sky/mountains.png"),
	"sky_tower":preload("res://assets/sky/tower.png"),
	"sky_towerAlt":preload("res://assets/sky/towerAlt.png"),
	"sky_towerSmall":preload("res://assets/sky/towerSmall.png"),
	"sky_towerSmallAlt":preload("res://assets/sky/towerSmallAlt.png"),
	"sky_tree":preload("res://assets/sky/tree.png"),
	"sky_treeDead":preload("res://assets/sky/treeDead.png"),
	"sky_treeFrozen":preload("res://assets/sky/treeFrozen.png"),
	"sky_treeLong":preload("res://assets/sky/treeLong.png"),
	"sky_treeLongFrozen":preload("res://assets/sky/treeLongFrozen.png"),
	"sky_treeLongOrange":preload("res://assets/sky/treeLongOrange.png"),
	"sky_treeLongSnow":preload("res://assets/sky/treeLongSnow.png"),
	"sky_treeOrange":preload("res://assets/sky/treeOrange.png"),
	"sky_treePalm":preload("res://assets/sky/treePalm.png"),
	"sky_treePine":preload("res://assets/sky/treePine.png"),
	"sky_treePineFrozen":preload("res://assets/sky/treePineFrozen.png"),
	"sky_treePineOrange":preload("res://assets/sky/treePineOrange.png"),
	"sky_treePineSnow":preload("res://assets/sky/treePineSnow.png"),
	"sky_treeSmall_green1":preload("res://assets/sky/treeSmall_green1.png"),
	"sky_treeSmall_green2":preload("res://assets/sky/treeSmall_green2.png"),
	"sky_treeSmall_green3":preload("res://assets/sky/treeSmall_green3.png"),
	"sky_treeSmall_greenAlt1":preload("res://assets/sky/treeSmall_greenAlt1.png"),
	"sky_treeSmall_greenAlt2":preload("res://assets/sky/treeSmall_greenAlt2.png"),
	"sky_treeSmall_greenAlt3":preload("res://assets/sky/treeSmall_greenAlt3.png"),
	"sky_treeSmall_orange1":preload("res://assets/sky/treeSmall_orange1.png"),
	"sky_treeSmall_orange2":preload("res://assets/sky/treeSmall_orange2.png"),
	"sky_treeSmall_orange3":preload("res://assets/sky/treeSmall_orange3.png"),
	"sky_treeSnow":preload("res://assets/sky/treeSnow.png")
}
const GROUPS := ["常用","基础","石砖","岩石","大理石","砂岩","甜点","线条","背景","角色","风景"]
const PICKS := ["base_2","base_22","base_4","base_62","base_102","base_68","base_88","base_105","base_107","base_48","base_44","base_128","base_124","base_125","base_126","base_127","sky_house1","sky_house2","sky_tree","sky_treeOrange","sky_bush1","sky_bushOrange1","sky_cloud1","sky_cloud4","sky_tower","sky_fence","sky_treePine","sky_mountainA"]
static var textures := {}

static func group(i: int) -> Array:
	if i==0: return PICKS
	if i==10: return SKY.keys()
	var key: String = SHEETS.keys()[i-1]
	var spec: Array = SHEETS[key]
	var result := []
	for j in int(spec[0].get_width()*spec[0].get_height()/(spec[1]*spec[1])):
		result.append(key+"_"+str(j))
	return result

static var masks := {}

# Cache the silhouette only. The source atlases remain intact.
static func silhouette(key: String,tex: Texture2D,ink: Color) -> Texture2D:
	if not tex: return null
	var src := tex.get_image()
	if src.is_compressed(): src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var flat := Image.create_empty(src.get_width(),src.get_height(),false,Image.FORMAT_RGBA8)
	var paint := Image.create_empty(src.get_width(),src.get_height(),false,Image.FORMAT_RGBA8)
	paint.fill(ink)
	flat.blit_rect_mask(paint,src,Rect2i(Vector2i.ZERO,src.get_size()),Vector2i.ZERO)
	masks[key] = ImageTexture.create_from_image(flat)
	return masks[key]

static func mask_image(id: String) -> Texture2D:
	if masks.has(id): return masks[id]
	var ink := Color("42463e")
	if SKY.has(id) or id.begins_with("bg_"):
		ink = Color("fffdf1") if "cloud" in id else Color("9da58c")
	elif id in SWAY: ink = Color("777d56")
	return silhouette(id,source_image(id),ink)

static func image(id: String,amount := 0) -> Texture2D:
	if amount==100: return mask_image(id)
	return source_image(id)

# Overlay an opaque silhouette with matching UVs. No per-strength texture copies.
static func stamp(canvas: CanvasItem,id: String,r: Rect2,amount: int,tint := Color.WHITE):
	var tex := image(id,amount)
	if not tex: return
	canvas.draw_texture_rect(tex,r,false,tint)
	if amount>0 and amount<100:
		canvas.draw_texture_rect(mask_image(id),r,false,Color(1,1,1,amount*0.01*tint.a))

static func source_image(id: String) -> Texture2D:
	if SKY.has(id): return SKY[id]
	if textures.has(id): return textures[id]
	var code := id.get_slice("_",0)
	if not SHEETS.has(code) or not id.get_slice("_",1).is_valid_int(): return null
	var index := int(id.get_slice("_",1))
	var tile := AtlasTexture.new()
	tile.atlas = SHEETS[code][0]
	var side: int = SHEETS[code][1]
	var columns := int(tile.atlas.get_width()/side)
	if index<0 or index>=columns*int(tile.atlas.get_height()/side): return null
	tile.region = Rect2((index%columns)*side,int(index/columns)*side,side,side)
	tile.filter_clip = true
	if code=="line" and index>=30:
		# The line-art pack uses a solid matte. Key it once, without changing the source sheet.
		var pixels := tile.atlas.get_image().get_region(Rect2i(tile.region))
		pixels.convert(Image.FORMAT_RGBA8)
		for y in side:
			for x in side:
				if pixels.get_pixel(x,y).to_html(false)=="fcdfcd": pixels.set_pixel(x,y,Color.TRANSPARENT)
		textures[id] = ImageTexture.create_from_image(pixels)
		return textures[id]
	textures[id] = tile
	return tile

static func draw(canvas: CanvasItem,id: String,r: Rect2,modulate := Color.WHITE,amount := 0):
	stamp(canvas,id,r,amount,modulate)

static func fill(canvas: CanvasItem,id: String,r: Rect2,view: Rect2,amount := 0):
	if not image(id) or not r.intersects(view): return
	if SKY.has(id):
		stamp(canvas,id,r,amount)
		return
	# Fit whole tiles. Cull off-screen cells and cap subdivision for overview zoom.
	var nx := clampi(roundi(r.size.x/64),1,1024)
	var ny := clampi(roundi(r.size.y/64),1,1024)
	if nx*ny>8192 and view.size.x>8000:
		nx = mini(96,nx)
		ny = mini(64,ny)
	var step := r.size/Vector2(nx,ny)
	var clip := r.intersection(view)
	var lo := ((clip.position-r.position)/step).floor()
	var hi := ((clip.end-r.position)/step).ceil()
	for y in range(int(lo.y),mini(ny,int(hi.y))):
		var tile := id
		if y>0 and id in ["base_2","base_22","base_42","base_62","base_82","base_102"]:
			tile = "base_4"
		for x in range(int(lo.x),mini(nx,int(hi.x))):
			stamp(canvas,tile,Rect2(r.position+Vector2(x,y)*step,step+Vector2(0.1,0.1)),amount)

# First cell, run length, transparent rows above and below the deck.
const DECKS := {
	"base_48":[3,0,0],"base_90":[3,2,2],"base_153":[3,0,3],
	"base_11":[3,0,0],"food_10":[3,0,0],"food_26":[3,0,0],
	"food_29":[3,0,0],"food_72":[3,0,3],"food_93":[3,0,0],
	"food_45":[3,0,0],"food_61":[3,0,0],"food_77":[3,0,0]
}
const SWAY := ["line_32","line_33","line_34","line_35","base_124","base_125","base_126","base_128"]
const GOALS := ["base_44","base_45","base_46","base_111","base_112","base_67","base_26"]
static var sets := {}
static func catalog(kind: String) -> Dictionary:
	if sets.has(kind): return sets[kind]
	var result := {}
	match kind:
		"block":
			result["地表"] = ["base_2","base_22","base_4","base_42","base_62","base_82","base_102","base_104","base_5","base_25","base_8","base_9","base_10","base_28","base_29","base_30","base_31","base_14","base_53","base_73","base_133","base_134"]
			for i in range(2,6): result[GROUPS[i]]=group(i)
			result["糕点"] = ["food_2","food_18","food_34","food_50","food_6","food_22","food_38","food_54","food_0","food_4","food_19","food_23"]
			result["线条"] = group(7).slice(3,20)
		"platform": result["单向平台"]=DECKS.keys()
		"spring": result["弹簧"]=["base_108","base_107","base_148","base_149"]
		"spike": result["尖刺"]=["base_68","base_64","base_65","base_66"]
		"goal","pink_goal","blue_goal": result["终点"]=GOALS
		"pink_spawn","blue_spawn": result["起点"]=group(9).slice(0,8)+["base_86","base_105"]
		"background":
			result["远景"]=[]
			for id in SKY:
				if id.begins_with("sky_background") or id.begins_with("sky_ground") or id.begins_with("sky_cloudLayer") or id.begins_with("sky_hill") or id.begins_with("sky_mountain"):
					result["远景"].append(id)
			result["天色"]=group(8)
		"decor":
			result["风吹花草"]=SWAY
			result["树木"]=[]
			result["景物"]=[]
			for id in SKY:
				if id in catalog("background")["远景"]: continue
				result["树木" if id.begins_with("sky_tree") else "景物"].append(id)
			result["路边"]=["base_84","base_85","base_87","base_88","base_106","base_127","base_129","base_144","base_145","base_33","line_30","line_31"]
			result["甜品"]=[]
			for id in group(6):
				var part := false
				for start in DECKS:
					if start.begins_with("food") and int(id.get_slice("_",1))-int(start.get_slice("_",1)) in [0,1,2]: part = true
				if not part and not id in catalog("block")["糕点"]: result["甜品"].append(id)
			result["小动物"]=group(7).slice(40)
			result["角色"]=group(9).slice(8,18)
			result["数字"]=group(1).slice(160)
	sets[kind] = result
	return result

static func accepts(kind: String,id: String) -> bool:
	for ids in catalog(kind).values():
		if id in ids: return true
	return false

static func deck_texture(id: String,flat := false) -> Texture2D:
	var key := "deck_"+id
	if flat:
		if not masks.has(key): silhouette(key,deck_texture(id),Color("454739"))
		return masks[key]
	if textures.has(key): return textures[key]
	var tile: AtlasTexture = source_image(id)
	var spec: Array = DECKS[id]
	var deck := AtlasTexture.new()
	deck.atlas = tile.atlas
	deck.region = Rect2(tile.region.position+Vector2(0,spec[1]),Vector2(18*spec[0],18-spec[1]-spec[2]))
	deck.filter_clip = true
	textures[key] = deck
	return deck

static func platform(c: CanvasItem,id: String,r: Rect2,angle: int,base := Transform2D.IDENTITY,amount := 0):
	if id.is_empty():
		c.draw_rect(r,Color("43506c"))
		return
	# Legacy maps used a brick as a deck. Substitute a native planked span.
	id = id if DECKS.has(id) else "base_48"
	var tex := deck_texture(id,amount==100)
	var length := r.size.x if angle%180==0 else r.size.y
	var corner: Vector2 = [r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)][int(angle/90.0)]
	var width := tex.get_size().x
	var scale_ := minf(3.0,length/width)
	var h := tex.get_size().y*scale_
	var cap := width*scale_/3.0
	var top := 4.0*scale_ if id=="base_90" else 0.0
	c.draw_set_transform_matrix(base*Transform2D(deg_to_rad(angle),corner)*Transform2D(0,Vector2(0,-top)))

	for end in [0,1]:
		deck_segment(c,id,tex,amount,Rect2(end*(length-cap),0,cap,h),Rect2(end*width*2/3,0,width/3,tex.get_height()))
	var at := cap
	while at<length-cap-0.01:
		var run := minf(cap,length-cap-at)
		deck_segment(c,id,tex,amount,Rect2(at,0,run,h),Rect2(width/3,0,run/scale_,tex.get_height()))
		at+=run

	c.draw_set_transform_matrix(base)

static func deck_segment(c: CanvasItem,id: String,tex: Texture2D,amount: int,r: Rect2,uv: Rect2):
	c.draw_texture_rect_region(tex,r,uv)
	if amount>0 and amount<100:
		c.draw_texture_rect_region(deck_texture(id,true),r,uv,Color(1,1,1,amount*0.01))

static func arrows(canvas: CanvasItem,r: Rect2,normal: Vector2):
	var across := normal.orthogonal()
	var length := r.size.dot(across.abs())
	var count := clampi(ceili(length/220.0),1,40)
	var half := minf(10,length*0.32)
	for j in count:
		var center := r.get_center()+across*length*((j+0.5)/count-0.5)-normal*17
		var points := PackedVector2Array([center-across*half,center+normal*half*0.75,center+across*half])
		canvas.draw_polyline(points,Color("fffef1d9"),6,true)
		canvas.draw_polyline(points,Color("343849dc"),3,true)

static func scenery(c: CanvasItem,t: Dictionary,r: Rect2,time: float,base := Transform2D.IDENTITY):
	var rotation: int = t.get("rotation",0)
	if rotation:
		var copy := t.duplicate()
		copy.erase("rotation")
		var dimensions := Vector2(r.size.y,r.size.x) if rotation%180 else r.size
		var transform := base*Transform2D(deg_to_rad(rotation),r.get_center())
		c.draw_set_transform_matrix(transform)
		scenery(c,copy,Rect2(-dimensions/2,dimensions),time,transform)
		c.draw_set_transform_matrix(base)
		return
	var id: String = t.get("skin","")
	if t.kind=="background":
		if t.get("paint","")!="":
			c.draw_rect(r,Color(t.paint))
			return
		stamp(c,id,r,t.get("flat",0))
	elif id in SWAY:
		var phase: float = time*2.3+t.x*0.014
		var lean := sin(phase)*0.095+sin(phase*1.7)*0.04
		c.draw_set_transform_matrix(base*Transform2D(Vector2.RIGHT,Vector2(lean,1),Vector2(r.position.x,r.end.y)))
		stamp(c,id,Rect2(0,-r.size.y,r.size.x,r.size.y),t.get("flat",0))
		c.draw_set_transform_matrix(base)
	else: stamp(c,id,r,t.get("flat",0))

static func base_color(t: Dictionary,default_color: Color) -> Color:
	if t.get("paint","")!="": return Color(t.paint)
	return [Color("4389f9"),Color("ff648a"),default_color][t.get("color",-1)]

# Shared readable motifs in the editor and gameplay, including textured boards.
static func board_pattern(canvas: CanvasItem,kind: String,r: Rect2,opacity := 1.0):
	var key := "board_pattern_"+kind
	if not textures.has(key):
		var path := "M7 0l7 6-5 5 11 6-4 7M42 0l-6 8 9 4-7 12" if kind=="collapse" else "M12 5l-6 7 6 7M52 5l6 7-6 7M20 12h24"
		var source := '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="24"><path d="%s" fill="none" stroke="#fff8df" stroke-opacity=".72" stroke-width="4" stroke-linejoin="round"/><path d="%s" fill="none" stroke="#302e35" stroke-opacity=".78" stroke-width="1.8" stroke-linejoin="round"/></svg>' % [path,path]
		var img := Image.new()
		if img.load_svg_from_string(source)!=OK: return
		textures[key] = ImageTexture.create_from_image(img)
	canvas.draw_texture_rect(textures[key],r,true,Color(1,1,1,opacity))
