extends CanvasLayer
## A live model viewport, isolated from the paused forest.
signal applied(style: Array)
## Back to the first screen. Only before the forest is entered.
signal left(style: Array)
const Wizard := preload("res://actors/wizard.gd")
const Studio := preload("res://actors/studio.gd")
const HUD := preload("res://ui/trail_hud.gd")
const Difficulty := preload("res://world/difficulty.gd")
const OPTIONS := [Wizard.NAMES,Wizard.PAIRS,Wizard.MOODS,Wizard.COLORS]
var studio := Studio.new()
var hero := Wizard.new()
var fields := []
var stage := SubViewport.new()
var controls := Control.new()
var zoom := false
var moving := false
var dragging := false
var zoom_button: Button
var move_button: Button
var go: Button
var level_button: Button
var journal
var chronicle
var trinket := 0
## The last one that may really be worn.
var worn := 0
var wand := 0
var worn_wand := 0
var worn_shoes := 0
## The field changed last, its goal is told first.
var touched := 4
var note: Label
var book: Panel
var lines: Array[Label] = []
## The second page: how the last nights went.
const Chronicle := preload("res://world/chronicle.gd")
const PAST := 6
var awards := Control.new()
## More things to win: the rest of the trinkets, staffs and shoes.
var wardrobe := Control.new()
const FIRST_PAGE := 7
const REWARDS := 18
var past := Control.new()
var past_note: Label
## The last page: who lives in the forest and what to do about it.
const Bestiary := preload("res://world/bestiary.gd")
var folk := Control.new()
var folk_note: Label
var folk_lines: Array[Label] = []
var past_lines: Array[Label] = []
var page_button: Button
var book_button: Button
var menu_button: Button
var level_hint: Label
var level := Difficulty.NORMAL
const Maps := preload("res://world/maps.gd")
const DayNight := preload("res://world/daynight.gd")
## Behind the maps: the night of the day.
const DAY := 3
var place := 0
var place_button: Button
var index: Label
var measure := 0.0
var overlay: HUD

func setup(h: HUD) -> void:
	overlay = h
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	var frame := SubViewportContainer.new()
	frame.size = Vector2(1280,720)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	stage.size = Vector2i(1280,720)
	stage.own_world_3d = true
	stage.msaa_3d = Viewport.MSAA_2X
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	frame.add_child(stage)
	stage.add_child(studio)
	studio.pedestal(0)
	studio.add_child(hero)
	hero.rotation.y = -.16
	add_child(controls)
	controls.size = frame.size
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay._text(controls,Vector2(48,32),19,"L O S T   S P E L L",HUD.CREAM,true)
	index = overlay._text(controls,Vector2(49,66),13,"",HUD.MINT)
	panel = overlay._panel(controls,Vector2(782,30),Vector2(459,660),Color("0b1a20f5"),Color("a38a61"))
	overlay._text(panel,Vector2(40,33),14,"П Р И М Е Р О Ч Н А Я",HUD.GOLD)
	overlay._text(panel,Vector2(38,56),36,"Твой волшебник",HUD.CREAM,true)
	for i in 6:
		var y := 110+61*i
		overlay._text(panel,Vector2(40,y),15,["Костюм","Обувь","Выражение лица","Цвет ткани","Украшение","Посох"][i],HUD.MINT)
		for arrow in [button(panel,40,y+21,50,"‹",choose.bind(i,-1),20),button(panel,369,y+21,50,"›",choose.bind(i,1),20)]: arrow.size.y = 36
		var label := overlay._center(panel,y+25,19,"",HUD.CREAM,true)
		fields.append(label)
	level_button = button(panel,40,480,184,"",next_level,16)
	place_button = button(panel,235,480,184,"",next_place,16)
	level_hint = overlay._center(panel,530,14,"",Color("a4beb9"))
	go = button(panel,40,555,204,"Войти в лес    ↵",apply,20)
	go.theme_type_variation = &"Primary"
	duo = button(panel,254,555,165,"Вместе",open_net,18)
	build_net()
	note = overlay._center(panel,616,14,"",Color("a4beb9"))
	build_book()
	move_button = button(controls,172,641,175,"Проверить бег",toggle_run,16)
	zoom_button = button(controls,361,641,175,"Обувь крупно",toggle_zoom,16)
	book_button = button(controls,550,641,175,"Дневник мага",toggle_book,16)
	menu_button = button(controls,34,641,124,"‹  Меню",go_back,16)
	overlay._text(controls,Vector2(493,37),15,"Зажми ЛКМ, чтобы повернуть",HUD.CREAM)
	hide()
	set_process(false)

