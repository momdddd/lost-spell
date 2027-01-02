extends Node
## The settings board inside the pause menu. Everything is kept on this
## computer and never sent over the network. Volume stays in forest_audio.gd
## and the lush forest in trail.gd, which had their own files before.
signal changed
signal closed
## The language is another one now.
signal spoken
const English := preload("res://ui/english.gd")
const SAVE := "user://options.cfg"
const QUALITY := [
	{"name":"Низкое","hint":"Для слабых ноутбуков","scale":.67,"msaa":Viewport.MSAA_DISABLED,"glow":false,"shadow":15.,"map":1024,"soft":RenderingServer.SHADOW_QUALITY_HARD},
	{"name":"Среднее","hint":"Чуть мягче картинка","scale":.85,"msaa":Viewport.MSAA_DISABLED,"glow":true,"shadow":22.,"map":2048,"soft":RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW},
	{"name":"Высокое","hint":"Всё включено","scale":1.,"msaa":Viewport.MSAA_2X,"glow":true,"shadow":29.,"map":4096,"soft":RenderingServer.SHADOW_QUALITY_SOFT_LOW},
]
const CAPS := [0,30,60,120]
const USUAL := {"quality":2,"full":false,"vsync":true,"cap":0,"fov":67.,"light":1.,"mouse":1.,"flip":false,"sway":true,"rumble":true,"lang":0}
## Game texts are written in Russian, english.gd knows the English ones.
const AUTO := 0
const RUSSIAN := 1
const ENGLISH := 2
## Windows in one of these languages starts the game in Russian.
const CLOSE := ["ru","be","kk","ky"]
const LIMITS := {"lang":[0,2],"quality":[0,2],"cap":[0,3],"fov":[60.,85.],"light":[.8,1.5],"mouse":[.25,2.8]}
## Seconds below this speed before the game mentions the settings, once.
const SLOW := 26.
const PATIENCE := 12.
## The first start tries the picture on the title screen. Milliseconds of the
## graphics card for one frame: above the first number the quality is low,
## above the second it is medium.
const HEAVY := [24.,13.]
const WARM_UP := 2.
const SAMPLES := 90
var hud
var board: Panel
var values := USUAL.duplicate()
var choices := {}
var rows := {}
var slow_for := 0.
var advised := false
var writable := true
var loading := false
var unsaved := false
## No quality was ever chosen on this computer.
var fresh := false
var warming := 0.
var samples: Array[float] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if "en" in TranslationServer.get_loaded_locales():
		# The words live longer than a night: the last hunter may still be in them.
		beast = -1
		rename(0)
		return
	var english := Translation.new()
	english.locale = "en"
	for line: String in English.WORDS: english.add_message(line,English.WORDS[line])
	TranslationServer.add_translation(english)

func read() -> void:
	values = USUAL.duplicate()
	var file := ConfigFile.new()
	var err := file.load(SAVE)
	# A damaged file is left alone instead of being replaced.
	writable = err==OK or err==ERR_FILE_NOT_FOUND
	fresh = err==ERR_FILE_NOT_FOUND or (err==OK and not file.has_section_key("options","quality"))
	if err!=OK: return
	for key in USUAL:
		var v = file.get_value("options",key,USUAL[key])
		if typeof(v)!=typeof(USUAL[key]): continue
		if v is float and not is_finite(v): continue
		values[key] = clamp(v,LIMITS[key][0],LIMITS[key][1]) if LIMITS.has(key) else v

func save() -> void:
	if not writable or not unsaved: return
	unsaved = false
	var file := ConfigFile.new()
	for key in values: file.set_value("options",key,values[key])
	if file.save(SAVE)!=OK: push_warning("Не удалось сохранить настройки.")

