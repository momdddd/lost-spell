extends Node3D
## A small forest thief. It never hurts anyone: it drags an unattended
## ingredient to another hiding place and laughs, which the listener may hear.
## Only the host thinks, a guest plays back the snapshot.
const Woods := preload("res://world/woods.gd")
const Batch := preload("res://world/facets.gd")
const Item := preload("res://items/ingredient.gd")
enum Mode { HIDE, SNEAK, CARRY, FLEE }
const WIDTH := 5
const NOTICE := 4.6
const GRAB := 1.35
const SPEED := [0.,2.5,4.5,6.4]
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
var body := Node3D.new()
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var eyes: MeshInstance3D
var loot := MeshInstance3D.new()
var glow := OmniLight3D.new()
var giggle: AudioStreamPlayer3D
var squeak: AudioStreamPlayer3D
var stride := 0.
var clock := 0.
var seen_mode := Mode.HIDE
var snap := true

func _ready() -> void:
	game = get_parent()
	_build()
	giggle = game.audio._source(preload("res://sound/giggle.wav"),Vector3.ZERO,7.,34.)
	giggle.volume_db = -9.
	squeak = game.audio._source(preload("res://sound/squeak.wav"),Vector3.ZERO,7.,30.)
	squeak.volume_db = -9.
	reset(0)

func reset(seed_value: int) -> void:
	rng.seed = seed_value
	mode = Mode.HIDE
	seen_mode = mode
	prey = null
	way.clear()
	wait = rng.randf_range(50.,80.)
	hide()
	giggle.stop()
	squeak.stop()

func _mages() -> Array:
	return [game.player,game.pair.friend] if game.pair.connected else [game.player]

func _nearest(p: Vector2) -> float:
	var best := INF
	for mage in _mages():
		if mage.ghost: continue
		best = minf(best,p.distance_to(Vector2(mage.position.x,mage.position.z)))
	return best

func _places() -> Array:
	return game.kettle.PLACES[0]+game.kettle.PLACES[1]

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
	var dens := _places().filter(func(p: Vector2): return p.distance_to(at)>6. and p.distance_to(at)<22. and _nearest(p)>9.)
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
			if other!=prey and other.state!=Item.State.IN_POT and flat(other.home).distance_to(p)<5.: return false
		return p.distance_to(spot)>8. and p.distance_to(spot)<26. and _nearest(p)>7.)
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
	wait = rng.randf_range(40.,70.)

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
	var before := position
	position = position.lerp(where,1. if snap else 1.-exp(-dt*18.))
	rotation.y = lerp_angle(rotation.y,yaw,1. if snap else 1.-exp(-dt*14.))
	var moved := 0. if snap else position.distance_to(before)
	snap = false
	giggle.position = position+Vector3.UP*.6
	squeak.position = giggle.position
	stride += moved*(5.2 if mode==Mode.SNEAK else 3.6)
	var pace := clampf(moved/maxf(dt,.001)/3.,0.,1.)
	body.position.y = .05*absf(sin(stride))*pace
	body.rotation.z = .13*sin(stride)*pace
	body.rotation.x = .2 if mode==Mode.SNEAK else (.02 if mode==Mode.CARRY else .3)
	for i in 2:
		var side := 1. if i else -1.
		legs[i].rotation.x = sin(stride+i*PI)*1.05*pace
		if mode==Mode.SNEAK: arms[i].rotation = Vector3(-1.5+.2*sin(stride+i*PI),0,side*.25)
		elif mode==Mode.CARRY: arms[i].rotation = Vector3(-2.9,0,side*-.28)
		else: arms[i].rotation = Vector3(-2.6+.7*sin(clock*21.+i*2.),0,side*.9)
	eyes.scale.y = .12 if fmod(clock,2.7)<.1 else (1.25 if mode==Mode.FLEE else 1.)
	loot.visible = mode==Mode.CARRY and loot.mesh!=null
	glow.visible = loot.visible
	if prey and mode==Mode.CARRY and loot.mesh!=prey.art.mesh:
		loot.mesh = prey.art.mesh
		glow.light_color = Item.HUES[prey.kind]
	loot.position.y = 1.32+.04*sin(clock*9.)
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
	var kind := clampi(int(d[off+4]),-1,2)
	prey = game.kettle.items[kind] if kind>=0 else null

