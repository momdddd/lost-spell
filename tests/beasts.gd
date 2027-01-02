extends SceneTree
## Three hunters, three senses: ears, eye and nose. Each is blind to what the
## others notice, has its own name on the screen and a beam that tells the truth.
const Woods := preload("res://world/woods.gd")
const Hunt := preload("res://threat/hunt.gd")
const Journal := preload("res://world/journal.gd")
var g
var p
var h
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func step(n: int):
	for i in n: await physics_frame
## The hunter stands at (0,-13.5) and looks along +Z, the mage stands before it.
func face(gap: float, side := 0.):
	h.mode = h.Mode.SEARCH
	h.memory = 9.
	h.way.clear()
	h.spot = Vector2(0,-13.5)
	h.yaw = 0.
	h.gaze = 0.
	h.sees.fill(0.)
	h.idle.fill(0.)
	p.reset_at(Woods.pos(side,-13.5+gap)+Vector3.UP*.05)
	p.velocity = Vector3.ZERO
	for i in 20:
		p.walk(Vector2.ZERO,false,1./60.)
		await physics_frame
func look(n := 40) -> bool:
	for i in n: h._look(0,1./60.)
	return h.mode==h.Mode.FOLLOW
func run():
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Journal.SAVE))
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	g = current_scene
	g.title.play.emit()
	for key in ["crowd","clingy","eventful","errands","polite","fate","cook"]: g.set(key,0)
	p = g.player
	h = g.hunt
	var met := []
	g.chosen_map = 0
	for n in 3:
		g.journal.rounds = n
		g.begin()
		met.append(h.beast)
	check(met==[0,1,2],"the first three nights introduce them: "+str(met))
	g.journal.rounds = 9
	for i in 2: await process_frame
	var seen := {}
	var twice := false
	for n in 30:
		var old: int = h.beast
		g.begin()
		for i in 2: await process_frame
		twice = twice or h.beast==old
		seen[h.beast] = true
	check(seen.size()==3 and not twice,"later they take turns")
	p.set_physics_process(false)
	h.set_physics_process(false)
	h.set_process(false)
	# Ears.
	g.brood = 0
	g.begin()
	await face(4.)
	h.steps[0] = 1.2
	p.velocity = Vector3(4.,0,0)
	h._listen(0,.1)
	check(h.mode==h.Mode.FOLLOW and tr("Слухач рядом")=="Слухач рядом","ears hear a run")
	# Eye.
	g.brood = 1
	g.begin()
	check(h.shade is Hunt.Gazer and h.shade.visible and not h.bodies[0].visible,"the gazer came")
	check(tr("Посмотри на Слухача")=="Посмотри на Глазача" and tr("Слухач")=="Слухач","and brought its name")
	await face(4.)
	p.set_lamp(false)
	h.steps[0] = 1.2
	p.velocity = Vector3(4.,0,0)
	h._listen(0,.1)
	check(h.mode!=h.Mode.FOLLOW,"it does not hear a run")
	await step(2)
	await face(6.)
	p.set_lamp(false)
	check(not look(),"nor sees a dark mage at six metres")
	await face(3.)
	p.set_lamp(false)
	check(look(),"but one at its feet")
	await face(6.)
	await step(2)
	check(look(),"a light is seen")
	await face(6.,5.)
	check(not look(),"not beside the beam")
	await face(2.)
	h.gaze = PI
	check(not look(),"nor behind it")
	await face(6.)
	p.magic.apply(3,8.)
	check(not look(),"a mushroom is a mushroom")
	p.magic.apply(p.magic.INVISIBLE,8.)
	check(not look(),"an invisible light is no light")
	p.magic.apply(0,0.)
	# The beam on the screen is the beam of the rule.
	h.mode = h.Mode.ROAM
	h.set_process(true)
	g.elapsed = 2.
	for i in 60:
		g.elapsed = 2.
		await process_frame
	check(absf(h.shade.beam.rotation.y-h.gaze)<.01 and is_equal_approx(deg_to_rad(h.shade.ray.spot_angle),h.Gazer.WIDE) and absf(h.gaze)>.5,"the beam tells the truth, %.2f" % h.gaze)
	# Nose.
	g.brood = 2
	g.begin()
	check(h.shade is Hunt.Snuffer and tr("Слухач и так уходит")=="Нюхач и так уходит","the snuffer came")
	await face(5.)
	h.steps[0] = 1.2
	p.velocity = Vector3(4.,0,0)
	for i in 120: h._listen(0,1./60.)
	check(h.mode!=h.Mode.FOLLOW,"a run makes no smell")
	p.velocity = Vector3.ZERO
	for i in 160: h._listen(0,1./60.)
	check(h.mode!=h.Mode.FOLLOW,"three quiet seconds are free")
	for i in 170: h._listen(0,1./60.)
	check(h.mode==h.Mode.FOLLOW,"five are not")
	# It follows a trail at a pace a walking mage can keep away from.
	g.begin()
	p.velocity = Vector3(0,0,-2.5)
	for k in 14:
		h.clock += .4
		p.position = Woods.pos(-.1*k,-14.-k)
		h._smell(0,.4)
	h.mode = h.Mode.ROAM
	h.way.clear()
	h.spot = Vector2(0,-14.)
	h.whiff = 0.
	h._track(.02)
	check(h.scent>0. and not h.way.is_empty() and h.way[-1].y< -16.,"it takes the trail to %.1f" % h.way[-1].y)
	h.set_physics_process(true)
	var start: Vector2 = h.spot
	await step(60)
	var pace: float = start.distance_to(h.spot)
	check(pace>1. and pace<p.SPEED,"walks after it, %.2f m a second" % pace)
	# Nobody left to follow: the trail dries all the same.
	for n in 12: h.crumbs[1].append(Vector3(.5*n,-16,h.clock))
	h._physics_process(1./60.)
	check(h.crumbs[1].is_empty(),"a mage who left takes the trail along")
	# A prowl has stops, and a pebble works on everybody.
	p.position = Vector3(0,.1,6.)
	for line in h.crumbs: line.clear()
	h._patrol()
	var still := 0
	var moved := 0
	for i in 1500:
		var at: Vector2 = h.spot
		await physics_frame
		if h.mode!=h.Mode.ROAM: continue
		if at.distance_to(h.spot)<.001: still += 1
		else: moved += 1
	check(still>120 and moved>600,"it prowls: %d still, %d on the move" % [still,moved])
	for n in 3:
		g.brood = n
		g.begin()
		h._patrol()
		h.hear(Woods.from_point(h.spot+Vector2(2,0)),24.,true)
		check(h.mode==h.Mode.FOLLOW,"a pebble lures hunter %d" % n)
	# Another evening: the words start with the listener, the diary remembers.
	g.brood = 1
	g.begin()
	for i in 3: await process_frame
	check(Journal.new().hunter==2,"kept on the disk")
	g.return_title() if g.has_method("return_title") else reload_current_scene()
	await scene_changed
	for i in 3: await process_frame
	g = current_scene
	g.brood = 0
	g.begin()
	check(tr("Посмотри на Слухача")=="Посмотри на Слухача","the name of last night is gone")
	g.brood = -1
	g.fate = 0
	g.journal.rounds = 9
	for i in 2: await process_frame
	g.journal.hunter = 2
	var again := 0
	var first := {}
	for n in 24:
		g.begin()
		first[g.hunt.beast] = true
		if g.hunt.beast==1: again += 1
	check(again==0 and first.size()==2,"not the one of yesterday")
	# The diary knows all three.
	check(g.bestiary.LIST.size()==14,"fourteen in the diary")
	if not failed: print("PASS BEASTS")
	g.exit_walk(1 if failed else 0)
