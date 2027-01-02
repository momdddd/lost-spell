extends SceneTree
## The page about the forest folk: filled only by real meetings, kept on the
## disk, silent while it matters, and it gives no disguise away.
const Journal := preload("res://world/journal.gd")
const Woods := preload("res://world/woods.gd")
var g
var b
var p
var e
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func ticks(n := 20):
	for i in n: await process_frame
func look(at: Vector3, gap: float):
	p.reset_at(at+Vector3(0,.05,gap))
	p.rotation.y = 0.
	p.view.rotation.x = 0.
	p.velocity = Vector3.ZERO
## Nobody yet, then the change, then the entry.
func meets(who: int, label: String, n := 40):
	check(not g.journal.knows(who),"not yet: "+label)
	for i in n:
		await process_frame
		if g.journal.knows(who): break
	check(g.journal.knows(who),"met: "+label)
func run():
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Journal.SAVE))
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	g = current_scene
	g.title.play.emit()
	for key in ["crowd","clingy","eventful","errands","polite","fate","cook","brood"]: g.set(key,0)
	g.journal.rounds = 3
	g.fitting.apply()
	g.chosen_map = 0
	g.begin()
	g._warned_of = true
	b = g.bestiary
	p = g.player
	e = g.happenings
	var W = b.Who
	for one in [p,g.hunt,g.thief,g.hugger,g.courtier,e,g.toad,g.sleepers,g.shriekers]: one.set_physics_process(false)
	check(b.LIST.size()==14 and W.size()==14,"fourteen of them")
	# The page before anybody is met.
	g.fitting.toggle_book()
	var names := []
	for i in 4:
		g.fitting.next_page()
		names.append(g.fitting.folk.visible)
	check(names==[false,false,true,false] and g.fitting.awards.visible,"the fourth page, then around")
	for i in 3: g.fitting.next_page()
	check(g.fitting.folk_lines[0].text=="???" and g.fitting.folk_note.text.contains("0"),"an empty page")
	g.fitting.toggle_book()
	# Far or behind the back is no meeting.
	look(Vector3(0,0,-2.),0.)
	g.hunt.hide()
	await ticks(40)
	check(g.journal.met&~(1<<W.TOAD)==0,"an empty forest teaches nothing")
	g.hunt.show()
	g.hunt.spot = Vector2(0,-9.)
	g.hunt.snap = true
	look(Vector3(0,0,-8.9),5.)
	p.rotation.y = PI
	await ticks(40)
	check(not g.journal.knows(W.LISTENER),"behind the back")
	p.rotation.y = 0.
	# Fog hides him, and what is hidden is not met.
	g.hunt.spot = Vector2(0,-15.)
	g.hunt.snap = true
	look(Vector3(0,0,-4.9),0.)
	g.omen = 1
	await ticks(40)
	check(g._env.fog_depth_end<18. and not g.journal.knows(W.LISTENER),"lost in the fog, %.1f" % g._env.fog_depth_end)
	g.omen = 0
	# Caught from behind: his face fills the view, his chest is out of it.
	g.hunt.spot = Vector2(0,-9.)
	g.hunt.snap = true
	look(Vector3(0,0,-8.9),1.)
	p.rotation.y = PI
	p.bound = 4.
	await ticks(30)
	check(g.journal.knows(W.LISTENER),"caught from behind")
	p.bound = 0.
	await ticks(5)
	g.journal.met = 0
	b.begin()
	p.rotation.y = 0.
	look(Vector3(0,0,-8.9),5.)
	g.hud.flash("Важное",.6)
	g.hunt.mode = g.hunt.Mode.FOLLOW
	await meets(W.LISTENER,"the listener")
	# The card slides in at once, the advice helps in the chase itself.
	await ticks(50)
	check(b.told==W.LISTENER and g.hud.entry.visible and g.hud.entry_name.text=="Слухач" and absf(g.hud.entry.position.x-g.hud.ENTRY.x)<2.,"the card is there in a chase")
	check(g.hud.entry_top.text=="Новая запись   ·   1 из 14" and g.hud.notice.text=="Важное","with its number: "+g.hud.entry_top.text)
	# Between the teeth nobody reads, it comes again.
	b.left = b.SHOWN-.5
	p.bound = 8.
	await ticks(40)
	check(b.told<0 and not g.hud.entry.visible and W.LISTENER in b.news,"gone between the teeth")
	p.bound = 0.
	await ticks(40)
	check(b.told==W.LISTENER and g.hud.entry.visible,"and back again")
	b.left = .05
	await ticks(40)
	check(b.told<0 and not g.hud.entry.visible and b.news.is_empty(),"and away for good")
	g.hunt.mode = g.hunt.Mode.ROAM
	g.hunt.mode = g.hunt.Mode.WAIT
	g.hunt.hide()
	look(Vector3(g.toad.spot.x,0,g.toad.spot.y),2.5)
	if not g.journal.knows(W.TOAD): await meets(W.TOAD,"the toad")
	# Disguises.
	var here := Vector2(0,-9.)
	look(Vector3(0,0,-9.),3.)
	g.hugger.home = 0
	g.hugger.spot = here
	g.hugger.mode = g.hugger.Mode.STALK
	await ticks(40)
	check(not g.journal.knows(W.STUMP),"a stump is a stump")
	g.hugger.mode = g.hugger.Mode.SULK
	p.rotation.y = PI
	await ticks(40)
	check(not g.journal.knows(W.STUMP),"blushing behind the back")
	p.rotation.y = 0.
	await meets(W.STUMP,"the stump")
	g.hugger.finish()
	g.hugger.home = -1
	e._begin(e.Kind.DOUBLE,here,Vector2.ZERO)
	await ticks(40)
	check(not g.journal.knows(W.DOUBLE),"a friend is a friend")
	e._turn(e.Mood.PANIC)
	await meets(W.DOUBLE,"the double")
	e._stop()
	e._begin(e.Kind.BOOTS,here,Vector2.ZERO)
	await ticks(40)
	check(not g.journal.knows(W.HEDGEHOG),"boots are only boots")
	e._turn(e.Mood.BOW)
	await meets(W.HEDGEHOG,"the hedgehog")
	e._stop()
	# The open ones.
	e._begin(e.Kind.CHEST,here,Vector2(1,0))
	await meets(W.CHEST,"the chest")
	e._stop()
	e._begin(e.Kind.BROOM,here,here+Vector2(3,0))
	await meets(W.BROOM,"the broom")
	e._stop()
	g.courtier.spot = here
	g.courtier.mode = g.courtier.Mode.COME
	await ticks(40)
	check(not g.journal.knows(W.BOWSCRAPE),"only a cough")
	g.courtier.mode = g.courtier.Mode.ASK
	await meets(W.BOWSCRAPE,"bowscrape")
	g.courtier.finish()
	g.courtier.mode = g.courtier.Mode.AWAY
	g.thief.spot = here
	g.thief.snap = true
	g.thief.mode = g.thief.Mode.SNEAK
	await meets(W.THIEF,"the thief")
	g.thief.mode = g.thief.Mode.HIDE
	g.shriekers.plant(1)
	look(g.shriekers.caps[0].global_position,2.2)
	await meets(W.SHRIEKER,"a shrieker")
	g.chosen_map = 1
	b.news.assign([W.THIEF])
	g.begin()
	check(W.THIEF in b.news,"never shown, so it comes the next night")
	b.news.clear()
	g.hunt.hide()
	look(g.woods.mire.homes[0],5.)
	await meets(W.WISP,"a marsh light",120)
	g.chosen_map = 2
	g.begin()
	g.hunt.hide()
	look(Woods.from_point(g.sleepers.homes[0][0]),6.)
	p.lit = false
	await ticks(40)
	check(not g.journal.knows(W.HOUSE),"a house asleep is a house")
	g.sleepers.mood[0] = .9
	await meets(W.HOUSE,"a house")
	# The other two hunters, each on its own night.
	g.chosen_map = 0
	for n in [1,2]:
		g.brood = n
		g.begin()
		g._warned_of = true
		g.hunt.show()
		g.hunt.spot = Vector2(0,-9.)
		g.hunt.snap = true
		look(Vector3(0,0,-8.9),5.)
		await meets([W.GAZER,W.SNUFFER][n-1],"hunter %d" % n)
	# Everybody is on the page and on the disk.
	check(Journal.new().met==(1<<14)-1,"kept on the disk")
	g.fitting.toggle_book()
	for i in 3: g.fitting.next_page()
	check(g.fitting.folk_note.text.contains("14 из 14"),"all of them")
	for i in 14:
		for k in 2:
			var line: Label = g.fitting.folk_lines[2*i+k]
			var wide: float = line.get_theme_font("font").get_string_size(line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,line.get_theme_font_size("font_size")).x
			check(line.text!="???" and wide<=385.,"%s fits, %d" % [line.text,wide])
	g.fitting.toggle_book()
	g.pad.using = true
	g.fitting.toggle_book()
	for i in 3: g.fitting.next_page()
	check(g.fitting.folk_lines[11].text.contains("(Y)"),"the pad has its own buttons: "+g.fitting.folk_lines[11].text)
	g.pad.use(false)
	check(g.fitting.folk_lines[11].text.contains(" F"),"back to the keyboard at once")
	# Every entry also fits in English and with the names of the pad buttons.
	var f: Font = g.fitting.folk_lines[1].get_theme_font("font")
	for lang in ["ru","en"]:
		TranslationServer.set_locale(lang)
		for it in b.LIST:
			for words in [tr(it.advice),g.pad.say(tr(it.advice))]:
				var far := f.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x
				check(far<=385.,"%s: %s, %d" % [lang,words,far])
	check(tr("Слухач")=="Listener","the listener has his own name")
	TranslationServer.set_locale("ru")
	g.fitting.toggle_book()
	if not failed: print("PASS BESTIARY")
	g.exit_walk(1 if failed else 0)
