extends RefCounted

const Motif = preload("res://title_art.gd")
const THEMES := [
	["fff0cb","e7ad64","966344"],["e6efd6","95b784","457869"],
	["fae4c6","dd9966","985a45"],["e4efdc","83bba2","397264"],
	["ffe9bd","efa94a","b76032"],["edead0","a1ae75","5c7958"],
	["f8ddeb","d39bb1","8b5f87"],["e8dff9","aa9bd4","625584"]]
const SKIES := [
	["3b5781","ffbc81","fff4bd","ca8176","815579","383866"],
	["345784","8edaca","fffae6","6cafaa","487c93","344569"],
	["332c6e","ef91a5","ffe0b4","b37092","794f88","443963"],
	["416589","ffcd91","fff2bc","d68e76","956181","4a416f"]]

static func pine(c,x:float,y:float,h:float,color:Color):
	var path := PackedVector2Array()
	for v in [Vector2(0,-1),Vector2(0.15,-0.58),Vector2(0.07,-0.61),Vector2(0.21,-0.31),Vector2(0.11,-0.35),Vector2(0.26,-0.06),Vector2(0.04,-0.11),Vector2(0.04,0),Vector2(-0.04,0),Vector2(-0.04,-0.11),Vector2(-0.26,-0.06),Vector2(-0.11,-0.35),Vector2(-0.21,-0.31),Vector2(-0.07,-0.61),Vector2(-0.15,-0.58)]:
		path.append(Vector2(x,y)+v*h)
	c.draw_colored_polygon(path,color)

static func cloud(c,x:float,y:float,w:float,col:Color):
	var p := PackedVector2Array()
	for v in [Vector2(0,0),Vector2(0.24,-0.023),Vector2(0.28,-0.048),Vector2(0.38,-0.048),Vector2(0.5,-0.12),Vector2(0.61,-0.12),Vector2(0.69,-0.068),Vector2(0.83,-0.059),Vector2(0.89,-0.02),Vector2(1,0)]:
		p.append(Vector2(x,y)+v*w)
	c.draw_colored_polygon(p,col)
	c.draw_line(Vector2(x+w*0.32,y+11),Vector2(x+w*0.74,y+11),col,3)

static func landscape(c,n:int,t:float):
	var palette: Array = SKIES[n]
	var top := Color(palette[0])
	var sun := Color(palette[2])
	# Flat bands get progressively warmer towards the horizon.
	for i in 24:
		c.draw_rect(Rect2(0,i*32,1920,33),top.lerp(Color(palette[1]),smoothstep(-0.12,1,i/21.0)))
	c.draw_rect(Rect2(0,766,1920,315),Color(palette[1]))
	var center := Vector2(1550 if n%2==0 else 356,438+14*sin(t*0.18))
	for r in [258,204,168]:
		c.draw_circle(center,r,Color(sun,0.095))
	c.draw_circle(center,128,sun)
	for i in 58:
		var p := Vector2((37+i*293)%1920,20+(i*i*7+i*13)%385)
		var a := (0.6+0.4*sin(i+t*2))*(1-p.y/455)
		if i%5: c.draw_circle(p,1+i%3,Color(sun,a))
		else: Motif.star(c,p,6+i%6,Color(sun,a))
	for i in 14:
		cloud(c,fposmod(i*691+t*(9+i%4*4),2580)-610,284+(i*157)%371,265+i%5*92,Color(sun,0.18+i%3*0.09))
	for i in 6:
		var p := Vector2(fposmod(335+i*35+t*32,2140)-110,385+sin(i*0.8)*22+i*4+12*sin(t+i))
		var dy := sin(t*5+i)*6-5
		c.draw_polyline(PackedVector2Array([p+Vector2(-12,dy),p,p+Vector2(12,dy)]),Color(top,0.78),3,true)
	for layer in 3:
		var col := Color(palette[layer+3])
		var w := 334-68*layer
		var start := -fposmod(c.game.camera.position.x*(0.09+0.12*layer),w)
		var base := floori(c.game.camera.position.x*(0.09+0.12*layer)/w)
		var path := PackedVector2Array()
		for i in range(-2,14):
			var x := start+i*w
			var y := 621+layer*109+sin((i+base+n)*3.7+layer*2.3)*98+cos((i+base)*1.85)*48
			var p := Vector2(x,y)
			if not path.is_empty() and layer>0:
				for j in 9:
					var v := path[-1].lerp(p,j/9.0)
					pine(c,v.x,v.y+14,(34+22*layer)*(1+0.33*sin((i+base)*7+j*11)),col)
			path.append(p)
		path.append(Vector2(3000,1250))
		path.append(Vector2(-900,1250))
		c.draw_colored_polygon(path,col)
	for edge in [-1,1]:
		for j in 4:
			pine(c,960+edge*(955-j*53),1020,480-j*76+48*cos(j*5+edge),Color("293050"))
	for i in 46:
		var point := Vector2(fposmod(i*93+18*cos(t+i)+t*9,1920),1050-fposmod(t*(18+i%15)+i*129,590))
		var f := (0.5+0.5*cos(t*2+i))*smoothstep(460,590,point.y)
		c.draw_circle(point,9,Color(sun,0.11*f))
		c.draw_circle(point,3,Color(sun,0.9*f))

