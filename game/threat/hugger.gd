extends Node3D
## A lonely stump. It walks only while nobody looks at it and wants nothing
## but a hug. The hug is the trouble: a hugged mage is slow and the stump hums
## with joy, which the listener hears. Looking back stops it, a long look makes
## it run away in embarrassment. Only the host thinks, a guest plays back the
## snapshot.
const Woods := preload("res://world/woods.gd")
const Batch := preload("res://world/facets.gd")
const Body := preload("res://threat/stump.gd")
const INVISIBLE := preload("res://magic/enchantment.gd").INVISIBLE
enum Mode { STAND, STALK, HUG, SULK }
const WIDTH := 9
## Stumps beside the trail. One of them is not a stump. tests/hugger.gd checks
## the room around them.
var SPOTS: Array:
	get: return Woods.here.stumps
## Chance that it is out tonight, by level.
const CHANCE := [.5,.75,1.]
const SPEED := [1.65,2.,2.25]
## It never enters the camp.
const EDGE := -6.5
## Seconds of peace after a hug or an embarrassment.
const REST := [45.,32.,24.]
const NOTICE := 17.
const LOSE := 25.
## How far a mage sees it, with the crystal and without.
const LIT := 17.
const UNLIT := 7.
const HALF_VIEW := 50.
const TOUCH := .95
const HOPS := 3
const HUG_TIME := 11.
const SHY := 3.
const SHY_REACH := 7.
var game
## Which stump is missing tonight, -1 when it stayed at home.
var home := -1
var mode := Mode.STAND
var spot := Vector2.ZERO
var yaw := 0.
var way := PackedVector2Array()
## The seat of a mage, the same on every computer.
var target := -1
var hops := 0
var seen := false
var iced := 0.
var wait := 0.
var hum := 0.
var shy := 0.
var plan := 0.
var flew := [false,false,false,false,false,false]
var body := Body.new()
var plain: Array[Node3D] = []
var ice: MeshInstance3D
var steps: AudioStreamPlayer3D
var voice: AudioStreamPlayer3D
var seen_mode := Mode.STAND
var was_seen := false
var snap := true
var warned := false
var taught := false
var clock := 0.
var hummed := 0.
const HUM := preload("res://sound/hum.wav")
const POP := preload("res://sound/pop.wav")
const SHY_SOUND := preload("res://sound/shy.wav")

## Another map has other spots.
func place() -> void:
	for at in plain: at.queue_free()
	plain.clear()
	for i in SPOTS.size():
		var at := Body.plain(self,i)
		at.top_level = true
		at.position = Woods.from_point(SPOTS[i])
		at.rotation.y = i*2.3
		plain.append(at)

func _ready() -> void:
	game = get_parent()
	place()
	add_child(body)
	var g := Batch.new()
	g.glow = .5
	for j in 9:
		var a := j*TAU/9.
		var h := .35+.3*absf(sin(j*2.7))
		g.gem(Vector3(cos(a)*.42,h,sin(a)*.42),Vector3(.14,h,.14),Color("bfe8ff") if j%2 else Color("e8f7ff"),5,a)
	ice = g.bake(self,"Ice",false)
	steps = game.audio._source(preload("res://sound/creep.wav"),Vector3.ZERO,5.,20.,&"Creatures")
	steps.volume_db = -9.
	voice = game.audio._source(HUM,Vector3.ZERO,6.,30.,&"Creatures")
	voice.volume_db = -8.
	body.gait.landed.connect(func(foot: int,at: Vector3):
		if foot%2 or mode!=Mode.STALK and mode!=Mode.SULK: return
		steps.position = at
		steps.pitch_scale = randf_range(.88,1.14)
		steps.play())
	reset()

func reset() -> void:
	home = -1
	mode = Mode.STAND
	seen_mode = mode
	target = -1
	hops = 0
	seen = false
	was_seen = false
	iced = 0.
	shy = 0.
	hum = 0.
	way.clear()
	warned = false
	taught = false
	snap = true
	steps.stop()
	voice.stop()
	_mark()
	_show()

