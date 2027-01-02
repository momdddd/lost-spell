extends SceneTree
## Slippery jacks trip whoever runs, mage and hunter alike, a walk is safe.
## And the ways a hunter treats a mage: teeth, a shake and a throw.
const Woods := preload("res://world/woods.gd")
const Hunt := preload("res://threat/hunt.gd")
var g
var p
var h
var s
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func step(n: int, axis := Vector2.ZERO, sprint := false):
	for i in n:
		p.walk(axis,sprint,1./60.)
		await physics_frame
## Two metres before a patch, looking along the trail over it.
func line_up(i: int) -> bool:
	for a in 16:
		var d := Vector2.from_angle(a*TAU/16.)
		var from: Vector2 = s.spots[i]-d*2.6
		if not h.free_path(Woods.from_point(from),Woods.from_point(s.spots[i]+d*3.)): continue
		p.reset_at(Woods.from_point(from)+Vector3.UP*.05)
		p.rotation.y = atan2(-d.x,-d.y)
		p.velocity = Vector3.ZERO
		return true
	return false
func run():
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	g = current_scene
	g.title.play.emit()
	for key in ["crowd","clingy","eventful","errands","polite","fate","cook","brood"]: g.set(key,0)
	g.journal.rounds = 5
	g.fitting.apply()
	p = g.player
	h = g.hunt
	s = g.slicks
	p.set_physics_process(false)
	# Free spots on the trail of every map, the same from the same number.
	for map in 3:
		g.chosen_map = map
		var worst := 99
		for n in 12:
			g.begin()
			worst = mini(worst,s.spots.size())
			var old: Array = s.spots.duplicate()
			s.plant(s.seed)
			if old!=s.spots: failed = true
			for spot in s.spots:
				if Woods.trail_distance(spot)>1. and map!=2 or Woods.wet(spot) or h.routes.path(Woods.TRACK[4],spot).is_empty(): failed = true
		check(worst>=7 and not failed,"map %d has %d patches or more" % [map,worst])
	g.chosen_map = 0
	g.begin()
	h.set_physics_process(false)
	h.spot = Vector2(40,-60)
	g.thief.set_physics_process(false)
	# A walk, then a run.
	check(line_up(0),"a way over it")
	await step(110,Vector2.UP)
	check(p.slip==0. and s.under(s.spots[0])==0 and g.deeds.slips==0,"a walk is safe")
	line_up(0)
	g.kettle.toss(p,Vector3.BACK,false)
	var item = g.kettle.items[0]
	g.kettle.take(p,item) if g.kettle.has_method("take") else null
	var held: bool = p.carried!=null
	var fell := 0
	var turned := 0.
	var before := 0.
	var down := false
	var boots := false
	var lowest := 9.
	for i in 150:
		await step(1,Vector2.UP,p.slip==0. and fell==0)
		await process_frame
		if p.slip>0.: fell += 1
		var head: float = p.neck.transform.basis.get_euler().x
		turned += absf(wrapf(head-before,-PI,PI))
		before = head
		down = down or p.neck.transform.basis.y.y<-.9
		boots = boots or (p.avatar.visible and not p.third)
		lowest = minf(lowest,(p.neck.transform*p.view.position).y)
	check(fell>95 and fell<125 and g.deeds.slips==1,"a run ends on the back for %d ticks" % fell)
	check(lowest<.45 and lowest>.1 and down and turned>5.,"a whole somersault in front of the eyes, %.2f m, %.1f rad" % [lowest,turned])
	check(boots and not p.avatar.visible and p.focus.visible and p.neck.transform.is_equal_approx(Transform3D.IDENTITY),"own boots in the air, the staff back afterwards")
	check(p.slip==0. and p.eye_level>.8 and absf(p.view.rotation.z)<.1 and p.avatar.slip==0.,"and up again")
	check(not held or p.carried==null,"hands are empty")
	check(s.under(s.spots[0])<0 and s.patches[0].scale.y<.5,"a flat patch is spent")
	p.rotation.y += PI
	var at: Vector3 = p.position
	await step(30,Vector2.UP)
	check(at.distance_to(p.position)>.5,"legs work")
	# Nothing keeps it lying: a menu, a claw, a new night.
	p.slide()
	p.accepts_input = false
	for i in 120: await process_frame
	check(p.slip==0. and absf(p.view.rotation.z)<.05,"it gets up behind a menu")
	p.accepts_input = true
	p.slide()
	p.bound = 8.
	for i in 3: await process_frame
	check(p.slip==0.,"caught, not lying")
	p.bound = 0.
	p.slide()
	p.reset_at(Woods.SPAWN)
	check(p.slip==0.,"a new night starts on the feet")
	# The hunter in a chase.
	for kind in 3:
		g.brood = kind
		g.begin()
		p.reset_at(Woods.SPAWN)
		h.set_physics_process(false)
		h.reset()
		var k := 1
		h.spot = s.spots[k]
		h.mode = h.Mode.ROAM
		h.way = PackedVector2Array([s.spots[k]+Vector2(.3,0)])
		h._physics_process(1./60.)
		check(h.tumbled==0.,"hunter %d walks over it" % kind)
		h.mode = h.Mode.FOLLOW
		h.memory = 9.
		h.rush = 1.
		h.windup = 0.
		h.spot = s.spots[k]
		h.way = PackedVector2Array([s.spots[k]+Vector2(3,0)])
		h._physics_process(1./60.)
		check(h.tumbled>0.,"but not in a chase")
		await process_frame
		await process_frame
		check(s.rest[k]>0. and h.shade.floored,"seen by all")
		p.reset_at(Woods.from_point(h.spot)+Vector3(.4,.05,0))
		for i in 60:
			h._physics_process(1./60.)
			await process_frame
		check(h.shade.flop>.9 and h.shade.rotation.x>1.2 and p.bound==0. and not h.hear(p.position,30.),"flat, harmless and deaf")
		p.reset_at(Woods.SPAWN)
		for i in 180:
			h._physics_process(1./60.)
			await process_frame
		check(h.tumbled==0. and h.shade.flop==0. and absf(h.shade.rotation.x)<.01 and h.mode in [h.Mode.SEARCH,h.Mode.ROAM],"up again")
	# Nothing of the body stays upside down.
	p.sway_enabled = false
	p.slide()
	for i in 40: await process_frame
	check(p.neck.transform.basis.is_equal_approx(Basis.IDENTITY) and p.slip>0.,"no spinning with the sway off")
	p.sway_enabled = true
	p.reset_at(Woods.SPAWN)
	# The gazer has hands, the others have teeth.
	h.set_physics_process(true)
	var seen := {}
	for n in 5:
		if n in [0,2,3]:
			g.brood = [1,1,0,2][n]
			g.begin()
			h.set_physics_process(true)
		h.reset()
		h.catches = n
		p.falls = 0
		p.bound = 0.
		p.reset_at(Woods.pos(-.5,-12.)+Vector3.UP*.05)
		await step(8)
		h.spot = Vector2(-.5,-12.4)
		h.snap = true
		h.mode = h.Mode.FOLLOW
		h.memory = 5.
		h.rush = 0.
		h._trap(p)
		check(p.bound>0.,"caught")
		var way: int = h.style
		seen[way] = true
		var start: Vector3 = p.position
		var flew := 0.
		var over := 0.
		var ticks := 0
		var whip := 0.
		var dark := 0
		var far := 0.
		var close := 9.
		if n==4: p.falls = 1
		for i in 640:
			ticks += 1
			await step(1)
			await process_frame
			flew = maxf(flew,Vector2(p.position.x-start.x,p.position.z-start.z).length())
			over = maxf(over,absf(p.view.rotation.z))
			if p.mauled:
				whip = maxf(whip,absf(h.shade.maw.get_meta("whip",0.)))
				if h._hold()-p.bound>1.: close = minf(close,(p.view.global_position-h.shade.maw.global_position).length())
			if h.out_cold(p):
				if g.hud.veil.visible and h.shut>.98: dark += 1
				far = h.shade.position.distance_to(p.position)
			if p.bound==0. and p.is_on_floor() and p.slip==0. and i>20: break
		print("style ",way," flew ",flew," over ",over," ticks ",ticks)
		if way==Hunt.Style.SHAKE: check(over>2.4,"upside down")
		elif way==Hunt.Style.FLING: check(flew>2.5 and ticks<300,"over the bushes")
		else:
			check(way==Hunt.Style.MAUL and whip>.9 and close<2.2,"shaken in the teeth, %.2f, face at %.1f m" % [whip,close])
			check(dark>190 and dark<310 and ticks>480 and ticks<560,"dark for %.1f s of %.1f" % [dark/60.,ticks/60.])
			check(far>7.,"it has run %.1f m away" % far)
		for i in 90: await process_frame
		check(not p.avatar.flipped and not p.avatar.dangle and absf(p.view.rotation.z)<.1 and p.is_on_floor() and p.avatar.jaws==null and not g.hud.veil.visible and g.hud.hud.modulate.a==1.,"on both feet")
	check(seen.size()==3,"all three")
	# Torn out with Space: no dark, no second life lost.
	var again := func():
		h.set_physics_process(false)
		h.reset()
		p.falls = 0
		p.bound = 0.
		p.reset_at(Woods.pos(-.5,-12.)+Vector3.UP*.05)
		h.spot = Vector2(-.5,-12.4)
		h.snap = true
		h.mode = h.Mode.FOLLOW
		h.memory = 5.
		h.rush = 0.
	again.call()
	await step(4)
	h._trap(p)
	h.set_physics_process(true)
	check(h.wriggle(p) and h.wriggle(p) and h.wriggle(p) and not h.wriggle(p),"a burst counts, a machine does not")
	var taps := 3
	for i in 170:
		if i%8==0 and h.wriggle(p): taps += 1
		await step(1)
		await process_frame
		if p.bound==0.: break
	check(p.bound==0. and taps==h.TAPS and h.shut==0. and p.falls==1,"%d taps tear free" % taps)
	# A life given back in the teeth counts.
	again.call()
	p.falls = 2
	await step(4)
	h._trap(p)
	h.set_physics_process(true)
	p.falls = 1
	for i in 230:
		await step(1)
		if p.bound<4.9: break
	check(p.falls==2 and not p.ghost and h.out_cold(p),"out cold, but alive")
	# The third bite: a last chance, then a ghost.
	again.call()
	p.falls = 2
	await step(4)
	h._trap(p)
	h.set_physics_process(true)
	check(p.falls==2 and not p.ghost and p.bound>0.,"the last life hangs by a thread")
	h.freeze()
	await step(2)
	check(p.bound==0. and not p.ghost and not h.doomed[0],"ice saves it")
	again.call()
	p.falls = 2
	await step(4)
	h._trap(p)
	h.set_physics_process(true)
	for i in 230:
		await step(1)
		await process_frame
		if p.ghost: break
	check(p.ghost and p.bound==0. and not g.hud.veil.visible,"nobody helped")
	if not failed: print("PASS SLICKS")
	g.exit_walk(1 if failed else 0)
