extends Node3D
## Bowscrape, a lanky forest dandy with a bucket for a hat. He steps out to a
## mage, shows a gesture from the wheel and waits for the same one. Answered,
## he bows and for a while nobody hears the steps around him. Ignored, he
## claps, and the listener comes to the clapping. He never touches anybody.
## Only the host thinks, a guest plays back the snapshot.
const Woods := preload("res://world/woods.gd")
const Batch := preload("res://world/facets.gd")
const Body := preload("res://threat/dandy.gd")
const Gestures := preload("res://world/gestures.gd")
const Magic := preload("res://magic/enchantment.gd")
enum Mode { AWAY, COME, ASK, BOW, HUFF, GO }
## Why he leaves. Travels in the place of the question.
enum Why { NOTHING, DARK, MUSHROOM, LISTENER, STONE, HURT }
const WIDTH := 8
const CHANCE := [.5,.65,.8]
const PATIENCE := [14.,11.,9.]
const VISITS := [1,2,3]
const REST := [120.,90.,70.]
const WALK := 2.6
const LEAVE := 3.4
const EDGE := -7.
## With the crystal, which shines through any fog, and without it.
const SIGHT := 14.
const BLIND := 2.
const TALK := 3.2
const PARDON := 7.
const ANSWER := 6.
const THANKS := 5.
const CLAP := 20.
## His polite silence covers the noise of the right answer itself.
const COVER := 3.5
var game
## Is he out tonight, and how many calls are left.
var out := false
var visits := 0
var mode := Mode.AWAY
var spot := Vector2.ZERO
var yaw := 0.
var target := -1
var ask := 0
var left := 0.
var iced := 0.
var age := 0.
var rest := 0.
var blind := 0.
var plan := 0.
var asked := 0
var before := -1
var claps := 0
var way := PackedVector2Array()
var gift := [0.,0.,0.,0.,0.,0.]
var shown := [0,0,0,0,0,0]
var body := Body.new()
var ice: MeshInstance3D
var mouth: AudioStreamPlayer3D
var steps: AudioStreamPlayer3D
var gloves: AudioStreamPlayer3D
## Seen and heard on this computer.
var seen_mode := Mode.AWAY
var seen_ask := 0
var seen_left := 0.
var told := false
var snap := true
var cough := 0.
var clapped := 0
## Host: who has just answered, and for how long that is not heard.
var polite_seat := -1
var cover := 0.
var show_age := 0.
var soft := 0.
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	game = get_parent()
	add_child(body)
	var g := Batch.new()
	g.glow = .5
	for j in 11:
		var a := j*TAU/11.
		var h := .6+.5*absf(sin(j*2.7))
		g.gem(Vector3(cos(a)*.36,h,sin(a)*.36),Vector3(.13,h,.13),Color("bfe8ff") if j%2 else Color("e8f7ff"),5,a)
	ice = g.bake(self,"Ice",false)
	mouth = game.audio._source(preload("res://sound/ahem.wav"),Vector3.ZERO,7.,26.,&"Creatures")
	steps = game.audio._source(preload("res://sound/boot.wav"),Vector3.ZERO,5.,18.,&"Creatures")
	steps.volume_db = -10.
	gloves = game.audio._source(preload("res://sound/gloves.wav"),Vector3.ZERO,10.,45.,&"Creatures")
	body.gait.landed.connect(func(_foot: int,at: Vector3):
		if mode==Mode.AWAY: return
		steps.position = at
		steps.pitch_scale = randf_range(.9,1.12)
		steps.play())
	reset()

func reset() -> void:
	out = false
	visits = 0
	rest = 0.
	before = -1
	gift.fill(0.)
	cover = 0.
	shown.fill(0)
	told = false
	soft = 0.
	_vanish()

func _vanish() -> void:
	mode = Mode.AWAY
	seen_mode = mode
	target = -1
	ask = 0
	left = 0.
	iced = 0.
	way.clear()
	snap = true
	hide()
	for sound in [mouth,steps,gloves]: if sound: sound.stop()

func settle(dice: int, comes: bool) -> void:
	reset()
	rng.seed = dice
	out = comes
	visits = mini(3,VISITS[game.level]+(1 if game.pair.mages().size()>=4 else 0))
	rest = rng.randf_range(80.,130.)

