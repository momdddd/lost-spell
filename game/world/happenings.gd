extends Node3D
## Small events for the dull parts of a night. When nothing has happened for
## a while, the host picks one near a mage: a falling star to run for, lamps
## that go out, or a parade of mushrooms. Only the host decides, a guest plays
## back the snapshot, and everything seen and heard follows from it.
const Woods := preload("res://world/woods.gd")
const Batch := preload("res://world/facets.gd")
enum Kind { NONE, STAR, DARK, PARADE }
enum Mood { MARCH, PANIC, BOW }
const WIDTH := 9
## Seconds without anything worth telling before the forest steps in.
const PATIENCE := 26.
## Seconds of peace after an event, whatever happens.
const REST := 38.
const LASTS := [0.,32.,15.,22.]
const FALL := 1.5
## Where a star comes from, low enough to be seen between the trees.
const SKY := Vector3(5.,8.5,-4.)
const REACH := 1.35
const STAR_GIFT := 20.
const PARADE_GIFT := 15.
const CROWD := 9
## Closer than this the parade notices boots.
const SHY := 2.3
const MARCH := .62
const GAP := .52
var game
## Whether the forest may start anything. Tests and a forest opened directly switch it off.
var awake := false
var kind := Kind.NONE
## Counts events of the night, so that two equal ones in a row are told apart.
var serial := 0
var from := Vector2.ZERO
var to := Vector2.ZERO
var age := 0.
var mood := Mood.MARCH
## Seconds of night won tonight.
var gained := 0.
var rest := 0.
var bag: Array[int] = []
var rng := RandomNumberGenerator.new()
var star := Node3D.new()
var core: MeshInstance3D
var trail: MeshInstance3D
var glow: OmniLight3D
var walkers: Array[Node3D] = []
var legs := []
var turned := 0.
## 0..1, how much moonlight the gust took along.
var shade := 0.
var _landed := false
var _squeak := 0.
var chime: AudioStreamPlayer3D
var peep: AudioStreamPlayer3D
var gust: AudioStreamPlayer3D

func _ready() -> void:
	game = get_parent()
	_build_star()
	_build_parade()
	chime = game.audio._source(preload("res://sound/spark.wav"),Vector3.ZERO,9.,45.)
	chime.volume_db = -6.
	peep = game.audio._source(preload("res://sound/squeak.wav"),Vector3.ZERO,5.,24.)
	peep.volume_db = -15.
	gust = game.audio._source(preload("res://sound/rustle.wav"),Vector3.ZERO,9.,40.)
	gust.volume_db = -5.
	reset()

func reset() -> void:
	_stop()
	serial = 0
	gained = 0.
	rest = 0.
	bag.clear()

func settle(seed_value: int, on: bool) -> void:
	rng.seed = seed_value
	awake = on

func _mages() -> Array:
	var all: Array = [game.player,game.pair.friend] if game.pair.connected else [game.player]
	return all.filter(func(m): return not m.ghost)

static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

func _speed(mage) -> float:
	return Vector2(mage.velocity.x,mage.velocity.z).length() if mage==game.player else mage.speed

func _physics_process(dt: float) -> void:
	if game.pair.guest or game.finished or game.closing: return
	if kind==Kind.NONE:
		rest = maxf(0.,rest-dt)
		if awake and rest<=0. and not game.fitting.visible and game.hunt.mode!=game.hunt.Mode.FOLLOW and game.chronicle.quiet(game.elapsed)>=PATIENCE: _pick()
		return
	match kind:
		Kind.STAR: _guard_star()
		Kind.PARADE: _guard_parade()
	if kind!=Kind.NONE and age>=LASTS[kind]: _stop()

func _pick() -> void:
	if bag.is_empty():
		bag = [Kind.STAR,Kind.DARK,Kind.PARADE]
		for i in range(2,0,-1):
			var j := rng.randi()%(i+1)
			var kept := bag[i]
			bag[i] = bag[j]
			bag[j] = kept
	for next in bag:
		if start(next):
			bag.erase(next)
			return
	# Nowhere to put it just now, ask again soon.
	rest = 3.

