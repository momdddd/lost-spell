extends Node3D
## Only the host evaluates hearing, paths, physical impacts and catches.
const Woods := preload("res://world/woods.gd")
const Shade := preload("res://threat/shade.gd")
const Batch := preload("res://world/facets.gd")
const WIDTH := 17
const FREEZE_REACH := 14.
const REPEL_REACH := 8.
const THROW := 8.
## Seconds in the claws, alone and with a partner who can help.
const HOLD := 4.6
const HOLD_PAIR := 7.
## Of these the first part is the grab itself.
const GRAB := .95
const DRAG := 2.15
const TUG := .32
## The listener is heavy, water slows it less than a mage.
const WADE := .8
const PATROL := [6,9,12,15,4]
const EDGE := -5.
const INVISIBLE := preload("res://magic/enchantment.gd").INVISIBLE
const REVIVE := preload("res://magic/enchantment.gd").REVIVE
var START: Vector2:
	get: return Woods.here.start
## Where it may wait for the night to begin: the fork, each trail, the bell.
var LAIRS: Array:
	get: return Woods.here.lairs
enum Mode { WAIT, ROAM, FOLLOW, SEARCH, RETREAT }
var game
var shade := Shade.new()
var routes := preload("res://threat/routes.gd").new()
var mode := Mode.WAIT
var spot := Vector2.ZERO
var yaw := 0.
var target := Vector2.ZERO
var way := PackedVector2Array()
var memory := 0.
var focus := 0.
var index := 0
var patrol := PATROL.duplicate()
var steps := [0.,0.,0.,0.,0.,0.]
var airtime := [0.,0.,0.,0.,0.,0.]
var warning := 0.
var windup := 0.
var rush := 0.
var catches := 0
## The own mage first, then every friend seat, taken or empty.
var actors: Array[Node3D] = []
var stone: MeshInstance3D
var stone_v := Vector3.ZERO
var stone_age := 0.
var recharge := 0.
var impact: MeshInstance3D
var flash := 0.
var inhale: AudioStreamPlayer3D
var knock: AudioStreamPlayer3D
var snap := true
## Seconds left in ice. A frozen listener neither hears, moves nor catches.
var frozen := 0.
## Host only. A thrown listener cannot catch until it gets up.
var stunned := 0.
## Host only. Outside a chase the listener sniffs at a silent mage before the grab.
var sniff := 0.
var sniffed: Node3D
var ice: MeshInstance3D
var tread: AudioStreamPlayer3D
var roar: AudioStreamPlayer3D
var heart := AudioStreamPlayer.new()
var beat := 0.
var hoarse := 0.
var seen_mode := Mode.WAIT
var was_bound := false
## How long the own mage has been held.
var gripped := 0.
var brushed := false
var smelled := false
var haunted := [false,false,false,false,false,false]
var held := [false,false,false,false,false,false]
var struggle := [0.,0.,0.,0.,0.,0.]
var scrape := 0.
var drag: AudioStreamPlayer3D

