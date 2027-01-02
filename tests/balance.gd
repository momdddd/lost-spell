extends SceneTree
## Plays whole rounds with simple bots and prints how they ended. Not a pass
## or fail test: use it to compare numbers in game/world/difficulty.gd.
## Usage: -- <style> <level> <rounds> [odd night 0-5] [mushrooms] [stump 0-1] [map 0-2] [events 0-1] [task 0-3] [polite 0-1] [hunter 0-2] [recipe 0-7]. Styles:
## rush     sprints everywhere, never reacts
## novice   walks, often sprints, pauses, sometimes throws a pebble, runs in panic
## steady   walks, goes quiet near the listener, uses pebbles and some spells
## expert   like steady with quick reactions and every useful spell
const Woods := preload("res://world/woods.gd")
const STYLES := {
	"rush":{"heed":0.0,"sprint":1.,"pause":0.,"sense":0.,"pebble":0.,"cast":0.,"react":9.,"panic":true},
	"novice":{"heed":0.5,"sprint":.35,"pause":4.,"sense":5.,"pebble":.35,"cast":.3,"react":1.1,"panic":true},
	"steady":{"heed":0.85,"sprint":.12,"pause":2.,"sense":10.,"pebble":.75,"cast":.65,"react":.6,"panic":false},
	"expert":{"heed":0.95,"sprint":.08,"pause":.4,"sense":13.,"pebble":1.,"cast":1.,"react":.25,"panic":false},
}
var g
var p
var h
var s: Dictionary
var rng := RandomNumberGenerator.new()
var alarm := 0.
var tried := false
var sprinting := false
var still := 0.
var wary := 0.
## How each catch began: what the listener was doing just before it.
var causes := {}
var heists := 0
## Mushrooms the bot has looked at, and whether it will tiptoe past.
var heeded := {}
var screams := 0
var hugs := 0
var greet := 0.
var willing := false
var bowed := 0
var bows := 0
var huffs := 0
## How long the bot has been looking back at the walking stump or carrying it.
var stare := 0.
var glance := 0.
var carrying := false
var luggage := false
var last_mode := 0
var last_catches := 0

func note() -> void:
	if h.catches>last_catches:
		var key := "%s%s" % [["wait","patrol","chase","search","retreat"][last_mode]," after bell" if g.state>=1 else ""]
		if last_mode==2 and p.quiet: key += " while quiet"
		causes[key] = causes.get(key,0)+1
	if g.thief.mode==2 and not carrying: heists += 1
	carrying = g.thief.mode==2
	last_catches = h.catches
	last_mode = h.mode
func _initialize(): call_deferred("run")

func think(dt: float) -> void:
	# Careful bots put out the light beside a sleeping hut.
	var beside := false
	for i in g.sleepers.homes.size(): beside = beside or g.sleepers.flat(p.position).distance_to(g.sleepers.homes[i][0])<7. and g.sleepers.mood[i]>.25*(1.-s.heed)
	if g.sleepers.homes: p.lit = not (beside and s.heed>.3)
	var far: float = h.shade.position.distance_to(p.position)
	# The gazer: the light goes out as soon as the bot has noticed it.
	if h.beast==1: p.set_lamp(not (beside or far<s.sense*1.3 and p.position.z< -5.))
	var hunted: bool = h.mode==h.Mode.FOLLOW and h.focus<=0. and h.frozen<=0. and far<16.
	if not hunted:
		alarm = 0.
		tried = false
		return
	alarm += dt
	if tried or alarm<s.react: return
	tried = true
	var to: Vector3 = (h.shade.position-p.position).normalized()
	if rng.randf()<s.cast:
		for number in [4,5]:
			if g.spell_error(p,g.pair.friend,number,to).is_empty():
				g.perform_cast(p,g.pair.friend,number)
				return
		if g.spell_error(p,g.pair.friend,6,to).is_empty() and far<6.:
			g.perform_cast(p,g.pair.friend,6)
			return
	if rng.randf()<s.pebble:
		var side: Vector3 = to.cross(Vector3.UP)*(1. if rng.randf()<.5 else -1.)
		if h.pebble(p,(side+to*.3).normalized()): return
	# Nothing worked, look for another answer shortly.
	tried = false
	alarm = s.react-.5