## Another stump every night. Out of the listener's sight and not on top of loot.
func settle(rng: RandomNumberGenerator, out: bool) -> void:
	reset()
	var dice := rng.randi()
	if not out: return
	var free := range(1,SPOTS.size()).filter(func(i: int): return SPOTS[i].distance_to(game.hunt.spot)>6.)
	home = free[dice%free.size()]
	spot = Vector2(game.hunt.routes.nearest(SPOTS[home]))*game.hunt.routes.STEP
	yaw = plain[home].rotation.y
	wait = 12.
	_show()

func _show() -> void:
	for i in plain.size(): plain[i].visible = i!=home
	body.visible = home>=0
	ice.visible = home>=0 and iced>0.

func _mages() -> Array:
	return game.pair.mages()

static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

## Somebody worth a hug: alive, visible, in the forest and not held by roots.
func _lovely(mage: Node3D) -> bool:
	return not mage.ghost and mage.bound<=0. and mage.position.z<EDGE and mage.magic.code!=INVISIBLE and not (absi(mage.magic.code)==7) and not game.courtier.courts(mage)

## Is it on the screen of this mage? Trees and darkness hide it.
func _sees(mage: Node3D) -> bool:
	if mage.ghost: return false
	var local: bool = mage==game.player
	var to := spot-flat(mage.position)
	var far := to.length()
	var bright: bool = mage.lit if local else mage.lamp.visible
	if far>(LIT if bright else UNLIT)*game.omened("fog",1.) or far<.05: return false
	var turn: float = mage.rotation.y if local else mage.yaw
	var ahead := Vector2(-sin(turn),-cos(turn))
	if absf(ahead.angle_to(to))>deg_to_rad(HALF_VIEW): return false
	# Either shoulder is enough, half a stump behind a tree is still a stump.
	var side := to.normalized().orthogonal()*.28
	for s: float in [-1.,1.]:
		if game.hunt.free_path(mage.position,Woods.from_point(spot+side*s)): return true
	return false

func _physics_process(dt: float) -> void:
	if home<0 or game.pair.guest or game.finished or game.closing: return
	wait = maxf(0.,wait-dt)
	if iced>0.:
		iced = maxf(0.,iced-dt)
		seen = false
		return
	var mages := _mages()
	if mode==Mode.HUG:
		_hold(dt)
		return
	seen = false
	var stared := false
	for mage in mages:
		if not _sees(mage): continue
		seen = true
		if spot.distance_to(flat(mage.position))<SHY_REACH: stared = true
	if mode==Mode.SULK:
		_walk(dt,3.7)
		if way.is_empty() or wait<=0.: _root(REST[game.level])
		return
	shy = shy+dt if stared and wait<=0. else maxf(0.,shy-dt*.7)
	if shy>=SHY:
		_sulk()
		return
	if seen or wait>0.: return
	# The listener frightens it as well.
	if game.hunt.spot.distance_to(spot)<6. and game.hunt.visible:
		mode = Mode.STAND
		target = -1
		return
	var best := -1
	var near: float = LOSE if mode==Mode.STALK else NOTICE
	for mage in mages:
		if not _lovely(mage): continue
		var far := spot.distance_to(flat(mage.position))
		if far<near:
			near = far
			best = game.pair.seat_of(mage)
	if best<0:
		mode = Mode.STAND
		target = -1
		return
	mode = Mode.STALK
	var dear: Node3D = game.pair.mage(best)
	if best!=target or plan<=0. or way.is_empty():
		way = game.hunt.routes.path(spot,flat(dear.position))
		plan = .4
	target = best
	plan -= dt
	_walk(dt,SPEED[game.level]+.5*game.rage)
	if spot.distance_to(flat(dear.position))<TOUCH and game.hunt.free_path(dear.position,Woods.from_point(spot)): _hug(best)

func _walk(dt: float, speed: float) -> void:
	if way.is_empty(): return
	var delta := way[0]-spot
	if delta.length()>.01: yaw = lerp_angle(yaw,atan2(delta.x,delta.y),1.-exp(-dt*9.))
	var next := spot.move_toward(way[0],speed*dt)
	# It is made of wood and afraid of floating away.
	if next.y>EDGE and next.y>spot.y or Woods.wet(next) and not Woods.wet(spot):
		way.clear()
		return
	spot = next
	if spot.distance_to(way[0])<.01: way.remove_at(0)

func _hug(i: int) -> void:
	mode = Mode.HUG
	target = i
	hops = 0
	wait = HUG_TIME
	hum = 1.5
	flew.fill(true)
	seen = false
	_mark()

