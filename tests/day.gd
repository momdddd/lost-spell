extends SceneTree
## The night of the day: the same for everybody, another one tomorrow, with a
## record of its own.
const DayNight := preload("res://world/daynight.gd")
const Woods := preload("res://world/woods.gd")
var g
var f
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func layout() -> String:
	return str([Woods.index,g.level,g.omen,g.kettle.items[1].home,g.kettle.items[2].home,g.hunt.spot,g.hunt.patrol,g.errand.kind,g.hugger.home,g.courtier.out,g.courtier.rng.state,g.shriekers.spots if "spots" in g.shriekers else 0,g.happenings.rng.seed])
func pick(place: int):
	g.open_fitting()
	while f.place!=place: f.next_place()
	f.apply()
	for i in 3: await process_frame
func run():
	# The number of the day.
	check(DayNight.of({"year":1970,"month":1,"day":2})==1 and DayNight.of({"year":2027,"month":3,"day":1})-DayNight.of({"year":2027,"month":2,"day":28})==1,"days are counted")
	var seeds := {}
	var maps := {}
	for d in 30:
		seeds[DayNight.seed_of(20820+d)] = true
		maps[DayNight.place_of(20820+d)] = true
	check(seeds.size()==30 and maps.size()==3,"thirty days, thirty nights, all maps")
	check(10*DayNight.today()+2<16000000,"the number travels exactly")
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	f = g.fitting
	for key in ["fate","crowd","clingy","eventful","errands","polite"]: g.set(key,-1)
	check(f.DAY==f.Maps.LIST.size(),"it stands behind the maps")
	g.journal.day = 0
	g.journal.day_best = -1
	# No trophies in the way of the record.
	for key in ["wins","clean","dry","grove","hamlet"]: g.journal.set(key,50)
	var old: int = g.chosen
	await pick(f.DAY)
	var day: int = DayNight.today()
	check(g.chosen_day and g.day==day and Woods.index==DayNight.place_of(day) and g.level==DayNight.LEVEL,"chosen in the fitting room")
	var first := layout()
	# A beginner and a veteran get the same.
	for rounds in [0,1,50]:
		g.journal.rounds = rounds
		g.omen = 3
		g._last_errand = 2
		seed(rounds)
		g._restart()
		if layout()!=first: check(false,"the same with %d nights behind" % rounds)
	check(layout()==first,"always the same")
	# The screen knows.
	g.open_fitting()
	check(f.place==f.DAY and f.place_button.text=="Ночь дня" and f.level_button.disabled and f.level_hint.text.contains("Ещё не пройдена"),"told in the fitting room")
	f.apply()
	check(g.chosen==old and g.day==day,"back without a new night")
	# Records.
	g.elapsed = g.limit-200.
	g.finish_round()
	check(g.journal.day==day and absi(g.journal.day_best-200)<=1 and g.journal.writable,"first record")
	g._restart()
	g.elapsed = g.limit-90.
	g.finish_round()
	check(absi(g.journal.day_best-200)<=1,"a slower one is no record")
	g.journal.fresh.clear()
	g._restart()
	g.elapsed = g.limit-240.
	g.finish_round()
	check(absi(g.journal.day_best-240)<=1 and g.hud.award.text.contains("новый рекорд"),"a faster one is")
	g._restart()
	g.finish_round(true)
	check(absi(g.journal.day_best-240)<=1 and g.hud.award.text.contains("рекорд"),"a lost one changes nothing")
	var again = load("res://world/journal.gd").new()
	check(again.day==day and again.day_best==g.journal.day_best,"kept on the disk")
	check(not again.mark(day-1,500) and again.day==day,"a clock that is behind wipes nothing")
	check(again.day_time(day+1)=="" and again.mark(day+1,10) and again.day_best==10,"tomorrow starts anew")
	again.day = day+500
	check(again.mark(day,30) and again.day==day,"a record from the far future goes")
	# A trophy on the board leaves the record in the line above.
	g._restart()
	g.journal.fresh.append(1)
	g.elapsed = g.limit-100.
	g.finish_round()
	check(g.hud.award.text.contains("награда") and g._stamp.contains("Рекорд дня 4:00"),"a trophy and the record: "+g._stamp)
	# The choice survives the menu, midnight does not confuse the screen.
	check(g.Maps.saved_day() and g.Maps.saved()==0,"kept for the next start")
	g._restart()
	g.day = day-1
	g.journal.day_best = -1
	g.open_fitting()
	check(f.level_hint.text.contains(tr(g.Maps.LIST[DayNight.place_of(day-1)].name)),"the screen tells about the night that goes on")
	f.apply()
	g.day = day
	# And back to ordinary nights.
	await pick(0)
	check(not g.chosen_day and g.day==0 and Woods.index==0 and g.level==old,"an ordinary night again")
	check(not g.Maps.saved_day(),"and after the next start")
	g._restart()
	g.journal.fresh.clear()
	g.finish_round()
	check(not g.hud.award.text.contains("дня"),"without a word about the day")
	# A guest reads map and day from one number.
	g._restart()
	g.day = day
	check(int(PackedFloat32Array([2+10*g.day])[0])/10==day and int(PackedFloat32Array([2+10*g.day])[0])%10==2,"one number for both")
	g.day = 0
	if not failed: print("PASS DAY")
	g.exit_walk(1 if failed else 0)