func walk_to(at: Vector2) -> void:
	var near := INF
	var stuck := 0.
	while not g.finished:
		var dt := 1./60.
		think(dt)
		var diff := at-Vector2(p.position.x,p.position.z)
		if diff.length()<.5: break
		# Slide around a trunk when progress stops, as a player would.
		if diff.length()<near-.02:
			near = diff.length()
			stuck = 0.
		else: stuck += dt
		if stuck>12.: break
		if stuck>.6 and p.bound<=0.: diff = diff.rotated(1.2 if fmod(stuck,3.)<1.5 else -1.2)
		p.rotation.y = atan2(-diff.x,-diff.y)
		var far: float = h.shade.position.distance_to(p.position)
		var hunted: bool = h.mode==h.Mode.FOLLOW and far<9.
		p.quiet = h.beast==0 and far<s.sense and not (s.panic and hunted) and p.position.z< -5.
		# Slippery jacks: whoever heeds them slows down, and what fell is picked up.
		if sprinting and not hunted and g.slicks.spots.any(func(x): return x.distance_to(Vector2(p.position.x,p.position.z))<1.6) and rng.randf()<s.heed: sprinting = false
		if p.carried: luggage = true
		elif luggage and p.bound<=0. and p.slip<=0. and not hunted:
			luggage = false
			g.kettle.take(p,g.kettle.next_item(p,true))
		# A mushroom beside the trail: notice it or not, once per visit.
		var m = g.shriekers
		for i in m.SPOTS.size():
			var gap: float = m.SPOTS[i].distance_to(Vector2(p.position.x,p.position.z))
			if gap>3.5: heeded.erase(i)
			elif m.has(m.grown,i) and not m.has(m.spent,i):
				if not heeded.has(i): heeded[i] = rng.randf()<s.heed
				if gap<1.8 and heeded[i] and not hunted: p.quiet = true
		# The stump: hop to shake it off, now and then turn round and stare it away.
		var q = g.hugger
		if p.hugged:
			glance += dt
			if glance>s.react and p.is_on_floor(): p.request_jump()
		elif q.home>=0 and q.mode==q.Mode.STALK and not hunted and stare<=0.:
			if q.spot.distance_to(Vector2(p.position.x,p.position.z))<6. and rng.randf()<s.heed*dt*.8: stare = 3.6
		else: glance = 0.
		if stare>0.:
			stare -= dt
			if hunted or q.mode in [q.Mode.SULK,q.Mode.HUG]: stare = 0.
			var back: Vector2 = q.spot-Vector2(p.position.x,p.position.z)
			p.rotation.y = atan2(-back.x,-back.y)
			p.walk(Vector2.ZERO,false,dt)
			stuck = 0.
			await physics_frame
			note()
			continue
		# The polite one: those who heed stop, think and repeat the gesture.
		var c = g.courtier
		if c.mode==c.Mode.BOW and bowed!=c.mode: bows += 1
		if c.mode==c.Mode.HUFF and bowed!=c.mode: huffs += 1
		bowed = c.mode
		if c.wish(p) and not hunted and p.bound<=0.:
			if greet==0.: willing = rng.randf()<s.heed
			greet += dt
			if willing:
				if greet>s.react+1.5: g.gestures.choose(c.wish(p))
				p.walk(Vector2.ZERO,false,dt)
				stuck = 0.
				await physics_frame
				note()
				continue
		else: greet = 0.
		# Step away from a patrol instead of walking into it.
		var room := 1.9 if s.panic or h.beast==2 else 4.
		if s.sense>0. and not hunted and far<room and p.position.z< -5. and h.frozen<=0.:
			wary += dt
			if wary>s.react*.5:
				var away := Vector2(p.position.x-h.shade.position.x,p.position.z-h.shade.position.z).rotated(.5)
				p.rotation.y = atan2(-away.x,-away.y)
				p.quiet = h.beast==0
				stuck = 0.
				near = INF
				p.walk(Vector2.UP,false,dt)
				await physics_frame
				note()
				continue
		else: wary = 0.
		var axis := Vector2.UP
		if p.magic.code==6 and far<3.: axis = Vector2.ZERO
		if h.beast==2 and far<s.sense: still = 0.
		if still>0. and not hunted:
			still -= dt
			axis = Vector2.ZERO
		p.walk(axis,sprinting or (s.panic and hunted),dt)
		await physics_frame
		note()

func leg(points: Array) -> void:
	for at in points:
		if g.finished: return
		sprinting = rng.randf()<s.sprint
		still = rng.randf()*2.*s.pause
		await walk_to(at)

## Trail points from camp to the one nearest to this night's hiding place.
func toward(index: int) -> Array:
	var t: Array = Woods.TRACK
	var home: Vector3 = g.kettle.items[index].home
	var order := [5,6,7,8,9] if home.x<0. else [15,14,13,12,11]
	var last := 0
	for i in order.size():
		if t[order[i]].distance_to(Vector2(home.x,home.z))<t[order[last]].distance_to(Vector2(home.x,home.z)): last = i
	return [t[2],t[3],t[4]]+order.slice(0,last+1).map(func(i): return t[i])

