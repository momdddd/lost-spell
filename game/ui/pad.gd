extends Node
## A gamepad for the whole game. In the forest its buttons press the same keys
## a keyboard has, so there is one set of rules. Menus use the focus that Godot
## moves with the cross. Sticks go straight to the mage. While the pad is in
## use the hints on the screen name its buttons.
const DEVICE := 77
const DEAD := .22
## Below this tilt the mage walks silently.
const SOFT := .62
const LOOK := Vector2(1150.,820.)
const KEYS := {
	JOY_BUTTON_A:KEY_SPACE,JOY_BUTTON_X:KEY_E,JOY_BUTTON_Y:KEY_F,JOY_BUTTON_B:KEY_X,
	JOY_BUTTON_DPAD_UP:KEY_Q,JOY_BUTTON_DPAD_DOWN:KEY_C,JOY_BUTTON_DPAD_LEFT:KEY_G,
	JOY_BUTTON_RIGHT_STICK:KEY_V,JOY_BUTTON_BACK:KEY_TAB,
}
## The same buttons with the left trigger held.
const DEEP := {JOY_BUTTON_Y:KEY_F1,JOY_BUTTON_DPAD_DOWN:KEY_R,JOY_BUTTON_DPAD_UP:KEY_B,JOY_BUTTON_X:KEY_Z}
## Inside the book of recipes.
const BOOK := {JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_X:KEY_BACKSPACE,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_LEFT_SHOULDER:KEY_LEFT,JOY_BUTTON_RIGHT_SHOULDER:KEY_RIGHT}
const BOXES := {"WASD":"L","Shift":"L3","Пробел":"A","F":"Y","Q":"↑","V":"R3","B":"LT ↑","Tab":"View","E":"X","Esc":"Start"}
const WORDS := {"WASD":"(L)","Ctrl":"(L слегка)","Пробел":"(A)","Space":"(A)","ЛКМ":"(→)","LMB":"(→)","Shift":"(LT)","Esc":"(Start)","Tab":"(View)","F1":"(LT Y)","E":"(X)","X":"(B)","Q":"(↑)","C":"(↓)","G":"(←)","F":"(Y)","V":"(R3)","R":"(LT ↓)","B":"(LT ↑)","Z":"(LT X)"}
var game
## Is the pad the last thing touched?
var using := false
var device := 0
## The spell under the right trigger.
var chosen := 1
var ally := false
var fired := false
## Buttons held down and the keys they press, so that each is let go.
var held := {}
var dash := false
var frame: Panel
var _boxes: Array[Label] = []
var _names: Array[String] = []
var _lines: Array[Label] = []
var _word := RegEx.new()
var _digit := RegEx.new()
var _press_number := RegEx.new()
var _buzz := 0.
var _was_bound := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# After everybody who writes on the screen.
	process_priority = 100
	game = get_parent()
	_word.compile("(?<![A-Za-z(])(WASD|Ctrl|Пробел|Space|ЛКМ|LMB|Shift|Esc|Tab|F1|[EXQCGFVRBZ])(?![A-Za-z0-9)])")
	_press_number.compile("(?i)press ([1-7])(?!\\d)")
	_digit.compile("(?i)нажми ([1-7])(?!\\d)")
	for pair in [["ui_accept",JOY_BUTTON_A],["ui_cancel",JOY_BUTTON_B]]:
		var has := InputMap.action_get_events(pair[0]).any(func(e): return e is InputEventJoypadButton and e.button_index==pair[1])
		if has: continue
		var e := InputEventJoypadButton.new()
		e.device = -1
		e.button_index = pair[1]
		InputMap.action_add_event(pair[0],e)
	var hud = game.hud
	for label: Label in hud.hud.find_children("*","Label",true,false):
		if label.get_parent() is Panel and BOXES.has(label.text):
			_boxes.append(label)
			_names.append(label.text)
	_lines = [hud.tip,hud.notice,hud.grip_hint,hud.effect_hint,hud.trick,hud.lesson_how,hud.card_hint,game.wheel.centre]
	for label in hud.lesson.get_children():
		if label is Label and label.text.begins_with("F1"): _lines.append(label)
	frame = hud._panel(hud.hud,Vector2.ZERO,Vector2(114,63),Color.TRANSPARENT,hud.GOLD)
	var line: StyleBoxFlat = frame.get_theme_stylebox("panel").duplicate()
	line.bg_color = Color(hud.GOLD,.16)
	line.set_border_width_all(3)
	frame.add_theme_stylebox_override("panel",line)
	frame.hide()
	Input.joy_connection_changed.connect(_plugged)

