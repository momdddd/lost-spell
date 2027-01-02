extends CanvasLayer
## Controls that stay responsive while the walk and 3D audio are paused.
const Chronicle := preload("res://world/chronicle.gd")
signal resume
signal replay
signal exit_requested
signal title_requested
signal change_light
signal interact
signal lush_changed(on: bool)
signal volume_changed(group: String,level: int)
signal sound_toggled(enabled: bool)
const DISPLAY := preload("res://ui/Lora.ttf")
const CREAM := Color("fff0d0")
const GOLD := Color("eebc70")
const MINT := Color("8cf6dc")
const INK := Color("09171dee")

var hud := Control.new()
var menu := Control.new()
var session: Label
var guide: Label
var clock: Label
var omen: Label
## Title of an odd night, shown large for a few seconds.
var card_title: Label
var card_hint: Label
var card_left := 0.
const CARD := 6.
var lives: Control
var falls := 0
var objective: Label
var tip: Label
## The secret pact of the night, under the tip and on the board.
var pact: Label
var verdict: Label
var grip_hint: Label
var key_hint: Label
var context: Panel
var notice: Label
var note_left := 0.0
## A fresh line jumps out a little, 1 at the start.
var _pop := 0.
## Keys on the screen are for learning. Later the forest gets the screen back.
var played := 0.
const LEARN := 45.
var info: Label
var light_hint: Label
var hint_row := Control.new()
var title: Label
var award: Label
## The silly title replaces the list of keys when a night is over.
var report: Label
var facts: Label
var steps: Label
var calm: Label
var keys: Array[Label] = []
var description: Label
var continue_button: Button
var primary_button: Button
var options := preload("res://ui/options.gd").new()
var options_button: Button
## The pause menu itself, without the settings board.
var sheet: Panel
var wash: ColorRect
var sensitivity: HSlider
var lush: CheckBox
var sway: CheckBox
var sound: CheckBox
var volume_sliders := {}
var _readouts := {}
var dim: ShaderMaterial
var done := false
var _hud_shown := true
var third_person := false
var brewing := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.size = Vector2(1280,720)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim = ShaderMaterial.new()
	dim.shader = preload("res://ui/edges.gdshader")
	shade.material = dim
	add_child(shade)
	_setup_veil()
	add_child(hud)
	hud.size = shade.size
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_insignia)
	_setup_hearing()
	_setup_lesson()
	objective = _text(hud,Vector2(105,33),27,"Найди лесной колокол",CREAM,true)
	tip = _text(hud,Vector2(107,73),16,"Иди по тропе с фонарями",Color("d2e7df"))
	pact = _text(hud,Vector2(107,98),15,"",GOLD)
	_key(hud,Vector2(1127,41),46,"Esc")
	_text(hud,Vector2(1186,43),17,"Пауза",CREAM)
	info = _text(hud,Vector2(628,86),15,"",MINT)
	info.size.x = 603
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info.hide()
	session = _text(hud,Vector2(656,126),16,"",MINT)
	session.size.x = 574
	session.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	session.hide()
	hud.add_child(hint_row)
	_key(hint_row,Vector2(46,653),77,"WASD")
	_text(hint_row,Vector2(131,655),16,"Идти",CREAM)
	_key(hint_row,Vector2(190,653),58,"Shift")
	_text(hint_row,Vector2(256,655),16,"Бежать",CREAM)
	_key(hint_row,Vector2(338,653),82,"Пробел")
	_text(hint_row,Vector2(428,655),16,"Прыжок",CREAM)
	_key(hint_row,Vector2(513,653),33,"F")
	light_hint = _text(hint_row,Vector2(554,655),16,"Погасить свет",CREAM)
	_key(hint_row,Vector2(685,653),33,"Q")
	_text(hint_row,Vector2(726,655),16,"Где цель?",CREAM)
	_key(hint_row,Vector2(822,653),33,"Z")
	_text(hint_row,Vector2(863,655),16,"Рецепты",CREAM)
	_key(hint_row,Vector2(944,653),50,"Tab")
	_text(hint_row,Vector2(1002,655),16,"Облик",CREAM)
	_key(hint_row,Vector2(1075,653),46,"B")
	_text(hint_row,Vector2(1129,655),16,"Жест",CREAM)
	notice = _center(hud,392,21,"",CREAM,true)
	notice.add_theme_constant_override("outline_size",5)
	notice.add_theme_color_override("font_outline_color",INK)
	clock = _center(hud,34,26,"",CREAM,true)
	lives = Control.new()
	lives.position = Vector2(640,82)
	hud.add_child(lives)
	lives.draw.connect(_draw_lives)
	guide = _center(hud,122,18,"",MINT)
	omen = _center(hud,96,15,"",GOLD)
	card_title = _center(hud,196,38,"",CREAM,true)
	card_hint = _center(hud,250,19,"",GOLD)
	for line in [card_title,card_hint,omen]:
		line.add_theme_constant_override("outline_size",6)
		line.add_theme_color_override("font_outline_color",INK)
	guide.hide()
	grip_hint = _center(hud,553,16,"",MINT)
	grip_hint.add_theme_constant_override("outline_size",4)
	grip_hint.add_theme_color_override("font_outline_color",INK)
	grip_hint.hide()
	context = _panel(hud,Vector2(487,580),Vector2(306,58),INK,Color("b29767"))
	_key(context,Vector2(15,14),34,"E")
	key_hint = _text(context,Vector2(62,16),18,"Ударить в колокол",CREAM)
	context.hide()
	_build_menu()

