extends Node3D
## Mushrooms at the trail side that scream when somebody stamps past them.
## Walking softly or a wide berth keeps them asleep. A stone wakes them too,
## which makes every one of them a bait for the listener. Only the host
## decides, a guest reads two bit masks.
const Woods := preload("res://world/woods.gd")
const Flesh := preload("res://threat/flesh.gd")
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
	for i in SPOTS.size():
		caps[i].visible = has(mask,i)
		caps[i].get_parent().visible = caps[i].visible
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
		# The face slowly follows whoever comes close.
		var to: Vector3 = caps[i].get_parent().to_local(game.player.position)
		var turn := atan2(to.x,to.z) if Vector2(to.x,to.z).length()<6.5 and sleepy==0. else 0.
		caps[i].rotation.y = lerp_angle(caps[i].rotation.y,turn,1.-exp(-dt*2.6))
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
	var flesh := Color("d9c6e8")
	var hide := Flesh.skin(Color("d9a6ff"),.42)
	var g := Flesh.new()
	g.rng.seed = i
	# Roots grip the soil and stay still when the rest screams.
	for k in 7:
		var d := Vector3.RIGHT.rotated(Vector3.UP,k*TAU/7.+.2*sin(k*3.))
		g.tube([d*.06+Vector3.UP*.1,d*.17+Vector3.UP*.05,d*(.27+.05*(k%2)),d*(.36+.06*(k%2))+Vector3.DOWN*.05],[Vector2(.045,.045),Vector2(.035,.035),Vector2(.022,.022),Vector2(.006,.006)],flesh.darkened(.25),6,flesh.darkened(.4))
	g.glow = .35
	for side in [-1.,1.]:
		var p := Vector3(side*.24,0,-.1)
		g.tube([p-Vector3.UP*.04,p+Vector3(side*.01,.06,0),p+Vector3(side*.03,.12,0)],[Vector2(.03,.03),Vector2(.022,.022),Vector2(.028,.028)],flesh,7)
		g.tube([p+Vector3(side*.03,.11,0),p+Vector3(side*.03,.135,0),p+Vector3(side*.035,.19,0)],[Vector2(.08,.08),Vector2(.085,.085),Vector2(.012,.012)],Color("9a58bd"),9,Color("7a3f9c"))
	g.grow(at,"Roots",hide)
	g = Flesh.new()
	g.rng.seed = i+50
	g.tube([Vector3.DOWN*.05,Vector3(0,.08,0),Vector3(0,.2,.01),Vector3(0,.33,.01),Vector3(0,.45,0)],[Vector2(.15,.14),Vector2(.14,.13),Vector2(.105,.105),Vector2(.125,.12),Vector2(.14,.13)],flesh,11,flesh.darkened(.1))
	# A torn skirt below the face.
	for k in 13:
		var d := Vector3.RIGHT.rotated(Vector3.UP,k*TAU/13.)
		g.rag(d*.1+Vector3.UP*.215,d*.19+Vector3.UP*(.1+.025*(k%2)),d.cross(Vector3.UP)*.035,Vector3.UP*.015,flesh.lightened(.25),.002)
	# Gills: thin glowing plates under the cap.
	g.glow = 1.1
	for k in 26:
		var d := Vector3.RIGHT.rotated(Vector3.UP,k*TAU/26.)
		g.quad(d*.12+Vector3.UP*.455,d*.315+Vector3.UP*.475,d*.305+Vector3.UP*.445,d*.14+Vector3.UP*.405,Color("e08aff") if k%2 else Color("a65fd0"))
	g.glow = .12
	g.tube([Vector3.UP*.45,Vector3.UP*.475,Vector3.UP*.52,Vector3.UP*.61,Vector3.UP*.69,Vector3(.01,.735,0)],[Vector2(.28,.28),Vector2(.325,.325),Vector2(.325,.32),Vector2(.24,.24),Vector2(.11,.11),Vector2(.02,.02)],Color("7a3f9c"),13,Color("8f4fb2"))
	g.glow = .9
	for k in 11:
		var a := k*2.4
		var y: float = .51+.17*fmod(k*.618,1.)
		var r := lerpf(.315,.13,(y-.51)/.17)
		g.gem(Vector3(sin(a)*r,y+.008,cos(a)*r),Vector3(.034,.024,.034)*(.7+.5*fmod(k*.37,1.)),Color("ffc8ff"),6)
	# Slime drips from the rim.
	g.glow = .7
	for k in 5:
		var d := Vector3.RIGHT.rotated(Vector3.UP,k*TAU/5.+.5)*.315
		g.beam(d+Vector3.UP*.47,d+Vector3.UP*(.4-.03*(k%3)),.009,.005,Color("d59bff"),5)
		g.gem(d+Vector3.UP*(.39-.03*(k%3)),Vector3(.011,.018,.011),Color("e7c2ff"),5)
	g.glow = 0.
	# Cross eyebrows and cheeks.
	for side in [-1.,1.]:
		g.tube([Vector3(side*.018,.375,.13),Vector3(side*.05,.395,.14),Vector3(side*.095,.41,.11)],[Vector2(.01,.01),Vector2(.015,.013),Vector2(.006,.006)],Color("5b2f74"),6)
		g.gem(Vector3(side*.075,.285,.1),Vector3(.022,.014,.014),Color("e58fb4"),6)
	g.grow(cap,"Shrieker",hide)
	g = Flesh.new()
	g.mottle = .02
	for side in [-1.,1.]:
		g.glow = .6
		g.gem(Vector3(side*.05,0,0),Vector3(.034,.036,.024),Color("fff0c9"),9)
		g.glow = 0.
		g.gem(Vector3(side*.046,-.004,.017),Vector3(.014,.02,.012),Color("2a1533"),7)
	var lid := g.bake(cap,"Eyes",false)
	lid.position = Vector3(0,.345,.122)
	lids.append(lid)
	g = Flesh.new()
	g.mottle = .04
	g.gem(Vector3.ZERO,Vector3(.055,.05,.022),Color("3a1028"),10)
	g.glow = .3
	g.gem(Vector3(0,-.022,.012),Vector3(.03,.016,.018),Color("d8577c"),7)
	g.glow = 0.
	for k in range(-2,3):
		g.claw(Vector3(.017*k,.032-.005*absf(k),.016),Vector3(.017*k,.01,.022),Vector3.ZERO,.008,Color("fff3dc"))
		g.claw(Vector3(.015*k,-.034+.005*absf(k),.016),Vector3(.015*k,-.014,.022),Vector3.ZERO,.007,Color("fff3dc"))
	var mouth := g.bake(cap,"Mouth",false)
	mouth.position = Vector3(0,.262,.118)
	mouths.append(mouth)
