extends RefCounted

const Maps = preload("res://map_format.gd")
const NAMES := ["牵手","坚定不移","放手","距离","奉献","理解","我认为","我爱你"]
const PAPER := ["faf5e8","eef3df","f9edd9","eff3e9","fff2d8","edeedc","f9e9ee","f4effa"]
const INK := ["50483d","364d40","504037","343f38","594334","3f4335","40374e","382f49"]
const TEAM := ["236853","ad590e"]
const DECOY := ["4889f5","f06691"]
var items := []
var anchors := []
var gems := []
var lessons := []
var n: int

static func build(index: int) -> Dictionary:
	var map = new()
	map.n = index
	map.layout()
	for p in map.gems: map.point("gem",int(p.x),int(p.y))
	for p in map.anchors: map.point("anchor",int(p.x),int(p.y)-42)
	for lesson in map.lessons:
		var offset: Vector2 = lesson[0]-lesson[1]
		map.items.append({"kind":"lesson","x":int(lesson[1].x),"y":int(lesson[1].y),
			"dx":int(offset.x),"dy":int(offset.y),"radius":lesson[2],"who":lesson[3],
			"text":lesson[4],"actions":lesson[5],"rule":1 if lesson[4]=="摆荡" else 2 if lesson[4]=="牵手 · 给予帮助" else 0})
	var result := Maps.build(map.items,Vector2(7000,2000),"story"+str(index),0,PAPER[index-1])
	result.chapter = index
	return result

func point(kind,x,y):
	items.append({"kind":kind,"x":x,"y":y})

func flag(x,y):
	point("checkpoint",x,y)

func shade(team):
	if team==-1: return INK[n-1]
	return (TEAM if n<7 else DECOY)[team]

func ground(x,end,y,team := -1,disguise := -1):
	items.append({"kind":"block","x":x,"y":y,"w":end-x,"h":2000-y,"color":team,"paint":shade(team if disguise<0 else disguise)})

func deck(x,end,y,team := -1,disguise := -1):
	items.append({"kind":"platform","x":x,"y":y,"w":end-x,"h":36,"color":team,"paint":shade(team if disguise<0 else disguise)})

func pad(x,y,power,team := -1):
	items.append({"kind":"spring","x":x,"y":y,"color":team,"power":power,"fixed_power":true,"paint":shade(team)})

func thorn(x,y,team := -1,disguise := -1):
	items.append({"kind":"spike","x":x,"y":y,"color":team,"paint":shade(team if disguise<0 else disguise)})

func field(kind,x,y,w,h,angle := 0):
	items.append({"kind":kind,"x":x,"y":y,"w":w,"h":h,"rotation":angle})

func teach(x,y,who,verb,keys,dy := 320):
	lessons.append([Vector2(x,y),Vector2(x,y-dy),390,who,verb,keys])

# A returnable upper spur. The heart is beyond solo jumping height.
func spur(x,y,side := 1):
	deck(x-110,x+110,y-138)
	deck(x+side*300-115,x+side*300+115,y-248)
	gems.append(Vector2(x+side*300,y-550))

# Lower route for the anchor player. The far spring brings them back to the lip.
func basin(x,w,y,hook := false):
	ground(x,x+w/2-110,y+440)
	ground(x+w/2+110,x+w,y+440)
	ground(x+w/2-110,x+w/2+110,y+320)
	pad(x+w/2,y+320,1620 if hook else 1180,1 if n==8 else -1)
	pad(x+w-58,y+440,1240)
	pad(x+82,y+440,1480)

func ring(x,w,y):
	anchors.append(Vector2(x+w/2,y-270))

func lanes(x,y,first,masked := false):
	var inset := (n-4)*14
	deck(x+130+inset,x+440,y-108,first,1-first if masked else -1)
	deck(x+110,x+455-inset,y+78,1-first,first if masked else -1)
	deck(x+620+inset,x+940,y-40,1-first,first if masked else -1)
	deck(x+590+inset,x+920,y+42,first,1-first if masked else -1)

func barrier(x,y,team):
	field("no_blue" if team==0 else "no_pink",x,y-100,340,100)
	deck(x-130,x+470,y-142,team)

