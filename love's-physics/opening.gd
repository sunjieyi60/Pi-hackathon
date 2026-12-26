extends Control

const SHEET = preload("res://assets/opening.png")
const ORDER := [1,2,3,5,6,7,8]
const DURATION := [2.75,1.95,2.15,2.45,2.15,1.85,2.95]
const PAPER := Color("faf9f6")
const INK := Color("15141c")
const CENTER := Vector2(960,540)
const SCREEN := Rect2(0,0,1920,1080)
const LAND_TIME := 3.25
var page := 0
var elapsed := 0.0
var phase := 0 # 0 comic, 1 landing
var done := false
var game
var dots: Texture2D

func _ready():
	game = get_parent().get_parent()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	var img := Image.create_empty(12,12,false,Image.FORMAT_RGBA8)
	for x in 12:
		for y in 12:
			if Vector2(x-6,y-6).length()<2.5: img.set_pixel(x,y,Color.WHITE)
	dots = ImageTexture.create_from_image(img)
	hide()

func start():
	phase = 0
	page = 0
	elapsed = 0
	done = false
	game.ui.veil.color.a = 0
	for a in game.actors: a.hide()
	show()
	queue_redraw()

func advance():
	if phase!=0 or done: return
	if page+1<ORDER.size():
		page += 1
		elapsed = 0
	else:
		done = true
		elapsed = DURATION[page]
		game.lan.opening_done(phase)
	queue_redraw()

func enter_phase(next: int):
	elapsed = 0
	done = false
	phase = next
	if next==2:
		hide()
		for a in game.actors: a.show()
		game.intro = game.fade_seconds
		game.mode = game.Mode.PLAY
		game.retry_latched = Input.is_action_pressed("restart")
	queue_redraw()

func tick(dt: float):
	elapsed += dt
	if not done:
		if phase==0 and elapsed>=DURATION[page]: advance()
		elif phase==1 and elapsed>=LAND_TIME:
			done = true
			game.lan.opening_done(phase)
	queue_redraw()

# UVs stay inside the requested cell, including during the push-in.
func panel(cell: int,points: PackedVector2Array,zoom := 1.0,focus := Vector2(0.5,0.5)):
	var rect := Rect2(points[0],Vector2.ZERO)
	for p in points: rect = rect.expand(p)
	var origin := Vector2(6+(cell-1)%3*512,[6,347,688][floori((cell-1)/3.0)])
	var src := Vector2(500,330)
	var factor := maxf(rect.size.x/src.x,rect.size.y/src.y)*zoom
	var offset := (src-rect.size/factor)*focus
	var uv := PackedVector2Array()
	for p in points: uv.append((origin+offset+(p-rect.position)/factor)/SHEET.get_size())
	var loop := points.duplicate()
	loop.append(points[0])
	draw_polyline(loop,PAPER,30,true)
	draw_polyline(loop,INK,13,true)
	draw_polygon(points,PackedColorArray([Color.WHITE]),uv,SHEET)