func button(at: Control,x: int,y: int,w: int,caption: String,action: Callable,px: int) -> Button:
	var b := overlay._button(at,y,caption,action)
	b.position.x = x
	b.size = Vector2(w,48)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",px)
	b.focus_mode = Control.FOCUS_NONE
	return b

func enter(style: Array,first: bool) -> void:
	net.hide()
	book.hide()
	book_button.show()
	menu_button.visible = first
	worn = pair.game.player.avatar.trinket
	trinket = worn
	worn_wand = pair.game.player.avatar.wand
	wand = worn_wand
	worn_shoes = style[1]
	panel.show()
	duo.visible = not pair.active
	show_level()
	go.size.x = 379 if pair.active else 204
	go.text = "Войти в лес    ↵" if first else "Вернуться в лес    ↵"
	moving = false
	zoom = false
	dragging = false
	measure = 0
	hero.rotation.y = -.15
	refresh(style)
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	show()
	set_process(true)
	_process(0.)

func choose(field: int,step: int) -> void:
	touched = field
	if field==5:
		wand = posmod(wand+step,Wizard.Gear.STAFFS.size())
		zoom = false
		refresh(hero.look)
		return
	if field==4:
		trinket = posmod(trinket+step,Wizard.Trinket.COUNT)
		zoom = false
		refresh(hero.look)
		return
	var next := hero.look.duplicate()
	next[field] = posmod(next[field]+step,OPTIONS[field].size())
	if field==0:
		if next[1]<Wizard.Gear.FIRST_SHOE: next[1] = next[0]
		next[3] = 0
		zoom = false
	if field==2:
		zoom = false
		hero.rotation.y = 0.
	refresh(next)

func refresh(style: Array) -> void:
	hero.trinket = trinket
	hero.wand = wand
	hero.dress(style)
	for i in 4: fields[i].text = OPTIONS[i][style[i]]
	fields[4].text = journal.TROPHIES[journal.key_of(trinket)].name
	fields[5].text = Wizard.Gear.STAFFS[wand]
	# The trophy that opens each choice, 0 is free for everybody.
	var keys := {1:shoe_key(style[1]),4:journal.key_of(trinket),5:wand_key(wand)}
	var shut := keys.keys().filter(func(i): return not journal.owns(keys[i]))
	for i in keys: fields[i].modulate = Color("ffffff70") if i in shut else Color.WHITE
	var open: bool = shut.is_empty()
	note.text = "Выбор сохранится на этом компьютере" if open else tr("Закрыто. ")+tr(journal.TROPHIES[keys[touched if touched in shut else shut[0]]].goal)
	note.modulate = Color.WHITE if open else Color("ffd08a")
	index.text = tr("ОБЛИК    %02d   /   03") % (style[0]+1)
	captions()

func reword() -> void:
	if visible:
		refresh(hero.look)
		show_level()

func next_level() -> void:
	level = (level+1)%Difficulty.LEVELS.size()
	show_level()

func next_place() -> void:
	place = (place+1)%(DAY+1)
	show_level()
	if not pair.active and place<DAY: level_hint.text = Maps.LIST[place].hint

## In a room the host's level is fixed until everyone leaves.
func show_level() -> void:
	var daily: bool = pair.game.day>0 if pair.active else place==DAY
	var now: Dictionary = Difficulty.LEVELS[pair.game.level if pair.active else DayNight.LEVEL if daily else level]
	level_button.text = now.name
	place_button.text = "Ночь дня" if daily else Maps.LIST[preload("res://world/woods.gd").index if pair.active else place].name
	place_button.disabled = pair.active
	level_button.disabled = pair.active or daily
	level_hint.text = "Место и сложность выбирает ведущий" if pair.active else now.hint
	if daily and not pair.active:
		# After midnight the night that is going on is still the old one.
		var today: int = pair.game.day if pair.game.day else DayNight.today()
		var record: String = journal.day_time(today)
		level_hint.text = tr("Одна на всех: %s. %s") % [tr(Maps.LIST[DayNight.place_of(today)].name),tr("Рекорд %s") % record if record else tr("Ещё не пройдена")]

## A locked trinket can be tried on here but not worn in the forest.
func allowed() -> int:
	return trinket if journal.owns(journal.key_of(trinket)) else worn

func shoe_key(shoes: int) -> int:
	return shoes+journal.SHOE if shoes>=Wizard.Gear.FIRST_SHOE else 0

