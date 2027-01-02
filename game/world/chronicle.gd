extends RefCounted
## How each night went: when things happened and how long nothing did.
## Kept on this computer only, never sent over the network. Everything is read
## from values both players already have, so a guest keeps a chronicle too.
const SAVE := "user://nights.cfg"
const Difficulty := preload("res://world/difficulty.gd")
const Omens := preload("res://world/omens.gd")
const KEEP := 30
## A night dropped earlier than this was not really played.
const TRIED := 30.
enum End { WON, DAWN, TAKEN, LEFT }
const NUMBERS := {"end":3,"level":2,"place":2,"omen":20,"time":7200,"spare":3600,"falls":99,"pair":5,"revived":99,"item":7200,"half":7200,"third":7200,"brew":7200,"bell":7200,"lull":7200,"lull_at":7200}
var nights: Array[Dictionary] = []
var writable := true
## Seconds from the start of the night, -1 until it happens.
## The first, the second and the last thing in the pot.
var item := -1.
var half := -1.
## Only recipes of four parts have it.
var third := -1.
var brew := -1.
var bell := -1.
var revived := 0
var lull := 0.
var lull_at := 0.
var _since := 0.
var _seen := []
var _ghosts := {}
var _closed := false
## Most friends at once.
var _company := 0

func _init() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SAVE)
	# A damaged file is left alone instead of being replaced by an empty one.
	if err!=OK and err!=ERR_FILE_NOT_FOUND: writable = false
	if err!=OK: return
	var list = cfg.get_value("nights","list",[])
	if not list is Array: return
	for raw in list:
		if not raw is Dictionary: continue
		var n := {"day":str(raw.get("day","")).left(10)}
		for key in NUMBERS:
			var v = raw.get(key,-1 if key=="third" else 0)
			n[key] = clampi(v,-1 if key in ["item","half","third","brew","bell"] else 0,NUMBERS[key]) if v is int else 0
		nights.append(n)
	nights = nights.slice(-KEEP)

func start() -> void:
	item = -1.
	half = -1.
	third = -1.
	brew = -1.
	bell = -1.
	revived = 0
	lull = 0.
	lull_at = 0.
	_since = 0.
	_seen = []
	_ghosts = {}
	_closed = false
	_company = 0

func watch(g) -> void:
	var now: float = g.elapsed
	if g.kettle.done>0 and item<0.: item = now
	if g.kettle.done>1 and half<0.: half = now
	if g.kettle.done>2 and g.kettle.need>3 and third<0.: third = now
	if g.kettle.completed and brew<0.: brew = now
	if g.state==g.Phase.RETURN and bell<0.: bell = now
	var ghosts := {}
	for m in g.pair.mages():
		var seat: int = g.pair.seat_of(m)
		ghosts[seat] = m.ghost
		if _ghosts.get(seat,false) and not m.ghost: revived += 1
	_company = maxi(_company,ghosts.size()-1)
	_ghosts = ghosts
	# Anything worth telling about ends the lull.
	var sign := [g.kettle.done,g.state,g.player.falls_total,ghosts,g.kettle.owned(g.player),g.deeds.casts,g.deeds.shrieks,g.deeds.hugs,g.deeds.foiled,g.deeds.pebbles,g.happenings.serial,g.happenings.mood,g.happenings.gained,g.errand.done,g.errand.open,g.courtier.mode]
	# The clock of a room may be set back when the guest arrives.
	if sign!=_seen or g.hunt.mode==g.hunt.Mode.FOLLOW or g.player.hugged or now<_since:
		_seen = sign
		_since = now
	elif now-_since>lull:
		lull = now-_since
		lull_at = _since

## Seconds since the last thing worth telling.
func quiet(now: float) -> float:
	return now-_since

func finish(g, won: bool) -> void:
	_write(g,End.WON if won else End.TAKEN if g.taken else End.DAWN)

## The night was given up: also an answer to whether it was fun.
func leave(g) -> void:
	if not g.finished and g.elapsed>=TRIED: _write(g,End.LEFT)

func _write(g, how: End) -> void:
	if _closed: return
	_closed = true
	nights.append({"day":Time.get_date_string_from_system(),"end":how,"level":g.level,"place":g.Woods.index,"omen":g.omen,
		"time":roundi(g.elapsed),"spare":ceili(g.remaining),"falls":g.player.falls_total,"pair":_company,"revived":revived,
		"item":roundi(item),"half":roundi(half),"third":roundi(third),"brew":roundi(brew),"bell":roundi(bell),"lull":roundi(lull),"lull_at":roundi(lull_at)})
	nights = nights.slice(-KEEP)
	if not writable: return
	var cfg := ConfigFile.new()
	cfg.set_value("nights","list",nights)
	if cfg.save(SAVE)!=OK: push_warning("Не удалось сохранить историю ночей.")

static func _t(line: String) -> String:
	return TranslationServer.translate(line)

static func clock(seconds: int) -> String:
	return "—" if seconds<0 else "%d:%02d" % [seconds/60,seconds%60]

static func steps(n: Dictionary) -> String:
	var pot := [clock(n.item),clock(n.half)]
	if n.get("third",-1)>=0: pot.append(clock(n.third))
	pot.append(clock(n.brew))
	return _t("В котле %s   ·   Колокол %s") % [", ".join(pot),clock(n.bell)]

static func calm(n: Dictionary) -> String:
	var line := _t("Дольше всего тихо %s, с %s") % [clock(n.lull),clock(n.lull_at)]
	return line+(_t("   ·   Спасён призрак: %d") % n.revived if n.revived else "")

static func headline(n: Dictionary) -> String:
	var how: String = ["Победа","Рассвет","Поймали","Брошена"][n.end]
	var parts := [_t(how)+" "+clock(n.time),_t(Difficulty.LEVELS[n.level].name),_t("Захваты ")+str(n.falls)]
	if n.pair: parts.append(_t(["","Вдвоём","Втроём","Вчетвером","Впятером","Вшестером"][n.pair]))
	if n.place: parts.append(_t(["","Топь","Деревня"][n.place]))
	return "  ·  ".join(parts)