func _insignia() -> void:
	var pos := Vector2(65,63)
	hud.draw_circle(pos,26.0,Color("0a1b20ba"))
	hud.draw_arc(pos,26,0,TAU,48,Color("b79b68"),1.15,true)
	hud.draw_arc(pos,20,0.1,PI-0.1,30,Color("e6b67599"),1.15,true)
	for t in [-1,1]:
		var peak := pos+Vector2(0,t*33)
		hud.draw_colored_polygon(PackedVector2Array([peak+Vector2.UP*4,peak+Vector2.RIGHT*3,peak+Vector2.DOWN*4,peak+Vector2.LEFT*3]),GOLD)
	# A hand-drawn bell and the small, diamond-shaped sight.
	if brewing:
		hud.draw_arc(pos+Vector2.UP*2,11,0,PI,24,CREAM,1.8,true)
		hud.draw_line(pos+Vector2(-13,-2),pos+Vector2(13,-2),GOLD,2)
		for p in [Vector2(-5,-8),Vector2(4,-12),Vector2(3,-6)]: hud.draw_circle(pos+p,1.8,MINT)
	else:
		_bell_icon(pos)
	if third_person: return
	var sight := PackedVector2Array([Vector2(640,355),Vector2(645,360),Vector2(640,365),Vector2(635,360),Vector2(640,355)])
	hud.draw_polyline(sight,Color("08151a99"),3.5,true)
	hud.draw_polyline(sight,CREAM,1.55,true)

func _bell_icon(pos: Vector2) -> void:
	var pts := PackedVector2Array()
	for point in [Vector2(-11,6),Vector2(-8,1),Vector2(-7,-6),Vector2(-4,-10),Vector2(0,-11),
			Vector2(4,-10),Vector2(7,-6),Vector2(8,1),Vector2(11,6),Vector2(-11,6)]:
		pts.append(pos+point)
	hud.draw_polyline(pts,CREAM,1.8,true)
	hud.draw_circle(pos+Vector2.DOWN*10.4,2.35,GOLD)
	hud.draw_circle(pos+Vector2.UP*14,1.9,MINT)

func _style(bg: Color, border: Color, radius := 5) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	return s

func _panel(at: Node,p: Vector2,wh: Vector2,bg: Color,border: Color) -> Panel:
	var card := Panel.new()
	card.position = p
	card.size = wh
	card.add_theme_stylebox_override("panel",_style(bg,border,clampi(int(minf(wh.x,wh.y)/8.),6,16)))
	at.add_child(card)
	return card

func _text(at: Node,p: Vector2,px: int,value: String,col: Color,display := false) -> Label:
	var txt := Label.new()
	txt.position = p
	txt.text = value
	if display: txt.add_theme_font_override("font",DISPLAY)
	txt.add_theme_font_size_override("font_size",px)
	txt.add_theme_color_override("font_color",col)
	txt.add_theme_color_override("font_shadow_color",Color("011115ee"))
	txt.add_theme_constant_override("shadow_offset_y",2)
	txt.add_theme_constant_override("shadow_outline_size",3)
	txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	at.add_child(txt)
	return txt