func start(next: Kind) -> bool:
	var mages := _mages().filter(func(m): return m.bound<=0.)
	if mages.is_empty(): return false
	var mage = mages[rng.randi()%mages.size()]
	var at := flat(mage.position)
	match next:
		Kind.STAR:
			var spots := _trail_points(at,8.,15.).filter(func(p): return p[0].distance_to(game.hunt.spot)>7.)
			if spots.is_empty(): return false
			_begin(next,spots[rng.randi()%spots.size()][0],Vector2.ZERO)
		Kind.DARK:
			# With dark crystals the lamps are all there is.
			if mage.position.z>-4. or game.omened("dark",false): return false
			_begin(next,at,Vector2.ZERO)
			game.hunt.stroll(at)
		Kind.PARADE:
			var ahead := -Vector2(mage.global_basis.z.x,mage.global_basis.z.z)
			var spots := _trail_points(at,4.5,9.).filter(func(p):
				return (p[0]-at).normalized().dot(ahead)>.35 and _walkable(p[0]-p[1]*4.) and _walkable(p[0]+p[1]*4.))
			if spots.is_empty(): return false
			var s: Array = spots[rng.randi()%spots.size()]
			_begin(next,s[0]-s[1]*4.,s[0]+s[1]*4.)
	return true

## Dry and free points of the trail between two distances, each with its way across.
func _trail_points(at: Vector2, near: float, far: float) -> Array:
	var found := []
	for link in Woods.LINKS:
		var along: Vector2 = link[1]-link[0]
		if along.length()<.1: continue
		for i in ceili(along.length()):
			var p: Vector2 = link[0]+along.normalized()*i
			if p.y>-5.5 or p.distance_to(at)<near or p.distance_to(at)>far or not _walkable(p): continue
			found.append([p,along.normalized().orthogonal()])
	return found

func _walkable(p: Vector2) -> bool:
	var routes = game.hunt.routes
	var cell := Vector2i((p/routes.STEP).round())
	return routes.AREA.has_point(cell) and not routes.grid.is_point_solid(cell) and not Woods.wet(p)

func _begin(next: Kind, a: Vector2, b: Vector2) -> void:
	serial += 1
	from = a
	to = b
	_show(next)

## Runs on both sides.
func _show(next: Kind) -> void:
	_hide()
	kind = next
	age = 0.
	mood = Mood.MARCH
	_landed = false
	_squeak = .4
	turned = 0.
	match kind:
		Kind.DARK:
			gust.position = game.player.position+Vector3.UP*2.
			gust.pitch_scale = .62
			gust.play()
			game.hud.flash("Ветер задул фонари. Тише… он вышел пройтись",3.2)
		Kind.PARADE:
			game.hud.flash("Тсс! Грибы вышли на парад. Не спугни",3.)

func _hide() -> void:
	shade = 0.
	star.hide()
	for w in walkers: w.hide()
	for i in game.site.lanterns.size(): game.site.dim(i,1.)

func _stop() -> void:
	_hide()
	kind = Kind.NONE
	age = 0.
	rest = REST

func finish() -> void:
	_stop()

func _guard_star() -> void:
	if age<FALL: return
	if not _landed:
		_land()
		# The listener is curious too, but only when it is not far.
		game.hunt.hear(Woods.from_point(from),15.*game.omened("hear",1.))
	for mage in _mages():
		if mage.bound<=0. and flat(mage.position).distance_to(from)<REACH:
			_win(STAR_GIFT)
			_stop()
			return

func _guard_parade() -> void:
	if mood!=Mood.MARCH: return
	for mage in _mages():
		if _speed(mage)<=1.9: continue
		for i in CROWD:
			if flat(mage.position).distance_to(_place(i))<SHY:
				_turn(Mood.PANIC)
				game.hunt.hear(Woods.from_point(_place(4)),16.*game.omened("hear",1.),true)
				return
	if age>=_crossing() and not _audience().is_empty():
		_turn(Mood.BOW)
		_win(PARADE_GIFT)

func _audience() -> Array:
	return _mages().filter(func(m): return flat(m.position).distance_to((from+to)*.5)<11.)

## When the middle of the line stands in the middle of the trail.
func _crossing() -> float:
	return (from.distance_to(to)*.5+GAP*(CROWD-1)*.5)/MARCH

func _win(seconds: float) -> void:
	gained += seconds
	_thank(seconds)

func _thank(seconds: float) -> void:
	chime.position = game.player.position+Vector3.UP
	chime.pitch_scale = 1.35
	chime.play()
	game.hud.flash(("Звезда поймана!" if seconds>=STAR_GIFT else "Грибы кланяются тебе!")+"   ·   Ночь длиннее на %d с" % roundi(seconds),3.)

func _land() -> void:
	_landed = true
	chime.position = Woods.from_point(from)+Vector3.UP*.5
	chime.pitch_scale = .7
	chime.play()
	game.hud.flash("Упала звезда! Добеги, пока светится   ·   +%d с" % roundi(STAR_GIFT),3.2)