func layout():
	point("blue_spawn",370 if n!=1 else 1250,1380)
	point("pink_spawn",180,1380)
	var finish := 1380
	match n:
		1:
			ground(0,1570,1380)
			items.append({"kind":"block","x":620,"y":1080,"w":320,"h":240,"paint":shade(-1)})
			teach(435,1380,1,"蹲行",[3,1])
			teach(1360,1380,0,"踩头跳",[2,2],350)
			ground(1570,2530,1170)
			teach(1700,1170,0,"牵手 · 给予帮助",[3],275)
			flag(2240,1170)
			ground(2700,3210,1100)
			ground(3390,4040,1160)
			ground(4040,4920,935)
			flag(4660,935)
			ground(5080,5480,835)
			ground(5680,6140,920)
			ground(6140,7000,680)
			spur(3600,1160,-1)
			finish = 680
		2:
			ground(0,980,1380)
			teach(815,1380,1,"坚定不移",[4],420)
			ground(980,1730,1160)
			ground(1900,2680,1100)
			flag(2240,1100)
			teach(2610,1100,0,"空中固定",[4],380)
			basin(2680,710,1100)
			ground(3390,3930,1100)
			ground(3930,4970,870)
			flag(4530,870)
			basin(4970,790,870)
			ground(5760,6190,870)
			ground(6390,7000,750)
			spur(1370,1160,1)
			spur(4390,870,-1)
			finish = 750
		3:
			ground(0,1120,1380)
			teach(1030,1380,0,"钩锁",[6])
			teach(1400,1500,1,"摆荡",[0,1],520)
			ring(1120,560,1380)
			ground(1680,2630,1380)
			flag(2190,1380)
			ring(2630,640,1380)
			ground(3270,3770,1380)
			ground(3770,4790,1160)
			flag(4400,1160)
			teach(4740,1160,1,"同伴锚点",[4])
			teach(5160,1080,1,"收绳",[6],365)
			basin(4790,760,1160,true)
			ground(5550,5860,1160)
			ring(5860,680,1160)
			ground(6540,7000,1160)
			spur(2010,1380)
			deck(5360,5490,1010, -1)
			gems.append(Vector2(5430,714))
			finish = 1160
		4:
			ground(0,910,1380)
			teach(700,1380,0,"墨绿 · 小蓝",[2],360)
			teach(1080,1380,1,"琥珀 · 小粉",[2],455)
			lanes(910,1380,0)
			ground(2000,2760,1380)
			flag(2360,1380)
			pad(2640,1380,1340,1)
			ground(2760,3420,1100)
			thorn(3130,1100,1)
			lanes(3420,1100,1)
			ground(4500,5260,1100)
			flag(4780,1100)
			pad(5150,1100,1340,0)
			ground(5260,5650,805)
			ring(5650,620,805)
			ground(6270,7000,805)
			thorn(6490,805,0)
			spur(465,1380)
			deck(3020,3220,960)
			gems.append(Vector2(3120,662))
			finish = 805
		5:
			ground(0,1260,1380)
			teach(1060,1380,0,"奉献",[5],490)
			ground(1260,2550,1100)
			flag(2140,1100)
			ring(2550,610,1100)
			ground(3160,3700,1100)
			teach(3540,1100,1,"奉献",[5],450)
			ground(3700,4870,815)
			flag(4530,815)
			ground(5060,5520,1030)
			ground(5520,6100,740)
			basin(6100,660,740)
			ground(6760,7000,740)
			spur(1810,1100)
			spur(4290,815,-1)
			finish = 740
		6:
			ground(0,1990,1380)
			barrier(870,1380,1)
			field("boost",1810,1190,180,190,90)
			ground(2440,3710,1380)
			flag(2700,1380)
			barrier(3010,1380,0)
			field("pink_skill",3440,780,270,600)
			ground(3710,4900,1095)
			flag(4620,1095)
			field("blue_skill",5520,555,320,540)
			deck(5020,5160,1000)
			ground(5280,5840,1095)
			ground(5840,6140,810)
			ring(6140,610,810)
			ground(6750,7000,810)
			spur(1420,1380,-1)
			spur(4120,1095)
			finish = 810
		7:
			ground(0,1140,1380,-1,1)
			thorn(680,1380,-1,1)
			lanes(1140,1380,1,true)
			ground(2230,3050,1380,-1,0)
			flag(2390,1380)
			barrier(2600,1380,0)
			ground(3050,3860,1150,-1,1)
			thorn(3490,1150,1,0)
			lanes(3860,1150,0,true)
			ground(4940,5630,1150,-1,0)
			flag(5130,1150)
			field("blue_skill",5340,550,290,600)
			ground(5630,5960,865,-1,1)
			ring(5960,660,865)
			ground(6620,7000,865,-1,0)
			spur(810,1380,-1)
			spur(3630,1150,-1)
			finish = 865
		8:
			ground(0,900,1380)
			ground(900,1450,1140,-1,0)
			lanes(1450,1140,0,true)
			ground(2540,3140,1140,-1,1)
			flag(2760,1140)
			basin(3140,780,1140,true)
			ground(3920,4740,1140)
			barrier(4130,1140,1)
			field("pink_skill",4490,535,250,605)
			ground(4740,5370,850,-1,0)
			flag(4980,850)
			ring(5370,670,850)
			ground(6040,6390,850,-1,1)
			ground(6390,7000,610)
			spur(505,1380,-1)
			deck(3750,3880,990)
			gems.append(Vector2(3810,690))
			spur(5060,850,1)
			finish = 610
	point("goal",6880,finish)
