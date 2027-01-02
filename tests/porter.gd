extends SceneTree
## Carrying and throwing a friend who is a mushroom, seen by the host. The
## friend is a puppet here, tests/pair.gd with the key lug plays both sides.
const Woods := preload("res://world/woods.gd")
var g
var p
var f
var c
var h
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func ticks(n: int):
	for i in n:
		p.walk(Vector2.ZERO,false,1./60.)
		await physics_frame
func meet():
	g._restart()
	f.present = true
	f.initialized = true
	f.falls = 0
	f.bound = 0.
	f.flying = false
	h.spot = Vector2(0,-55)
	h.mode = h.Mode.WAIT
	p.reset_at(Woods.pos(-1.3,-9.)+Vector3.UP*.05)
	f.position = Woods.pos(-1.3,-10.8)
	p.magic.apply(0,0.)
	f.magic.apply(3,7.)
	await ticks(10)
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	h = g.hunt
	c = g.porter
	f = g.pair.friends[0]
	p.set_physics_process(false)
	h.set_physics_process(false)
	await ticks(3)
	await meet()
	check(c.can(p,f) and c.nearest(p)==f and not c.can(f,p),"a mushroom can be lifted, a mage cannot")
	f.magic.apply(-3,7.)
	check(not c.can(p,f),"a giant one is too heavy")
	f.magic.apply(3,7.)
	p.magic.apply(3,7.)
	check(not c.can(p,f),"a mushroom has no arms")
	p.magic.apply(0,0.)
	g.kettle.items[0].global_position = p.position+Vector3(0,.3,.5)
	g.kettle.take(p,g.kettle.items[0])
	check(not c.can(p,f),"nor has a mage with full hands")
	g.kettle.toss(p,Vector3.BACK,false)
	f.position.z = -14.
	check(not c.can(p,f),"too far")
	await meet()
	check(c.lift(p,f) and not c.lift(p,f) and c.burden(p)==f and c.carrier(f)==p,"lifted once")
	f.magic.left = .1
	await ticks(20)
	check(c.by[1]==0 and f.magic.left>1. and absf(f.lug.distance_to(p.position)-c.CROWN)<.1,"held on the hat, the spell waits")
	check(f.visual.global_position.distance_to(f.lug)<.2,"and seen there")
	check(c.lob(p,false) and c.by[1]==-1,"put down")
	await ticks(3)
	check(f.lug==Vector3.INF and g.deeds.lobs==0,"quietly")
	# The throw calls the listener to the place where it lands.
	await meet()
	c.lift(p,f)
	await ticks(5)
	h.spot = Vector2(f.position.x,f.position.z-16.)
	check(c.lob(p,true) and c.by[1]==10,"thrown")
	f.flying = true
	await ticks(10)
	check(h.mode==h.Mode.WAIT and g.deeds.lobs==1,"in the air nobody hears")
	f.position = Woods.pos(-1.3,-17.)
	f.flying = false
	await ticks(3)
	check(c.by[1]==-1 and h.mode==h.Mode.FOLLOW and h.target.distance_to(Vector2(-1.3,-17.))<1.,"the landing calls the listener there")
	# A hit.
	await meet()
	c.lift(p,f)
	c.lob(p,true)
	f.flying = true
	h.spot = Vector2(-1.3,-12.)
	h.show()
	f.position = Woods.pos(-1.3,-13.2)+Vector3.UP
	await ticks(2)
	check(h.stunned>1.5 and h.spot.y> -10. and c.by[1]==-1,"bowled over")
	# At arm's length, and with somebody in the claws.
	await meet()
	var victim = g.pair.friends[1]
	victim.present = true
	victim.position = Woods.pos(-1.3,-12.4)
	victim.bound = 4.
	h.mode = h.Mode.RETREAT
	h.spot = Vector2(-1.3,-10.2)
	h.show()
	f.position = Woods.pos(-1.3,-9.8)+Vector3.UP
	c.lift(p,f)
	await ticks(2)
	c.lob(p,true)
	f.flying = true
	await ticks(4)
	check(h.stunned>1.5 and victim.bound==0. and g.deeds.lobs==1,"the captive is dropped, the throw is counted")
	victim.forget()
	# Full arms take nothing, a giant has none.
	await meet()
	c.lift(p,f)
	check(c.busy(p) and c.busy(f) and not c.busy(victim),"both are busy")
	p.magic.apply(-3,5.)
	await ticks(2)
	check(c.by[1]==-1,"a mage who outgrows lets go")
	check(not c.can(p,f),"and lifts nobody")
	p.magic.apply(0,0.)
	# Letting go for a moment does not rest the arms.
	await meet()
	c.lift(p,f)
	c.worn[1] = 9.
	c.lob(p,false)
	check(not c.can(p,f) and c.weary(p),"tired arms")
	var told := PackedFloat32Array()
	c.append_to(told)
	c.worn[1] = 0.
	c.sync(told,0)
	check(c.by[1]==-1 and not c.can(p,f) and c.weary(p),"a guest knows about them")
	c.worn[1] = 2.
	check(c.can(p,f) and not c.weary(p),"rested ones")
	# Every way out.
	for way in 5:
		await meet()
		c.lift(p,f)
		await ticks(2)
		match way:
			0: p.bound = 2.
			1: f.bound = 2.
			2: f.magic.apply(0,0.)
			3: f.forget()
			4: c.worn[1] = 11.
		await ticks(2)
		check(c.by[1]==-1,"let go, way %d" % way)
		p.bound = 0.
	# The own mage is the mushroom.
	await meet()
	f.magic.apply(0,0.)
	p.magic.apply(3,7.)
	# A long open stretch towards the camp.
	f.yaw = PI
	f.visual.rotation.y = PI
	check(c.lift(f,p),"the friend lifts")
	await ticks(40)
	check(p.lugged and p.position.distance_to(c._place(f))<.3 and p.position.y-Woods.ground(p.position.x,p.position.z)>.3,"carried in the arms")
	check(g.hud.grip_hint.text.contains("Спрыгнуть"),"with a hint")
	var from: Vector3 = p.position
	c.lob(f,true)
	await ticks(25)
	check(not p.lugged and p.position.z>from.z+2. and not p.is_on_floor(),"flies ahead")
	await ticks(90)
	check(p.is_on_floor() and c.by[0]==-1 and from.distance_to(p.position)>4.,"and lands %.1f m away" % from.distance_to(p.position))
	# The blast of a crooked push is stronger than any arms.
	await meet()
	f.magic.apply(0,0.)
	p.magic.apply(3,7.)
	c.lift(f,p)
	await ticks(20)
	p.launch(Vector3.BACK)
	await ticks(2)
	check(not p.lugged and p.velocity.z>5.,"blown off the hat")
	await ticks(80)
	await meet()
	f.magic.apply(0,0.)
	p.magic.apply(3,7.)
	c.lift(f,p)
	await ticks(5)
	p.request_jump()
	await ticks(3)
	check(c.by[0]==-1 and not p.lugged,"Space jumps off")
	c.lift(f,p)
	await ticks(3)
	g._restart()
	check(not p.lugged and c.by==[-1,-1,-1,-1,-1,-1],"a new night, free hands")
	if not failed: print("PASS PORTER")
	g.exit_walk(1 if failed else 0)
