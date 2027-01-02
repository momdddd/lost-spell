extends Node3D
## Only the host evaluates hearing, paths, physical impacts and catches.
const Woods := preload("res://world/woods.gd")
const Shade := preload("res://threat/shade.gd")
const Gazer := preload("res://threat/gazer.gd")
const Snuffer := preload("res://threat/snuffer.gd")
## Every night belongs to one of three hunters. Chase, catch, ice and pebbles
## are common, only the sense that finds a mage is different.
enum Beast { LISTENER, GAZER, SNUFFER }
const RULES := [
	"Слепой, но слышит шаги. Крадись: Ctrl",
	"Шагов не слышит, но видит свет. Погаси кристалл: F",
	"Идёт по следу на запах. Не стой на месте"]
const CARD := "Сегодня бродит Слухач"
## The gazer: metres with a light in the hand and without, seconds to be sure.
const SIGHT := 14.5
const DIM := 4.2
const SURE := .38
## The snuffer: seconds on one spot before it smells, growth per second, the
## widest circle, how long a trail lasts and from where it is picked up.
const LINGER := 3.5
const REEK := 2.
const STENCH := 11.
const TRAIL := 18.
const NOSE := 4.6
const Batch := preload("res://world/facets.gd")
const WIDTH := 17
const Recipes := preload("res://items/recipes.gd")
## Nearer than this to a mage it strolls, from further away it hurries.
const LEASH := 24.
const HURRY := 2.9
const FREEZE_REACH := 14.
const REPEL_REACH := 8.
const THROW := 8.
## Seconds in the claws, alone and with a partner who can help.
const HOLD := 4.6
const HOLD_PAIR := 7.
## Of these the first part is the grab itself.
const GRAB := .95
const DRAG := 1.9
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
var beast := Beast.LISTENER
var shade := Shade.new()
var bodies: Array[Node3D] = [shade,null,null]
var gaze := 0.
var sees := [0.,0.,0.,0.,0.,0.]
## Of every mage: seconds without a step, and the trail as [x, z, time].
var idle := [0.,0.,0.,0.,0.,0.]
var crumbs := [[],[],[],[],[],[]]
var clock := 0.
## Seconds left on its face, see world/slicks.gd.
var tumbled := 0.
const TUMBLE := 3.
## What it does with a mage. The listener and the snuffer have teeth and tear
## like dogs. The gazer has hands: it shakes upside down or throws away. Drags
## only in a forest opened directly.
enum Style { DRAG, SHAKE, FLING, MAUL }
## Seconds in the teeth, alone and with friends near, then seconds out cold
## while the hunter runs away.
const TEETH := 3.4
const TEETH_PAIR := 5.4
const FAINT := 5.
## Presses of Space that tear a mage out of the teeth.
const TAPS := 14
const TAPS_PAIR := 20
const FLING_AT := 1.55
var style: int:
	get:
		if not prowling: return Style.DRAG
		if beast!=Beast.GAZER: return Style.MAUL
		return Style.FLING if (catches+game.slicks.seed)%2 else Style.SHAKE
## The part of `bound` that is spent out cold.
var out: float:
	get: return FAINT if prowling else 0.
var need: int:
	get: return ceili((TAPS_PAIR if game.pair.connected else TAPS)*(.5 if game.kettle.gift(Recipes.Brew.SLICK) else 1.))
var tugs := [0,0,0,0,0,0]
## The last catch is not over until the teeth have done their work.
var doomed := [false,false,false,false,false,false]
## Seconds that were left in the frame before.
var left := [0.,0.,0.,0.,0.,0.]
var shut := 0.
var growl: AudioStreamPlayer3D
var pant: AudioStreamPlayer3D
var pant_in := 0.
var ringing := AudioStreamPlayer.new()
var mutter: AudioStreamPlayer3D
var twig: AudioStreamPlayer3D
var thump: AudioStreamPlayer3D
var mutter_in := 4.
var scent := 0.
var whiff := 0.
## It stops, listens and looks around, and never goes far from the mages. Off
## in a forest opened directly, so that the tests can repeat a walk.
var prowling := false
var halt := 0.
var onward := 6.
var dice := RandomNumberGenerator.new()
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
	dice.seed = 5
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
	mutter = game.audio._source(preload("res://sound/clicks.wav"),Vector3.ZERO,7.,34.,&"Creatures")
	mutter.volume_db = -7.
	twig = game.audio._source(preload("res://sound/snap.wav"),Vector3.ZERO,6.,28.,&"Creatures")
	twig.volume_db = -8.
	thump = game.audio._source(preload("res://sound/tumble.wav"),Vector3.ZERO,9.,45.,&"Creatures")
	thump.volume_db = -4.
	growl = game.audio._source(preload("res://sound/maul.wav"),Vector3.ZERO,9.,50.,&"Creatures")
	growl.volume_db = -3.
	pant = game.audio._source(preload("res://sound/pant.wav"),Vector3.ZERO,7.,30.,&"Creatures")
	pant.volume_db = -6.
	add_child(ringing)
	ringing.stream = preload("res://sound/faint.wav")
	ringing.bus = &"Creatures"
	ringing.volume_db = -8.
	add_child(heart)
	heart.stream = preload("res://sound/heart.wav")
	heart.bus = &"Creatures"
	for obj in game.kettle.items:
		obj.contact_monitor = true
		obj.max_contacts_reported = 3
		obj.body_entered.connect(_ingredient_hit.bind(obj))
	reset()