func build(overlay, menu: Control) -> void:
	hud = overlay
	read()
	board = hud._panel(menu,Vector2(190,58),Vector2(900,604),Color("0b1c20fa"),Color("9c8559"))
	hud._center(board,20,34,"Настройки",hud.CREAM,true)
	hud._text(board,Vector2(44,84),14,"К А Р Т И Н К А",hud.GOLD)
	_choice("quality","Качество",116,func(): return QUALITY[values.quality].name)
	_choice("full","Экран   F11",166,func(): return "Полный" if values.full else "Окно")
	_choice("cap","Кадров в секунду",216,func(): return "Без предела" if CAPS[values.cap]==0 else tr("До %d") % CAPS[values.cap])
	_slider("fov","Угол обзора",272,60.,85.,1.,func(v: float): return "%d°" % roundi(v))
	_slider("light","Яркость",312,.8,1.5,.05,func(v: float): return "%d%%" % roundi(v*100.))
	_check("vsync","Вертикальная синхронизация",350)
	hud.lush = CheckBox.new()
	hud.lush.text = "Густой лес (выключи, если тормозит)"
	hud.lush.position = Vector2(37,382)
	hud.lush.button_pressed = true
	hud.lush.toggled.connect(func(v: bool): hud.lush_changed.emit(v))
	board.add_child(hud.lush)
	hud._text(board,Vector2(480,84),14,"У П Р А В Л Е Н И Е",hud.GOLD)
	hud.sensitivity = _slider("mouse","Мышь",116,.25,2.8,.05,func(v: float): return "%.2f×" % v,480)
	_check("flip","Мышь вверх-вниз наоборот",146,473)
	hud.sway = _check("sway","Покачивание при ходьбе",174,473)
	_check("rumble","Вибрация геймпада",202,473)
	hud._text(board,Vector2(480,240),14,"З В У К",hud.GOLD)
	hud._volume_row(board,"Forest","Лес и костёр",264,480.)
	hud._volume_row(board,"Footsteps","Шаги и прыжок",291,480.)
	hud._volume_row(board,"Magic","Колокол и магия",318,480.)
	hud._volume_row(board,"Creatures","Монстры",345,480.)
	hud._volume_row(board,"Music","Музыка в меню",372,480.)
	hud._volume_row(board,"Interface","Кнопки",399,480.)
	hud.sound = CheckBox.new()
	hud.sound.text = "Звук включён"
	hud.sound.position = Vector2(473,428)
	hud.sound.button_pressed = true
	hud.sound.toggled.connect(func(v: bool): hud.sound_toggled.emit(v))
	board.add_child(hud.sound)
	_choice("lang","Язык / Language",416,func(): return "Русский" if russian() else "English")
	hud._center(board,464,14,"F2 в лесу показывает число кадров. Если меньше 30, поставь качество ниже.",Color("a4beb9"))
	var back: Button = hud._button(board,492,"Готово",close)
	back.position.x = 300
	back.size.x = 300
	var usual: Button = hud._button(board,546,"Вернуть как было",restore)
	usual.position.x = 300
	usual.size = Vector2(300,40)
	usual.add_theme_font_size_override("font_size",15)
	for box in board.find_children("*","CheckBox",true,false): hud.clear_box(box)
	board.hide()
	show_values()

func _choice(key: String, caption: String, y: float, read_out: Callable) -> void:
	hud._text(board,Vector2(44,y+8),17,caption,hud.CREAM)
	var b: Button = hud._button(board,int(y),"",func(): step(key))
	b.position.x = 226
	b.size = Vector2(194,40)
	b.add_theme_font_size_override("font_size",17)
	choices[key] = [b,read_out]

func _slider(key: String, caption: String, y: float, lo: float, hi: float, grain: float, read_out: Callable, x := 44.) -> HSlider:
	hud._text(board,Vector2(x,y),17,caption,hud.CREAM)
	var s: HSlider = hud._slider(board,"",y)
	s.position.x = x+182
	s.size.x = 142
	s.min_value = lo
	s.max_value = hi
	s.step = grain
	var label: Label = hud._text(board,Vector2(x+326,y+1),16,"",hud.MINT)
	label.size.x = 50
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(v: float):
		label.text = read_out.call(v)
		put(key,v))
	rows[key] = [s,label,read_out]
	return s

func _check(key: String, caption: String, y: float, x := 37.) -> CheckBox:
	var box := CheckBox.new()
	box.text = caption
	box.position = Vector2(x,y)
	box.toggled.connect(func(v: bool): put(key,v))
	board.add_child(box)
	rows[key] = [box]
	return box

func put(key: String, v: Variant) -> void:
	if loading or values[key]==v: return
	values[key] = v
	unsaved = true
	apply()

func step(key: String) -> void:
	match key:
		"lang": put(key,ENGLISH if russian() else RUSSIAN)
		"full": put(key,not values.full)
		"cap": put(key,(values.cap+1)%CAPS.size())
		"quality":
			fresh = false
			set_quality((values.quality+1)%QUALITY.size())
	show_values()