func wand_key(kind: int) -> int:
	return kind+journal.STAFF if kind else 0

func allowed_wand() -> int:
	return wand if journal.owns(wand_key(wand)) else worn_wand

## What the mage really puts on.
func style() -> Array:
	var all := hero.look.duplicate()
	if not journal.owns(shoe_key(all[1])): all[1] = worn_shoes
	return all

func build_book() -> void:
	book = overlay._panel(controls,panel.position,panel.size,Color("0b1a20f9"),Color("a38a61"))
	overlay._text(book,Vector2(40,33),14,"Д Н Е В Н И К    М А Г А",HUD.GOLD)
	for page in [awards,wardrobe,past,folk]:
		page.size = book.size
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		book.add_child(page)
	for i in 6: lines.append(overlay._text(awards,Vector2(40,[58,108,140,164,188,212][i]),[32,16,15,15,15,15][i],"",[HUD.CREAM,HUD.MINT,HUD.CREAM,HUD.CREAM,HUD.CREAM,HUD.CREAM][i],i==0))
	overlay._text(awards,Vector2(40,252),15,"Награды",HUD.GOLD)
	overlay._text(wardrobe,Vector2(40,58),28,"Ещё награды",HUD.CREAM,true)
	overlay._text(wardrobe,Vector2(40,100),14,"Украшения, посохи и обувь. Надень их в примерочной",HUD.MINT)
	for i in range(1,REWARDS+1):
		var on := awards if i<=FIRST_PAGE else wardrobe
		var y := 276+43*(i-1) if i<=FIRST_PAGE else 138+40*(i-FIRST_PAGE-1)
		lines.append(overlay._text(on,Vector2(40,y),16,"",HUD.CREAM,true))
		lines.append(overlay._text(on,Vector2(40,y+20),13,"",Color("a4beb9")))
	overlay._text(past,Vector2(40,58),28,"Последние ночи",HUD.CREAM,true)
	past_note = overlay._text(past,Vector2(40,100),14,"",HUD.MINT)
	for i in PAST:
		for k in 3: past_lines.append(overlay._text(past,Vector2(40,136+73*i+20*k),[15,13,13][k],"",[HUD.CREAM,Color("a4beb9"),Color("a4beb9")][k]))
	overlay._text(folk,Vector2(40,58),28,"Кто живёт в лесу",HUD.CREAM,true)
	folk_note = overlay._text(folk,Vector2(40,100),14,"",HUD.MINT)
	for i in Bestiary.LIST.size():
		folk_lines.append(overlay._text(folk,Vector2(40,124+38*i),15,"",Bestiary.LIST[i].tint,true))
		folk_lines.append(overlay._text(folk,Vector2(40,143+38*i),13,"",Color("a4beb9")))
	page_button = button(book,40,588,184,"",next_page,16)
	button(book,235,588,184,"К примерке",toggle_book,16)
	turn_page(false)
	book.hide()

## Awards, more awards, last nights, the forest folk and around again.
func next_page() -> void:
	if past.visible:
		past.hide()
		folk.show()
		page_button.text = "Награды"
		_show_folk()
		return
	if awards.visible:
		awards.hide()
		wardrobe.show()
		page_button.text = "Последние ночи"
	else: turn_page(wardrobe.visible)

func _show_folk() -> void:
	var pad = pair.game.pad
	var known := range(Bestiary.LIST.size()).filter(journal.knows)
	folk_note.text = tr("Встречено %d из %d. Запись появляется после встречи") % [known.size(),Bestiary.LIST.size()]
	for i in Bestiary.LIST.size():
		var open: bool = i in known
		folk_lines[2*i].text = Bestiary.LIST[i].name if open else "???"
		folk_lines[2*i].modulate = Color.WHITE if open else Color("ffffff60")
		folk_lines[2*i+1].text = Bestiary.LIST[i].advice if open else "Ещё не встретился"
		if open and pad.using: folk_lines[2*i+1].text = pad.say(tr(Bestiary.LIST[i].advice))

func turn_page(nights: bool) -> void:
	awards.visible = not nights
	wardrobe.hide()
	folk.hide()
	past.visible = nights
	page_button.text = "Кто живёт в лесу" if nights else "Ещё награды"
	if not nights: return
	var all: Array = chronicle.nights
	past_note.text = tr("Побед %d из %d. Хранится только на этом компьютере") % [all.filter(func(n): return n.end==0).size(),all.size()] if all else "Пока пусто. Проживи хотя бы одну ночь"
	for i in PAST:
		var shown := i<all.size()
		var n: Dictionary = all[-1-i] if shown else {}
		past_lines[3*i].text = Chronicle.headline(n) if shown else ""
		past_lines[3*i+1].text = Chronicle.steps(n) if shown else ""
		past_lines[3*i+2].text = Chronicle.calm(n) if shown else ""

