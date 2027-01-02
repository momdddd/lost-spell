extends SceneTree
## Creatures walk, they do not slide: a planted foot keeps its place, every
## foot takes its turn, no leg leaves the ground for long or tears apart.
const Woods := preload("res://world/woods.gd")
var g
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)

## Drives a creature forward and then around a bend, measuring every foot.
func stroll(who, gait, mode: int, speed: float, feet: int, label: String):
	var root: Node3D = who.shade if who==g.hunt else who
	who.mode = mode
	who.spot = Vector2(0,-8)
	who.yaw = PI
	who.snap = true
	for i in 40: who._process(1./60.)
	var landings := [0,0,0,0]
	var count := func(foot: int,_at: Vector3): landings[foot] += 1
	gait.landed.connect(count)
	var slid := 0.
	var sunk := 0.
	var far := 0.
	var before: Array = gait.at.duplicate()
	for i in (240 if speed>2. else 400):
		who.yaw += .004
		who.spot += Vector2(sin(who.yaw),cos(who.yaw))*speed/60.
		var planted := range(feet).map(func(f): return gait.air[f]==0.)
		who._process(1./60.)
		for f in feet:
			var at: Vector3 = gait.at[f]
			if planted[f] and gait.air[f]==0.: slid = maxf(slid,at.distance_to(before[f]))
			sunk = maxf(sunk,Woods.ground(at.x,at.z)-at.y)
			far = maxf(far,Vector2(at.x-root.position.x,at.z-root.position.z).length())
		before = gait.at.duplicate()
	gait.landed.disconnect(count)
	var fair := true
	for f in feet: if landings[f]<3 or absi(landings[f]-landings[0])>2: fair = false
	check(slid<.001 and sunk<.01,label+": planted feet stand still on the ground")
	check(fair,label+": all feet step in turn "+str(landings.slice(0,feet)))
	check(far<1.9,label+": feet stay under the body %.2f" % far)
	return landings[0]

func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	g.player.set_physics_process(false)
	for node in [g.hunt,g.thief]:
		node.set_physics_process(false)
		node.set_process(false)
	var h = g.hunt
	var s = h.shade
	stroll(h,s.gait,h.Mode.ROAM,1.5,2,"stalking")
	check(s.prowl<.01,"upright on patrol")
	var treads := [0]
	s.stepped.connect(func(_at,chasing): if chasing: treads[0] += 1)
	stroll(h,s.gait,h.Mode.FOLLOW,6.6,4,"galloping")
	check(s.prowl>.99 and treads[0]>6,"on all fours in a chase, steps are heard")
	# Bones keep their length, so no joint tears at full speed.
	var torn := 0.
	for i in 60:
		h.spot += Vector2(sin(h.yaw),cos(h.yaw))*.11
		h._process(1./60.)
		for set in s.bones:
			for bone in set: torn = maxf(torn,absf(bone.transform.basis.y.length()-1.))
	check(torn<.35,"no torn joints %.2f" % torn)
	# The grab: it rears up over the mage.
	s.lunge = 1.
	for i in 12: h._process(1./60.)
	check(s.prowl<.1 and s.to_local(s.mask.global_position).y>2.3,"rears up for the grab")
	stroll(h,s.gait,h.Mode.RETREAT,3.3,2,"leaving")
	# Turning on the spot still moves the feet.
	h.mode = h.Mode.SEARCH
	var from: Vector3 = s.gait.at[0]
	for i in 150:
		h.yaw += 1.3/60.
		h._process(1./60.)
	check(from.distance_to(s.gait.at[0])>.2,"shuffles while it turns")
	# A throw by magic does not drag the feet behind.
	h.spot += Vector2(0,-6)
	h.snap = true
	h._process(1./60.)
	check(s.gait.at[0].distance_to(s.position)<1.,"feet follow a throw")
	for pace in [[1,2.5,"sneaking"],[2,4.5,"carrying"],[3,6.4,"fleeing"]]: stroll(g.thief,g.thief.body.gait,pace[0],pace[1],2,pace[2])
	if not failed: print("PASS GAIT")
	g.exit_walk(1 if failed else 0)
