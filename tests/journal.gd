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
	check(not j.owns(8) and not j.owns(14) and j.progress(14)=="1/3","one place of three")
	j.finish(true,0,0,1,310,1)
	j.finish(true,0,0,1,20,2)
	check(j.owns(7) and j.owns(8) and j.owns(14) and j.owns(15) and j.owns(13) and not j.owns(16),"every place, an early win, five wins")
	for i in 5: j.count("tasks")
	for i in 3: j.count("escapes")
	j.count("friends")
	check(j.owns(9) and j.owns(10) and j.owns(12) and not j.owns(11),"tasks, escapes and a hedgehog")
	j.count("rides")
	check(j.owns(11) and j.TROPHIES.size()==19,"ride")
	var again = Journal.new()
	check(again.rounds==7 and again.wins==6 and again.grove==4 and again.hamlet==1 and again.tasks==5 and again.escapes==3 and again.rides==1 and again.friends==1 and again.best==j.best and again.odd==j.odd and again.foiled==3 and again.news()=="","read back from disk")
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
	g.cook = 0
	g.errand.reset()
	var room = g.fitting
	await frames()
	room.choose(4,1)
	check(room.hero.trinket==1 and room.hero.ornament.get_child_count()==1 and room.note.text.begins_with("Закрыто"),"locked one is shown")
	room.choose(5,1)
	room.refresh([0,4,0,0])
	check(room.hero.wand==1 and room.hero.pieces.ShoeL.mesh==Wizard.Gear.shoe(1) and room.note.text.contains("метлу"),"staff and shoes are tried on")
	room.toggle_book()
	check(room.book.visible and not room.panel.visible and room.lines[0].text=="Ученик","journal opens")
	room.toggle_book()
	room.apply()
	await frames()
	check(g.player.avatar.wand==0 and g.player.avatar.look[1]==0,"locked staff and shoes stay in the room")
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
	g.journal.count("rides")
	g.journal.rounds = 10
	g.open_fitting()
	room.choose(5,1)
	room.refresh([0,5,0,0])
	room.apply()
	await frames()
	check(g.player.avatar.wand==1 and Wizard.saved_wand()==1 and Wizard.saved()==[0,5,0,0],"won staff and shoes are worn and saved")
	g.open_fitting()
	room.choose(0,1)
	check(room.hero.look[1]==5,"another suit keeps the won shoes")
	room.choose(0,-1)
	room.apply()
	g.journal.news()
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
