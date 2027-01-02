extends Node3D
const Woods := preload("res://world/woods.gd")
const Maps := preload("res://world/maps.gd")
const Landmarks := preload("res://world/landmarks.gd")
const Walker := preload("res://actors/walker.gd")
const Overlay := preload("res://ui/trail_hud.gd")
const Ambience := preload("res://sound/forest_audio.gd")
const Pair := preload("res://net/pair.gd")
var voice := preload("res://voice/casting.gd").new()
var pair := Pair.new()
var tome := preload("res://ui/tome.gd").new()
const Recipes := preload("res://items/recipes.gd")
## Pins the recipe of the night. Negative rolls one, the very first night is easy.
var cook := -1
var _last_recipe := 0
var hunt := preload("res://threat/hunt.gd").new()
var thief := preload("res://threat/thief.gd").new()
var shriekers := preload("res://threat/shriekers.gd").new()
var hugger := preload("res://threat/hugger.gd").new()
var porter := preload("res://world/porter.gd").new()
var slicks := preload("res://world/slicks.gd").new()
## 0 keeps the slippery mushrooms away, for the tests.
var greasy := -1
var toad := preload("res://world/toad.gd").new()
var bestiary := preload("res://world/bestiary.gd").new()
var pact := preload("res://world/pact.gd").new()
var courtier := preload("res://threat/courtier.gd").new()
var sleepers := preload("res://threat/sleepers.gd").new()
var marvels := preload("res://world/marvels.gd").new()
## 0 and the named places keep quiet, for tests.
var magical := -1
var happenings := preload("res://world/happenings.gd").new()
## Pins the walking stump: 0 stays at home, 1 is out. Negative rolls by level.
var clingy := -1
## The same for the polite one, see threat/courtier.gd.
var polite := -1
var wild := preload("res://sound/wild.gd").new()
var feel := preload("res://ui/feel.gd").new()
var gestures := preload("res://world/gestures.gd").new()
var finale := preload("res://world/finale.gd").new()
var wheel := preload("res://ui/wheel.gd").new()
var primer := preload("res://world/primer.gd").new()
const Deeds := preload("res://world/deeds.gd")
var deeds := Deeds.new()
## How many screaming mushrooms grow. Negative: by level. None in a forest
## opened directly, tests plant their own.
var crowd := -1
## Events for the dull parts of a night. Negative: as usual, 0 none, 1 always.
var eventful := -1
## The task between brew and bell. Negative: a new one every night, 0 none.
var errands := -1
var errand := preload("res://world/errand.gd").new()
var _last_errand := 0
enum Phase { SEEK, RETURN, SAFE, LOST }
## One round: brew, bell, then leave through the gate before dawn.
## Everything here derives from values the host already sends.
const Difficulty := preload("res://world/difficulty.gd")
## Chosen on the fitting screen. In a room the host's choice rules.
var level := Difficulty.NORMAL
var chosen := Difficulty.saved()
## The place, chosen on the same screen. In a room the host decides again.
var chosen_map := 0
## The night of the day: wanted, and its number while it lasts, otherwise 0.
const DayNight := preload("res://world/daynight.gd")
var chosen_day := false
var day := 0
var haze: Node3D
var _soaked := false
var rules: Dictionary:
	get: return Difficulty.LEVELS[level]
var limit: float:
	get: return rules.limit+(Recipes.WIDE if kettle.recipe else 0.)
const GATE_REACH := 2.3
var finished: bool:
	get: return state>=Phase.SAFE
var remaining: float:
	get: return maxf(0.,limit+(Recipes.LATE if kettle.gift(Recipes.Brew.LATE) else 0.)+happenings.gained-elapsed-rules.cost*hunt.catches)
## Lost before dawn: nobody living is left.
var taken: bool:
	get: return state==Phase.LOST and remaining>0.
var portal_open: bool:
	get: return state==Phase.SAFE or (state==Phase.RETURN and kettle.completed)
## 0..1. Climbs with the clock, every catch and the bell. Full after about
## seven minutes, or after four and a half once the bell has rung.
var rage: float:
	get: return clampf(maxf(omened("fury",0.),(1.-remaining/limit)/rules.fury)+(.35 if state==Phase.RETURN else 0.),0.,1.)
var fury_stage: int:
	get: return 2 if rage>=.66 else (1 if rage>=.3 else 0)
var _told := 0
var _gloom := -1.
var _painted := -1.
const LOOKS := "user://forest.cfg"
const MOON := .2
## Nobody is seen from afar: behind the light of the own crystal there is only
## the dark, and what glows in it.
const SIGHT := 19.
const DUSK := .135
## The colour of the far dark: a hint of the colour of the place.
const NIGHT := Color("0b161d")
var _env: Environment
var _moon: DirectionalLight3D
var _sky: ShaderMaterial
var state := Phase.SEEK
var elapsed := 0.0
var hud := Overlay.new()
var audio := Ambience.new()
var _stamp := ""
var _eerie := 0.0
var _warned := false
var closing := false
## Tests repeat one particular night. Negative means a new one every round.
var night := -1
const Omens := preload("res://world/omens.gd")
var journal := preload("res://world/journal.gd").new()
var chronicle := preload("res://world/chronicle.gd").new()
## Pinned odd night. Negative rolls one, except for the very first round ever. A forest opened directly, without the
## fitting screen, stays ordinary so that tests are repeatable.
var fate := -1
var omen := 0:
	set(value):
		omen = value
		for mage in [player]+pair.friends: mage.magic.wild = omened("wild",false)
		player.weight = omened("weight",1.)
		player.snuffed = omened("dark",false)
		for item in kettle.items: item.gravity_scale = player.weight
var _warned_of := false
var _announced := false

func omened(key: String, usual: Variant) -> Variant:
	return Omens.value(omen,key,usual)
## Before the forest grows: it has to know which one it is.
func _enter_tree() -> void:
	chosen_map = Maps.saved() if choose_at_start else Maps.FOREST
	chosen_day = choose_at_start and Maps.saved_day()
	Woods.choose(chosen_map)