func _ready() -> void:
	game = get_parent()
	actors = [game.player]
	actors.append_array(game.pair.friends)
	routes.build(game.woods.obstacles)
	add_child(shade)
	shade.stepped.connect(_tread)
	var g := Batch.new()
	g.glow = 1.45
	g.gem(Vector3.ZERO,Vector3(.076,.061,.093),Color("ffcf87"))
	stone = g.bake(self,"Pebble",false)
	g = Batch.new()
	g.glow = 2.1
	for j in 5:
		var a := j*TAU/5.
		g.hoop(Vector3.ZERO,.97,.022,Color("ffc575"),a+.1,a+1.18,16,false)
		g.hoop(Vector3.UP*.1,.73,.014,Color("ffe5ae"),a+.2,a+.98,12,false)
		g.gem(Vector3(cos(a),.16,sin(a))*.64,Vector3(.02,.12,.02),Color("ffcd75"))
	impact = g.bake(self,"Echo",false)
	g = Batch.new()
	g.glow = .5
	for j in 11:
		var a := j*TAU/11.
		var h := .5+.6*absf(sin(j*2.7))
		g.gem(Vector3(cos(a)*.42,h,sin(a)*.42),Vector3(.13,h,.13),Color("bfe8ff") if j%2 else Color("e8f7ff"),5,a)
	g.gem(Vector3.UP*2.2,Vector3(.5,.5,.5),Color("d9f2ff"),7)
	ice = g.bake(shade,"Ice",false)
	ice.hide()
	inhale = game.audio._source(preload("res://sound/inhale.wav"),Vector3.ZERO,6.,23.,&"Creatures")
	inhale.volume_db = -9.
	knock = game.audio._source(preload("res://sound/knock.wav"),Vector3.ZERO,8.,26.)
	knock.volume_db = -10.
	tread = game.audio._source(preload("res://sound/tread.wav"),Vector3.ZERO,7.,30.,&"Creatures")
	tread.volume_db = -7.
	roar = game.audio._source(preload("res://sound/roar.wav"),Vector3.ZERO,11.,58.,&"Creatures")
	roar.volume_db = -8.
	drag = game.audio._source(preload("res://sound/drag.wav"),Vector3.ZERO,5.,24.,&"Creatures")
	drag.volume_db = -7.
	add_child(heart)
	heart.stream = preload("res://sound/heart.wav")
	heart.bus = &"Creatures"
	for obj in game.kettle.items:
		obj.contact_monitor = true
		obj.max_contacts_reported = 3
		obj.body_entered.connect(_ingredient_hit.bind(obj))
	reset()

func reset() -> void:
	mode = Mode.WAIT
	spot = Vector2(routes.nearest(START))*routes.STEP
	snap = true
	target = spot
	yaw = 0.
	way.clear()
	memory = 0.
	focus = 0.
	index = 0
	steps.fill(0.)
	airtime.fill(0.)
	warning = 0.
	windup = 0.
	rush = 0.
	catches = 0
	recharge = 0.
	flash = 0.
	frozen = 0.
	stunned = 0.
	sniff = 0.
	sniffed = null
	ice.hide()
	beat = 0.
	hoarse = 0.
	seen_mode = Mode.WAIT
	was_bound = false
	brushed = false
	haunted.fill(false)
	for sound in [tread,roar,heart]: sound.stop()
	game.player.unease = 0.
	stone.hide()
	impact.hide()
	for i in actors.size():
		actors[i].bound = 0.
		actors[i].falls = 0
		held[i] = false
		_let_hang(i,false)
	game.player.falls_total = 0
	show()
	shade.position = Woods.from_point(spot)
	inhale.stop()
	knock.stop()

## Another lair and another round every night, never on top of an ingredient.
func settle(rng: RandomNumberGenerator) -> void:
	var free := LAIRS.filter(func(at: Vector2):
		for i in [1,2]:
			var home: Vector3 = game.kettle.items[i].home
			if at.distance_to(Vector2(home.x,home.z))<6.: return false
		return true)
	spot = Vector2(routes.nearest(free[rng.randi()%free.size()]))*routes.STEP
	target = spot
	shade.position = Woods.from_point(spot)
	patrol = PATROL.duplicate()
	if rng.randi()%2: patrol.reverse()
	index = rng.randi()%patrol.size()

func _ingredient_hit(_body: Node, obj) -> void:
	if game.pair.guest or not obj.tossed or not obj.loud: return
	obj.loud = false
	_echo(obj.global_position)

func _echo(point: Vector3) -> void:
	knock.position = point
	knock.play()
	impact.position = point+Vector3.UP*.09
	flash = .78
	hear(point,24.,true)
	game.thief.startle(point)
	game.shriekers.startle(point)
	game.hugger.startle(point)
	game.courtier.startle(point)

func pebble(person: Node3D, aim: Vector3) -> bool:
	if recharge>0. or person.bound>0. or game.finished or aim.length_squared()<.5: return false
	stone.position = person.position+Vector3.UP*1.18
	stone_age = 0.
	stone_v = aim.normalized()*11.5+Vector3.UP*3.1
	if person==game.player: game.deeds.pebbles += 1
	stone.show()
	recharge = game.omened("pebble",5.)
	return true

