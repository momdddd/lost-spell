extends Node
## Sleeping huts of the witch village. Light wakes them: a burning crystal
## close by makes a hut stir, and after a few seconds it opens its eyes and
## yells for the listener. With the crystal out everybody passes unseen.
## Only the host decides. Bodies are in world/hamlet.gd and read `mood`.
const Woods := preload("res://world/woods.gd")
const INVISIBLE := preload("res://magic/enchantment.gd").INVISIBLE
const WIDTH := 5
const REACH := 6.2
## Seconds of light until a hut is awake, and how long it takes to settle.
const STIR := 2.4
const SETTLE := 5.
const GLARE := 9.
const LOUD := 32.
var game
## 0..1 how close a hut is to waking up, 1..2 awake, going back to sleep.
var mood: Array[float] = [0.,0.,0.,0.,0.]
var warned := false
var groan: AudioStreamPlayer3D
var yell: AudioStreamPlayer3D
var homes: Array:
	get: return Woods.here.get("huts",[])

func _ready() -> void:
	game = get_parent()
	groan = game.audio._source(preload("res://sound/creak.wav"),Vector3.ZERO,7.,28.)
	groan.volume_db = -5.
	yell = game.audio._source(preload("res://sound/roar.wav"),Vector3.ZERO,11.,58.)
	yell.volume_db = -11.
	reset()

func reset() -> void:
	mood.fill(0.)
	warned = false

static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

## Carries a light that a hut can see.
func _shines(mage) -> bool:
	if mage.ghost or mage.magic.code==INVISIBLE: return false
	return mage.lit if mage==game.player else mage.lamp.visible

func _near(mage, i: int) -> bool:
	return flat(mage.position).distance_to(homes[i][0])<REACH

func _physics_process(dt: float) -> void:
	if homes.is_empty() or game.finished or game.closing: return
	if not game.pair.guest:
		var mages: Array = [game.player,game.pair.friend] if game.pair.connected else [game.player]
		for i in homes.size():
			if mood[i]>1.:
				mood[i] -= dt/GLARE
				if mood[i]<=1.: mood[i] = 0.
				continue
			var seen := mages.any(func(m): return _near(m,i) and _shines(m))
			mood[i] = clampf(mood[i]+(dt/STIR if seen else -dt/SETTLE),0.,1.)
			if mood[i]>=1.:
				wake(i)
				game.hunt.hear(Woods.from_point(homes[i][0]),LOUD*game.omened("hear",1.),true)
	_warn()

func wake(i: int) -> void:
	mood[i] = 2.
	yell.position = Woods.from_point(homes[i][0])+Vector3.UP*2.
	yell.pitch_scale = 1.5+.12*i
	yell.play()
	if flat(game.player.position).distance_to(homes[i][0])<16.: game.hud.flash("Дом проснулся и орёт! Слухач уже идёт",3.)

## Only the mage who is at fault hears the boards creak.
func _warn() -> void:
	var worst := -1
	for i in homes.size():
		if mood[i]>.22 and mood[i]<1. and _near(game.player,i) and _shines(game.player): worst = i
	if worst<0:
		if range(homes.size()).all(func(i): return mood[i]<.1): warned = false
		return
	if not groan.playing:
		groan.position = Woods.from_point(homes[worst][0])+Vector3.UP
		groan.pitch_scale = .8+.5*mood[worst]
		groan.play()
	if not warned:
		warned = true
		game.hud.flash("Дом просыпается от света! Погаси кристалл   ·   F",2.6)

func append_to(d: PackedFloat32Array) -> void:
	d.append_array(PackedFloat32Array(mood))

func sync(d: PackedFloat32Array, off: int) -> void:
	for i in WIDTH:
		var now := clampf(d[off+i],0.,2.)
		if now>1. and mood[i]<=1. and i<homes.size(): wake(i)
		mood[i] = now
