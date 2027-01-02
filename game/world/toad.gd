extends Node3D
## A bag toad for a mage who plays alone. She sits in the camp, comes along when
## called and keeps one ingredient in her belly, where no thief gets it. The
## price: now and then she burps, and the listener hears that. A finger on the
## lips beside her while she swells makes her swallow it. In a room friends
## carry things, so she stays at home. No dice of the night are thrown here.
const Woods := preload("res://world/woods.gd")
const Gestures := preload("res://world/gestures.gd")
const HOME := Vector2(1.7,3.6)
const REACH := 1.9
## She is content this far from the mage.
const NEAR := 1.6
## Seconds in the forest with a full belly before the first burp of the night,
## between the later ones, and of the warning. The way home is short.
const FIRST := 5.
const EVERY := 16.
const SWELL := 3.4
const HUSHED := 3.5
const LOUD := 13.
const HOP := .36
## The map of free ways ends here. In the camp she hops in the steps of the mage.
const CAMP := -6.
static var introduced := false
var game
var spot := HOME
var yaw := 0.
var follows := false
var wait := FIRST
var swell := 0.
## Seconds of the running hop, 0 on the ground.
var hop := 0.
var pause := 0.
var from := HOME
var to := HOME
var crumbs := PackedVector2Array()
var burps := 0
var land := 0.
var gulp := 0.
var clock := 0.
var body := Node3D.new()
var belly: MeshInstance3D
var legs: Array[Node3D] = []
var lids: Array[Node3D] = []
var cheeks: Array[Node3D] = []
var mouth: Node3D
var glow := OmniLight3D.new()
var words := Label3D.new()
var said := 0.
var voice: AudioStreamPlayer3D
var feet: AudioStreamPlayer3D

func _ready() -> void:
	game = get_parent()
	_build()
	voice = game.audio._source(preload("res://sound/croak.wav"),Vector3.ZERO,6.,30.,&"Creatures")
	feet = game.audio._source(preload("res://sound/plap.wav"),Vector3.ZERO,3.,14.,&"Creatures")
	feet.volume_db = -17.
	reset()

func reset() -> void:
	spot = HOME
	crumbs.clear()
	from = spot
	to = spot
	yaw = -.35
	follows = false
	wait = FIRST
	swell = 0.
	hop = 0.
	pause = 0.
	burps = 0
	land = 0.
	gulp = 0.
	said = 0.
	words.hide()

## Only for those who have nobody else.
func here() -> bool:
	return not game.pair.active

func load_() -> Node:
	return game.kettle.owned(self)

func _near(p: Node3D) -> bool:
	return here() and not game.finished and not p.ghost and p.bound<=0. and p.position.distance_to(position)<=REACH and game.kettle.clear(p,position+Vector3.UP*.35)

## What E would do here, or nothing. An ingredient that lies closer comes first.
func offer(p: Node3D) -> String:
	if not _near(p): return ""
	var full := load_()!=null
	if game.kettle.owned(p): return "" if full or game.kettle.near_pot(p) else "Отдать жабе"
	var other = game.kettle.next_item(p,true)
	if other and other.position.distance_to(p.position)<position.distance_to(p.position): return ""
	return "Забрать у жабы" if full else "Оставить жабу" if follows else "Позвать жабу"

func touch(p: Node3D) -> void:
	var k = game.kettle
	match offer(p):
		"Отдать жабе":
			var item = k.owned(p)
			item.holder = self
			k.held_changed.emit(p,null)
			follows = true
			gulp = 1.
			_speak(preload("res://sound/gulp.wav"),-7.)
			_say("Ам!",1.2)
			game.hud.flash("Предмет у жабы. Раздуется — B, «Тихо!»",3.)
		"Забрать у жабы":
			var item = load_()
			item.holder = p
			k.held_changed.emit(p,item.art.mesh)
			gulp = 1.
			_speak(preload("res://sound/gulp.wav"),-7.)
			_say("Тьфу!",1.2)
		"Позвать жабу":
			follows = true
			_speak(preload("res://sound/croak.wav"),-10.)
			_say("Ква!",1.2)
			game.hud.flash("Жаба-сумка идёт с тобой. Отдай ей предмет",2.6)
		"Оставить жабу":
			follows = false
			_speak(preload("res://sound/croak.wav"),-12.)
			_say("Ква…",1.2)
		_: return
	p.reached = .7

