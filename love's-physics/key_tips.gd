extends Control
const ROWS := ["移动","跳跃","蹲下 / 伸手","坚定不移","奉献","钩锁 / 松绳","按住收绳"]
const TOP := 254.0
var opacity := [1.0,1.0]
@onready var game = get_parent().get_parent()

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()

func overlap(side: int) -> bool:
	var panel := Rect2(24 if side==0 else 1672,TOP,224,355)
	for actor in game.actors:
		var feet: Vector2 = actor.get_global_transform_with_canvas().origin
		if panel.intersects(Rect2(feet-Vector2(60,165),Vector2(120,185))): return true
	return false

func _process(dt):
	if not visible: return
	for side in 2:
		opacity[side] = move_toward(opacity[side],0.16 if overlap(side) else 0.94,dt*6)
	queue_redraw()

func _draw():
	var font = get_parent().font
	var prefs = game.prefs
	for side in 2:
		var ink := Color("ba325e") if side==0 else Color("265ea9")
		var base := Vector2(24 if side==0 else 1672,TOP)
		var alpha: float = opacity[side]
		draw_string(font,base+Vector2(0,25),"小粉" if side==0 else "小蓝",HORIZONTAL_ALIGNMENT_LEFT,224,22,Color(ink,alpha))
		for i in ROWS.size():
			var at := base+Vector2(0,60+i*29)
			var key: String = prefs.caption(prefs.action(side,mini(i+1,6)))
			if i==0: key = prefs.caption(prefs.action(side,0))+"  "+key
			draw_string(font,at,ROWS[i],HORIZONTAL_ALIGNMENT_LEFT,110,18,Color(Color("465269"),alpha))
			draw_string(font,at+Vector2(108,0),key,HORIZONTAL_ALIGNMENT_RIGHT,116,19,Color(ink,alpha))
		var carry: String = prefs.caption(prefs.action(side,3))+" + "+prefs.hook(side)+" 举放"
		draw_string(font,base+Vector2(0,270),carry,HORIZONTAL_ALIGNMENT_LEFT,224,17,Color(ink,alpha))
		draw_string(font,base+Vector2(0,295),"方向 + "+prefs.hook(side)+" 投掷",HORIZONTAL_ALIGNMENT_LEFT,224,17,Color(ink,alpha))
		var common: String = prefs.caption("restart")+" 重试 2s   "+prefs.caption("pause_game")+" 暂停"
		draw_string(font,base+Vector2(0,324),common,HORIZONTAL_ALIGNMENT_LEFT,224,17,Color(Color("657085"),alpha))