func _turn(next: Mood) -> void:
	mood = next
	turned = age
	peep.position = Woods.from_point(_place(4))
	if mood==Mood.PANIC:
		peep.pitch_scale = 1.25
		peep.play()
		game.hud.flash("Спугнул! Грибы визжат, Слухач слышит",2.6)

## Where a mushroom of the line is now.
func _place(i: int) -> Vector2:
	var along := (to-from).normalized()
	var walked := (turned if mood!=Mood.MARCH else age)*MARCH
	# After the bow they walk on.
	if mood==Mood.BOW: walked += maxf(0.,age-turned-1.9)*MARCH
	var p := from+along*(walked-GAP*i)
	if mood==Mood.PANIC:
		var run := (age-turned)*3.4
		p += Vector2.RIGHT.rotated(i*2.4+.7)*run
	return p

func _process(dt: float) -> void:
	if kind==Kind.NONE: return
	age += dt
	match kind:
		Kind.STAR: _draw_star()
		Kind.DARK: _draw_dark()
		Kind.PARADE: _draw_parade(dt)

func _draw_star() -> void:
	if not _landed and age>=FALL and game.pair.guest: _land()
	star.show()
	var ground := Woods.from_point(from)
	var k := clampf(age/FALL,0.,1.)
	var left: float = clampf((LASTS[Kind.STAR]-age)/6.,0.,1.)
	star.position = ground+SKY*(1.-k*k)+Vector3.UP*(.62+.07*sin(age*2.1))
	core.rotation = Vector3(.25*sin(age*1.3),age*1.1,0.)
	# It blinks before it goes out.
	var beat := 1. if left>=1. else .55+.45*sin(age*9.)
	core.scale = Vector3.ONE*lerpf(.35,1.,left)
	trail.visible = k<1.
	glow.light_energy = (3.2 if k>=1. else 1.6)*beat*lerpf(.2,1.,left)

func _draw_dark() -> void:
	var total: float = LASTS[Kind.DARK]
	shade = smoothstep(.2,1.6,age)*(1.-smoothstep(total-2.,total-.2,age))
	for i in game.site.lanterns.size():
		var far := flat(game.site.lanterns[i].position).distance_to(from)
		# The dark comes from afar and leaves the same way.
		var off := clampf((age-maxf(0.,1.6-far*.08))*4.,0.,1.)
		var on := clampf((age-(total-2.2+minf(1.9,far*.08)))*3.,0.,1.)
		game.site.dim(i,maxf(1.-off,on))

func _draw_parade(dt: float) -> void:
	var along := (to-from).normalized()
	var length := from.distance_to(to)
	var since := age-turned
	_squeak -= dt
	if _squeak<=0. and mood!=Mood.PANIC:
		_squeak = .55
		peep.position = Woods.from_point(_place(0))
		peep.pitch_scale = 1.7+.12*(int(age/.55)%3)
		peep.play()
	for i in CROWD:
		var p := _place(i)
		var walked := (p-from).dot(along)
		# They come out of the moss and sink back into it.
		var size := clampf(minf(walked,length-walked)/.5,0.,1.)
		if mood==Mood.PANIC: size = clampf(1.6-since*1.1,0.,1.)*minf(1.,size*3.+.3)
		var w := walkers[i]
		w.visible = size>.02
		if not w.visible: continue
		var halted := mood==Mood.BOW and since<1.9
		var pace := 0. if halted else age*(21. if mood==Mood.PANIC else 9.)+i*1.9
		w.position = Woods.from_point(p)+Vector3.UP*(.0 if halted else absf(sin(pace))*.05)
		w.scale = Vector3.ONE*size*(.82+.06*((i*5)%7))*(1.3 if i==0 else 1.)
		var face := along.rotated(i*2.4) if mood==Mood.PANIC else along
		if halted: face = (flat(game.player.position)-p).normalized()
		w.rotation.y = lerp_angle(w.rotation.y,atan2(face.x,face.y),1.-exp(-dt*9.))
		w.rotation.x = .75*sin(PI*clampf((since-.35)/1.2,0.,1.)) if halted else 0.
		w.rotation.z = .0 if halted else .13*sin(pace)
		legs[i][0].rotation.x = 0. if halted else .8*sin(pace)
		legs[i][1].rotation.x = 0. if halted else -.8*sin(pace)

func append_to(d: PackedFloat32Array) -> void:
	d.append_array(PackedFloat32Array([kind,serial,from.x,from.y,to.x,to.y,age,mood,gained]))