func become(kind: int) -> void:
	if kind==beast: return
	beast = kind as Beast
	shade.hide()
	if bodies[kind]==null:
		bodies[kind] = [Shade,Gazer,Snuffer][kind].new()
		add_child(bodies[kind])
		bodies[kind].stepped.connect(_tread)
	shade = bodies[kind]
	shade.show()
	ice.reparent(shade,false)
	shade.position = Woods.from_point(spot)
	snap = true
	game.hud.options.rename(kind)

func reset() -> void:
	mode = Mode.WAIT
	sees.fill(0.)
	idle.fill(0.)
	for line in crumbs: line.clear()
	scent = 0.
	halt = 0.
	tumbled = 0.
	onward = 6.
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
	tugs.fill(0)
	doomed.fill(false)
	left.fill(0.)
	shut = 0.
	game.hud.faint(0.)
	for body in bodies: if body: body.bite = -1.
	for sound in [tread,roar,heart,mutter,twig,thump,growl,pant,ringing]: sound.stop()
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
		for i in range(1,game.kettle.need):
			var home: Vector3 = game.kettle.items[i].home
			if at.distance_to(Vector2(home.x,home.z))<6.: return false
		return true)
	# The first minute belongs to the forest, not to the hunter.
	if prowling:
		var away := free.filter(func(at: Vector2): return at.y< -18.)
		if away: free = away
	spot = Vector2(routes.nearest(free[rng.randi()%free.size()]))*routes.STEP
	target = spot
	shade.position = Woods.from_point(spot)
	patrol = PATROL.duplicate()
	# On a prowl the whole wide forest belongs to it.
	if prowling:
		for i in Woods.here.sites.size(): patrol.insert(rng.randi()%(patrol.size()+1),Woods.TRACK.size()+i)
	if rng.randi()%2: patrol.reverse()
	index = rng.randi()%patrol.size()
	dice.seed = rng.randi()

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
	stone.position = person.position+Vector3.UP*.85
	stone_age = 0.
	stone_v = aim.normalized()*11.5+Vector3.UP*3.1
	if person==game.player: game.deeds.pebbles += 1
	stone.show()
	recharge = minf(game.omened("pebble",5.),2. if game.kettle.gift(Recipes.Brew.AIM) else 9.)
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
	if game.pair.guest or game.finished or mode==Mode.RETREAT or frozen>0. or tumbled>0.: return false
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
	if beast==Beast.GAZER: return _look(i,dt)
	if beast==Beast.SNUFFER: return _smell(i,dt)
	var flying: bool = not a.is_on_floor() if i==0 else a.flying
	var speed: float = Vector2(a.velocity.x,a.velocity.z).length() if i==0 else a.speed
	var radius := 0.
	if airtime[i]>.18 and not flying: radius = 12.
	airtime[i] = airtime[i]+dt if flying else 0.
	if not flying and speed>1.46:
		steps[i] += dt*speed
		if steps[i]>=1.05:
			steps[i] = 0.
			# Water slows the feet and carries every splash.
			if Woods.wading(a.position): radius = maxf(radius,14.5 if speed>2.3 else 8.5)
			else: radius = maxf(radius,14.5 if speed>3.2 else 3.5)
	else: steps[i] = 0.
	if radius>0. and not game.courtier.favoured(a): hear(a.position,carries(radius))

