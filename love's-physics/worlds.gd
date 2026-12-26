extends RefCounted

const Valley = preload("res://valley.gd")
const Tiles = preload("res://tile_library.gd")
const NAMES := ["风信山谷","霜月松林","糖果群岛","落日沙丘","双色接力"]
const THEMES := ["valley","frost","candy","dusk"]
const DETAILS := ["草地、溪桥与秋林","雪松、冰岩与云台","奶油地层与饼干台","砂岩、棕榈与绳桥","加速、禁区、技能限制和检查点"]

static func built_in(i: int) -> Dictionary:
	if i==4: return preload("res://relay.gd").build()
	if i==0: return {"items":Valley.build(),"extent":Valley.SIZE,"theme":"valley","floating":0}
	var items := []
	var layout: Array = [
		[[0,1080,840],[1080,1980,720],[1980,3090,850],[3090,3840,740]],
		[[0,900,840],[1260,2170,740],[2530,3120,820],[3120,3840,700]],
		[[0,920,780],[920,2110,940],[2110,2890,810],[2890,3840,690]]
	][i-1]
	var spans: Array = [
		[[720,700,270],[2140,720,330],[2610,620,330]],
		[[900,750,360],[2170,690,360],[2740,680,320]],
		[[980,730,420],[1540,680,470],[2300,680,320]]
	][i-1]
	var ground: String = ["base_102","food_22","sand_64"][i-1]
	var deck: String = ["base_153","food_10","base_90"][i-1]
	var props: Array = [["sky_treePineSnow","sky_treeFrozen","sky_towerSmallAlt"],["food_8","food_9","food_25"],["sky_treePalm","sky_treeDead","sky_treePalm"]][i-1]
	for p in layout:
		items.append({"kind":"block","x":p[0],"y":p[2],"w":p[1]-p[0],"h":1080-p[2],"skin":ground})
		for j in 3:
			var x: int = p[0]+40+j*160
			if p[0]==0 and j>0: x+=270
			if p[0]==0 and i==3 and j==2: continue
			items.append(Valley.decor(props[(j+int(p[0]/10))%3],x,p[2],112,112 if i==2 else 180+((x+j*43)%105)))
			items.append(Valley.decor("line_"+str(32+j),x+112,p[2],52,52))
	for p in spans:
		items.append({"kind":"platform","x":p[0],"y":p[1],"w":p[2],"h":54,"skin":deck})
	items.append_array([{"kind":"pink_spawn","x":220,"y":layout[0][2]},
		{"kind":"blue_spawn","x":380,"y":layout[0][2]},{"kind":"goal","x":3590,"y":layout[-1][2]}])
	return {"items":items,"extent":Vector2(3840,1080),"theme":THEMES[i],"floating":0}

static func sky(c: CanvasItem,view: Rect2,extent: Vector2,theme: String):
	if theme=="valley":
		Valley.sky(c,view,extent)
		return
	var i := THEMES.find(theme)-1
	if i<0: return
	var region := Rect2(Vector2.ZERO,extent)
	c.draw_rect(region,Color(["eee8dc","f4efdb","f5e3ca"][i]))
	var x := (view.get_center().x-960)*0.91
	c.draw_circle(Vector2(1280+x,240),112,Color("fff4ce"))
	Valley.repeat_layer(c,view,"sky_cloudLayer2",180,1640,720,0.16,Color("ffffffa0"))
	Valley.repeat_layer(c,view,["sky_mountains","sky_hillsLarge","sky_hills"][i],300,1550,790,0.32,Color(["b1c9ee","f7bbc9","d98569"][i]))
	Valley.repeat_layer(c,view,"sky_hills",570,1320,530,0.55,Color(["91b4d3","e39bba","c37a62"][i]))
	c.draw_rect(region,Color("fff7f42c"))

static func backdrop_ids(theme: String) -> Array:
	match theme:
		"valley": return ["sky_cloudLayer1","sky_mountains","sky_hillsLarge","sky_hills"]
		"frost": return ["sky_cloudLayer2","sky_mountains","sky_hills"]
		"candy": return ["sky_cloudLayer2","sky_hillsLarge","sky_hills"]
		"dusk": return ["sky_cloudLayer2","sky_hills"]
	return []