func _physics_process(dt: float) -> void:
	if game.closing or not here(): return
	var p = game.player
	if not introduced and not game.finished and not game.primer.active and not follows and p.position.distance_to(position)<REACH:
		introduced = true
		game.hud.flash("Жаба-сумка носит один предмет, но иногда рыгает",3.)
	_digest(dt)
	_travel(dt)

func _digest(dt: float) -> void:
	if game.finished: swell = 0.
	# An item taken out and put back does not settle the belly.
	if load_()==null or game.finished: return
	var p = game.player
	if swell<=0.:
		# The camp is out of his reach, no need to be polite there.
		if spot.y>game.hunt.EDGE: return
		wait -= dt
		if wait>0.: return
		swell = .001
		_speak(preload("res://sound/gulp.wav"),-9.)
		if p.position.distance_to(position)<12.: game.hud.flash("Жабу раздувает! Подойди: B, «Тихо!»",SWELL)
		return
	swell += dt
	if Gestures.kind_of(p.gesture)==Gestures.Kind.HUSH and p.position.distance_to(position)<HUSHED:
		swell = 0.
		wait = EVERY
		gulp = 1.
		_speak(preload("res://sound/gulp.wav"),-7.)
		_say("Ик.",1.2)
		game.hud.flash("Жаба проглотила отрыжку",1.8)
	elif swell>=SWELL:
		swell = 0.
		wait = EVERY
		burps += 1
		land = 1.
		_speak(preload("res://sound/burp.wav"),-2.)
		_say("Бэ-э-э!",1.8)
		game.hunt.hear(position,game.hunt.carries(LOUD),true)
		game.shriekers.startle(position)
		game.hud.flash("Жаба рыгнула! Это слышно далеко",2.4)

func _travel(dt: float) -> void:
	if hop>0.:
		hop = minf(HOP,hop+dt)
		spot = from.lerp(to,hop/HOP)
		if hop>=HOP:
			hop = 0.
			land = 1.
			feet.pitch_scale = randf_range(.9,1.12)*(.7 if Woods.wet(spot) else 1.)
			feet.volume_db = -11. if Woods.wet(spot) else -17.
			feet.play()
		return
	pause = maxf(0.,pause-dt)
	var at := Vector2(game.player.position.x,game.player.position.z)
	if at.distance_to(spot)<5.: yaw = lerp_angle(yaw,atan2(at.x-spot.x,at.y-spot.y),1.-exp(-dt*4.))
	_remember(at)
	# A dragged mage is no company. She waits where she is.
	if not follows or pause>0. or swell>0. and load_() or game.player.bound>0. or at.distance_to(spot)<NEAR or _scared(): return
	var way := _way(at)
	if way.is_empty(): return
	var far := at.distance_to(spot)
	var left := clampf(.5+far*.28,.9,2.3)
	from = spot
	to = spot
	for q in way:
		var step := to.distance_to(q)
		to = to.move_toward(q,left)
		left -= step
		if left<=0. or to.distance_to(at)<NEAR-.5: break
	if to.distance_to(from)<.05: return
	yaw = atan2(to.x-from.x,to.y-from.y)
	hop = .001
	pause = clampf(.5-far*.06,.03,.35)

func _remember(at: Vector2) -> void:
	if not follows: crumbs.clear()
	elif spot.y<CAMP and at.y<CAMP: crumbs = PackedVector2Array([at])
	elif crumbs.is_empty() or crumbs[-1].distance_to(at)>.45: crumbs.append(at)