func _key(at: Node,p: Vector2,w: int,k: String) -> void:
	var box := _panel(at,p,Vector2(w,30),Color("071117c9"),Color("dbd6bc9c"))
	var txt := _text(box,Vector2.ZERO,15,k,CREAM)
	txt.size = box.size
	txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _center(at: Control,y: float,px: int,value: String,col: Color,display := false) -> Label:
	var txt := _text(at,Vector2(0,y),px,value,col,display)
	txt.size.x = at.size.x
	txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return txt

func _button(at: Control,y: int,value: String,action: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.position = Vector2(52,y)
	button.size = Vector2(at.size.x-104,48)
	button.add_theme_font_size_override("font_size",18)
	button.pressed.connect(action)
	at.add_child(button)
	return button

func _slider(at: Control,caption: String,y: float) -> HSlider:
	if caption: _text(at,Vector2(52,y),17,caption,CREAM)
	var slider := HSlider.new()
	slider.position = Vector2(253,y-2)
	slider.size = Vector2(222,28)
	at.add_child(slider)
	return slider

## An empty box has to be visible on the dark board as well.
func clear_box(box: CheckBox) -> void:
	for on in [false,true]:
		var picture := Image.create(18,18,false,Image.FORMAT_RGBA8)
		picture.fill(MINT)
		picture.fill_rect(Rect2i(2,2,14,14),Color("10292c"))
		if on: picture.fill_rect(Rect2i(5,5,8,8),MINT)
		box.add_theme_icon_override("checked" if on else "unchecked",ImageTexture.create_from_image(picture))

func _volume_row(at: Control,group: String,caption: String,y: float,x: float) -> void:
	_text(at,Vector2(x,y),17,caption,CREAM)
	var slider := _slider(at,"",y)
	slider.position.x = x+182
	slider.size.x = 142
	var percent := _text(at,Vector2(x+326,y+1),16,"",MINT)
	percent.size.x = 50
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(v: float):
		percent.text = "%d%%" % roundi(v)
		volume_changed.emit(group,roundi(v)))
	volume_sliders[group] = slider
	_readouts[group] = percent

func show_mix(levels: Dictionary,enabled: bool) -> void:
	for group in levels:
		volume_sliders[group].set_value_no_signal(levels[group])
		_readouts[group].text = "%d%%" % levels[group]
	sound.set_pressed_no_signal(enabled)

func _build_menu() -> void:
	add_child(menu)
	menu.size = Vector2(1280,720)
	wash = ColorRect.new()
	wash.size = menu.size
	wash.color = Color("010e14b5")
	menu.add_child(wash)
	sheet = _panel(menu,Vector2(344,60),Vector2(592,596),Color("0b1c20f6"),Color("9c8559"))
	_center(sheet,19,14,"L O S T    S P E L L      /      0.38.0",GOLD)
	title = _center(sheet,34,36,"Привал",CREAM,true)
	description = _center(sheet,86,17,"",MINT)
	award = _center(sheet,110,15,"",GOLD)
	report = _center(sheet,136,27,"",CREAM,true)
	facts = _center(sheet,172,15,"",MINT)
	steps = _center(sheet,193,14,"",CREAM)
	calm = _center(sheet,212,14,"",Color("a4beb9"))
	verdict = _center(sheet,212,14,"",GOLD)
	keys.append(_center(sheet,138,16,"WASD   Идти       Shift   Бежать       Пробел   Прыжок",CREAM))
	keys.append(_center(sheet,163,16,"E   Действие      ЛКМ   Бросить      R   Вернуть      F   Свет      B   Жест",CREAM))
	keys.append(_center(sheet,189,14,"V  Камера    Tab  Облик    Z  Книга    Q  Цель    H  Подсказки    F2  FPS    F11  Экран",GOLD))
	continue_button = _button(sheet,268,"Продолжить",func(): resume.emit())
	primary_button = _button(sheet,322,"Начать заново",func(): replay.emit())
	options_button = _button(sheet,376,"Настройки",func(): options.open())
	_button(sheet,430,"В главное меню",func(): title_requested.emit())
	_button(sheet,490,"Выйти из игры",func(): exit_requested.emit())
	add_child(options)
	options.build(self,menu)
	menu.hide()

func show_menu(won: bool,summary: String,lost := false,taken := false) -> void:
	done = won
	if not won and not lost: award.text = ""
	report.visible = won or lost
	for line in [facts,steps,calm,verdict]: line.visible = report.visible
	# One line for both: the quietest time is in the diary as well.
	if verdict.text: calm.hide()
	for line in keys: line.visible = not report.visible
	menu.show()
	hud.hide()
	title.text = "Слухач победил" if taken else "Рассвет настал" if lost else ("Портал пройден" if won else "Привал")
	description.text = summary
	primary_button.text = "Попробовать ещё раз" if lost else "Пройти ещё раз" if won else "Начать заново"
	continue_button.text = "Гулять дальше" if won else "Продолжить"
	if won: primary_button.grab_focus()
	else: continue_button.grab_focus()

