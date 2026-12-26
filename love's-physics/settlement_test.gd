extends SceneTree
var game
var failures := 0
func _initialize():
	set_meta("test_input",true)
	call_deferred("run")
func frames(n: int):
	for i in n: await physics_frame
func check(ok: bool,label: String):
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ",label)
func same(a,b) -> bool:
	if (a is float or a is int) and (b is float or b is int): return absf(float(a)-float(b))<0.0001
	if a is Dictionary and b is Dictionary:
		if a.size()!=b.size(): return false
		for key in a:
			if not b.has(key) or not same(a[key],b[key]): return false
		return true
	if a is Array and b is Array:
		if a.size()!=b.size(): return false
		for i in a.size():
			if not same(a[i],b[i]): return false
		return true
	return a==b
func run():
	create_timer(20).timeout.connect(func(): print("FAIL timeout");quit(1))
	change_scene_to_file("res://main.tscn")
	await frames(5)
	game = current_scene
	game.prefs.path = "res://.godot/physics-full-campaign-prefs.cfg"
	for n in range(1,7):
		game.load_chapter(n)
		if n==2:
			game.stats.tick(73)
			game.stats.event("locks",0)
			game.stats.death(1)
			game.achievements.award("duo_lock")
			game.load_level(0)
		if n==3:
			game.stats.tick(27)
			game.stats.event("hooks",1)
		if n==6:
			check(not game.settlement.is_final(1),"entering chapter six alone is not completion")
			game.stats.tick(20)
			game.stats.event("waves",0)
			game.stats.event("waves",1)
		game.transition(1)
		await frames(40)
		if n<6:
			check(game.mode==game.Mode.PLAY and game.chapter==n+1,"chapter %d flows without summary"%n)
			check(game.stats.journeys.is_empty(),"no early archive after chapter %d"%n)
	check(game.mode==game.Mode.RESULT and game.settlement.completed_chapters==63,"all six actual clears open summary")
	check(game.audio.counts.get("ending",0)==1,"full-campaign ending cue once")
	var record: Dictionary = game.settlement.snapshot.duplicate(true)
	check(record.stages.size()==6 and record.chapter_mask==63,"summary contains six completed main chapters")
	check(record.facts.time>=120 and record.facts.deaths==1 and record.facts.hooks==1,"full campaign effort aggregates across retries")
	check(record.quote.contains("重新出发了 1 次") and record.quote.contains("双向奔赴"),"message uses full campaign facts")
	check(record.awards.size()==27 and record.awards.any(func(a): return a.id=="duo_lock" and a.earned and a.fresh),"applicable chapter awards and earlier unlocks retained")
	check(record.awards.any(func(a): return a.id=="mobile_pad" and a.hidden and a.title=="？？？"),"secret remains concealed")
	var t: float = game.stats.total.time
	await frames(120)
	check(game.mode==game.Mode.RESULT and game.stats.total.time==t,"reading summary does not count time")
	game.settlement.show_page(5)
	game.settlement.show_stages(1)
	game.settlement.show_page(0)
	game.settlement.capture(1)
	check(game.stats.journeys.size()==1,"pagination and duplicate capture cannot duplicate summary")
	game.stats.path = "res://.godot/physics-full-campaign-stats.cfg"
	game.stats.test_mode = false
	game.stats.dirty = true
	game.stats.save()
	game.stats.load_local()
	check(game.stats.journeys.size()==1 and same(game.stats.journeys[0].memory,record),"complete summary survives disk round trip")
	game.settlement.proceed()
	game.settlement.proceed()
	check(game.mode==game.Mode.TITLE and game.settlement.completed_chapters==0,"ending continues once and clears campaign completion")
	game.title()
	game.load_chapter(6)
	game.transition(1)
	await frames(40)
	check(game.mode!=game.Mode.RESULT and game.stats.journeys.size()==1,"chapter six selected alone never opens summary")
	game.title()
	for n in range(4,7):
		game.load_chapter(n)
		game.transition(1)
		await frames(40)
	check(game.mode!=game.Mode.RESULT and game.stats.journeys.size()==1,"middle-to-end play does not count as full campaign")
	game.title()
	for n in 6:
		game.load_chapter(1)
		game.transition(1)
		game.advance_after_clear(1)
	check(game.settlement.completed_chapters==1,"six repeated clears are only one distinct chapter")
	game.load_chapter(6)
	game.transition(1)
	await frames(40)
	check(game.mode!=game.Mode.RESULT and game.stats.journeys.size()==1,"duplicate chapters cannot replace missing chapters")
	game.title()
	for n in range(1,5):
		game.load_chapter(n)
		game.transition(1)
		game.advance_after_clear(1)
	game.title()
	for n in range(5,7):
		game.load_chapter(n)
		game.transition(1)
		await frames(40)
	check(game.mode!=game.Mode.RESULT and game.stats.journeys.size()==1,"completion cannot be assembled across separate rounds")
	game.title()
	game.load_chapter(1)
	game.transition(0,1)
	await frames(75)
	check(game.settlement.completed_chapters==0 and game.mode==game.Mode.PLAY,"death and respawn never count as a clear")
	game.title()
	game.load_level(7)
	game.transition(8)
	await frames(40)
	check(game.mode!=game.Mode.RESULT and game.stats.journeys.size()==1,"legacy completion never opens main campaign summary")
	game.title()
	game.start_custom(game.editor.SAMPLE.duplicate(true))
	game.transition(1)
	await frames(40)
	check(game.mode!=game.Mode.RESULT and game.stats.journeys.size()==1,"custom map completion never opens campaign summary")
	check(game.audio.counts.get("ending",0)==1,"partial and custom clears never replay the full-campaign ending cue")
	game.title()
	game.load_chapter(6)
	game.settlement.capture(1)
	game.settlement.open()
	check(game.mode==game.Mode.PLAY and game.settlement.snapshot.is_empty(),"direct partial capture and open are guarded")
	check(game.settlement.journey.time<1,"new round excludes previous lifetime totals")
	game.stats.journey_history(0)
	check(game.ui.buttons.size()==3,"full campaign memories remain accessible")
	game.title()
	print("Results: ",failures," failed")
	game.soundtrack.shutdown()
	await process_frame
	OS.delay_msec(180)
	quit(1 if failures>0 else 0)
