extends SceneTree
## The witch village: open roads, fair spots, huts that wake from light only,
## and a clean way back to the old forest.
const Woods := preload("res://world/woods.gd")
const Hamlet := preload("res://world/hamlet.gd")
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
func mark() -> int:
	var sum := 0
	for c in g.woods.obstacles.get_children():
		var size: Vector3 = Vector3(c.shape.radius,c.shape.height,0) if c.shape is CylinderShape3D else c.shape.size
		sum = hash([sum,(c.position*100.).round(),(size*100.).round(),roundi(c.rotation.y*100.)])
	return sum
func stand(at: Vector2, lit: bool):
	p.reset_at(Woods.from_point(at)+Vector3.UP*.05)
	p.lit = lit
func frames(n: int):
	for i in n: await physics_frame
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	h = g.hunt
	p.set_physics_process(false)
	await frames(3)
	var old := mark()
	check(g.woods.hamlet==null and g.sleepers.homes.is_empty(),"no huts in the old forest")
	var before: int = root.get_child_count()+g.get_child_count()
	g.chosen_map = 2
	g.begin()
	await frames(3)
	var here: Dictionary = Woods.here
	var r = h.routes
	check(Woods.index==2 and g.woods.hamlet!=null and g.woods.mire==null and here.huts.size()==g.sleepers.WIDTH,"moved to the village")
	check(root.get_child_count()+g.get_child_count()==before,"nothing of the forest is left behind")
	var open := true
	for link in Woods.LINKS:
		for t in 20:
			var v: Vector2 = link[0].lerp(link[1],t/20.)
			if r.AREA.has_point(Vector2i(v/.5)) and v.distance_to(Vector2(8,-34))>5. and r.grid.is_point_solid(Vector2i((v/.5).round())): open = false
	check(open,"roads are open")
	h.set_physics_process(false)
	h.spot = Vector2(0,-41)
	# The street and both ways around, walked with real physics.
	var track: Array = here.track
	var west: Array = track.slice(4,11)
	var east: Array = track.slice(11,17)
	east.reverse()
	var long := []
	for road in [here.spurs[0],west,east]:
		p.reset_at(Woods.from_point(road[0])+Vector3.UP*.05)
		p.quiet = false
		var far := 0.
		for k in range(1,road.size()):
			far += road[k].distance_to(road[k-1])
			for i in 900:
				var d: Vector2 = road[k]-Vector2(p.position.x,p.position.z)
				if d.length()<.45: break
				p.rotation.y = atan2(-d.x,-d.y)
				p.walk(Vector2.UP,true,1./60.)
				if i%3==0: await physics_frame
		long.append(far)
		check(Vector2(p.position.x,p.position.z).distance_to(road[-1])<.6,"walked %.0f metres, stands at %s" % [far,p.position])
	check(long[0]<minf(long[1],long[2])*.9,"the street is the short way")
	# Spots.
	check(here.places[0].size()==5 and here.places[1].size()==5 and here.shrooms.size()==24 and here.stumps.size()==7,"as many spots as in the forest")
	for side in 2:
		for at: Vector2 in here.places[side]:
			var way: PackedVector2Array = r.path(Vector2(0,-4),at)
			var fair: bool = (at.x<0.)==(side==0) and Woods.trail_distance(at)<3. and at.y< -15. and not way.is_empty() and way[-1].distance_to(at)<.5
			var item = g.kettle.items[1+side]
			item.home = g.kettle.resting(at)
			item.respawn()
			var hands := 0
			for turn in 8:
				p.reset_at(item.home+Vector3(0,-.2,.95).rotated(Vector3.UP,TAU*turn/8.))
				await physics_frame
				if g.kettle.take(p,item): hands += 1
				item.respawn()
			check(fair and hands>=6,"fair hiding place %s, taken from %d sides" % [at,hands])
	var fair := true
	for i in 14:
		var at: Vector2 = here.shrooms[i]
		var d := Woods.trail_distance(at)
		if d<.4 or d>1. or at.y>-6.5 or Hamlet.indoors(here.huts,at,.4): fair = false
		for place in here.places[0]+here.places[1]: if place.distance_to(at)<2.: fair = false
		for j in i: if at.distance_to(here.shrooms[j])<2.8: fair = false
	for at: Vector2 in here.stumps+here.lairs+here.lamps+here.pumpkins:
		if Hamlet.indoors(here.huts,at,.25): fair = false
	for at: Vector2 in here.stumps+here.lairs:
		if r.path(at,Vector2(0,-12)).is_empty(): fair = false
	for at: Vector2 in here.stumps:
		for i in range(-2,3): for j in range(-2,3): if r.grid.is_point_solid(Vector2i(at/.5)+Vector2i(i,j)): fair = false
	check(fair,"mushrooms, stumps and lairs stand free")
	# Nobody is carried into a pocket between a hut, a fence and the trees.
	var pockets := []
	for x in range(-17,18):
		for y in range(-36,-7):
			var at := Vector2(x,y)
			if not r.grid.is_point_solid(Vector2i(at/.5)) and r.grid.get_id_path(Vector2i(at/.5),Vector2i(0,-24)).is_empty(): pockets.append(at)
	check(pockets.is_empty(),"no dead pockets %s" % [pockets])
	var nights := {}
	for n in 100:
		g.night = n
		g.begin()
		var a: Vector3 = g.kettle.items[1].home
		var b: Vector3 = g.kettle.items[2].home
		if a.x*b.x>=0. or minf(h.spot.distance_to(Vector2(a.x,a.z)),h.spot.distance_to(Vector2(b.x,b.z)))<5.5: fair = false
		nights[str([a,b,h.spot,h.index])] = true
	check(fair and nights.size()>60,"%d different fair nights of 100" % nights.size())
	# Sleep and light.
	g.night = 3
	g.begin()
	h.set_physics_process(false)
	h.spot = Vector2(0,-41)
	var s = g.sleepers
	var hut: Vector2 = here.huts[1][0]
	var near := Vector2(.5,-18.8)
	stand(near,false)
	await frames(60*5)
	check(s.mood.all(func(m): return m==0.),"nobody wakes in the dark")
	stand(Vector2(0,-11.),true)
	await frames(60*5)
	check(s.mood.all(func(m): return m==0.),"light far away is harmless")
	stand(near,true)
	await frames(100)
	check(s.mood[1]>.5 and s.mood[1]<1. and s.warned,"a hut stirs and the mage is warned")
	stand(near,false)
	await frames(60*5)
	check(s.mood.all(func(m): return m<.05) and not s.warned,"and falls asleep again in the dark")
	p.magic.code = s.INVISIBLE
	p.lit = true
	p.magic.set_physics_process(false)
	await frames(60*4)
	check(s.mood.all(func(m): return m<.05),"an invisible mage wakes nobody")
	p.magic.code = 0
	p.magic.set_physics_process(true)
	h.reset()
	h.spot = Vector2(-9.5,-35.)
	stand(near,true)
	await frames(60*4)
	check(s.mood[1]>1. and h.mode==h.Mode.SEARCH or h.mode==h.Mode.FOLLOW,"a hut yells and the listener comes")
	for i in 30: await process_frame
	check(g.woods.hamlet.faces[1].open>.5 and g.woods.hamlet.faces[1].jaw.rotation.x>.8,"its door drops open")
	stand(Vector2(0,-4),true)
	await frames(60*11)
	check(s.mood[1]==0.,"and sleeps again later")
	# Passing by the whole street at a run wakes nobody, standing does.
	g.begin()
	h.set_physics_process(false)
	h.spot = Vector2(0,-41)
	stand(Vector2(0,-12),true)
	var worst := 0.
	for k in range(1,here.spurs[0].size()):
		for i in 900:
			var d: Vector2 = here.spurs[0][k]-Vector2(p.position.x,p.position.z)
			if d.length()<.45: break
			p.rotation.y = atan2(-d.x,-d.y)
			p.walk(Vector2.UP,false,1./60.)
			p.lit = true
			worst = maxf(worst,s.mood.max())
			await physics_frame
	check(worst>1.,"a calm walk with a light wakes the street, %.2f" % worst)
	# A whole round and the trophy.
	g.begin()
	g.kettle.done = 3
	p.reset_at(Woods.BELL+Vector3(0,.05,1.9))
	g.ring_bell()
	check(g.state==g.Phase.RETURN,"the bell rings behind the village")
	p.reset_at(Vector3(2.7,.05,-.3))
	for i in 3: await process_frame
	check(g.state==g.Phase.SAFE,"won")
	g._continue()
	g.chosen_map = 0
	g.begin()
	await frames(3)
	check(mark()==old and g.woods.hamlet==null,"the forest stands as it stood")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://journal.cfg"))
	if not failed: print("PASS HAMLET")
	g.exit_walk(1 if failed else 0)
