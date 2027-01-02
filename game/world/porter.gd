extends Node
## A friend turned into a mushroom is light enough to carry and to throw.
## The host decides who carries whom. Every computer moves its own mage, so
## the carried one follows the carrier and the thrown one takes off by itself.
const WIDTH := 6
const REACH := 2.65
## Seconds in the arms before the mushroom gets too heavy.
const HOLD := 10.
const FREE := -1
## Added to the seat of the carrier while the mushroom is in the air.
const THROWN := 10
## Sent instead of "free" while the arms of the others need a rest.
const TIRED := -2
const SPEED := 8.5
const RISE := 4.6
## Where the mushroom stands above the feet of the carrier.
const CROWN := 1.12
## How far the landing is heard. It calls the listener like a pebble.
const THUD := 18.
var game
## For every seat: free, the seat of the carrier, or that plus ten in flight.
var by := [-1,-1,-1,-1,-1,-1]
var age := [0.,0.,0.,0.,0.,0.]
## Seconds already spent in arms, forgotten slowly: no fresh start by letting go.
var worn := [0.,0.,0.,0.,0.,0.]
var lifted := [false,false,false,false,false,false]
var seen := [-1,-1,-1,-1,-1,-1]
var whoosh: AudioStreamPlayer3D
var splat: AudioStreamPlayer3D

func _ready() -> void:
	game = get_parent()
	whoosh = game.audio._source(preload("res://sound/lob.wav"),Vector3.ZERO,6.,26.,&"Magic")
	splat = game.audio._source(preload("res://sound/splat.wav"),Vector3.ZERO,7.,34.,&"Magic")

func reset() -> void:
	by.fill(FREE)
	seen.fill(FREE)
	worn.fill(0.)
	game.player.lugged = false
	for f in game.pair.friends: f.lug = Vector3.INF

## Someone with full arms, or sitting in them, takes nothing else.
func busy(m: Node3D) -> bool:
	return carrier(m)!=null or burden(m)!=null

## Who holds this mage, or null.
func carrier(m: Node3D) -> Node3D:
	var v: int = by[game.pair.seat_of(m)]
	return game.pair.mage(v) if v>=0 and v<THROWN else null

## Whom this mage holds, or null.
func burden(m: Node3D) -> Node3D:
	var i: int = by.find(game.pair.seat_of(m))
	return game.pair.mage(i) if i>=0 else null

static func _soft(m: Node3D) -> bool:
	return m.magic.code in [3,-7]

## No mushroom has arms, not even a giant one.
static func _armless(m: Node3D) -> bool:
	return absi(m.magic.code)==3 or m.magic.code==-7

func can(actor: Node3D, other: Node3D) -> bool:
	return _meet(actor,other) and not _tired(game.pair.seat_of(other))

func _tired(seat: int) -> bool:
	return worn[seat]>HOLD-1.5

## A mushroom stands here, but it has just been carried for long enough.
func weary(actor: Node3D) -> bool:
	return game.pair.mages().any(func(m): return _tired(game.pair.seat_of(m)) and _meet(actor,m))

func _meet(actor: Node3D, other: Node3D) -> bool:
	if other==null or actor==other or game.finished or not game.pair.here(other): return false
	if actor.ghost or actor.bound>0. or actor.hugged or _armless(actor) or game.kettle.owned(actor) or busy(actor): return false
	if other.ghost or other.bound>0. or other.hugged or not _soft(other) or by[game.pair.seat_of(other)]!=FREE: return false
	return actor.position.distance_to(other.position)<=REACH and game.hunt.free_path(actor.position,other.position)

## The nearest mushroom with a friend inside.
func nearest(actor: Node3D) -> Node3D:
	var best: Node3D = null
	var near := INF
	for m in game.pair.mages():
		var far: float = m.position.distance_to(actor.position)
		if far<near and can(actor,m):
			near = far
			best = m
	return best

# Host.

func lift(actor: Node3D, other: Node3D) -> bool:
	if not can(actor,other): return false
	var i: int = game.pair.seat_of(other)
	# Hands full: an ingredient stays where the mushroom stood.
	if game.kettle.owned(other): game.kettle.toss(other,Vector3.DOWN,false)
	by[i] = game.pair.seat_of(actor)
	age[i] = 0.
	return true

func lob(actor: Node3D, strong: bool) -> bool:
	var m := burden(actor)
	if m==null: return false
	var i: int = game.pair.seat_of(m)
	by[i] = by[i]+THROWN if strong else FREE
	age[i] = 0.
	lifted[i] = false
	return true

## The mushroom has had enough and jumps off.
func hop(m: Node3D) -> bool:
	if carrier(m)==null: return false
	by[game.pair.seat_of(m)] = FREE
	return true

## This mage leaves the room, with or without somebody on the hat.
func leave(m: Node3D) -> void:
	var seat: int = game.pair.seat_of(m)
	by[seat] = FREE
	worn[seat] = 0.
	for i in WIDTH: if by[i]==seat: by[i] = FREE