## Moves everybody to another place without touching mages or the connection.
func travel(n: int) -> void:
	if n==Woods.index: return
	Woods.choose(n)
	for old in [woods,site,haze]:
		remove_child(old)
		old.free()
	woods = Woods.new()
	woods.name = "Woods"
	add_child(woods)
	site = Landmarks.new()
	site.name = "Landmarks"
	add_child(site)
	_mist()
	site.build(woods)
	_obey()
	audio.settle()
	hunt.routes = preload("res://threat/routes.gd").new()
	hunt.routes.build(woods.obstacles)
	shriekers.place()
	hugger.place()
	woods.set_lush(hud.lush.button_pressed)

@onready var woods: Woods = $Woods
@onready var site: Landmarks = $Landmarks
@onready var player: Walker = $Apprentice

func _ready() -> void:
	_night()
	_mist()
	site.build(woods)
	add_child(audio)
	add_child(hud)
	add_child(kettle)
	add_child(pair)
	add_child(hunt)
	add_child(thief)
	add_child(shriekers)
	add_child(hugger)
	add_child(courtier)
	add_child(pact)
	add_child(slicks)
	add_child(porter)
	add_child(toad)
	add_child(bestiary)
	add_child(happenings)
	add_child(marvels)
	add_child(errand)
	add_child(sleepers)
	add_child(gestures)
	add_child(finale)
	add_child(wild)
	add_child(primer)
	add_child(voice)
	hud.setup_spells(player.magic,pair)
	hud.add_child(tome)
	hud.move_child(tome,hud.hud.get_index()+1)
	tome.setup(self)
	# Beside the night hints, not inside: H must not make it invisible.
	hud.add_child(wheel)
	hud.move_child(wheel,hud.hud.get_index()+1)
	wheel.setup(self)
	player.wheel = wheel
	player.magic.changed.connect(_spell_notice.bind(false))
	for f in pair.friends: f.magic.changed.connect(_spell_notice.bind(true))
	kettle.message.connect(hud.flash)
	kettle.heard.connect(audio.say)
	kettle.held_changed.connect(func(who: Node3D,mesh: Mesh):
		if who==player: player.carry(mesh)
		elif who is Pair.Partner: who.carry(mesh))
	hud.show_mix(audio.levels,audio.enabled)
	hud.volume_changed.connect(audio.set_level)
	hud.lush_changed.connect(_set_lush)
	var saved := ConfigFile.new()
	if saved.load(LOOKS)==OK and saved.get_value("forest","lush",true) is bool: hud.lush.button_pressed = saved.get_value("forest","lush",true)
	hud.sound_toggled.connect(audio.set_enabled)
	hud.resume.connect(toggle_pause)
	hud.replay.connect(_restart)
	hud.exit_requested.connect(exit_walk)
	hud.title_requested.connect(to_title)
	get_tree().auto_accept_quit = false
	hud.change_light.connect(toggle_light)
	hud.interact.connect(interact)
	hud.options.changed.connect(_obey)
	hud.options.apply()
	player.footfall.connect(func(run: bool):
		audio.wading = player.wading
		audio.on_step(run))
	player.landed.connect(audio.on_landing)
	player.lamp_changed.connect(hud.set_lit)
	bestiary.awake = choose_at_start
	if not choose_at_start:
		fate = 0
		brood = 0
		greasy = 0
		cook = 0
		crowd = 0
		clingy = 0
		polite = 0
		pact.wanted = 0
		eventful = 0
		errands = 0
	hunt.prowling = choose_at_start
	begin()
	_setup_fitting()

## Lines put together from several pieces do not change by themselves.
func _reword() -> void:
	pair.refresh()
	title.reword()
	pact._show()
	happenings.reword()
	fitting.reword()

## Settings that concern the mage and the night.
func _obey() -> void:
	var v: Dictionary = hud.options.values
	var q: Dictionary = hud.options.QUALITY[v.quality]
	player.sensitivity = v.mouse
	player.flipped = v.flip
	player.sway_enabled = v.sway
	player.sight = v.fov
	if player.stare<=0.: player.view.fov = v.fov
	_env.adjustment_enabled = not is_equal_approx(v.light,1.)
	_env.adjustment_brightness = v.light
	_env.glow_enabled = q.glow
	_moon.directional_shadow_max_distance = q.shadow
	_moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if v.quality==2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	for l in site.casters: l.shadow_enabled = v.quality>0
	# The shadows of the trunks turn with the own crystal.
	player.light.shadow_enabled = v.quality>0

func _set_lush(on: bool) -> void:
	woods.set_lush(on)
	var file := ConfigFile.new()
	file.set_value("forest","lush",on)
	if file.save(LOOKS)!=OK: push_warning("Не удалось сохранить вид леса.")

func _restart() -> void:
	if pair.active:
		if pair.guest or not finished:
			pair.stop("Совместная игра завершена")
			return
		begin()
		pair.reset_round()
	else: begin()

func begin() -> void:
	voice.cancel()
	chronicle.leave(self)
	chronicle.start()
	if fitting.visible:
		fitting.hide()
		fitting.stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
		fitting.set_process(false)
	# A guest keeps the level from the host's snapshot.
	if not pair.guest:
		day = DayNight.today() if chosen_day else 0
		level = DayNight.LEVEL if day else chosen
		travel(DayNight.place_of(day) if day else chosen_map)
	elapsed = 0.0
	_eerie = 0.0
	state = Phase.SEEK
	_stamp = ""
	site.set_awake(false)
	site.set_portal(false)
	_warned = false
	_told = 0
	_gloom = -1.
	_painted = -1.
	_soaked = false
	audio.reset()
	wild.reset()
	happenings.reset()
	errand.reset()
	sleepers.reset()
	gestures.reset()
	porter.reset()
	marvels.awake = choose_at_start and magical!=0
	marvels.reset()
	slicks.reset()
	player.magic.reset()
	for f in pair.friends: f.magic.reset()
	hunt.reset()
	kettle.reset()
	toad.reset()
	# A guest receives the places from the host.
	if not pair.guest:
		var rng := RandomNumberGenerator.new()
		rng.seed = DayNight.seed_of(day) if day else night if night>=0 else randi()
		kettle.scatter(rng)
		_order(rng.seed)
		hunt.settle(rng)
		thief.reset(rng.randi())
		omen = fate if fate>=0 else (Omens.roll(rng,0 if day else omen) if day or journal.rounds>0 else 0)
		shriekers.settle(rng,crowd if crowd>=0 else shriekers.COUNT[level])
		# Nobody meets it on the very first night.
		var luck: bool = rng.randf()<hugger.CHANCE[level] and (day or journal.rounds>0)
		hugger.settle(rng,clingy==1 if clingy>=0 else luck)
		happenings.settle(rng.randi(),eventful!=0)
		errand.settle(rng.randi(),errands,0 if day else _last_errand)
		_last_errand = errand.kind
		# The last throw, so that older nights stay what they were.
		var calls: bool = rng.randf()<courtier.CHANCE[level] and (day or journal.rounds>1)
		courtier.settle(rng.randi(),polite==1 if polite>=0 else calls)
		_invite(rng.randi())
		slicks.plant(0 if greasy==0 else rng.randi()%997+1)
		_thin(rng.randi())
	else:
		thief.reset(0)
		hugger.reset()
		courtier.reset()
	deeds = Deeds.new()
	_announced = false
	_warned_of = false
	player.reset_at(Woods.SPAWN)
	pact.reset()
	for m in [player]+pair.friends: m.magic.thirsty = choose_at_start and thirst!=0
	bestiary.begin()
	tome.begin()
	_place = {}
	primer.reset()
	hud.note_left = 0.0
	hud.context.hide()
	hud.objective.text = "Найди лесной колокол"
	hud.tip.text = "Иди по тропе с фонарями"
	_continue()

