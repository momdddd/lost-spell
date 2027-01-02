extends RefCounted
## What this player has lived through. Kept on this computer only and never
## sent over the network. Trophies give something to wear, nothing else.
const SAVE := "user://journal.cfg"
const TROPHIES := [
	{"name":"Без украшения","goal":""},
	{"name":"Перо ночной птицы","goal":"Уйди через портал"},
	{"name":"Бубенец","goal":"Уйди через портал 3 раза"},
	{"name":"Мухомор Хапуна","goal":"Отбери добычу у Хапуна 3 раза"},
	{"name":"Лунная корона","goal":"Победи, ни разу не попавшись"},
	{"name":"Светлячки","goal":"Победи в 3 разные особые ночи"},
	{"name":"Уши Слухача","goal":"Победи на «Кошмаре»"},
	{"name":"Кувшинка","goal":"Победи на Гнилой топи"},
	{"name":"Тыквенный фонарик","goal":"Победи в Деревне ведьм"},
	{"name":"Ёж на капюшоне","goal":"Подружись с ежом в сапогах"},
	{"name":"Осколки колокола","goal":"Закончи 5 заданий перед колоколом"},
	{"name":"Посох-метла","goal":"Оседлай сбежавшую метлу"},
	{"name":"Когти Слухача","goal":"Вырвись из его лап 3 раза"},
	{"name":"Месяц на палке","goal":"Победи 5 раз"},
	{"name":"Кривоносы","goal":"Победи на всех трёх картах"},
	{"name":"Ушастые тапки","goal":"Уйди за 5 минут до рассвета"},
	{"name":"Жабьи сапоги","goal":"Проживи 10 ночей"},
	{"name":"Ведро Расшаркуна","goal":"Выполни 3 тайных уговора"},
	{"name":"Ручная звезда","goal":"Выполни 10 тайных уговоров"},
]
## Where staffs and shoes begin in the list above, see actors/gear.gd.
const STAFF := 10
const SHOE := 11
## Trinkets made later stand behind everything else.
const LATER := [17,18]
const RANKS := [[0,"Ученик"],[1,"Подмастерье"],[4,"Чародей"],[10,"Мастер тихих троп"],[25,"Хранитель леса"]]
var rounds := 0
var wins := 0
var catches := 0
## Questions of the polite one that were answered.
var bows := 0
## Secret pacts kept, see world/pact.gd.
var pacts := 0
## One bit for everybody met in the forest, see world/bestiary.gd.
var met := 0
## Who walked the last night, plus one. 0 before the first.
var hunter := 0
## The recipe of the last night, so that it does not come twice in a row.
var recipe := 0
var foiled := 0
var clean := 0
## Wins in the mire.
var dry := 0
## Wins in the old forest and in the village.
var grove := 0
var hamlet := 0
## Friends with the hedgehog, rides, tasks done, escapes from the claws.
var friends := 0
var rides := 0
var tasks := 0
var escapes := 0
const COUNTS := ["rounds","wins","catches","foiled","clean","dry","grove","hamlet","friends","rides","tasks","escapes","bows","pacts","met","hunter","recipe"]
## Most seconds left before dawn for every level, -1 means never won.
var best := [-1,-1,-1]
## The last night of the day that was won, and the seconds left then.
var day := 0
var day_best := -1
## Odd nights survived, by number.
var odd := []
## Won trophies the player has not been told about.
var fresh: Array[int] = []
var writable := true

func _init() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SAVE)
	# A damaged file is left alone instead of being replaced by an empty one.
	if err!=OK and err!=ERR_FILE_NOT_FOUND: writable = false
	if err!=OK: return
	for key in COUNTS: set(key,_number(cfg,key))
	for i in 3: best[i] = clampi(_number(cfg,"best%d" % i,-1),-1,3600)
	day = clampi(_number(cfg,"day"),0,1000000)
	day_best = clampi(_number(cfg,"day_best",-1),-1,3600)
	for i in range(1,preload("res://world/omens.gd").NIGHTS.size()):
		if _number(cfg,"odd%d" % i)>0: odd.append(i)

func _number(cfg: ConfigFile, key: String, usual := 0) -> int:
	var n = cfg.get_value("journal",key,usual)
	return maxi(n,usual) if n is int else usual

