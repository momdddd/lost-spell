extends Node
## Push to talk. The helper owns the default Windows input device while T is
## held. Only one request at a time. A cancelled request must drain through X.
enum Phase { OFF, LOADING, READY, HELD, WAIT, DRAIN, ERROR }
const MINT := Color("8cf6dc")
const HONEY := Color("ffd085")
const SPELLS := ["","Вейкапиус","Спидариус","Трансириус"]
var game
var phase := Phase.OFF
var process := {}
var ally := false
var since := 0
var volume := 0.
var toggle := CheckBox.new()
var panel: Panel
var prompt: Label
var sub: Label
var help: Label
var icon := Control.new()
var until := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	game = get_parent()
	var hud = game.hud
	var sheet: Control = hud.sheet
	toggle.position = Vector2(233,238)
	toggle.text = "Голос · T"
	toggle.tooltip_text = "Включить на эту игру. Пока держишь T, микрофон слушает.\nРаспознавание на компьютере, без отправки аудио."
	sheet.add_child(toggle)
	hud.clear_box(toggle)
	toggle.toggled.connect(enable)
	help = hud._center(sheet,556,14,"Голос выключен   ·   Микрофон работает только при удержании T",hud.GOLD)
	panel = hud._panel(hud.hud,Vector2(44,571),Vector2(386,62),Color("06181fee"),Color("6c938fbb"))
	panel.add_child(icon)
	icon.position = Vector2(32,31)
	icon.draw.connect(_draw_icon)
	prompt = hud._text(panel,Vector2(66,5),17,"",MINT,true)
	sub = hud._text(panel,Vector2(66,33),14,"",hud.CREAM)
	panel.hide()

func _draw_icon() -> void:
	var hot := phase==Phase.HELD
	var color := HONEY if hot else MINT
	icon.draw_arc(Vector2.ZERO,21,-PI/2,1.49*PI,36,Color(color,.46),1.4,true)
	if hot:
		icon.draw_arc(Vector2.ZERO,21,-PI/2,-PI/2+TAU*maxf(.01,volume),36,color,2.8,true)
		for i in range(-3,4):
			var h := 1.2+(12.-absf(i)*2.6)*volume
			icon.draw_line(Vector2(i*4.,-h),Vector2(i*4.,h),color,2.,true)
	else:
		icon.draw_line(Vector2(0,-9),Vector2.ZERO,color,7,true)
		icon.draw_arc(Vector2.ZERO,8,0,PI,18,color,1.8,true)
		icon.draw_line(Vector2(0,8),Vector2(0,13),color,2,true)
		icon.draw_line(Vector2(-5,13),Vector2(5,13),color,1.8,true)

func _show(title: String, detail: String, col := MINT) -> void:
	panel.show()
	prompt.text = title
	sub.text = detail
	prompt.add_theme_color_override("font_color",col)
	icon.queue_redraw()

func _spell_hint() -> String:
	return "  ·  ".join(SPELLS.slice(1).map(func(s): return tr(s)))

func _idle() -> void:
	_show("Удерживай T   ·   Скажи и отпусти",_spell_hint())

func _message(title: String, detail: String, col := HONEY) -> void:
	until = Time.get_ticks_msec()+2300
	_show(title,detail,col)

func _enter(state: int) -> void:
	phase = state
	since = Time.get_ticks_msec()
	until = 0
	volume = 0.
	icon.queue_redraw()

func enable(on: bool) -> void:
	shutdown()
	toggle.set_pressed_no_signal(on)
	if not on:
		_enter(Phase.OFF)
		help.text = "Голос выключен   ·   Микрофон работает только при удержании T"
		panel.hide()
		return
	var folder := OS.get_executable_path().get_base_dir()
	if OS.has_feature("editor"): folder = ProjectSettings.globalize_path("res://..").simplify_path()
	var path := folder.path_join("voice/runtime/LostVoice.exe")
	if OS.get_name()!="Windows" or not FileAccess.file_exists(path):
		_fail("Для голоса нужна сборка Windows с модулем речи")
		return
	_launch(path,[])

func _launch(path: String, args: PackedStringArray) -> void:
	process = OS.execute_with_pipe(path,args,false)
	if process.is_empty():
		_fail("Не удалось открыть модуль речи")
		return
	_enter(Phase.LOADING)
	help.text = "Загружаю русский словарь   ·   Микрофон выключен"
	_show("Загружаю словарь…","Микрофон выключен",HONEY)