func _way(at: Vector2) -> PackedVector2Array:
	if spot.y<CAMP and at.y<CAMP: return game.hunt.routes.path(spot,at)
	# Loops of the mage are cut short.
	for i in range(crumbs.size()-1,-1,-1):
		if crumbs[i].distance_to(spot)<.9:
			crumbs = crumbs.slice(i+1)
			break
	if spot.y<CAMP and not crumbs.is_empty() and crumbs[0].distance_to(spot)>2.: return game.hunt.routes.path(spot,crumbs[0])+crumbs
	return crumbs+PackedVector2Array([at])

## Flat as a pancake while he is close.
func _scared() -> bool:
	return game.hunt.visible and game.hunt.spot.distance_to(spot)<4.5

func _speak(what: AudioStream, db: float) -> void:
	voice.stream = what
	voice.volume_db = db
	voice.pitch_scale = randf_range(.94,1.06)
	voice.play()

func _say(line: String, seconds: float) -> void:
	words.text = line
	words.show()
	said = seconds

func _process(dt: float) -> void:
	visible = here()
	if not visible or game.closing: return
	clock += dt
	land = maxf(0.,land-dt*3.6)
	gulp = maxf(0.,gulp-dt*1.8)
	said -= dt
	if said<=0.: words.hide()
	var t := hop/HOP
	var ground := Woods.from_point(spot)
	# She swims with her eyes above the water.
	if Woods.wet(spot): ground.y = maxf(ground.y,Woods.Maps.WATER-.14)
	position = ground+Vector3.UP*4.*t*(1.-t)*(.16+.14*from.distance_to(to))
	rotation.y = lerp_angle(rotation.y,yaw,1.-exp(-dt*14.))
	voice.position = position
	feet.position = position
	var item = load_()
	var flat := 1. if _scared() and hop==0. else 0.
	var puff := clampf(swell/SWELL,0.,1.) if item else 0.
	var breath := .025*sin(clock*2.4)
	var squash := .24*sin(PI*land)*land
	var tall := 1.+breath+.22*sin(PI*t)-squash
	var want := Vector3(1.+squash*.6+.16*puff,tall*(1.-.42*flat)+.1*puff,1.+squash*.5+.1*puff)
	body.scale = body.scale.lerp(want,1.-exp(-dt*22.))
	body.rotation.x = -.5*cos(PI*t) if hop>0. else lerpf(body.rotation.x,0.,1.-exp(-dt*14.))
	body.position.x = .012*sin(clock*48.)*puff
	var full := 1. if item else 0.
	belly.scale = belly.scale.lerp(Vector3.ONE*(1.+.2*full+.12*puff+.15*sin(PI*gulp)),1.-exp(-dt*9.))
	for c in cheeks: c.scale = Vector3.ONE*(.55+.9*puff+.25*sin(PI*gulp))
	mouth.scale.y = lerpf(mouth.scale.y,1.+7.*maxf(sin(PI*gulp),land if swell==0. and words.visible and words.text=="Бэ-э-э!" else 0.),1.-exp(-dt*20.))
	# Back legs stretch in the air.
	for i in 2: legs[i].rotation.x = lerpf(legs[i].rotation.x,1.25 if t>0. and t<.75 else 0.,1.-exp(-dt*20.))
	var blink := 1. if fmod(clock,3.7)<.13 or flat>0. else .0
	for l in lids: l.scale.y = lerpf(l.scale.y,maxf(.05,blink),1.-exp(-dt*26.))
	glow.visible = item!=null
	if item:
		glow.light_color = item.HUES[item.kind]
		glow.light_energy = .55+.12*sin(clock*2.)+.5*puff-.45*flat

