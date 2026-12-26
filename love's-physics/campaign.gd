extends RefCounted

const Maps = preload("res://map_format.gd")
const COUNT := 6
const FULL_MASK := (1<<COUNT)-1
const LEGACY_NAMES := ["爱是包容","爱是支持","爱是帮助","爱是坚定","爱是奉献","爱是牵挂","爱是信任"]
const NAMES := ["牵手","坚定不移","放手","距离","奉献","理解","我认为","我爱你"]
const PAPER := ["faf5e8","eef3df","f9edd9","eff3e9","fff2d8","edeedc","f9e9ee","f4effa"]
const INK := ["50483d","364d40","504037","343f38","594334","3f4335","40374e","382f49"]
const TEAM := ["236853","ad590e"]
const DECOY := ["4889f5","f06691"]
var items := []
var anchors := []
var gems := []
var n: int

const Authored = preload("res://authored_levels.gd")

static func build(index: int) -> Dictionary:
	if index in range(1,COUNT+1):
		var doc := Maps.decode(Authored.SOURCES[index-1])
		var level := Maps.build(doc.items,doc.extent,doc.theme,doc.floating,doc.bg)
		level.chapter = index
		return level
	var map = new()
	map.n = index
	map.layout()
	for p in map.gems: map.point("gem",int(p.x),int(p.y))
	for p in map.anchors: map.point("anchor",int(p.x),int(p.y)-42)
	var result := Maps.build(map.items,Vector2(7000,2000),"story"+str(index),0,PAPER[index-1])
	result.display_name = NAMES[index-1]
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
	point("blue_spawn",370,1380)
	point("pink_spawn",180,1380)
	var finish := 1380
	match n:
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
