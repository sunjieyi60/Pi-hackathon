extends SceneTree
var game
var failures := 0
func _initialize():
	set_meta("test_input",true)
	call_deferred("run")
func check(ok: bool,label: String):
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ",label)
func run():
	change_scene_to_file("res://main.tscn")
	for i in 5: await physics_frame
	game = current_scene
	var a = game.achievements
	check(a.definitions.size()==36,"36 achievements")
	var slots := {}
	for id in a.definitions:
		var icon = a.Icons.texture(id)
		check(icon!=null and icon.region.size.x>0 and not icon.get_image().is_invisible(),"icon exists "+id)
		check(not slots.has(icon.region),"distinct atlas region "+id)
		slots[icon.region] = true
	check(a.Icons.texture("secret")!=null,"hidden achievement cover")
	game.load_chapter(4)
	a.event("spring",0)
	a.event("spring",0)
	check(not a.unlocked.has("bounce"),"same player cannot claim duo achievement")
	a.reset(true)
	a.event("spring",1)
	check(a.unlocked.has("bounce") and a.failed,"checkpoint retains duo participation and failure")
	a.award("bounce")
	check(a.extra==0,"duplicate unlock is silent")
	a.reset(false)
	check(a.bounced==0 and not a.failed and a.unlocked.has("bounce"),"restart clears attempt but retains collection")
	game.crystals = (1<<game.data.gems.size())-1
	a.failed = true
	a.finish()
	check(a.unlocked.has("gems_4") and a.unlocked.has("clear_4") and not a.unlocked.has("perfect_4"),"failed run cannot earn perfect")
	a.reset(false)
	a.finish()
	check(a.unlocked.has("perfect_4"),"clean full collection earns perfect")
	game.load_chapter(7)
	a.event("spike",0)
	a.event("spike",0)
	check(not a.unlocked.has("spikes"),"same player spikes excluded")
	a.reset(true)
	a.event("spike",1)
	check(a.unlocked.has("spikes"),"both players across checkpoint deaths")
	a.reset(false)
	check(a.pricked==0,"restart clears spike participation")
	check(a.visible_ids(6,game.chapter_data(6))==["clear_6"],"no unavailable objectives in chapter six")
	a.award("gems_6",false)
	check(a.visible_ids(6,game.chapter_data(6)).has("gems_6"),"historical award preserved")
	for n in range(1,9):
		a.browse(n)
		check(game.ui.buttons.size()==3,"album navigation %d"%n)
	game.title()
	game.soundtrack.shutdown()
	await process_frame
	OS.delay_msec(180)
	quit(failures)