static func rim(c,r:Rect2,t:float):
	c.draw_rect(Rect2(r.position,Vector2(r.size.x,9)),Color("ffdd94"))
	c.draw_rect(Rect2(r.position+Vector2(0,9),Vector2(r.size.x,8)),Color("b66565"))
	for j in int(r.size.x/38):
		var x := r.position.x+19+j*38
		var y := r.position.y
		var h := 8+7*sin(j*0.67)+5*sin(j*2.7)
		c.draw_rect(Rect2(x-19,y+17,38,6+h),Color("443558"))
		for k in 3:
			var foot := Vector2(x+k*5,y)
			var tip := foot+Vector2(6*sin(t*2+j)+5*(k-1),-h-3*k)
			c.draw_line(foot,tip,Color("ffdd94"),3)
			if j%5==2 and k==1: Motif.star(c,tip,6,Color("fff9c7"))

static func paint(c,view:Rect2,n:int,t:float,demo:bool,bg:String):
	c.draw_set_transform(view.position,0,view.size/Vector2(1920,1080))
	if demo:
		landscape(c,n,t)
		c.draw_set_transform(Vector2.ZERO)
		return
	var palette: Array = THEMES[n-1]
	var tone := Color(palette[1])
	var ink := Color(palette[2])
	var paper := Color(bg) if bg!="" else Color(palette[0])
	var offset := view.position.x/view.size.x*1920
	c.draw_rect(Rect2(0,0,1920,1080),paper)
	var sun := Vector2(1420+105*cos(t*0.08+offset*0.001),233+19*sin(t*0.18))
	if n not in [3,4,6]:
		c.draw_circle(sun,155,Color(tone,0.08))
		c.draw_circle(sun,118,Color(tone,0.18))
	for i in (4 if n in [3,4,6] else 7):
		cloud(c,fposmod(i*617+12*t-offset*0.06,2500)-520,196+i*67,350+i%3*75,Color(Color.WHITE,0.35))
	# Far silhouettes move slower than the playfield and remain low contrast.
	for layer in 2:
		var col := Color(ink,(0.047+layer*0.019) if n in [3,6] else (0.085+layer*0.025))
		var shift := offset*(0.09+layer*0.12)
		var first := floori(shift/280)
		for i in range(first-2,first+10):
			var x := i*280-shift
			var y := 617+sin(i*5.3+n+layer)*87+layer*162
			match n:
				1: c.draw_circle(Vector2(x,1120),1190-y,col)
				2:
					c.draw_rect(Rect2(x,y,273,1100-y),col)
					pine(c,x+117,y,210+40*sin(i),col)
				3:
					if layer==0 and i%2==0:
						var pivot := Vector2(x,-8)
						var length := 315+104*cos(i)
						var v := pivot+Vector2.DOWN.rotated(sin(t*0.86+i)*0.47)*length
						c.draw_line(pivot,v,Color(ink,0.09),5,true)
						c.draw_circle(v,41,Color(ink,0.09))
					elif layer==1:
						c.draw_circle(Vector2(x,y+300),355,col)
				4:
					for j in 3:
						var h := y-45*sin(i*2+j*3)
						c.draw_rect(Rect2(x+j*94,h,80,1100-h),col)
				5: c.draw_colored_polygon(PackedVector2Array([Vector2(x-443,1100),Vector2(x,y-90),Vector2(x+443,1100)]),col)
				6:
					for j in 2:
						pine(c,x+j*140,1090,1170-y+65*sin(j*2+i),col)
				7:
					c.draw_set_transform(view.position+Vector2(x,y)*view.size/Vector2(1920,1080),PI/4,view.size/Vector2(1920,1080))
					c.draw_rect(Rect2(-138,-138,276,276),col)
					c.draw_set_transform(view.position,0,view.size/Vector2(1920,1080))
				8:
					c.draw_arc(Vector2(x,1090),1150-y,PI,TAU,64,col,21,true)
					Motif.star(c,Vector2(x,y-85),18+6*sin(t*2+i),col)
	for j in (32 if n==6 else 44):
		var p := Vector2(fposmod(37+j*349+63*sin(j*17.2)+24*sin(t+j)+t*(8+n)-offset*0.3,2020)-50,fposmod(j*159+91*cos(j*6.7)+t*(26+j%13)*(1 if n in [1,2,4,6] else -1),1160)-40)
		var color := Color(ink,(0.20+0.13*sin(t*2+j))*smoothstep(0,80,p.y))
		match n:
			1: c.draw_line(p,p+Vector2(9,6*sin(t*2+j)),color,5,true)
			2: c.draw_circle(p,3+j%3,color)
			3: c.draw_arc(p,7,0,TAU,16,color,2,true)
			4: c.draw_line(p,p+Vector2(-6,19),color,2,true)
			5: Motif.star(c,p,6+j%5,color)
			6: c.draw_rect(Rect2(p,Vector2(7,7)),color)
			7: c.draw_arc(p,9,0,TAU,4,color,3,true)
			8: Motif.heart(c,p,7+j%4,color)
	c.draw_set_transform(Vector2.ZERO)