func _hold(dt: float) -> void:
	var mage: Node3D = game.pair.mage(target)
	if not game.pair.here(mage):
		_sulk()
		return
	spot = flat(mage.position)
	yaw = (mage.rotation.y if mage==game.player else mage.yaw)+PI
	if mage.ghost or mage.bound>0. or wait<=0. or Woods.wading(mage.position) or mage.position.z>EDGE+2.5:
		release()
		return
	# Every hop shakes it a little looser.
	var up: bool = (not mage.is_on_floor() and mage.velocity.y>2.) if mage==game.player else (mage.flying and mage.vertical>2.)
	if up and not flew[target]:
		hops += 1
		if hops>=HOPS:
			release()
			return
	flew[target] = up
	hum -= dt
	if hum<=0.:
		hum = 2.7
		game.hunt.hear(mage.position,13.*game.rules.hear*game.omened("hear",1.))

func release() -> void:
	if mode!=Mode.HUG: return
	# It lands behind the back it was hanging on.
	var back := spot-Vector2(sin(yaw),cos(yaw))*.9
	spot = Vector2(game.hunt.routes.nearest(back))*game.hunt.routes.STEP
	_sulk()

func _sulk() -> void:
	mode = Mode.SULK
	target = -1
	shy = 0.
	wait = 5.5
	seen = false
	_mark()
	var best := Vector2.ZERO
	var most := -1.
	for p: Vector2 in SPOTS:
		var d := p.distance_to(spot)
		if d<4. or d>20.: continue
		var gap := INF
		for mage in _mages(): gap = minf(gap,p.distance_to(flat(mage.position)))
		if gap>most:
			most = gap
			best = p
	way = game.hunt.routes.path(spot,best)

func _root(time: float) -> void:
	mode = Mode.STAND
	target = -1
	way.clear()
	wait = time
	shy = 0.

## Another mage pulls it off.
func peel(person: Node3D, other: Node3D) -> bool:
	if mode!=Mode.HUG or not other.hugged or person.ghost or person.bound>0.: return false
	if person.position.distance_to(other.position)>2.65 or not game.hunt.free_path(person.position,other.position): return false
	release()
	return true

## A stone or a scream right beside it.
func startle(point: Vector3) -> void:
	if home<0 or iced>0. or mode==Mode.HUG or mode==Mode.SULK: return
	if flat(point).distance_to(spot)<2.6: _sulk()

## Would it look at a dance over there?
func admires(at: Vector3, reach: float) -> bool:
	return home>=0 and iced<=0. and mode in [Mode.STAND,Mode.STALK] and spot.distance_to(flat(at))<reach and game.hunt.free_path(at,Woods.from_point(spot))

## It forgets what it came for, even when nobody looks.
func charm() -> void:
	mode = Mode.STAND
	target = -1
	way.clear()
	wait = 6.

## Can this mage hit it with a spell? Hanging on the back it cannot be missed.
func aimed(person: Node3D, aim: Vector3, reach: float) -> bool:
	if home<0 or iced>0.: return false
	if mode==Mode.HUG: return person.hugged
	var start := person.position+Vector3.UP*1.2
	var end := Woods.from_point(spot)+Vector3.UP*.7
	return start.distance_to(end)<=reach and start.direction_to(end).dot(aim)>.86 and game.hunt.free_path(person.position,Woods.from_point(spot))

func freeze() -> void:
	if mode==Mode.HUG: release()
	_root(20.)
	iced = 8.

func repel(person: Node3D) -> void:
	var dir := (spot-flat(person.position)).normalized()
	if mode==Mode.HUG:
		dir = -Vector2(sin(yaw),cos(yaw))
		release()
	for turn: float in [0.,.5,-.5,1.,-1.]:
		var end: Vector2 = game.hunt._slide(spot,dir.rotated(turn))
		if end.distance_to(spot)>2.:
			spot = end
			break
	_sulk()

func _mark() -> void:
	if game==null: return
	for seat in game.pair.SEATS: game.pair.mage(seat).hugged = mode==Mode.HUG and target==seat

func finish() -> void:
	if mode==Mode.HUG: mode = Mode.STAND
	seen_mode = mode
	home = -1
	_mark()
	_show()
	steps.stop()
	voice.stop()

