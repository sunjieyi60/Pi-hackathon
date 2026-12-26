extends CanvasLayer

var root := ColorRect.new()
var heading := Label.new()
var body := Label.new()
var pages := []
var index := 0
var elapsed := 0.0
var previewing := false
@onready var game = get_parent()

func _ready():
 layer = 17
 add_child(root)
 root.position=Vector2(420,96)
 root.size=Vector2(1080,210)
 root.mouse_filter=Control.MOUSE_FILTER_IGNORE
 root.color=Color.TRANSPARENT
 root.draw.connect(draw_caption)
 root.hide()
 for label in [heading,body]:
  root.add_child(label)
  label.mouse_filter=Control.MOUSE_FILTER_IGNORE
  label.add_theme_font_override("font",game.ui.font)
 heading.position=Vector2(24,34)
 heading.size=Vector2(1032,30)
 heading.add_theme_font_size_override("font_size",20)
 heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 heading.add_theme_color_override("font_color",Color("68716a"))
 body.position=Vector2(24,80)
 body.size=Vector2(1032,112)
 body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 body.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 for label in [heading,body]:
  label.add_theme_color_override("font_outline_color",Color("faf9f6"))
  label.add_theme_constant_override("outline_size",6)
 body.add_theme_font_size_override("font_size",30)
 body.add_theme_color_override("font_color",Color("393e4b"))
 body.add_theme_constant_override("line_spacing",8)

func draw_caption():
 # Same flat blue/pink marks and rope language as the two characters.
 var paper := Color("faf9f6")
 var ink := Color("393e4b")
 var center := root.size.x*0.5
 var thread := PackedVector2Array()
 for i in range(33):
  var t := float(i)/32.0
  thread.append(Vector2(center-60+t*120,12+sin(t*PI)*7))
 root.draw_polyline(thread,paper,7,true)
 root.draw_polyline(thread,Color(ink,0.48),2,true)
 for endpoint in [[center-60,game.BLUE],[center+60,game.PINK]]:
  root.draw_circle(Vector2(endpoint[0],12),6,paper)
  root.draw_circle(Vector2(endpoint[0],12),4,endpoint[1])

func begin(data: Dictionary):
 pages.clear()
 for page in data.get("pages",[]):
  for paragraph in page.split("\n\n",false):
   if paragraph.strip_edges()!="": pages.append(paragraph.strip_edges())
 index=0
 elapsed=-1.0
 previewing=game.mode==game.Mode.EDITOR
 heading.text=data.get("title","")
 root.visible=not pages.is_empty()
 if root.visible: render_page()

func render_page():
 body.text=pages[index]
 root.queue_redraw()
 root.modulate.a=0

func _process(dt: float):
 if pages.is_empty() or index>=pages.size(): return
 var active: bool = not game.prefs.visible and (game.mode==game.Mode.PLAY or (previewing and game.mode==game.Mode.EDITOR))
 root.visible=active
 if not active: return
 elapsed+=dt
 var duration: float = maxf(4.0,pages[index].length()*0.09)
 root.modulate.a=clampf(elapsed/0.4,0,1)*clampf((duration-elapsed)/0.5,0,1)
 if elapsed>=duration+1.0:
  if not game.lan.is_guest() or previewing: advance()

func advance():
 if game.lan.is_guest() and not previewing: return
 if game.lan.is_host() and not previewing: turn.rpc_id(game.lan.partner,game.lan.epoch,index+1)
 turn(game.lan.epoch,index+1)

@rpc("authority","call_remote","reliable")
func turn(epoch: int,page: int):
 if epoch!=game.lan.epoch or page!=index+1: return
 index=page
 elapsed=0
 if index>=pages.size():
  root.hide()
  pages.clear()
 else: render_page()

func edit(editor):
 var panel=editor.make_modal()
 editor.label(panel,"旁白编排 · 游玩中展示",60,30,900,36)
 editor.label(panel,"空一行分成下一段，游玩中自动淡入淡出，不暂停操作。",60,95,920,22)
 var title := LineEdit.new()
 title.position=Vector2(60,145)
 title.size=Vector2(920,55)
 title.text=editor.narration.get("title","")
 editor.style(title,26)
 panel.add_child(title)
 var text := TextEdit.new()
 text.position=Vector2(60,230)
 text.size=Vector2(920,430)
 text.text="\n\n".join(editor.narration.get("pages",[]))
 text.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
 editor.style(text,26)
 panel.add_child(text)
 editor.button(panel,"取消",60,745,240,editor.close_modal)
 editor.button(panel,"预览",330,745,240,func():
  begin({"title":title.text,"pages":Array(text.text.split("\n\n",false))}))
 editor.button(panel,"应用叙事",650,745,330,func():
  var parsed := []
  for page in text.text.split("\n\n",false):
   if page.strip_edges()!="": parsed.append(page.strip_edges())
  if parsed.size()>12 or parsed.any(func(page): return page.length()>400):
   editor.say("最多 12 组，每组最多 400 字。",true)
   return
  editor.narration={"title":title.text,"pages":parsed}
  editor.close_modal()
  editor.say("叙事已应用；保存地图或应用到主线后生效。"),true)