func _fail(reason: String) -> void:
	shutdown()
	toggle.set_pressed_no_signal(false)
	_enter(Phase.ERROR)
	help.text = reason
	_message("Голос недоступен", "Клавиши 1, 2 и 3 работают   ·   Esc")

func _write(key: String) -> void:
	if not process.is_empty(): process.stdio.store_buffer(key.to_ascii_buffer())

func shutdown() -> void:
	if process.is_empty(): return
	if OS.is_process_running(process.pid): _write("q")
	process.stdio.close()
	process.stderr.close()
	process.clear()

func _exit_tree() -> void:
	shutdown()

func allowed() -> bool:
	return not game.closing and not game.finished and not get_tree().paused and game.player.accepts_input and game.player.bound<=0. and not game.hud.menu.visible and not game.fitting.visible and (not ally or game.pair.connected)

func cancel() -> void:
	if phase in [Phase.HELD,Phase.WAIT]:
		_enter(Phase.DRAIN)
		_write("!")
		_show("Отмена…","Заклинание прервано",HONEY)

func key(down: bool, shift: bool) -> void:
	if down:
		if phase in [Phase.OFF,Phase.ERROR]:
			game.hud.flash("Чтобы колдовать голосом, включи «Голос» в Esc",2.2)
			return
		if phase!=Phase.READY: return
		ally = shift and game.pair.connected
		if not allowed(): return
		_enter(Phase.HELD)
		_show("Включаю микрофон…","Держи T до конца слова",HONEY)
		_write("+")
	elif phase==Phase.HELD:
		if not allowed():
			cancel()
			return
		_enter(Phase.WAIT)
		_show("Распознаю…","На твоём компьютере",MINT)
		_write("-")

func _receive(code: String) -> void:
	if phase==Phase.DRAIN:
		if code=="X":
			_enter(Phase.READY)
			_idle()
		return
	if code=="F":
		_fail("Не удалось загрузить словарь")
		return
	if phase==Phase.LOADING and code=="R":
		_enter(Phase.READY)
		help.text = "T   На себя    ·    Shift + T   На друга    ·    Голос остаётся на ПК"
		_idle()
		return
	if phase not in [Phase.HELD,Phase.WAIT]: return
	if not allowed():
		cancel()
		return
	if code in ["M","L","S"]:
		_enter(Phase.READY)
		if code=="M": _message("Микрофон недоступен","Проверь доступ к микрофону в Windows")
		elif code=="L": _message("Время вышло","Удерживай T меньше четырёх секунд")
		else: _message("Не слышу голос","Удерживай T, скажи слово и отпусти")
		return
	if phase==Phase.HELD:
		if code=="O": _show(tr("Слушаю   ·   ")+tr("на друга" if ally else "на себя"),_spell_hint(),HONEY)
		elif code>="a" and code<="i":
			volume = float(code.unicode_at(0)-97)/8.
			icon.queue_redraw()
		return
	if code not in ["0","1","2","3"]: return
	_enter(Phase.READY)
	var number := code.to_int()
	if number==0:
		_message("Не разобрал заклинание","Одно слово за раз   ·   Попробуй ещё")
		return
	_message(tr("Распознано   ·   ")+tr(SPELLS[number]),tr("Цель   ·   ")+tr("Напарник" if ally else "Ты"),MINT)
	game.cast_spell(number,ally)

func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	if until and now>until:
		until = 0
		if phase==Phase.READY: _idle()
		elif phase==Phase.ERROR: panel.hide()
	if process.is_empty(): return
	if not OS.is_process_running(process.pid):
		_fail("Модуль речи остановился. Проверь установку.")
		return
	if phase in [Phase.HELD,Phase.WAIT] and not allowed(): cancel()
	var age := now-since
	if (phase==Phase.LOADING and age>25000) or (phase in [Phase.DRAIN,Phase.WAIT,Phase.HELD] and age>6000):
		_fail("Модуль речи не отвечает")
		return
	# Pipe length is the available byte count, never block the render thread.
	var err: FileAccess = process.stderr
	var channel: FileAccess = process.stdio
	var n := mini(err.get_length(),4096)
	if n>0: err.get_buffer(n)
	n = mini(channel.get_length(),256)
	if n>0:
		for value in channel.get_buffer(n):
			_receive(String.chr(value))
