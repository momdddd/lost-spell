extends Control
## The book of recipes. The index comes first: recipes on the left, parts on
## the right, every line with its page. The mage stands and reads, the forest
## does not wait. A glance at tonight's recipe is what makes Q useful.
const HUD := preload("res://ui/trail_hud.gd")
const Recipes := preload("res://items/recipes.gd")
const Item := preload("res://items/ingredient.gd")
const Woods := preload("res://world/woods.gd")
const Wilds := preload("res://world/wilds.gd")
const MARVELS := preload("res://world/marvels.gd")
const PAPER := Color("e9d9b0")
const INK := Color("3a2618")
const FADED := Color("7c6246")
const RED := Color("a23a2a")
const SPREAD := Rect2(150,92,980,540)
const LEFT := Rect2(196,122,420,480)
const RIGHT := Rect2(664,122,420,480)
const ROW := 34.
## Spreads: 0 the index, 1 to 8 recipes, 9 to 17 parts, 18 the map.
const PARTS := 9
const MAP := 18
var game
var on := false
## The recipe that has been read. A guest learns only later which one it is.
var read := -1
var known: bool:
	get: return game.kettle.recipe==0 or read==game.kettle.recipe
	set(on): read = game.kettle.recipe if on else -1
var page := 0
var line := 0
var lines: Array[Dictionary] = []
var words: Array[Label] = []
var stage := SubViewport.new()
var model := MeshInstance3D.new()
var _turn: Tween
var _clock := 0.

func setup(round_game) -> void:
	game = round_game
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1280,720)
	pivot_offset = SPREAD.get_center()
	stage.size = Vector2i(560,420)
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("fff0d8")
	env.environment.ambient_light_energy = .75
	stage.add_child(env)
	var lamp := DirectionalLight3D.new()
	lamp.rotation = Vector3(-.8,.6,0)
	lamp.light_energy = .9
	stage.add_child(lamp)
	var eye := Camera3D.new()
	eye.position = Vector3(0,.16,.95)
	eye.rotation.x = -.15
	eye.fov = 36.
	stage.add_child(eye)
	model.material_override = Item.Batch.still_surface()
	stage.add_child(model)
	hide()

func begin() -> void:
	read = -1
	page = 0
	line = 0
	close()

func allowed() -> bool:
	return game.wheel.allowed() and not game.finished and not game.wheel.on and not game.player.ghost and not game.player.hugged