func save() -> void:
	if not writable: return
	var cfg := ConfigFile.new()
	for key in COUNTS: cfg.set_value("journal",key,get(key))
	for i in 3: cfg.set_value("journal","best%d" % i,best[i])
	cfg.set_value("journal","day",day)
	cfg.set_value("journal","day_best",day_best)
	for i in odd: cfg.set_value("journal","odd%d" % i,1)
	if cfg.save(SAVE)!=OK: push_warning("Не удалось сохранить дневник.")

func owns(trophy: int) -> bool:
	match trophy:
		0: return true
		1: return wins>=1
		2: return wins>=3
		3: return foiled>=3
		4: return clean>=1
		5: return odd.size()>=3
		6: return best[2]>=0
		7: return dry>=1
		8: return hamlet>=1
		9: return friends>=1
		10: return tasks>=5
		11: return rides>=1
		12: return escapes>=3
		13: return wins>=5
		14: return grove>0 and dry>0 and hamlet>0
		15: return best.max()>=300
		16: return rounds>=10
		17: return pacts>=3
		18: return pacts>=10
	return false

## Which trophy opens this trinket.
func key_of(trinket: int) -> int:
	return trinket if trinket<=10 else LATER[trinket-11]

func _change(act: Callable) -> void:
	var before := range(TROPHIES.size()).map(owns)
	act.call()
	for i in TROPHIES.size():
		if owns(i) and not before[i]: fresh.append(i)
	save()

func finish(won: bool, level: int, omen: int, caught: int, spare: int, place := 0) -> void:
	_change(func():
		rounds += 1
		catches += caught
		if not won: return
		wins += 1
		if caught==0: clean += 1
		match place:
			0: grove += 1
			1: dry += 1
			2: hamlet += 1
		best[level] = maxi(best[level],spare)
		if omen and not odd.has(omen): odd.append(omen))

## The night of the day is won. True for a new record of that day.
func mark(number: int, spare: int) -> bool:
	if number==day and spare<=day_best: return false
	# Somebody whose clock is behind must not wipe the record of today. A
	# record from the future was written by a broken clock and may go.
	if number<day and day<=preload("res://world/daynight.gd").today()+1: return false
	day = number
	day_best = spare
	save()
	return true

## Record of that day, empty when it was not won yet.
func day_time(number: int) -> String:
	return "%d:%02d" % [day_best/60,day_best%60] if number==day and day_best>=0 else ""

func foil() -> void:
	_change(func(): foiled += 1)

## One more of something: friends, rides, tasks or escapes.
func count(what: String) -> void:
	_change(func(): set(what,int(get(what))+1))

func knows(who: int) -> bool:
	return met&(1<<who)!=0

func meet(who: int) -> void:
	if knows(who): return
	met |= 1<<who
	save()

## Names of new trophies, told once.
func news() -> String:
	var names := fresh.map(func(i: int): return tr(TROPHIES[i].name))
	fresh.clear()
	# The board has room for two long names.
	if names.size()>2: return ", ".join(names.slice(0,2))+tr(" и ещё %d") % (names.size()-2)
	return ", ".join(names)

func rank() -> String:
	var title := ""
	for r in RANKS:
		if wins>=r[0]: title = r[1]
	return title

## "Ещё 2 победы до звания" or nothing at the top.
func next_rank() -> String:
	for r in RANKS:
		if wins<r[0]: return tr("До звания «%s» побед: %d") % [tr(r[1]),r[0]-wins]
	return "Высшее звание получено"

func progress(trophy: int) -> String:
	match trophy:
		2: return "%d/3" % mini(wins,3)
		3: return "%d/3" % mini(foiled,3)
		5: return "%d/3" % mini(odd.size(),3)
		10: return "%d/5" % mini(tasks,5)
		12: return "%d/3" % mini(escapes,3)
		13: return "%d/5" % mini(wins,5)
		14: return "%d/3" % [grove,dry,hamlet].filter(func(n): return n>0).size()
		16: return "%d/10" % mini(rounds,10)
		17: return "%d/3" % mini(pacts,3)
		18: return "%d/10" % mini(pacts,10)
	return ""
