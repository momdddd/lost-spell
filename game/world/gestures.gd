extends Node3D
## Six gestures from the wheel on B. What a mage shows is a part of its pose:
## every computer sees the number change and plays the movement, the sound and
## the words by itself. Only the host lets the monsters notice it.
const Woods := preload("res://world/woods.gd")
const Batch := preload("res://world/facets.gd")
enum Kind { NONE, CALL, HUSH, POINT, HARK, TEASE, DANCE }
## `heard` is how far the listener hears it, before the night and the level.
## `still` ends as soon as the mage walks, jumps or casts.
const LIST := [
	{},
	{"name":"Сюда!","words":"Сюда!","time":1.6,"heard":8.,"still":false,"sound":preload("res://sound/call.wav"),"db":-9.,"ghost":true},
	{"name":"Тихо!","words":"Тс-с!","time":4.,"heard":0.,"still":true,"sound":preload("res://sound/hush.wav"),"db":-13.,"ghost":false},
	{"name":"Вон там!","words":"Вон там!","time":1.6,"heard":0.,"still":false,"sound":preload("res://sound/aim.wav"),"db":-13.,"ghost":true},
	{"name":"Слушаю","words":"","time":2.5,"heard":0.,"still":true,"sound":preload("res://sound/hark.wav"),"db":-13.,"ghost":false},
	{"name":"Дразню","words":"Бе-бе-бе!","time":1.6,"heard":20.,"still":false,"sound":preload("res://sound/tease.wav"),"db":-9.,"ghost":false},
	{"name":"Танец","words":"Тра-ля-ля!","time":3.,"heard":10.,"still":true,"sound":preload("res://sound/jig.wav"),"db":-9.,"ghost":false},
]
## The zero between two gestures is seen by everybody even on a poor network.
const PAUSE := 1.2
## A finger on the lips this long and the listener gives up on the mage.
const CALM := 1.8
const SPARE := 4.
const AGAIN := 20.
const CLOSE := 1.6
const SPARK := 15.
const POINT := 12
## It takes a moment to make anything out.
const HEARKEN := 1.5
const NEAR := 8.
const CHARM := 7.

## What is known about one mage on this computer.
class Actor:
	var shown := 0
	var age := 0.
	var mix := 0.
	var kind := 0
	var told := false
	var second := false
	## Host only.
	var calm := 0.
	var tired := 0.
	var spared := 0.
	var voice: AudioStreamPlayer3D
	var spark: Node3D
	var spark_left := 0.

var game
var actors := {}
var left := 0.
var wait := 0.
var last: int = Kind.HUSH
var _cooled: Array = []
var _falls := 0
## Chosen while another gesture was ending.
var next := 0
## Where the own mage looked when the gesture began.
var _facing := 0.
## Someone who called, and the line about it that follows them on the screen.
var caller: Node3D
var calling := 0.
var _line := ""
var _was := -1

func _ready() -> void:
	game = get_parent()

func of(mage: Node3D) -> Actor:
	if actors.has(mage): return actors[mage]
	var a := Actor.new()
	a.voice = game.audio._source(LIST[1].sound,Vector3.ZERO,6.,30.,&"Magic")
	a.spark = _build_spark()
	actors[mage] = a
	return a

func reset() -> void:
	left = 0.
	wait = 0.
	next = 0
	calling = 0.
	caller = null
	game.player.gesture = 0
	for m in actors:
		var a: Actor = actors[m]
		a.shown = 0
		a.mix = 0.
		a.calm = 0.
		a.tired = 0.
		a.spared = 0.
		a.spark_left = 0.
		a.spark.hide()
		a.voice.stop()
		m.magic.art.hush()
		_avatar(m).act(0,0.,0.,0.)

static func kind_of(code: int) -> int:
	return code%8 if code%8<LIST.size() else 0

func _avatar(mage: Node3D) -> Node3D:
	return mage.avatar if mage==game.player else mage.mage

## Empty when the own mage may show this now.
func error(kind: int) -> String:
	var p = game.player
	if p.bound>0.: return "Слухач держит крепко"
	if p.ghost and not LIST[kind].ghost: return "Призраку это не под силу"
	if LIST[kind].still and not p.ghost and not p.is_on_floor(): return "Сначала встань на землю"
	return ""

func show_off(kind: int) -> bool:
	if kind<=0 or kind>=LIST.size() or left>0. or wait>0.: return false
	var why := error(kind)
	if why:
		game.hud.flash(why,1.5)
		return false
	last = kind
	left = LIST[kind].time
	next = 0
	_casting()
	_falls = game.player.falls
	_facing = game.player.rotation.y
	# The distance travels with the gesture: others know only where a mage is turned.
	game.player.gesture = kind+8*_distance() if kind==Kind.POINT else kind
	if game.pair.active: game.pair._send_pose(true)
	return true