## Shown once under the result. Stays hidden in an ordinary pause.
func show_award(names: String) -> void:
	award.text = tr("Новая награда: ")+names+"   ·   Tab" if names else ""

func show_report(name_text: String, line: String, night: Dictionary) -> void:
	report.text = tr("Ты сегодня   ·   ")+tr(name_text)
	facts.text = line
	steps.text = Chronicle.steps(night)
	calm.text = Chronicle.calm(night)

## The name of a special night stands in the same row, a long dare steps down,
## below the line of Q as well.
func _part() -> void:
	pact.position.y = 148. if omen.text else 98.

func show_pact(line: String, kept: bool, broken: bool) -> void:
	_part()
	pact.text = "" if not line else ("✦   " if kept else "✕   " if broken else tr("Тайный уговор:   "))+line
	pact.add_theme_color_override("font_color",Color("8af7e6") if kept else Color("a4beb9") if broken else GOLD)

func show_clock(seconds: float, running: bool) -> void:
	clock.visible = running
	if not running: return
	var s := ceili(seconds)
	clock.text = tr("До рассвета   %d:%02d") % [s/60,s%60]
	clock.modulate = Color("ff956b") if s<=120 else Color.WHITE

func show_lives(count: int) -> void:
	lives.visible = clock.visible
	if count==falls: return
	falls = count
	lives.queue_redraw()

## Three crystals. One goes dark with every catch.
func _draw_lives() -> void:
	for i in 3:
		var p := Vector2(24*(i-1),0)
		var shape := PackedVector2Array([p+Vector2(0,-9),p+Vector2(6,0),p+Vector2(0,9),p+Vector2(-6,0)])
		if i<3-falls: lives.draw_colored_polygon(shape,MINT if falls<2 else Color("ff956b"))
		shape.append(shape[0])
		lives.draw_polyline(shape,Color("06181f") if i<3-falls else Color("ffffff66"),1.4,true)

## The end of the night is played beside the board, see world/finale.gd.
func stand_aside(on: bool) -> void:
	wash.visible = not on
	sheet.position.x = 48. if on else 344.

func dismiss() -> void:
	options.close()
	menu.hide()
	hud.visible = _hud_shown

func flash(value: String, duration := 3.0) -> void:
	note_left = duration
	_pop = 1.
	notice.text = value
	notice.modulate.a = 1.0

func show_omen(title_text: String, hint: String) -> void:
	omen.text = title_text
	_part()
	card_title.text = title_text
	card_hint.text = hint
	card_left = CARD if title_text else 0.

## A card like that of an odd night, but the corner label stays empty.
## The broken edge of an egg in front of the own eyes.
var _egg: Node2D
func egg(on: bool) -> void:
	if _egg==null:
		if not on: return
		_egg = Node2D.new()
		hud.add_child(_egg)
		hud.move_child(_egg,0)
		for side in 2:
			var edge := PackedVector2Array()
			for i in 23:
				var x := -40.+1360.*i/22.
				var arch := pow(absf(x-640.)/640.,2.2)*120.
				edge.append(Vector2(x,684.-arch-(26. if i%2 else -12.)+side*13.))
			edge.append_array([Vector2(1330,760),Vector2(-50,760)])
			var rim := Polygon2D.new()
			rim.polygon = edge
			rim.color = Color("c9d4f4") if side==0 else Color("3c4566")
			_egg.add_child(rim)
	_egg.visible = on

func show_place(title_text: String, hint: String) -> void:
	show_omen(title_text,hint)
	omen.text = ""
	_part()

func set_lit(on: bool) -> void:
	light_hint.text = "Погасить свет" if on else "Зажечь свет"

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo): return
	if event.physical_keycode==KEY_F11:
		options.toggle_screen()
		return
	if event.keycode==KEY_ESCAPE or event.physical_keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if options.board.visible: options.close()
		else: resume.emit()
		return
	if menu.visible: return
	match event.physical_keycode:
		KEY_E: interact.emit()
		KEY_F: change_light.emit()
		KEY_H:
			_hud_shown = not _hud_shown
			hud.visible = _hud_shown
		KEY_F2:
			info.visible = not info.visible
			RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),info.visible)

