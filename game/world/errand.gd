extends Node3D
## The middle of a night. Once the brew is ready the bell still keeps silent
## until three things are done in the forest. Which things changes every night:
## shards to pick up, rune circles to stand in, or shy lights to sneak up on.
## Only the host decides. A guest plays back the snapshot.
const Woods := preload("res://world/woods.gd")
const Batch := preload("res://world/facets.gd")
enum Kind { NONE, SHARDS, CIRCLES, WISPS }
const KINDS := 3
## Marks in the forest. A night uses three of them, a bigger company needs more.
const COUNT := 5
const WIDTH := 3+3*COUNT
const NAMES := ["","Осколки колокола","Рунные круги","Пугливые огоньки"]
const SINGLE := ["","Осколок","Рунный круг","Огонёк"]
const NEWS := ["","Колокол треснул! Найди осколки: %d","Колокол спит. Зажги рунные круги: %d","Огоньки колокола разбежались. Поймай: %d"]
const TIPS := ["","Подойди к осколку. Удерживай Q, чтобы найти","Постой в круге, пока он не загорится   ·   Q","Подкрадись на Ctrl, бег их спугнёт   ·   Q"]
const SILENT := ["","Колокол треснул. Нужны осколки","Колокол спит. Зажги рунные круги","Колоколу не хватает его огоньков"]
const REACH := 1.45
const CIRCLE := 1.75
## Seconds to stand in a circle. Leaving lets it fade, slowly.
const CHARGE := 4.5
const FADE := 14.
const SHY := 4.4
## After this many escapes a light is too tired to run.
const PATIENCE := 3
const APART := 12.
var game
var kind := Kind.NONE
var open := false
## Goals tonight, fixed when the task opens.
var goals := 3
## Places of the goals, and how far each one is: 0..1, 2 means done.
var spots: Array[Vector2] = [Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
var charge: Array[float] = [0.,0.,0.,0.,0.]
var escapes: Array[int] = [0,0,0,0,0]
var rng := RandomNumberGenerator.new()
var marks: Array[Node3D] = []
var arts := []
var rays: Array[Node3D] = []
var glows: Array[OmniLight3D] = []
var beads := []
var clock := 0.
var ring: AudioStreamPlayer3D
var flit: AudioStreamPlayer3D
var done: int:
	get: return charge.count(2.)
var active: bool:
	get: return open and done<goals
## The bell does not answer yet.
var blocks: bool:
	get: return kind!=Kind.NONE and done<goals

func _ready() -> void:
	game = get_parent()
	for i in COUNT: _build(i)
	ring = game.audio._source(preload("res://sound/handbell.wav"),Vector3.ZERO,6.,40.,&"Magic")
	ring.volume_db = -13.
	flit = game.audio._source(preload("res://sound/moth.wav"),Vector3.ZERO,5.,24.)
	flit.volume_db = -9.
	reset()

func reset() -> void:
	kind = Kind.NONE
	open = false
	goals = 3
	charge.fill(0.)
	escapes.fill(0)
	for m in marks: m.hide()

## `wanted` below zero rolls one of the three, zero leaves the night without.
func settle(seed_value: int, wanted: int, last: int) -> void:
	rng.seed = seed_value
	if wanted>=0:
		kind = wanted as Kind
		return
	# Never the same one twice in a row.
	kind = (1+rng.randi()%KINDS) as Kind
	if kind==last: kind = (1+(kind+rng.randi()%2)%KINDS) as Kind

static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

func _free(p: Vector2) -> bool:
	var routes = game.hunt.routes
	var cell := Vector2i((p/routes.STEP).round())
	return routes.AREA.has_point(cell) and not routes.grid.is_point_solid(cell) and not Woods.wet(p)

## Until a wide recipe has led everybody around, tasks stay in the middle.
func _links() -> Array:
	return Woods.LINKS if game.kettle.recipe else Woods.OLD

## Open ground beside a trail, away from the camp and from the bell.
func _candidates() -> Array[Vector2]:
	var found: Array[Vector2] = []
	for link in _links():
		var along: Vector2 = link[1]-link[0]
		if along.length()<.1: continue
		for i in ceili(along.length()/1.5):
			for side in [-1.4,1.4]:
				var p: Vector2 = link[0]+along.normalized()*i*1.5+along.normalized().orthogonal()*side
				if p.y>-13. or p.y< -64. or p.distance_to(flat(Woods.BELL))<5.5: continue
				if Woods.here.lamps.any(func(post): return post.distance_to(p)<2.3): continue
				if _free(p): found.append(p)
	return found

func _far_from(taken: Array, around: Array) -> Vector2:
	var all := _candidates()
	# Three goals in a row should be a walk, not a march.
	if taken and game.kettle.recipe:
		var close := all.filter(func(p): return p.distance_to(taken[0])<42.)
		if close.size()>20: all = close
	var gap := APART
	while gap>0.:
		var fit := all.filter(func(p):
			return taken.all(func(q): return p.distance_to(q)>=gap) and around.all(func(q): return p.distance_to(q)>=minf(gap,7.)))
		# Ways are dear in a wide forest, so only the chosen point is tried.
		for attempt in mini(12,fit.size()):
			var p: Vector2 = fit[rng.randi()%fit.size()]
			if not game.hunt.routes.path(Woods.TRACK[4],p).is_empty(): return p
		gap -= 2.
	return Woods.TRACK[9]

func begin() -> void:
	# Three for one or two mages, four for three or four, five for a full room.
	goals = clampi(2+ceili(game.pair.mages().size()*.5),3,COUNT)
	var taken := []
	for i in goals:
		spots[i] = _far_from(taken,[])
		taken.append(spots[i])
	_announce()

func _announce() -> void:
	open = true
	game.hud.flash(tr(NEWS[kind]) % goals,4.)
	for i in goals:
		marks[i].position = Woods.from_point(spots[i])
		for k in range(1,KINDS+1): arts[i][k].visible = k==kind
		marks[i].show()

func _mages() -> Array:
	var all: Array = game.pair.mages()
	return all.filter(func(m): return not m.ghost and m.bound<=0.)

func _speed(mage) -> float:
	return Vector2(mage.velocity.x,mage.velocity.z).length() if mage==game.player else mage.speed

func _physics_process(dt: float) -> void:
	if game.pair.guest or game.finished or game.closing or kind==Kind.NONE: return
	if not open:
		if game.kettle.completed and game.state==game.Phase.SEEK: begin()
		return
	for i in goals:
		if charge[i]>=2.: continue
		var near := INF
		var noisy := false
		for m in _mages():
			var gap := flat(m.position).distance_to(spots[i])
			near = minf(near,gap)
			if gap<SHY and _speed(m)>1.9: noisy = true
		match kind:
			Kind.SHARDS:
				if near<REACH: _complete(i,13.)
			Kind.CIRCLES:
				charge[i] = clampf(charge[i]+(dt/CHARGE if near<CIRCLE else -dt/FADE),0.,1.)
				if charge[i]>=1.: _complete(i,17.)
			Kind.WISPS:
				if near<REACH: _complete(i,10.)
				elif noisy and escapes[i]<PATIENCE: _flee(i)

func _flee(i: int) -> void:
	escapes[i] += 1
	var others := []
	for k in goals:
		if k!=i: others.append(spots[k])
	var old := spots[i]
	var all := _candidates().filter(func(p):
		return p.distance_to(old)>6. and p.distance_to(old)<14. and others.all(func(q): return p.distance_to(q)>5.) and _mages().all(func(m): return flat(m.position).distance_to(p)>6.))
	if all.is_empty(): return
	spots[i] = all[rng.randi()%all.size()]
	_flown(i)

func _flown(i: int) -> void:
	flit.position = marks[i].position+Vector3.UP
	flit.pitch_scale = 1.7
	flit.play()
	if flat(game.player.position).distance_to(flat(marks[i].position))<9.: game.hud.flash("Огонёк испугался! Подкрадись на Ctrl",2.)

func _complete(i: int, reach: float) -> void:
	charge[i] = 2.
	_cheer(i)
	game.hunt.hear(Woods.from_point(spots[i]),reach*game.omened("hear",1.))
	# The whole task gives one caught life back to everybody still walking.
	if done==goals:
		for m in game.pair.mages():
			if m.falls in [1,2]: m.falls -= 1

func _cheer(i: int) -> void:
	marks[i].hide()
	var hurt: bool = game.player.falls>0 and not game.player.ghost
	ring.position = Woods.from_point(spots[i])+Vector3.UP
	ring.pitch_scale = 1.5+.25*done
	ring.play()
	if done==goals: game.journal.count("tasks")
	game.hud.flash("%s   %d / %d" % [tr(NAMES[kind]),done,goals] if done<goals else "Колокол готов! Звони. И одна жизнь вернулась" if hurt else "Колокол готов! Иди и позвони",3.)

## The goal to look for with Q.
func nearest(at: Vector3) -> int:
	var best := -1
	for i in goals:
		if charge[i]<2. and (best<0 or flat(at).distance_to(spots[i])<flat(at).distance_to(spots[best])): best = i
	return best

func _process(dt: float) -> void:
	if not open: return
	clock += dt
	for i in goals:
		if charge[i]>=2.: continue
		var m := marks[i]
		var to := Woods.from_point(spots[i])
		# A frightened light flies to its new place, everything else stands still.
		m.position = m.position.move_toward(to,dt*9.)
		var art: Node3D = arts[i][kind]
		match kind:
			Kind.SHARDS:
				art.position.y = .75+.08*sin(clock*1.9+i)
				art.rotation = Vector3(.3*sin(clock+i),clock*.9+i,.2)
			Kind.CIRCLES:
				for k in beads[i].size(): beads[i][k].visible = charge[i]*beads[i].size()>k
				art.get_child(1).position.y = .85+.06*sin(clock*1.6+i)+.35*charge[i]
				art.get_child(1).rotation.y = clock*(.5+5.*charge[i])
			Kind.WISPS:
				art.position = Vector3(.25*sin(clock*1.3+i),1.05+.16*sin(clock*2.7+i*2.),.25*cos(clock*1.1+i))
				art.rotation.y = clock*1.4
				for side in 2: art.get_child(1+side).rotation.z = (1. if side else -1.)*(.35+.55*sin(clock*23.))
		glows[i].light_energy = 1.5+.35*sin(clock*3.+i)+2.2*(charge[i] if kind==Kind.CIRCLES else 0.)
		for k in rays[i].get_child_count():
			var t := fmod(clock*.22+k/8.,1.)
			var spark: Node3D = rays[i].get_child(k)
			spark.position = Vector3(.16*sin(k*2.4+t*5.),1.2+5.5*t,.16*cos(k*2.4+t*5.))
			spark.scale = Vector3.ONE*sin(PI*t)

func finish() -> void:
	for m in marks: m.hide()

func append_to(d: PackedFloat32Array) -> void:
	d.append_array(PackedFloat32Array([kind,int(open),goals]))
	for i in COUNT: d.append_array(PackedFloat32Array([spots[i].x,spots[i].y,charge[i]]))

func sync(d: PackedFloat32Array, off: int) -> void:
	kind = clampi(int(d[off]),0,KINDS) as Kind
	goals = clampi(int(d[off+2]),3,COUNT)
	var opened := d[off+1]>.5 and kind!=Kind.NONE
	for i in COUNT:
		var at := Vector2(d[off+3+3*i],d[off+4+3*i])
		if opened and open and at.distance_to(spots[i])>1. and charge[i]<2.: _flown(i)
		spots[i] = at
	if opened and not open: _announce()
	for i in COUNT:
		var now := clampf(d[off+5+3*i],0.,2.)
		var was := charge[i]
		charge[i] = now
		if now>=2. and was<2. and opened: _cheer(i)

func _build(i: int) -> void:
	var m := Node3D.new()
	add_child(m)
	marks.append(m)
	var tones := [Color.WHITE,Color("ffb765"),Color("82ffed"),Color("ffe79a")]
	arts.append([null])
	# A curved piece of the bell with a broken edge.
	var g := Batch.new()
	g.glow = .22
	for a in 5:
		var t0 := -.6+.24*a
		var t1 := t0+.24
		var high: float = [.2,.52,.4,.6,.1][a]
		var next: float = [.52,.4,.6,.1,.0][a]
		var p := Vector3(sin(t0),0,cos(t0))
		var q := Vector3(sin(t1),0,cos(t1))
		for side in 2:
			var r := .46-.05*side
			var face := [p*r-Vector3(0,.25,0),q*r-Vector3(0,.25,0),q*r*.8+Vector3.UP*(next-.1),p*r*.8+Vector3.UP*(high-.1)]
			if side: face.reverse()
			g.quad(face[0],face[1],face[2],face[3],Color("b8742f") if side==0 else Color("8d5a34"))
		g.beam(p*.475-Vector3(0,.22,0),q*.475-Vector3(0,.22,0),.03,.03,Color("e8b061"),5)
	g.glow = 2.2
	for k in 3: g.gem(Vector3(.0,.02+.12*k,.415-.02*k).rotated(Vector3.UP,-.25+.25*k),Vector3(.02,.05,.02),Color("fff0b8"),4)
	var shard := Node3D.new()
	m.add_child(shard)
	g.bake(shard,"Shard",false).position.z = -.35
	arts[i].append(shard)
	# Low stones in a ring, a rune above them, beads that light up one by one.
	var circle := Node3D.new()
	m.add_child(circle)
	g = Batch.new()
	for k in 11:
		var d := Vector3.RIGHT.rotated(Vector3.UP,k*TAU/11.)*1.55
		var ground := Vector3.UP*.02
		g.gem(d+ground,Vector3(.16+.04*sin(k*3.),.2+.07*cos(k*5.),.15),Color("52656d").lightened(.05*(k%3)),6,k)
	g.glow = 1.3
	for k in 3: g.hoop(Vector3.UP*.07,1.05-.24*k,.03,tones[2],k*1.3,k*1.3+4.4,26,false)
	g.bake(circle,"Stones",false)
	g = Batch.new()
	g.glow = 2.2
	g.beam(Vector3(0,-.3,0),Vector3(0,.3,0),.03,.03,tones[2],4)
	g.beam(Vector3(0,.3,0),Vector3(.18,.1,0),.03,.03,tones[2],4)
	g.beam(Vector3(0,.05,0),Vector3(.18,-.12,0),.03,.03,tones[2],4)
	g.gem(Vector3(-.12,-.1,0),Vector3.ONE*.045,tones[2],5)
	g.bake(circle,"Rune",false)
	g = Batch.new()
	g.glow = 3.
	g.gem(Vector3.ZERO,Vector3(.055,.11,.055),Color("d8fff8"),5)
	var sample := g.bake(circle,"Bead",false)
	beads.append([])
	for k in 11:
		var b := sample.duplicate()
		circle.add_child(b)
		b.position = Vector3.RIGHT.rotated(Vector3.UP,k*TAU/11.)*1.55+Vector3.UP*.36
		beads[i].append(b)
	sample.hide()
	arts[i].append(circle)
	# A round light with moth wings.
	var wisp := Node3D.new()
	m.add_child(wisp)
	g = Batch.new()
	g.glow = 2.8
	g.gem(Vector3.ZERO,Vector3(.11,.13,.11),Color("fff6c9"),8)
	g.glow = .4
	for side in [-1.,1.]:
		g.gem(Vector3(side*.04,.02,.1),Vector3(.018,.028,.012),Color("3a2431"),5)
		g.beam(Vector3(side*.03,.1,.03),Vector3(side*.1,.24,.07),.008,.004,Color("ffcf7d"),4)
	g.bake(wisp,"Heart",false)
	for side in [-1.,1.]:
		g = Batch.new()
		g.glow = 1.1
		for part in [[Vector3(.34*side,.2,-.02),Vector3(.3*side,-.02,-.03)],[Vector3(.26*side,-.04,-.02),Vector3(.14*side,-.2,-.03)]]:
			g.tri(Vector3(.05*side,.02,0),part[0],part[1],Color("ffe7a6"))
			g.tri(Vector3(.05*side,.02,0),part[1],part[0],Color("f4b761"))
		g.bake(wisp,"Wing",false)
	arts[i].append(wisp)
	var l := OmniLight3D.new()
	l.omni_range = 5.5
	l.light_color = Color("ffd79a")
	l.position.y = 1.
	l.shadow_enabled = false
	m.add_child(l)
	glows.append(l)
	# Sparks climb above the ferns, so that a goal is seen between the trees.
	var column := Node3D.new()
	m.add_child(column)
	g = Batch.new()
	g.glow = 2.6
	g.gem(Vector3.ZERO,Vector3(.035,.09,.035),Color("fff1c0"),4)
	for k in 8: g.bake(column,"Spark",false)
	rays.append(column)
	m.hide()
