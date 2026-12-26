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
 game.load_chapter(1)
 game.set_physics_process(false)
 game.chat.set_process(false)
 var source = game.Maps.decode(FileAccess.get_file_as_string(game.chapter_file(1)))
 var chats = source.items.filter(func(t): return t.kind=="chat")
 check(game.data.chats==chats,"runtime preserves exact JSON conversations and radius")
 var point = chats[0]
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
 var original = game.story_path
 game.story_path="/tmp/nonexistent-physics-map-directory"
 check(game.chapter_data(1).has("error"),"missing map never falls back to root snapshot")
 game.story_path=original
 print("FAILURES ",failed)
 quit(failed)
