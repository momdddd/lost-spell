extends CanvasLayer
## The first screen: the real camp at night with a few buttons over it. The
## round stands still meanwhile. The listener walks by behind the mage's back.
signal play
signal duo
signal diary
signal leave
const HUD := preload("res://ui/trail_hud.gd")
const Wizard := preload("res://actors/wizard.gd")
const Shade := preload("res://threat/shade.gd")
const Woods := preload("res://world/woods.gd")
const SEAT := Vector3(-.72,0,2.15)
const EYE := Vector3(-.55,1.42,6.1)
const AIM := Vector3(-3.35,1.5,0.)
## The listener comes from the right, stops, listens, and goes on.
const PATH := [Vector2(4.6,-7.),Vector2(.45,-5.4),Vector2(-9.,-9.5)]
const FIRST := 5.
const LAP := 30.
const WALK := 1.15
const PAUSE := 4.5
const RULES := [
	"Свари отвар: гриб в лагере, кристалл и цветок на тропах.",
	"Ударь в лесной колокол. Он разбудит портал и Слухача.",
	"Вернись в лагерь и уйди через портал до рассвета.",
	"Слухач идёт на звук. Ctrl ведёт бесшумно, C кидает камешек.",
	"Заклинания на клавишах 1–7. Иногда они выходят наоборот.",
]
var hud
var journal
var game
var version: Label
var other: Button
var page := Control.new()
var about: Panel
var buttons: Array[Button] = []
var rank: Label
var veil := ColorRect.new()
var cam := Camera3D.new()
var mage: Wizard
var stalker: Shade
var tuned: Label
var clock := 0.
var away := 0.

func setup(round_game) -> void:
	game = round_game
	hud = game.hud
	journal = game.journal
	layer = 4
	process_mode = Node.PROCESS_MODE_ALWAYS
	cam.fov = 50.
	cam.far = 78.
	add_child(cam)
	add_child(page)
	page.size = Vector2(1280,720)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The left side is darker so that words stay readable over the forest.
	var shade := TextureRect.new()
	var ramp := GradientTexture2D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.set_color(0,Color("03121af0"))
	ramp.gradient.set_color(1,Color("03121a00"))
	shade.texture = ramp
	shade.size = Vector2(760,720)
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(shade)
	hud._text(page,Vector2(68,70),74,"Lost Spell",HUD.CREAM,true)
	hud._text(page,Vector2(73,170),18,"Вари отвар, буди колокол, не шуми",HUD.MINT)
	_entry("Играть",play.emit)
	_entry("Вместе",duo.emit)
	_entry("Дневник мага",diary.emit)
	_entry("Настройки",settings)
	_entry("Об игре",show_about.bind(true))
	_entry("Выйти",leave.emit)
	var first := buttons[0]
	for state in [["normal",HUD.MINT],["hover",HUD.CREAM],["pressed",HUD.GOLD]]: first.add_theme_stylebox_override(state[0],_padded(hud._style(state[1],state[1])))
	for tone in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]: first.add_theme_color_override(tone,Color("0c2223"))
	rank = hud._text(page,Vector2(73,664),15,"",HUD.GOLD)
	version = hud._text(page,Vector2(1040,664),14,"",Color("a4beb9"))
	version.size.x = 196
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tuned = hud._text(page,Vector2(73,632),15,"",Color("a4beb9"))
	# Named in the other language, for somebody who cannot read this one.
	other = hud._button(page,36,"",func():
		hud.options.step("lang")
		hud.options.save())
	other.position.x = 1096
	other.size = Vector2(140,40)
	other.add_theme_font_size_override("font_size",16)
	other.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_build_about()
	veil.size = page.size
	veil.color = Color("02090d")
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	hud.options.closed.connect(_settings_closed)
	hide()
	set_process(false)

func reword() -> void:
	version.text = tr("Версия ")+str(ProjectSettings.get_setting("application/config/version"))
	rank.text = tr(journal.rank())+(tr("   ·   побед: %d") % journal.wins if journal.wins else "")
	tuned.text = ""
	other.text = "English" if hud.options.russian() else "Русский"

func _padded(box: StyleBoxFlat) -> StyleBoxFlat:
	box.content_margin_left = 22
	return box

func _entry(caption: String, action: Callable) -> void:
	var b: Button = hud._button(page,236+60*buttons.size(),caption,action)
	b.position.x = 70
	b.size = Vector2(290,52)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size",21)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal",_padded(hud._style(Color("10292ccc"),Color("415b58"))))
	b.add_theme_stylebox_override("hover",_padded(hud._style(Color("24524e"),HUD.MINT)))
	b.add_theme_stylebox_override("pressed",_padded(hud._style(Color("244a49"),HUD.GOLD)))
	buttons.append(b)