func sync(d: PackedFloat32Array, off: int) -> void:
	var next := clampi(int(d[off]),0,Kind.PARADE)
	var number := int(d[off+1])
	from = Vector2(d[off+2],d[off+3])
	to = Vector2(d[off+4],d[off+5])
	if next!=kind or number!=serial:
		if next==Kind.NONE: _stop()
		else: _show(next as Kind)
	serial = number
	if kind!=Kind.NONE and absf(age-d[off+6])>.25: age = clampf(d[off+6],0.,LASTS[kind])
	var feeling := clampi(int(d[off+7]),0,Mood.BOW)
	if kind==Kind.PARADE and feeling!=mood: _turn(feeling as Mood)
	var won := clampf(d[off+8],0.,3600.)
	if won>gained: _thank(won-gained)
	gained = won

func _build_star() -> void:
	add_child(star)
	var g := Batch.new()
	g.glow = 2.6
	# Five thick rays round a bright heart.
	for i in 5:
		var tip := Vector3(sin(TAU*i/5.),cos(TAU*i/5.),0)*.36
		for side in [-1.,1.]:
			var a := Vector3(sin(TAU*(i-.5)/5.),cos(TAU*(i-.5)/5.),0)*.15
			var b := Vector3(sin(TAU*(i+.5)/5.),cos(TAU*(i+.5)/5.),0)*.15
			var heart := Vector3(0,0,side*.1)
			g.tri(tip,a,heart,Color("fff0b0"))
			g.tri(tip,b,heart,Color("ffd060"))
	core = g.bake(star,"Star",false)
	g = Batch.new()
	g.glow = 2.
	var back := SKY.normalized()
	g.beam(back*.2,back*3.6,.13,0.,Color("bff6ff"),5)
	for i in 7: g.gem(back*(.9+.5*i)+Vector3(sin(i*4.),cos(i*2.),sin(i*2.7))*.17,Vector3.ONE*.045,Color("fff0b0"),4)
	trail = g.bake(star,"Tail",false)
	glow = OmniLight3D.new()
	glow.light_color = Color("ffe08a")
	glow.omni_range = 5.5
	glow.shadow_enabled = false
	star.add_child(glow)

## Hand-high mushrooms with legs. The first one wears a leaf crown and leads.
func _build_parade() -> void:
	var tones := [Color("e0563f"),Color("e8a23c"),Color("b86fd0"),Color("5fb9a8")]
	var skin := Color("f2dfc0")
	var g := Batch.new()
	g.beam(Vector3.ZERO,Vector3.DOWN*.085,.026,.022,skin.darkened(.12),5)
	g.gem(Vector3(0,-.09,.018),Vector3(.034,.02,.05),Color("6b3f35"),5)
	var leg := g.bake(self,"Leg",false)
	remove_child(leg)
	for i in CROWD:
		var w := Node3D.new()
		add_child(w)
		var tone: Color = tones[i%4]
		g = Batch.new()
		g.beam(Vector3(0,.09,0),Vector3(0,.25,0),.085,.065,skin,7)
		g.glow = .35
		g.beam(Vector3(0,.235,0),Vector3(0,.3,0),.175,.15,tone,9)
		g.beam(Vector3(0,.3,0),Vector3(0,.385,0),.15,.03,tone.lightened(.12),9)
		g.glow = .8
		for k in 5:
			var a := k*TAU/5.+i
			g.gem(Vector3(sin(a)*.112,.335,cos(a)*.112),Vector3(.022,.016,.022),Color("fff6de"),5)
		g.glow = 0.
		for side in [-1.,1.]:
			g.gem(Vector3(side*.031,.19,.068),Vector3(.013,.02,.011),Color("2b1b2e"),5)
			g.beam(Vector3(side*.07,.17,.01),Vector3(side*.12,.13+.05*(i%2),.03),.013,.01,skin,4)
		g.gem(Vector3(0,.158,.076),Vector3(.016,.007,.008),Color("8a3b46"),5)
		if i==0:
			g.glow = .9
			for k in 5:
				var d := Vector3.RIGHT.rotated(Vector3.UP,TAU*k/5.)
				g.beam(d*.05+Vector3.UP*.365,d*.075+Vector3.UP*.45,.02,0.,Color("ffd766"),4)
		g.bake(w,"Body",false)
		var pair := []
		for side in [-1.,1.]:
			var l := leg.duplicate()
			l.position = Vector3(side*.04,.11,0)
			w.add_child(l)
			pair.append(l)
		legs.append(pair)
		walkers.append(w)
		w.hide()
	leg.free()
