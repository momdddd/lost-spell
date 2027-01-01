extends SceneTree
## The thief: steals only unattended things, can be robbed back, never breaks a round.
const Woods := preload("res://world/woods.gd")
var g
var p
var t
var k
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func until(test: Callable, label: String, ticks := 1500):
	for i in ticks:
		if test.call():
			check(true,label)
			return
		await physics_frame
	check(false,label)
func ready_to_steal(z := 3.):
	g._restart()
	p.reset_at(Vector3(0,.05,z))
	g.hunt.set_physics_process(false)
	t.wait = 0.
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	g.night = 17
	p = g.player
	t = g.thief
	k = g.kettle
	p.set_physics_process(false)
	g.begin()
	check(t.mode==t.Mode.HIDE and t.wait>=50. and not t.visible,"quiet at the start")
	# A full heist.
	ready_to_steal()
	await until(func(): return t.mode==t.Mode.SNEAK,"sneaks out")
	check(t._nearest(t.spot)>8.,"comes from far away")
	await until(func(): return t.mode==t.Mode.CARRY,"steals")
	var item = t.prey
	var home: Vector3 = item.home
	check(item.stolen and item.kind!=0 and not item.visible,"took something from the forest")
	check(k.next_item(p).stolen or k.items[0].state==0,"still in the list for Q")
	p.position = item.position+Vector3(0,-.9,2.)
	check(not k.take(p,item) and not k.next_item(p,true)==item,"cannot be taken from its hands by E")
	p.position = Vector3(0,.05,3.)
	await until(func(): return not item.stolen,"hides it elsewhere")
	check(item.state==0 and not item.tossed and item.home.distance_to(home)>5. and item.visible,"new hiding place")
	var near := INF
	for place in t._places(): near = minf(near,place.distance_to(t.flat(item.home)))
	check(near<.01,"only checked places are used")
	await until(func(): return t.mode==t.Mode.HIDE,"goes away")
	check(t.wait>30.,"rests between thefts")
	# Running into it makes it drop the loot.
	ready_to_steal()
	await until(func(): return t.mode==t.Mode.CARRY,"steals again")
	item = t.prey
	p.position = Woods.from_point(t.spot)+Vector3(.9,0,0)
	await physics_frame
	await physics_frame
	check(t.mode==t.Mode.FLEE and item.tossed and item.state==0,"drops loot when touched")
	for i in 90: await physics_frame
	p.position = item.position+Vector3(.6,-.1,0)
	check(k.take(p,item),"loot can be picked up")
	# A pebble works from a distance.
	ready_to_steal()
	await until(func(): return t.mode==t.Mode.CARRY,"steals a third time")
	item = t.prey
	g.hunt._echo(Woods.from_point(t.spot+Vector2(1.5,0)))
	check(t.mode==t.Mode.FLEE and item.tossed,"stone makes it drop")
	# A mage beside the item scares it off.
	ready_to_steal()
	await until(func(): return t.mode==t.Mode.SNEAK,"sneaks")
	item = t.prey
	p.position = item.position+Vector3(0,-.2,1.)
	await until(func(): return t.mode==t.Mode.FLEE,"scared by a guard")
	check(item.state==0 and not item.tossed,"guarded item stays")
	# Roots: hands are robbed only while the mage is held.
	g._restart()
	g.hunt.set_physics_process(false)
	for other in [k.items[0],k.items[2]]:
		other.state = other.State.IN_POT
		other.hide()
	p.reset_at(k.items[1].home+Vector3(0,-.2,.9))
	check(k.take(p,k.items[1]),"mage holds crystal")
	t.wait = 0.
	for i in 20: await physics_frame
	check(t.mode==t.Mode.HIDE,"free mage is not robbed")
	p.bound = 400.
	t.wait = 0.
	await until(func(): return t.mode==t.Mode.CARRY,"robs a rooted mage")
	check(p.carried==null and k.owned(p)==null,"hands are empty")
	p.bound = 0.
	g._restart()
	check(t.mode==t.Mode.HIDE and k.items[1].state==0 and not k.items[1].stolen,"replay returns everything")
	# Many heists in a row never lose an ingredient.
	g.hunt.set_physics_process(false)
	p.reset_at(Vector3(0,.05,3.))
	Engine.time_scale = 1.
	var sane := true
	var heists := 0
	for n in 12:
		t.wait = 0.
		for i in 1200:
			await physics_frame
			if t.mode==t.Mode.FLEE: break
		if t.seen_mode!=t.Mode.HIDE: heists += 1
		for it in k.items:
			if it.stolen and t.prey!=it: sane = false
			if it.state==0 and not it.visible: sane = false
		t._vanish()
	var a: Vector3 = k.items[1].home
	var b: Vector3 = k.items[2].home
	check(sane and heists==12 and a.distance_to(b)>4.,"twelve heists leave a playable forest")
	if not failed: print("PASS THIEF")
	g.exit_walk(1 if failed else 0)