func _process(dt: float) -> void:
	if spells and hud.visible: _refresh_spells()
	if menu.visible: return
	if hud.visible and not get_tree().paused: played += dt
	hint_row.modulate.a = move_toward(hint_row.modulate.a,1. if played<LEARN else 0.,dt)
	if instruction: instruction.modulate.a = hint_row.modulate.a
	note_left = maxf(0,note_left-dt)
	notice.modulate.a = minf(note_left*2.5,1)
	_pop = move_toward(_pop,0.,dt*6.)
	notice.pivot_offset = notice.size*.5
	notice.scale = Vector2.ONE*(1.+.14*_pop*_pop)
	context.modulate.a = move_toward(context.modulate.a,1.,dt*8.) if context.visible else 0.
	card_left = maxf(0.,card_left-dt)
	card_title.modulate.a = minf(minf(card_left,1.),(CARD-card_left)*2.5)
	card_hint.modulate.a = card_title.modulate.a
	if hud.visible and not get_tree().paused and options.watch(dt,Engine.get_frames_per_second()):
		flash("Игра тормозит? Esc, Настройки, Качество",5.)
	if info.visible:
		var screen := get_viewport().get_viewport_rid()
		info.text = tr("%d кадр/с  ·  видеокарта %.1f мс  ·  подготовка %.1f мс\nКачество: %s  ·  %s") % [Engine.get_frames_per_second(),RenderingServer.viewport_get_measured_render_time_gpu(screen),RenderingServer.viewport_get_measured_render_time_cpu(screen)+RenderingServer.get_frame_setup_time_cpu(),tr(options.QUALITY[options.values.quality].name),RenderingServer.get_video_adapter_name()]

const Magic := preload("res://magic/enchantment.gd")
var spells
var party
var slots := []
var instruction: Label
var effect_hint: Label

func setup_spells(magic, pair) -> void:
	spells = magic
	party = pair
	for i in range(1,Magic.LEARNED+1):
		var card := _panel(hud,Vector2(44+115*(i-1),470),Vector2(108,57),Color("06181fe0"),Color("64928c99"))
		var color: Color = Magic.COLORS[i]
		_key(card,Vector2(7,9),24,str(i))
		card.draw.connect(_glyph.bind(card,i,color))
		var txt := _text(card,Vector2(30,30),13,"",color)
		txt.size.x = 75
		txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var bar := ColorRect.new()
		bar.position = Vector2(5,53)
		bar.size = Vector2(98,2)
		bar.color = color
		card.add_child(bar)
		var price := _text(card,Vector2(84,4),12,str(Magic.COST[i]),Color("9fd0ff"))
		slots.append([txt,bar,price])
	_setup_mana()
	_setup_entry()
	instruction = _text(hud,Vector2(45,534),15,"",CREAM)
	effect_hint = _text(hud,Vector2(45,424),18,"",MINT,true)
	_refresh_spells()

