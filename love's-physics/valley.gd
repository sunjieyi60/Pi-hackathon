extends RefCounted
const Tiles = preload("res://tile_library.gd")
const SIZE := Vector2(10800,1080)
const TITLE := "风信山谷"

static func build() -> Array:
	var items := []
	# The shallow stream can be crossed on the floating deck or from its bed.
	for p in [[0,1260,840],[1260,1980,720],[1980,2880,960],[2880,3420,840],
			[3420,4440,620],[4440,5340,740],[5340,6200,840],[6200,7360,540],
			[7360,8020,680],[8020,9000,820],[9000,9960,600],[9960,10800,600]]:
		var skin := "base_22" if p[0]<4440 else "base_62" if p[0]<8020 else "base_102"
		items.append({"kind":"block","x":p[0],"y":p[2],"w":p[1]-p[0],"h":1080-p[2],"skin":skin})
	for p in [[2100,750,260],[2490,710,260],[4700,610,240],[7600,540,240]]:
		items.append({"kind":"platform","x":p[0],"y":p[1],"w":p[2],"h":32,"skin":"base_48"})
	items.append_array([
		{"kind":"pink_spawn","x":170,"y":840},{"kind":"blue_spawn","x":360,"y":840},
		{"kind":"spring","x":6020,"y":840,"color":-1,"power":1390},
		{"kind":"goal","x":10440,"y":600}
	])
	# Positioned props are normal editable, non-colliding objects.
	for prop in [
		["house1",20,840,184,200],["tree",440,840,132,288],["treeLong",610,840,85,254],
		["bush1",520,840,124,62],["fence",760,840,92,68],["fence",850,840,92,68],
		["bush3",1000,840,96,84],["treePine",1330,720,130,314],["tree",1530,720,90,198],
		["house2",1630,720,248,192],["bush2",1820,720,82,68],["treeSmall_green1",2950,840,54,116],
		["bushAlt1",3050,840,156,52],["treePine",3640,620,120,288],["houseSmall1",3800,620,164,108],
		["houseSmall2",3960,620,124,114],["tower",4140,620,94,316],["bush4",4240,620,92,84],
		["treeOrange",4540,740,110,284],["bushOrange1",4720,740,150,72],
		["treeLongOrange",5060,740,90,274],["treePineOrange",5140,740,100,240],
		["bushOrange3",5510,840,84,76],["fence",5620,840,100,74],["fence",5720,840,100,74],
		["houseAlt2",6500,540,246,222],["treeOrange",6790,540,124,316],
		["treeLongOrange",7010,540,80,244],["bushOrange2",7160,540,96,80],
		["treePineOrange",7700,680,120,288],["treeSmall_orange3",8170,820,78,126],
		["towerAlt",8280,820,92,308],["bushOrange1",8390,820,188,90],
		["treePineSnow",9170,600,136,326],["treeSnow",9370,600,118,288],
		["towerSmallAlt",9590,600,86,204],["houseSmallAlt2",9700,600,148,136],
		["houseAlt1",9940,600,190,254],["treePineSnow",10630,600,114,274]]:
		items.append(decor("sky_"+prop[0],prop[1],prop[2],prop[3],prop[4]))
	for x in [220,680,940,1090,1430,1890,2900,3170,3550,4030,4330,4870,5450,5830,6310,7000,7860,8600,8720,9320,10160]:
		var surface := 840
		for t in items:
			if t.kind=="block" and t.x<=x and x<t.x+t.w: surface=t.y
		items.append(decor(["base_124","base_128","base_125","base_126"][int(x/10)%4],x,surface,52,52))
	for p in [[1120,840],[1860,720],[3210,840],[5860,840],[8790,820],[10160,600]]:
		items.append(decor("base_88",p[0],p[1],66,66))
	for x in range(1980,2880,60): items.append(decor("base_33",x,960,60,34))
	for x in [700,752,1320,1960,3070,4020,4520,4870,5800,6390,6740,7500,8460]:
		for t in items:
			if t.kind=="block" and x>=t.x and x<t.x+t.w:
				items.append(decor("line_"+str(32+int(x/10)%4),x,t.y,48,48))
				break
	return items

static func decor(id: String,x: int,base: int,w: int,h: int) -> Dictionary:
	return {"kind":"decor","skin":id,"x":x,"y":base-h,"w":w,"h":h}

static func repeat_layer(canvas: CanvasItem,view: Rect2,id: String,y: float,w: float,h: float,ratio: float,color: Color):
	var phase := (view.get_center().x-960)*(1.0-ratio)
	var start := floori((view.position.x-phase)/w)
	for i in range(start,ceili((view.end.x-phase)/w)):
		Tiles.draw(canvas,id,Rect2(roundf(phase+i*w),y,w+1,h),color)

static func sky(canvas: CanvasItem,view: Rect2,extent: Vector2):
	var region := Rect2(Vector2.ZERO,extent)
	canvas.draw_rect(region,Color("ade3f1"))
	var shift := (view.get_center().x-960)
	canvas.draw_circle(Vector2(1380+shift*0.96,175),114,Color("fff6d24a"))
	canvas.draw_circle(Vector2(1380+shift*0.96,175),84,Color("fff3c8"))
	for i in range(-1,11):
		var pos := Vector2(i*560+shift*0.83+68,50+posmod(i*113,210))
		Tiles.draw(canvas,"sky_cloud"+str(1+posmod(i,4)),Rect2(pos,Vector2(220,130)),Color(1,1,1,0.78))
	repeat_layer(canvas,view,"sky_cloudLayer1",220,1750,770,0.12,Color(1,1,1,0.92))
	repeat_layer(canvas,view,"sky_mountains",246,1600,850,0.26,Color("bad5ec"))
	repeat_layer(canvas,view,"sky_hillsLarge",460,1650,650,0.42,Color("91d4cd"))
	repeat_layer(canvas,view,"sky_hills",610,1360,495,0.59,Color("68bbab"))
	# A distant ridge anchors the silhouettes as the camera scrolls.
	var edge := PackedVector2Array()
	for i in range(-1,29):
		var x := i*345+shift*0.32
		edge.append(Vector2(x,760+sin(i*1.68)*42))
	for i in range(1,edge.size()):
		var a := edge[i-1]
		var b := edge[i]
		canvas.draw_colored_polygon(PackedVector2Array([a,b,Vector2(b.x,1080),Vector2(a.x,1080)]),Color("52a69e"))
	for i in range(-1,29):
		var x := i*345+shift*0.32
		if x+200<view.position.x or x>view.end.x: continue
		var id: String = ["treePine","treeLong","houseSmall2","treeSmall_green1","towerSmall"][posmod(i*7,5)]
		var high := 90+posmod(i*73,138)
		Tiles.draw(canvas,"sky_"+id,Rect2(x-55,edge[i+1].y-high+5,110,high),Color(0.76,0.94,0.97,0.5))


	canvas.draw_rect(region,Color("ebf6ff34"))

static func foreground(canvas: CanvasItem,view: Rect2):
	# Near bushes pass faster than the terrain and stay below the play surface.
	var shift := view.get_center().x-960
	for i in range(-1,50):
		var x := i*280-shift*0.16
		if x+400<view.position.x or x>view.end.x: continue
		if x>1600 and x<2930: continue
		var high := 138+posmod(i*37,92)
		var id: String = ["bushAlt1","bush1","bush3","bushAlt2"][posmod(i,4)]
		Tiles.draw(canvas,"sky_"+id,Rect2(x,1124-high,370,high),Color("347b83"))
