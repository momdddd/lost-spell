extends SceneTree
## The journal survives a restart, a damaged file is kept, trophies open trinkets.
const Journal := preload("res://world/journal.gd")
const Wizard := preload("res://actors/wizard.gd")
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func frames(n := 3):
	for i in n: await process_frame
func run():
	for path in [Journal.SAVE,Wizard.SAVE]: DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var j = Journal.new()
	check(j.rank()=="Ученик" and range(1,8).filter(j.owns).is_empty(),"empty journal")
	j.finish(false,1,0,3,0)
	check(j.rounds==1 and j.wins==0 and j.catches==3 and j.news()=="","a loss is written down")
	j.finish(true,1,2,0,200)
	check(j.owns(1) and j.owns(4) and not j.owns(6),"first clean win")
	check(j.news()=="Перо ночной птицы, Лунная корона" and j.news()=="","news are told once")
	j.finish(true,1,2,1,150)
	j.finish(true,2,3,1,20)
	check(j.owns(2) and j.owns(6) and not j.owns(5) and j.best[1]==200 and j.best[2]==20,"nightmare, three wins, best time")
	j.finish(true,0,5,1,20)
	check(j.owns(5) and j.odd==[2,3,5],"three different odd nights")
	for i in 3: j.foil()
	check(j.owns(3) and j.rank()=="Чародей","thief trophy and rank")
	var again = Journal.new()
	check(again.rounds==5 and again.wins==4 and again.best==j.best and again.odd==j.odd and again.foiled==3 and again.news()=="","read back from disk")
	# A damaged file is neither trusted nor overwritten.
	var f := FileAccess.open(Journal.SAVE,FileAccess.WRITE)
	f.store_string("[journal\nrounds=oops")
	f.close()
	print("The next parse error is expected")
	var broken = Journal.new()
	broken.finish(true,1,0,0,1)
	check(broken.wins==1 and FileAccess.get_file_as_string(Journal.SAVE).contains("oops"),"damaged file is kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Journal.SAVE))
	# In the game: a locked trinket can be tried on, not worn.
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	current_scene.title.play.emit()
	var g = current_scene
	g.errands = 0
	g.errand.reset()
	var room = g.fitting
	await frames()
	room.choose(4,1)
	check(room.hero.trinket==1 and room.hero.ornament.get_child_count()==1 and room.note.text.begins_with("Закрыто"),"locked one is shown")
	room.toggle_book()
	check(room.book.visible and not room.panel.visible and room.lines[0].text=="Ученик","journal opens")
	room.toggle_book()
	room.apply()
	await frames()
	check(g.player.avatar.trinket==0,"locked one is not worn")
	check(g.omen==0,"first round is ordinary")
	# A real win opens it.
	g.player.set_physics_process(false)
	g.kettle.done = 3
	g.player.reset_at(g.Woods.BELL+Vector3(0,.05,1.9))
	g.ring_bell()
	g.player.reset_at(Vector3(2.7,.05,-.3))
	await frames()
	check(g.state==g.Phase.SAFE and g.journal.wins==1 and g.hud.award.text.contains("Перо"),"win gives the feather")
	g.toggle_pause()
	g.toggle_pause()
	check(g.journal.rounds==1,"written once")
	g._continue()
	g.open_fitting()
	room.choose(4,1)
	room.apply()
	await frames()
	check(g.player.avatar.trinket==1 and Wizard.saved_trinket()==1,"feather is worn and saved")
	g._restart()
	g.toggle_pause()
	check(g.hud.award.text=="","an ordinary pause has no award")
	g._continue()
	g.player.falls = 1
	g.player.falls = 2
	g.player.falls = 3
	g.player.falls = 1
	check(g.player.falls_total==3,"revival keeps the count of catches")
	g._restart()
	check(g.player.falls_total==0,"a new round starts clean")
	if not failed: print("PASS JOURNAL")
	g.exit_walk(1 if failed else 0)
