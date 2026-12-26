extends RefCounted
const Maps = preload("res://map_format.gd")
const VIOLET := Color("a477e5")

# Clip moving diagonal streaks to each component instead of filling group gaps.
static func stripes(rect: Rect2,clock: float) -> Array:
	var segments := []
	var phase := fposmod(clock*32.0,48.0)
	var start := rect.position.x+rect.position.y
	var finish := rect.end.x+rect.end.y
	for index in range(floori((start-phase)/48.0),ceili((finish-phase)/48.0)+1):
		var sum: float = index*48.0+phase
		var left := maxf(rect.position.x,sum-rect.end.y)
		var right := minf(rect.end.x,sum-rect.position.y)
		if right>left:
			segments.append([Vector2(left,sum-left),Vector2(right,sum-right)])
	return segments

static func draw(canvas: CanvasItem,cargo,clock: float,view: Rect2):
	for item in cargo.objects:
		if not cargo.pickable(item.source): continue
		var bounds: Rect2 = cargo.rectangle(item)
		if not view.intersects(bounds.grow(15)): continue
		var offset: Vector2 = item.body.position-item.origin
		for part in item.parts:
			if part.kind=="rules": continue
			var rect := Maps.collider(Maps.terrain(part)) if part.kind in Maps.TERRAIN else Maps.bounds(part)
			rect.position += offset
			rect = rect.intersection(view)
			if not rect.has_area(): continue
			var alpha := 0.10+0.08*float(item.hint)
			for segment in stripes(rect,clock):
				canvas.draw_line(segment[0],segment[1],Color(VIOLET,alpha),5,true)
				canvas.draw_line(segment[0],segment[1],Color("d9bcff",alpha*0.7),1,true)
		if item.holder>=0 or item.hint<=0: continue
		var breath := 0.5+0.5*sin(clock*3.2)
		var frame := bounds.grow(7+2*breath)
		var arm := minf(18,minf(frame.size.x,frame.size.y)*0.3)
		var ink := Color(VIOLET,item.hint*(0.5+0.35*breath))
		for sign in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
			var point: Vector2 = frame.get_center()+sign*frame.size/2
			canvas.draw_polyline(PackedVector2Array([point-Vector2(sign.x*arm,0),point,point-Vector2(0,sign.y*arm)]),ink,2.5,true)
