extends Node3D
## A small forest thief. It never hurts anyone: it drags an unattended
## ingredient to another hiding place and laughs, which the listener may hear.
## Only the host thinks, a guest plays back the snapshot.
const Woods := preload("res://world/woods.gd")
const Item := preload("res://items/ingredient.gd")
enum Mode { HIDE, SNEAK, CARRY, FLEE }
const WIDTH := 5
const NOTICE := 4.6
const GRAB := 1.35
const SPEED := [0.,2.,3.5,5.]
var game
var mode := Mode.HIDE
var spot := Vector2.ZERO
var yaw := 0.
var way := PackedVector2Array()
var goal := Vector2.ZERO
var prey: Item
## Seconds until the next attempt, or until it gives up what it is doing.
var wait := 0.
var rng := RandomNumberGenerator.new()
var body := preload("res://threat/imp.gd").new()
var loot := MeshInstance3D.new()
var glow := OmniLight3D.new()
var giggle: AudioStreamPlayer3D
var squeak: AudioStreamPlayer3D
var clock := 0.
var seen_mode := Mode.HIDE
var snap := true

func _ready() -> void:
	game = get_parent()
	_build()
	giggle = game.audio._source(preload("res://sound/giggle.wav"),Vector3.ZERO,7.,34.,&"Creatures")
	giggle.volume_db = -9.
	squeak = game.audio._source(preload("res://sound/squeak.wav"),Vector3.ZERO,7.,30.,&"Creatures")
	squeak.volume_db = -9.
	reset(0)

func reset(seed_value: int) -> void:
	rng.seed = seed_value
	mode = Mode.HIDE
	seen_mode = mode
	prey = null
	way.clear()
	wait = rng.randf_range(70.,110.)
	hide()
	giggle.stop()
	squeak.stop()

func _mages() -> Array:
	return game.pair.mages()

func _nearest(p: Vector2) -> float:
	var best := INF
	for mage in _mages():
		if mage.ghost: continue
		best = minf(best,p.distance_to(Vector2(mage.position.x,mage.position.z)))
	return best

func _places() -> Array:
	var all: Array = game.kettle.PLACES[0]+game.kettle.PLACES[1]
	# With a wide recipe the loot goes from one named place to another.
	if game.kettle.recipe: all += Woods.here.sites.map(func(s): return s.at+(s.gate-s.at).normalized()*Woods.Wilds.RING)
	return all

static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

## Free in the forest and unwatched, or in the hands of a mage held by roots.
func _tempting(item: Item) -> bool:
	if item.position.z>-7. and item.state==Item.State.FREE: return false
	if item.state==Item.State.FREE:
		return item.linear_velocity.length()<.3 and _nearest(flat(item.position))>NOTICE+2.5
	return item.state==Item.State.HELD and item.holder in _mages() and item.holder.bound>1.5

func _plan() -> bool:
	var choices: Array = game.kettle.items.filter(_tempting)
	if choices.is_empty(): return false
	prey = choices[rng.randi()%choices.size()]
	var at := flat(prey.holder.position if prey.holder else prey.position)
	var dens := _places().filter(func(p: Vector2): return p.distance_to(at)>6. and p.distance_to(at)<(40. if game.kettle.recipe else 22.) and _nearest(p)>9.)
	if dens.is_empty(): return false
	spot = Vector2(game.hunt.routes.nearest(dens[rng.randi()%dens.size()]))*game.hunt.routes.STEP
	snap = true
	_go(at)
	return not way.is_empty()

func _go(p: Vector2) -> void:
	goal = p
	way = game.hunt.routes.path(spot,p)

func _physics_process(dt: float) -> void:
	if game.pair.guest or game.finished or game.closing: return
	wait = maxf(0.,wait-dt)
	if mode==Mode.HIDE:
		if wait<=0.:
			if _plan():
				mode = Mode.SNEAK
				wait = 25.
			else: wait = 4.
		return
	_walk(dt)
	match mode:
		Mode.SNEAK:
			var held := prey.state==Item.State.HELD
			if not (prey.state==Item.State.FREE or (held and prey.holder in _mages() and prey.holder.bound>0.)) or wait<=0.:
				_flee(false)
			elif not held and _nearest(spot)<NOTICE: _flee(true)
			elif spot.distance_to(flat(prey.holder.position if held else prey.position))<.95: _steal()
			elif way.is_empty(): _flee(false)
		Mode.CARRY:
			prey.position = Woods.from_point(spot)+Vector3.UP*.9
			if _nearest(spot)<GRAB: drop()
			elif way.is_empty() or wait<=0.: _stash()
		Mode.FLEE:
			if way.is_empty() or wait<=0.: _vanish()

func _walk(dt: float) -> void:
	if way.is_empty(): return
	var delta := way[0]-spot
	if delta.length()>.01: yaw = lerp_angle(yaw,atan2(delta.x,delta.y),1.-exp(-dt*12.))
	spot = spot.move_toward(way[0],SPEED[mode]*dt)
	if spot.distance_to(way[0])<.01: way.remove_at(0)