func toggle_book() -> void:
	if net.visible: return
	book.visible = not book.visible
	panel.visible = not book.visible
	if not book.visible: return
	turn_page(false)
	var j = journal
	lines[0].text = j.rank()
	lines[1].text = j.next_rank()
	lines[2].text = tr("Ночей прожито: %d      Побед: %d") % [j.rounds,j.wins]
	lines[3].text = tr("Захватов: %d      Без единого захвата: %d") % [j.catches,j.clean]
	lines[4].text = tr("Спасено от Хапуна: %d      Особых ночей: %d из 5") % [j.foiled,j.odd.size()]
	var records := []
	for i in 3: records.append("%s %s" % [tr(Difficulty.LEVELS[i].name),"%d:%02d" % [j.best[i]/60,j.best[i]%60] if j.best[i]>=0 else "—"])
	lines[5].text = tr("Рекорды:  ")+"    ".join(records)
	for i in range(1,REWARDS+1):
		var open: bool = j.owns(i)
		var title := lines[4+2*i]
		var goal := lines[5+2*i]
		title.text = ("✦  " if open else "·  ")+tr(j.TROPHIES[i].name)
		title.modulate = Color.WHITE if open else Color("ffffff80")
		goal.text = "Получено" if open else tr(j.TROPHIES[i].goal)+("   "+j.progress(i) if j.progress(i) else "")

func toggle_run() -> void:
	moving = not moving
	captions()

func toggle_zoom() -> void:
	zoom = not zoom
	hero.rotation.y = -.65 if zoom else -.15
	captions()

func captions() -> void:
	move_button.text = "Остановиться" if moving else "Проверить бег"
	zoom_button.text = "В полный рост" if zoom else "Обувь крупно"

func apply() -> void:
	if not visible: return
	_put_away()
	applied.emit(style())

func go_back() -> void:
	if not visible or not menu_button.visible: return
	if net.visible: back()
	_put_away()
	left.emit(style())

func _put_away() -> void:
	if pair: pair.finder.rest()
	overlay.set_process_input(true)
	hide()
	set_process(false)
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _input(event: InputEvent) -> void:
	if visible and book.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_TAB,KEY_ENTER,KEY_KP_ENTER]:
			get_viewport().set_input_as_handled()
			toggle_book()
		return
	if visible and net.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode==KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				back()
			elif event.keycode==KEY_ENTER or event.keycode==KEY_KP_ENTER:
				get_viewport().set_input_as_handled()
				join()
		return
	if not visible: return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_F11: return
		get_viewport().set_input_as_handled()
		match event.keycode:
			KEY_ESCAPE:
				if menu_button.visible: go_back()
				else: apply()
			KEY_TAB,KEY_ENTER,KEY_KP_ENTER: apply()
			KEY_LEFT: choose(0,-1)
			KEY_RIGHT: choose(0,1)
			KEY_SPACE: toggle_run()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		dragging = event.pressed and event.position.x<777 and event.position.y<632
	elif event is InputEventMouseMotion and dragging:
		hero.rotation.y += .009*event.relative.x

func _process(dt: float) -> void:
	measure = move_toward(measure,float(zoom),dt*4.)
	var t := smoothstep(0.,1.,measure)
	studio.cam.size = lerpf(2.55,1.05,t)
	studio.cam.h_offset = .365*studio.cam.size
	var aim := lerpf(.834,.192,t)
	studio.cam.position = Vector3(0,aim+.81+t*1.12,6.)
	studio.cam.look_at(Vector3(0,aim,0))
	hero.animate(dt,5.5 if moving else 0.,false,0.,0.)

var pair: Node
var panel: Panel
var net: Panel
var duo: Button
var ip := LineEdit.new()
var local := OptionButton.new()
var create_button: Button
var join_button: Button
var status: Label
## Rooms answering in the home network, and what to do when none does.
var found: Array[Button] = []
var nobody: Label