func _plugged(id: int, on: bool) -> void:
	if on or id!=device or not using: return
	use(false)
	if playing(): game.toggle_pause()

## In the forest with nothing on top of it.
func playing() -> bool:
	return not game.closing and not game.title.visible and not game.fitting.visible and not game.hud.menu.visible and not get_tree().paused

func use(on: bool) -> void:
	if on==using: return
	using = on
	for i in _boxes.size(): _boxes[i].text = BOXES[_names[i]] if on else _names[i]
	# The mouse was touched with the wheel open: nothing has been chosen.
	if not on:
		game.wheel.close()
		_let_go()
	# The fitting room has its own arrow keys, its buttons take focus for the pad only.
	for b: Button in game.fitting.find_children("*","Button",true,false):
		b.focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
	if game.fitting.folk.visible: game.fitting._show_folk()

func _let_go() -> void:
	for button: int in held.keys(): _key(held[button],false)
	held.clear()
	game.player.stick = Vector2.ZERO
	game.player.dash = false
	dash = false
	ally = false
	fired = false

func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.device = DEVICE
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	e.shift_pressed = ally and down
	Input.parse_input_event(e)

func _input(event: InputEvent) -> void:
	if event.device==DEVICE and event is InputEventKey: return
	if event is InputEventJoypadButton:
		device = event.device
		if event.pressed: use(true)
		_press(event.button_index,event.pressed)
	elif event is InputEventJoypadMotion:
		if absf(event.axis_value)>.5:
			device = event.device
			use(true)
		if event.axis==JOY_AXIS_TRIGGER_LEFT: ally = event.axis_value>.4
		if event.axis==JOY_AXIS_TRIGGER_RIGHT:
			var down: bool = event.axis_value>(.35 if fired else .55)
			if down and not fired and playing() and not game.tome.on: cast()
			fired = down
	elif event is InputEventKey and event.pressed or event is InputEventMouseButton and event.pressed or event is InputEventMouseMotion and event.screen_relative.length()>3.: use(false)

func cast() -> void:
	_key((KEY_1+chosen-1) as Key,true)
	_key((KEY_1+chosen-1) as Key,false)

func _press(button: int, down: bool) -> void:
	if not down:
		if held.has(button):
			_key(held[button],false)
			held.erase(button)
		return
	if button==JOY_BUTTON_START or (button==JOY_BUTTON_B and not playing()):
		# One step back in every menu. The title screen has nowhere to go back to.
		if button==JOY_BUTTON_START and game.fitting.visible: return
		get_viewport().set_input_as_handled()
		_key(KEY_ESCAPE,true)
		_key(KEY_ESCAPE,false)
		return
	if not playing(): return
	# The cross and A belong to the mage here, not to a hidden button.
	get_viewport().set_input_as_handled()
	if game.tome.on:
		if BOOK.has(button):
			_key(BOOK[button],true)
			_key(BOOK[button],false)
		return
	match button:
		JOY_BUTTON_LEFT_SHOULDER: chosen = wrapi(chosen-1,1,8)
		JOY_BUTTON_RIGHT_SHOULDER: chosen = wrapi(chosen+1,1,8)
		JOY_BUTTON_LEFT_STICK: dash = true
		JOY_BUTTON_DPAD_RIGHT:
			if game.player.bound<=0.: game.drop(true)
		_:
			var code: int = DEEP[button] if ally and DEEP.has(button) else KEYS.get(button,0)
			if code==0: return
			held[button] = code
			_key(code as Key,true)