func _physics_process(dt: float) -> void:
	if game.closing: return
	if not game.pair.guest: _rule(dt)
	var p = game.player
	var mine: int = by[game.pair.me]
	if mine>=0 and mine<THROWN:
		p.lug = _place(game.pair.mage(mine))
		if p._jump_request>0.:
			p._jump_request = 0.
			if game.pair.active: game.pair.request(game.pair.Command.HOP,0,Vector3.ZERO)
			else: hop(p)

func _rule(dt: float) -> void:
	for i in WIDTH:
		if by[i]==FREE:
			worn[i] = maxf(0.,worn[i]-dt)
			continue
		var m: Node3D = game.pair.mage(i)
		age[i] += dt
		if not game.pair.here(m) or m.ghost or m.bound>0. or game.finished:
			by[i] = FREE
			continue
		if by[i]<THROWN:
			worn[i] += dt
			var c: Node3D = game.pair.mage(by[i])
			if not game.pair.here(c) or c.ghost or c.bound>0. or _armless(c) or not _soft(m) or worn[i]>HOLD or age[i]>.8 and c.position.distance_to(m.position)>4.:
				by[i] = FREE
				continue
			# The spell waits for the landing.
			m.magic.left = maxf(m.magic.left,1.6)
			continue
		var up: bool = not m.is_on_floor() if m==game.player else m.flying
		lifted[i] = lifted[i] or up
		# Everybody has to see the throw first, even at arm's length.
		if seen[i]>=THROWN and _bowls(m): by[i] = FREE
		elif lifted[i] and not up or age[i]>3.:
			by[i] = FREE
			_thud(m)

## A mushroom in flight knocks the listener over. That is what friends are for.
func _bowls(m: Node3D) -> bool:
	var h = game.hunt
	if not h.visible or h.frozen>0. or h.mode==h.Mode.RETREAT and h.captive()==null: return false
	if h.spot.distance_to(Vector2(m.position.x,m.position.z))>1.3 or m.position.y-preload("res://world/woods.gd").ground(m.position.x,m.position.z)>2.5: return false
	h.repel(m)
	return true

func _thud(m: Node3D) -> void:
	var h = game.hunt
	h.hear(m.position,h.carries(THUD),true)
	game.thief.startle(m.position)
	game.shriekers.startle(m.position)
	game.hugger.startle(m.position)
	game.courtier.startle(m.position)

# Everybody.

## On top of the squashed hat, so the one below still sees the trail.
func _place(c: Node3D) -> Vector3:
	var at: Vector3 = c.position if c==game.player else c.visual.global_position
	var turn: float = c.rotation.y if c==game.player else c.visual.rotation.y
	return at+Vector3(-sin(turn),0,-cos(turn))*.1+Vector3.UP*CROWN

func _process(_dt: float) -> void:
	for i in WIDTH:
		var m: Node3D = game.pair.mage(i)
		if by[i]!=seen[i]: _tell(i,m)
		(m.avatar if m==game.player else m.mage).lifting = i in by
		if m!=game.player: m.lug = _place(game.pair.mage(by[i])) if by[i]>=0 and by[i]<THROWN else Vector3.INF

func _tell(i: int, m: Node3D) -> void:
	var old: int = seen[i]
	seen[i] = by[i]
	var p = game.player
	var mine: bool = m==p
	var held: bool = by[i]>=0 and by[i]<THROWN
	if mine: p.lugged = held
	if held:
		game.audio.say("pluck",.7)
		m.magic.art.remark("Эй!",1.)
		if mine: game.hud.flash("Тебя несут! Пробел — спрыгнуть",2.6)
		elif game.pair.mage(by[i])==p:
			p.reached = .8
			game.hud.flash("Друг-гриб в руках. ЛКМ — бросить",2.6)
	elif by[i]>=THROWN:
		var c: Node3D = game.pair.mage(by[i]-THROWN)
		var turn: float = c.rotation.y if c==p else c.yaw
		whoosh.position = m.position+Vector3.UP
		whoosh.play()
		m.magic.art.remark("Уи-и-и!",1.4)
		if mine: p.shove = Vector3(-sin(turn),0,-cos(turn))*SPEED+Vector3.UP*RISE
		elif c==p:
			p.reached = .9
			game.deeds.lobs += 1
	elif old>=THROWN:
		splat.position = m.position
		splat.play()
		m.magic.art.remark("Шмяк!",1.2)

func append_to(d: PackedFloat32Array) -> void:
	for i in WIDTH: d.append(TIRED if by[i]==FREE and _tired(i) else by[i])

func sync(d: PackedFloat32Array, off: int) -> void:
	for i in WIDTH:
		var v := int(d[off+i])
		worn[i] = HOLD if v==TIRED else 0.
		by[i] = v if v>=0 and v<WIDTH or v>=THROWN and v<THROWN+WIDTH else FREE