func finish() -> void:
	out = false
	gift.fill(0.)
	soft = 0.
	_vanish()

static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

## The steps of a pleased mage are not heard, asked by the listener.
func favoured(mage: Node3D) -> bool:
	var seat: int = game.pair.seat_of(mage)
	return seat>=0 and gift[seat]>0.

func courts(mage: Node3D) -> bool:
	return mode in [Mode.COME,Mode.ASK] and target>=0 and game.pair.seat_of(mage)==target

## The noisy gestures are asked for by himself, so they call nobody.
func covers(mage: Node3D) -> bool:
	return cover>0. and game.pair.seat_of(mage)==polite_seat

func _asks() -> bool:
	return ask>0 and mode in [Mode.ASK,Mode.COME]

## Would the listener miss this gesture? Somebody may answer from six metres.
func _safe(kind: int, spare: float) -> bool:
	var heard: float = Gestures.LIST[kind].heard
	if heard<=0.: return true
	var near: float = game.hunt.spot.distance_to(spot)
	for m in game.pair.mages():
		if spot.distance_to(flat(m.position))<ANSWER+1.: near = minf(near,game.hunt.spot.distance_to(flat(m.position)))
	return near>game.hunt.carries(heard)+spare

## Is this mage close enough to read the question on the screen?
func wish(mage: Node3D) -> int:
	return ask if _asks() and iced<=0. and spot.distance_to(flat(mage.position))<PARDON+1. else 0

func _fit(mage: Node3D) -> bool:
	return not mage.ghost and mage.bound<=0. and not mage.hugged and mage.position.z<EDGE-1. and not Woods.wading(mage.position)

func _notices(mage: Node3D) -> bool:
	if mage.magic.code==Magic.INVISIBLE: return false
	var far := spot.distance_to(flat(mage.position))
	# When every crystal is out he goes by the rustle of the coat.
	if game.omened("dark",false): return far<SIGHT+3.
	var bright: bool = mage.lit if mage==game.player else mage.lamp.visible
	return far<(SIGHT if bright else BLIND)

## Would somebody see him appear or vanish here?
func _watched(p: Vector2) -> bool:
	for m in game.pair.mages():
		var to := p-flat(m.position)
		if to.length()<9.: return true
		if to.length()>26.: continue
		var turn: float = m.rotation.y if m==game.player else m.yaw
		if absf(Vector2(-sin(turn),-cos(turn)).angle_to(to))<1.12 and (game.hunt.free_path(m.position,Woods.from_point(p)) or game.hunt.free_path(m.position+Vector3.UP*.5,Woods.from_point(p)+Vector3.UP*1.5)): return true
	return false

func _physics_process(dt: float) -> void:
	if game.pair.guest or game.finished or game.closing: return
	for i in 6: gift[i] = maxf(0.,gift[i]-dt)
	cover = maxf(0.,cover-dt)
	var answers := _answers()
	if not out and mode==Mode.AWAY: return
	age += dt
	if iced>0.:
		iced = maxf(0.,iced-dt)
		if iced==0.: _leave(Why.HURT)
		return
	match mode:
		Mode.AWAY: _plan_visit(dt)
		Mode.COME: _come(dt,answers)
		Mode.ASK: _wait(dt,answers)
		Mode.BOW:
			if age>=1.9:
				for m in game.pair.mages():
					if not m.ghost and spot.distance_to(flat(m.position))<ANSWER: gift[game.pair.seat_of(m)] = THANKS
				_leave()
		Mode.HUFF:
			if claps<Body.CLAPS.size() and age>=Body.CLAPS[claps]:
				claps += 1
				game.hunt.hear(Woods.from_point(spot),CLAP*game.rules.hear*game.omened("hear",1.),true)
			if age>=3.2 or game.hunt.spot.distance_to(spot)<4.: _leave()
		Mode.GO:
			_walk(dt,LEAVE)
			var gap := INF
			for m in game.pair.mages(): gap = minf(gap,spot.distance_to(flat(m.position)))
			if gap>24. or (gap>14. or age>20.) and not _watched(spot) or age>32.:
				_vanish()
				rest = REST[game.level]
			elif way.is_empty(): _flee()

