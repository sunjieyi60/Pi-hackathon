extends SceneTree
var game
var failures := 0
func _initialize():
	set_meta("test_input",true)
	call_deferred("run")
func check(ok: bool,label: String):
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ",label)
func near(a: float,b: float) -> bool: return absf(a-b)<0.0001
func run():
	change_scene_to_file("res://main.tscn")
	for i in 5: await physics_frame
	game = current_scene
	game.set_physics_process(false)
	game.load_chapter(2)
	var s = game.stats
	for i in 60: s.tick(1.0/60)
	check(near(s.total.time,1.0) and near(s.run.time,1.0),"one second counted once")
	game.mode = game.Mode.PAUSE
	s.tick(3)
	game.mode = game.Mode.SELECT
	s.tick(3)
	game.mode = game.Mode.PLAY
	game.prefs.show()
	s.tick(3)
	game.prefs.hide()
	check(near(s.total.time,1),"pause menus settings excluded")
	var blue = game.actors[0]
	var pink = game.actors[1]
	blue.keys = blue.LOCK
	blue.update_lock(1.0/60,6,9,true)
	blue.update_lock(1.0/60,6,9,true) # Second toggle releases; not another successful lock.
	check(s.total.locks==1 and s.total.players[0].locks==1,"successful lock counts activation only")
	blue.remaining = 4
	blue.position = Vector2(600,950)
	pink.position = Vector2(600,1050)
	blue.keys = blue.DOWN
	game.hold_hands()
	game.hold_hands()
	check(game.holder==0 and s.total.hands==1,"actual grasp counted once")
	s.tick(0.5)
	check(near(s.total.hand_time,0.5) and near(s.total.players[0].hand_time,0.5),"held hands timed once with attribution")
	game.holder = -1
	s.tick(0.5)
	check(near(s.total.hand_time,0.5),"released hands stop clock")
	blue.remaining = 0
	blue.position = Vector2(600,900)
	pink.position = Vector2(600,984)
	s.tick(0.01)
	s.tick(0.01)
	check(s.total.heads==1,"continuous head contact counts once")
	blue.keys = blue.JUMP
	blue.walk(1.0/60,pink,game.speed,game.crouch_speed,game.gravity,game.jump,game.terminal)
	check(s.total.head_jumps==1,"actual head jump event")
	blue.position = Vector2(600,900)
	pink.position = Vector2(700,1100)
	blue.remaining = 5
	blue.keys = 0
	pink.keys = pink.HOOK
	game.update_links(1.0/60)
	check(not game.ropes[1].is_empty() and s.total.hooks==1,"confirmed partner hook")
	pink.keys = 0
	blue.keys = blue.REEL
	game.update_links(0.1)
	game.update_links(0.1)
	check(s.total.reels==1 and near(s.total.reel_time,0.2) and s.total.players[0].reels==1,"continuous actual shortening counts once")
	blue.keys = 0
	game.update_links(0.1)
	blue.keys = blue.REEL
	game.update_links(0.1)
	check(s.total.reels==2,"release then shorten counts next reel")
	game.ropes[1].length = game.min_rope
	game.update_links(0.1)
	var reel_time: float = s.total.reel_time
	game.update_links(0.1)
	check(near(s.total.reel_time,reel_time),"holding at minimum is not reeling")
	game.ropes = [{},{}]
	game.restore_rope_view()
	blue.keys = 0
	blue.remaining = 0
	pink.remaining = 0
	blue.position = Vector2(600,700)
	pink.position = Vector2(800,700)
	game.send_wave(0)
	game.send_wave(0)
	check(s.total.waves==1,"effective wave once; cooldown does not count")
	var elapsed: float = s.run.time
	game.transition(0,3)
	game.transition(0,3)
	check(s.run.deaths==1 and s.run.players[0].deaths==1 and s.run.players[1].deaths==1,"shared death deduplicated; individual casualties attributed")
	game.load_level(0,true)
	check(s.run.deaths==1 and near(s.run.time,elapsed),"checkpoint preserves effort")
	game.load_level(0)
	check(s.run.deaths==1 and near(s.run.time,elapsed),"manual retry also preserves effort")
	s.tick(2)
	s.finish()
	s.finish()
	check(s.levels.chapter_2.stats.clears==1 and s.levels.chapter_2.history.size()==1,"finish and history deduplicated")
	check(near(s.levels.chapter_2.last.time,elapsed+2) and s.levels.chapter_2.last.deaths==1,"clear time includes failed attempts")
	game.load_chapter(2)
	check(s.run.time==0 and s.run.deaths==0,"replay after clear starts new visit")
	s.tick(1)
	s.finish()
	check(s.levels.chapter_2.history.size()==2 and near(s.levels.chapter_2.best,1),"all clear records and fastest preserved")
	s.path = "res://.godot/physics-coop-stats-test.cfg"
	s.test_mode = false
	s.dirty = true
	s.save()
	var saved_time: float = s.total.time
	s.total = s.bag()
	s.levels = {}
	s.load_local()
	check(near(s.total.time,saved_time) and s.levels.chapter_2.history.size()==2,"disk round trip preserves totals and history")
	for n in 7:
		s.browse(n)
		check(game.ui.buttons.size()==4,"stats page %d"%n)
	s.history(2)
	check(game.ui.buttons.size()==3,"history navigation")
	game.title()
	check(s.key=="" and near(s.total.time,saved_time),"title ends current visit and retains lifetime")
	game.load_chapter(1)
	game.editor.testing = true
	s.tick(5)
	s.event("hands",0)
	check(near(s.total.time,saved_time),"editor tests excluded")
	game.editor.testing = false
	game.title()
	game.load_level(3)
	blue = game.actors[0]
	pink = game.actors[1]
	blue.position = Vector2(1100,590)
	pink.position = Vector2(1020,700)
	blue.keys = blue.DOWN
	blue.set_crouch(true)
	blue.velocity = Vector2(0,35)
	blue.move_and_slide()
	var hands_before: float = s.total.hands
	var rescue_before: float = s.total.rescues
	game.try_reach()
	check(game.helper==0 and s.total.hands==hands_before+1,"ledge rescue begins with a real grasp")
	if game.helper>=0: game.lift(game.pull_seconds)
	check(game.helper==-1 and s.total.rescues==rescue_before+1,"completed ledge rescue counted")
	game.title()
	game.soundtrack.shutdown()
	await process_frame
	OS.delay_msec(180)
	quit(failures)