func _glyph(card: Panel, i: int, color: Color) -> void:
	var p := Vector2(67,18)
	if i==1:
		card.draw_arc(p+Vector2.DOWN*2,10,.15,PI-.15,18,color,1.5,true)
		card.draw_polyline([p+Vector2(-6,-3),p+Vector2(0,-10),p+Vector2(6,-3)],color,2,true)
		card.draw_line(p+Vector2.UP*9,p+Vector2.DOWN*6,color,2,true)
	elif i==2:
		for x in [-7,2]:
			card.draw_polyline([p+Vector2(x,-8),p+Vector2(x+7,0),p+Vector2(x,8)],color,2.6,true)
	elif i==7:
		card.draw_arc(p+Vector2(0,-2),8,PI,TAU,14,color,2,true)
		card.draw_polyline([p+Vector2(-8,-2),p+Vector2(-8,9),p+Vector2(-4,5),p+Vector2(0,9),p+Vector2(4,5),p+Vector2(8,9),p+Vector2(8,-2)],color,2,true)
		card.draw_circle(p+Vector2(-3,-2),1.5,color)
		card.draw_circle(p+Vector2(3,-2),1.5,color)
	elif i==6:
		var lid := PackedVector2Array()
		for k in 13:
			lid.append(p+Vector2(-12+2*k,-7.*sin(PI*k/12.)))
		card.draw_polyline(lid,color,2,true)
		for k in 13: lid[k].y = p.y+7.*sin(PI*k/12.)
		card.draw_polyline(lid,color,2,true)
		card.draw_circle(p,3.2,color)
		card.draw_line(p+Vector2(-10,9),p+Vector2(10,-9),color,2.2,true)
	elif i==5:
		for r in [5.,10.]:
			card.draw_arc(p+Vector2.LEFT*9,r,-.9,.9,12,color,2,true)
		card.draw_line(p+Vector2.RIGHT*3,p+Vector2.RIGHT*13,color,2,true)
		card.draw_polyline([p+Vector2(8,-5),p+Vector2(13,0),p+Vector2(8,5)],color,2,true)
	elif i==4:
		for k in 3:
			var d := Vector2.UP.rotated(k*PI/3.)*11.
			card.draw_line(p-d,p+d,color,2,true)
			for tip: Vector2 in [d,-d]:
				var side := tip.orthogonal().normalized()*3.5
				card.draw_polyline([p+tip*.6+side,p+tip*.82,p+tip*.6-side],color,1.5,true)
	else:
		card.draw_arc(p,11,PI,TAU,20,color,2,true)
		card.draw_line(p+Vector2.LEFT*12,p+Vector2.RIGHT*12,color,2,true)
		card.draw_polyline([p+Vector2(-3,0),p+Vector2(-4,8),p+Vector2(4,8),p+Vector2(3,0)],color,1.7,true)
		card.draw_circle(p+Vector2(-3,-5),1.8,color)
		card.draw_circle(p+Vector2(4,-4),1.3,color)

func _refresh_spells() -> void:
	var n: int = spells.code
	mana.visible = spells.thirsty and falls<3
	_thirst = move_toward(_thirst,0.,get_process_delta_time()*1.4)
	if absf(_cup-spells.mana)>.4 or _thirst>0.:
		_cup = spells.mana
		mana.queue_redraw()
	for i in range(1,Magic.LEARNED+1):
		var cd: float = spells.cooldown[i]
		var slot: Array = slots[i-1]
		slot[0].text = tr("%.1f с") % cd if cd>0. else ["","Подъём","Разгон","Гриб","Лёд","Толчок","Невидим","Оживить"][i]
		slot[1].size.x = 98.*(1.-cd/Magic.DELAY[i])
		slot[2].visible = spells.thirsty
		slot[2].text = str(ceili(spells.price(i)))
		slot[2].modulate = Color.WHITE if spells.affords(i) else Color("ff8f7a")
		slot[0].get_parent().modulate.a = .35 if falls>=3 or (i==Magic.REVIVE and not party.connected) else (.4 if not spells.affords(i) else 1. if played<LEARN or n==i or n==-i or cd>0. else .5)
	instruction.text = "Shift + цифра   ·   на напарника" if party.connected else "1 – 3 и 6 на себя   ·   4 и 5 на Слухача"
	effect_hint.text = ""
	if n:
		var effect: String = Magic.MISHAPS[-n] if n<0 else Magic.NAMES[n]
		effect_hint.text = tr("%s   %.1f с    ·    X снять") % [tr(effect),spells.left]
		effect_hint.modulate = GOLD if n<0 else MINT
		if party.cursed(party.game.player):
			instruction.modulate.a = 1.
			instruction.text = "Shift + X   ·   помочь напарнику"
	elif party.cursed(party.game.player):
		effect_hint.text = "X   ·   снять чары с напарника"
		effect_hint.modulate = MINT

## Eyelids over the whole picture, 0 open, 1 shut.
var veil := ColorRect.new()
var lids := ShaderMaterial.new()
var veil_line: Label
func _setup_veil() -> void:
	veil.size = Vector2(1280,720)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lids.shader = preload("res://ui/lids.gdshader")
	veil.material = lids
	add_child(veil)
	veil.hide()
	veil_line = _center(veil,336,24,"",Color("a7b4b0"),true)

func faint(amount: float) -> void:
	veil.visible = amount>0.
	if not veil.visible and hud.modulate.a==1.: return
	lids.set_shader_parameter("shut",amount)
	hud.modulate.a = 1.-amount
	veil_line.modulate.a = smoothstep(.9,1.,amount)
	veil_line.text = "Темно. Чьи-то когти убегают прочь…"

var mana: Control
var _thirst := 0.
var _cup := 100.
func _setup_mana() -> void:
	mana = Control.new()
	mana.position = Vector2(44,456)
	mana.size = Vector2(300,10)
	hud.add_child(mana)
	mana.draw.connect(_draw_mana)