## The beam finds whoever carries a light. In the dark one has to stand almost
## at its feet, and a mushroom that does not move is a mushroom.
func _look(i: int, dt: float) -> void:
	var a = actors[i]
	var at := Vector2(a.position.x,a.position.z)
	var to := at-spot
	var shining: bool = a.lit if i==0 else a.lamp.visible
	var speed: float = Vector2(a.velocity.x,a.velocity.z).length() if i==0 else a.speed
	var far: float = (SIGHT if shining else DIM)*(Recipes.QUIET if game.kettle.gift(Recipes.Brew.HUSH) else 1.)*(.75+.25*game.rules.hear)*game.omened("hear",1.)*game.happenings.muffle
	var found: bool = a.position.z<EDGE and to.length()<far and a.magic.code!=INVISIBLE and not (a.magic.code==3 and speed<.3) and not game.courtier.favoured(a)
	if found: found = absf(wrapf(atan2(to.x,to.y)-yaw-gaze,-PI,PI))<(1. if mode==Mode.FOLLOW else Gazer.WIDE)
	if found:
		var q := PhysicsRayQueryParameters3D.create(Woods.from_point(spot)+Vector3.UP*3.4,a.position+Vector3.UP*.7,1,[game.player.get_rid()])
		found = get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	sees[i] = clampf(sees[i]+(dt if found else -dt*2.),0.,SURE*1.5)
	if sees[i]>=SURE: hear(a.position,SIGHT+1.)

## Standing still makes a cloud of smell that grows. Walking leaves a trail.
func _smell(i: int, dt: float) -> void:
	var a = actors[i]
	var at := Vector2(a.position.x,a.position.z)
	var speed: float = Vector2(a.velocity.x,a.velocity.z).length() if i==0 else a.speed
	var line: Array = crumbs[i]
	if at.y>EDGE or a.magic.code==INVISIBLE or game.courtier.favoured(a):
		idle[i] = 0.
		return
	idle[i] = maxf(0.,idle[i]-dt*3.) if speed>.6 else idle[i]+dt
	var flying: bool = not a.is_on_floor() if i==0 else a.flying
	# Water and air carry no smell.
	if not flying and not Woods.wading(a.position) and (line.is_empty() or Vector2(line[-1].x,line[-1].y).distance_to(at)>.9): line.append(Vector3(at.x,at.y,clock))
	if idle[i]>LINGER: hear(a.position,carries(minf(STENCH,3.5+(idle[i]-LINGER)*REEK)))

## A nose that has come to the end of a trail needs a rest. Whoever walks on
## gets away.
func _lose_trail(rest: float) -> void:
	whiff = rest
	for line in crumbs: line.clear()

## Once in a while the snout picks up the freshest trail around.
func _track(dt: float) -> void:
	whiff = maxf(0.,whiff-dt)
	scent = maxf(0.,scent-dt)
	if whiff>0. or mode!=Mode.ROAM or sniffed!=null or stunned>0. or focus>0.: return
	whiff = .45
	var best := -1.
	var goal := Vector2.ZERO
	for line in crumbs:
		for k in range(line.size()-1,-1,-1):
			if Vector2(line[k].x,line[k].y).distance_to(spot)>NOSE*(.8+.3*game.rules.hear): continue
			if line[k].z>best:
				best = line[k].z
				var next: Vector3 = line[mini(k+4,line.size()-1)]
				goal = Vector2(next.x,next.y)
			break
	if best<0. or goal.distance_to(spot)<.5: return
	mode = Mode.ROAM
	scent = 1.
	halt = 0.
	_go(goal)

## How far a sound of this size reaches tonight.
func carries(radius: float) -> float:
	return radius*(Recipes.QUIET if game.kettle.gift(Recipes.Brew.HUSH) else 1.)*(1.+.35*game.rage)*game.rules.hear*game.omened("hear",1.)*game.happenings.muffle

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
		if a.bound>out: return a
	return null

## Lying where it was dropped, the hunter is on its way.
func out_cold(a: Node3D) -> bool:
	return prowling and a.bound>0. and a.bound<=FAINT and not a.ghost

## Ice and a push make it drop whoever it holds.
func _drop() -> void:
	for a in actors: if a.bound>out: a.bound = 0.

## One tug at the claws. The host counts, not faster than a hand can tap.
func wriggle(person: Node3D) -> bool:
	var i := actors.find(person)
	if i<0 or person.bound<=out or style==Style.FLING or struggle[i]>(.2 if prowling else 0.): return false
	if prowling:
		# A burst is fine, a hand is no machine, a held macro is not.
		struggle[i] += .07
		tugs[i] += 1
		if tugs[i]>=need: person.bound = 0.
		return true
	if person.bound>_hold()-GRAB: return false
	struggle[i] = .11
	person.bound = maxf(.02,person.bound-TUG)
	return true