func _flight(dt: float) -> void:
	if not stone.visible: return
	stone_v.y -= 12.*game.player.weight*dt
	stone_age += dt
	var end := stone.position+stone_v*dt
	var ray := PhysicsRayQueryParameters3D.create(stone.position,end,1,[game.player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		stone.hide()
		_echo(hit.position)
	elif stone_age>3.5: stone.hide()
	else: stone.position = end

## A ghost cannot throw, but its shout lures the listener like a pebble.
func boo(person: Node3D) -> bool:
	if recharge>0. or game.finished: return false
	recharge = 5.
	_echo(Woods.from_point(Vector2(person.position.x,person.position.z)))
	person.magic.art.shout()
	return true

func _go(p: Vector2) -> void:
	target = p
	way = routes.path(spot,p)

func hear(at: Vector3, reach: float, lure := false) -> bool:
	if game.pair.guest or game.finished or mode==Mode.RETREAT or frozen>0.: return false
	var p := Vector2(at.x,at.z)
	if at.z>EDGE or spot.distance_to(p)>reach or (focus>0 and not lure): return false
	if mode!=Mode.FOLLOW or target.distance_to(p)>.4: _go(p)
	if mode!=Mode.FOLLOW:
		rush = 0.
		windup = .85
		warning = 0.
	mode = Mode.FOLLOW
	memory = 7.5
	if lure: focus = 2.65
	return true

func _listen(i: int,dt: float) -> void:
	var a = actors[i]
	if a.bound>0. or a.ghost: return
	var flying: bool = not a.is_on_floor() if i==0 else a.flying
	var speed: float = Vector2(a.velocity.x,a.velocity.z).length() if i==0 else a.speed
	var radius := 0.
	if airtime[i]>.18 and not flying: radius = 15.
	airtime[i] = airtime[i]+dt if flying else 0.
	if not flying and speed>1.9:
		steps[i] += dt*speed
		if steps[i]>=1.36:
			steps[i] = 0.
			# Water slows the feet and carries every splash.
			if Woods.wading(a.position): radius = maxf(radius,18. if speed>2.9 else 10.)
			else: radius = maxf(radius,18. if speed>4.15 else 4.2)
	else: steps[i] = 0.
	if radius>0. and not game.courtier.favoured(a): hear(a.position,carries(radius))

## How far a sound of this size reaches tonight.
func carries(radius: float) -> float:
	return radius*(1.+.35*game.rage)*game.rules.hear*game.omened("hear",1.)*game.happenings.muffle

## A finger on the lips helped: it smells nobody here and walks on.
func overlook() -> void:
	sniffed = null
	sniff = 0.
	_patrol()

## Who is being dragged away right now, or null. Derived from values that are
## in every snapshot, so host and guest agree.
func captive() -> Node3D:
	if mode!=Mode.RETREAT or frozen>0.: return null
	for a in actors:
		if a.bound>0.: return a
	return null

## Ice and a push make it drop whoever it holds.
func _drop() -> void:
	for a in actors: a.bound = 0.

## One tug at the claws. The host counts, not faster than a hand can tap.
func wriggle(person: Node3D) -> bool:
	var i := actors.find(person)
	if i<0 or person.bound<=0. or struggle[i]>0. or person.bound>_hold()-GRAB: return false
	struggle[i] = .11
	person.bound = maxf(.02,person.bound-TUG)
	return true

func _hold() -> float:
	return HOLD_PAIR if game.pair.connected else HOLD

## Shared by solo, host and guest prediction. Empty means the spell may land.
func freeze_error(person: Node3D, aim: Vector3) -> String:
	if frozen>0.: return "Слухач уже скован льдом"
	return _aim_error(person,aim,FREEZE_REACH)

func repel_error(person: Node3D, aim: Vector3) -> String:
	if mode==Mode.RETREAT and captive()==null: return "Слухач и так уходит"
	return _aim_error(person,aim,REPEL_REACH)

func _aim_error(person: Node3D, aim: Vector3, reach: float) -> String:
	if not visible: return "Слухача нет рядом"
	var start := person.position+Vector3.UP*1.2
	var end := Woods.from_point(spot)+Vector3.UP*1.4
	if start.distance_to(end)>reach: return "Слухач слишком далеко"
	if start.direction_to(end).dot(aim)<.8: return "Посмотри на Слухача"
	if not free_path(person.position,Woods.from_point(spot)): return "Слухача заслоняет преграда"
	return ""

func freeze() -> void:
	_drop()
	frozen = preload("res://magic/enchantment.gd").ICE
	rush = 0.
	windup = .85
	way.clear()

func _slide(from: Vector2, dir: Vector2) -> Vector2:
	var end := from
	var d := .25
	while d<=THROW:
		var p := from+dir*d
		var cell := Vector2i((p/routes.STEP).round())
		if p.y>EDGE-1. or not routes.AREA.has_point(cell) or routes.grid.is_point_solid(cell): break
		end = p
		d += .25
	return end

## Slides the listener away over open ground. A wall or the camp edge stops it.
## It gets up after a moment and searches from where it landed.
func repel(person: Node3D) -> void:
	_drop()
	var dir := (spot-Vector2(person.position.x,person.position.z)).normalized()
	var from := spot
	# Straight back first, then glance off a trunk to either side.
	for turn in [0.,.4,-.4,.8,-.8]:
		var end := _slide(from,dir.rotated(turn))
		if from.distance_to(end)>from.distance_to(spot)+.5: spot = end
	stunned = 2.2
	mode = Mode.SEARCH
	memory = 2.6
	focus = 2.2
	rush = 0.
	windup = .85
	way.clear()
	impact.position = Woods.from_point(from)+Vector3.UP*.09
	knock.position = impact.position
	knock.play()
	flash = .78
	game.hud.flash("Слухач отлетел!",1.6)

func free_path(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a+Vector3.UP,b+Vector3.UP,1,[game.player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func rescue(person: Node3D, other: Node3D) -> bool:
	if not game.pair.connected or other.bound<=0. or person.bound>0.: return false
	if person.position.distance_to(other.position)>2.65 or not free_path(person.position,other.position): return false
	other.bound = 0.
	game.hud.flash("Отбил напарника!" if person==game.player else "Напарник тебя отбил!" if other==game.player else "Напарника отбили!",1.7)
	return true

func _trap(a: Node3D) -> void:
	if a.position.z>EDGE or a.bound>0. or a.ghost or a.magic.code in [INVISIBLE,REVIVE] or game.gestures.spared(a): return
	var origin := Woods.from_point(spot)
	if a.position.distance_to(origin)>1.22 or not free_path(origin,a.position): return
	if mode!=Mode.FOLLOW:
		# One nose: whoever stands beside the sniffed mage waits for their turn.
		if sniffed!=null and sniffed!=a and game.pair.here(sniffed) and not sniffed.ghost and sniffed.position.distance_to(origin)<=1.22: return
		if sniffed!=a:
			sniffed = a
			sniff = game.rules.sniff
			mode = Mode.SEARCH
			memory = sniff+.5
			way.clear()
		if sniff>0.: return
	sniffed = null
	a.magic.apply(0,0.)
	a.falls += 1
	if a.ghost:
		var item = game.kettle.owned(a)
		if item and not game.kettle.toss(a,Vector3.BACK,false):
			item.respawn()
			game.kettle.held_changed.emit(a,null)
	else: a.bound = _hold()
	catches += 1
	mode = Mode.RETREAT
	memory = maxf(4.,a.bound)+1.6
	focus = 0.
	_go(Woods.here.retreat[0] if spot.y< -22. else Woods.here.retreat[1])

## The lamps went out: a walk that passes near somebody, not a chase.
func stroll(near: Vector2) -> void:
	if game.pair.guest or frozen>0. or mode not in [Mode.WAIT,Mode.ROAM,Mode.SEARCH]: return
	var stop: Vector2 = Woods.TRACK[4]
	for p in PATROL:
		var gap: float = Woods.TRACK[p].distance_to(near)
		if gap>3.5 and (stop.distance_to(near)<=3.5 or gap<stop.distance_to(near)): stop = Woods.TRACK[p]
	mode = Mode.ROAM
	_go(stop)

func _patrol() -> void:
	mode = Mode.ROAM
	var stop: int = patrol[index]
	# In fury every other leg leads to the patrol stop nearest to a mage.
	if game.fury_stage==2 and index%2==0:
		var best := INF
		for i in actors.size():
			if not game.pair.here(actors[i]): continue
			var at: Vector3 = actors[i].position
			if at.z>EDGE or actors[i].ghost or actors[i].magic.code==INVISIBLE: continue
			for p in PATROL:
				var d: float = Woods.TRACK[p].distance_to(Vector2(at.x,at.z))
				if d<best:
					best = d
					stop = p
	_go(Woods.TRACK[stop])
	index = (index+1)%patrol.size()

func _physics_process(dt: float) -> void:
	if game.pair.guest or game.finished or game.closing: return
	if sniffed!=null and not game.pair.here(sniffed): sniffed = null
	var hushed: bool = sniffed!=null and mode==Mode.SEARCH and game.gestures.hushing(sniffed)
	if not hushed: memory = maxf(0.,memory-dt)
	windup = maxf(0.,windup-dt)
	focus = maxf(0.,focus-dt)
	stunned = maxf(0.,stunned-dt)
	recharge = maxf(0.,recharge-dt)
	# One frame after the sniff the grab is decided, then the mage is forgotten.
	if sniffed and sniff<=0.: sniffed = null
	if not hushed: sniff = maxf(0.,sniff-dt)
	flash = maxf(0.,flash-dt)
	for i in actors.size(): struggle[i] = maxf(0.,struggle[i]-dt)
	_flight(dt)
	var thawing := frozen>0.
	frozen = maxf(0.,frozen-dt)
	for i in actors.size():
		var a = actors[i]
		if not game.pair.here(a): continue
		a.bound = maxf(0.,a.bound-dt)
		if frozen>0.: continue
		_listen(i,dt)
		if mode==Mode.WAIT and (a.position.z< -13. or game.fury_stage>0): _patrol()
	if frozen>0.: return
	if thawing:
		# After the ice the listener has lost the trail and searches nearby.
		mode = Mode.SEARCH
		memory = 2.6
	if mode==Mode.RETREAT and memory<=0.: _patrol()
	if mode==Mode.SEARCH:
		yaw += dt*1.3
		if memory<=0.: _patrol()
	if mode==Mode.FOLLOW and (way.is_empty() or memory<=0.):
		mode = Mode.SEARCH
		way.clear()
		memory = 2.6
	if mode==Mode.ROAM and way.is_empty(): _patrol()
	if not way.is_empty():
		var delta := way[0]-spot
		var speed: float = 3.3 if mode==Mode.RETREAT else 1.43+1.3*game.rage
		var victim := captive()
		# First it takes a good hold, then it walks off with the mage.
		if victim: speed = 0. if victim.bound>_hold()-GRAB else DRAG
		if mode==Mode.FOLLOW:
			if windup<=0.: rush = minf(1.,rush+dt*.72)
			speed = (5.1+1.95*rush+.8*game.rage)*game.rules.chase
		if Woods.wet(spot): speed *= WADE
		if delta.length()>.012: yaw = lerp_angle(yaw,atan2(delta.x,delta.y),1.-exp(-dt*9.))
		if windup<=0. or mode!=Mode.FOLLOW: spot = spot.move_toward(way[0],speed*dt)
		if spot.distance_to(way[0])<.01: way.remove_at(0)
	if mode==Mode.RETREAT or stunned>0.: return
	for a in actors:
		if mode!=Mode.RETREAT and game.pair.here(a): _trap(a)

func _process(dt: float) -> void:
	if game.closing or game.finished: return
	var where := Woods.from_point(spot)
	shade.fury = game.rage
	var jumped := snap
	var blend := 1. if snap else 1.-exp(-dt*19.)
	shade.position = shade.position.lerp(where,blend)
	shade.rotation.y = lerp_angle(shade.rotation.y,yaw,blend)
	snap = false
	if not jumped: _presence(dt)
	if (frozen>0.)!=ice.visible:
		ice.visible = frozen>0.
		ice.scale = Vector3.ONE.lerp(Vector3(1.7,.74,2.7),shade.prowl)
		if ice.visible: game.audio.chill(where+Vector3.UP)
		game.hud.flash("Слухач скован льдом!" if ice.visible else "Лёд треснул!",1.8)
	shade.leaving = mode==Mode.RETREAT
	_haul(dt)
	if not ice.visible: shade.sway(dt,mode==Mode.FOLLOW,mode==Mode.SEARCH)
	inhale.position = where+Vector3.UP*2.
	warning = maxf(0.,warning-dt)
	if mode in [Mode.SEARCH,Mode.FOLLOW] and warning<=0. and frozen<=0.:
		inhale.play()
		warning = 2.9
	var distance := where.distance_to(game.player.position)
	var danger := clampf((11.-distance)/9.,0.,1.)
	game.hud.dim.set_shader_parameter("danger",(.62 if game.player.bound>0. else danger if mode!=Mode.RETREAT else 0.) if frozen<=0. else 0.)
	impact.visible = flash>0.
	impact.scale = Vector3.ONE*(.22+(.78-flash)*1.77)
	for i in actors.size():
		var a = actors[i]
		var caught: bool = a.bound>0.
		if i==0 and caught: gripped += dt
		if caught!=held[i]:
			held[i] = caught
			if caught: _leer(i)
			# Out before the time is over: an escape for the journal.
			if i==0:
				if caught: gripped = 0.
				elif gripped<_hold()*.8 and not a.ghost and not game.finished: game.journal.count("escapes")
			var last: String = tr("   ·   Ещё раз — и конец") if a.falls==2 and i==0 else ""
			if caught: game.hud.flash((tr("Он схватил тебя! Жми Пробел   ·   Минус %d с")+last if i==0 else tr("Он тащит напарника! Минус %d с   ·   Догони и нажми E")) % game.rules.cost,2.)
			elif i==0: game.hud.flash("Ты вырвался! Беги, пока он уходит",1.9)
		if a.ghost!=haunted[i]:
			haunted[i] = a.ghost
			if a.ghost: _leer(i)
			if i==0: game.hud.flash("Ты стал призраком! Держись рядом с напарником" if a.ghost else "Ты снова жив! Слухач не тронет тебя 5 секунд",3.2)
			elif a.ghost: game.hud.flash("Напарник стал призраком! Подойди и нажми 7",3.2)
	game.hud.hearing(self,game.player)

## The claws hold a mage by the scruff. Every computer moves its own mage
## towards the hand, the partner arrives with the snapshot.
func _haul(dt: float) -> void:
	var victim := captive()
	shade.grip = move_toward(shade.grip,1. if victim else 0.,dt*(4.5 if victim else 3.))
	for i in actors.size(): _let_hang(i,actors[i]==victim and victim!=null)
	if victim==null:
		scrape = .5
		return
	shade.prey = victim.visual.global_position if victim!=game.player else victim.position
	if victim==game.player:
		var lifted := smoothstep(0.,.5,_hold()-victim.bound)
		victim.haul = shade.to_global(Vector3(.42,0.,1.42))
		victim.haul.y = Woods.ground(victim.haul.x,victim.haul.z)+.42*lifted
	scrape -= dt
	if scrape<=0. and victim.bound<_hold()-GRAB:
		scrape = .62
		drag.position = victim.position
		drag.pitch_scale = .8+.25*randf()
		drag.play()

func _let_hang(i: int, on: bool) -> void:
	var a = actors[i]
	(a.avatar if i==0 else a.mage).dangle = on
	if i==0: a.hauled = on

## The face comes close for a moment before it walks away.
func _leer(i: int) -> void:
	shade.lunge = 1.
	shade.position = shade.position.lerp(actors[i].position,.35)
	if i==0: game.player.stare_at(shade.position+Vector3.UP*2.62*shade.scale.y)

## The sound comes from the foot that has just landed.
func _tread(at: Vector3, chasing: bool) -> void:
	tread.position = at
	tread.pitch_scale = (1.04 if chasing else .94)+.08*randf()
	tread.play()
	if game.woods.mire and Woods.wading(Vector3(at.x,-1.,at.z)): game.woods.mire.splash(at,1.5)

## Sounds and light around the local mage. Runs the same on host and guest.
func _presence(dt: float) -> void:
	hoarse = maxf(0.,hoarse-dt)
	var bound: bool = game.player.bound>0. or game.player.ghost
	if (mode==Mode.FOLLOW and seen_mode!=Mode.FOLLOW and hoarse<=0.) or (bound and not was_bound):
		roar.position = shade.position+Vector3.UP*2.
		roar.pitch_scale = (1.06 if bound else 1.)-.16*game.rage
		roar.play()
		hoarse = 6.
	if game.player.magic.code!=INVISIBLE: brushed = false
	elif not brushed and shade.position.distance_to(game.player.position)<1.9:
		brushed = true
		game.hud.flash("Он совсем рядом и не видит тебя…",2.)
	if mode==Mode.SEARCH and frozen<=0. and game.player.magic.code!=INVISIBLE and game.player.bound<=0. and not game.player.ghost and shade.position.distance_to(game.player.position)<1.5:
		if not smelled: game.hud.flash("Он принюхивается! Тихо отойди   ·   Ctrl",1.6)
		smelled = true
	else: smelled = false
	seen_mode = mode
	was_bound = bound
	var near := clampf((17.-shade.position.distance_to(game.player.position))/14.,0.,1.)
	if mode==Mode.RETREAT or frozen>0. or game.player.ghost or game.player.position.z>EDGE+2.: near = 0.
	game.player.unease = move_toward(game.player.unease,near,dt*1.5)
	beat -= dt
	if near>0. and beat<=0.:
		heart.volume_db = lerpf(-20.,-6.,near)
		heart.pitch_scale = lerpf(.94,1.12,near)
		heart.play()
		beat = lerpf(1.25,.62,near)

func finish() -> void:
	hide()
	for sound in [tread,roar,heart]: sound.stop()
	game.player.unease = 0.
	inhale.stop()
	knock.stop()
	game.hud.dim.set_shader_parameter("danger",0.)
	game.hud.alert.hide()
	for i in actors.size():
		actors[i].bound = 0.
		_let_hang(i,false)

func append_to(d: PackedFloat32Array) -> void:
	var s := stone.position
	var b := impact.position
	d.append_array(PackedFloat32Array([spot.x,spot.y,yaw,mode,
		recharge,int(stone.visible),s.x,s.y,s.z,flash,b.x,b.y,b.z,catches,frozen,game.level,game.omen]))

func sync(d: PackedFloat32Array,off: int) -> void:
	spot = Vector2(d[off],d[off+1])
	yaw = d[off+2]
	mode = clampi(int(d[off+3]),0,4)
	recharge = clampf(d[off+4],0.,5.)
	stone.visible = d[off+5]>.5
	stone.position = Vector3(d[off+6],d[off+7],d[off+8])
	impact.position = Vector3(d[off+10],d[off+11],d[off+12])
	if d[off+9]>flash+.05:
		knock.position = impact.position
		knock.play()
		for a in actors:
			if a.ghost and Vector2(a.position.x-impact.position.x,a.position.z-impact.position.z).length()<1.5: a.magic.art.shout()
	flash = clampf(d[off+9],0.,.78)
	catches = maxi(int(d[off+13]),0)
	frozen = clampf(d[off+14],0.,preload("res://magic/enchantment.gd").ICE)
	game.level = clampi(int(d[off+15]),0,game.Difficulty.LEVELS.size()-1)
	var omen := clampi(int(d[off+16]),0,game.Omens.NIGHTS.size()-1)
	if omen!=game.omen: game.omen = omen