func _draw_mana() -> void:
	var full: float = spells.mana/Magic.MANA
	var tint := Color("7fc4ff").lerp(Color("ff8f7a"),clampf(_thirst,0.,1.))
	mana.draw_rect(Rect2(0,3,798,4),Color("06181fd0"))
	mana.draw_rect(Rect2(0,3,798*full,4),tint)
	# Marks where a spell becomes possible would be noise, a drop is enough.
	mana.draw_circle(Vector2(798*full,5),4.5,tint.lightened(.35))

## A new page of the diary, pinned under the panel of the hunter.
var entry: Panel
var entry_photo := TextureRect.new()
var entry_top: Label
var entry_name: Label
var entry_advice: Label
var _sliding: Tween
const ENTRY := Vector2(930,256)
func _setup_entry() -> void:
	entry = _panel(hud,Vector2(1300,ENTRY.y),Vector2(300,262),Color("0b1d22f2"),Color("b29767"))
	entry_photo.position = Vector2(12,40)
	entry_photo.size = Vector2(276,133)
	entry_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	entry_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	entry.add_child(entry_photo)
	entry_top = _text(entry,Vector2(14,10),14,"",GOLD)
	entry_name = _text(entry,Vector2(14,178),22,"",CREAM,true)
	entry_advice = _text(entry,Vector2(14,210),14,"",Color("d2e7df"))
	entry_advice.size = Vector2(272,44)
	entry_advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	entry.hide()

