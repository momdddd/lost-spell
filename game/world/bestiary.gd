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
## On the card right now.
var told := -1
const SHOWN := 6.5
var left := 0.
var photos := {}
var places := {}
## The own eye of the diary. It sees the same forest, only brighter, and opens
## for a single frame.
var flash := SubViewport.new()
var lens := Camera3D.new()
var _shooting := false

func _ready() -> void:
	game = get_parent()
	flash.size = Vector2i(518,250)
	flash.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(flash)
	flash.add_child(lens)
	lens.fov = 34.
	lens.cull_mask &= ~game.player.HANDS
	lens.near = .3
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1d3a44")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dcecff")
	env.ambient_light_energy = 1.1
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("1d3a44")
	env.fog_depth_begin = 6.
	env.fog_depth_end = 16.
	lens.environment = env

static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

## A new night has nothing to say about the last one.
func begin() -> void:
	# Who has been written down and never shown gets a card in the next night.
	if told>=0 and left>SHOWN-2.: news.push_front(told)
	news = news.filter(game.journal.knows)
	for who in photos.keys(): if not who in news: photos.erase(who)
	told = -1
	left = 0.
	game.hud.drop_entry()

func _process(dt: float) -> void:
	if not awake or game.closing: return
	if told>=0 and not get_tree().paused:
		left -= dt
		# In the teeth or on the last table nobody reads. It comes again later.
		if _busy():
			if left>SHOWN-2.: news.push_front(told)
			left = 0.
		if left<=0.:
			told = -1
			game.hud.drop_entry()
	wait -= dt
	if wait>0.: return
	wait = .25
	if not game.finished and game.player.accepts_input:
		for who in LIST.size():
			if not game.journal.knows(who) and _met(who):
				game.journal.meet(who)
				news.append(who)
				places[who] = range(LIST.size()).filter(game.journal.knows).size()
				_shoot(who)
	_tell()

func _busy() -> bool:
	return game.finished or not game.hud.hud.visible or game.player.bound>0. or not game.player.accepts_input

## At once, even in a chase: the advice helps right then.
func _tell() -> void:
	if news.is_empty() or told>=0 or _busy() or _shooting or game.hud.card_left>0.: return
	told = news.pop_front()
	left = SHOWN
	game.hud.show_entry(LIST[told],photos.get(told),tr("Новая запись   ·   %d из %d") % [places.get(told,1),LIST.size()])
	game.feel.say("page")

## Where to point the lens, and how big the thing is.
func _subject(who: Who) -> Array:
	var e = game.happenings
	var near := func(list: Array) -> Vector3:
		list.sort_custom(func(a: Vector3,b: Vector3): return a.distance_to(game.player.position)<b.distance_to(game.player.position))
		return list[0] if list.size() else game.player.position
	match who:
		Who.LISTENER, Who.GAZER, Who.SNUFFER: return [game.hunt.shade.mask.global_position,1.5]
		Who.THIEF: return [game.thief.position+Vector3.UP*.5,.75]
		Who.STUMP: return [Woods.from_point(game.hugger.spot)+Vector3.UP*.7,1.]
		Who.BOWSCRAPE: return [Woods.from_point(game.courtier.spot)+Vector3.UP*1.3,1.3]
		Who.SHRIEKER: return [near.call(game.shriekers.caps.filter(func(c): return c.visible).map(func(c): return c.global_position))+Vector3.UP*.3,.5]
		Who.HOUSE: return [near.call(game.sleepers.homes.map(func(h): return Woods.from_point(h[0])))+Vector3.UP*1.6,2.6]
		Who.WISP: return [near.call(game.woods.mire.lights.filter(func(l): return l.visible).map(func(l): return l.global_position)),.5]
		Who.BROOM: return [Woods.from_point(e._broom_at())+Vector3.UP,1.]
		Who.DOUBLE: return [Woods.from_point(e.from)+Vector3.UP*.9,1.]
		Who.TOAD: return [game.toad.position+Vector3.UP*.3,.5]
	return [Woods.from_point(e.from)+Vector3.UP*.4,.7]

func _shoot(who: Who) -> void:
	if DisplayServer.get_name()=="headless": return
	while _shooting: await get_tree().process_frame
	_shooting = true
	var what := _subject(who)
	var at: Vector3 = what[0]
	var side: Vector3 = game.player.position+Vector3.UP-at
	if who in [Who.LISTENER,Who.GAZER,Who.SNUFFER]: side = game.hunt.shade.global_basis*Vector3(.75,0,1.)
	side.y = maxf(side.y,0.)*.3
	if side.length()<.1: side = Vector3.BACK
	# The first side without a tree in front.
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for turn in [0.,-.7,.7,-1.4,1.4,-2.2,2.2,0.]:
		lens.global_position = at+side.normalized().rotated(Vector3.UP,turn)*what[1]/tan(deg_to_rad(lens.fov*.5))+Vector3.UP*.2*what[1]
		var ray := PhysicsRayQueryParameters3D.create(lens.global_position,at,1,[game.player.get_rid()])
		ray.hit_from_inside = true
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.position.distance_to(at)<what[1]*.6: break
	lens.look_at(at)
	flash.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var shot := flash.get_texture().get_image()
	if shot: photos[int(who)] = ImageTexture.create_from_image(shot)
	_shooting = false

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
