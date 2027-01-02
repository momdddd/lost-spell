extends RefCounted
## The wide forest around the old middle of every map. The middle keeps its
## layout from maps.gd. Here grow three ways out of it, a ring of trails and
## eight places with a name, one for each thing that can be looked for.
## All numbers come from the map number, so every computer grows the same.
## Checked by tests/wilds.gd.
const Maps := preload("res://world/maps.gd")
## The old middle. Its dice must never notice the new ground.
const CORE := Rect2(-22,-45,44,57)
## Everybody stays inside this, and north of FLANK unless in the middle.
const SIDE := 44.
const NORTH := -90.
const FLANK := -8.
## Open ground around the middle of a place.
const GLADE := 4.6
## What a thing may lie on: a ring around the landmark, free by design.
const RING := 2.5
enum Site { SPRING, EMBERS, GRAVES, WEBS, BONES, OAK, NEST, CIRCLE }
const NAMES := ["Ледяной ключ","Горелая поляна","Забытые могилы","Паучья балка","Кости великана","Расколотый дуб","Гнездо Ночницы","Каменный круг"]
## Who lives at which of the eight points, by map.
const ORDER := [
	[Site.SPRING,Site.WEBS,Site.BONES,Site.GRAVES,Site.NEST,Site.OAK,Site.CIRCLE,Site.EMBERS],
	[Site.GRAVES,Site.BONES,Site.SPRING,Site.NEST,Site.OAK,Site.EMBERS,Site.WEBS,Site.CIRCLE],
	[Site.OAK,Site.CIRCLE,Site.EMBERS,Site.WEBS,Site.SPRING,Site.BONES,Site.NEST,Site.GRAVES]]
## Ways out of the middle, west, east and north, and the first stop north.
const EXITS := [
	[Vector2(-12.5,-25),Vector2(13,-23),Vector2(-1.5,-41.3),Vector2(-3,-47)],
	[Vector2(-16,-24),Vector2(14.8,-25.5),Vector2(6.5,-36.3),Vector2(8,-46.5)],
	[Vector2(-15.5,-22),Vector2(15.5,-24),Vector2(8.5,-38),Vector2(6,-46)]]
const MIRROR := [1.,-1.,1.]
const NODES := {
	"a":Vector2(-21,-26),"b":Vector2(-29,-25),"c":Vector2(-34,-36),"d":Vector2(-29,-48),"e":Vector2(-33,-60),
	"f":Vector2(-28,-72),"g":Vector2(-16,-79),"h":Vector2(-2,-75),"i":Vector2(16,-74),"j":Vector2(28,-66),
	"k":Vector2(35,-54),"l":Vector2(31,-42),"m":Vector2(34,-31),"n":Vector2(29,-22),"o":Vector2(21,-24),
	"p":Vector2(0,-57),"q":Vector2(-15,-52),"r":Vector2(15,-51)}
## The eight points: where the side path leaves the ring, and the middle.
const POINTS := [["b",Vector2(-36,-17.5)],["d",Vector2(-38.5,-49)],["f",Vector2(-36.5,-77)],["p",Vector2(-9.5,-65)],
	["h",Vector2(-3,-84)],["i",Vector2(24,-81)],["k",Vector2(39,-63)],["n",Vector2(37,-16.5)]]
const PONDS := [[Vector2(-17,-64),Vector2(6.5,4.5)],[Vector2(-22,-41),Vector2(4.6,5.4)]]

static func widen(n: int) -> Dictionary:
	var map: Dictionary = Maps.LIST[n].duplicate()
	var side: float = MIRROR[n]
	var dice := RandomNumberGenerator.new()
	dice.seed = 60611+n
	var at := {}
	for key in NODES:
		var v: Vector2 = NODES[key]
		if n and not key in ["a","o"]: v += Vector2(dice.randf_range(-2.4,2.4),dice.randf_range(-2.,2.))
		at[key] = Vector2(v.x*side,v.y)
	var out: Array = EXITS[n]
	var west: Vector2 = out[0 if side>0. else 1]
	var east: Vector2 = out[1 if side>0. else 0]
	var ring := [west]
	for key in "abcdefghijklmno": ring.append(at[key])
	ring.append(east)
	map.wild = [ring,[out[2],out[3],at.p,at.h],[at.d,at.q,at.p,at.r,at.l]]
	map.sites = []
	map.posts = []
	for i in POINTS.size():
		var gate: Vector2 = at[POINTS[i][0]]
		var middle: Vector2 = POINTS[i][1]*Vector2(side,1)
		var turn := (middle-gate).normalized()
		map.wild.append([gate,middle-turn*2.2])
		map.sites.append({"kind":ORDER[n][i],"at":middle,"gate":gate})
	# Ten more spots for the screamers, beside the new trails.
	var caps: Array = map.shrooms.duplicate()
	for i in 10:
		var from: Vector2 = ring[1+i+i/2]
		var to: Vector2 = ring[2+i+i/2]
		caps.append(from.lerp(to,.45)+(to-from).normalized().orthogonal()*(.72 if i%2 else -.72))
	map.shrooms = caps
	# A lamp beside every place where a trail begins or splits.
	var lamps: Array = map.lamps.duplicate()
	for key in "abdfhiknlpqr":
		var v: Vector2 = at[key]
		var best := v
		var gap := 0.
		for k in 16:
			var c := v+Vector2(1.75,0).rotated(TAU*k/16.)
			var d := INF
			for line in map.wild: for j in range(1,line.size()): d = minf(d,Geometry2D.get_closest_point_to_segment(c,line[j-1],line[j]).distance_to(c))
			for spot in map.places[0]+map.places[1]+map.stumps: if spot.distance_to(c)<2.2: d = minf(d,.2)
			if d>gap:
				gap = d
				best = c
		lamps.append(best)
		map.posts.append([best,v])
	map.lamps = lamps
	if map.lakes: map.lakes = map.lakes+PONDS.map(func(l): return [l[0]*Vector2(side,1),l[1]])
	# Boards on the way out of the middle: where this trail leads to.
	map.signs = [[out[0],at.a if side>0. else at.o],[out[1],at.o if side>0. else at.a],[out[2],out[3]]]
	return map

static func site_of(here: Dictionary, kind: int) -> Dictionary:
	for s in here.sites: if s.kind==kind: return s
	return here.sites[0]

static func inside(v: Vector2) -> bool:
	if CORE.has_point(v): return true
	return absf(v.x)<SIDE and v.y>NORTH and v.y<FLANK
