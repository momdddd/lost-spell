extends RefCounted
## Every number that decides how hard a round is. Measure changes with
## tests/balance.gd before shipping them.
## limit   seconds until dawn
## cost    seconds lost by the whole team per catch
## hear    multiplier for the radius of steps, runs and landings
## chase   multiplier for the speed of a chase
## sniff   seconds to step away when a patrol bumps into a silent mage
## mana    multiplier for how fast the cup of a mage fills
## fury    share of the night after which the listener is fully angry
const LEVELS := [
	{"name":"Прогулка","limit":840.,"hint":"Времени много, от погони можно убежать","cost":30.,"hear":.7,"chase":.74,"sniff":2.1,"mana":1.5,"fury":1.},
	{"name":"Ночь","limit":660.,"hint":"Узнай, кто бродит сегодня, и прячься правильно","cost":45.,"hear":.8,"chase":.9,"sniff":1.5,"mana":1.,"fury":.8},
	{"name":"Кошмар","limit":480.,"hint":"Времени в обрез, а хищник чуткий и быстрый","cost":60.,"hear":1.25,"chase":1.06,"sniff":.75,"mana":.85,"fury":.5},
]
const NORMAL := 1
const SAVE := "user://difficulty.cfg"

static func saved() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE)!=OK: return NORMAL
	var n = cfg.get_value("round","level",NORMAL)
	return clampi(n,0,LEVELS.size()-1) if n is int else NORMAL

static func save(level: int) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("round","level",level)
	if cfg.save(SAVE)!=OK: push_warning("Не удалось сохранить сложность.")