func torn(rect: Rect2,seed_: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for dir in [1,-1]:
		for i in 49:
			var u := i/48.0 if dir==1 else 1-i/48.0
			var edge := rect.position.y if dir==1 else rect.end.y
			var tear := sin(i*42.2+seed_)*7+sin(i*2.7)*4
			points.append(Vector2(rect.position.x+rect.size.x*u,edge+tear-(u-0.5)*24))
	return points

func rays(center: Vector2,amount: float,col: Color):
	for i in 108:
		var n := Vector2.RIGHT.rotated(TAU*i/108+0.009*sin(i*2.2))
		var radius := 1080-amount*(240+340*absf(sin(17.3*i)))
		var a := center+n*1280
		var edge := n.orthogonal()*(3+11*absf(cos(i*7.1)))
		draw_colored_polygon(PackedVector2Array([a-edge,center+n*radius,a+edge]),col)

func burst(center: Vector2,r: float,color: Color):
	var poly := PackedVector2Array()
	for i in 44:
		var distance := r*(0.84+0.16*sin(i*2.1)) if i%2==0 else r*0.52
		poly.append(center+Vector2.RIGHT.rotated(TAU*i/44)*distance)
	draw_colored_polygon(poly,color)

func star(p: Vector2,r: float,color: Color):
	if r<1.25: return
	var pts := PackedVector2Array()
	for i in 8:
		var n := Vector2.RIGHT.rotated(i*PI/4)
		pts.append(p+n*(0.24 if i%2 else 1.0)*r*Vector2(0.74,1))
	draw_colored_polygon(pts,color)

func comic():
	var cell: int = ORDER[page]
	var t := 1.0 if phase==1 else clampf(elapsed/DURATION[page],0,1)
	var reveal: float = 1.0 if phase==1 else 1-pow(1-clampf(elapsed/0.38,0,1),3)
	var dark := cell>=6
	draw_rect(SCREEN,INK if dark else PAPER)
	draw_texture_rect(dots,SCREEN,true,Color(1,1,1,0.12) if dark else Color(0,0,0,0.14))
	if cell<=3:
		panel(1,torn(Rect2(202,53,1516,974),1),1+0.028*(t if cell==1 else 1))
		if cell>=2:
			var x := -1150.0*(1.0-reveal) if cell==2 else 0.0
			panel(2,PackedVector2Array([Vector2(-12+x,90),Vector2(1080+x,10),Vector2(825+x,1075),Vector2(-12+x,986)]),1.0,Vector2(0.32,0.5))
		if cell==3:
			var x := 1150.0*(1.0-reveal)
			panel(3,PackedVector2Array([Vector2(1120+x,5),Vector2(1940+x,88),Vector2(1940+x,1014),Vector2(865+x,1075)]),1+0.05*t,Vector2(0.46,0.5))
			if reveal>0.9:
				var pos := Vector2(969,526)
				var r := 137.0+12.0*sin(9*t)
				burst(pos,r+9,INK)
				burst(pos,r,PAPER)
				var heart := PackedVector2Array()
				for j in 48:
					var a := j*TAU/48
					heart.append(pos+Vector2(16*pow(sin(a),3),-13*cos(a)+5*cos(2*a)+2*cos(3*a)+cos(4*a))*2.6)
				draw_colored_polygon(heart,INK)
	if cell in [5,6]:
		var slide := (1-reveal)*670 if cell==5 else 0.0
		var shift := -540*reveal if cell==6 else 0.0
		panel(5,torn(Rect2(210+shift,60+slide,1500,960),5),1.0+0.02*(t if cell==5 else 1))
		if cell==6:
			var x := 1300*(1-reveal)
			burst(Vector2(1320+x,520),1000,PAPER)
			panel(6,PackedVector2Array([Vector2(905+x,-5),Vector2(1940+x,30),Vector2(1940+x,1040),Vector2(658+x,1090)]),1,Vector2(0.16,0.5))
			rays(Vector2(1420,615),0.65,Color(1,1,1,0.64))
	if cell==7:
		burst(CENTER,1260,PAPER)
		panel(7,torn(Rect2(158,34,1604,1012),7),1+0.32*t*t,Vector2(0.5,0.76))
		rays(CENTER,1,Color(1,1,1,0.73))
		var flash := 1-smoothstep(0,0.24,elapsed)
		draw_rect(SCREEN,Color(1,1,1,flash))
	if cell==8:
		panel(8,torn(Rect2(218,54,1484,972),8),1.0+0.14*(1-reveal)+0.025*t)
		for i in 24:
			var x := 26+posmod(i*133,158)
			star(Vector2(x if i%2 else 1920-x,40+posmod(i*167,1000)),8+6*sin(elapsed*3+i),Color.WHITE)
		var heart := Vector2(941,461)
		var pulse := 1+0.1*sin(elapsed*6)
		for i in 6: draw_circle(heart,(18+9*i)*pulse,Color(game.PINK,0.095))
		star(heart,23*pulse,Color.WHITE)
	if phase==1:
		# A paper-white iris grows from the heart and reveals the level.
		var radius := 1350*smoothstep(0,0.32,elapsed)
		if radius>1: draw_circle(Vector2(941,461),radius,PAPER)
	if page==0: draw_rect(SCREEN,Color(PAPER,1-smoothstep(0,0.4,elapsed)))

func comet(i: int):
	var a = game.actors[i]
	var foot: Vector2 = game.get_canvas_transform()*a.position
	var tint: Color = a.tint
	var side := 1 if i==0 else -1
	var time := elapsed-0.4-0.14*i
	var hit := time-1.07
	var start := foot+Vector2(side*390,-990)
	var end := foot-Vector2(0,26)
	var path := end-start
	if hit<0:
		var pos: Vector2 = start+path*pow(clampf(time/1.07,0,1),1.65)
		var n := path.normalized()
		for k in 4:
			var width := 36.0-k*8
			var tail := pos-n*(630-100*k)
			var corner := n.orthogonal()*width
			draw_colored_polygon(PackedVector2Array([pos-corner,tail,pos+corner]),Color(tint,0.22+0.14*k))
			draw_circle(pos,width*1.35,Color(tint,0.18))
		for j in 18:
			var f := fposmod(time*1.7+j*0.173,1.0)
			star(pos-n*f*410+n.orthogonal()*sin(j*25.2)*63,9*(1-f),Color(tint,1-f))
		draw_circle(pos,29,tint)
		star(pos,35,Color.WHITE)
		return
	var shock := clampf(hit/0.66,0,1)
	if shock<1:
		draw_set_transform(foot,0,Vector2(1,0.16))
		draw_arc(Vector2.ZERO,26+shock*105,0,TAU,44,Color(tint,1-shock),8)
		draw_set_transform(Vector2.ZERO)
		for j in 15:
			var v := Vector2((j-7)*36,-120-absf(sin(j*1.7))*310)
			var d := hit*2*absf(v.y)/1350/0.66
			star(foot+v*d+Vector2(0,675*d*d),12*(1-shock),Color(tint,1-shock))
	draw_circle(end,68*(1-smoothstep(0,0.29,hit)),Color(tint,0.33))
	var rise := smoothstep(0.64,1.37,hit)
	var bounce := sin(clampf((hit-1.18)/0.45,0,1)*PI)*5
	var h := 32.0+52*rise+bounce-8*sin(PI*clampf(hit/0.24,0,1))
	var width := 94.0-30*rise
	var box := StyleBoxFlat.new()
	box.bg_color = tint
	box.set_corner_radius_all(24)
	draw_style_box(box,Rect2(foot-Vector2(width/2,h),Vector2(width,h-12*rise)))
	for s in [-1,1]:
		draw_circle(foot+Vector2(s*lerpf(44,15,rise),-9),9,tint)
		var arm := foot+Vector2(s*lerpf(44,33,rise)+side*14*(1-rise),-lerpf(7,h*0.37,rise*rise))
		draw_line(foot+Vector2(s*24,-h*0.42),arm,tint,13,true)
		draw_circle(arm,8,tint)
		var eye := foot+Vector2(s*10+side*lerpf(23,6,rise),-h*lerpf(0.4,0.64,rise))
		if hit<0.5 or (hit>0.61 and hit<0.72): draw_line(eye-Vector2(5,0),eye+Vector2(5,0),INK,4,true)
		else: draw_circle(eye,4.5,Color("272b39"))

func _draw():
	if phase==0 or elapsed<0.32: comic()
	else:
		for i in 2: comet(i)
		draw_rect(SCREEN,Color(PAPER,1-smoothstep(0.32,0.76,elapsed)))
