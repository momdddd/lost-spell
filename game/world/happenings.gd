extends Node3D
## Small events for the dull parts of a night. When nothing has happened for
## a while, the host picks one near a mage: a falling star to run for, lamps
## that go out, a parade of mushrooms, fog that swallows steps, a runaway
## broom, a stranger on the trail, somebody in boots behind you or a chest
## that wants to see a spell. Only the host decides, a guest plays
## back the snapshot, and everything seen and heard follows from it.
const Woods := preload("res://world/woods.gd")
const Batch := preload("res://world/facets.gd")
enum Kind { NONE, STAR, DARK, PARADE, FOG, BROOM, DOUBLE, BOOTS, CHEST }
enum Mood { MARCH, PANIC, BOW }
const WIDTH := 9
## Seconds without anything worth telling before the forest steps in.
const PATIENCE := 26.
## Seconds of peace after an event, whatever happens.
const REST := 38.
const LASTS := [0.,32.,15.,22.,22.,18.,20.,24.,32.]
## Share of the usual loudness of steps inside the fog.
const MUFFLE := .35
const RIDE := 7.
const DOUBLE_GIFT := 15.
const BOOTS_GIFT := 10.
const CHEST_GIFT := 15.
## The chest sees spells from this close. It knows what a mage can cast alone.
const GAZE := 4.6
const WISHES := [1,2,3,6]
const WISH_NAMES := {1:"Подъём",2:"Разгон",3:"Гриб",6:"Невидим"}
## The double shows what it is from this close.
const TOO_CLOSE := 3.7
## How far behind the boots walk, and how long one has to stand still.
const BEHIND := 3.1
const LISTEN := 2.2
const Strangers := preload("res://world/strangers.gd")
const Wizard := preload("res://actors/wizard.gd")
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
## The one before, or the same: a gift may arrive after the event is over.
var last := Kind.NONE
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
## 0..1, thickness of the fog that came by.
var murk := 0.
## How much of a step the listener can hear now.
var muffle: float:
	get: return lerpf(1.,MUFFLE,murk)
var broom: Node3D
var hedgehog := []
## The chest, its lid and its words.
var chest := []
var bite: AudioStreamPlayer3D
var double := Node3D.new()
var twin: Node3D
var steps: AudioStreamPlayer3D
var laugh: AudioStreamPlayer3D
var _paced := 0.
var _still := 0.
var _seen_at := Vector2.ZERO
var _landed := false
var _squeak := 0.
var chime: AudioStreamPlayer3D
var peep: AudioStreamPlayer3D
var gust: AudioStreamPlayer3D

func _ready() -> void:
	game = get_parent()
	_build_star()
	_build_parade()
	broom = Strangers.broom(self)
	hedgehog = Strangers.hedgehog(self)
	chest = Strangers.chest(self)
	bite = game.audio._source(preload("res://sound/chomp.wav"),Vector3.ZERO,7.,32.,&"Creatures")
	add_child(double)
	steps = game.audio._source(preload("res://sound/step1.wav"),Vector3.ZERO,4.,16.)
	steps.volume_db = -3.
	laugh = game.audio._source(preload("res://sound/cackle.wav"),Vector3.ZERO,7.,34.,&"Creatures")
	laugh.volume_db = -6.
	chime = game.audio._source(preload("res://sound/star.wav"),Vector3.ZERO,9.,45.,&"Magic")
	chime.volume_db = -6.
	peep = game.audio._source(preload("res://sound/peep.wav"),Vector3.ZERO,5.,24.,&"Creatures")
	peep.volume_db = -15.
	gust = game.audio._source(preload("res://sound/gust.wav"),Vector3.ZERO,9.,40.)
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
	var all: Array = game.pair.mages()
	return all.filter(func(m): return not m.ghost)

static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

func _speed(mage) -> float:
	return Vector2(mage.velocity.x,mage.velocity.z).length() if mage==game.player else mage.speed

func _physics_process(dt: float) -> void:
	if game.pair.guest or game.finished or game.closing: return
	if kind==Kind.NONE:
		rest = maxf(0.,rest-dt)
		if awake and rest<=0. and game.courtier.mode==game.courtier.Mode.AWAY and not game.fitting.visible and game.hunt.mode!=game.hunt.Mode.FOLLOW and game.chronicle.quiet(game.elapsed)>=PATIENCE: _pick()
		return
	match kind:
		Kind.STAR: _guard_star()
		Kind.PARADE: _guard_parade()
		Kind.BROOM: _guard_broom()
		Kind.DOUBLE: _guard_double()
		Kind.BOOTS: _guard_boots(dt)
		Kind.CHEST:
			if mood!=Mood.MARCH and age-turned>2.4: _stop()
	if kind!=Kind.NONE and age>=LASTS[kind]: _stop()

