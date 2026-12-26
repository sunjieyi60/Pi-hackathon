extends Control

const INK := Color("192442")
const PAPER := Color("fff7db")
const GOLD := Color("ffdb70")
var face := SystemFont.new()
var latin := SystemFont.new()
@onready var game = get_parent().get_parent()

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	face.font_names = ["STHupo","华文琥珀","Microsoft YaHei UI","Noto Sans CJK SC"]
	face.font_weight = 900
	latin.font_names = ["Arial Black","Segoe UI Black","Arial"]
	latin.font_weight = 900

static func star(c,pos:Vector2,r:float,color:Color):
	if r<1: return
	var path := PackedVector2Array()
	for j in 8:
		path.append(pos+Vector2.UP.rotated(j*PI/4)*(r if j%2==0 else r*0.28))
	c.draw_colored_polygon(path,color)

static func heart(c,pos:Vector2,r:float,color:Color,outline:=0.0):
	var path := PackedVector2Array()
	for i in 33:
		var t := i*TAU/32
		path.append(pos+Vector2(16*pow(sin(t),3),-13*cos(t)+5*cos(2*t)+2*cos(3*t)+cos(4*t))*(r/16))
	if outline>0: c.draw_polyline(path,color,outline,true)
	else: c.draw_colored_polygon(path,color)

func orbit(t:float) -> Vector2:
	return Vector2(548*cos(t),127*sin(t)).rotated(-0.155)

func logo(t:float,where:Vector2,scale_:float,opacity:float):
	draw_set_transform(where,0,Vector2.ONE*scale_)
	var path := PackedVector2Array()
	for j in 121: path.append(orbit(j*TAU/120))
	draw_polyline(path,Color(INK,opacity*0.54),10,true)
	draw_polyline(path,Color(PAPER,opacity),4,true)
	for k in 2:
		var point := orbit(t*0.74+k*PI)
		draw_circle(point,18,Color(INK,opacity))
		draw_circle(point,13,Color(game.BLUE if k else game.PINK,opacity))
		draw_circle(point+Vector2(-3,-5),4,Color(PAPER,opacity))
	# A single dark silhouette behind the overlapping, raised glyphs.
	for layer in 4:
		for i in 5:
			var glyph := "爱的物理学"[i]
			var size_ := [202,139,171,171,185][i] as int
			var pos := Vector2([-344,-164,-6,165,344][i],[3,21,-1,-8,-22][i])
			draw_set_transform(where+pos*scale_,[-0.11,0.065,-0.06,0.02,0.08][i],Vector2.ONE*scale_)
			var start := Vector2(-120,size_*0.35)
			match layer:
				0: draw_string_outline(face,start+Vector2(0,15),glyph,HORIZONTAL_ALIGNMENT_CENTER,240,size_,27,Color(INK,opacity))
				1: draw_string_outline(face,start,glyph,HORIZONTAL_ALIGNMENT_CENTER,240,size_,22,Color(INK,opacity))
				2: draw_string(face,start+Vector2(0,6),glyph,HORIZONTAL_ALIGNMENT_CENTER,240,size_,Color("d88762",opacity))
				3: draw_string(face,start,glyph,HORIZONTAL_ALIGNMENT_CENTER,240,size_,Color(Color("ff8990") if i==0 else PAPER,opacity))
	draw_set_transform(where,0,Vector2.ONE*scale_)
	heart(self,Vector2(-167,-78),34,Color(INK,opacity),16)
	heart(self,Vector2(-167,-78),34,Color("ff7787",opacity))
	star(self,Vector2(-177,-88),9,Color(PAPER,opacity))
	for p in [Vector2(-490,-62),Vector2(438,62),Vector2(232,-177),Vector2(-265,175)]:
		var radius := 17+5*sin(t*3+p.x)
		star(self,p,radius+6,Color(INK,opacity))
		star(self,p,radius,Color(GOLD,opacity))
	draw_set_transform(Vector2.ZERO)

func _draw():
	if game.mode!=game.Mode.TITLE: return
	var d = game.demo
	var t: float = d.age
	var u := smoothstep(0,1,d.reveal)
	var shade := maxf(1-smoothstep(0.72,1.85,t),smoothstep(d.DURATION-0.5,d.DURATION,d.elapsed))
	if d.shot!=0 or t>d.DURATION: shade = maxf(shade,1-smoothstep(0,0.55,d.elapsed))
	if shade>0: draw_rect(Rect2(0,0,1920,1080),Color(0,0,0,shade))
	if u>0: draw_rect(Rect2(0,0,1920,1080),Color(INK,0.28*u))
	var hit := clampf((t-0.57)/0.63,0,1)
	var scale_ := 1.04+1.2*(1-pow(minf(1,t/0.59),2))-0.1*sin(hit*TAU*1.6)*pow(1-hit,2)-0.29*u
	var center := Vector2(960,320-119*u-84*(1-smoothstep(0,0.59,t))+sin(hit*PI*4)*16*(1-hit))
	if hit>0 and hit<1:
		for i in 34:
			var v := Vector2.RIGHT.rotated(i*TAU/34)*Vector2(1.7,0.82)
			var pos := center+v*(135+(1-pow(1-hit,3))*(142+i%5*29))
			star(self,pos,12*(1-hit)+2,Color(PAPER,1-hit))
	logo(t,center,scale_,smoothstep(0.03,0.54,t))
	if not d.menu:
		var glow := smoothstep(1.15,1.7,t)*(0.82+0.18*cos(t*4))
		var pos := Vector2(610,583)
		draw_string_outline(latin,pos+Vector2(0,4),"PRESS ENTER",HORIZONTAL_ALIGNMENT_CENTER,700,46,14,Color(INK,smoothstep(1.15,1.7,t)))
		draw_string(latin,pos,"PRESS ENTER",HORIZONTAL_ALIGNMENT_CENTER,700,46,Color(PAPER,glow))
		for side in [-1,1]:
			star(self,Vector2(960+side*(235+6*sin(t*4)),564),13,Color(GOLD,glow))