## A choice from the wheel. During another gesture it waits for its turn.
func choose(kind: int) -> void:
	# The same one again is a nervous finger, not a new wish. Pointing
	# elsewhere is one.
	if left>0. and kind==kind_of(game.player.gesture) and (kind!=Kind.POINT or absf(wrapf(game.player.rotation.y-_facing,-PI,PI))<.3): return
	if show_off(kind) or left<=0. and wait<=0.: return
	cancel()
	next = kind

## Has a new spell been cast since the last look? Its cooldown jumps by whole
## seconds. A guest also sees small steps up when a snapshot is late.
func _casting() -> bool:
	var now: Array = game.player.magic.cooldown.duplicate()
	var jumped := false
	for i in _cooled.size(): jumped = jumped or now[i]>_cooled[i]+1.
	_cooled = now
	return jumped

func cancel() -> void:
	if left<=0.: return
	left = 0.
	wait = PAUSE
	game.player.gesture = 0

func _distance() -> int:
	var p = game.player
	var eye: Vector3 = p.view.global_position
	var ray := PhysicsRayQueryParameters3D.create(eye,eye-p.view.global_basis.z*(POINT+2.),1,[p.get_rid()])
	var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty(): return POINT
	return clampi(roundi(Vector2(hit.position.x-p.position.x,hit.position.z-p.position.z).length()),1,POINT)

func _process(dt: float) -> void:
	if game.closing: return
	_own(dt)
	for m in game.pair.mages(): _follow(m,dt)
	for m in actors:
		var a: Actor = actors[m]
		# Whoever left the room takes the gesture along.
		if not game.pair.here(m):
			a.shown = 0
			a.calm = 0.
			a.spark_left = minf(a.spark_left,.01)
		if a.spark_left<=0.: continue
		a.spark_left -= dt
		a.spark.visible = a.spark_left>0.
		a.spark.scale = Vector3.ONE*minf(1.,minf(a.spark_left*2.,(SPARK-a.spark_left)*5.+.1))
		a.spark.rotation.y += dt*1.6
		a.spark.get_child(0).position.y = .75+.09*sin(a.spark_left*3.1)
	_guide(dt)
	_watch_listener()

func _own(dt: float) -> void:
	wait = maxf(0.,wait-dt)
	var casting := _casting()
	# The claws have their own words, nothing waits behind them.
	if game.player.bound>0.: next = 0
	if left<=0.:
		if next and wait<=0.: show_off(next)
		next = next if wait>0. else 0
		return
	var p = game.player
	left -= dt
	var moved: bool = not p.ghost and (Vector2(p.velocity.x,p.velocity.z).length()>.6 or not p.is_on_floor())
	var busy: bool = p.bound>0. or p.falls>_falls or not p.accepts_input or casting
	if left<=0. or busy or LIST[kind_of(p.gesture)].still and moved:
		left = .001
		cancel()

func _follow(m: Node3D, dt: float) -> void:
	var a := of(m)
	a.tired = maxf(0.,a.tired-dt)
	a.spared = maxf(0.,a.spared-dt)
	if m.gesture!=a.shown:
		a.shown = m.gesture
		if kind_of(a.shown): _begin(m,a)
	var on := kind_of(a.shown)!=0
	a.age += dt
	a.mix = move_toward(a.mix,float(on),dt*8.)
	var to: Vector3 = game.hunt.shade.global_position-m.position
	_avatar(m).act(a.kind if a.mix>0. else 0,a.age,a.mix,wrapf(atan2(-to.x,-to.z)-m.rotation.y if m==game.player else atan2(-to.x,-to.z)-m.yaw,-PI,PI))
	a.voice.position = m.position+Vector3.UP*1.3
	if not on:
		a.calm = 0.
		return
	if a.kind==Kind.HARK and a.age>HEARKEN and not a.told:
		a.told = true
		if m==game.player or m.position.distance_to(game.player.position)<NEAR: _report()
	if game.pair.guest: return
	if a.kind==Kind.DANCE and a.age>1.5 and not a.second:
		a.second = true
		_noise(m,LIST[a.kind].heard)
	if _covers(m,game.hunt.sniffed):
		a.calm += dt
		if a.calm>=CALM:
			a.calm = 0.
			a.tired = AGAIN
			a.spared = SPARE
			# A friend in the same cloak of silence is overlooked as well.
			for friend in game.pair.mages():
				if friend!=m and friend.position.distance_to(m.position)<CLOSE: of(friend).spared = SPARE
			game.hunt.overlook()

