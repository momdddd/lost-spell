extends RefCounted
## Some nights follow one odd rule. The host rolls it, a guest reads the number
## from the snapshot, and every effect is derived from this table.
## fog     multiplier for how far one can see
## hear    multiplier for the radius of steps, runs and landings
## wild    spells come back twice as fast but misfire two times out of three
## weight  multiplier for gravity of mages, ingredients and pebbles
## pebble  seconds before the next pebble
## fury    the least anger the listener starts with
## dark    wand crystals give no light
const NIGHTS := [
	{"name":"","hint":"","weight_of":7},
	{"name":"Густой туман","hint":"Видно плохо, зато и тебя заметить труднее","fog":.5,"hear":.7,"weight_of":3},
	{"name":"Шальная магия","hint":"Чары готовы вдвое быстрее, но чаще чудят","wild":true,"weight_of":3},
	{"name":"Лёгкая луна","hint":"Все прыгают высоко. Приземляться шумно","weight":.4,"weight_of":3},
	{"name":"Бессонный Слухач","hint":"Он уже ищет тебя. Камешков хватит на всех","pebble":1.7,"fury":.31,"weight_of":3},
	{"name":"Погасшие кристаллы","hint":"Посохи не светят. Держись фонарей","dark":true,"hear":.85,"weight_of":3},
]

static func value(omen: int, key: String, usual: Variant) -> Variant:
	return NIGHTS[omen].get(key,usual)

## Never the same odd night twice in a row.
static func roll(rng: RandomNumberGenerator, last: int) -> int:
	var total := 0
	for i in NIGHTS.size():
		if i==0 or i!=last: total += NIGHTS[i].weight_of
	var at := rng.randi()%total
	for i in NIGHTS.size():
		if i!=0 and i==last: continue
		at -= NIGHTS[i].weight_of
		if at<0: return i
	return 0
