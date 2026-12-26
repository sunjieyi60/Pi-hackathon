extends SceneTree
var game
var failed := 0
func _initialize():
	set_meta("test_input",true)
	call_deferred("run")
func frames(n: int):
	for i in n: await physics_frame
func check(ok: bool,label: String):
	if not ok: failed += 1
	print("PASS " if ok else "FAIL ",label)
func run():
	create_timer(20).timeout.connect(func(): print("FAIL timeout");quit(1))
	change_scene_to_file("res://main.tscn")
	await frames(5)
	game = current_scene
	var content = preload("res://story_content.gd")
	var rewards = game.achievements
	check(rewards.enabled.size()==19,"19 active rewards")
	var ids := {}
	for chapter in content.CHAPTERS:
		var c: Dictionary = content.CHAPTERS[chapter]
		var source: Dictionary = content.BUNDLED[int(chapter)].data
		var chats: Array = source.items.filter(func(t): return t.kind=="chat")
		check(c.rewards.size() in [2,3] and chats.size() in [2,3],"compact content "+chapter)
		for scene in chats:
			check(not ids.has(scene.id) and scene.lines.size() in [2,3,4],"unique short scene "+scene.id)
			ids[scene.id] = true
		for id in c.rewards: check(rewards.Icons.texture(c.rewards[id].icon)!=null,"icon "+id)
	for n in range(1,5):
		game.load_chapter(n)
		var source: Dictionary = content.BUNDLED[n].data
		check(game.data.items==game.Maps.decode(JSON.stringify(source)).items,"copied geometry used verbatim %d"%n)
		check(game.Maps.check(game.data.items,game.data.get("floating",0))=="","copied map valid %d"%n)
	game.load_chapter(4)
	check(game.data.spawn[0].x==2340 and game.distance_boards.size()==15 and game.collapsing.size()==6,"distance chapter matches edited map")
	game.set_physics_process(false)
	rewards.event("distance_far")
	rewards.event("checkpoint")
	check(not rewards.unlocked.has("distance"),"one distance direction insufficient")
	rewards.event("distance_near")
	rewards.event("checkpoint")
	check(rewards.unlocked.has("distance"),"both distance modes then checkpoint earn reward")
	rewards.popup.remaining = 0
	rewards.award("gems_4")
	rewards.award("perfect_4")
	check(rewards.popup.shown.size()==2 and rewards.popup.primary=="perfect_4","burst merges with distinctive reward first")
	var remaining: float = rewards.popup.remaining
	rewards.award("perfect_4")
	check(rewards.popup.shown.size()==2 and rewards.popup.remaining==remaining,"duplicate neither stacks nor extends popup")
	game.mode = game.Mode.PAUSE
	rewards.popup._process(2)
	check(rewards.popup.remaining==remaining and not rewards.popup.card.visible,"pause freezes reward popup")
	game.mode = game.Mode.PLAY
	game.load_chapter(2)
	rewards.event("brake",0)
	check(not rewards.unlocked.has("steady"),"no spring means no air-brake award")
	rewards.event("spring",0)
	rewards.event("brake",0)
	check(rewards.unlocked.has("steady"),"recent spring and successful brake")
	game.actors[0].remaining = 0
	rewards.event("grasp",0)
	check(not rewards.unlocked.has("support"),"ordinary ledge lift is not fixed handhold award")
	game.actors[0].remaining = 3
	rewards.event("grasp",0)
	check(rewards.unlocked.has("support"),"actual fixed grasp earns support")
	game.load_chapter(3)
	rewards.event("hook",0)
	check(not rewards.unlocked.has("pin"),"hook alone does not award letting go")
	rewards.event("release",0)
	rewards.reset(true)
	check(rewards.released[0].is_empty(),"death drops release candidate")
	rewards.path = "/tmp/physics-story-rewards.cfg"
	rewards.award("clear_1",false)
	rewards.award("gems_3")
	var cfg := ConfigFile.new()
	cfg.load(rewards.path)
	check(cfg.get_value("unlocked","clear_1",false) and cfg.get_value("unlocked","gems_3",false),"old and new collection preserved together")
	game.load_chapter(1)
	var chat = game.chat
	chat.new_visit()
	chat.request("head",1)
	chat.request("head",1)
	check(chat.waiting.size()==1 and chat.waiting[0].lines[1].speaker==1,"dialogue deduplicates and binds actual actor")
	game.actors[0].position = Vector2(300,300)
	game.actors[1].position = Vector2(400,300)
	check(not chat.safe(),"airborne actors defer chat")
	chat.reset_view()
	chat.request("head",1)
	check(chat.waiting.is_empty(),"checkpoint or retry does not replay seen scene")
	chat.new_visit()
	chat.request("head",0)
	check(chat.waiting.size()==1,"new visit permits scene again")
	chat.start(chat.waiting[0].lines)
	game.mode = game.Mode.PAUSE
	var elapsed: float = chat.elapsed
	chat._process(5)
	check(chat.elapsed==elapsed and not chat.card.visible,"pause freezes chat")
	game.mode = game.Mode.PLAY
	chat._process(0.5)
	check(chat.elapsed>elapsed and chat.card.visible,"resume continues same chat")
	for control in chat.root.find_children("*","Control",true,false): check(control.mouse_filter==Control.MOUSE_FILTER_IGNORE,"chat never blocks input")
	for control in rewards.popup.root.find_children("*","Control",true,false): check(control.mouse_filter==Control.MOUSE_FILTER_IGNORE,"reward never blocks input")
	game.title()
	print("Results: ",failed," failed")
	quit(1 if failed>0 else 0)