## The recipe has dice of its own, so that the rest of a night stays what it was.
func _order(number: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([number,"brew"])
	var n := cook
	if n<0:
		n = 0 if journal.rounds==0 and not day else 1+dice.randi()%(Recipes.LIST.size()-1)
		if _last_recipe==0: _last_recipe = journal.recipe
		if n==_last_recipe and n and not day: n = 1+n%(Recipes.LIST.size()-1)
	_last_recipe = n
	kettle.lay(n,dice)

## One odd neighbour a night is a meeting, both are a fair. Who was called by
## a test stays.
var company := -1
func _thin(roll: int) -> void:
	if not choose_at_start or company>=0 or clingy>=0 or polite>=0: return
	if hugger.home<0 or not courtier.out: return
	if roll%2: hugger.settle(RandomNumberGenerator.new(),false)
	else: courtier.settle(roll,false)

## One of three hunters. The first three nights introduce them one by one,
## later it is never the same twice in a row.
var brood := -1
## 0 and spells cost nothing, for tests that cast one after another.
var thirst := -1
func _invite(roll: int) -> void:
	var kind := brood
	if kind<0:
		if day: kind = roll%3
		elif journal.rounds<3: kind = journal.rounds
		else: kind = -1
		# Without a light there is nothing to see.
		if omened("dark",false) and kind==hunt.Beast.GAZER: kind = hunt.Beast.SNUFFER if day else -1
		if kind<0:
			var free := range(3).filter(func(n: int): return n!=journal.hunter-1 and not (n==hunt.Beast.GAZER and omened("dark",false)))
			kind = free[roll%free.size()]
	hunt.become(kind)

func _continue() -> void:
	audio.save_mix()
	hud.dismiss()
	finale.stop()
	get_tree().paused = false
	player.accepts_input = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func toggle_pause() -> void:
	voice.cancel()
	tome.close()
	if fitting.visible or title.visible: return
	if hud.menu.visible:
		_continue()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		player.accepts_input = false
		get_tree().paused = not pair.active
		hud.show_menu(finished,_stamp if finished else hud.objective.text,state==Phase.LOST,taken)
		if finished: finale.play()

		if pair.active:
			if not (pair.hosting and finished):
				hud.primary_button.text = "Закрыть комнату" if pair.hosting else "Выйти из комнаты"
			if not finished:
				hud.title.text = "Лес не на паузе"
				hud.description.text = "Вместе   ·   G   Передать предмет"

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		exit_walk()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not get_tree().paused and not hud.menu.visible and not fitting.visible:
		toggle_pause()

func exit_walk(code := 0) -> void:
	if await _wind_down(): get_tree().quit(code)

## The whole scene is loaded again, so nothing of the old night remains.
func to_title() -> void:
	if await _wind_down(): get_tree().change_scene_to_file("res://world/edition.tscn")

func _wind_down() -> bool:
	if closing: return false
	closing = true
	chronicle.leave(self)
	player.set_physics_process(false)
	hud.options.save()
	voice.shutdown()
	pair.stop()
	player.accepts_input = false
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	set_process(false)
	get_tree().paused = false
	audio.save_mix()
	hunt.finish()
	audio.silence()
	feel.finish()
	# The mixer runs in real time even when tests accelerate physics.
	var until := Time.get_ticks_msec()+260
	while Time.get_ticks_msec()<until:
		await get_tree().process_frame
	return true

func _unhandled_input(event: InputEvent) -> void:
	if hud.menu.visible or fitting.visible: return
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func toggle_light() -> void:
	if player.snuffed:
		hud.flash("Этой ночью кристалл не светит",1.6)
		return
	player.set_lamp(not player.lit)
	audio.spark.pitch_scale = 1.04 if player.lit else 0.72
	audio.spark.play()

## A dull knock instead of the chime.
func hush_bell() -> void:
	hud.flash(errand.SILENT[errand.kind] if kettle.completed else "Колокол молчит. Сначала свари отвар",2.2)
	audio.say("muffled")

func ring_bell(actor: Node3D = null) -> void:
	if actor==null: actor = player
	if state!=Phase.SEEK or (not pair.guest and actor.position.distance_to(Woods.BELL)>2.7): return
	if errand.blocks and not pair.guest:
		if actor==player: hush_bell()
		return
	state = Phase.RETURN
	if actor==player: player.reached = 1.0
	site.set_awake(true)
	audio.ring()
	hunt.hear(Woods.BELL,60.)
	hud.context.hide()
	hud.flash("Колокол разбудил портал" if kettle.completed else "Колокол звучит. Порталу нужен отвар",2.6)
	_eerie = 5.0

func _process(dt: float) -> void:
	if player.position.y < -5.0:
		if pair.active: player.reset_at(Woods.SPAWN)
		else: begin()
		return
	var eye := get_viewport().get_camera_3d()
	if eye: woods.follow(eye.global_position,dt)
	if woods.mire:
		woods.mire.wake(player,false)
		for f in pair.crew():
			if not f.ghost: woods.mire.wake(f,f.speed>1.3)
	var p := player.position
	if not _announced and not fitting.visible and not get_tree().paused:
		_announced = true
		if choose_at_start and journal.recipe!=kettle.recipe and not pair.guest:
			journal.recipe = kettle.recipe
			journal.save()
		if choose_at_start and journal.hunter!=hunt.beast+1:
			journal.hunter = hunt.beast+1
			journal.save()
		_told = fury_stage
		hud.show_omen(Omens.NIGHTS[omen].name,Omens.NIGHTS[omen].hint)
		if omen==0 and Woods.index!=Maps.FOREST: hud.show_place(Woods.here.name,Woods.here.hint)
	# Past the last fire: who is out there tonight.
	if not _warned_of and choose_at_start and p.z< -3.2 and not finished and hud.card_left<=0.:
		_warned_of = true
		hud.show_place(hunt.CARD,hunt.RULES[hunt.beast])
	if player.wading and not _soaked and hud.note_left<=0.:
		_soaked = true
		hud.flash("Вода! Идёшь медленно, а плеск слышно далеко",3.)
	if not finished:
		elapsed += dt
		if not _warned and remaining<=120.:
			_warned = true
			hud.flash("До рассвета две минуты!",3.)
		_darken(dt)
		_pour_mana()
		_recognise()
		player.pace = Recipes.PACE if kettle.gift(Recipes.Brew.SWIFT) else 1.
		deeds.watch(player,dt)
		chronicle.watch(self)
		if fury_stage>_told and hud.note_left<=0.:
			_told = fury_stage
			hud.flash("Слухач в ярости. Он ищет тебя" if _told==2 else "Слухач проснулся и стал злее",3.)
		if not pair.guest and (remaining<=0. or pair.mages().all(func(m): return m.ghost)):
			finish_round(true)
			return
	if site.portal_open!=portal_open:
		site.set_portal(portal_open)
		if state==Phase.RETURN:
			hud.flash("Портал открыт! Уходите" if pair.connected else "Портал открыт! Уходи",3.)
			audio.say("portal")
	hud.show_clock(remaining,not finished)
	hud.show_lives(player.falls)
	var near_bell := p.distance_to(Woods.BELL)<=2.7

	if state==Phase.SEEK:
		if errand.active: hud.tip.text = errand.TIPS[errand.kind]
		elif near_bell: hud.tip.text = "Нажми E рядом с колоколом"
		elif p.z < -16: hud.tip.text = "Прислушайся к звону"
		elif p.z < -9: hud.tip.text = Woods.here.fork
		else: hud.tip.text = "Иди по тропе с фонарями"
	elif state==Phase.RETURN:
		var previous := _eerie
		_eerie = maxf(0.0,_eerie-dt)
		if previous>3.1 and _eerie<=3.1: hud.flash("В чаще хрустнула ветка…",2.6)
		if portal_open:
			hud.tip.text = "Портал в лагере у начала тропы"
			if p.distance_to(Woods.GATE)<GATE_REACH:
				var all := pair.mages()
				var near := all.filter(func(m): return m.position.distance_to(Woods.GATE)<GATE_REACH).size()
				if all.size()>1: hud.tip.text = "Дождись напарника у портала" if all.size()==2 else tr("Дождитесь всех у портала   ·   %d из %d") % [near,all.size()]
				if all.size()>1 and not pair.ghosts().is_empty(): hud.tip.text = "Портал не пускает призраков   ·   7  Ревалиус"
				elif not pair.guest and near==all.size():
					finish_round()
					return
	update_item_hints(near_bell and state==Phase.SEEK and not player.ghost)
	if player.ghost: hud.tip.text = "Пробел   Взлететь     C   Бу!  Слухач придёт к тебе"
	elif not pair.ghosts().is_empty(): hud.tip.text = "Верни напарника: подойди, посмотри на него и нажми 7"
	hud.dim.set_shader_parameter("fear",sin(_eerie*PI/5.0))
	if not Input.is_physical_key_pressed(KEY_Q) or finished:
		hud.guide.hide()
	else:
		var target := Woods.BELL if state==Phase.SEEK else Woods.GATE
		var label := "Колокол" if state==Phase.SEEK else "Портал"
		# A ghost waits to be found, the brew can wait.
		var lost := pair.ghosts().filter(func(m): return m!=player)
		if not lost.is_empty() and not player.ghost:
			var who: Node3D = Pair._nearest(player,lost)
			target = who.position
			label = "Друг-призрак"
		elif suggest_brew():
			if kettle.owned(player):
				target = Woods.FIRE
				label = "Котёл"
			else:
				var nearest := kettle.next_item(player)
				if nearest and kettle.recipe and nearest.kind and not tome.known:
					hud.guide.text = "Где искать, знает книга   ·   Z"
					hud.guide.show()
					return
				var s: Dictionary = Woods.Wilds.site_of(Woods.here,Recipes.site(nearest.sort)) if nearest and kettle.recipe and nearest.kind else {}
				# Not where the book says any more: stolen or dropped on the way.
				var moved: bool = not s.is_empty() and tome.gone(nearest)
				if not s.is_empty() and not moved and nearest.position.distance_to(player.position)>16.:
					# The book names a place, the eyes have to do the rest.
					target = Woods.from_point(s.at)
					label = Woods.Wilds.NAMES[s.kind]
				elif nearest:
					target = nearest.position
					label = tr("Хапун, ")+tr(nearest.title) if nearest.stolen else nearest.title
				elif toad.load_():
					target = toad.position
					label = "Жаба-сумка"
		elif errand.active:
			var goal := errand.nearest(player.position)
			target = Woods.from_point(errand.spots[goal])
			label = errand.SINGLE[errand.kind]
		var turn := bearing(target)
		hud.guide.text = tr("%s %s  ·  %d м") % [tr(label),tr(turn),roundi(p.distance_to(target))]
		hud.guide.show()

## The name of a place, once a night for each.
var _place := {}
func _recognise() -> void:
	if player.position.z>-10. or player.bound>0. or hud.card_left>0.: return
	var s: Dictionary = woods.haunts.at_place(player.position)
	if s.is_empty() or _place.has(s.kind): return
	_place[s.kind] = true
	hud.show_place(Woods.Wilds.NAMES[s.kind],Recipes.TALES[s.kind+1] if tome.known and s.kind+1 in Recipes.parts(kettle.recipe) else marvels.TIPS[s.kind] if marvels.awake else "")
	feel.say("page")

## How fast the cups fill: by the fire quickly, in the dark twice as fast.
func _pour_mana() -> void:
	for m in pair.mages():
		var shining: bool = player.lit if m==player else m.lamp.visible
		m.magic.flow = (Magic.BY_FIRE if m.position.z>-3. else Magic.TRICKLE*(1. if shining else 2.))*rules.mana*(2. if kettle.gift(Recipes.Brew.DEEP) else 1.)

## The fog closes in and the moonlight turns red while the listener gets angrier.
func _darken(dt: float) -> void:
	_gloom = rage if _gloom<0. else move_toward(_gloom,rage,dt*.12)
	var owl := kettle.gift(Recipes.Brew.OWL)
	_env.fog_depth_end = lerpf(SIGHT,14.5,_gloom)*(Recipes.SEE if owl else 1.)*omened("fog",1.)*lerpf(1.,.45,happenings.murk)
	_env.ambient_light_energy = (.1 if player.snuffed else DUSK)*(1.5 if owl else 1.)*lerpf(1.,.5,happenings.shade)
	_moon.light_energy = MOON*lerpf(1.,.35,happenings.shade)
	_env.fog_light_energy = .5*lerpf(1.,.45,happenings.shade)
	_env.fog_light_color = NIGHT.lerp(Color(Woods.here.fog),.16).lerp(Color("2a1016"),_gloom)
	_env.ambient_light_color = Color(Woods.here.ambient).lerp(Color("a07a9c"),_gloom)
	_moon.light_color = Color(Woods.here.moon).lerp(Color("ff8f78"),_gloom)
	# A new sky also means new reflections of it, so only in visible steps.
	if absf(_gloom-_painted)>=.01:
		_painted = _gloom
		_sky.set_shader_parameter("fury",_gloom)
		woods.redden(_gloom)

func finish_round(lost := false) -> void:
	var spare := ceili(remaining)
	state = Phase.LOST if lost else Phase.SAFE
	if not lost: site.set_portal(true)
	hud.show_clock(0.,false)
	hud.guide.hide()
	hunt.finish()
	thief.hide()
	hugger.finish()
	courtier.finish()
	happenings.finish()
	marvels.reset()
	errand.finish()
	_darken(0.)
	if lost: _stamp = tr("Отвар %d/%d    /    Колокол %s") % [kettle.done,kettle.need,tr("звонил" if site.awakened else "молчал")]
	else: _stamp = tr("До рассвета %d:%02d") % [spare/60,spare%60]
	var record: bool = day>0 and not lost and journal.mark(day,spare)
	# The level of that night is always the same, its record says more.
	var about: String = tr(rules.name)
	if day: about = tr("Рекорд дня %s") % journal.day_time(day) if journal.day_time(day) else tr("Ночь дня")
	_stamp += tr("    /    Захваты %d    /    %s") % [hunt.catches,about]
	if Woods.index: _stamp += "    /    "+tr(Woods.here.name)
	if omen: _stamp += "    /    "+tr(Omens.NIGHTS[omen].name)
	hud.objective.text = "Слухач забрал всех" if taken else "Рассвет застал вас в лесу" if lost else "Вы ушли через портал"
	hud.tip.text = "Esc   Меню"
	hud.note_left = 0.
	journal.finish(not lost,level,omen,player.falls_total,spare,Woods.index)
	pact.finish(not lost)
	var news: String = journal.news()
	hud.show_award(news)
	if day:
		if not news: hud.award.text = (tr("Ночь дня: новый рекорд %s") if record else tr("Ночь дня: рекорд %s")) % journal.day_time(day) if journal.day_time(day) else tr("Ночь дня пока не пройдена")
	hud.verdict.text = pact.verdict()
	hud.verdict.modulate = Color.WHITE if pact.kept else Color("ffffff90")
	chronicle.finish(self,not lost)
	hud.show_report(deeds.title(not lost,player.falls_total,spare),deeds.facts(player),chronicle.nights[-1])
	if lost: audio.say("dusk")
	else: audio.safe.play()
	if pair.hosting and pair.connected: pair._send_pose(true)
	if not fitting.visible:
		if hud.menu.visible: _continue()
		toggle_pause()

func _night() -> void:
	var world := WorldEnvironment.new()
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = preload("res://world/night.gdshader")
	sky.sky_material = sky_mat
	_sky = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8395c8")
	env.ambient_light_energy = DUSK
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 3.
	env.fog_depth_end = SIGHT
	env.fog_depth_curve = 1.15
	env.fog_sky_affect = 0.0
	env.fog_density = 1.0
	env.fog_light_color = NIGHT
	env.fog_light_energy = 0.5
	env.glow_enabled = true
	env.glow_intensity = 0.72
	env.glow_bloom = 0.047
	world.environment = env
	_env = env
	add_child(world)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color("97dfff")
	moon.light_energy = MOON
	moon.rotation_degrees = Vector3(-42,156,0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 29.0
	moon.shadow_normal_bias = 1.2
	add_child(moon)
	_moon = moon

func _mist() -> void:
	haze = Node3D.new()
	haze.name = "Haze"
	add_child(haze)
	var cloud := QuadMesh.new()
	cloud.size = Vector2(11,1.85)
	var mist := ShaderMaterial.new()
	mist.shader = preload("res://world/mist.gdshader")
	cloud.material = mist
	var bank := MultiMesh.new()
	bank.transform_format = MultiMesh.TRANSFORM_3D
	bank.mesh = cloud
	bank.instance_count = 190
	for i in bank.instance_count: bank.set_instance_transform(i,Transform3D(Basis.IDENTITY,(Woods.pos(19*sin(i*2.42),8-i*0.84) if i<65 else Woods.pos(41*sin(i*2.42),-12.-(i-65)*.6))+Vector3.UP*0.54))
	var sheets := MultiMeshInstance3D.new()
	sheets.multimesh = bank
	sheets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	haze.add_child(sheets)
	var points := MultiMesh.new()
	points.transform_format = MultiMesh.TRANSFORM_3D
	var fleck := QuadMesh.new()
	var emission := ShaderMaterial.new()
	emission.shader = preload("res://world/motes.gdshader")
	fleck.size = Vector2(0.144,0.144)
	fleck.material = emission
	points.mesh = fleck
	points.instance_count = 1100
	for i in points.instance_count:
		var p := Woods.pos(18.0*sin(57.153*i),-16+26.5*cos(12.014*i)) if i<436 else Woods.pos(41.*sin(57.153*i),-50.+38.*cos(12.014*i))
		p.y += 1.72+1.29*sin(131.357*i)
		points.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
	var dust := MultiMeshInstance3D.new()
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.multimesh = points
	haze.add_child(dust)

@export var choose_at_start := false
var fitting := preload("res://ui/fitting.gd").new()
var title := preload("res://ui/title.gd").new()

var pad := preload("res://ui/pad.gd").new()

func _setup_fitting() -> void:
	add_child(fitting)
	add_child(title)
	fitting.setup(hud)
	fitting.pair = pair
	fitting.journal = journal
	fitting.chronicle = chronicle
	fitting.applied.connect(func(style: Array):
		_take_choice(style)
		_continue())
	fitting.left.connect(func(style: Array):
		_take_choice(style)
		open_title())
	title.setup(self)
	title.play.connect(_from_title)
	title.duo.connect(func():
		_from_title()
		fitting.open_net())
	title.diary.connect(func():
		_from_title()
		fitting.toggle_book())
	title.leave.connect(exit_walk)
	add_child(pad)
	add_child(feel)
	hud.options.spoken.connect(_reword)
	if choose_at_start: open_title()

func _take_choice(style: Array) -> void:
	player.avatar.wand = fitting.allowed_wand()
	player.avatar.dress(style)
	player.avatar.wear(fitting.allowed())
	player.avatar.save()
	var daily: bool = fitting.place==fitting.DAY
	if pair.guest: pass
	elif daily:
		# Midnight does not break a night that is already going on.
		if not chosen_day:
			chosen_day = true
			Maps.save(fitting.DAY)
			begin()
	elif fitting.level!=chosen or fitting.place!=chosen_map or chosen_day:
		chosen_day = false
		chosen = fitting.level
		chosen_map = fitting.place
		Difficulty.save(chosen)
		Maps.save(chosen_map)
		begin()

func open_title() -> void:
	if closing: return
	get_tree().paused = true
	player.accepts_input = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	title.open()

func _from_title() -> void:
	title.close()
	open_fitting(true)

func open_fitting(first := false) -> void:
	voice.cancel()
	if closing: return
	get_tree().paused = not pair.active
	player.accepts_input = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.hud.hide()
	fitting.level = chosen
	fitting.place = fitting.DAY if chosen_day else chosen_map
	fitting.enter(player.avatar.look,first)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode==KEY_T and not event.echo:
		if not event.pressed or (not closing and not fitting.visible and not hud.menu.visible and not get_tree().paused and player.bound<=0.):
			voice.key(event.pressed,event.shift_pressed)
		return
	if closing or fitting.visible or hud.menu.visible or get_tree().paused: return
	if event is InputEventKey and event.physical_keycode==KEY_Z and event.pressed and not event.echo:
		tome.open()
		return
	if tome.on: return
	if event is InputEventKey and event.physical_keycode==KEY_B and not event.echo:
		if event.pressed: wheel.open()
		else: wheel.finish()
		return
	if wheel.on and not (event is InputEventKey and event.physical_keycode==KEY_SPACE): return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if player.bound<=0. and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED: drop(true)
	if event is InputEventKey and event.pressed and not event.echo:
		if player.bound>0. and event.physical_keycode==KEY_SPACE:
			player.lean = Vector2(randf_range(-.05,.05),randf_range(-.05,.05))
			if pair.active:
				pair.request(Pair.Command.WRIGGLE,0,Vector3.ZERO)
			else: hunt.wriggle(player)
			return
		if player.bound>0. and event.physical_keycode!=KEY_V: return
		match event.physical_keycode:
			KEY_C:
				if hunt.recharge>0.: hud.flash(tr("Бу! через %.1f с" if player.ghost else "Камешек через %.1f с") % hunt.recharge,1.3)
				elif pair.active: pair.request(Pair.Command.PEBBLE,0,-player.view.global_basis.z)
				elif player.ghost: hunt.boo(player)
				elif hunt.pebble(player,-player.view.global_basis.z): player.reached = .83
			KEY_1, KEY_2, KEY_3:
				cast_spell(event.physical_keycode-KEY_1+1,event.shift_pressed and pair.connected)
			KEY_4:
				# Freeze always flies at the listener, Shift changes nothing.
				cast_spell(Magic.FREEZE,false)
			KEY_5:
				cast_spell(Magic.REPEL,event.shift_pressed and pair.connected)
			KEY_6:
				cast_spell(Magic.INVISIBLE,event.shift_pressed and pair.connected)
			KEY_7:
				# Revival always flies at the partner.
				cast_spell(Magic.REVIVE,true)
			KEY_X:
				cast_spell(0,pair.connected and (event.shift_pressed or not player.magic.code))
			KEY_R:
				if pair.active: pair.request(Pair.Command.RECALL,-1,Vector3.ZERO)
				else: kettle.recall()
			KEY_G:
				var obj := kettle.owned(player)
				if pair.connected and obj:
					pair.request(Pair.Command.PASS,obj.kind,Vector3.ZERO)
			KEY_V:
				player.camera_mode(not player.third)
				hud.third_person = player.third
				hud.context.position.x = 904 if player.third else 487
				hud.grip_hint.position.x = 404 if player.third else 0
				hud.hud.queue_redraw()
				hud.flash("Вид со спины" if player.third else "Вид от первого лица",1.6)
			KEY_TAB:
				get_viewport().set_input_as_handled()
				open_fitting()

const Kettle := preload("res://items/kettle.gd")
var kettle := Kettle.new()

func interact() -> void:
	if player.bound>0. or player.ghost: return
	if closing or get_tree().paused or hud.menu.visible or fitting.visible: return
	if pair.active:
		var obj := kettle.owned(player)
		if can_rescue():
			pair.request(Pair.Command.RESCUE,0,Vector3.ZERO)
			return
		if porter.carrier(player): return
		if porter.burden(player):
			pair.request(Pair.Command.LOB,0,Vector3.ZERO)
			return
		if porter.nearest(player):
			pair.request(Pair.Command.LUG,0,Vector3.ZERO)
			return
		if strange() and not (state==Phase.SEEK and player.position.distance_to(Woods.BELL)<=2.7):
			pair.request(Pair.Command.MARVEL,0,Vector3.ZERO)
			return
		if state==Phase.SEEK and player.position.distance_to(Woods.BELL)<=2.7:
			if errand.blocks: hush_bell()
			else: pair.request(Pair.Command.RING,-1,Vector3.ZERO)
		elif marvels.fresh(player): return
		elif obj:
			if kettle.near_pot(player): pair.request(Pair.Command.POUR,obj.kind,Vector3.ZERO)
			else: drop(false)
		else:
			var near := kettle.next_item(player,true)
			if near: pair.request(Pair.Command.TAKE,near.kind,Vector3.ZERO)
		return
	if state==Phase.SEEK and player.position.distance_to(Woods.BELL)<=2.7:
		ring_bell()
		return
	# The toad stands beside the mage all the time, so the place goes first. Only
	# with something in the hands she is meant.
	var hungry: bool = kettle.owned(player)!=null and toad.offer(player)
	if strange() and not hungry:
		marvels.use(player)
		return
	if toad.offer(player) and not marvels.fresh(player):
		toad.touch(player)
		return
	if marvels.fresh(player): return
	if kettle.owned(player):
		if kettle.near_pot(player):
			if kettle.add_to_pot(player):
				player.reached = 1.
		else:
			drop(false)
		return
	var item := kettle.next_item(player,true)
	if kettle.take(player,item):
		player.reached = .63

## The named place answers, unless something lies right at the feet.
func strange() -> bool:
	return marvels.ready_for(player)>=0 and (kettle.owned(player)!=null or kettle.next_item(player,true)==null)

func drop(strong: bool) -> void:
	if player.ghost: return
	if pair.active:
		if porter.burden(player):
			pair.request(Pair.Command.LOB,int(strong),Vector3.ZERO)
			return
		var obj := kettle.owned(player)
		if obj: pair.request(Pair.Command.THROW if strong else Pair.Command.PLACE,obj.kind,-player.view.global_basis.z)
		return
	if kettle.toss(player,-player.view.global_basis.z,strong):
		player.reached = .86
		hud.flash("R   Вернуть брошенные ингредиенты",2.)

## Where that is for the own eyes: ahead, behind, left or right.
func bearing(target: Vector3) -> String:
	var local := player.to_local(target)
	var angle := atan2(local.x,-local.z)
	var turn := "впереди"
	if absf(angle)>2.30: turn = "позади"
	elif angle>0.31: turn = "справа"
	elif angle< -0.31: turn = "слева"
	return turn

func can_rescue() -> bool:
	if player.ghost: return false
	var other := pair.needy(player)
	return other!=null and player.position.distance_to(other.position)<=2.65 and hunt.free_path(player.position,other.position)

func suggest_brew() -> bool:
	return not finished and not kettle.completed

func update_item_hints(at_bell: bool) -> void:
	var item := kettle.owned(player)
	var nearby := kettle.next_item(player,true) if not item and not at_bell else null
	hud.context.visible = at_bell or nearby!=null or item!=null
	if at_bell: hud.key_hint.text = "Ударить в колокол"
	elif nearby: hud.key_hint.text = tr("Взять · ")+tr(nearby.title)
	elif item: hud.key_hint.text = "Добавить в котёл" if kettle.near_pot(player) else "Положить на землю"
	var offer: String = "" if at_bell else toad.offer(player)
	if offer:
		hud.context.show()
		hud.key_hint.text = offer
	var odd: int = marvels.near(player)
	if not at_bell and strange() and not (offer and item):
		hud.context.show()
		hud.key_hint.text = marvels.ACTS[odd]
	hud.grip_hint.visible = item!=null
	if item==null and odd>=0 and marvels.rest[odd]>0. and marvels.age[odd]>3.:
		hud.grip_hint.show()
		hud.grip_hint.text = tr("Место отдыхает ещё %d с") % ceili(marvels.rest[odd])
	if item:
		hud.grip_hint.text = tr(item.title)+tr("   ·   ЛКМ  Бросить")
		if pair.connected: hud.grip_hint.text += tr("   ·   G  Передать")
	if player.bound>0. or player.ghost:
		hud.context.hide()
		hud.grip_hint.hide()
	elif can_rescue():
		hud.context.show()
		hud.key_hint.text = "Разбудить друга" if hunt.out_cold(pair.needy(player)) else "Отбить у Слухача" if pair.needy(player).bound>0. else "Отцепить Обнимаку"
	elif porter.carrier(player):
		hud.context.hide()
		hud.grip_hint.show()
		hud.grip_hint.text = "Пробел   Спрыгнуть"
	elif porter.burden(player):
		hud.context.show()
		hud.key_hint.text = "Опустить друга"
		hud.grip_hint.show()
		hud.grip_hint.text = tr("Друг-гриб")+tr("   ·   ЛКМ  Бросить")
	elif pair.connected and porter.nearest(player):
		hud.context.show()
		hud.key_hint.text = "Поднять друга-гриба"
	elif pair.connected and not item and porter.weary(player):
		hud.grip_hint.show()
		hud.grip_hint.text = "Руки устали. Подожди, и друга снова можно поднять"
	# Words of the open wheel need this place.
	if wheel.on:
		hud.context.hide()
		hud.grip_hint.hide()
	if hud.brewing!=suggest_brew():
		hud.brewing = suggest_brew()
		hud.hud.queue_redraw()
	if not hud.brewing:
		if errand.active: hud.objective.text = "%s    %d / %d" % [tr(errand.NAMES[errand.kind]),errand.done,errand.goals]
		elif state==Phase.SEEK: hud.objective.text = "Найди лесной колокол"
		elif state==Phase.RETURN: hud.objective.text = "Уходи через портал"
		return
	hud.objective.text = "%s    %d / %d" % [tr(Recipes.LIST[kettle.recipe].name),kettle.done,kettle.need]
	if at_bell: return
	if item:
		hud.tip.text = "Отнеси ингредиент к котлу у костра"
		if tome.known and not kettle.wanted(item): hud.tip.text = "Этого в рецепте нет. Котёл его выплюнет"
	else:
		hud.tip.text = "Гриб в лагере, кристалл и цветок ищи на разных тропах"
		if kettle.recipe: hud.tip.text = tome.left_over() if tome.known else "Открой книгу рецептов   ·   Z"
		elif kettle.done>0: hud.tip.text = "Удерживай Q, чтобы найти следующий"

const Magic := preload("res://magic/enchantment.gd")

func _spell_notice(code: int, remote: bool) -> void:
	if code==0: return
	if not remote and code<0: deeds.mishaps += 1
	# Every player moves their own mage, so the throw starts on that computer.
	if not remote and absi(code)==Magic.REPEL:
		player.launch(player.basis.z if code<0 else player.position-pair.thrower().position)
	var text: String = Magic.MISHAPS[-code] if code<0 else Magic.NAMES[code]
	if remote: text = tr("Напарник   ·   ")+tr(text)
	elif (absi(code)==3 or code==-Magic.INVISIBLE) and not player.third: text = tr(text)+tr("   ·   V посмотреть")
	hud.flash(text,2.1)
	audio.say("misfire" if code<0 else "cast",.84+.045*absi(code))

## Token = effect number + SLOTS for the partner.
func cast_spell(number: int, ally: bool) -> void:
	var token := number+(Magic.SLOTS if ally else 0)
	var aim := -player.view.global_basis.z
	var other := pair.pick(player,Pair.Command.CAST,token,aim)
	var error := spell_error(player,other,token,aim)
	if not error.is_empty():
		hud.flash(error,1.65)
		if number_of(token) and not player.magic.affords(number_of(token)): hud._thirst = 1.
		return
	player.reached = .92
	if number_of(token): deeds.casts += 1
	# The hands are needed. A chest may give the spell back at once, so the
	# cooldown alone does not tell.
	if number_of(token): gestures.cancel()
	pact.cast(number_of(token),ally)
	if pair.active: pair.request(Pair.Command.CAST,token,aim)
	else: perform_cast(player,other,token,aim)

func number_of(token: int) -> int:
	return token%Magic.SLOTS

## Called locally in solo play and only on the host in a room.
func perform_cast(actor: Node3D, other: Node3D, token: int, aim := Vector3.ZERO) -> void:
	var number := token%Magic.SLOTS
	var target = other.magic if token>=Magic.SLOTS else actor.magic
	var clean: bool = actor.magic.cast(target,number)
	happenings.spell(actor,number,clean)
	# A revived mage has two catches left before the next haunting.
	if clean and number==Magic.REVIVE: other.falls = 1
	if not clean or token>=Magic.SLOTS: return
	if number==Magic.FREEZE:
		match _foe(actor,number,aim):
			1: hugger.freeze()
			2: courtier.freeze()
			_: hunt.freeze()
	elif number==Magic.REPEL:
		match _foe(actor,number,aim):
			1: hugger.repel(actor)
			2: courtier.repel(actor)
			_: hunt.repel(actor)

## Who gets the ice or the push: 1 the walking stump, 2 the polite one, 0 the
## listener. The stump on the back comes first, then the listener in front.
func _foe(actor: Node3D, number: int, aim: Vector3) -> int:
	var ice := number==Magic.FREEZE
	var reach: float = hunt.FREEZE_REACH if ice else hunt.REPEL_REACH
	if aim==Vector3.ZERO: return 0
	if actor.hugged and hugger.aimed(actor,aim,reach): return 1
	if (hunt.freeze_error(actor,aim) if ice else hunt.repel_error(actor,aim)).is_empty(): return 0
	if courtier.aimed(actor,aim,reach): return 2
	return 1 if hugger.aimed(actor,aim,reach) else 0

# Run the same checks for immediate local feedback and on the host.
func spell_error(actor: Node3D, other: Node3D, token: int, aim: Vector3) -> String:
	if finished: return "Раунд окончен"
	if actor.ghost: return "Призраки не колдуют   ·   C  Бу!"
	var target := actor
	var number := token%Magic.SLOTS
	if token<0 or token>=2*Magic.SLOTS or number>Magic.LEARNED: return "Это заклинание ещё не изучено"
	if token>=Magic.SLOTS:
		if number==Magic.FREEZE: return "Фризиус направляется на Слухача"
		if not pair.connected: return "Ревалиус возвращает только напарника" if number==Magic.REVIVE else "Напарник ещё не в лесу"
		target = other
		if number==Magic.REVIVE and not other.ghost: return "Напарник и так жив"
		if other.ghost and number and number!=Magic.REVIVE: return "Призраку поможет только Ревалиус   ·   7"
		var start := actor.global_position+Vector3.UP
		var end := target.global_position+Vector3.UP
		if start.distance_to(end)>8.: return "Подойди к напарнику ближе"
		if number and start.direction_to(end).dot(aim)<.74: return "Посмотри на напарника"
		var ray := PhysicsRayQueryParameters3D.create(start,end,1,[player.get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return "Между вами преграда"
	elif number==Magic.REVIVE: return "Ревалиус возвращает только напарника"
	if target.bound>0.: return "Он без сознания. Подойди и нажми E" if target!=actor and hunt.out_cold(target) else "Он в лапах Слухача. Догони и нажми E"
	if number==0: return "" if target.magic.code else "Снимать нечего"
	if target.magic.code: return "Сначала сними чары   ·   X"
	if actor.magic.cooldown[number]>0.: return tr("Ещё %.1f с") % actor.magic.cooldown[number]
	if not actor.magic.affords(number): return tr("Не хватает маны: есть %d, нужно %d") % [actor.magic.mana,ceili(actor.magic.price(number))]
	if token<Magic.SLOTS and number in [Magic.FREEZE,Magic.REPEL] and _foe(actor,number,aim): return ""
	if number==Magic.FREEZE: return hunt.freeze_error(actor,aim)
	if number==Magic.REPEL and token<Magic.SLOTS: return hunt.repel_error(actor,aim)
	return ""
