extends SceneTree
## Every secret pact can be kept, the easy ways around it do not count, and
## kept pacts open two trinkets.
const Woods := preload("res://world/woods.gd")
var g
var p
var h
var t
var s
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func ticks(n: int, axis := Vector2.ZERO, sprint := false):
	for i in n:
		p.walk(axis,sprint,1./60.)
		await physics_frame
func start(dare: int, at := Vector3(-1.3,0,-9.)):
	t.wanted = dare
	# The night before was played to the end.
	if not g.finished: t.finish(false)
	g._restart()
	h.spot = Vector2(0,-55)
	p.reset_at(Woods.pos(at.x,at.z)+Vector3.UP*.05)
	s.reset()
	await ticks(12)
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	h = g.hunt
	t = g.pact
	s = g.gestures
	p.set_physics_process(false)
	h.set_physics_process(false)
	await ticks(3)
	check(t.dare==0 and g.hud.pact.text=="","none in a forest opened directly")
	# By lot: never the same twice, no friends needed alone, none on the first night.
	t.wanted = -1
	g.journal.rounds = 0
	g._restart()
	check(t.dare==0,"the first night has lessons enough")
	g.journal.rounds = 3
	var seen := {}
	var old := 0
	# Enough draws, so that missing one by chance is out of the question.
	for i in 300:
		g._restart()
		if t.dare==0 or t.dare==old or t.dare in t.TOGETHER: check(false,"a fair pact %d" % t.dare)
		old = t.dare
		seen[old] = true
	check(seen.size()==t.LIST.size()-1-t.TOGETHER.size(),"all of them come")
	var D = t.Dare
	await start(D.BELL)
	check(g.hud.pact.text.contains("Станцуй"),"written on the screen")
	s.show_off(6)
	await ticks(140)
	check(not t.kept,"a dance elsewhere does not count")
	await start(D.BELL,Woods.BELL+Vector3(0,0,2.5))
	s.show_off(6)
	await ticks(120)
	check(t.kept and g.journal.pacts==0 and g.hud.pact.text.begins_with("✦"),"a dance by the bell")
	g._restart()
	check(g.journal.pacts==0,"starting over wins nothing")
	t.kept = true
	t.finish(true)
	t.finish(true)
	check(g.journal.pacts==1,"a night played to the end counts it once")
	t.kept = false
	# The line follows the language.
	g._restart()
	g.hud.options.values.language = "en"
	TranslationServer.set_locale("en")
	g._reword()
	check(not g.hud.pact.text.contains("Станцуй"),"and is translated at once")
	TranslationServer.set_locale("ru")
	g._reword()
	# A taunt from the camp is nothing.
	await start(D.TEASE,Vector3(0,0,-3.))
	h.spot = Vector2(0,-10.)
	await ticks(20)
	s.show_off(5)
	await ticks(60)
	check(t.have==0.,"no taunts from the camp")
	await start(D.TEASE)
	h.spot = Vector2(-1.3,-18.)
	await ticks(20)
	s.show_off(5)
	await ticks(200)
	p.bound = 1.
	await ticks(3)
	check(t.have==0.,"caught: once more")
	p.bound = 0.
	s.reset()
	s.show_off(5)
	await ticks(930)
	check(t.kept,"taunted and free for fifteen seconds")
	await start(D.SPELLS)
	t.cast(1,false)
	t.cast(1,false)
	t.cast(0,false)
	t.cast(2,false)
	await ticks(2)
	check(not t.kept and g.hud.pact.text.contains("2/3"),"two of three")
	t.cast(6,false)
	await ticks(2)
	check(t.kept,"three spells")
	await start(D.DARK)
	await ticks(60)
	check(t.have==0.,"with a light no dark")
	p.set_lamp(false)
	t.have = 59.5
	await ticks(40)
	check(t.kept,"a minute without a light")
	p.set_lamp(true)
	await start(D.NEAR)
	h.spot = Vector2(-1.3,-12.5)
	await ticks(500)
	check(t.kept,"eight seconds beside the listener")
	await start(D.TOADSTOOL)
	h.spot = Vector2(-1.3,-15.)
	p.magic.apply(3,9.)
	await ticks(200)
	check(t.kept,"a mushroom beside the listener")
	p.magic.apply(0,0.)
	for dare in [D.BARE,D.PLAIN]:
		await start(dare)
		g.finish_round()
		check(t.kept and g.hud.verdict.text.begins_with("Уговор выполнен"),"known at the portal")
		await start(dare)
		g.deeds.pebbles = 1
		t.cast(1,false)
		await ticks(2)
		g.finish_round()
		check(t.broken and not t.kept and g.hud.verdict.text.begins_with("Уговор не"),"and broken")
		await start(dare)
		g.finish_round(true)
		check(not t.kept,"a lost night does not count")
	await start(D.WALK)
	p.distance_walked = 349.9
	await ticks(20,Vector2.UP)
	check(t.kept,"a long walk")
	await start(D.HUSHED)
	s.of(p).tired = 20.
	await ticks(2)
	check(t.kept,"saved by the finger")
	await start(D.FINGER)
	h.spot = Vector2(-1.3,-22.)
	await ticks(20)
	p.rotation.y = PI
	s.show_off(3)
	await ticks(60)
	check(not t.kept,"the other way")
	p.rotation.y = 0.
	s.reset()
	s.show_off(3)
	await ticks(60)
	check(t.kept,"pointed at the listener")
	var f = g.pair.friends[0]
	f.present = true
	f.initialized = true
	await start(D.DUET)
	f.position = p.position+Vector3(1.5,0,0)
	s.show_off(6)
	await ticks(60)
	check(t.have==0.,"alone it is no duet")
	f.gesture = 6
	s.reset()
	s.show_off(6)
	await ticks(140)
	check(t.kept,"a duet")
	f.gesture = 0
	await start(D.PRANK)
	f.magic.apply(3,9.)
	await ticks(5)
	check(not t.kept,"somebody else did it")
	t.cast(3,true)
	await ticks(5)
	check(t.kept,"the friend is a mushroom")
	f.magic.apply(0,0.)
	# The friend leaves in the middle of a common dare.
	await start(D.DUET)
	t.wanted = -1
	p.distance_walked = 900.
	g.deeds.pebbles = 3
	t.spells = {1:true,2:true,6:true}
	f.forget()
	await ticks(3)
	check(t.dare not in t.TOGETHER and t.dare not in t.LATE and t.dare>0,"a new dare for the one who stays")
	check(not t.kept and not t.broken and t.spells.is_empty(),"nothing done before counts for it")
	t.dare = D.WALK
	await ticks(2)
	check(not t.kept and t.have<1.,"neither does the long way here")
	p.distance_walked += 400.
	await ticks(2)
	check(t.kept,"the way from now on does")
	g.finish_round()
	# Trophies.
	check(g.journal.pacts>=10 and g.journal.owns(17) and g.journal.owns(18) and g.journal.key_of(11)==17 and g.journal.key_of(5)==5,"two trinkets are won")
	var m = p.avatar
	for k in [11,12]:
		m.trinket = k
		m.dress([0,0,0,0])
		check(m.ornament.get_child_count()==1,"trinket %d" % k)
	if not failed: print("PASS PACT")
	g.exit_walk(1 if failed else 0)