func _build_about() -> void:
	about = hud._panel(page,Vector2(430,70),Vector2(780,570),Color("0b1c20fa"),Color("9c8559"))
	hud._text(about,Vector2(44,30),30,"Как пережить ночь",HUD.CREAM,true)
	for i in RULES.size():
		hud._text(about,Vector2(46,90+33*i),17,str(i+1),HUD.GOLD,true)
		hud._text(about,Vector2(74,90+33*i),17,RULES[i],HUD.CREAM)
	hud._text(about,Vector2(46,268),17,"Микрофон не нужен. Всё делается с клавиатуры и мышью.",HUD.MINT)
	hud._text(about,Vector2(46,294),15,"Голосовые команды можно включить в паузе. Звук остаётся на компьютере.",Color("a4beb9"))
	hud._text(about,Vector2(44,340),22,"Из чего сделано",HUD.CREAM,true)
	hud._text(about,Vector2(46,382),15,"Движок Godot Engine, лицензия MIT. Шрифт Lora, лицензия SIL OFL 1.1.",HUD.CREAM)
	hud._text(about,Vector2(46,408),15,"Модели, звуки и код собраны для этой игры.",HUD.CREAM)
	hud._text(about,Vector2(46,434),15,"Полные тексты лицензий лежат в папке рядом с игрой.",Color("a4beb9"))
	var back: Button = hud._button(about,490,"Понятно",show_about.bind(false))
	back.position.x = 46
	back.size.x = 230
	about.hide()

func show_about(on: bool) -> void:
	about.visible = on
	for b in buttons: b.focus_mode = Control.FOCUS_NONE if on else Control.FOCUS_ALL
	if on: about.get_child(about.get_child_count()-1).grab_focus()
	else: buttons[4].grab_focus()

func settings() -> void:
	page.hide()
	hud.menu.show()
	hud.options.open()

func _settings_closed() -> void:
	if not visible: return
	hud.menu.hide()
	page.show()
	buttons[3].grab_focus()

func open() -> void:
	if not mage:
		mage = Wizard.new()
		add_child(mage)
		stalker = Shade.new()
		add_child(stalker)
	mage.trinket = game.player.avatar.trinket
	mage.wand = game.player.avatar.wand
	mage.dress(game.player.avatar.look)
	mage.position = SEAT
	mage.rotation.y = _facing(SEAT,Woods.FIRE)+1.5
	clock = 0.
	mage.show()
	stalker.hide()
	reword()
	_stir(true)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),hud.options.fresh)
	hud.hud.hide()
	show()
	page.show()
	about.hide()
	veil.color.a = 1.
	cam.make_current()
	set_process(true)
	_process(0.)
	show_about(false)
	buttons[0].grab_focus()

func close() -> void:
	if not visible: return
	hide()
	set_process(false)
	for actor in [mage,stalker]: actor.hide()
	_stir(false)
	game.player.view.make_current()

## Fire, wind and the sound of both go on while the round is paused.
func _stir(on: bool) -> void:
	var mode := Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_INHERIT
	for node in [game.site,game.woods,game.audio.wind,game.audio.fire]: node.process_mode = mode
	# The round's own creatures wait outside the picture.
	for node in [game.hunt.shade,game.thief,game.hugger]: node.visible = not on

func _facing(from: Vector3, to: Vector3) -> float:
	return atan2(to.x-from.x,to.z-from.z)

func _input(event: InputEvent) -> void:
	if not visible or not page.visible: return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if about.visible: show_about(false)

func _process(dt: float) -> void:
	clock += dt
	if hud.options.fresh:
		var screen := get_viewport().get_viewport_rid()
		if hud.options.tune(dt,RenderingServer.viewport_get_measured_render_time_gpu(screen)):
			RenderingServer.viewport_set_measure_render_time(screen,false)
			tuned.text = tr("Качество картинки подобрано: ")+tr(hud.options.QUALITY[hud.options.values.quality].name).to_lower()
	veil.color.a = move_toward(veil.color.a,0.,dt*1.1)
	# Calm drift, and none at all for those who switched swaying off.
	var drift := 1. if hud.options.values.sway else 0.
	cam.position = EYE+Vector3(.22*sin(clock*.17),.05*sin(clock*.23),0)*drift
	cam.look_at(AIM+Vector3(.12*sin(clock*.13),0,0)*drift)
	game.woods.follow(cam.global_position,dt)
	_prowl(dt)
	mage.animate(dt,0.,false,0.,0.)

func _prowl(dt: float) -> void:
	var t := fposmod(clock-FIRST,LAP) if clock>=FIRST else -1.
	var near: Vector2 = PATH[0]
	var mid: Vector2 = PATH[1]
	var far: Vector2 = PATH[2]
	var arrive := near.distance_to(mid)/WALK
	var gone := arrive+PAUSE+mid.distance_to(far)/WALK
	stalker.visible = t>=0. and t<gone
	var watching := t>arrive and t<arrive+PAUSE
	# It is only after the steps die away that the mage looks round.
	var nervous := t>gone-1.5 and t<gone+2.
	var calm := _facing(SEAT,Woods.FIRE)+1.5
	mage.rotation.y = lerp_angle(mage.rotation.y,_facing(SEAT,Vector3(mid.x,0,mid.y)) if nervous else calm,1.-exp(-dt*(9. if nervous else 3.)))
	if not stalker.visible: return
	var at := near.lerp(mid,t/arrive) if t<arrive else mid if watching else mid.lerp(far,(t-arrive-PAUSE)/(gone-arrive-PAUSE))
	var way := mid-near if t<arrive else far-mid
	var turn := atan2(way.x,way.y)
	if watching: turn = _facing(Vector3(at.x,0,at.y),EYE)
	stalker.position = Woods.pos(at.x,at.y)
	stalker.rotation.y = lerp_angle(stalker.rotation.y,turn,1.-exp(-dt*3.5)) if t>dt else turn
	stalker.sway(dt,false,watching)