func _process(dt: float) -> void:
	if home<0 or game.closing: return
	clock += dt
	var p = game.player
	var far: float = position.distance_to(p.position)
	if mode!=seen_mode: _tell(far)
	if seen and not was_seen and mode==Mode.STALK and not taught and far<15. and not p.ghost and not game.finished:
		taught = true
		game.hud.flash("Этот пень стоял не здесь! Он ходит, пока на него не смотрят",3.4)
	was_seen = seen
	if ice.visible!=(iced>0.):
		ice.visible = iced>0.
		if ice.visible: game.audio.chill(position+Vector3.UP)
		if far<16.: game.hud.flash("Пень-Обнимака скован льдом!" if ice.visible else "Лёд на пне треснул",1.8)
	var held := []
	if mode==Mode.HUG: held = _cling(dt)
	else:
		var where := Woods.from_point(spot)
		position = position.lerp(where,1. if snap else 1.-exp(-dt*18.))
		rotation.y = lerp_angle(rotation.y,yaw,1. if snap else 1.-exp(-dt*12.))
	snap = false
	body.animate(dt,mode,seen or iced>0.,global_basis.inverse()*(p.position-position),held)
	voice.position = position+Vector3.UP*.7

## Hangs on the back. Its hands meet in front of the chest, or at the lower
## edge of the view in first person.
func _cling(dt: float) -> Array:
	var p = game.player
	var mine: bool = p.hugged
	var at: Transform3D = p.global_transform if mine else game.pair.mage(target).visual.global_transform
	var turn: float = at.basis.orthonormalized().get_euler().y
	var back := Vector3(sin(turn),0,cos(turn))
	var side := Vector3(cos(turn),0,-sin(turn))
	position = position.lerp(at.origin+back*.46+side*(0. if mine and not p.third else .2)+Vector3.UP*(.1+.03*sin(clock*5.)),1.-exp(-dt*22.))
	rotation.y = lerp_angle(rotation.y,turn+PI,1.-exp(-dt*22.))
	hummed -= dt
	if hummed<=0.:
		hummed = 2.7
		voice.stream = HUM
		voice.pitch_scale = randf_range(.96,1.05)
		voice.play()
	if mine and not p.third:
		var eye: Transform3D = p.view.global_transform
		var sway := .012*sin(clock*6.)
		# Left and right swap, because it looks the same way as the mage.
		return [eye*Vector3(.17,-.27+sway,-.48),eye*Vector3(-.19,-.25-sway,-.5)]
	var chest := at.origin-back*.25+Vector3.UP*.52
	return [chest+side*.15,chest-side*.15]

func _tell(far: float) -> void:
	var old := seen_mode
	seen_mode = mode
	if game.finished: return
	var p = game.player
	var near := far<14.
	match mode:
		Mode.STALK:
			if not warned and near and not p.ghost:
				warned = true
				game.hud.flash("За спиной скрипнуло дерево…",2.4)
		Mode.HUG:
			hummed = 0.
			if p.hugged:
				game.deeds.hugs += 1
				game.hud.flash("Обнимака повис на тебе! Пробел три раза — стряхнуть",3.)
			else: game.hud.flash("Обнимака повис на напарнике! Подойди и нажми E",3.)
		Mode.SULK:
			var hugged := old==Mode.HUG
			voice.stream = POP if hugged else SHY_SOUND
			voice.pitch_scale = 1.
			voice.play()
			if hugged: game.hud.flash("Отцепился! Обиделся и ушёл",2.)
			elif near: game.hud.flash("Пень-Обнимака застеснялся и убежал",2.)

func append_to(d: PackedFloat32Array) -> void:
	d.append_array(PackedFloat32Array([home,spot.x,spot.y,yaw,mode,target,hops,int(seen),iced]))

func sync(d: PackedFloat32Array, off: int) -> void:
	var place := clampi(int(d[off]),-1,SPOTS.size()-1)
	var at := Vector2(d[off+1],d[off+2])
	if place!=home:
		home = place
		snap = true
		_show()
	if at.distance_to(spot)>4.: snap = true
	spot = at
	yaw = d[off+3]
	mode = clampi(int(d[off+4]),0,3)
	target = clampi(int(d[off+5]),-1,game.pair.SEATS-1)
	hops = clampi(int(d[off+6]),0,HOPS)
	seen = d[off+7]>.5
	iced = clampf(d[off+8],0.,8.)
	_mark()
