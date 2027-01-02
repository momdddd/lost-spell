extends SceneTree
## The mire: same camp, fair spots, a dry log road, slow and loud water, honest
## lights, and a clean way back to the old forest.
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
func mark() -> int:
	var sum := 0
	for c in g.woods.obstacles.get_children():
		var size: Vector3 = Vector3(c.shape.radius,c.shape.height,0) if c.shape is CylinderShape3D else c.shape.size
		sum = hash([sum,(c.position*100.).round(),(size*100.).round(),roundi(c.rotation.y*100.)])
	return sum
func march(at: Vector2, to: Vector2, quiet: bool, run: bool, n: int) -> float:
	p.reset_at(Woods.from_point(at)+Vector3.UP*.05)
	var d := to-at
	p.rotation.y = atan2(-d.x,-d.y)
	p.quiet = quiet
	for i in 20:
		p.walk(Vector2.UP,run,1./60.)
		await physics_frame
	var from := Vector2(p.position.x,p.position.z)
	for i in n:
		p.walk(Vector2.UP,run,1./60.)
		await physics_frame
	return from.distance_to(Vector2(p.position.x,p.position.z))*60./n
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	h = g.hunt
	p.set_physics_process(false)
	for i in 3: await physics_frame
	var old := mark()
	var bell := Woods.BELL
	check(Woods.index==0 and g.woods.mire==null and not Woods.wet(Vector2(0,-20)),"the old forest has no water")
	var before: int = root.get_child_count()+g.get_child_count()
	g.chosen_map = 1
	g.begin()
	for i in 3: await physics_frame
	check(Woods.index==1 and g.woods.mire!=null and Woods.BELL!=bell and g.audio.bell.position.distance_to(Woods.BELL)<2.,"moved to the mire, the bell as well")
	check(root.get_child_count()+g.get_child_count()==before,"nothing of the forest is left behind")
	var here: Dictionary = Woods.here
	var r = h.routes
	# The road is dry and open from the camp to the bell.
	var dry := true
	for link in Woods.LINKS:
		for t in 20:
			var v: Vector2 = link[0].lerp(link[1],t/20.)
			if Woods.wet(v): dry = false
			if r.AREA.has_point(Vector2i(v/.5)) and v.distance_to(Vector2(0,-25.5))>2. and r.grid.is_point_solid(Vector2i((v/.5).round())): dry = false
	check(dry,"trails are dry and open")
	# Walk both roads to the island with real physics.
	# The listener has the night off, or it meets the walker now and then.
	h.set_physics_process(false)
	h.spot = Vector2(18,-40)
	for road in [here.spurs[0],here.spurs[1]]:
		p.reset_at(Woods.from_point(road[0])+Vector3.UP*.05)
		p.quiet = false
		var soaked := false
		for k in range(1,road.size()):
			for i in 900:
				var d: Vector2 = road[k]-Vector2(p.position.x,p.position.z)
				if d.length()<.4: break
				p.rotation.y = atan2(-d.x,-d.y)
				p.walk(Vector2.UP,false,1./60.)
				soaked = soaked or p.wading
				await physics_frame
		check(not soaked and p.position.distance_to(Woods.BELL)<5.,"log road leads to the bell, feet dry, %s" % p.position)
	h.set_physics_process(true)
	# Spots.
	check(here.places[0].size()==5 and here.places[1].size()==5 and here.shrooms.size()==24 and here.stumps.size()==7,"as many spots as in the forest")
	for side in 2:
		for at: Vector2 in here.places[side]:
			var way: PackedVector2Array = r.path(Vector2(0,-4),at)
			var fair: bool = (at.x<0.)==(side==0) and Woods.trail_distance(at)<3. and at.y< -15. and not Woods.wet(at) and not way.is_empty() and way[-1].distance_to(at)<.5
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
		if d<.4 or d>1. or at.y>-6.5 or at.distance_to(Vector2(0,-25.5))<5. or Woods.wet(at): fair = false
		for place in here.places[0]+here.places[1]: if place.distance_to(at)<2.: fair = false
		for j in i: if at.distance_to(here.shrooms[j])<2.8: fair = false
	for at: Vector2 in here.stumps+here.lairs:
		if Woods.wet(at) or r.path(at,Vector2(0,-12)).is_empty(): fair = false
	for at: Vector2 in here.stumps:
		for i in range(-2,3): for j in range(-2,3): if r.grid.is_point_solid(Vector2i(at/.5)+Vector2i(i,j)): fair = false
	check(fair,"mushrooms, stumps and lairs on dry ground")
	var nights := {}
	for n in 100:
		g.night = n
		g.begin()
		var a: Vector3 = g.kettle.items[1].home
		var b: Vector3 = g.kettle.items[2].home
		if a.x*b.x>=0. or minf(h.spot.distance_to(Vector2(a.x,a.z)),h.spot.distance_to(Vector2(b.x,b.z)))<5.5: fair = false
		nights[str([a,b,h.spot,h.index])] = true
	check(fair and nights.size()>60,"%d different fair nights of 100" % nights.size())
	# Water.
	g.night = 3
	g.begin()
	h.set_physics_process(false)
	h.spot = Vector2(0,-38)
	h.hide()
	var ford := Vector2(-.5,-17.6)
	check(Woods.wet(ford+Vector2(0,-1.)) and Woods.ground(ford.x,ford.y-1.)>-1.,"a lake that can be waded")
	var land: float = await march(Vector2(0,-4),Vector2(1.5,-8),false,false,40)
	var water: float = await march(ford,Vector2(0,-25.5),false,false,40)
	check(water<land*.75 and p.wading,"wading is slow, %.1f instead of %.1f m/s" % [water,land])
	var hears := func(at: Vector2, quiet: bool, gap: float) -> bool:
		h.reset()
		h.spot = at+Vector2(gap,0)
		p.quiet = quiet
		for i in 60:
			p.walk(Vector2.UP,false,1./60.)
			h._listen(0,1./60.)
			if h.mode==h.Mode.FOLLOW: return true
			await physics_frame
		return false
	p.reset_at(Woods.from_point(ford)+Vector3.UP*.05)
	p.rotation.y = 0.
	check(await hears.call(ford,false,6.),"a splash is heard from 6 metres")
	p.reset_at(Woods.from_point(ford)+Vector3.UP*.05)
	check(not await hears.call(ford,true,4.),"Ctrl is silent even in water")
	p.reset_at(Woods.pos(0,-5.5)+Vector3.UP*.05)
	check(not await hears.call(Vector2(0,-5.5),false,8.5),"the same walk on land is not heard")
	# Out of the lake on every side: nobody gets stuck.
	var stuck := 0
	for i in 12:
		var d := Vector2.UP.rotated(TAU*i/12.)
		p.reset_at(Woods.from_point(Vector2(-6.3,-24.))+Vector3.UP*.05)
		p.quiet = false
		for k in 560:
			p.rotation.y = atan2(-d.x,-d.y)+(.9 if k%90>60 else 0.)
			p.walk(Vector2.UP,false,1./60.)
			if k%4==0: await physics_frame
			if k>60 and not p.wading: break
		if p.wading: stuck += 1
	check(stuck==0,"the shore can be climbed, stuck %d of 12" % stuck)
	# The stump stays on land.
	g.clingy = 1
	g.begin()
	h.set_physics_process(false)
	h.spot = Vector2(0,-38.5)
	h.hide()
	var q = g.hugger
	q.wait = 0.
	p.reset_at(Woods.from_point(Vector2(-6.3,-23.))+Vector3.UP*.05)
	p.rotation.y = 0.
	q.spot = Vector2(-6.5,-14.5)
	var swam := false
	for i in 500:
		await physics_frame
		swam = swam or Woods.wet(q.spot)
	check(not swam and not p.hugged,"the stump does not swim")
	p.reset_at(Woods.from_point(Vector2(0,-12.))+Vector3.UP*.05)
	q.spot = Vector2(0,-12.3)
	q._hug(0)
	await physics_frame
	check(p.hugged,"hug on land")
	p.reset_at(Woods.from_point(ford+Vector2(0,-1.))+Vector3.UP*.05)
	for i in 4:
		await physics_frame
		await process_frame
	check(not p.hugged,"water washes it off")
	# Honest lights.
	var mire = g.woods.mire
	check(mire.lights.size()==mire.LIGHTS,"%d lights over the water" % mire.lights.size())
	h.show()
	h.set_process(false)
	h.shade.position = mire.homes[0]
	for i in 90: mire.stir(p.position,1./60.)
	var dark := 0
	for i in mire.lights.size():
		if not mire.lights[i].visible: dark += 1
		if mire.lights[i].visible!=(mire.homes[i].distance_to(mire.homes[0])>=mire.AFRAID): failed = true
	check(dark>0 and dark<mire.LIGHTS and not failed,"%d lights go out around the listener" % dark)
	h.shade.position = Vector3(0,0,40)
	for i in 200: mire.stir(p.position,1./60.)
	check(mire.lights.all(func(l): return l.visible),"and come back")
	h.set_process(true)
	# A whole round and the trophy.
	g.begin()
	g.kettle.done = 3
	p.reset_at(Woods.BELL+Vector3(0,.05,1.9))
	g.ring_bell()
	check(g.state==g.Phase.RETURN,"the bell rings on the island")
	p.reset_at(Vector3(2.7,.05,-.3))
	for i in 3: await process_frame
	check(g.state==g.Phase.SAFE and g.journal.owns(7) and g.hud.award.text.contains(" и ещё "),"a win in the mire gives the lily")
	g._continue()
	# And back.
	g.chosen_map = 0
	g.begin()
	for i in 3: await physics_frame
	check(mark()==old and Woods.BELL==bell and h.routes.grid.is_point_solid(Vector2i(0,-73)),"the forest stands as it stood")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://journal.cfg"))
	if not failed: print("PASS MAPS")
	g.exit_walk(1 if failed else 0)
