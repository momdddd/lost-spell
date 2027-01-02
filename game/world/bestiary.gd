extends Node
## Who lives in the forest: a page of the diary that fills by itself. Whoever
## the own mage has really seen is written down with one line of advice. Those
## who pretend to be something else are not given away before they show it.
## Nothing of this is sent to the others.
const Woods := preload("res://world/woods.gd")
enum Who { LISTENER, THIEF, STUMP, BOWSCRAPE, SHRIEKER, HOUSE, WISP, HEDGEHOG, DOUBLE, BROOM, CHEST, TOAD, GAZER, SNUFFER }
const LIST := [
	{"name":"Слухач","advice":"Почти слепой, но слышит шаги. Крадись, держа Ctrl","tint":Color("a9c8ff")},
	{"name":"Хапун","advice":"Крадёт ингредиенты. Подойди вплотную, и он бросит","tint":Color("ff9a7d")},
	{"name":"Пень-Обнимака","advice":"Идёт, пока не смотришь. Стряхни тремя прыжками","tint":Color("d9a86c")},
	{"name":"Расшаркун","advice":"Повтори его жест, и 5 секунд шагов не слышно","tint":Color("e4c3ff")},
	{"name":"Гриб-крикун","advice":"Орёт от шагов рядом. Пройди тихо или обойди","tint":Color("c58bff")},
	{"name":"Спящий дом","advice":"Просыпается от света. Погаси кристалл на F","tint":Color("ffb45e")},
	{"name":"Болотный огонёк","advice":"Гаснет, когда рядом Слухач. Верь ему","tint":Color("8af7e6")},
	{"name":"Ёж в сапогах","advice":"Топает за спиной. Остановись, и он подарит время","tint":Color("e9c49b")},
	{"name":"Двойник","advice":"Машет издалека. Не подходи, брось камешек","tint":Color("b8c4d6")},
	{"name":"Сбежавшая метла","advice":"Поймай её: 7 секунд быстрого бега","tint":Color("ffd97a")},
	{"name":"Сундук-привереда","advice":"Наколдуй то, что просит. Осечка тоже годится","tint":Color("e2b355")},
	{"name":"Жаба-сумка","advice":"Носит предмет. Раздулась — покажи «Тихо!» на B","tint":Color("a5d67a")},
	{"name":"Глазач","advice":"Видит свет издалека. Погаси кристалл на F","tint":Color("ffe08a")},
	{"name":"Нюхач","advice":"Идёт по следу. Не стой на месте","tint":Color("f0909a")},
]
var game
## Only in the real game: a forest opened directly has to stay repeatable.
var awake := false
var wait := 0.
## Written down, but not told yet.
var news: Array[int] = []
## On the screen now, in case another line pushes it away at once.
var told: Array[int] = []
var line := ""
var since := 0.

func _ready() -> void:
	game = get_parent()

static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

## A new night has nothing to say about the last one.
func begin() -> void:
	news.clear()
	told.clear()

func _process(dt: float) -> void:
	if not awake or game.closing: return
	if not told.is_empty():
		since += dt
		if game.hud.notice.text!=line: news = told+news
		if game.hud.notice.text!=line or since>1.3: told = []
	wait -= dt
	if wait>0.: return
	wait = .25
	if not game.finished and game.player.accepts_input:
		for who in LIST.size():
			if not game.journal.knows(who) and _met(who):
				game.journal.meet(who)
				news.append(who)
	_tell()

## The line waits until nothing more important is on the screen.
func _tell() -> void:
	if news.is_empty() or game.hud.note_left>0. or game.hud.card_left>0. or game.finished or not game.player.accepts_input: return
	if game.player.bound>0. or game.player.hugged or game.hunt.mode in [game.hunt.Mode.FOLLOW,game.hunt.Mode.SEARCH]: return
	told = news.slice(0,2)
	news = news.slice(2)
	since = 0.
	line = tr("Запись в дневнике: ")+", ".join(told.map(func(i: int): return tr(LIST[i].name)))
	game.hud.flash(line,2.6)
	game.audio.say("tick",1.25)

## In front of the eyes, near enough, not behind a tree and not lost in the fog.
func _seen(at: Vector3, reach: float) -> bool:
	var p = game.player
	if p.position.distance_to(at)>minf(reach,game._env.fog_depth_end*.7): return false
	var eye: Camera3D = get_viewport().get_camera_3d()
	return eye!=null and eye.is_position_in_frustum(at) and game.kettle.clear(p,at)

func _met(who: Who) -> bool:
	var e = game.happenings
	var here := flat(game.player.position)
	match who:
		# In his paws only his face is in front of the eyes.
		Who.LISTENER, Who.GAZER, Who.SNUFFER: return game.hunt.visible and who==[Who.LISTENER,Who.GAZER,Who.SNUFFER][game.hunt.beast] and (game.player.bound>0. or _seen(game.hunt.shade.global_position+Vector3.UP*1.4,16.))
		Who.THIEF: return game.thief.visible and _seen(game.thief.position+Vector3.UP*.5,11.)
		# Until it hugs or blushes it is a stump like the others.
		Who.STUMP: return game.hugger.home>=0 and game.hugger.mode in [game.hugger.Mode.HUG,game.hugger.Mode.SULK] and (game.player.hugged or _seen(Woods.from_point(game.hugger.spot)+Vector3.UP*.6,9.))
		Who.BOWSCRAPE: return game.courtier.mode in [game.courtier.Mode.ASK,game.courtier.Mode.BOW,game.courtier.Mode.HUFF] and here.distance_to(game.courtier.spot)<8.
		Who.SHRIEKER: return range(game.shriekers.caps.size()).any(func(i): return game.shriekers.caps[i].visible and _seen(game.shriekers.caps[i].global_position+Vector3.UP*.3,5.))
		Who.HOUSE: return range(game.sleepers.homes.size()).any(func(i): return game.sleepers.mood[i]>.5 and here.distance_to(game.sleepers.homes[i][0])<12.)
		Who.WISP: return game.woods.mire!=null and game.woods.mire.lights.any(func(l): return l.visible and _seen(l.global_position,11.))
		Who.HEDGEHOG: return e.kind==e.Kind.BOOTS and e.mood==e.Mood.BOW and here.distance_to(e.from)<8.
		Who.DOUBLE: return e.kind==e.Kind.DOUBLE and e.mood!=e.Mood.MARCH and here.distance_to(e.from)<16.
		Who.BROOM: return e.kind==e.Kind.BROOM and _seen(Woods.from_point(e._broom_at())+Vector3.UP,9.)
		Who.CHEST: return e.kind==e.Kind.CHEST and _seen(Woods.from_point(e.from)+Vector3.UP*.5,8.)
		Who.TOAD: return game.toad.here() and _seen(game.toad.position+Vector3.UP*.4,4.)
	return false
