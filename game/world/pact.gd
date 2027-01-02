extends Node
## A secret pact: one small silly dare for the night, another one for every
## mage. It lives on this computer only, friends may wonder what you are doing.
## Nothing is lost without it, a kept pact is counted in the journal.
const Gestures := preload("res://world/gestures.gd")
enum Dare { NONE, BELL, TEASE, SPELLS, DARK, NEAR, TOADSTOOL, BARE, PLAIN, WALK, HUSHED, FINGER, DUET, PRANK, LOB }
## Need is how much of it, in seconds, metres or pieces.
const LIST := [
	{"text":"","need":0.},
	{"text":"Станцуй у лесного колокола","need":1.5},
	{"text":"Подразни Слухача и не попадись","need":15.},
	{"text":"Сколдуй три разных заклинания","need":3.},
	{"text":"Погуляй по лесу без света","need":60.},
	{"text":"Постой ближе 5 м от Слухача","need":8.},
	{"text":"Побудь грибом ближе 9 м от Слухача","need":3.},
	{"text":"Уйди через портал, не бросив камешка","need":1.},
	{"text":"Уйди через портал, не колдуя","need":1.},
	{"text":"Пройди 350 м за ночь","need":350.},
	{"text":"Спасись от Слухача жестом «Тихо!»","need":1.},
	{"text":"Покажи на Слухача жестом «Вон там!»","need":.5},
	{"text":"Станцуй вместе с другом","need":2.},
	{"text":"Преврати друга в гриб","need":1.},
	{"text":"Подними друга-гриба и брось","need":1.},
]
## Dares that are only known at the portal.
const LATE := [Dare.BARE,Dare.PLAIN]
const TOGETHER := [Dare.DUET,Dare.PRANK,Dare.LOB]
var game
## Set before begin() to choose one, 0 for none, otherwise by lot.
var wanted := -1
var dare: int = Dare.NONE
var have := 0.
var kept := false
var broken := false
var counted := false
var last := 0
var spells := {}
var running := false
var joke := 0.
## What was already done before this dare began.
var walked := 0.
var lobbed := 0
var thrown := 0

func _ready() -> void:
	game = get_parent()

func reset() -> void:
	have = 0.
	kept = false
	broken = false
	counted = false
	running = false
	joke = 0.
	spells.clear()
	walked = 0.
	lobbed = 0
	thrown = 0
	dare = Dare.NONE
	if wanted>=0: dare = wanted
	# The first night has lessons of its own.
	elif game.journal.rounds>0: dare = _draw()
	last = dare
	_show()

func _draw() -> int:
	var bag := range(1,LIST.size()).filter(func(i): return i!=last and (i not in TOGETHER or game.pair.mages().size()>1))
	# When every crystal is out, a walk without light is no dare.
	if game.omened("dark",false): bag.erase(Dare.DARK)
	return bag.pick_random()

func _show() -> void:
	game.hud.show_pact(line(),kept,broken)

func line() -> String:
	if dare==Dare.NONE: return ""
	var need: float = LIST[dare].need
	var text := tr(LIST[dare].text)
	return text if need<=3. and dare!=Dare.SPELLS or kept or broken else "%s   %d/%d" % [text,floori(have),roundi(need)]

## Called with every spell of the own mage.
func cast(number: int, ally: bool) -> void:
	if number==0: return
	spells[number] = true
	if ally and number==3: joke = 3.

func _physics_process(dt: float) -> void:
	if dare==Dare.NONE or kept or broken or game.finished or game.closing or not game.player.accepts_input: return
	if dare in TOGETHER and wanted<0 and game.pair.mages().size()<2:
		# The friend has left, another dare for the one who stays.
		last = dare
		have = 0.
		while dare in TOGETHER or dare in LATE or dare==last: dare = _draw()
		last = dare
		# A new dare starts from nothing.
		spells.clear()
		walked = game.player.distance_walked
		lobbed = game.deeds.lobs
		thrown = game.deeds.pebbles
		_show()
	var before := floori(have)
	_watch(game.player,dt)
	if dare in LATE: return
	if have>=LIST[dare].need: _keep()
	elif floori(have)!=before: _show()

func _watch(p, dt: float) -> void:
	var h = game.hunt
	var far: float = h.shade.global_position.distance_to(p.position)
	var free: bool = h.visible and not p.ghost and p.bound<=0.
	var mine := Gestures.kind_of(p.gesture)
	match dare:
		Dare.BELL: _hold(mine==Gestures.Kind.DANCE and p.position.distance_to(game.Woods.BELL)<6.,dt)
		Dare.TEASE:
			if free and mine==Gestures.Kind.TEASE and far<12. and p.position.z<h.EDGE: running = true
			if not free: running = false
			_hold(running,dt)
		Dare.SPELLS: have = spells.size()
		Dare.DARK: if free and not p.lit and p.position.z< -8.: have += dt
		Dare.NEAR: _hold(free and far<5. and Vector2(p.velocity.x,p.velocity.z).length()<.4,dt)
		Dare.TOADSTOOL: if free and far<9. and absi(p.magic.code)==3: have += dt
		Dare.BARE: _break(game.deeds.pebbles>thrown)
		Dare.PLAIN: _break(not spells.is_empty())
		Dare.WALK: have = p.distance_walked-walked
		Dare.HUSHED: if game.gestures.of(p).tired>1.: have = 1.
		Dare.FINGER:
			var to: Vector3 = h.shade.global_position-p.position
			var ahead: Vector3 = -p.global_basis.z
			_hold(free and far<20. and mine==Gestures.Kind.POINT and Vector2(ahead.x,ahead.z).angle_to(Vector2(to.x,to.z))<.25 and Vector2(ahead.x,ahead.z).angle_to(Vector2(to.x,to.z))> -.25,dt)
		Dare.DUET:
			_hold(mine==Gestures.Kind.DANCE and game.pair.crew().any(func(f): return Gestures.kind_of(f.gesture)==Gestures.Kind.DANCE and f.position.distance_to(p.position)<5.),dt)
		Dare.LOB: have = game.deeds.lobs-lobbed
		Dare.PRANK:
			joke = maxf(0.,joke-dt)
			if joke>0. and game.pair.crew().any(func(f): return absi(f.magic.code)==3): have = 1.

## Has to last in one go.
func _hold(good: bool, dt: float) -> void:
	have = have+dt if good else 0.

func _break(now: bool) -> void:
	if not now: return
	broken = true
	_show()

func _keep() -> void:
	kept = true
	_show()
	game.hud.flash("Уговор выполнен!",2.4)
	game.audio.say("brewed",1.35)

## Before the journal tells its news.
func finish(won: bool) -> void:
	if dare in LATE and not kept and not broken and won and not game.player.ghost:
		# The night is over, the board says the rest.
		kept = true
	# Won or lost, but played to the end: starting over wins nothing.
	if kept and not counted:
		counted = true
		game.journal.count("pacts")
	_show()

## A line for the board at the end of the night.
func verdict() -> String:
	if dare==Dare.NONE: return ""
	return (tr("Уговор выполнен: ") if kept else tr("Уговор не выполнен: "))+tr(LIST[dare].text)
