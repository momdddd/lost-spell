extends SceneTree
const Woods := preload("res://world/woods.gd")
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

func advance(count: int, axis := Vector2.ZERO, sprint := false):
	for i in count:
		p.walk(axis,sprint,1./60.)
		await physics_frame

func approach():
	h.reset()
	p.reset_at(Woods.pos(-1.3,-7.)+Vector3.UP*.04)
	await advance(15)
	h.reset()

func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	h = g.hunt
	p.set_physics_process(false)
	await advance(15)
	check(not h.hear(p.position,60.),"camp is safe")
	var good := true
	for i in range(4,16):
		var destination: Vector2 = Woods.TRACK[i]
		var path: PackedVector2Array = h.routes.path(h.spot,destination)
		if path.is_empty() or path[-1].distance_to(destination)>.8: good = false
		var prev: Vector3 = Woods.from_point(h.spot)
		for point in path:
			var next := Woods.from_point(point)
			if not h.free_path(prev,next): good = false
			prev = next
	check(good,"unobstructed paths to both trails")
	await approach()
	p.quiet = true
	await advance(83,Vector2.UP,true)
	check(h.mode==h.Mode.WAIT and p.position.z< -8.3,"quiet walking overrides sprint")
	p.quiet = false
	await advance(22,Vector2.UP,true)
	check(h.mode==h.Mode.FOLLOW,"sprint heard")
	p.quiet = true
	await advance(10)
	var last: Vector2 = h.target
	print("Before silent ",last," ",p.position," hunter ",h.spot)
	await advance(60,Vector2.RIGHT)
	print("After silent ",h.target," ",p.position," hunter ",h.spot," bound ",p.bound)
	check(h.target==last and p.bound==0.,"no tracking a silent player")
	await approach()
	p.request_jump()
	await advance(41)
	check(h.mode==h.Mode.FOLLOW,"landing heard")
	await approach()
	check(h.pebble(p,Vector3(.64,-.12,-.78)),"throw stone")
	check(not h.pebble(p,Vector3.FORWARD),"shared cooldown")
	await advance(65)
	check(h.mode==h.Mode.FOLLOW and h.focus>0. and h.flash>0.,"stone impact distracts")
	check(not h.hear(p.position,18.),"distracted listener ignores footsteps")
	await advance(211)
	check(h.mode==h.Mode.SEARCH or h.mode==h.Mode.ROAM,"search after losing the sound")
	g.begin()
	await advance(10)
	g.interact()
	check(p.carried!=null,"got throwable ingredient")
	await approach()
	g.drop(true)
	await advance(63)
	check(h.focus>0. and not g.kettle.items[0].loud,"ingredient impact once")
	await approach()
	h.hear(p.position,18.)
	await advance(164)
	check(p.bound>0. and h.catches==1 and h.mode==h.Mode.RETREAT,"caught and released from pursuit")
	var at: Vector3 = p.position
	p.request_jump()
	await advance(25,Vector2.UP,true)
	check(Vector2(p.position.x-at.x,p.position.z-at.z).length()<.12,"roots block movement")
	var t: float = p.bound
	g.toggle_pause()
	for i in 6: await process_frame
	check(t==p.bound,"pause freezes capture")
	g.toggle_pause()
	await advance(95)
	check(p.hauled and p.position.distance_to(at)>1.5 and p.position.distance_to(h.shade.position)<2.3,"it drags the mage away by %.1f m" % p.position.distance_to(at))
	check(p.position.y>Woods.ground(p.position.x,p.position.z)+.25 and h.shade.grip>.9 and p.avatar.dangle,"hanging from the claw")
	await advance(160)
	check(p.bound==0. and not p.hauled and not p.avatar.dangle and p.is_on_floor(),"solo release")
	at = p.position
	await advance(20,Vector2.UP)
	check(p.position.distance_to(at)>.5,"move after release")
	g.begin()
	check(h.catches==0 and h.mode==h.Mode.WAIT and h.recharge==0.,"replay reset")
	h.hear(Woods.BELL,60.)
	check(h.mode==h.Mode.FOLLOW,"bell carries across forest")
	# Tugging shortens it, but not the grab itself and not faster than a hand.
	await approach()
	h.hear(p.position,18.)
	while p.bound<=0.: await advance(1)
	check(not h.wriggle(p),"no escape from the first grab")
	var tugs := 0
	var frames := 0
	while p.bound>0.:
		if h.wriggle(p): tugs += 1
		check(not h.wriggle(p),"one tug at a time") if tugs==1 and frames<70 else null
		await advance(1)
		frames += 1
	check(tugs>=6 and frames<160,"%d tugs free a mage in %.1f s" % [tugs,frames/60.])
	# Ice and a push open the claws too.
	for spell in 2:
		await approach()
		h.hear(p.position,18.)
		while p.bound<=0.: await advance(1)
		if spell: h.repel(p)
		else: h.freeze()
		await advance(2)
		check(p.bound==0. and not p.hauled and h.captive()==null,"the push frees" if spell else "the ice frees")
	# A patrol that bumps into a silent mage sniffs first.
	await approach()
	h.spot = Vector2(p.position.x,p.position.z-1.)
	h._patrol()
	p.quiet = true
	await advance(20)
	check(p.bound==0. and h.sniff>0. and h.mode==h.Mode.SEARCH,"patrol sniffs before the grab")
	await advance(90)
	check(p.bound>0.,"standing still next to it ends in a grab")
	await approach()
	h.spot = Vector2(p.position.x,p.position.z-1.)
	h._patrol()
	p.quiet = true
	await advance(5)
	await advance(80,Vector2.DOWN)
	check(p.bound==0. and h.catches==0,"quiet retreat escapes the sniff")
	p.quiet = false
	await approach()
	h.spot = Vector2(-1.3,-8.)
	g.woods.solid_box(p.position+Vector3(0,1,-.50),Vector3(2.,3.,.12))
	await advance(5)
	check(p.bound==0.,"no capture through wall")
	if not failed: print("PASS HUNT")
	g.exit_walk(1 if failed else 0)