func _begin(m: Node3D, a: Actor) -> void:
	a.kind = kind_of(a.shown)
	a.age = 0.
	a.told = false
	a.second = false
	a.calm = 0.
	var what: Dictionary = LIST[a.kind]
	a.voice.stream = what.sound
	a.voice.volume_db = what.db
	a.voice.pitch_scale = randf_range(.95,1.06)*(.8 if m.ghost else 1.)
	a.voice.position = m.position+Vector3.UP*1.3
	a.voice.play()
	if what.words: m.magic.art.remark(what.words,minf(what.time,2.2))
	match a.kind:
		Kind.POINT:
			var turn: float = m.rotation.y if m==game.player else m.yaw
			var d := Vector2(-sin(turn),-cos(turn))*clampf(a.shown/8,1.,POINT)
			a.spark.position = Woods.pos(m.position.x+d.x,m.position.z+d.y)
			a.spark_left = SPARK
			if m!=game.player: game.hud.flash(tr("Друг показывает: ")+tr(game.bearing(a.spark.position)),2.5)
		Kind.CALL:
			if m!=game.player:
				caller = m
				calling = 5.
				_line = ""
		Kind.DANCE:
			if not m.ghost and game.hugger.admires(m.position,CHARM):
				if not game.pair.guest: game.hugger.charm()
				if m==game.player: game.hud.flash("Пень засмотрелся на танец",2.4)
	if game.pair.guest: return
	if a.kind==Kind.TEASE: _tease(m)
	elif what.heard>0.: _noise(m,what.heard)

func _noise(m: Node3D, reach: float) -> void:
	if not m.ghost and not game.courtier.covers(m): game.hunt.hear(m.position,game.hunt.carries(reach))

## A taunt is a pebble thrown at oneself, so both share one breath.
func _tease(m: Node3D) -> void:
	if m.ghost or game.finished: return
	# The camp is out of his reach, a pebble would be wasted on it.
	if m.position.z>game.hunt.EDGE: return
	var fresh: bool = game.hunt.recharge<=0.
	game.hunt.hear(m.position,LIST[Kind.TEASE].heard,fresh)
	if not fresh: return
	game.hunt.recharge = game.omened("pebble",5.)
	game.thief.startle(m.position)
	game.shriekers.startle(m.position)

## Asked by the listener while it sniffs.
func hushing(m: Node3D) -> bool:
	for other in game.pair.mages():
		if _covers(other,m): return true
	return false

## One finger on the lips is enough for two who stand close together.
func _covers(m: Node3D, whom: Node3D) -> bool:
	if whom==null or m.ghost or not actors.has(m) or m!=whom and m.position.distance_to(whom.position)>=CLOSE: return false
	return kind_of(actors[m].shown)==Kind.HUSH and actors[m].tired<=0.

func spared(m: Node3D) -> bool:
	return actors.has(m) and actors[m].spared>0.

func _report() -> void:
	if game.finished: return
	var h = game.hunt
	var far: float = h.shade.global_position.distance_to(game.player.position)
	game.hud.flash(tr("Слухач %s, %s") % [tr(game.bearing(h.shade.global_position)),tr("близко" if far<12. else "недалеко" if far<25. else "далеко")],3.)

## The line about a calling friend turns with the head of the one who reads it.
func _guide(dt: float) -> void:
	if calling<=0.: return
	calling -= dt
	if not is_instance_valid(caller) or not game.pair.here(caller) or _line and game.hud.notice.text!=_line:
		if game.hud.notice.text==_line: game.hud.note_left = 0.
		calling = 0.
		return
	var now := tr("Друг зовёт: %s, %d м") % [tr(game.bearing(caller.position)),roundi(caller.position.distance_to(game.player.position))]
	if not _line: game.hud.flash(now,calling)
	else: game.hud.notice.text = now
	_line = now

## Every computer sees by itself that the sniffing stopped beside a hushed mage.
func _watch_listener() -> void:
	var h = game.hunt
	var mine: Actor = of(game.player)
	if _was==h.Mode.SEARCH and h.mode==h.Mode.ROAM and mine.kind==Kind.HUSH and mine.mix>0. and mine.age>CALM-.4 and h.shade.global_position.distance_to(game.player.position)<2.6:
		game.hud.flash("Он тебя не заметил",2.4)
		mine.tired = maxf(mine.tired,AGAIN-.2)
	_was = h.mode

func _build_spark() -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var g := Batch.new()
	g.glow = 2.4
	g.gem(Vector3.ZERO,Vector3(.1,.24,.1),Color("ffcf7d"),4)
	g.glow = 1.6
	for i in 3: g.gem(Vector3.RIGHT.rotated(Vector3.UP,i*TAU/3.)*.24,Vector3(.03,.06,.03),Color("fff0d0"),4)
	g.bake(root,"Spark",false)
	g = Batch.new()
	g.glow = 1.3
	for i in 3: g.hoop(Vector3.UP*.05,.34,.02,Color("ffcf7d"),i*TAU/3.,i*TAU/3.+1.5,10,false)
	g.bake(root,"Mark",false)
	root.hide()
	return root