## Gestures that have just begun, [mage, kind]. A gesture held since before the
## question is no answer.
func _answers() -> Array:
	var fresh := []
	for seat in game.pair.SEATS:
		var m: Node3D = game.pair.mage(seat)
		var now: int = Gestures.kind_of(m.gesture) if game.pair.here(m) else 0
		if now and now!=shown[seat]: fresh.append([m,now])
		shown[seat] = now
	return fresh

func _plan_visit(dt: float) -> void:
	rest = maxf(0.,rest-dt)
	if rest>0. or visits<=0: return
	# Another look in four seconds.
	rest = 4.
	var h = game.hunt
	if game.fitting.visible or game.remaining<90. or game.happenings.kind or h.mode not in [h.Mode.WAIT,h.Mode.ROAM]: return
	if game.hugger.home>=0 and game.hugger.mode in [game.hugger.Mode.STALK,game.hugger.Mode.HUG]: return
	var dear: Array = game.pair.mages().filter(func(m): return _fit(m) and m.magic.code==0 and h.spot.distance_to(flat(m.position))>12.)
	if dear.size()>1: dear = dear.filter(func(m): return game.pair.seat_of(m)!=before)
	if dear.is_empty(): return
	var mage: Node3D = dear[rng.randi()%dear.size()]
	var at := flat(mage.position)
	var places: Array = game.happenings._trail_points(at,11.,17.).filter(func(p): return p[0].y<EDGE-1. and h.spot.distance_to(p[0])>10. and not _watched(p[0]))
	if places.is_empty(): return
	spot = places[rng.randi()%places.size()][0]
	if not _notices(mage) and not game.omened("dark",false): return
	target = game.pair.seat_of(mage)
	before = target
	visits -= 1
	asked = 0
	left = 0.
	blind = 0.
	plan = 0.
	yaw = atan2(at.x-spot.x,at.y-spot.y)
	_enter(Mode.COME)

func _enter(next: Mode) -> void:
	mode = next
	age = 0.
	claps = 0
	if next!=Mode.ASK and next!=Mode.COME: ask = 0

func _leave(why := Why.NOTHING) -> void:
	_enter(Mode.GO)
	ask = why
	target = -1
	_flee()

## Somewhere along the trail where nobody is.
func _flee() -> void:
	var best := spot
	var most := -1.
	for p in game.happenings._trail_points(spot,9.,26.):
		if p[0].y>EDGE-1.: continue
		var gap: float = game.hunt.spot.distance_to(p[0])*.5
		for m in game.pair.mages(): gap = minf(gap,p[0].distance_to(flat(m.position)))
		if gap>most:
			most = gap
			best = p[0]
	way = game.hunt.routes.path(spot,best)

## True when the meeting is off.
func _spoiled(mage: Node3D, dt: float) -> bool:
	if not game.pair.here(mage) or not _fit(mage) and not (mode==Mode.ASK and Woods.wading(mage.position)):
		_leave()
		return true
	if absi(mage.magic.code)==3 or mage.magic.code==-Magic.INVISIBLE:
		_leave(Why.MUSHROOM if absi(mage.magic.code)==3 else Why.NOTHING)
		return true
	var h = game.hunt
	if h.spot.distance_to(spot)<(14. if h.mode==h.Mode.FOLLOW else 9.):
		_leave(Why.LISTENER)
		return true
	# Never let a mage give themselves away for the sake of manners.
	if _asks() and not _safe(ask,1.):
		_leave(Why.LISTENER)
		return true
	blind = 0. if _notices(mage) else blind+dt
	if blind>1.5:
		_leave(Why.DARK)
		return true
	return false

func _come(dt: float, answers: Array) -> void:
	var mage: Node3D = game.pair.mage(target)
	if _spoiled(mage,dt): return
	# An old question goes on burning while he catches up.
	if ask:
		if _judged(answers,mage): return
		left -= dt
		if left<=0.:
			_judge(mage)
			return
	if age>20.:
		_leave()
		return
	var at := flat(mage.position)
	if spot.distance_to(at)<TALK and game.hunt.free_path(mage.position,Woods.from_point(spot)):
		_enter(Mode.ASK)
		if ask==0: _question()
		return
	plan -= dt
	if plan<=0. or way.is_empty():
		way = game.hunt.routes.path(spot,at)
		plan = .4
	_walk(dt,WALK)

