extends SceneTree
## Every night hides the crystal and the flower elsewhere and moves the listener.
const Woods := preload("res://world/woods.gd")
var g
var p
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func layout() -> Array:
	return [g.kettle.items[1].home,g.kettle.items[2].home,g.hunt.spot,g.hunt.patrol.duplicate(),g.hunt.index]
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	p.set_physics_process(false)
	for i in 3: await physics_frame
	# Each hiding place: on its own side, near the trail, reachable, pickable.
	for side in 2:
		for at in g.kettle.PLACES[side]:
			var label := " at %s" % at
			check((at.x<0.)==(side==0) and Woods.trail_distance(at)<3. and at.y< -15.,"beside its trail"+label)
			var path: PackedVector2Array = g.hunt.routes.path(Vector2(0,-4),at)
			check(not path.is_empty() and path[-1].distance_to(at)<.5,"reachable"+label)
			var item = g.kettle.items[1+side]
			item.home = g.kettle.resting(at)
			item.respawn()
			var hands := 0
			for turn in 8:
				p.reset_at(item.home+Vector3(0,-.2,.95).rotated(Vector3.UP,TAU*turn/8.))
				await physics_frame
				if g.kettle.take(p,item): hands += 1
				item.respawn()
			check(hands>=6,"picked up from %d sides of 8%s" % [hands,label])
	# Two hundred nights: always fair, rarely the same.
	var homes := {}
	var lairs := {}
	var nights := {}
	var fair := true
	for n in 200:
		g.night = n
		g.begin()
		var a: Vector3 = g.kettle.items[1].home
		var b: Vector3 = g.kettle.items[2].home
		var lair := Vector2(g.hunt.spot)
		if a.x*b.x>=0.: fair = false
		for home in [a,b]:
			homes[home] = true
			if lair.distance_to(Vector2(home.x,home.z))<5.5: fair = false
		if lair.y> -12. or g.hunt.routes.grid.is_point_solid(Vector2i((lair/.5).round())): fair = false
		lairs[lair] = true
		nights[str(layout())] = true
	check(fair,"crystal and flower on different trails, listener apart")
	check(homes.size()==10 and lairs.size()==4,"every place is used")
	check(nights.size()>120,"%d different nights of 200" % nights.size())
	g.night = 5
	g.begin()
	var first := str(layout())
	g.begin()
	check(first==str(layout()),"same number gives the same night")
	g.night = -1
	var seen := {}
	for n in 6:
		g._restart()
		seen[str(layout())] = true
	check(seen.size()>1,"replay changes the night")
	check(g.kettle.items[0].home.z>0.,"mushroom stays in camp")
	if not failed: print("PASS VARIETY")
	g.exit_walk(1 if failed else 0)
