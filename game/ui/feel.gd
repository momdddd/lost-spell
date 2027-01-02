extends CanvasLayer
## What menus do to eyes and ears. Panels grow in and fade out, buttons give
## way under the finger, and the camp tune plays while nobody is in the forest.
## The menus themselves only show and hide their panels as before.
const IN := .18
const OUT := .13
const SMALL := .965
const LOUD := -9.
const MUTE := -60.
const SOUNDS := {
	"tap":[preload("res://sound/tap.wav"),-13.],
	"touch":[preload("res://sound/touch.wav"),-11.],
	"tome":[preload("res://sound/tome.wav"),-14.],
	"page":[preload("res://sound/page.wav"),-21.],
}
var game
var music := AudioStreamPlayer.new()
var players := {}
var moves := {}
## When each sound was last heard, so that one action never sounds twice.
var heard := {}
var steered := -1000
var woken := {}

func _ready() -> void:
	game = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Above every menu: the leaving panel fades over the one that comes.
	layer = 8
	for key in SOUNDS:
		var p := AudioStreamPlayer.new()
		p.stream = SOUNDS[key][0]
		p.volume_db = SOUNDS[key][1]
		p.bus = &"Interface"
		add_child(p)
		players[key] = p
	music.stream = game.audio._loop(preload("res://sound/camp.wav"))
	music.bus = &"Music"
	music.volume_db = MUTE
	add_child(music)
	for group in [game.hud.menu,game.fitting,game.title]:
		for b: BaseButton in group.find_children("*","BaseButton",true,false): _hook(b)
		for s: Slider in group.find_children("*","Slider",true,false): s.value_changed.connect(func(_v: float): say("touch",.9+.5*s.ratio))
	for panel in [game.hud.sheet,game.hud.options.board,game.fitting.panel,game.fitting.net,game.fitting.book,game.title.about]: _watch(panel,true,false)
	for page in [game.hud.menu,game.fitting.controls,game.title.page]: _watch(page,false,true)
	# The first screen comes without the noise of a page.
	heard.page = Time.get_ticks_msec()+400

func say(key: String, pitch := 1., gap := 70) -> void:
	var now := Time.get_ticks_msec()
	if game.closing or now-int(heard.get(key,-1000))<gap: return
	heard[key] = now
	players[key].pitch_scale = pitch
	players[key].play()

func _input(event: InputEvent) -> void:
	if (event is InputEventKey or event is InputEventJoypadButton) and event.pressed: steered = Time.get_ticks_msec()

func _hook(b: BaseButton) -> void:
	b.mouse_entered.connect(func():
		if b.disabled: return
		say("touch")
		_press(b,1.018))
	b.mouse_exited.connect(_press.bind(b,1.))
	# Focus moves by itself whenever a menu opens. Only a person is heard.
	b.focus_entered.connect(func(): if Time.get_ticks_msec()-steered<60: say("touch"))
	b.button_down.connect(_press.bind(b,.97))
	b.button_up.connect(_press.bind(b,1.))
	b.hidden.connect(func():
		_stop(b)
		b.scale = Vector2.ONE)
	if b is CheckBox: b.pressed.connect(func(): say("tap",1.16 if b.button_pressed else .9))
	else: b.pressed.connect(say.bind("tap"))

func _press(b: Control, size: float) -> void:
	_stop(b)
	b.pivot_offset = b.size*.5
	var t := _move(b)
	t.tween_property(b,"scale",Vector2.ONE*size,.07)

func _stop(c: Control) -> void:
	if moves.has(c): moves[c].kill()
	moves.erase(c)

func _move(c: Control) -> Tween:
	var t := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	moves[c] = t
	return t

## A page also goes when the whole layer it lies on does.
func _watch(panel: Control, grows: bool, whole: bool) -> void:
	var over: CanvasLayer = panel.get_canvas_layer_node()
	var was := [panel.visible and (over.visible or not whole)]
	var look := func():
		var now: bool = panel.visible and (over.visible or not whole)
		if now==was[0]: return
		was[0] = now
		if now: _come(panel,grows)
		elif whole or over.visible and woken.get(panel,-1)!=Engine.get_process_frames(): _go(panel)
	panel.visibility_changed.connect(look)
	if whole: over.visibility_changed.connect(look)
	# Left open under a hidden layer and put away as that layer comes back.
	else: over.visibility_changed.connect(func(): woken[panel] = Engine.get_process_frames())

func _come(panel: Control, grows: bool) -> void:
	_stop(panel)
	say("page",1.,150)
	panel.modulate.a = 0.
	if grows:
		panel.pivot_offset = panel.size*.5
		panel.scale = Vector2.ONE*SMALL
	var t := _move(panel).set_parallel()
	t.tween_property(panel,"modulate:a",1.,IN)
	if grows: t.tween_property(panel,"scale",Vector2.ONE,IN)

## The real panel is gone at once, so no rule has to wait for a picture. What
## fades is a copy that neither hears the mouse nor takes the focus.
func _go(panel: Control) -> void:
	_stop(panel)
	# Shown and hidden within one frame: nobody saw it, so nothing fades.
	var seen := panel.modulate.a
	if panel.get_parent() is Control: seen *= panel.get_parent().modulate.a
	if seen<.05:
		panel.modulate.a = 1.
		panel.scale = Vector2.ONE
		return
	say("page",.84,150)
	var copy: Control = panel.duplicate(0)
	panel.modulate.a = 1.
	panel.scale = Vector2.ONE
	if game.closing:
		copy.free()
		return
	for c: Control in [copy]+copy.find_children("*","Control",true,false):
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.focus_mode = Control.FOCUS_NONE
	copy.position = panel.global_position
	add_child(copy)
	copy.show()
	var t := create_tween()
	t.tween_property(copy,"modulate:a",0.,OUT)
	t.tween_callback(copy.queue_free)

func _process(dt: float) -> void:
	# In a room the forest lives on behind the mirror, and the listener with it.
	var on: bool = not game.closing and (game.title.visible or game.fitting.visible and not game.pair.active or game.finale.on and game.finale.won)
	if on and not music.playing: music.play()
	music.volume_db = move_toward(music.volume_db,LOUD if on else MUTE,dt*(38. if on else 45.))
	if not on and music.playing and music.volume_db<=MUTE: music.stop()

func finish() -> void:
	music.stop()
	for key in players: players[key].stop()