static func bend(raw: Vector2) -> Vector2:
	var far := raw.length()
	if far<DEAD: return Vector2.ZERO
	return raw/far*clampf((far-DEAD)/(.95-DEAD),0.,1.)

## Text with the buttons of the pad. Done twice it stays the same.
func say(line: String) -> String:
	line = _press_number.sub(line,"pick $1 and press (RT)",true).replace("mouse","(R)")
	return _swap(_digit.sub(line,"выбери $1 и нажми (RT)",true).replace("Shift + цифра","(LT + RT)").replace("мышь","(R)"))

func _swap(line: String) -> String:
	var found := _word.search_all(line)
	found.reverse()
	for m in found: line = line.substr(0,m.get_start())+tr(WORDS[m.get_string()])+line.substr(m.get_end())
	return line

func _process(dt: float) -> void:
	frame.visible = using and not game.player.ghost
	if not using: return
	if game.closing: return
	var p = game.player
	if not playing():
		_let_go_sticks()
		_hold_focus()
		return
	var left := bend(Vector2(Input.get_joy_axis(device,JOY_AXIS_LEFT_X),Input.get_joy_axis(device,JOY_AXIS_LEFT_Y)))
	var right := bend(Vector2(Input.get_joy_axis(device,JOY_AXIS_RIGHT_X),Input.get_joy_axis(device,JOY_AXIS_RIGHT_Y)))
	if left.length()<SOFT: dash = false
	p.stick = left
	p.dash = dash
	# Slow near the middle for aiming, fast at the edge for turning round.
	if p.accepts_input and right!=Vector2.ZERO: p.look(right*right.length()*LOOK*dt)
	frame.position = game.hud.slots[chosen-1][0].get_parent().position-Vector2(3,3)
	game.hud.instruction.text = tr("LB RB  Выбрать   ·   RT  Колдовать")+(tr("   ·   LT  На друга") if game.pair.connected else "")
	for label in _lines:
		if label.text: label.text = say(tr(label.text))
	_rumble(dt)

func _let_go_sticks() -> void:
	game.player.stick = Vector2.ZERO
	game.player.dash = false
	dash = false

## The claws shake the pad, and the heart knocks in it when he is near.
func _rumble(dt: float) -> void:
	_buzz -= dt
	var bound: bool = game.player.bound>game.hunt.out
	if not game.hud.options.values.rumble: return
	if bound and not _was_bound: Input.start_joy_vibration(device,.5,.9,.45)
	elif bound and _buzz<=0.:
		_buzz = .5
		Input.start_joy_vibration(device,.2,.35,.18)
	elif game.player.unease>.35 and _buzz<=0.:
		_buzz = lerpf(1.25,.62,game.player.unease)
		Input.start_joy_vibration(device,.25*game.player.unease,0.,.09)
	_was_bound = bound

## Something must always be lit for the cross to move from.
func _hold_focus() -> void:
	var now := get_viewport().gui_get_focus_owner()
	if now and now.is_visible_in_tree() and now.focus_mode==Control.FOCUS_ALL and not (now is BaseButton and now.disabled): return
	var fit = game.fitting
	var hud = game.hud
	var roots: Array = []
	if hud.options.board.visible and hud.options.board.is_visible_in_tree(): roots = [hud.options.board]
	elif game.title.visible and game.title.page.visible: roots = [game.title]
	elif fit.visible:
		if fit.book.visible: roots = [fit.book]
		elif fit.net.visible: roots = [fit.net]
		else: roots = [fit.go]
	elif hud.menu.visible: roots = [hud.menu]
	for r: Node in roots:
		for b: Node in [r]+r.find_children("*","Button",true,false):
			if b is Button and b.is_visible_in_tree() and not b.disabled and b.focus_mode==Control.FOCUS_ALL:
				b.grab_focus()
				return