func open() -> void:
	if on or not allowed(): return
	on = true
	game.player.accepts_input = false
	game.feel.say("tome")
	game.hud.hint_row.hide()
	_show(page)
	show()
	if _turn: _turn.kill()
	scale = Vector2(.9,.84)
	modulate.a = 0.
	_turn = create_tween().set_parallel()
	_turn.tween_property(self,"scale",Vector2.ONE,.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_turn.tween_property(self,"modulate:a",1.,.14)

func close() -> void:
	if not on: return
	on = false
	game.hud.hint_row.show()
	# The pause menu and the fitting room have already taken the hands.
	if not game.hud.menu.visible and not game.fitting.visible and not game.title.visible: game.player.accepts_input = true
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _turn: _turn.kill()
	_turn = create_tween().set_parallel()
	_turn.tween_property(self,"scale",Vector2(.94,.9),.13)
	_turn.tween_property(self,"modulate:a",0.,.13)
	_turn.chain().tween_callback(hide)

## What the recipe still lacks, with the places.
func left_over() -> String:
	var missing := []
	for it in game.kettle.items:
		if game.kettle.wanted(it) and it.state!=Item.State.IN_POT: missing.append(tr(it.title))
	# Two names fit beside the clock.
	var line_of := tr("Осталось: ")+", ".join(missing.slice(0,2))
	return line_of+(tr(" и ещё %d") % (missing.size()-2) if missing.size()>2 else "")

func _input(event: InputEvent) -> void:
	if not on: return
	if event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: _step(1)
		elif event.button_index==MOUSE_BUTTON_WHEEL_UP: _step(-1)
		elif event.button_index==MOUSE_BUTTON_LEFT: _enter()
		elif event.button_index==MOUSE_BUTTON_RIGHT: _back()
		return
	if not (event is InputEventKey): return
	# F11, F2 and the voice key keep working.
	if event.physical_keycode in [KEY_F11,KEY_F2,KEY_T]: return
	get_viewport().set_input_as_handled()
	if not event.pressed: return
	match event.physical_keycode:
		KEY_W, KEY_UP: _step(-1)
		KEY_S, KEY_DOWN: _step(1)
		KEY_A, KEY_LEFT: _flip(-1)
		KEY_D, KEY_RIGHT: _flip(1)
		KEY_E, KEY_ENTER, KEY_SPACE, KEY_KP_ENTER: if not event.echo: _enter()
		KEY_Q, KEY_BACKSPACE, KEY_X: if not event.echo: _back()
		KEY_Z, KEY_ESCAPE: if not event.echo: close()

func _step(by: int) -> void:
	if lines.size()<2: return _flip(by)
	line = wrapi(line+by,0,lines.size())
	game.feel.say("touch",1.1,40)
	queue_redraw()

func _flip(by: int) -> void:
	_show(wrapi(page+by,0,MAP+1))
	game.feel.say("page",.9+.2*randf())

func _enter() -> void:
	if lines.is_empty(): return
	_show(lines[line].page)
	game.feel.say("page")

## From a part back to where it was looked up, from anywhere else to the index.
func _back() -> void:
	if page==0: return close()
	_show(0)
	game.feel.say("page",.85)

func _label(at: Vector2, px: int, value: String, tint := INK, wide := 0., fancy := false) -> Label:
	var l := Label.new()
	l.position = at
	l.text = value
	if fancy: l.add_theme_font_override("font",HUD.DISPLAY)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",tint)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wide>0.:
		l.size.x = wide
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(l)
	words.append(l)
	return l

func _row(at: Vector2, wide: float, title: String, to: int, mark := "") -> void:
	lines.append({"page":to,"at":at,"wide":wide})
	_label(at,18,title,RED if mark else INK)
	var n := _label(at+Vector2(wide-50,0),18,str(to),FADED,50.)
	n.autowrap_mode = TextServer.AUTOWRAP_OFF
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _show(n: int) -> void:
	page = n
	for l in words: l.queue_free()
	words.clear()
	lines.clear()
	line = 0
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var k = game.kettle
	if page==0:
		_label(LEFT.position,30,"Рецепты",INK,0.,true)
		for i in Recipes.LIST.size():
			_row(LEFT.position+Vector2(0,54+ROW*i),LEFT.size.x,Recipes.LIST[i].name,1+i,"*" if i==k.recipe else "")
			if i==k.recipe: line = i
		_label(LEFT.position+Vector2(0,352),15,"Красным: этого котёл хочет сегодня",RED,LEFT.size.x)
		_label(RIGHT.position,30,"Ингредиенты",INK,0.,true)
		for i in Item.NAMES.size(): _row(RIGHT.position+Vector2(0,54+ROW*i),RIGHT.size.x,Item.NAMES[i],PARTS+i,"*" if i in Recipes.parts(k.recipe) else "")
		_row(RIGHT.position+Vector2(0,54+ROW*(Item.NAMES.size()+.4)),RIGHT.size.x,"Карта леса",MAP)
	elif page<PARTS:
		var r: Dictionary = Recipes.LIST[page-1]
		var tonight: bool = page-1==k.recipe
		if tonight: known = true
		_label(LEFT.position,30,r.name,INK,LEFT.size.x,true)
		_label(LEFT.position+Vector2(0,92),16,r.tale,FADED,LEFT.size.x)
		_label(LEFT.position+Vector2(0,176),15,"Что даёт всем до рассвета",FADED)
		_label(LEFT.position+Vector2(0,200),20,r.gift,INK,LEFT.size.x)
		if page>1: _label(LEFT.position+Vector2(0,262),16,"И каждому одну потерянную попытку",FADED,LEFT.size.x)
		_label(LEFT.position+Vector2(0,310),19,"Рецепт этой ночи" if tonight else "Сегодня котёл просит другое",RED if tonight else FADED,LEFT.size.x,true)
		_label(RIGHT.position,24,"Что положить",INK,0.,true)
		var parts := Recipes.parts(page-1)
		for i in parts.size():
			var at := RIGHT.position+Vector2(0,56+84*i)
			_row(at,RIGHT.size.x,Item.NAMES[parts[i]],PARTS+parts[i],"*" if tonight else "")
			var got: bool = tonight and k.items[i].state==Item.State.IN_POT
			_label(at+Vector2(0,27),15,tr("Уже в котле") if got else tr("Уже не там. Держи Q") if tonight and i and gone(k.items[i]) else _where(parts[i]),FADED)
	elif page<MAP:
		var sort := page-PARTS
		model.mesh = Item.look(sort)[0]
		stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_label(LEFT.position,30,Item.NAMES[sort],INK,LEFT.size.x,true)
		_label(LEFT.position+Vector2(0,366),16,Recipes.TALES[sort],FADED,LEFT.size.x)
		if sort: _label(LEFT.position+Vector2(0,432),15,tr("А ещё там: ")+tr(MARVELS.TIPS[sort-1]),RED.lerp(INK,.4),LEFT.size.x)
		_label(RIGHT.position,24,_where(sort),INK,RIGHT.size.x,true)
		var used := []
		for i in Recipes.LIST.size(): if sort in Recipes.parts(i): used.append(str(i+1))
		_label(RIGHT.position+Vector2(0,448),15,tr("Нужен на страницах: ")+", ".join(used),FADED,RIGHT.size.x)
	else:
		_label(LEFT.position,30,"Карта леса",INK,0.,true)
		_label(LEFT.position+Vector2(0,54),16,Woods.here.name,FADED)
		for i in Woods.here.sites.size():
			var kind: int = Woods.here.sites[i].kind
			_row(LEFT.position+Vector2(0,100+ROW*i),LEFT.size.x,"%d.  %s" % [i+1,tr(Wilds.NAMES[kind])],PARTS+kind+1,"*" if known and kind+1 in Recipes.parts(k.recipe) else "")
	var foot := "W S  Строка   ·   E  Открыть   ·   A D  Листать   ·   Q  Указатель   ·   Z  Закрыть"
	var l := _label(Vector2(SPREAD.position.x,SPREAD.end.y+12),16,foot,HUD.CREAM,SPREAD.size.x)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if game.pad.using: l.text = "↑ ↓  Строка   ·   A  Открыть   ·   ← →  Листать   ·   X  Указатель   ·   B  Закрыть"
	queue_redraw()

## Not where the book says any more: stolen, carried or dropped on the way.
func gone(it) -> bool:
	if game.kettle.recipe==0: return false
	var at: Vector2 = Wilds.site_of(Woods.here,Recipes.site(it.sort)).at
	return Vector2(it.position.x,it.position.z).distance_to(at)>Wilds.RING+1.5

func _where(sort: int) -> String:
	if sort==0: return tr("В лагере, у бревна")
	if game.kettle.recipe==0 and sort in [1,2]: return tr("Сегодня близко, у одной из двух троп")
	return tr(Wilds.NAMES[Recipes.site(sort)])

func _process(dt: float) -> void:
	if not on: return
	if not allowed_still():
		close()
		return
	_clock += dt
	model.rotation.y = _clock*.7
	if page>=PARTS: queue_redraw()

## Teeth, dawn and menus shut the book.
func allowed_still() -> bool:
	return not (game.closing or get_tree().paused or game.finished or game.player.bound>0. or game.player.hugged or game.player.ghost or game.hud.menu.visible or game.fitting.visible or game.title.visible)

func _draw() -> void:
	draw_rect(Rect2(0,0,1280,720),Color("02080c96"))
	# Boards, a stack of pages and the fold.
	draw_style_box(_box(Color("4b2a20"),16),SPREAD.grow(14))
	for i in 3: draw_style_box(_box(PAPER.darkened(.28-.08*i),8),Rect2(SPREAD.position+Vector2(-6+2*i,4-2*i),SPREAD.size+Vector2(12-4*i,0)))
	draw_style_box(_box(PAPER,6),SPREAD)
	var fold := SPREAD.get_center().x
	for i in 14:
		var shade := Color(INK,.17*(1.-i/14.))
		draw_rect(Rect2(fold+i*3,SPREAD.position.y,3,SPREAD.size.y),shade)
		draw_rect(Rect2(fold-3-i*3,SPREAD.position.y,3,SPREAD.size.y),shade)
	for r: Rect2 in [LEFT,RIGHT]: draw_rect(r.grow(18),Color(FADED,.35),false,1.)
	# Coffee. The author worked at night as well.
	draw_arc(Vector2(1030,556),33,.4,TAU-.5,40,Color(FADED,.2),4.,true)
	if line<lines.size():
		var l: Dictionary = lines[line]
		draw_rect(Rect2(l.at+Vector2(-10,-4),Vector2(l.wide+20,32)),Color(RED,.13))
		draw_colored_polygon(PackedVector2Array([l.at+Vector2(-16,4),l.at+Vector2(-7,11),l.at+Vector2(-16,18)]),RED)
	if page==0:
		for l in lines: draw_line(l.at+Vector2(0,28),l.at+Vector2(l.wide,28),Color(FADED,.28),1.)
	elif page<PARTS and page-1==game.kettle.recipe:
		# A ribbon keeps the page of the night.
		draw_colored_polygon(PackedVector2Array([Vector2(560,78),Vector2(590,78),Vector2(590,186),Vector2(575,172),Vector2(560,186)]),RED)
	elif page>=PARTS and page<MAP:
		draw_style_box(_box(Color("2b3b3e"),10),Rect2(LEFT.position+Vector2(0,54),Vector2(420,300)))
		draw_texture_rect(stage.get_texture(),Rect2(LEFT.position+Vector2(10,59),Vector2(400,290)),false)
		_map(Rect2(RIGHT.position+Vector2(0,44),Vector2(420,392)),Recipes.site(page-PARTS))
	elif page==MAP: _map(Rect2(RIGHT.position,RIGHT.size),-1)

func _box(tint: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = tint
	s.set_corner_radius_all(radius)
	return s

## Drawn by hand, from memory, mostly right.
func _map(room: Rect2, chosen: int) -> void:
	var land := Rect2(-46,-92,92,106)
	var unit := minf(room.size.x/land.size.x,room.size.y/land.size.y)
	var zero := room.get_center()-land.get_center()*unit
	for pool in Woods.here.lakes:
		var shape := PackedVector2Array()
		for i in 24: shape.append(zero+(pool[0]+Vector2.from_angle(i*TAU/24.)*pool[1])*unit)
		draw_colored_polygon(shape,Color("6d96a0",.55))
	for i in 150:
		var v := Vector2(43.*sin(i*12.9898),-47.+45.*sin(i*78.233))
		if not Wilds.inside(v) or Woods.trail_distance(v)<3.2 or Woods.clearing(v)<1. or Woods.glade(v)<1.: continue
		var at := zero+v*unit
		draw_polyline(PackedVector2Array([at+Vector2(-3.5,3),at+Vector2(0,-5),at+Vector2(3.5,3)]),Color(FADED,.5),1.2,true)
	for l in Woods.LINKS:
		draw_line(zero+l[0]*unit,zero+l[1]*unit,Color(PAPER.darkened(.1)),7.)
		draw_line(zero+l[0]*unit,zero+l[1]*unit,INK.lightened(.15),2.2,true)
	for h in Woods.here.get("huts",[]): draw_rect(Rect2(zero+h[0]*unit-Vector2(5,5),Vector2(10,10)),INK.lightened(.2))
	var camp := zero
	draw_circle(camp,9,Color("c8702e"))
	draw_circle(camp,4,Color("ffdf8e"))
	var bell := zero+Vector2(Woods.BELL.x,Woods.BELL.z)*unit
	game.hud.DISPLAY.draw_string(get_canvas_item(),bell+Vector2(13,6),tr("Колокол"),HORIZONTAL_ALIGNMENT_LEFT,-1,15,INK)
	draw_arc(bell,8,PI,TAU,14,INK,2.5,true)
	draw_line(bell+Vector2(-10,0),bell+Vector2(10,0),INK,2.5)
	draw_circle(bell+Vector2(0,4),2.5,INK)
	for i in Woods.here.sites.size():
		var s: Dictionary = Woods.here.sites[i]
		var at: Vector2 = zero+s.at*unit
		var hot: bool = s.kind==chosen or chosen<0 and lines.size()>line and lines[line].page==PARTS+s.kind+1
		if hot:
			var r := 17.+1.5*sin(_clock*4.)
			draw_arc(at,r,0.3,TAU+.1,40,RED,3.,true)
			draw_arc(at,r+3.,1.1,TAU+.6,40,Color(RED,.55),1.6,true)
		draw_circle(at,10,RED if hot else INK.lightened(.15))
		game.hud.DISPLAY.draw_string(get_canvas_item(),at+Vector2(-10,5.5),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,20,15,PAPER)
	# The owner of the book, as a hat.
	var p: Node3D = game.player
	var me := zero+Vector2(p.position.x,p.position.z)*unit
	var look := Vector2(-p.global_basis.z.x,-p.global_basis.z.z).normalized()
	draw_colored_polygon(PackedVector2Array([me+look*13.,me+look.orthogonal()*7.-look*5.,me-look.orthogonal()*7.-look*5.]),Color("3d6ea5"))
	draw_circle(me,3.,PAPER)