func _hold() -> float:
	if not prowling: return HOLD_PAIR if game.pair.connected else HOLD
	return FAINT+grasp()

## Without the time out cold.
func grasp() -> float:
	if not prowling: return _hold()
	if style==Style.FLING: return FLING_AT+.25
	return TEETH_PAIR if game.pair.connected else TEETH

## Shared by solo, host and guest prediction. Empty means the spell may land.
func freeze_error(person: Node3D, aim: Vector3) -> String:
	if frozen>0.: return "Слухач уже скован льдом"
	return _aim_error(person,aim,FREEZE_REACH)

func repel_error(person: Node3D, aim: Vector3) -> String:
	if mode==Mode.RETREAT and captive()==null: return "Слухач и так уходит"
	return _aim_error(person,aim,REPEL_REACH)

func _aim_error(person: Node3D, aim: Vector3, reach: float) -> String:
	if not visible: return "Слухача нет рядом"
	var start := person.position+Vector3.UP*.9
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
	var q := PhysicsRayQueryParameters3D.create(a+Vector3.UP*.8,b+Vector3.UP,1,[game.player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func rescue(person: Node3D, other: Node3D) -> bool:
	if not game.pair.connected or other.bound<=0. or person.bound>0.: return false
	if person.position.distance_to(other.position)>2.65 or not free_path(person.position,other.position): return false
	var cold := out_cold(other)
	other.bound = 0.
	if cold: game.hud.flash("Друг очнулся!" if person==game.player else "Напарник тебя разбудил!" if other==game.player else "Друг очнулся!",1.7)
	else: game.hud.flash("Отбил напарника!" if person==game.player else "Напарник тебя отбил!" if other==game.player else "Напарника отбили!",1.7)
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
			_lose_trail(8.)
			mode = Mode.SEARCH
			memory = sniff+.5
			way.clear()
		if sniff>0.: return
	sniffed = null
	if game.marvels.shield(a): return
	a.magic.apply(0,0.)
	var i := actors.find(a)
	tugs[i] = 0
	catches += 1
	# On a prowl even the last catch can be torn out of the teeth.
	doomed[i] = prowling and a.falls==2
	if not doomed[i]: a.falls += 1
	if a.ghost: _spill_hands(a)
	else: a.bound = _hold()
	if prowling:
		var to := Vector2(a.position.x,a.position.z)-spot
		if to.length()>.05: yaw = atan2(to.x,to.y)
	mode = Mode.RETREAT
	# Time to run: the legs of a mage are short.
	memory = maxf(4.,a.bound)+(3. if prowling else 1.6)
	focus = 0.
	_go(_away())

## Somewhere else, and not across the whole forest.
func _away() -> Vector2:
	if Woods.CORE.has_point(spot) and absf(spot.x)<19.: return Woods.here.retreat[0] if spot.y< -22. else Woods.here.retreat[1]
	var best: Vector2 = Woods.here.retreat[1]
	for p in range(4,Woods.TRACK.size()+Woods.here.sites.size()):
		var at := post(p)
		if at.distance_to(spot)>16. and at.distance_to(spot)<best.distance_to(spot): best = at
	return best

## Stops of the patrol: points of the old track, then the gates of the places.
static func post(p: int) -> Vector2:
	return Woods.TRACK[p] if p<Woods.TRACK.size() else Woods.here.sites[p-Woods.TRACK.size()].gate

## Metres to the nearest mage in the forest, INF when all are in the camp.
func _gap(at: Vector2) -> float:
	var best := INF
	for a in actors:
		if game.pair.here(a) and not a.ghost and a.position.z<EDGE: best = minf(best,at.distance_to(Vector2(a.position.x,a.position.z)))
	return best

func _spill_hands(a: Node3D) -> void:
	var item = game.kettle.owned(a)
	if item and not game.kettle.toss(a,Vector3.BACK,false):
		item.respawn()
		game.kettle.held_changed.emit(a,null)

## Nobody tore this one out in time.
func _perish(i: int) -> void:
	doomed[i] = false
	# The task of the night may have given a life back in the meantime.
	actors[i].falls += 1
	if not actors[i].ghost: return
	actors[i].bound = 0.
	_spill_hands(actors[i])

## The lamps went out: a walk that passes near somebody, not a chase.
func stroll(near: Vector2) -> void:
	if game.pair.guest or frozen>0. or mode not in [Mode.WAIT,Mode.ROAM,Mode.SEARCH]: return
	var stop: Vector2 = Woods.TRACK[4]
	for p in patrol:
		var gap: float = post(p).distance_to(near)
		if gap>3.5 and (stop.distance_to(near)<=3.5 or gap<stop.distance_to(near)): stop = post(p)
	mode = Mode.ROAM
	_go(stop)

func _patrol() -> void:
	mode = Mode.ROAM
	# In a wide forest it keeps to the part where somebody is.
	if prowling:
		for k in patrol.size():
			var gap := _gap(post(patrol[index]))
			if gap<34. or gap==INF and patrol[index]<Woods.TRACK.size(): break
			index = (index+1)%patrol.size()
	var stop: int = patrol[index]
	# In fury every other leg leads to the patrol stop nearest to a mage. On a
	# prowl it only keeps near: a shape between the trunks, not a collision.
	if (game.fury_stage==2 and index%2==0 or prowling and index%3==0):
		var best := INF
		for i in actors.size():
			if not game.pair.here(actors[i]): continue
			var at: Vector3 = actors[i].position
			if at.z>EDGE or actors[i].ghost or actors[i].magic.code==INVISIBLE: continue
			for p in patrol:
				var d: float = post(p).distance_to(Vector2(at.x,at.z))
				if d<best and (d>5.5 or game.fury_stage==2):
					best = d
					stop = p
	# Already there, and a mage in the place behind would wait for ever.
	if prowling and post(stop).distance_to(spot)<3.:
		var others := patrol.filter(func(p): return post(p).distance_to(spot)>8. and post(p).distance_to(spot)<45.)
		if not others.is_empty(): stop = others[index%others.size()]
	_go(post(stop))
	index = (index+1)%patrol.size()

func _physics_process(dt: float) -> void:
	if game.pair.guest or game.finished or game.closing: return
	if sniffed!=null and not game.pair.here(sniffed): sniffed = null
	var hushed: bool = sniffed!=null and mode==Mode.SEARCH and game.gestures.hushing(sniffed)
	if not hushed: memory = maxf(0.,memory-dt)
	clock += dt
	windup = maxf(0.,windup-dt)
	focus = maxf(0.,focus-dt)
	stunned = maxf(0.,stunned-dt)
	recharge = maxf(0.,recharge-dt)
	# One frame after the sniff the grab is decided, then the mage is forgotten.
	if sniffed and sniff<=0.: sniffed = null
	if not hushed: sniff = maxf(0.,sniff-dt)
	flash = maxf(0.,flash-dt)
	for i in actors.size():
		# A trail dries even if nobody is left to walk it.
		if not game.pair.here(actors[i]) or actors[i].ghost: crumbs[i].clear()
		while not crumbs[i].is_empty() and clock-crumbs[i][0].z>TRAIL: crumbs[i].pop_front()
	for i in actors.size(): struggle[i] = maxf(0.,struggle[i]-dt)
	_flight(dt)
	var thawing := frozen>0.
	frozen = maxf(0.,frozen-dt)
	for i in actors.size():
		var a = actors[i]
		if not game.pair.here(a): continue
		a.bound = maxf(0.,a.bound-dt)
		if doomed[i]:
			if a.bound<=0.: doomed[i] = false
			elif a.bound<=out: _perish(i)
		if frozen>0.: continue
		_listen(i,dt)
		if mode==Mode.WAIT and (a.position.z< -13. or game.fury_stage>0): _patrol()
	if frozen>0.: return
	if tumbled>0.:
		tumbled = maxf(0.,tumbled-dt)
		var on := Vector2(sin(yaw),cos(yaw))*dt*3.4
		if tumbled>TUMBLE-.4 and free_path(Woods.from_point(spot),Woods.from_point(spot+on*12.)): spot += on
		if tumbled<=0.:
			mode = Mode.SEARCH
			memory = 2.6
		return
	if mode==Mode.FOLLOW and windup<=0. and rush>.25 and game.slicks.under(spot)>=0: return topple()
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
		_lose_trail(5.)
	if beast==Beast.SNUFFER: _track(dt)
	if mode==Mode.ROAM and way.is_empty(): _patrol()
	_loiter(dt)
	if not way.is_empty():
		var delta := way[0]-spot
		var speed: float = 2.7 if mode==Mode.RETREAT else 1.1+1.15*game.rage
		if mode==Mode.ROAM and prowling and _gap(spot)>LEASH and _gap(spot)<INF: speed = HURRY
		if mode==Mode.ROAM and scent>0.: speed = 1.8+.5*game.rage
		if mode==Mode.ROAM and halt>0.: speed = 0.
		var victim := captive()
		# While they lie in the dark it gallops away.
		if mode==Mode.RETREAT and victim==null and actors.any(out_cold): speed = 4.6
		# First it takes a good hold, then it walks off with the mage.
		if victim: speed = 0. if victim.bound>_hold()-GRAB or style!=Style.DRAG else DRAG
		if victim and style==Style.FLING and victim.bound<_hold()-FLING_AT:
			if doomed[actors.find(victim)]: _perish(actors.find(victim))
			victim.bound = 0.
		if mode==Mode.FOLLOW:
			if windup<=0.: rush = minf(1.,rush+dt*.72)
			speed = (3.95+1.5*rush+.6*game.rage)*game.rules.chase
		if Woods.wet(spot): speed *= WADE
		if delta.length()>.012 and speed>0.: yaw = lerp_angle(yaw,atan2(delta.x,delta.y),1.-exp(-dt*9.))
		if windup<=0. or mode!=Mode.FOLLOW: spot = spot.move_toward(way[0],speed*dt)
		if spot.distance_to(way[0])<.01: way.remove_at(0)
	if mode==Mode.RETREAT or stunned>0.: return
	for a in actors:
		if mode!=Mode.RETREAT and game.pair.here(a): _trap(a)

## The feet of the hunter go one way, the rest another.
func topple() -> void:
	tumbled = TUMBLE
	way.clear()
	focus = 0.
	rush = 0.
	sniffed = null

## A hunter that only walks is a tram. This one stops, turns its head, waits
## for somebody to give themselves away, and goes on.
func _loiter(dt: float) -> void:
	if not prowling or mode!=Mode.ROAM: return
	if _gap(spot)>LEASH and _gap(spot)<INF:
		halt = 0.
		return
	if halt>0.:
		halt -= dt
		yaw += dt*.55*sin(clock*1.7)
		return
	onward -= dt
	if onward<=0.:
		onward = dice.randf_range(4.5,9.)*(1.-.4*game.rage)
		halt = dice.randf_range(1.4,3.2)

## Where the head of the gazer points. From the clock of the night, so every
## computer draws the same beam.
func _gaze(dt: float) -> void:
	var goal: float = [1.,.95,0.,1.5,0.][mode]*sin(game.elapsed*[.5,.75,0.,1.5,0.][mode])
	gaze = lerpf(gaze,goal,1.-exp(-dt*5.))
	shade.gaze = gaze

func _process(dt: float) -> void:
	if game.closing or game.finished: return
	_gaze(dt)
	var where := Woods.from_point(spot)+Vector3.UP*.3*shade.flop
	if tumbled>0. and not shade.floored:
		thump.position = where
		thump.play()
		mutter.stream = preload("res://sound/yelp.wav")
		mutter.pitch_scale = [1.,1.18,.86][beast]
		mutter.position = where
		mutter.play()
		mutter_in = 5.
	shade.floored = tumbled>0.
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
	var tearing: bool = captive()!=null and style==Style.MAUL
	var fleeing: bool = mode==Mode.RETREAT and captive()==null and actors.any(out_cold)
	shade.leaving = mode==Mode.RETREAT and not tearing
	_haul(dt)
	if not ice.visible: shade.sway(dt,mode==Mode.FOLLOW or tearing or fleeing,mode==Mode.SEARCH or mode==Mode.ROAM and shade.gait.speed<.3)
	_teeth(dt)
	inhale.position = where+Vector3.UP*2.
	warning = maxf(0.,warning-dt)
	if mode in [Mode.SEARCH,Mode.FOLLOW] and warning<=0. and frozen<=0. and tumbled<=0.:
		inhale.play()
		warning = 2.9
	var distance := where.distance_to(game.player.position)
	var danger := clampf((11.-distance)/9.,0.,1.)
	game.hud.dim.set_shader_parameter("danger",(.62 if game.player.bound>out else 0. if game.player.bound>0. else danger*.8 if mode==Mode.FOLLOW and tumbled<=0. else 0.) if frozen<=0. else 0.)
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
				elif style==Style.FLING and gripped>FLING_AT-.25: pass
				elif left[0]>out+.1 and not a.ghost and not game.finished: game.journal.count("escapes")
			var last: String = tr("   ·   Ещё раз — и конец") if a.falls==2 and i==0 and not doomed[0] else tr("   ·   Последний шанс!") if doomed[0] and i==0 else ""
			if caught: game.hud.flash((tr(["Он схватил тебя! Жми Пробел   ·   Минус %d с","Он схватил тебя! Жми Пробел   ·   Минус %d с","Он замахивается! Держи шляпу   ·   Минус %d с","Он вцепился в тебя! Жми Пробел   ·   Минус %d с"][style])+last if i==0 else tr("Он тащит напарника! Минус %d с   ·   Догони и нажми E")) % game.rules.cost,2.)
			elif i==0 and style==Style.FLING and gripped>FLING_AT-.25 and not a.ghost and not game.finished:
				a.shove = Vector3(sin(shade.rotation.y),0,cos(shade.rotation.y))*8.+Vector3.UP*5.6
				a.slip = a.SLIP
				game.hud.flash("Он швырнул тебя через кусты!",2.)
			elif i and style==Style.FLING and left[i]>out and not a.ghost: a.mage.slip = 1.
			elif i==0 and left[0]<=out and prowling:
				if not a.ghost: game.hud.flash("Ты очнулся. Он ушёл, но недалеко",2.4)
			elif i==0: game.hud.flash("Ты вырвался! Беги, пока он уходит",1.9)
		left[i] = a.bound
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
	var hands: bool = victim!=null and style!=Style.MAUL
	shade.grip = move_toward(shade.grip,1. if hands else 0.,dt*(4.5 if hands else 3.))
	for i in actors.size(): _let_hang(i,actors[i]==victim and victim!=null)
	if victim==null:
		scrape = .5
		return
	shade.prey = victim.visual.global_position if victim!=game.player else victim.position
	if victim==game.player:
		var lifted := smoothstep(0.,.5,_hold()-victim.bound)
		victim.haul = shade.to_global(Vector3(.42,0.,1.42))
		if style==Style.MAUL: victim.haul = shade.to_global(Vector3(0,0,1.35))
		victim.haul.y = Woods.ground(victim.haul.x,victim.haul.z)+(.95 if style!=Style.SHAKE else 1.05+.22*sin(Time.get_ticks_msec()*.011))*lifted
	scrape -= dt
	if style==Style.MAUL: return
	if scrape<=0. and victim.bound<_hold()-GRAB:
		scrape = .62
		drag.position = victim.position
		drag.pitch_scale = .8+.25*randf()
		drag.play()

func _let_hang(i: int, on: bool) -> void:
	var a = actors[i]
	var body = a.avatar if i==0 else a.mage
	var bitten := on and style==Style.MAUL
	body.dangle = on and not bitten
	body.flipped = on and style==Style.SHAKE
	body.jaws = shade.maw if bitten else null
	if i==0:
		a.hauled = on
		a.mauled = bitten
		a.fainted = out_cold(a)
	else: body.fainted = out_cold(a)

## What the bitten one sees and hears, and the dark afterwards.
func _teeth(dt: float) -> void:
	var victim := captive()
	var tearing: bool = victim!=null and style==Style.MAUL
	if tearing and shade.bite<0.:
		shade.bite = maxf(0.,_hold()-victim.bound)
		shade.bite_for = grasp()
		growl.play(minf(shade.bite,2.))
	elif not tearing and shade.bite>=0.:
		shade.bite = -1.
		growl.stop()
	if tearing:
		growl.position = shade.maw.global_position
		if not growl.playing: growl.play(.4)
		if victim==game.player:
			# The face fills the view, the forest whips around behind it.
			var soft: bool = not game.player.sway_enabled
			var eye: Vector3 = shade.mask.to_global(shade.maw.position+shade.ride) if not soft else shade.to_global(Vector3(.5,1.5,2.5))
			var to: Vector3 = shade.mask.to_global(Vector3(0,.0,.1)) if not soft else shade.to_global(Vector3(0,1.3,1.2))
			var high: Vector3 = (shade.mask.global_basis.y+.35*shade.mask.global_basis.x).normalized() if not soft else Vector3.UP
			game.player.bitten(Transform3D(Basis.IDENTITY,eye).looking_at(to,high),dt*8.)
	var cold := out_cold(game.player)
	if cold and not ringing.playing and shut<.05: ringing.play()
	if not cold and ringing.playing and shut<=.05: ringing.stop()
	var goal := 0.
	if cold:
		var age: float = out-game.player.bound
		goal = 1.-smoothstep(out-1.1,out-.2,age)+.35*maxf(0.,sin((age-out+1.1)*9.))*smoothstep(out-1.1,out-.7,age)*(1.-smoothstep(out-.4,out,age))
	shut = move_toward(shut,clampf(goal,0.,1.),dt*(4.5 if cold else 2.5))
	game.hud.faint(shut)

## The face comes close for a moment before it walks away.
func _leer(i: int) -> void:
	if style==Style.MAUL and not actors[i].ghost:
		shade.position = shade.position.lerp(Woods.from_point(spot),.5)
		return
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
		roar.stream = preload("res://sound/roar.wav") if bound or not prowling else preload("res://sound/screech.wav")
		roar.pitch_scale = (1.06 if bound else 1.)-.16*game.rage
		roar.play()
		hoarse = 6.
	# Hot breath behind the back of whoever runs.
	pant_in -= dt
	if pant_in<=0. and mode==Mode.FOLLOW and windup<=0. and shade.gait.speed>2. and frozen<=0. and tumbled<=0.:
		pant_in = .43
		pant.position = shade.maw.global_position
		pant.pitch_scale = randf_range(.9,1.1)
		pant.play()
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
	# It talks to itself in the dark. Always from where it really is.
	mutter_in -= dt
	if mutter_in<=0. and mode in [Mode.ROAM,Mode.SEARCH] and frozen<=0. and tumbled<=0. and prowling:
		mutter_in = randf_range(5.,11.) if mode==Mode.ROAM else randf_range(2.6,4.5)
		if shade.gait.speed>.6 and randf()<.4:
			twig.position = shade.position
			twig.pitch_scale = randf_range(.85,1.1)
			twig.play()
		else:
			var own: AudioStream = [preload("res://sound/clicks.wav"),preload("res://sound/blink.wav"),preload("res://sound/sniffs.wav")][beast]
			mutter.stream = preload("res://sound/hiss.wav") if mode==Mode.SEARCH and randf()<.5 else own
			mutter.pitch_scale = randf_range(.9,1.08)
			mutter.position = shade.position+Vector3.UP*2.
			mutter.play()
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
	for sound in [tread,roar,heart,mutter,twig,thump,growl,pant,ringing]: sound.stop()
	shut = 0.
	game.hud.faint(0.)
	doomed.fill(false)
	game.player.unease = 0.
	inhale.stop()
	knock.stop()
	game.hud.dim.set_shader_parameter("danger",0.)
	game.hud.alert.hide()
	for i in actors.size():
		actors[i].bound = 0.
		_let_hang(i,false)

func _fight() -> int:
	var i := actors.find(captive())
	return tugs[i]+100*int(doomed[i]) if i>=0 else 0

func append_to(d: PackedFloat32Array) -> void:
	var s := stone.position
	var b := impact.position
	d.append_array(PackedFloat32Array([spot.x,spot.y,yaw,mode+10*int(tumbled>0.),
		recharge,int(stone.visible),s.x,s.y,s.z,flash,b.x,b.y,b.z,catches+1000*_fight(),frozen,game.level+10*game.slicks.seed,game.omen+10*beast]))

func sync(d: PackedFloat32Array,off: int) -> void:
	spot = Vector2(d[off],d[off+1])
	yaw = d[off+2]
	mode = clampi(int(d[off+3])%10,0,4)
	tumbled = float(int(d[off+3])/10)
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
	# With the catches travel the taps against the teeth and the last chance.
	var fight := maxi(int(d[off+13]),0)
	catches = fight%1000
	var held_one := actors.find(captive())
	for i in actors.size():
		tugs[i] = fight/1000%100 if i==held_one else 0
		doomed[i] = i==held_one and fight>=100000
	frozen = clampf(d[off+14],0.,preload("res://magic/enchantment.gd").ICE)
	game.level = clampi(int(d[off+15])%10,0,game.Difficulty.LEVELS.size()-1)
	var omen := clampi(int(d[off+16])%10,0,game.Omens.NIGHTS.size()-1)
	if omen!=game.omen: game.omen = omen
	become(clampi(int(d[off+16])/10,0,2))
	var patch := clampi(int(d[off+15])/10,0,997)
	if patch!=game.slicks.seed: game.slicks.plant(patch)
