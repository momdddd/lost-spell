extends RefCounted
## Places a night can happen in. The camp, its fire and the portal are the same
## everywhere, everything beyond the camp comes from here. Points are XZ.
## TRACK keeps its order on every map: 0-3 the way from camp, 4 the fork,
## 5-9 the west side, 10 the north, 11-15 the east side, 16 the fork again.
## Checked by tests/maps.gd: free ground, beside a trail, reachable.
const SAVE := "user://place.cfg"
const FOREST := 0
const MIRE := 1
const HAMLET := 2
const LIST := [
	{
		"name":"Старый лес","hint":"Две тропы и колокол за дальними деревьями",
		"fork":"На развилке выбери любую тропу",
		"bell":Vector3(0,0,-36.5),
		"track":[
			Vector2(0,6),Vector2(0,1),Vector2(0,-4),Vector2(-1.4,-8),
			Vector2(0,-12),Vector2(-6,-15),Vector2(-10,-20),Vector2(-12.5,-25),
			Vector2(-9,-30),Vector2(-4,-32),Vector2(0,-34.7),Vector2(5,-33),
			Vector2(11.5,-29),Vector2(13,-23),Vector2(10,-18.5),Vector2(6,-15),
			Vector2(0,-12)],
		"spurs":[],"lakes":[],
		"start":Vector2(-1.,-15.),"retreat":[Vector2(0,-12),Vector2(0,-33)],
		"lairs":[Vector2(-1.,-15.),Vector2(-11.5,-23.),Vector2(12.2,-26.),Vector2(0,-33.5)],
		"places":[
			[Vector2(-9.2,-20.),Vector2(-12.5,-19.5),Vector2(-14.5,-26.),Vector2(-8.,-28.),Vector2(-8.,-32.5)],
			[Vector2(12.2,-23.),Vector2(12.,-17.5),Vector2(15.,-24.5),Vector2(13.,-29.5),Vector2(8.5,-33.)]],
		"shrooms":[
			Vector2(-.3,-7.2),Vector2(-1.4,-10.2),Vector2(-1.5,-13.6),Vector2(-4.8,-13.6),
			Vector2(-7.8,-16.),Vector2(-10.6,-22.8),Vector2(-12.1,-26.9),Vector2(-6.2,-30.3),
			Vector2(6.6,-31.2),Vector2(10.3,-30.6),Vector2(11.2,-27.),Vector2(12.1,-20.3),
			Vector2(8.3,-18.),Vector2(4.5,-13.4)],
		"stumps":[Vector2(-3.5,-9.5),Vector2(3.,-11.5),Vector2(8.5,-14.5),Vector2(-11.,-16.5),Vector2(5.5,-18.),Vector2(9.5,-25.),Vector2(7.,-35.5)],
		"lamps":[Vector2(1.31,-5.62),Vector2(0,-14.36),Vector2(-10.65,-18.3),
			Vector2(-10.45,-25.38),Vector2(-7.04,-29.69),Vector2(10.36,-27.65),
			Vector2(13.8,-20.72),Vector2(6.73,-13.91)],
		"fog":Color("317477"),"ambient":Color("8395c8"),"moon":Color("97dfff"),
	},
	{
		"name":"Гнилая топь","hint":"Колокол на острове. Вода выдаёт шаги",
		"fork":"По гати тихо, но долго. Вброд близко, но громко",
		"bell":Vector3(0,0,-25.5),
		"track":[
			Vector2(0,6),Vector2(0,1),Vector2(0,-4),Vector2(1.5,-8),
			Vector2(0,-12),Vector2(-6.5,-14.8),Vector2(-12.5,-18),Vector2(-16,-24),
			Vector2(-14.5,-31),Vector2(-7.5,-36.5),Vector2(0,-38.5),Vector2(6.5,-36.3),
			Vector2(12,-31.5),Vector2(14.8,-25.5),Vector2(12.5,-19),Vector2(6.5,-14.5),
			Vector2(0,-12)],
		"spurs":[
			[Vector2(-16,-24),Vector2(-9.8,-26.6),Vector2(-4.2,-25.6)],
			[Vector2(0,-38.5),Vector2(1.5,-34),Vector2(1.1,-29.8)]],
		# Centre and half axes. The bell island and the log road stay dry.
		"lakes":[
			[Vector2(-.4,-26.),Vector2(12.2,10.2)],[Vector2(-19.,-13.),Vector2(4.5,3.4)],
			[Vector2(18.8,-35.),Vector2(4.2,5.2)],[Vector2(-2.5,-43.6),Vector2(6.,2.7)]],
		"start":Vector2(-1.,-13.5),"retreat":[Vector2(0,-12),Vector2(0,-38.5)],
		"lairs":[Vector2(-1.,-13.5),Vector2(-15.8,-26.),Vector2(13.8,-28.),Vector2(.5,-37.5)],
		"places":[
			[Vector2(-13.5,-23.0),Vector2(-8.0,-17.5),Vector2(-14.5,-17.0),Vector2(-16.5,-33.0),Vector2(-17.5,-24.0)],
			[Vector2(12.5,-24.0),Vector2(11.0,-20.0),Vector2(10.0,-37.0),Vector2(17.0,-23.5),Vector2(7.5,-17.5)]],
		"shrooms":[
			Vector2(0.2,-7.0),Vector2(-1.1,-11.8),Vector2(-5.7,-13.8),Vector2(-10.4,-17.8),Vector2(9.9,-17.9),Vector2(-11.1,-25.4),Vector2(-16.2,-26.3),Vector2(13.1,-27.6),Vector2(-13.5,-32.6),Vector2(11.7,-32.8),Vector2(-9.0,-34.6),Vector2(2.0,-34.7),Vector2(8.7,-35.3),Vector2(-5.2,-36.4)],
		"stumps":[Vector2(3.,-10.5),Vector2(14.,-18.),Vector2(2.5,-39.5),Vector2(8.5,-13.),Vector2(-2.5,-15.),Vector2(-8.,-13.5),Vector2(16.,-27.5)],
		"lamps":[Vector2(1.95,-5.45),Vector2(-10.1,-15.25),Vector2(-14.,-27.25),Vector2(-10.05,-36.15),Vector2(-4.1,-38.75),
			Vector2(10.65,-34.4),Vector2(15.2,-22.8),Vector2(4.7,-12.4),Vector2(-6.2,-27.3),Vector2(.05,-32.25)],
		"fog":Color("3f6b4e"),"ambient":Color("8fa88c"),"moon":Color("c9eaa8"),
	},
	{
		"name":"Деревня ведьм","hint":"Дома спят. Свет кристалла их будит",
		"fork":"По улице близко, но погаси кристалл. В обход дольше",
		"bell":Vector3(8,0,-34),
		"track":[
			Vector2(0,6),Vector2(0,1),Vector2(0,-4),Vector2(.6,-8),
			Vector2(0,-12),Vector2(-6.2,-13.6),Vector2(-12,-16.5),Vector2(-15.5,-22),
			Vector2(-14,-28.5),Vector2(-9.5,-35),Vector2(7.2,-32.4),Vector2(13.2,-29.5),
			Vector2(15.5,-24),Vector2(13.5,-18),Vector2(9.5,-14.5),Vector2(5,-12.7),
			Vector2(0,-12)],
		"spurs":[[Vector2(0,-12),Vector2(.7,-17),Vector2(-.5,-22.5),Vector2(.5,-28),Vector2(1,-33.4)]],
		"lakes":[],
		# Centre and turn, the face looks at the street.
		"huts":[
			[Vector2(-4.7,-17.6),1.5],[Vector2(5.3,-18.8),-1.68],[Vector2(-5.5,-23.6),1.66],
			[Vector2(5.2,-26.6),-1.45],[Vector2(-4.5,-29.4),1.42]],
		"fences":[[Vector2(-3.4,-20.1),Vector2(-4.2,-21.5)],[Vector2(3.9,-21.3),Vector2(5.9,-21.9)],[Vector2(-4.1,-26.0),Vector2(-5.6,-26.9)],[Vector2(4.,-29.2),Vector2(5.5,-30.)]],
		"ropes":[[Vector2(-3.3,-18.3),Vector2(3.9,-19.)],[Vector2(-4.1,-24.2),Vector2(3.8,-26.2)]],
		"pumpkins":[Vector2(-3.3,-15.3),Vector2(7.6,-21.6),Vector2(-7.9,-26.9),Vector2(3.3,-29.9)],
		"start":Vector2(-1.,-13.5),"retreat":[Vector2(0,-12),Vector2(.8,-33)],
		"lairs":[Vector2(-1.,-13.5),Vector2(-15.,-24.5),Vector2(14.6,-26.),Vector2(-2.5,-34.1)],
		"places":[
			[Vector2(-13.0,-24.5),Vector2(-13.5,-16.5),Vector2(-5.0,-32.5),Vector2(-12.0,-35.5),Vector2(-3.0,-22.0)],
			[Vector2(15.5,-19.0),Vector2(13.5,-31.5),Vector2(8.0,-15.5),Vector2(3.0,-30.5),Vector2(17.5,-25.5)]],
		"shrooms":[Vector2(-13.7,-20.5),Vector2(0.6,-20.9),Vector2(13.5,-26.9),Vector2(-15.0,-27.3),Vector2(5.0,-12.0),Vector2(-10.4,-16.5),Vector2(-0.1,-28.8),Vector2(-11.8,-32.9),Vector2(-0.1,-7.8),Vector2(12.4,-17.9),Vector2(-2.9,-12.0),Vector2(15.3,-21.3),Vector2(10.1,-14.1),Vector2(-3.5,-34.8)],
		"stumps":[Vector2(-2.5,-24.0),Vector2(17.5,-23.0),Vector2(-9.5,-13.0),Vector2(2.5,-10.0),Vector2(-12.5,-26.0),Vector2(9.0,-16.5),Vector2(-1.5,-16.5)],
		"lamps":[Vector2(2.1,-5.5),Vector2(-1.3,-14.2),Vector2(-9.4,-16.9),Vector2(-16.9,-25.1),Vector2(-10.1,-31.2),
			Vector2(-1.9,-35.6),Vector2(13.1,-26.4),Vector2(16.,-20.3),Vector2(7.5,-12.3),Vector2(1.2,-24.4)],
		"fog":Color("51467a"),"ambient":Color("9c8fc4"),"moon":Color("ffd9a8"),
	},
]
const WATER := -.3

static func saved() -> int:
	var file := ConfigFile.new()
	if file.load(SAVE)!=OK: return FOREST
	var n = file.get_value("place","map",FOREST)
	return n if n is int and n>=0 and n<LIST.size() else FOREST

## The number behind the maps stands for the night of the day, see daynight.gd.
static func saved_day() -> bool:
	var file := ConfigFile.new()
	if file.load(SAVE)!=OK: return false
	var n = file.get_value("place","map",FOREST)
	return n is int and n==LIST.size()

static func save(n: int) -> void:
	var file := ConfigFile.new()
	file.set_value("place","map",n)
	if file.save(SAVE)!=OK: push_warning("Не удалось сохранить место.")
