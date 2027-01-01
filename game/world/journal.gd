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
]
const RANKS := [[0,"Ученик"],[1,"Подмастерье"],[4,"Чародей"],[10,"Мастер тихих троп"],[25,"Хранитель леса"]]
var rounds := 0
var wins := 0
var catches := 0
var foiled := 0
var clean := 0
## Wins in the mire.
var dry := 0
## Most seconds left before dawn for every level, -1 means never won.
var best := [-1,-1,-1]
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
	rounds = _number(cfg,"rounds")
	wins = _number(cfg,"wins")
	catches = _number(cfg,"catches")
	foiled = _number(cfg,"foiled")
	clean = _number(cfg,"clean")
	dry = _number(cfg,"dry")
	for i in 3: best[i] = clampi(_number(cfg,"best%d" % i,-1),-1,3600)
	for i in range(1,preload("res://world/omens.gd").NIGHTS.size()):
		if _number(cfg,"odd%d" % i)>0: odd.append(i)

func _number(cfg: ConfigFile, key: String, usual := 0) -> int:
	var n = cfg.get_value("journal",key,usual)
	return maxi(n,usual) if n is int else usual

func save() -> void:
	if not writable: return
	var cfg := ConfigFile.new()
	for key in ["rounds","wins","catches","foiled","clean","dry"]: cfg.set_value("journal",key,get(key))
	for i in 3: cfg.set_value("journal","best%d" % i,best[i])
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
	return false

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
		if place==1: dry += 1
		best[level] = maxi(best[level],spare)
		if omen and not odd.has(omen): odd.append(omen))

func foil() -> void:
	_change(func(): foiled += 1)

## Names of new trophies, told once.
func news() -> String:
	var names := fresh.map(func(i: int): return TROPHIES[i].name)
	fresh.clear()
	return ", ".join(names)

func rank() -> String:
	var title := ""
	for r in RANKS:
		if wins>=r[0]: title = r[1]
	return title

## "Ещё 2 победы до звания" or nothing at the top.
func next_rank() -> String:
	for r in RANKS:
		if wins<r[0]: return "До звания «%s» побед: %d" % [r[1],r[0]-wins]
	return "Высшее звание получено"

func progress(trophy: int) -> String:
	match trophy:
		2: return "%d/3" % mini(wins,3)
		3: return "%d/3" % mini(foiled,3)
		5: return "%d/3" % mini(odd.size(),3)
	return ""