func _build() -> void:
	add_child(body)
	var skin := Color("6f9a4a")
	var pale := Color("e3dca0")
	var g: Variant = _new()
	# A barrel lying down, from the tail to the lips.
	var rings := [[-.34,.2,.05],[-.25,.23,.18],[-.08,.26,.245],[.1,.3,.225],[.25,.33,.16],[.31,.33,.07]]
	for i in 5:
		var a: Array = rings[i]
		var b: Array = rings[i+1]
		g.beam(Vector3(0,a[1],a[0]),Vector3(0,b[1],b[0]),a[2],b[2],skin.lightened(.02*i),12)
	for i in 9: g.gem(Vector3(.15*sin(i*2.4),.26+.245*cos(.15*sin(i*2.4)*6.)*.86,-.14+.11*cos(i*2.4)),Vector3.ONE*(.018+.007*(i%3)),skin.darkened(.3),5)
	# A strap with a buckle: a bag has to look like one.
	g.beam(Vector3(0,.258,-.085),Vector3(0,.266,-.035),.253,.251,Color("7a4a2c"),12)
	g.box(Vector3(0,.515,-.06),Vector3(.07,.03,.07),Color("e9bd5f"))
	for side in [-1.,1.]:
		g.gem(Vector3(side*.12,.45,.14),Vector3(.075,.075,.075),skin.lightened(.1),8)
		# Front legs.
		g.beam(Vector3(side*.17,.2,.14),Vector3(side*.22,.03,.22),.05,.035,skin,7)
		for k in 3: g.gem(Vector3(side*.22+.04*(k-1),.018,.27),Vector3(.018,.014,.04),pale.darkened(.15),5)
	g.bake(body,"Toad")
	g = _new()
	g.glow = .55
	for side in [-1.,1.]:
		g.gem(Vector3(side*.13,.465,.19),Vector3(.052,.052,.04),Color("ffd97a"),9)
	g.bake(body,"Eyes",false)
	g = _new()
	for side in [-1.,1.]: g.box(Vector3(side*.133,.465,.226),Vector3(.06,.018,.014),Color("20160f"))
	g.bake(body,"Pupils",false)
	g = _new()
	g.gem(Vector3.ZERO,Vector3(.2,.15,.2),pale,10)
	belly = g.bake(body,"Belly")
	belly.position = Vector3(0,.2,.09)
	for side in [-1.,1.]:
		var lid := Node3D.new()
		body.add_child(lid)
		lid.position = Vector3(side*.13,.53,.19)
		g = _new()
		g.gem(Vector3(0,-.062,.006),Vector3(.062,.062,.052),skin.darkened(.12),8)
		g.bake(lid,"Lid",false)
		lids.append(lid)
		var cheek := Node3D.new()
		body.add_child(cheek)
		cheek.position = Vector3(side*.16,.3,.2)
		g = _new()
		g.gem(Vector3.ZERO,Vector3(.1,.1,.1),Color("f0c98c"),8)
		g.bake(cheek,"Cheek",false)
		cheeks.append(cheek)
		var leg := Node3D.new()
		body.add_child(leg)
		leg.position = Vector3(side*.2,.16,-.14)
		g = _new()
		g.gem(Vector3(side*.05,0,.02),Vector3(.085,.12,.15),skin.darkened(.06),8)
		g.beam(Vector3(side*.07,-.07,-.08),Vector3(side*.1,-.14,.1),.04,.03,skin,6)
		for k in 3: g.gem(Vector3(side*.1+.045*(k-1),-.144,.16),Vector3(.02,.013,.05),pale.darkened(.15),5)
		g.bake(leg,"Leg")
		legs.append(leg)
	mouth = Node3D.new()
	body.add_child(mouth)
	mouth.position = Vector3(0,.335,.315)
	g = _new()
	g.box(Vector3.ZERO,Vector3(.24,.016,.02),Color("4a1f22"))
	g.bake(mouth,"Mouth",false)
	glow.omni_range = 1.9
	glow.position = Vector3(0,.35,.25)
	add_child(glow)
	words.position.y = .95
	words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	words.font_size = 44
	words.pixel_size = .004
	words.outline_size = 12
	words.modulate = Color("e9f3b4")
	words.outline_modulate = Color("0b1a20")
	words.hide()
	add_child(words)

static func _new() -> Object:
	return preload("res://world/facets.gd").new()
