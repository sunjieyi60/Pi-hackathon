extends SceneTree
var failed := 0
func _initialize():
 set_meta("test_input",true)
 call_deferred("run")
func check(ok,label):
 print("PASS " if ok else "FAIL ",label)
 if not ok: failed+=1
func run():
 change_scene_to_file("res://main.tscn")
 for i in 5: await physics_frame
 var game = current_scene
 check(game.story_path=="res://maps","default source is project maps directory")
 for n in range(1,7):
  var data = game.chapter_data(n)
  check(not data.has("error") and data.get("chapter")==n,"directory chapter "+str(n))
 game.load_chapter(1,true)
 check(game.mode==game.Mode.PLAY and game.actors[0].visible,"first chapter starts directly without opening")
 game.set_physics_process(false)
 game.chat.set_process(false)
 var source = game.Maps.decode(FileAccess.get_file_as_string(game.chapter_file(1)))
 var chats = source.items.filter(func(t): return t.kind=="chat")
 check(game.data.chats==chats,"runtime preserves exact JSON conversations and radius")
 var point = chats.filter(func(item): return item.trigger=="point")[0]
 for actor in game.actors: actor.position=Vector2(point.x,point.y)
 game.chat.new_visit()
 game.chat.scan_points()
 check(not game.chat.waiting.is_empty(),"actual map point queues conversation")
 var scene = game.chat.waiting[0]
 game.chat.start(scene.lines,scene.seconds,scene.id)
 check(game.chat.words.text==scene.lines[0].text,"actual map dialogue renders")
 game.load_chapter(2)
 game.chat.new_visit()
 var interaction = game.data.chats.filter(func(t): return t.trigger=="lock")[0]
 game.actors[0].position=Vector2(interaction.x,interaction.y)
 game.chat.request("lock",0)
 check(game.chat.waiting.size()==1,"actual map interaction queues dialogue")
 for n in [5,6]:
  game.load_chapter(n)
  game.set_physics_process(false)
  game.chat.set_process(false)
  check(game.data.chats.size()==3,"chapter %d has dialogue plus narration"%n)
  for conversation in game.data.chats:
   game.chat.new_visit()
   for actor in game.actors: actor.position=Vector2(conversation.x,conversation.y)
   if conversation.trigger=="point": game.chat.scan_points()
   else: game.chat.request(conversation.trigger,0)
   check(game.chat.waiting.any(func(item): return item.id==conversation.id),"configured trigger queues "+conversation.id)
 game.load_chapter(6)
 game.chat.set_process(false)
 game.chat.new_visit()
 for actor in game.actors: actor.position=Vector2(1820,1880)
 game.transition(1)
 check(game.mode==game.Mode.PLAY and game.chat.waiting.any(func(item): return item.id=="c06_together"),"goal waits for queued confession")
 game.chat.waiting.clear()
 game.chat.active_id="c06_together"
 game.transition(1)
 check(game.mode==game.Mode.PLAY,"goal cannot cut off active confession")
 var chapter_scene = game.chapter_data(1)
 check(chapter_scene.narration.pages.size()==4,"chapter narrative is separate map metadata")
 check(not chapter_scene.chats.any(func(item): return item.id.begins_with("narration_")),"no narrator dialogue points in world")
 game.narration.begin(chapter_scene.narration)
 check(game.narration.root.visible and game.narration.body.text==game.narration.pages[0],"independent nonmodal narration renders")
 check(game.narration.root.mouse_filter==Control.MOUSE_FILTER_IGNORE,"narration never captures mouse input")
 var start_position=game.actors[0].position
 game.narration._process(0.5)
 check(game.mode==game.Mode.PLAY,"narration keeps gameplay mode active")
 game.narration.advance()
 check(game.narration.index==1,"automatic advance handler")
 while game.narration.root.visible: game.narration.advance()
 check(not game.narration.root.visible,"last paragraph hides narration")
 var encoded = game.Maps.encode(chapter_scene.items,chapter_scene.extent,chapter_scene.theme,chapter_scene.floating,chapter_scene.bg,chapter_scene.narration)
 check(game.Maps.decode(encoded).narration==chapter_scene.narration,"narrative survives JSON round trip")
 game.editor.load_story(1)
 check(game.editor.narration==chapter_scene.narration,"editor loads separate chapter narrative")
 game.narration.edit(game.editor)
 check(game.editor.modal!=null,"dedicated narrative editor opens")
 game.editor.close_modal()
 var original = game.story_path
 game.story_path="/tmp/nonexistent-physics-map-directory"
 check(game.chapter_data(1).has("error"),"missing map never falls back to root snapshot")
 game.story_path=original
 print("FAILURES ",failed)
 current_scene.soundtrack.shutdown()
 for voice in current_scene.audio.voices: voice.stop()
 await process_frame
 OS.delay_msec(180)
 quit(failed)
