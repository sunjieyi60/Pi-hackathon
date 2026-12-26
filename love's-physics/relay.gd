extends RefCounted

const TITLE := "双色接力"
const SIZE := Vector2(12000,1080)
const BG := "f7f0e8"

static func build() -> Dictionary:
	var items := []
	# Low tunnel, launch gap, two alternating colour lanes, two assisted climbs.
	for p in [[0,1820,840],[2260,5760,840],[5760,6990,555],[6990,7800,270],
			[7800,8460,600],[8460,9560,800],[10580,12000,800]]:
		items.append({"kind":"block","x":p[0],"y":p[2],"w":p[1]-p[0],"h":1080-p[2],"paint":"424059"})
	items.append_array([
		{"kind":"pink_spawn","x":190,"y":840},{"kind":"blue_spawn","x":390,"y":840},
		{"kind":"goal","x":11780,"y":800},
		{"kind":"block","x":720,"y":580,"w":560,"h":92,"paint":"e37f97"},
		{"kind":"spike","x":1000,"y":840,"color":-1,"paint":"e37f97"},
		{"kind":"spike","x":11300,"y":800,"color":0,"paint":"e37f97"},
		{"kind":"spike","x":11420,"y":800,"color":1,"paint":"e37f97"}
	])
	for x in [2510,4800,6180,7450,8900,10860]:
		var y := 840 if x<5760 else 555 if x<6990 else 270 if x<7800 else 800
		items.append({"kind":"checkpoint","x":x,"y":y})
	for z in [["boost",1800,700,100,140],["no_pink",3000,738,380,102],
			["no_blue",3970,738,380,102],["pink_skill",5150,200,1000,640],
			["blue_skill",6450,36,930,519],["boost",8040,460,140,140],
			["no_blue",9630,390,130,200],["no_pink",10380,915,200,165]]:
		var field := {"kind":z[0],"x":z[1],"y":z[2],"w":z[3],"h":z[4]}
		if z[0]=="boost": field.rotation = 90
		items.append(field)
	for p in [["platform",2850,700,670,1],["platform",3820,700,670,0],
			["platform",9680,700,350,1],["block",9750,810,320,0],
			["platform",10210,690,290,0],["block",10160,800,280,1]]:
		items.append({"kind":p[0],"x":p[1],"y":p[2],"w":p[3],"h":42,"color":p[4]})
	for x in [180,1140,2450,3560,4700,5660,6980,8140,8970,10040,11120]:
		items.append({"kind":"background","x":x,"y":60+(x%170),"w":248,"h":125,"skin":"sky_cloud3"})
	for p in [[490,840],[2350,840],[3680,840],[4560,840],[5930,555],[7210,270],[8660,800],[11020,800],[11600,800]]:
		items.append({"kind":"decor","skin":"line_32","x":p[0],"y":p[1]-60,"w":60,"h":60})
	return {"items":items,"extent":SIZE,"theme":"","floating":0,"bg":BG}