func set_quality(n: int) -> void:
	put("quality",n)
	# The poorest picture also thins the undergrowth, the best brings it back.
	if n==0: hud.lush.button_pressed = false
	elif n==2: hud.lush.button_pressed = true

## Fed with the card's time by the title screen. Returns true once, when the
## quality is settled. A card that reports nothing keeps the full picture.
func tune(dt: float, card_ms: float) -> bool:
	if not fresh: return false
	warming += dt
	if warming<WARM_UP or card_ms<=0.: return false
	samples.append(card_ms)
	if samples.size()<SAMPLES: return false
	fresh = false
	samples.sort()
	var usual := samples[SAMPLES/2]
	set_quality(0 if usual>HEAVY[0] else 1 if usual>HEAVY[1] else 2)
	unsaved = true
	show_values()
	save()
	return true

func show_values() -> void:
	loading = true
	for key in choices: choices[key][0].text = choices[key][1].call()
	for key in rows:
		if rows[key].size()==1: rows[key][0].button_pressed = values[key]
		else:
			rows[key][0].value = values[key]
			rows[key][1].text = rows[key][2].call(values[key])
	loading = false

func restore() -> void:
	var tongue: int = values.lang
	values = USUAL.duplicate()
	values.lang = tongue
	unsaved = true
	hud.lush.button_pressed = true
	show_values()
	apply()

## Until somebody chooses, the released game follows Windows. Started from the
## project it is Russian, so tests and screenshots do not depend on a computer.
func russian() -> bool:
	if values.lang==AUTO: return not OS.has_feature("template") or OS.get_locale_language() in CLOSE
	return values.lang==RUSSIAN

## The hunter of tonight. Every line names the listener, so the other two get
## their names at the last moment, in both languages and every case.
const BEASTS := ["Слухач","Глазач","Нюхач"]
const HUNTERS := ["Listener","Gazer","Snuffer"]
## These speak about the listener himself.
const HIS := ["Слухач","Уши Слухача","Когти Слухача","Гаснет, когда рядом Слухач. Верь ему",
	"Слухач идёт на звук. Ctrl ведёт бесшумно, C кидает камешек.",]
var beast := 0
func rename(kind: int) -> void:
	if kind==beast: return
	beast = kind
	var russian := TranslationServer.get_translation_object("ru")
	if russian==null:
		russian = Translation.new()
		russian.locale = "ru"
		TranslationServer.add_translation(russian)
	var english := TranslationServer.get_translation_object("en")
	for line: String in English.WORDS:
		if not line.contains(BEASTS[0]) or line in HIS: continue
		russian.add_message(line,line.replace(BEASTS[0],BEASTS[kind]))
		english.add_message(line,English.WORDS[line].replace(HUNTERS[0],HUNTERS[kind]))
	get_tree().root.propagate_notification(NOTIFICATION_TRANSLATION_CHANGED)

func _speak() -> void:
	var now := "ru" if russian() else "en"
	if TranslationServer.get_locale()==now: return
	TranslationServer.set_locale(now)
	spoken.emit()

## Window, frame rate and sharpness here. The forest listens to `changed`.
func apply() -> void:
	_speak()
	var now: Dictionary = QUALITY[values.quality]
	var root := get_tree().root
	root.scaling_3d_scale = now.scale
	root.msaa_3d = now.msaa
	RenderingServer.directional_shadow_atlas_set_size(now.map,true)
	RenderingServer.directional_soft_shadow_filter_set_quality(now.soft)
	RenderingServer.positional_soft_shadow_filter_set_quality(now.soft)
	Engine.max_fps = CAPS[values.cap]
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED)
		var full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
		if full!=values.full: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if values.full else DisplayServer.WINDOW_MODE_WINDOWED)
	changed.emit()

func open() -> void:
	show_values()
	board.show()
	hud.sheet.hide()
	choices.quality[0].grab_focus()

func close() -> void:
	if not board.visible: return
	board.hide()
	hud.sheet.show()
	save()
	if hud.menu.visible: hud.options_button.grab_focus()
	closed.emit()

## F11 works anywhere and is remembered like the button.
func toggle_screen() -> void:
	step("full")
	save()

## Tells a struggling player once where to look. Counts only real play.
func watch(dt: float, fps: float) -> bool:
	if advised or values.quality==0: return false
	slow_for = slow_for+dt if fps<SLOW else maxf(0.,slow_for-2.*dt)
	if slow_for<PATIENCE: return false
	advised = true
	return true
