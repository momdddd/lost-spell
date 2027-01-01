extends Node3D
## Mushrooms at the trail side that scream when somebody stamps past them.
## Walking softly or a wide berth keeps them asleep. A stone wakes them too,
## which makes every one of them a bait for the listener. Only the host
## decides, a guest reads two bit masks.
const Woods := preload("res://world/woods.gd")
const Batch := preload("res://world/facets.gd")
## Checked by tests/shriekers.gd: free ground, beside the trail, away from loot.
const SPOTS := [
	Vector2(-.3,-7.2),Vector2(-1.4,-10.2),Vector2(-1.5,-13.6),Vector2(-4.8,-13.6),
	Vector2(-7.8,-16.),Vector2(-10.6,-22.8),Vector2(-12.1,-26.9),Vector2(-6.2,-30.3),
	Vector2(6.6,-31.2),Vector2(10.3,-30.6),Vector2(11.2,-27.),Vector2(12.1,-20.3),
	Vector2(8.3,-18.),Vector2(4.5,-13.4),
]
const COUNT := [4,6,8]
const WIDTH := 2
const REACH := 1.3
const LOUD := 24.
const NAP := 30.
const SCREAM := 1.35
var game
## Bit i: a mushroom grows at SPOTS[i] tonight.
var grown := 0
## Bit i: it has screamed and is out of breath.
var spent := 0
var rest := []
var age := []
var caps: Array[Node3D] = []
var mouths: Array[Node3D] = []
var lids: Array[Node3D] = []
var voices: Array[AudioStreamPlayer3D] = []
var clock := 0.
var told := false

func _ready() -> void:
	game = get_parent()
	for i in SPOTS.size():
		rest.append(0.)
		age.append(9.)
		_build(i)
	# Two screams at once are enough for any pair of ears.
	for i in 2:
		var voice: AudioStreamPlayer3D = game.audio._source(preload("res://sound/shriek.wav"),Vector3.ZERO,8.,46.)
		voice.volume_db = -9.
		voices.append(voice)
	plant(0)

## Another handful every night, more on a harder level. They never grow in threes.
func settle(rng: RandomNumberGenerator, amount: int) -> void:
	var order := range(SPOTS.size())
	for i in range(order.size()-1,0,-1):
		var j := rng.randi()%(i+1)
		var kept = order[i]
		order[i] = order[j]
		order[j] = kept
	var mask := 0
	for i in mini(amount,order.size()): mask |= 1<<int(order[i])
	plant(mask)

func plant(mask: int) -> void:
	grown = mask
	spent = 0
	told = false
	rest.fill(0.)
	age.fill(9.)
	for i in SPOTS.size(): caps[i].visible = has(mask,i)
	for voice in voices: voice.stop()

static func has(mask: int, i: int) -> bool:
	return mask & (1<<i)!=0

func _physics_process(dt: float) -> void:
	if game.pair.guest or game.finished or game.closing or grown==0: return
	var mages: Array = [game.player,game.pair.friend] if game.pair.connected else [game.player]
	for i in SPOTS.size():
		if not has(grown,i): continue
		if has(spent,i):
			rest[i] -= dt
			if rest[i]<=0.: spent &= ~(1<<i)
			continue
		for mage in mages:
			if mage.ghost or mage.bound>0.: continue
			var local: bool = mage==game.player
			var speed: float = Vector2(mage.velocity.x,mage.velocity.z).length() if local else mage.speed
			var flying: bool = not mage.is_on_floor() if local else mage.flying
			if flying or speed<=1.9: continue
			if Vector2(mage.position.x,mage.position.z).distance_to(SPOTS[i])<REACH:
				scream(i)
				if local: game.deeds.shrieks += 1
				break

func scream(i: int) -> void:
	if not has(grown,i) or has(spent,i): return
	spent |= 1<<i
	rest[i] = NAP
	_show_scream(i)
	# The listener runs to the mushroom, not to the mage who woke it.
	game.hunt.hear(Woods.from_point(SPOTS[i]),LOUD*game.omened("hear",1.),true)

func _show_scream(i: int) -> void:
	age[i] = 0.
	var voice := voices[0] if not voices[0].playing else voices[1]
	voice.position = Woods.from_point(SPOTS[i])+Vector3.UP*.6
	voice.pitch_scale = .92+.03*(i%6)
	voice.play()
	if game.player.position.distance_to(voice.position)<14.:
		game.hud.flash("Крикун разорался! Уходи, Слухач бежит сюда" if told else "Гриб-крикун! Мимо таких только на Ctrl",2.6)
		told = true

## Stones and thrown ingredients.
func startle(point: Vector3) -> void:
	for i in SPOTS.size():
		if Vector2(point.x,point.z).distance_to(SPOTS[i])<1.7: scream(i)