## The first one ever is the finger on the lips, a tap on B is enough for it.
func _question() -> void:
	var can := [Gestures.Kind.HUSH,Gestures.Kind.POINT,Gestures.Kind.HARK]
	for loud in [Gestures.Kind.CALL,Gestures.Kind.DANCE]:
		if _safe(loud,4.): can.append(loud)
	can.erase(ask)
	var novice: bool = game.journal.bows==0 and asked==0
	ask = Gestures.Kind.HUSH if novice else can[rng.randi()%can.size()]
	left = PATIENCE[game.level]*(1.5 if novice else 1.)
	asked += 1

func _wait(dt: float, answers: Array) -> void:
	var mage: Node3D = game.pair.mage(target)
	if _spoiled(mage,dt): return
	var at := flat(mage.position)
	yaw = lerp_angle(yaw,atan2(at.x-spot.x,at.y-spot.y),1.-exp(-dt*7.))
	if _judged(answers,mage): return
	# He is too curious about a flying mage to count the seconds.
	if absi(mage.magic.code)!=1: left -= dt
	if left<=0.: _judge(mage)
	elif spot.distance_to(at)>5.: _enter(Mode.COME)

## True when somebody has answered, one way or the other.
func _judged(answers: Array, mage: Node3D) -> bool:
	for a in answers:
		var far := spot.distance_to(flat(a[0].position))
		if a[1]==Gestures.Kind.TEASE and far<8.:
			# The rude one is whoever did it, not the one he asked.
			target = game.pair.seat_of(a[0])
			_enter(Mode.HUFF)
			return true
		if far>ANSWER or not game.hunt.free_path(a[0].position,Woods.from_point(spot)): continue
		if a[1]==ask:
			polite_seat = game.pair.seat_of(a[0])
			cover = COVER
			if game.level==2 and asked<2: _question()
			else: _enter(Mode.BOW)
			return true
		# Friends may chat with each other, only the one he asked is tested.
		if a[0]==mage: left -= 2.
	return false

func _judge(mage: Node3D) -> void:
	if spot.distance_to(flat(mage.position))<PARDON: _enter(Mode.HUFF)
	else: _leave()

func _walk(dt: float, speed: float) -> void:
	if way.is_empty(): return
	var delta := way[0]-spot
	if delta.length()>.01: yaw = lerp_angle(yaw,atan2(delta.x,delta.y),1.-exp(-dt*8.))
	var next := spot.move_toward(way[0],speed*dt*(.8 if Woods.wet(spot) else 1.))
	if next.y>EDGE and next.y>spot.y:
		way.clear()
		return
	spot = next
	if spot.distance_to(way[0])<.01: way.remove_at(0)

## A stone, a scream or a ghost beside him is more interesting than manners.
func startle(point: Vector3) -> void:
	if mode in [Mode.COME,Mode.ASK] and iced<=0. and flat(point).distance_to(spot)<3.: _leave(Why.STONE)

func aimed(person: Node3D, aim: Vector3, reach: float) -> bool:
	if mode==Mode.AWAY or iced>0.: return false
	var start := person.position+Vector3.UP*1.2
	var end := Woods.from_point(spot)+Vector3.UP*1.4
	return start.distance_to(end)<=reach and start.direction_to(end).dot(aim)>.86 and game.hunt.free_path(person.position,Woods.from_point(spot))

func freeze() -> void:
	iced = 8.
	target = -1

func repel(person: Node3D) -> void:
	var dir := (spot-flat(person.position)).normalized()
	for turn: float in [0.,.5,-.5,1.,-1.]:
		var end: Vector2 = game.hunt._slide(spot,dir.rotated(turn))
		if end.distance_to(spot)>2.:
			spot = end
			break
	_leave(Why.HURT)

