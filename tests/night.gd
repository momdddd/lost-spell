extends SceneTree
## The listener grows angrier with the clock, catches and the bell.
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
func step(n: int, axis := Vector2.ZERO):
	for i in n:
		p.walk(axis,false,1./60.)
		await physics_frame
## Metres covered by one second of chase at full run.
func chase() -> float:
	h.reset()
	h.spot = Woods.TRACK[6]
	h.way = PackedVector2Array([Woods.TRACK[6]+Vector2(0.,-40.)])
	h.mode = h.Mode.FOLLOW
	h.memory = 9.
	h.rush = 1.
	var from: Vector2 = h.spot
	await step(60)
	return from.distance_to(h.spot)
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	h = g.hunt
	p.set_physics_process(false)
	await step(6)
	check(g.rage<.01 and g.fury_stage==0 and g._env.fog_depth_end>31.5,"calm start")
	g.hunt.catches = 2
	check(g.fury_stage==0 and g.rage>.15,"catches anger it")
	g.hunt.catches = 0
	g.state = g.Phase.RETURN
	check(g.fury_stage==1,"bell wakes it")
	g.begin()
	# Steps at the same distance: silent in calm, heard in fury.
	p.reset_at(Woods.pos(0.,-8.)+Vector3.UP*.05)
	await step(6)
	h.mode = h.Mode.SEARCH
	h.memory = 9.
	h.spot = Vector2(p.position.x,p.position.z-4.2)
	h.steps[0] = 1.35
	p.velocity = Vector3(3.2,0,0)
	h._listen(0,.05)
	check(h.mode==h.Mode.SEARCH,"calm listener misses steps at 4.2 m")
	g.elapsed = g.limit*g.rules.fury
	check(g.rage>.99 and g.fury_stage==2,"full fury")
	h.steps[0] = 1.35
	h._listen(0,.05)
	check(h.mode==h.Mode.FOLLOW,"furious listener hears steps at 4.2 m")
	# Ctrl stays a safe answer at any stage.
	h.mode = h.Mode.SEARCH
	h.steps[0] = 1.35
	p.velocity = Vector3(1.55,0,0)
	h._listen(0,.05)
	check(h.mode==h.Mode.SEARCH,"quiet step is silent even in fury")
	p.reset_at(Woods.SPAWN)
	g.elapsed = 0.
	var calm: float = await chase()
	g.elapsed = g.limit*g.rules.fury
	var fast: float = await chase()
	print("Chase ",calm," m/s, in fury ",fast)
	check(fast>calm+.5 and fast<calm+1.,"chase is faster in fury")
	g.begin()
	await step(4)
	check(h.mode==h.Mode.WAIT,"waits while calm")
	g.elapsed = g.limit*g.rules.fury
	await step(4)
	check(h.mode==h.Mode.ROAM,"furious listener leaves by itself")
	p.reset_at(Woods.pos(0.,-12.)+Vector3.UP*.05)
	h.index = 0
	h._patrol()
	var best := INF
	for i in h.PATROL: best = minf(best,Woods.TRACK[i].distance_to(Vector2(p.position.x,p.position.z)))
	check(absf(h.target.distance_to(Vector2(p.position.x,p.position.z))-best)<.01,"patrol leads to the mage")
	p.reset_at(Woods.SPAWN)
	h.index = 0
	h._patrol()
	check(h.target==Woods.TRACK[h.patrol[0]],"camp is not stalked")
	# Presence: pounding heart, steps, roar and a guttering lamp.
	p.reset_at(Woods.pos(0.,-8.)+Vector3.UP*.05)
	h.spot = Vector2(0.,-15.)
	h.snap = true
	h.mode = h.Mode.SEARCH
	h.memory = 9.
	await step(50)
	check(p.unease>.2 and h.heart.playing and h.shade.scowl.visible,"close listener is felt")
	h.hear(p.position,30.)
	await step(3)
	check(h.roar.playing,"roar opens the chase")
	h.freeze()
	await step(60)
	check(p.unease==0.,"ice brings relief")
	check(g._env.fog_depth_end<31.,"fog closes in")
	g.begin()
	await step(2)
	check(g._env.fog_depth_end>31.5 and g.rage<.01 and not h.shade.scowl.visible and p.unease<.5,"replay starts calm")
	# The catch: face to face for a second, then the eyes are free again.
	g._restart()
	h.set_physics_process(false)
	p.reset_at(Woods.pos(0.,-9.)+Vector3.UP*.05)
	h.spot = Vector2(.9,-8.6)
	h.snap = true
	await step(2)
	h.mode = h.Mode.FOLLOW
	h._trap(p)
	check(p.bound>0.,"caught from behind")
	var widest := 0.
	var narrow := 90.
	for i in 45:
		await process_frame
		narrow = minf(narrow,p.view.fov)
		var to: Vector3 = (h.shade.position-p.position).normalized()
		widest = maxf(widest,-p.global_basis.z.dot(Vector3(to.x,0,to.z)))
	check(widest>.9 and narrow<58. and h.shade.lunge>0.,"face to face with the listener")
	for i in 40: await process_frame
	check(p.stare==0. and absf(p.view.fov-67.)<.1,"eyes are free again")
	h.mode = h.Mode.RETREAT
	for i in 60: await process_frame
	check(h.shade.leaving and h.shade.perk< -.4,"ears hang when it leaves")
	h.mode = h.Mode.FOLLOW
	for i in 60: await process_frame
	check(h.shade.perk>.9,"ears stand up in a chase")
	if not failed: print("PASS NIGHT")
	g.exit_walk(1 if failed else 0)