func _pick() -> void:
	if bag.is_empty():
		for k in range(1,Kind.size()): bag.append(k)
		for i in range(bag.size()-1,0,-1):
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
		Kind.FOG:
			if mage.position.z>-4. or game.omened("fog",1.)<1.: return false
			_begin(next,at,Vector2.ZERO)
		Kind.BROOM:
			var tracks := Woods.LINKS.filter(func(l):
				var near: Vector2 = Geometry2D.get_closest_point_to_segment(at,l[0],l[1])
				return l[0].distance_to(l[1])>4. and l[0].y<-5.5 and l[1].y<-5.5 and near.distance_to(at)<9. and not Woods.wet(l[0]) and not Woods.wet(l[1]))
			if tracks.is_empty() or mage.magic.code: return false
			var l: Array = tracks[rng.randi()%tracks.size()]
			_begin(next,l[0],l[1])
		Kind.DOUBLE:
			var front := -Vector2(mage.global_basis.z.x,mage.global_basis.z.z)
			var spots := _trail_points(at,7.5,13.).filter(func(p): return (p[0]-at).normalized().dot(front)>.4 and p[0].distance_to(game.hunt.spot)>5.)
			if spots.is_empty(): return false
			_begin(next,spots[rng.randi()%spots.size()][0],Vector2(mages.find(mage),0))
		Kind.BOOTS:
			if mage.position.z>-5. or _speed(mage)<.8: return false
			_still = 0.
			_begin(next,at+Vector2(mage.global_basis.z.x,mage.global_basis.z.z)*BEHIND,Vector2(game.pair.seat_of(mage),0))
		Kind.CHEST:
			# Only what is ready or nearly so, and only where nobody is close.
			var ready := WISHES.filter(func(n): return mage.magic.cooldown[n]<4. and mage.magic.mana+15.>=mage.magic.price(n))
			if ready.is_empty(): return false
			var look := -Vector2(mage.global_basis.z.x,mage.global_basis.z.z)
			var spots := []
			for p in _trail_points(at,6.,11.):
				for side in [-1.1,1.1]:
					var edge: Vector2 = p[0]+p[1]*side
					if (edge-at).normalized().dot(look)>.35 and _walkable(edge) and edge.distance_to(game.hunt.spot)>8. and _roomy(edge,mage): spots.append(edge)
			if spots.is_empty(): return false
			_begin(next,spots[rng.randi()%spots.size()],Vector2(ready[rng.randi()%ready.size()],0))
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