## The next steps towards a far place, in the stride of somebody who reads a map.
func across(at: Vector2) -> Array:
	var way: PackedVector2Array = h.routes.path(Vector2(p.position.x,p.position.z),at)
	var stops := []
	for i in range(4,way.size()-5,7): stops.append(way[i])
	return stops

func fetch(index: int, path: Array) -> void:
	await leg(path)
	var item = g.kettle.items[index]
	# The thief may have moved it, so look where it is now.
	for attempt in 60:
		while p.bound>0. and not g.finished: await physics_frame
		if g.finished or g.kettle.owned(p): break
		var at := Vector2(item.position.x,item.position.z)
		if g.kettle.recipe and at.distance_to(Vector2(p.position.x,p.position.z))>12.: await leg(across(at).slice(0,8))
		elif at.distance_to(Vector2(p.position.x,p.position.z))>4.:
			var way: PackedVector2Array = h.routes.path(Vector2(p.position.x,p.position.z),at)
			for i in range(0,mini(way.size(),14),2): await walk_to(way[i])
		else: await walk_to(at+Vector2(0,.8))
		g.kettle.take(p,item)
	if g.kettle.recipe:
		for attempt in 12:
			if g.finished or p.position.z>-2.: break
			while p.bound>0. and not g.finished: await physics_frame
			await leg(across(Vector2(-.3,-1.5)))
		await leg([Vector2(-.3,-1.5),Vector2(-.6,2.2)])
		if g.finished: return
		if g.kettle.owned(p): g.kettle.add_to_pot(p)
		elif item.state!=item.State.IN_POT and tries<4:
			tries += 1
			await fetch(index,[])
		return
	# Back along the trail from wherever it was found.
	path = []
	var t: Array = Woods.TRACK
	var here := Vector2(p.position.x,p.position.z)
	var order := [4,5,6,7,8,9] if here.x<0. else [4,15,14,13,12,11]
	var last := 0
	for i in order.size():
		if t[order[i]].distance_to(here)<t[order[last]].distance_to(here): last = i
	for i in range(last,-1,-1): path.append(t[order[i]])
	path.append_array([t[3],t[2]])
	await leg(path+[Vector2(-.3,-1.5),Vector2(-.6,2.2)])
	if g.finished: return
	if g.kettle.owned(p): g.kettle.add_to_pot(p)
	elif item.state!=item.State.IN_POT and tries<4:
		# Lost on the way, go again.
		tries += 1
		await fetch(index,[t[2],t[3],t[4]])

var tries := 0
## Goals between brew and bell, nearest first, straight through the forest.
func errand() -> void:
	var e = g.errand
	for attempt in 400:
		for i in 3: await physics_frame
		# Hanging in the claws costs no patience.
		while p.bound>0. and not g.finished: await physics_frame
		if g.finished or not e.blocks: return
		if not e.open: continue
		var goal: int = e.nearest(p.position)
		var at: Vector2 = e.spots[goal]
		var here := Vector2(p.position.x,p.position.z)
		if here.distance_to(at)>4.:
			var way: PackedVector2Array = h.routes.path(here,at)
			var stops := []
			for i in range(3,way.size(),5): stops.append(way[i])
			for stop in stops:
				if stop.distance_to(at)<3.5 or g.finished: break
				sprinting = rng.randf()<s.sprint*.4
				still = rng.randf()*.4*s.pause
				await walk_to(stop)
		sprinting = false
		if e.kind==e.Kind.WISPS:
			# Sneak the last steps, the way the hint says.
			while not g.finished and p.bound<=0. and e.charge[goal]<2. and e.spots[goal]==at:
				var d := at-Vector2(p.position.x,p.position.z)
				if d.length()>6.: break
				p.rotation.y = atan2(-d.x,-d.y)
				p.quiet = rng.randf()<s.heed or p.quiet
				p.walk(Vector2.UP,false,1./60.)
				await physics_frame
				note()
		else:
			await walk_to(at)
			while not g.finished and p.bound<=0. and e.kind==e.Kind.CIRCLES and e.charge[goal]<2. and Vector2(p.position.x,p.position.z).distance_to(at)<e.CIRCLE:
				if h.mode==h.Mode.FOLLOW and h.shade.position.distance_to(p.position)<6.: break
				p.walk(Vector2.ZERO,false,1./60.)
				await physics_frame
				note()

