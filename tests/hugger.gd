extends SceneTree
## The walking stump: moves only unseen, hugs, can be shaken, stared and
## scared off, never enters the camp, never catches anybody.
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
func ticks(n: int):
	for i in n: await physics_frame
func until(test: Callable, label: String, n := 900):
	for i in n:
		if test.call():
			check(true,label)
			return
		await physics_frame
	check(false,label)
## The mage stands at z -12 on the trail, the stump further along it.
func meet(facing: bool, gap := 6.):
	g._restart()
	g.hunt.spot = Vector2(0,-40)
	h.wait = 0.
	p.reset_at(Woods.pos(0.,-8.)+Vector3.UP*.05)
	p.velocity = Vector3.ZERO
	h.spot = Vector2(h.game.hunt.routes.nearest(Vector2(0.,-8.-gap)))*.5
	h.mode = h.Mode.STAND
	look(facing)
	await ticks(2)
func look(facing: bool):
	var to: Vector2 = h.spot-h.flat(p.position)
	p.rotation.y = atan2(-to.x,-to.y)+(0. if facing else PI)
func hop():
	p.request_jump()
	p.walk(Vector2.ZERO,false,1./60.)
	for i in 70:
		await physics_frame
		p.walk(Vector2.ZERO,false,1./60.)
		if i>4 and p.is_on_floor(): break
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	h = g.hugger
	p.set_physics_process(false)
	await ticks(3)
	check(h.home==-1 and not h.body.visible and h.plain.all(func(s): return s.visible),"a forest opened directly has only ordinary stumps")
	var r = g.hunt.routes
	for s: Vector2 in h.SPOTS:
		var cell := Vector2i(s/r.STEP)
		var room := true
		for i in range(-2,3): for j in range(-2,3): if r.grid.is_point_solid(cell+Vector2i(i,j)): room = false
		for list in g.kettle.PLACES: for at in list: if at.distance_to(s)<2.: room = false
		if not room or r.path(s,Vector2(0,-12)).is_empty(): check(false,"room around the stump at %s" % s)
	g.clingy = 1
	g.hunt.set_physics_process(false)
	g.hunt.hide()
	g.hunt.spot = Vector2(0,-40)
	var homes := {}
	for n in 24:
		g.night = n
		g.begin()
		homes[h.home] = true
		if h.home<1 or h.plain[h.home].visible or h.SPOTS[h.home].distance_to(g.hunt.spot)<=6.: check(false,"a fair home")
	check(homes.size()>=4,"another stump every night")
	check(h.body.visible and h.mode==h.Mode.STAND,"it starts as a stump")
	g.hunt.spot = Vector2(0,-40)
	# Watched and unwatched.
	await meet(true)
	g.hunt.spot = Vector2(0,-40)
	var at: Vector2 = h.spot
	await ticks(60)
	check(h.seen and h.spot==at,"a watched stump stands still")
	look(false)
	await ticks(60)
	check(h.mode==h.Mode.STALK and h.spot.distance_to(at)>1.5,"it walks behind the back")
	look(true)
	at = h.spot
	await ticks(30)
	check(h.seen and h.spot==at,"and stops when looked at")
	p.set_lamp(false)
	await meet(true,9.)
	p.set_lamp(false)
	at = h.spot
	await ticks(50)
	check(h.spot!=at,"without the crystal nine metres are too dark to see it")
	p.set_lamp(true)
	# A long look.
	await meet(true,5.)
	await until(func(): return h.mode==h.Mode.SULK,"a long look embarrasses it",220)
	await until(func(): return h.mode==h.Mode.STAND,"it takes root again",400)
	check(h.wait>20.,"and leaves everybody in peace")
	# The hug.
	await meet(false)
	await until(func(): return h.mode==h.Mode.HUG,"unwatched it gives a hug")
	await process_frame
	check(p.hugged and g.deeds.hugs==1,"the mage is hugged")
	p.walk(Vector2.UP,true,1./60.)
	for i in 50:
		p.walk(Vector2.UP,true,1./60.)
		await physics_frame
	check(Vector2(p.velocity.x,p.velocity.z).length()<2.1,"a hugged mage cannot run")
	check(h.position.distance_to(p.position)<1.6,"it hangs on the back")
	check(p.falls==0 and g.hunt.catches==0,"a hug is not a catch")
	g.hunt.spot = h.flat(p.position)+Vector2(0,-8.)
	g.hunt.mode = g.hunt.Mode.ROAM
	g.hunt.focus = 0.
	p.velocity = Vector3.ZERO
	await until(func(): return g.hunt.mode==g.hunt.Mode.FOLLOW,"its humming calls the listener",240)
	g.hunt.spot = Vector2(0,-40)
	for i in 3: await hop()
	check(not p.hugged and h.mode==h.Mode.SULK,"three hops shake it off")
	# Push and ice.
	await meet(false)
	g.hunt.spot = Vector2(0,-40)
	await until(func(): return p.hugged,"another hug")
	var aim := Vector3(0,0,-1)
	p.magic.bag.assign([false])
	check(g.spell_error(p,g.pair.friend,5,aim)=="","a push is allowed without aiming at the listener")
	g.perform_cast(p,g.pair.friend,5,aim)
	check(not p.hugged and h.spot.distance_to(h.flat(p.position))>1.5,"the push throws it off")
	await meet(true,5.)
	g.hunt.spot = Vector2(0,-40)
	p.magic.cooldown.fill(0.)
	p.magic.bag.assign([false])
	aim = (Woods.from_point(h.spot)+Vector3.UP*.7-p.position-Vector3.UP*1.2).normalized()
	check(g.spell_error(p,g.pair.friend,4,aim)=="","ice can be aimed at it")
	g.perform_cast(p,g.pair.friend,4,aim)
	check(h.iced>7. and g.hunt.frozen==0.,"ice takes the stump, not the listener")
	look(false)
	at = h.spot
	await ticks(90)
	check(h.spot==at,"frozen it does not walk")
	# A stone, invisibility, ghosts, roots, camp.
	await meet(true,8.)
	h.startle(Woods.from_point(h.spot))
	check(h.mode==h.Mode.SULK,"a stone scares it")
	await meet(false)
	p.magic.apply(6,6.)
	await ticks(50)
	check(h.mode==h.Mode.STAND,"an invisible mage gets no hug")
	p.magic.apply(0,0.)
	await meet(false)
	await until(func(): return p.hugged,"hug before the roots")
	p.bound = 4.
	await ticks(3)
	check(not p.hugged,"the listener tears the mage out of a hug")
	p.bound = 0.
	await meet(false)
	p.position = Woods.pos(0.,2.)+Vector3.UP*.05
	h.mode = h.Mode.STALK
	var deep := -99.
	for i in 400:
		await physics_frame
		deep = maxf(deep,h.spot.y)
	check(h.mode==h.Mode.STAND and deep<h.EDGE,"the camp is safe")
	await meet(false)
	g.hunt.show()
	g.hunt.spot = h.spot+Vector2(3.,0.)
	at = h.spot
	await ticks(40)
	check(h.spot==at,"it is afraid of the listener too")
	g.hunt.spot = Vector2(0,-40)
	# Legs keep their length while it walks.
	await until(func(): return h.mode==h.Mode.STALK,"walks again")
	var torn := 0.
	for i in 90:
		await process_frame
		for set in h.body.legs: for bone in set: torn = maxf(torn,bone.transform.basis.y.length()-1.)
	check(torn<.06,"no leg is stretched %.3f" % torn)
	# Snapshot.
	await until(func(): return p.hugged,"hug for the snapshot")
	var d := PackedFloat32Array()
	h.append_to(d)
	check(d.size()==h.WIDTH,"snapshot width")
	g.clingy = 0
	g.polite = 0
	g.begin()
	check(not p.hugged and h.home==-1,"a new night frees everybody")
	h.sync(d,0)
	check(h.home>=0 and h.mode==h.Mode.HUG and p.hugged,"snapshot brings it back")
	g.finish_round(true)
	check(not p.hugged and h.home==-1,"the end of the night too")
	if not failed: print("PASS HUGGER")
	g.exit_walk(1 if failed else 0)
