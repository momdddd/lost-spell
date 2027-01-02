extends Node
## Lessons of the very first night. One short task at a time, each is ticked
## off by doing it, in any order. Rules stay the same and nothing is sent over
## the network. F1 puts the lessons away.
const LESSONS := [
	["walk","Пройдись по лагерю","WASD идти, мышь смотреть"],
	["take","Возьми лунный гриб у костра","Подойди ближе и нажми E"],
	["brew","Отнеси гриб в котёл","Встань у котла и нажми E"],
	["cast","Попробуй заклинание","Нажми 1. Мана кончается, у костра она быстро вернётся"],
	["hush","Пройди тихим шагом","Держи Ctrl. Тихого шага никто не слышит"],
	["toss","Брось камешек","Нажми C. Слухач пойдёт на стук, а не к тебе"],
	["seek","Найди следующий ингредиент","Держи Q, и искры покажут дорогу"],
]
const BOOK := "Открой книгу на Z, потом держи Q"
const LAST := ["Дальше сам","Отвар, колокол, портал. Успей до рассвета"]
const DONE_TIME := 1.1
const LAST_TIME := 9.
var game
## Set by tests. Otherwise only the first round ever, started from the fitting screen.
var forced := false
var dismissed := false
var active := false
var step := 0
var learned := {}
## Counts down while a finished task shows its tick.
var ticked := 0.
var farewell := 0.
var crept := 0.
var sought := 0.

func _ready() -> void:
	game = get_parent()

func reset() -> void:
	learned.clear()
	step = 0
	ticked = 0.
	farewell = 0.
	crept = 0.
	sought = 0.
	active = forced or (game.choose_at_start and game.journal.rounds==0 and not dismissed)
	game.hud.hide_lesson()

func dismiss() -> void:
	if not active: return
	active = false
	dismissed = true
	game.hud.hide_lesson()

func _unhandled_key_input(event: InputEvent) -> void:
	if active and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_F1: dismiss()

func _watch(dt: float) -> void:
	var p = game.player
	if p.distance_walked>4.: learned.walk = true
	if game.kettle.owned(p) or game.kettle.done>0: learned.take = true
	if game.kettle.done>0: learned.brew = true
	if game.deeds.casts>0: learned.cast = true
	if p.quiet and Vector2(p.velocity.x,p.velocity.z).length()>.5: crept += dt
	if crept>1.: learned.hush = true
	if game.deeds.pebbles>0: learned.toss = true
	if Input.is_physical_key_pressed(KEY_Q) and game.kettle.done>0: sought += dt
	if sought>.7: learned.seek = true

func _process(dt: float) -> void:
	if not active or game.fitting.visible or game.hud.menu.visible: return
	if game.finished or game.player.ghost or farewell>LAST_TIME:
		active = false
		game.hud.hide_lesson()
		return
	_watch(dt)
	if step>=LESSONS.size():
		farewell += dt
		game.hud.show_lesson(LAST[0],LAST[1],"",false)
		return
	var lesson: Array = LESSONS[step]
	var done: bool = learned.has(lesson[0])
	var how: String = lesson[2]
	if lesson[0]=="seek" and not game.tome.known: how = BOOK
	game.hud.show_lesson(lesson[1],how,tr("%d из %d") % [step+1,LESSONS.size()],done)
	if not done: return
	if ticked==0.: game.audio.say("tick")
	ticked += dt
	if ticked<DONE_TIME: return
	ticked = 0.
	step += 1
	# What was done ahead of time needs no lesson.
	while step<LESSONS.size() and learned.has(LESSONS[step][0]): step += 1