func _process(dt: float) -> void:
	if grown==0: return
	clock += dt
	for i in SPOTS.size():
		if not caps[i].visible: continue
		age[i] += dt
		var loud := clampf(1.-absf(age[i]-.45)/.75,0.,1.) if age[i]<SCREAM else 0.
		loud = minf(1.,loud*1.9)
		var sleepy := 1. if has(spent,i) else 0.
		var breath := .025*sin(clock*1.6+i)
		caps[i].scale = Vector3(1.-.14*loud+breath,1.+.42*loud-.16*sleepy*(1.-loud)-breath,1.-.14*loud+breath)
		caps[i].rotation.z = .1*loud*sin(clock*47.)
		caps[i].rotation.x = .13*sleepy*(1.-loud)
		mouths[i].scale = Vector3(1.+.5*loud,.22+1.9*loud,1.)
		lids[i].scale.y = .22+1.1*loud

func append_to(d: PackedFloat32Array) -> void:
	d.append_array(PackedFloat32Array([grown,spent]))

func sync(d: PackedFloat32Array, off: int) -> void:
	var limit := 1<<SPOTS.size()
	var mask := clampi(int(d[off]),0,limit-1)
	if mask!=grown: plant(mask)
	var tired := clampi(int(d[off+1]),0,limit-1) & grown
	for i in SPOTS.size():
		if not has(tired,i) or has(spent,i): continue
		_show_scream(i)
		# The host does not say whose boots it were. Ours, when we stamp beside it.
		var p = game.player
		if not p.ghost and Vector2(p.velocity.x,p.velocity.z).length()>1.9 and Vector2(p.position.x,p.position.z).distance_to(SPOTS[i])<REACH+1.: game.deeds.shrieks += 1
	spent = tired

## A pale neck, a violet glowing cap and a small disapproving face.
func _build(i: int) -> void:
	var at := Node3D.new()
	add_child(at)
	at.position = Woods.from_point(SPOTS[i])
	# Faces the trail.
	var near := Vector2.ZERO
	var best := INF
	for k in range(1,Woods.TRACK.size()):
		var p := Geometry2D.get_closest_point_to_segment(SPOTS[i],Woods.TRACK[k-1],Woods.TRACK[k])
		if p.distance_to(SPOTS[i])<best:
			best = p.distance_to(SPOTS[i])
			near = p
	at.rotation.y = atan2(near.x-SPOTS[i].x,near.y-SPOTS[i].y)
	var cap := Node3D.new()
	at.add_child(cap)
	caps.append(cap)
	var skin := Color("d9c6e8")
	var g := Batch.new()
	g.beam(Vector3.DOWN*.05,Vector3.UP*.2,.13,.1,skin,8)
	g.beam(Vector3.UP*.2,Vector3.UP*.44,.1,.13,skin,8)
	g.beam(Vector3.UP*.4,Vector3.UP*.45,.14,.28,Color("b59ad0"),10)
	g.glow = 1.2
	g.beam(Vector3.UP*.45,Vector3.UP*.475,.29,.3,Color("e08aff"),10)
	g.glow = .15
	g.beam(Vector3.UP*.475,Vector3.UP*.6,.3,.2,Color("7a3f9c"),10)
	g.beam(Vector3.UP*.6,Vector3.UP*.68,.2,.04,Color("8f4fb2"),10)
	g.glow = .9
	for k in 6:
		var d := Vector3.RIGHT.rotated(Vector3.UP,k*TAU/6.+.3)
		g.gem(d*.245+Vector3.UP*.55,Vector3(.032,.026,.032),Color("ffc8ff"),5)
	# Two small ones at the foot tell it apart from a plain mushroom.
	g.glow = .5
	for side in [-1.,1.]:
		var p := Vector3(side*.2,0,-.05)
		g.beam(p-Vector3.UP*.04,p+Vector3.UP*.1,.03,.025,skin,6)
		g.beam(p+Vector3.UP*.1,p+Vector3.UP*.16,.075,.02,Color("9a58bd"),7)
	g.bake(cap,"Shrieker")
	g = Batch.new()
	for side in [-1.,1.]: g.gem(Vector3(side*.048,0,0),Vector3(.026,.032,.02),Color("2a1533"),7)
	var lid := g.bake(cap,"Eyes",false)
	lid.position = Vector3(0,.35,.118)
	lids.append(lid)
	g = Batch.new()
	g.gem(Vector3.ZERO,Vector3(.045,.045,.03),Color("3a1028"),8)
	var mouth := g.bake(cap,"Mouth",false)
	mouth.position = Vector3(0,.265,.105)
	mouths.append(mouth)