func run():
	var args := OS.get_cmdline_user_args()
	var style: String = args[0]
	s = STYLES[style]
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	h = g.hunt
	p.set_physics_process(false)
	g.chosen = int(args[1])
	if args.size()>3: g.fate = int(args[3])
	g.crowd = int(args[4]) if args.size()>4 else -1
	g.clingy = int(args[5]) if args.size()>5 else -1
	if args.size()>6: g.chosen_map = int(args[6])
	g.eventful = int(args[7]) if args.size()>7 else 1
	g.errands = int(args[8]) if args.size()>8 else -1
	g.polite = int(args[9]) if args.size()>9 else -1
	if args.size()>10: g.brood = int(args[10])
	h.prowling = true
	g.greasy = -1
	g.journal.rounds = 5
	g.journal.bows = 1
	# Every begin() of a forest opened directly makes spells free again, so the
	# cup is asked for each tick. Four or five taps a second against the teeth.
	var clock := [0]
	physics_frame.connect(func():
		if not is_instance_valid(g) or not is_instance_valid(p): return
		p.magic.thirsty = true
		clock[0] += 1
		if p.bound>0. and clock[0]%13==0: h.wriggle(p))
	g.cook = int(args[11]) if args.size()>11 else -1
	g.begin()
	var t: Array = Woods.TRACK
	var left := [t[2],t[3],t[4],t[5],t[6]]
	var right := [t[2],t[3],t[4],t[15],t[14],t[13]]
	var wins := 0
	var caught := 0
	var dawn := 0
	var catches := 0
	var thefts := 0
	var spare := []
	var took := []
	var rounds := int(args[2])
	for n in rounds:
		rng.seed = 7919*(n+1)
		g.night = n+1
		g._restart()
		last_catches = 0
		tries = 0
		for i in 10:
			p.walk(Vector2.ZERO,false,1./60.)
			await physics_frame
		await walk_to(Vector2(-.9,4.9))
		g.kettle.take(p,g.kettle.items[0])
		await walk_to(Vector2(-.6,2.2))
		g.kettle.add_to_pot(p)
		if g.kettle.recipe:
			g.tome.known = true
			for i in range(1,g.kettle.need): await fetch(i,[])
		elif rng.randf()<.5:
			await fetch(1,toward(1))
			await fetch(2,toward(2))
		else:
			await fetch(2,toward(2))
			await fetch(1,toward(1))
		await errand()
		var there := left+[t[7],t[8],t[9],t[10]] if rng.randf()<.5 else right+[t[12],t[11],t[10]]
		# On the mire two log roads lead to the island.
		if Woods.index==1:
			var road: Array = Woods.here.spurs[0 if there[3]==t[5] else 1]
			there = left+road+[Vector2(-2.,-25.)] if there[3]==t[5] else right+[t[12],t[11]]+road+[Vector2(.8,-27.4)]
		if (g.errand.kind or g.kettle.recipe) and not g.finished:
			var bell := Vector2(Woods.BELL.x,Woods.BELL.z+1.9)
			var way: PackedVector2Array = h.routes.path(Vector2(p.position.x,p.position.z),bell)
			var cut := []
			for i in range(3,way.size(),6): cut.append(way[i])
			await leg(cut+[bell])
		else: await leg(there)
		if not g.finished: g.ring_bell(p)
		there.reverse()
		await leg(there+[Vector2(2.7,-.6)])
		for i in 20: await process_frame
		catches += h.catches
		thefts += heists
		heists = 0
		screams += g.deeds.shrieks
		hugs += g.deeds.hugs
		if g.chronicle.nights:
			var told: Dictionary = g.chronicle.nights[-1]
			print("NIGHT %d %s events %d %s | %s | %s" % [g.kettle.recipe,style,g.happenings.serial,g.chronicle.headline(told),g.chronicle.steps(told),g.chronicle.calm(told)])
		if g.state==g.Phase.SAFE:
			wins += 1
			spare.append(roundi(g.remaining))
			took.append(roundi(g.elapsed))
		elif g.taken: caught += 1
		elif g.state==g.Phase.LOST: dawn += 1
		else: print("unfinished round ",n," at ",p.position," brew ",g.kettle.done," state ",g.state," task ",g.errand.kind," blocks ",g.errand.blocks," charge ",g.errand.charge)
	spare.sort()
	took.sort()
	print("BALANCE %s level %d omen %d: rounds %d, won %d, caught %d, dawn %d, catches per round %.1f, thefts %.1f, screams %.1f, hugs %.1f, bows %.1f, huffs %.1f, median time %s s, median spare %s s, least spare %s s" % [style,g.level,g.omen,rounds,wins,caught,dawn,float(catches)/rounds,float(thefts)/rounds,float(screams)/rounds,float(hugs)/rounds,float(bows)/rounds,float(huffs)/rounds,str(took[took.size()/2]) if took else "-",str(spare[spare.size()/2]) if spare else "-",str(spare[0]) if spare else "-"])
	print("CAUSES %s %s" % [style,causes])
	g.exit_walk()