func build_net() -> void:
	net = overlay._panel(controls,panel.position,panel.size,Color("0b1a20f9"),Color("a38a61"))
	overlay._text(net,Vector2(37,24),14,"Л О К А Л Ь Н А Я    С Е Т Ь",HUD.GOLD)
	overlay._text(net,Vector2(36,48),34,"В лес вместе",HUD.CREAM,true)
	overlay._text(net,Vector2(38,106),17,"Я ведущий",HUD.MINT)
	overlay._text(net,Vector2(150,108),15,"Комната до шести магов",HUD.CREAM)
	local.position = Vector2(38,136)
	local.size = Vector2(383,40)
	local.add_theme_font_size_override("font_size",16)
	net.add_child(local)
	create_button = button(net,38,184,383,"Создать комнату",create,18)
	create_button.add_theme_color_override("font_color",HUD.MINT)
	overlay._text(net,Vector2(38,252),17,"Комнаты в твоей сети",HUD.MINT)
	nobody = overlay._text(net,Vector2(38,284),15,"",HUD.CREAM)
	nobody.size = Vector2(384,88)
	nobody.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in 2: found.append(button(net,38,282+47*i,383,"",enter_room.bind(i),16))
	overlay._text(net,Vector2(38,384),15,"Или впиши адрес с экрана ведущего",HUD.CREAM)
	ip.position = Vector2(38,412)
	ip.size = Vector2(214,40)
	ip.placeholder_text = "192.168.1.5"
	ip.select_all_on_focus = true
	ip.max_length = 15
	ip.add_theme_font_size_override("font_size",17)
	ip.text_submitted.connect(func(_line: String): join())
	net.add_child(ip)
	join_button = button(net,262,412,159,"Войти",join,17)
	join_button.size.y = 40
	status = overlay._text(net,Vector2(38,472),15,"",HUD.GOLD)
	status.size = Vector2(384,96)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button(net,38,584,383,"Назад к примерке",back,16)
	net.hide()

func show_rooms() -> void:
	var all: Array = pair.finder.list()
	nobody.visible = all.is_empty()
	nobody.text = "Ищу… Ведущий создаёт комнату, и она сама появится здесь. Оба компьютера должны быть в одном Wi-Fi."
	for i in found.size():
		found[i].visible = i<all.size()
		if i>=all.size(): continue
		var room: Dictionary = all[i]
		found[i].disabled = pair.waiting or room.mages>=pair.SEATS or room.protocol!=pair.PROTOCOL
		var what := "%s, %s" % [tr(Maps.LIST[room.place].name),tr(Difficulty.LEVELS[room.level].name)]
		if room.protocol!=pair.PROTOCOL: what = tr("другая версия игры")
		found[i].text = "%s   ·   %d/%d   ·   %s" % [tr("Этот компьютер") if room.ip=="127.0.0.1" else room.ip,room.mages,pair.SEATS,what]

func enter_room(i: int) -> void:
	var all: Array = pair.finder.list()
	if i>=all.size(): return
	ip.text = all[i].ip
	join()

func open_net() -> void:
	if pair.active: return
	book.hide()
	book_button.hide()
	dragging = false
	overlay.set_process_input(false)
	panel.hide()
	net.show()
	local.clear()
	local.add_item("Вся домашняя сеть")
	local.set_item_metadata(0,pair.ANY)
	for addr in pair.addresses():
		local.add_item("Только этот компьютер  ·  127.0.0.1" if addr=="127.0.0.1" else tr("Только сеть  ·  ")+addr)
		local.set_item_metadata(local.item_count-1,addr)
	local.select(0)
	set_status("Если Windows спросит про доступ к сети, нажми «Разрешить».",false)
	if not pair.finder.changed.is_connected(show_rooms): pair.finder.changed.connect(show_rooms)
	pair.finder.seek()
	show_rooms()

func back() -> void:
	overlay.set_process_input(true)
	if pair.waiting: pair.stop()
	pair.finder.rest()
	net.hide()
	panel.show()
	book_button.show()

func set_status(line: String, busy: bool) -> void:
	status.text = line
	create_button.disabled = busy
	join_button.disabled = busy
	ip.editable = not busy
	local.disabled = busy
	# The search stops while the door is being knocked at.
	if net.visible and not busy and not pair.active and not pair.finder.seeking: pair.finder.seek()
	show_rooms()

func create() -> void:
	if pair.active: return
	var reason: String = pair.start(true,local.get_selected_metadata())
	if not reason.is_empty(): set_status(reason,false)

func join() -> void:
	if pair.active: return
	var line := ip.text.strip_edges()
	var all: Array = pair.finder.list()
	if line.is_empty() and not all.is_empty(): line = all[0].ip
	var reason: String = pair.start(false,line)
	if reason.is_empty(): set_status("Стучимся в комнату…",true)
	else: set_status(reason,false)
