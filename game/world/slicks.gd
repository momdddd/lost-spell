extends Node3D
## Slippery jacks: greasy mushrooms right on the trail. Whoever runs over them
## sits down, a mage and a hunter alike. A walk is safe, so they are a trap for
## the careless and a weapon for the clever. Every computer plants the same
## patches from one number and watches all feet by itself.
const Woods := preload("res://world/woods.gd")
const Flesh := preload("res://threat/flesh.gd")
const COUNT := 9
## As many again beside the trails around the old middle.
const WIDE := 9
const REACH := .62
const FAST := 3.2
const REST := 14.
var game
## 0 for none.
var seed := 0
var spots: Array[Vector2] = []
var patches: Array[Node3D] = []
var rest := []
var down := [0.,0.,0.,0.,0.,0.]
var fallen := false
var told := false
var voices: Array[AudioStreamPlayer3D] = []

func _ready() -> void:
	game = get_parent()
	for i in 2:
		var voice: AudioStreamPlayer3D = game.audio._source(preload("res://sound/slip.wav"),Vector3.ZERO,7.,30.,&"Creatures")
		voice.volume_db = -6.
		voices.append(voice)

func reset() -> void:
	down.fill(0.)
	rest.fill(0.)
	fallen = false
	told = false

func plant(number: int) -> void:
	seed = number
	for p in patches: p.queue_free()
	patches.clear()
	spots.clear()
	rest.clear()
	if number==0: return
	var rng := RandomNumberGenerator.new()
	rng.seed = number*7919
	var roads := [Woods.TRACK.slice(3)]
	roads.append_array(Woods.here.spurs)
	var wide: Array = Woods.here.wild.slice(0,3)
	for attempt in 800:
		if spots.size()>=COUNT+WIDE: break
		if spots.size()==COUNT or attempt==400: roads = wide
		var road: Array = roads[rng.randi()%roads.size()]
		var k := rng.randi()%(road.size()-1)
		var a: Vector2 = road[k]
		var b: Vector2 = road[k+1]
		var p := a.lerp(b,rng.randf_range(.15,.85))+(b-a).normalized().orthogonal()*rng.randf_range(-.45,.45)
		if not fits(p): continue
		spots.append(p)
		rest.append(0.)
		_build(p,rng)

func fits(p: Vector2) -> bool:
	if p.y> -8.5 or Woods.wet(p) or p.distance_to(Vector2(Woods.BELL.x,Woods.BELL.z))<4.: return false
	if Woods.glade(p)<0.: return false
	for other in spots:
		if other.distance_to(p)<5.: return false
	for side in Woods.here.places:
		for place in side:
			if place.distance_to(p)<1.8: return false
	return true

func _build(p: Vector2, rng: RandomNumberGenerator) -> void:
	var patch := Node3D.new()
	add_child(patch)
	patch.position = Woods.from_point(p)
	patch.rotation.y = rng.randf()*TAU
	var g := Flesh.new()
	g.rng.seed = rng.randi()
	# A puddle of slime that catches every light.
	for i in 12:
		var a := i*TAU/12.
		var b := (i+1)*TAU/12.
		var one := Vector3(cos(a),0,sin(a))*(.5+.09*sin(i*2.7))
		var two := Vector3(cos(b),0,sin(b))*(.5+.09*sin(((i+1)%12)*2.7))
		g.glow = .16
		g.tri(Vector3.UP*.035,one+Vector3.UP*.022,two+Vector3.UP*.022,g.shade_of(Color("8a6a24")))
	for i in 6:
		var a := i*2.4
		var at := Vector3(cos(a),0,sin(a))*(.1+.07*i)
		var h := .07+.035*((i*2)%3)
		var r := .085+.03*((i+1)%3)
		g.glow = 0.
		g.beam(at,at+Vector3.UP*h,.03,.025,Color("e6d08a"),7)
		g.glow = .28
		g.gem(at+Vector3.UP*(h+.02),Vector3(r,.055,r),g.shade_of(Color("b5621f")),9)
		g.glow = 1.3
		g.gem(at+Vector3(-.3*r,h+.062,-.25*r),Vector3(.2*r,.008,.14*r),Color("fff0c2"),5)
	g.bake(patch,"Jacks",false)
	patches.append(patch)

## The patch under these feet, or -1.
func under(p: Vector2) -> int:
	for i in spots.size():
		if rest[i]<=0. and spots[i].distance_to(p)<REACH: return i
	return -1

func squash(i: int) -> void:
	if i<0: return
	rest[i] = REST
	patches[i].scale = Vector3(1.25,.25,1.25)

func _process(dt: float) -> void:
	if game.finished or game.closing: return
	for i in spots.size():
		if rest[i]<=0.: continue
		rest[i] -= dt
		if rest[i]<1.: patches[i].scale = Vector3.ONE.lerp(Vector3(1.25,.25,1.25),maxf(0.,rest[i]))
	var mages: Array = game.hunt.actors
	for i in mages.size():
		down[i] = maxf(0.,down[i]-dt)
		var m = mages[i]
		if not game.pair.here(m) or m.ghost or m.bound>0. or down[i]>0. or m.magic.code!=0: continue
		var air: bool = not m.is_on_floor() if i==0 else m.flying
		var pace: float = Vector2(m.velocity.x,m.velocity.z).length() if i==0 else m.speed
		if air or pace<FAST: continue
		var at := under(Vector2(m.position.x,m.position.z))
		if at<0: continue
		squash(at)
		_fall(i,m)
	var flat: bool = game.hunt.tumbled>0.
	if flat and not fallen: _bow()
	fallen = flat
	if not told and game.player.accepts_input and game.hud.note_left<=0.:
		var p := Vector2(game.player.position.x,game.player.position.z)
		if spots.any(func(s): return s.distance_to(p)<3.4):
			told = true
			game.hud.flash("Маслята! Бегом по ним не пробежишь. Слухач тоже",2.8)

func _fall(i: int, m: Node3D) -> void:
	down[i] = m.SLIP if i==0 else game.player.SLIP
	var voice := voices[0] if not voices[0].playing else voices[1]
	voice.position = m.position
	voice.pitch_scale = randf_range(.94,1.08)
	voice.play()
	if i==0:
		game.drop(false)
		m.slide()
		game.deeds.slips += 1
		game.hud.flash(["Ой!","Мягкая посадка","Никто не видел. Кажется"][game.deeds.slips%3],1.4)
	else: m.mage.slip = 1.
	# The thud is heard, but only by somebody with ears.
	if game.hunt.beast==0: game.hunt.hear(m.position,game.hunt.carries(11.))

## It lies flat. Whoever lured it here may be proud.
func _bow() -> void:
	squash(under(game.hunt.spot))
	if game.player.position.distance_to(game.hunt.shade.position)<14. and not game.player.ghost:
		game.hud.flash("Слухач поскользнулся! Беги, пока он встаёт",2.2)
		game.deeds.tripped += 1