## Round, hooded in a mushroom cap, all eyes and shoes. Forward is local +Z.
func _build() -> void:
	add_child(body)
	var fur := Color("6b4a3c")
	var pale := Color("e0b98c")
	var cap := Color("b8433f")
	var g := Batch.new()
	g.gem(Vector3(0,.47,0),Vector3(.27,.3,.25),fur,9)
	g.gem(Vector3(0,.43,.09),Vector3(.19,.21,.19),pale,8)
	# The cap slides to the back of the head, so the eyes stay visible from above.
	var brim := Vector3(0,.72,-.1)
	var lean := Vector3(0,.93,-.36).normalized()
	g.beam(brim,brim+lean*.05,.29,.31,Color("f2dcb4"),11)
	g.beam(brim+lean*.05,brim+lean*.17,.31,.22,cap,11)
	g.beam(brim+lean*.17,brim+lean*.27,.22,.05,Color("cf5548"),11)
	for i in 6:
		var spot_dir := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/6.+.3)
		g.gem(brim+lean*.13+spot_dir*.25,Vector3(.05,.04,.05),Color("ffe9c9"),6)
	# Snout, teeth and ears poking out under the cap.
	g.gem(Vector3(0,.5,.28),Vector3(.06,.048,.07),Color("3a2230"),6)
	for side in [-1.,1.]:
		g.beam(Vector3(side*.025,.4,.27),Vector3(side*.025,.33,.28),.022,.016,Color("fff6dd"),4)
		g.beam(Vector3(side*.24,.6,0),Vector3(side*.5,.7,-.06),.085,.004,pale,5)
		g.beam(Vector3(side*.05,.37,.25),Vector3(side*.15,.41,.22),.012,.008,Color("3a2230"),4)
	# A patched sack on the back.
	g.gem(Vector3(0,.48,-.3),Vector3(.22,.25,.2),Color("7c6a3d"),7)
	g.beam(Vector3(0,.68,-.27),Vector3(0,.78,-.3),.05,.09,Color("93804c"),6)
	g.box(Vector3(.06,.5,-.49),Vector3(.13,.12,.02),Color("4f7f76"))
	g.bake(body,"Thief")
	g = Batch.new()
	g.glow = 1.5
	for side in [-1.,1.]:
		g.gem(Vector3(side*.105,0,0),Vector3(.115,.135,.085),Color("fff3b0"),10)
	g.glow = 0.
	for side in [-1.,1.]:
		g.gem(Vector3(side*.095,.02,.07),Vector3(.045,.06,.03),Color("22131d"),7)
	eyes = g.bake(body,"Eyes",false)
	eyes.position = Vector3(0,.72,.2)
	for side in [-1.,1.]:
		var leg := Node3D.new()
		body.add_child(leg)
		leg.position = Vector3(side*.12,.24,0)
		g = Batch.new()
		g.beam(Vector3.ZERO,Vector3.DOWN*.19,.05,.04,fur,6)
		g.gem(Vector3(0,-.2,.06),Vector3(.085,.055,.15),Color("3f6f6a"),7)
		g.bake(leg,"Shoe")
		legs.append(leg)
		var arm := Node3D.new()
		body.add_child(arm)
		arm.position = Vector3(side*.25,.5,.03)
		g = Batch.new()
		g.beam(Vector3.ZERO,Vector3.DOWN*.36,.045,.035,fur,6)
		g.gem(Vector3.DOWN*.4,Vector3(.065,.07,.065),pale,6)
		g.bake(arm,"Paw")
		arms.append(arm)
	body.add_child(loot)
	loot.material_override = Batch.shared
	loot.scale = Vector3.ONE*1.15
	body.add_child(glow)
	glow.position.y = 1.35
	glow.omni_range = 3.4
	glow.light_energy = 1.1