## Nothing solid or a lamp post in the way, and the mage can see it.
func _roomy(p: Vector2, mage: Node3D) -> bool:
	# Not under the feet of a friend either.
	for m in game.pair.mages():
		if flat(m.position).distance_to(p)<2.: return false
	for l in game.site.lanterns:
		if flat(l.global_position).distance_to(p)<1.9: return false
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = .62
	query.shape = ball
	query.transform.origin = Woods.from_point(p)+Vector3.UP*.95
	query.collision_mask = 1
	query.exclude = [game.player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty() and game.hunt.free_path(mage.position,Woods.from_point(p))

func _begin(next: Kind, a: Vector2, b: Vector2) -> void:
	serial += 1
	from = a
	to = b
	_show(next)

## Host: somebody has cast a spell. The chest judges what it sees.
func spell(actor: Node3D, number: int, clean: bool) -> void:
	if kind!=Kind.CHEST or mood!=Mood.MARCH or number==0 or flat(actor.position).distance_to(from)>GAZE: return
	if number==int(to.x):
		# A mishap is even funnier.
		to.y = 0. if clean else 1.
		actor.magic.cooldown[number] = 0.
		actor.magic.mana = minf(actor.magic.MANA,actor.magic.mana+actor.magic.price(number))
		_turn(Mood.BOW)
		_win(CHEST_GIFT)
	elif number in WISHES and game.hunt.mode not in [game.hunt.Mode.FOLLOW,game.hunt.Mode.SEARCH] and game.hunt.captive()==null and not actor.hugged:
		# Whoever saves a skin may cast what they like. Ice, a push and a
		# revival are never tricks for a chest, so it minds its own business.
		_turn(Mood.PANIC)
		game.hunt.hear(Woods.from_point(from),18.*game.omened("hear",1.),true)

## Runs on both sides.
func _show(next: Kind) -> void:
	_hide()
	kind = next
	last = next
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
		Kind.FOG:
			gust.position = game.player.position+Vector3.UP*2.
			gust.pitch_scale = .45
			gust.play()
			game.hud.flash("Пополз туман. Он глушит шаги: можно бежать!",3.4)
		Kind.BROOM: game.hud.flash("Метла сбежала от хозяйки! Поймай её",3.)
		Kind.DOUBLE:
			_dress_double()
			game.hud.flash("Впереди кто-то машет тебе…",3.)
		Kind.CHEST:
			bite.position = Woods.from_point(from)+Vector3.UP*.5
			bite.pitch_scale = .8
			bite.play()
			_label_chest()
			game.hud.flash(tr("Сундук требует чары. Подойди и нажми %d") % int(to.x),3.4)
		Kind.BOOTS:
			_seen_at = from
			_paced = 0.
			if int(to.x)==game.pair.me: game.hud.flash("За спиной кто-то топает. Остановись и послушай",3.2)

func _label_chest() -> void:
	chest[2].text = tr("Хочу чары «%s»!") % tr(WISH_NAMES[int(to.x)])+"   ·   %d" % int(to.x)

## The language was changed while the chest is talking.
func reword() -> void:
	if kind==Kind.CHEST and mood==Mood.MARCH: _label_chest()

func _hide() -> void:
	shade = 0.
	murk = 0.
	star.hide()
	broom.hide()
	double.hide()
	chest[0].hide()
	hedgehog[0].hide()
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

## Back and forth over one straight piece of trail.
func _broom_at() -> Vector2:
	var far := from.distance_to(to)
	return from.lerp(to,pingpong(age*3.6/far,1.))

func _guard_broom() -> void:
	if age<1.: return
	for mage in _mages():
		if mage.bound<=0. and not mage.hugged and flat(mage.position).distance_to(_broom_at())<1.25:
			# A free ride: the clean run spell, without its cooldown.
			mage.magic.apply(0,0.)
			mage.magic.apply(2,RIDE)
			if mage==game.player: game.journal.count("rides")
			_turn(Mood.BOW)
			_stop()
			return

func _guard_double() -> void:
	if mood!=Mood.MARCH:
		if age-turned>1.1: _stop()
		return
	# A pebble goes right through it.
	if game.hunt.flash>.6 and flat(game.hunt.impact.position).distance_to(from)<2.3:
		_turn(Mood.BOW)
		_win(DOUBLE_GIFT)
		return
	for mage in _mages():
		if flat(mage.position).distance_to(from)<TOO_CLOSE:
			_turn(Mood.PANIC)
			game.hunt.hear(Woods.from_point(from),20.*game.omened("hear",1.),true)
			return

## The boots follow one mage. Standing still wins a friend, running loses it.
func _guard_boots(dt: float) -> void:
	if mood!=Mood.MARCH:
		if age-turned>(2.6 if mood==Mood.BOW else 1.): _stop()
		return
	var who = game.pair.mage(int(to.x))
	if who.ghost or who.bound>0. or not game.pair.here(who):
		_stop()
		return
	var at := flat(who.position)
	var gap := from.distance_to(at)
	var pace := _speed(who)
	if gap>BEHIND: from = from.move_toward(at,dt*clampf((gap-BEHIND)*3.,0.,3.6))
	if gap>9. or pace>4.4 and age>2.5:
		_turn(Mood.PANIC)
		return
	_still = _still+dt if pace<.5 else 0.
	if _still>LISTEN:
		_turn(Mood.BOW)
		_win(BOOTS_GIFT)

func _audience() -> Array:
	return _mages().filter(func(m): return flat(m.position).distance_to((from+to)*.5)<11.)

## When the middle of the line stands in the middle of the trail.
func _crossing() -> float:
	return (from.distance_to(to)*.5+GAP*(CROWD-1)*.5)/MARCH

func _win(seconds: float) -> void:
	gained += seconds
	_thank(seconds)

func _thank(seconds: float) -> void:
	if last==Kind.BOOTS: game.journal.count("friends")
	chime.position = game.player.position+Vector3.UP
	chime.pitch_scale = 1.35
	chime.play()
	game.hud.flash(tr(["Подарок!","Звезда поймана!","","Грибы кланяются тебе!","","","Камешек пролетел насквозь. Призрак сбежал!","Это ёж в сапогах! Он дарит листок","Сундук хохочет: вышло криво, но смешно! Чары снова готовы" if to.y>0. else "Сундук доволен! Чары снова готовы"][last])+tr("   ·   Ночь длиннее на %d с") % roundi(seconds),3.)

func _land() -> void:
	_landed = true
	chime.position = Woods.from_point(from)+Vector3.UP*.5
	chime.pitch_scale = .7
	chime.play()
	game.hud.flash(tr("Упала звезда! Добеги, пока светится   ·   +%d с") % roundi(STAR_GIFT),3.2)

func _turn(next: Mood) -> void:
	mood = next
	turned = age
	match kind:
		Kind.BROOM:
			chime.position = Woods.from_point(_broom_at())+Vector3.UP
			chime.pitch_scale = 1.6
			chime.play()
			game.hud.flash("Метла прокатит тебя! Беги",2.2)
			return
		Kind.DOUBLE:
			laugh.position = Woods.from_point(from)+Vector3.UP
			laugh.pitch_scale = .55 if mood==Mood.PANIC else 1.5
			laugh.play()
			if mood==Mood.PANIC: game.hud.flash("Это был не маг! Слухач слышал смех",2.8)
			return
		Kind.CHEST:
			bite.position = Woods.from_point(from)+Vector3.UP*.5
			bite.pitch_scale = 1.35 if mood==Mood.BOW else .6
			bite.play()
			chest[2].text = "Ням!" if mood==Mood.BOW else "Не то!"
			if mood==Mood.PANIC: game.hud.flash("Сундук ждал другие чары! Слухач слышал, как он щёлкнул",2.8)
			return
		Kind.BOOTS:
			peep.position = Woods.from_point(from)
			peep.pitch_scale = 1.9 if mood==Mood.PANIC else 1.3
			peep.play()
			if mood==Mood.PANIC and flat(game.player.position).distance_to(from)<12.: game.hud.flash("Кто-то маленький отстал и обиделся",2.2)
			return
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
		Kind.FOG: murk = smoothstep(0.,3.,age)*(1.-smoothstep(LASTS[kind]-3.5,LASTS[kind]-.2,age))
		Kind.BROOM: _draw_broom(dt)
		Kind.DOUBLE: _draw_double(dt)
		Kind.BOOTS: _draw_boots(dt)
		Kind.CHEST: _draw_chest(dt)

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

func _draw_broom(dt: float) -> void:
	broom.show()
	var at := _broom_at()
	var far := from.distance_to(to)
	var way := (to-from).normalized()*(1. if fmod(age*3.6/far,2.)<1. else -1.)
	broom.position = Woods.from_point(at)+Vector3.UP*(1.15+.28*sin(age*3.1)+4.*smoothstep(LASTS[kind]-1.5,LASTS[kind],age))
	broom.rotation.y = lerp_angle(broom.rotation.y,atan2(way.x,way.y),1.-exp(-dt*6.))
	broom.rotation.z = .5*sin(age*4.3)
	broom.rotation.x = .16*cos(age*3.1)

## The same clothes as somebody you know.
func _dress_double() -> void:
	if twin==null:
		twin = Wizard.new()
		double.add_child(twin)
	var like: Array = game.pair.friend.mage.look if game.pair.connected else game.player.avatar.look
	twin.wand = (game.pair.friend.mage if game.pair.connected else game.player.avatar).wand
	twin.dress([like[0],like[1],2,like[3]])
	twin.shine(false)

func _draw_double(dt: float) -> void:
	double.show()
	var gone := clampf((age-turned)/.9,0.,1.) if mood!=Mood.MARCH else 0.
	double.position = Woods.from_point(from)+Vector3.UP*.9*gone
	var to_me := flat(game.player.position)-from
	twin.rotation.y = lerp_angle(twin.rotation.y,atan2(to_me.x,to_me.y)+gone*9.,1.-exp(-dt*6.))
	# It comes out of the dark and waves, a little too slowly.
	var size := smoothstep(0.,.8,age)*(1.-smoothstep(LASTS[kind]-1.5,LASTS[kind],age))*(1.-gone)
	double.scale = Vector3(size,size*(1.+.9*gone),size)+Vector3.ONE*.001
	twin.animate(dt,0.,false,0.,0.)
	twin.pieces.ArmR.rotation = Vector3(0,0,2.45+.38*sin(age*2.6))
	twin.pieces.Hood.rotation.z = .3*sin(age*.8)

func _draw_boots(dt: float) -> void:
	var root: Node3D = hedgehog[0]
	root.show()
	var who := flat(game.pair.mage(int(to.x)).position)
	var since := age-turned if mood!=Mood.MARCH else 0.
	var before := flat(root.position) if age>.1 else from
	var goal := from
	if mood==Mood.BOW: goal = from.move_toward(who,minf(since*1.5,maxf(0.,from.distance_to(who)-1.1)))
	elif mood==Mood.PANIC: goal = from+(from-who).normalized()*since*4.5
	var at := before.lerp(goal,1.-exp(-dt*12.)) if before.distance_to(goal)<4. else goal
	var moved := before.distance_to(at)
	_paced += moved*9.
	var face := who-at if mood!=Mood.PANIC else at-who
	root.position = Woods.from_point(at)+Vector3.UP*(.03*absf(sin(_paced)))
	root.rotation.y = lerp_angle(root.rotation.y,atan2(face.x,face.y),1.-exp(-dt*9.))
	root.rotation.z = .12*sin(_paced)
	root.scale = Vector3.ONE*1.25*clampf(minf(age*2.,(LASTS[kind]-age)*2.),.01,1.)*(1.-smoothstep(.6,1.,since) if mood==Mood.PANIC else 1.)
	for i in 2:
		var swing := sin(_paced+PI*i)
		hedgehog[1+i].position.z = .07*swing
		hedgehog[1+i].position.y = .02+.04*maxf(0.,cos(_paced+PI*i))
	# Every stamp is heard by the mage, never by the listener.
	if at.distance_to(_seen_at)>.55:
		_seen_at = at
		steps.position = root.position
		steps.pitch_scale = 1.35+.1*randf()
		steps.play()

## It hops out of the moss, chatters with the lid and leaves the same way.
func _draw_chest(dt: float) -> void:
	var root: Node3D = chest[0]
	root.show()
	var since := age-turned if mood!=Mood.MARCH else 0.
	var size := smoothstep(0.,.5,age)*(1.-smoothstep(LASTS[kind]-.8,LASTS[kind],age))
	if mood!=Mood.MARCH: size *= 1.-smoothstep(1.7,2.3,since)
	var hop := absf(sin(age*3.2))*(.05 if fmod(age,3.)<2. else 0.)
	var gape := .28+.2*sin(age*6.4)
	if mood==Mood.BOW:
		hop = .22*absf(sin(since*8.))
		gape = .95+.15*sin(since*16.)
	elif mood==Mood.PANIC:
		hop = 0.
		gape = 1.1*maxf(0.,1.-since*9.)
		root.rotation.z = .12*sin(since*38.)*maxf(0.,1.-since*1.6)
	root.position = Woods.from_point(from)+Vector3.UP*hop
	root.scale = Vector3.ONE*maxf(.01,size)
	var face := flat(game.player.position)-from
	root.rotation.y = lerp_angle(root.rotation.y,atan2(face.x,face.y),1.-exp(-dt*5.))
	if mood!=Mood.PANIC: root.rotation.z = .05*sin(age*3.2)
	# Readable from across the trail.
	chest[2].pixel_size = .0036*clampf(flat(game.player.position).distance_to(from)/3.5,1.,2.7)
	chest[1].rotation.x = lerpf(chest[1].rotation.x,-gape,1.-exp(-dt*22.))

func append_to(d: PackedFloat32Array) -> void:
	d.append_array(PackedFloat32Array([kind,serial,from.x,from.y,to.x,to.y,age,mood,gained]))

func sync(d: PackedFloat32Array, off: int) -> void:
	var next := clampi(int(d[off]),0,Kind.CHEST)
	var number := int(d[off+1])
	from = Vector2(d[off+2],d[off+3])
	to = Vector2(d[off+4],d[off+5])
	if next!=kind or number!=serial:
		# The host gives the ride, the rider writes it down.
		if kind==Kind.BROOM and age<LASTS[kind]-1.5 and not game.finished and flat(game.player.position).distance_to(_broom_at())<2.6: game.journal.count("rides")
		if next==Kind.NONE: _stop()
		else: _show(next as Kind)
	serial = number
	if kind!=Kind.NONE and absf(age-d[off+6])>.25: age = clampf(d[off+6],0.,LASTS[kind])
	var feeling := clampi(int(d[off+7]),0,Mood.BOW)
	if kind in [Kind.PARADE,Kind.DOUBLE,Kind.BOOTS,Kind.CHEST] and feeling!=mood: _turn(feeling as Mood)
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