func show_entry(what: Dictionary, photo: Texture2D, top: String) -> void:
	entry_top.text = top
	entry_name.text = what.name
	entry_name.add_theme_color_override("font_color",what.tint)
	entry_advice.text = what.advice
	var pad = party.game.pad if party else null
	if pad and pad.using: entry_advice.text = pad.say(tr(what.advice))
	entry_photo.visible = photo!=null
	entry_photo.texture = photo
	var up := 0. if photo else 140.
	entry_name.position.y = 178.-up
	entry_advice.position.y = 210.-up
	entry.size.y = 262.-up
	entry.position = Vector2(1300,ENTRY.y)
	entry.show()
	if _sliding: _sliding.kill()
	_sliding = entry.create_tween()
	_sliding.tween_property(entry,"position:x",ENTRY.x,.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func drop_entry() -> void:
	if entry==null or not entry.visible: return
	if _sliding: _sliding.kill()
	_sliding = entry.create_tween()
	_sliding.tween_property(entry,"position:x",1300.,.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_sliding.tween_callback(entry.hide)

var alert: Panel
var status: Label
var trick: Label
var wave: Control
var ink := MINT
var audibility := 0.
var reek := 0.

func _setup_hearing() -> void:
	alert = _panel(hud,Vector2(951,166),Vector2(279,76),Color("06181fdd"),Color("808c8099"))
	wave = Control.new()
	wave.position = Vector2(33,29)
	alert.add_child(wave)
	wave.draw.connect(_sound_mark)
	status = _text(alert,Vector2(63,8),19,"",CREAM,true)
	trick = _text(alert,Vector2(15,45),14,"",CREAM)
	alert.hide()

var lesson: Panel
var lesson_title: Label
var lesson_how: Label
var lesson_count: Label
var lesson_done := false

func _setup_lesson() -> void:
	lesson = _panel(hud,Vector2(44,124),Vector2(392,92),Color("06181fe6"),Color("b29767"))
	lesson_title = _text(lesson,Vector2(54,10),20,"",CREAM,true)
	lesson_how = _text(lesson,Vector2(54,40),14,"",Color("d2e7df"))
	lesson_count = _text(lesson,Vector2(54,64),13,"",GOLD)
	var skip := _text(lesson,Vector2(232,64),13,"F1   Убрать уроки",Color("9fb5ae"))
	skip.size.x = 146
	skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lesson.draw.connect(func():
		var c := Vector2(28,26)
		lesson.draw_arc(c,12,0,TAU,30,MINT if lesson_done else GOLD,1.6,true)
		if lesson_done: lesson.draw_polyline([c+Vector2(-6,0),c+Vector2(-1,6),c+Vector2(9,-8)],MINT,2.6,true))
	lesson.hide()

func show_lesson(what: String, how: String, count: String, done_now: bool) -> void:
	lesson.show()
	lesson_title.text = what
	lesson_how.text = how
	lesson_count.text = count
	if lesson_done==done_now: return
	lesson_done = done_now
	lesson_title.add_theme_color_override("font_color",MINT if done_now else CREAM)
	lesson.queue_redraw()

func hide_lesson() -> void:
	lesson.hide()

func _sound_mark() -> void:
	wave.draw_arc(Vector2.ZERO,19,.23,TAU-.23,32,ink,1.1,true)
	for i in range(-3,4):
		var h := 1.+(10.-absf(i)*2.4)*audibility
		wave.draw_line(Vector2(i*4,-h),Vector2(i*4,h),ink,1.8,true)

func hearing(h, p) -> void:
	alert.visible = p.position.z< -2.5 or p.bound>0. or p.ghost or p.hugged or h.recharge>0.
	if not alert.visible: return
	var speed := Vector2(p.velocity.x,p.velocity.z).length()
	audibility = clampf(speed/4.3,0.,1.) if p.is_on_floor() and speed>1.46 else 0.
	# Who is near has to be heard and seen in the forest, the panel only tells
	# how loud the own feet are. The easy level still helps.
	var label := "Тебя не слышно" if audibility<=0. else ("Шаги слышно рядом" if speed<=3.2 else "Бег слышно далеко")
	if h.game.level==0 and audibility<=0. and h.shade.position.distance_to(p.position)<12.: label = "Слухач рядом"
	ink = MINT
	if audibility>.8: ink = GOLD
	var clue := "Ctrl   Тихий шаг"
	if h.beast==1:
		audibility = 1. if p.lit else 0.
		label = "Твой свет видно" if p.lit else "Ты в темноте"
		ink = GOLD if p.lit else MINT
		clue = "F   Погасить свет" if p.lit else "F   Зажечь свет"
	elif h.beast==2:
		reek = minf(reek+get_process_delta_time(),6.) if speed<.6 else maxf(0.,reek-3.*get_process_delta_time())
		audibility = clampf(reek/6.,0.,1.)
		label = "Пахнешь на весь лес" if reek>3.5 else ("Стоять опасно" if reek>2. else "За тобой тянется след")
		ink = GOLD if reek>2. else MINT
		clue = "Не стой на месте"
	match h.mode:
		2:
			if h.focus>0.:
				label = "Отвлечён"
				ink = GOLD
			else:
				label = ["Идёт на звук","Он увидел тебя","Он учуял тебя"][h.beast]
				ink = Color("ff956b")
		3:
			if h.shade.position.distance_to(p.position)<9.:
				label = "Прислушивается"
				ink = GOLD
	var friend = party.needy(p) if party else null
	trick.text = tr(clue)+"     "+(tr("C   Камешек") if h.recharge<=0. else tr("C   %.1f с") % h.recharge)
	if p.bound>0.:
		label = tr("В лапах   %.1f с") % maxf(0.,p.bound-h.out)
		if h.prowling and h.style!=h.Style.FLING: label = tr("Вырвись!   %d из %d") % [mini(h.tugs[0],h.need),h.need]
		ink = Color("ff956b")
		trick.text = tr("Пробел   Вырываться")+(tr("     E   Друг отобьёт") if party.connected else "")
	elif p.hugged:
		label = "Обнимака на спине"
		ink = GOLD
		trick.text = tr("Пробел   Стряхнуть, ещё %d     5   Толчок") % (h.game.hugger.HOPS-h.game.hugger.hops)
	elif h.game.courtier.wish(p):
		label = "Расшаркун ждёт"
		trick.text = tr("B   Повтори: %s   ·   %d с") % [tr(h.game.gestures.LIST[h.game.courtier.ask].name),ceili(h.game.courtier.left)]
		ink = GOLD
	elif friend and friend.hugged:
		label = "Друг в обнимку"
		trick.text = "Подойди и нажми E"
		ink = GOLD
	elif friend and h.out_cold(friend):
		label = "Друг без сознания"
		trick.text = "Подойди и нажми E"
		ink = GOLD
	elif friend and friend.bound>0.:
		label = "Друг в лапах"
		trick.text = "Догони и нажми E. Лёд и толчок тоже помогут"
		ink = GOLD
	elif p.ghost:
		label = "Ты призрак"
		ink = Color("bfeaf8")
		trick.text = "C   Бу!" if h.recharge<=0. else tr("C   %.1f с") % h.recharge
	status.text = label
	status.add_theme_color_override("font_color",ink)
	wave.queue_redraw()
