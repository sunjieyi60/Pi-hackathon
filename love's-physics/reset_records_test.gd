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
 var g=current_scene
 g.stats.path="/tmp/love-reset-stats.cfg"
 g.achievements.path="/tmp/love-reset-achievements.cfg"
 g.stats.total.time=120
 g.stats.levels={"chapter_1":{"label":"test","stats":g.stats.bag(),"last":g.stats.bag(),"history":[],"best":12}}
 g.stats.journeys=[{"id":"old"}]
 g.stats.dirty=true
 g.stats.save()
 g.achievements.award("shoulder",false)
 check(g.stats.clear_local_records(),"statistics reset succeeds")
 check(g.stats.total.time==0 and g.stats.levels.is_empty() and g.stats.journeys.is_empty(),"all stats and journey records cleared")
 check(g.achievements.unlocked.has("shoulder"),"stats reset preserves achievements")
 g.stats.load_local()
 check(g.stats.total.time==0 and g.stats.journeys.is_empty(),"stats reset persists on reload")
 g.stats.total.time=42
 check(g.achievements.clear_local_records(),"achievement reset succeeds")
 check(g.achievements.unlocked.is_empty() and g.achievements.popup.shown.is_empty(),"unlocks and popup state cleared")
 var cfg=ConfigFile.new()
 check(cfg.load(g.achievements.path)==OK and not cfg.has_section("unlocked"),"achievement save cleared")
 check(g.stats.total.time==42,"achievement reset preserves statistics")
 g.achievements.award("shoulder")
 check(g.achievements.unlocked.has("shoulder"),"achievement can unlock again")
 g.prefs.open()
 g.prefs.switch_page(1)
 check(g.prefs.reset_buttons.size()==2 and g.prefs.reset_buttons.all(func(b):return not b.disabled),"settings exposes two enabled reset actions")
 g.prefs.confirm_records_reset("成就")
 check(g.prefs.reset_dialog.visible and g.achievements.unlocked.has("shoulder"),"confirmation does not reset before approval")
 g.prefs.reset_dialog.get_cancel_button().pressed.emit()
 g.prefs.reset_dialog.hide()
 check(g.achievements.unlocked.has("shoulder"),"cancel preserves unlocks")
 g.mode=g.Mode.PAUSE
 check(not g.stats.clear_local_records() and not g.achievements.clear_local_records(),"active game cannot reset records")
 g.mode=g.Mode.TITLE
 g.achievements.path="/missing-directory/achievements.cfg"
 check(not g.achievements.clear_local_records() and g.achievements.unlocked.has("shoulder"),"write failure preserves memory records")
 g.soundtrack.shutdown()
 for voice in g.audio.voices: voice.stop()
 await process_frame
 OS.delay_msec(180)
 print("FAILURES ",failed)
 quit(failed)