func _process(dt: float) -> void:
	if game.closing: return
	if soft>0.:
		soft -= dt
		if soft<=0. and not game.finished: game.hud.flash("Шаги снова слышно",1.6)
	var p = game.player
	var far: float = spot.distance_to(flat(p.position))
	if mode!=seen_mode or ask!=seen_ask: _tell(far)
	elif _asks() and left<seen_left-1.5 and left>0.:
		body.no = .8
		_speak(preload("res://sound/tuttut.wav"),-8.)
		if target==game.pair.me and not game.finished: game.hud.flash("Не тот жест! Он качает головой",1.5)
	seen_left = left
	visible = mode!=Mode.AWAY
	if not visible: return
	if iced<=0.: show_age += dt
	var where := Woods.from_point(spot)
	position = position.lerp(where,1. if snap else 1.-exp(-dt*16.))
	rotation.y = lerp_angle(rotation.y,yaw,1. if snap else 1.-exp(-dt*11.))
	snap = false
	if ice.visible!=(iced>0.):
		ice.visible = iced>0.
		if ice.visible: game.audio.chill(position+Vector3.UP)
		if far<16. and ice.visible: game.hud.flash("Расшаркун скован льдом!",1.8)
	var eyes: Node3D = game.pair.mage(target) if target>=0 else p
	body.animate(dt,mode,ask,iced>0.,global_basis.inverse()*(eyes.position-position))
	for sound in [mouth,gloves]: sound.position = position+Vector3.UP*2.
	if mode==Mode.COME and iced<=0.:
		cough -= dt
		if cough<=0.:
			cough = randf_range(4.5,6.5)
			_speak(preload("res://sound/ahem.wav"),-5.)
	if mode==Mode.HUFF and iced<=0. and clapped<Body.CLAPS.size() and show_age>=Body.CLAPS[clapped]:
		clapped += 1
		gloves.pitch_scale = randf_range(.95,1.05)
		gloves.play()

func _speak(what: AudioStream, db: float) -> void:
	mouth.stream = what
	mouth.volume_db = db
	mouth.pitch_scale = randf_range(.95,1.06)
	mouth.play()

func _tell(far: float) -> void:
	var old := seen_mode
	seen_mode = mode
	seen_ask = ask
	show_age = 0.
	if game.finished: return
	var p = game.player
	var near := far<14.
	match mode:
		Mode.COME:
			if old!=Mode.AWAY: return
			cough = 0.
			if not told and far<20. and not p.ghost:
				told = true
				game.hud.flash(tr("Кто-то вежливо кашлянул: ")+tr(game.bearing(Woods.from_point(spot))),3.)
		Mode.BOW:
			_speak(preload("res://sound/flourish.wav"),-5.)
			if far<ANSWER:
				game.deeds.bows += 1
				game.journal.count("bows")
		Mode.HUFF:
			clapped = 0
			if target==game.pair.me: game.deeds.huffs += 1
			if near: game.hud.flash("Невежа! Он хлопает, Слухач слышит",2.6)
		Mode.GO:
			if old==Mode.BOW and ask==Why.NOTHING:
				if far<ANSWER and not p.ghost:
					soft = THANKS
					game.hud.flash("Расшаркун доволен! 5 секунд твоих шагов не слышно",2.8)
			elif near and ask:
				game.hud.flash(["","Расшаркун потерял тебя в темноте","С грибами он не здоровается","Расшаркун прижал палец к усам: Слухач рядом","Расшаркун пошёл смотреть, что там упало","Расшаркун обиделся и ушёл"][ask],2.4)

func append_to(d: PackedFloat32Array) -> void:
	d.append_array(PackedFloat32Array([spot.x,spot.y,yaw,mode,target,ask,left,iced]))

func sync(d: PackedFloat32Array, off: int) -> void:
	var at := Vector2(d[off],d[off+1])
	if at.distance_to(spot)>4.: snap = true
	spot = at
	yaw = d[off+2]
	mode = clampi(int(d[off+3]),0,5) as Mode
	target = clampi(int(d[off+4]),-1,game.pair.SEATS-1)
	ask = clampi(int(d[off+5]),0,6 if mode!=Mode.GO else Why.HURT)
	left = clampf(d[off+6],0.,30.)
	iced = clampf(d[off+7],0.,8.)