func _steal() -> void:
	var from := prey.holder
	if from:
		prey.holder = null
		prey.state = Item.State.FREE
		game.kettle.held_changed.emit(from,null)
	prey.claim(self)
	prey.stolen = true
	# Any hiding place far enough from here and from the other ingredients.
	var free := _places().filter(func(p: Vector2):
		for other in game.kettle.items:
			if other!=prey and other.state!=Item.State.IN_POT and other.state!=Item.State.ABSENT and flat(other.home).distance_to(p)<5.: return false
		return p.distance_to(spot)>8. and p.distance_to(spot)<(45. if game.kettle.recipe else 26.) and _nearest(p)>7.)
	if free.is_empty(): free = _places()
	_go(free[rng.randi()%free.size()])
	mode = Mode.CARRY
	wait = 20.
	game.hunt.hear(Woods.from_point(spot),11.)

func _stash() -> void:
	prey.home = game.kettle.resting(goal if way.is_empty() else spot)
	prey.respawn()
	prey = null
	_flee(false)

## Startled: by a mage right beside it or by a stone.
func drop() -> void:
	var item := prey
	prey = null
	item.release_at(Woods.from_point(spot)+Vector3.UP*1.1,Vector3(0,2.,0))
	_flee(true)

## A stone or a loud throw landing nearby.
func startle(point: Vector3) -> void:
	if mode==Mode.HIDE or mode==Mode.FLEE or flat(point).distance_to(spot)>3.2: return
	if mode==Mode.CARRY: drop()
	else: _flee(true)

func _flee(scared: bool) -> void:
	prey = null
	mode = Mode.FLEE
	wait = 3.2 if scared else 1.6
	var far := _places()
	far.sort_custom(func(a: Vector2,b: Vector2): return _nearest(a)>_nearest(b))
	_go(far[0])

func _vanish() -> void:
	mode = Mode.HIDE
	# A wide night is long and leaves it more to steal.
	wait = rng.randf_range(70.,110.)*(2.2 if game.kettle.recipe else 1.)

func _process(dt: float) -> void:
	if game.closing: return
	visible = mode!=Mode.HIDE and not game.finished
	if mode!=seen_mode:
		var line := ""
		if mode==Mode.CARRY:
			giggle.position = position+Vector3.UP*.6
			giggle.play()
			line = "Хи-хи! Хапун утащил ингредиент   ·   Q покажет где"
		elif mode==Mode.FLEE and seen_mode==Mode.CARRY:
			line = "Хапун бросил добычу!" if _loose() else "Хапун перепрятал ингредиент   ·   Q покажет где"
			if _loose():
				game.journal.foil()
				game.deeds.foiled += 1
			(squeak if _loose() else giggle).play()
		elif mode==Mode.FLEE and position.distance_to(game.player.position)<8.:
			squeak.play()
			line = "Ты спугнул Хапуна"
		if line and not game.finished: game.hud.flash(line,2.6)
		seen_mode = mode
	if not visible: return
	clock += dt
	var where := Woods.from_point(spot)
	position = position.lerp(where,1. if snap else 1.-exp(-dt*18.))
	rotation.y = lerp_angle(rotation.y,yaw,1. if snap else 1.-exp(-dt*14.))
	snap = false
	giggle.position = position+Vector3.UP*.6
	squeak.position = giggle.position
	# It keeps an eye on a mage nearby, otherwise on what it came for.
	var watched: Vector3 = game.player.position
	if position.distance_to(watched)>9. and not way.is_empty(): watched = Woods.from_point(goal)
	body.animate(dt,mode,global_basis.inverse()*(watched-position))
	loot.visible = mode==Mode.CARRY and loot.mesh!=null
	glow.visible = loot.visible
	if prey and mode==Mode.CARRY and loot.mesh!=prey.art.mesh:
		loot.mesh = prey.art.mesh
		glow.light_color = Item.HUES[prey.sort]
	loot.position.y = 1.36+.03*sin(clock*9.)
	loot.rotation.y = .2*sin(clock*3.)

## True when the loot fell on the ground instead of a new hiding place.
func _loose() -> bool:
	for item in game.kettle.items:
		if item.state==Item.State.FREE and item.tossed and item.position.distance_to(position)<3.5: return true
	return false

func append_to(d: PackedFloat32Array) -> void:
	d.append_array(PackedFloat32Array([spot.x,spot.y,yaw,mode,prey.kind if prey and mode==Mode.CARRY else -1]))

func sync(d: PackedFloat32Array, off: int) -> void:
	var at := Vector2(d[off],d[off+1])
	if mode==Mode.HIDE or at.distance_to(spot)>4.: snap = true
	spot = at
	yaw = d[off+2]
	mode = clampi(int(d[off+3]),0,3)
	var kind := clampi(int(d[off+4]),-1,game.kettle.SLOTS-1)
	prey = game.kettle.items[kind] if kind>=0 else null

func _build() -> void:
	add_child(body)
	add_child(loot)
	loot.material_override = preload("res://world/facets.gd").shared
	loot.scale = Vector3.ONE*1.15
	add_child(glow)
	glow.position.y = 1.5
	glow.omni_range = 3.4
	glow.light_energy = 1.1
