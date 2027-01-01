extends SceneTree
## The three tasks between brew and bell: places, rules, bell and a new night.
## Usage: optional -- <map> for one map only.
const Woods := preload("res://world/woods.gd")
var g
var p
var e
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func frames(n: int):
	for i in n: await physics_frame
func put(at: Vector2):
	p.reset_at(Woods.from_point(at)+Vector3.UP*.05)
func away():
	put(Vector2(0,3))
func night(kind: int, number: int):
	g.errands = kind
	g.night = number
	g.begin()
	p.set_physics_process(false)
	g.hunt.set_physics_process(false)
	away()
	await frames(2)
	check(e.kind==kind and not e.open and e.blocks,"waits for the brew")
	put(Vector2(Woods.BELL.x,Woods.BELL.z+1.9))
	g.ring_bell()
	check(g.state==g.Phase.SEEK,"bell stays silent")
	away()
	g.kettle.done = 3
	await frames(3)
	check(e.open and e.active and g.hud.objective.text.contains("0 / 3"),"opens with the brew")
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	e = g.errand
	await frames(3)
	check(e.kind==0 and not e.blocks,"none in a forest opened directly")
	var args := OS.get_cmdline_user_args()
	for map in ([int(args[0])] if args else range(Woods.Maps.LIST.size())):
		g.chosen_map = map
		var apart := INF
		var reachable := true
		for n in 12:
			g.errands = 1
			g.night = n
			g.begin()
			e.begin()
			for i in 3:
				apart = minf(apart,e.spots[i].distance_to(e.spots[(i+1)%3]))
				var way: PackedVector2Array = g.hunt.routes.path(Woods.TRACK[4],e.spots[i])
				if way.is_empty() or way[-1].distance_to(e.spots[i])>1.2 or Woods.wet(e.spots[i]): reachable = false
		check(reachable and apart>=7.,"places are dry, reachable and apart by %.1f" % apart)
		await night(e.Kind.SHARDS,3)
		p.falls = 1
		p.falls = 2
		for i in 3:
			put(e.spots[i])
			await frames(2)
			check(e.done==i+1 and not e.marks[i].visible,"shard %d" % (i+1))
		check(not e.blocks and not e.active,"task is over")
		check(p.falls==1 and p.falls_total==2,"one life comes back, the journal remembers both catches")
		await frames(2)
		check(g.hud.objective.text.contains("колокол"),"bell is the next goal")
		put(Vector2(Woods.BELL.x,Woods.BELL.z+1.9))
		g.ring_bell()
		check(g.state==g.Phase.RETURN and g.portal_open,"bell answers and the gate opens")
		await night(e.Kind.CIRCLES,4)
		put(e.spots[0])
		await frames(120)
		var half: float = e.charge[0]
		check(half>.3 and half<.6,"circle fills while standing in it")
		away()
		await frames(60)
		check(e.charge[0]<half and e.charge[0]>half-.15,"and fades slowly")
		put(e.spots[0])
		await frames(200)
		check(e.done==1,"circle lights up")
		await night(e.Kind.WISPS,5)
		var old: Vector2 = e.spots[1]
		put(old+Vector2(0,2.6))
		p.velocity = Vector3(3.2,0,0)
		await frames(2)
		check(e.spots[1].distance_to(old)>5. and e.done==0,"a noisy mage scares a light away")
		p.velocity = Vector3.ZERO
		put(e.spots[1])
		await frames(2)
		check(e.done==1,"a quiet one catches it")
		e.escapes[0] = e.PATIENCE
		old = e.spots[0]
		put(old+Vector2(0,2.6))
		p.velocity = Vector3(3.2,0,0)
		await frames(2)
		check(e.spots[0]==old,"a tired light stays")
		p.velocity = Vector3.ZERO
		g.hunt.set_physics_process(true)
		g.hunt.mode = g.hunt.Mode.ROAM
		g.hunt.spot = e.spots[0]+Vector2(4,0)
		put(e.spots[0])
		await frames(2)
		check(g.hunt.mode==g.hunt.Mode.FOLLOW,"the listener hears a goal")
	g.errands = -1
	var seen := {}
	var repeats := 0
	var last := 0
	for n in 24:
		g.night = n
		g.begin()
		if e.kind==last: repeats += 1
		last = e.kind
		seen[e.kind] = true
	check(seen.size()==3 and repeats==0,"every task comes up, never twice in a row")
	if not failed: print("PASS ERRAND")
	g.exit_walk(1 if failed else 0)
