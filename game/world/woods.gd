extends Node3D
## The path is a loop with a short approach from camp. All coordinates use XZ.
## Solids and the shapes that stop the camera come from the seeded layout below
## and must not change: routes, hiding places and every test rely on them. What
## the player sees is dressed on top from world/flora.gd with its own dice.
const Flora := preload("res://world/flora.gd")
const Batch := preload("res://world/facets.gd")
const SPAWN := Vector3(0,0.05,6.4)
const FIRE := Vector3(-1.85,0,1.05)
const GATE := Vector3(3.7,0,-2.1)
## The chosen place. Camp, fire and gate never change, the rest follows `here`.
const Maps := preload("res://world/maps.gd")
static var index := 0
const Wilds := preload("res://world/wilds.gd")
static var here: Dictionary = Wilds.widen(0)
static var TRACK: Array = Maps.LIST[0].track
static var BELL: Vector3 = Maps.LIST[0].bell
## Every straight piece of trail as [from, to], side paths included.
static var LINKS: Array = _links(here,true)
## Only those of the old middle: its dice never notice the new ones.
static var OLD: Array = _links(here,false)
## Links near each square of the map, filled on demand.
static var _near := {}
const BARK := Color("443542")
const ROCK := Color("465763")
const MINT := Color("8affef")
const CORE := Wilds.CORE
## The whole walkable land. Beside the camp only the middle is open, see Wilds.inside.
const BOUNDS := Rect2(-44,-90,88,102)
## Squares of the floor.
const FLOOR := Rect2i(-54,-101,108,124)
var rng := RandomNumberGenerator.new()
var terrain := StaticBody3D.new()
var obstacles := StaticBody3D.new()
var trunks: Array[Vector3] = []
var _cylinders := {}
var blockers := StaticBody3D.new()
const CAMERA_LAYER := 4
## Dice are rolled, nothing is built.
var _mute := false
## The layout dice as they stood before the undergrowth got its own.
const AFTER_LAYOUT := 6167469789491204509
## Trees switch to a simple shape here, almost lost in the fog.
const NEAR := 27.
## From here plants and trees are drawn with fewer facets: [full, modest].
const PLANT_DETAIL := [10.5,6.]
const TREE_DETAIL := [15.,8.]
var deco := RandomNumberGenerator.new()
var moonlight := ShaderMaterial.new()
var _beams: MultiMeshInstance3D
var leaves := CPUParticles3D.new()
## Water, log road and lights of the mire, null in a forest without lakes.
var mire
## Sleeping huts of the village, null elsewhere.
var hamlet
const Hamlet := preload("res://world/hamlet.gd")
var watchers := preload("res://world/watchers.gd").new()
## The eight named places of the wide forest.
var haunts
var _stands := {}
var _small_things: Array[MultiMeshInstance3D] = []
var _near_layer: Array[MultiMeshInstance3D] = []
var _far_layer: Array[MultiMeshInstance3D] = []
var _corners := PackedVector3Array()

## The camera meets the plain layout shapes, not every needle.
func camera_surface(g: Batch) -> void:
	var collider := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(g.vertices)
	shape.backface_collision = true
	collider.shape = shape
	blockers.add_child(collider)


static func _links(map: Dictionary, wide: bool) -> Array:
	var result := []
	for line in [map.track]+map.spurs+(map.wild if wide else []):
		for i in range(1,line.size()): result.append([line[i-1],line[i]])
	return result

static func choose(n: int) -> void:
	index = clampi(n,0,Maps.LIST.size()-1)
	here = Wilds.widen(index)
	TRACK = here.track
	BELL = here.bell
	LINKS = _links(here,true)
	OLD = _links(here,false)
	_near.clear()

## How far inside the open water a point is. The island and the log road,
## wherever they cross a lake, push the water back.
static func lake(p: Vector2) -> float:
	var best := shore(p)
	if best<=0.: return best
	best = minf(best,p.distance_to(Vector2(BELL.x,BELL.z))-4.7)
	return minf(best,trail_distance(p)-1.25)

## The same without the road: where the road has to be built of logs.
static func shore(p: Vector2) -> float:
	var best := -9.
	for pool in here.lakes:
		var half: Vector2 = pool[1]
		best = maxf(best,(1.-((p-pool[0])/half).length())*minf(half.x,half.y))
	return best

## Deep enough to slow a mage down and to splash.
static func wet(p: Vector2) -> bool:
	return not here.lakes.is_empty() and shore(p)>0. and ground(p.x,p.y)<Maps.WATER-.08

static func wading(at: Vector3) -> bool:
	return at.y<Maps.WATER-.05 and wet(Vector2(at.x,at.z))

static func ground(x: float, z: float) -> float:
	var camp := smoothstep(6.8,12.0,Vector2(x,z).length())
	var grove := smoothstep(5.4,11.5,Vector2(x-BELL.x,z-BELL.z).length())
	var ridge := smoothstep(37,48,absf(x)) + smoothstep(8,17,z) + smoothstep(83,95,-z) + smoothstep(15,26,absf(x))*smoothstep(-16,-7,z)
	# Every named place stands on level ground.
	if absf(x)>19. or z< -42.:
		for s in here.sites: grove = minf(grove,smoothstep(3.4,8.,Vector2(x-s.at.x,z-s.at.y).length()))
	var hills := 0.46*sin(x*0.4+z*0.13) + 0.33*cos(z*0.48-x*0.17) + 0.36*sin(z*0.18)
	if here.has("huts"): return (hills*.35+.45)*camp*grove+ridge*3.6
	if here.lakes.is_empty(): return (hills+0.54)*camp*grove+ridge*3.6
	# The mire is flatter, and its lakes are dug out of it.
	var bed := lake(Vector2(x,z))
	var dry := (hills*.42+.5)*camp*grove+ridge*3.6
	return lerpf(dry,-.85,smoothstep(0.,2.4,bed)) if bed>0. else dry

static func pos(x: float,z: float) -> Vector3:
	return Vector3(x,ground(x,z),z)

static func from_point(p: Vector2) -> Vector3:
	return pos(p.x,p.y)

## Far links are left out by squares: the forest asks a hundred thousand times.
static func trail_distance(p: Vector2) -> float:
	var key := Vector2i((p/6.).floor())
	var close = _near.get(key)
	if close==null:
		var mid := (Vector2(key)+Vector2.ONE*.5)*6.
		var far := LINKS.map(func(l): return Geometry2D.get_closest_point_to_segment(mid,l[0],l[1]).distance_to(mid))
		var limit: float = far.min()+8.5
		close = []
		for i in LINKS.size(): if far[i]<=limit: close.append(LINKS[i])
		_near[key] = close
	return _nearest_link(p,close)

static func _nearest_link(p: Vector2, links: Array) -> float:
	var best := INF
	for link in links:
		var nearest := Geometry2D.get_closest_point_to_segment(p,link[0],link[1])
		best = minf(best,nearest.distance_squared_to(p))
	return sqrt(best)

## Above zero outside the open ground of the eight places.
static func glade(p: Vector2) -> float:
	var best := INF
	for s in here.sites: best = minf(best,p.distance_to(s.at))
	return best-Wilds.GLADE

static func clearing(p: Vector2) -> float:
	return minf(p.length()-6.45, p.distance_to(Vector2(BELL.x,BELL.z))-5.15)

func rr(lo: float, hi: float) -> float:
	return rng.randf_range(lo,hi)

func angle_dir(a: float) -> Vector3:
	return Vector3(cos(a),0,sin(a))

func _ready() -> void:
	rng.seed = 86725+index
	deco.seed = 4471+index
	terrain.name = "Ground"
	obstacles.name = "Solids"
	blockers.name = "CameraOnly"
	blockers.collision_layer = CAMERA_LAYER
	blockers.collision_mask = 0
	add_child(blockers)
	add_child(terrain)
	add_child(obstacles)
	_make_floor()
	_make_limit()
	_grow_woods()
	_grow_wilds()
	_verge()
	if index==0: rng.state = AFTER_LAYOUT
	_webs()
	if here.lakes:
		mire = preload("res://world/mire.gd").new()
		add_child(mire)
		mire.flood(self)
		Flora.calm(mire)
	if here.has("huts"):
		hamlet = Hamlet.new()
		add_child(hamlet)
		hamlet.raise(self)
		Flora.calm(hamlet)
	haunts = preload("res://world/haunts.gd").new()
	haunts.name = "Haunts"
	add_child(haunts)
	haunts.raise(self)
	Flora.calm(haunts)
	_plant()
	_moonbeams()
	add_child(watchers)
	watchers.settle(self)

func cylinder(at: Vector3, rad: float, height: float) -> void:
	var key := Vector2(snappedf(rad,0.025),height)
	if not _cylinders.has(key):
		var shape := CylinderShape3D.new()
		shape.height = height
		shape.radius = key.x
		_cylinders[key] = shape
	var part := CollisionShape3D.new()
	part.position = at+Vector3.UP*(height*0.5-0.18)
	part.shape = _cylinders[key]
	obstacles.add_child(part)

func solid_box(at: Vector3, size: Vector3, turn := 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var part := CollisionShape3D.new()
	part.position = at
	part.rotation.y = turn
	part.shape = shape
	obstacles.add_child(part)

func _corner(x: int,z: int) -> Vector3:
	return pos(x+0.235*sin(x*538.1+z*315.7),z+0.235*cos(z*174.1-x*521.5))

func _make_floor() -> void:
	var g := Batch.new()
	# The middle used to take its floor colours from these dice.
	for i in 68*78*4: rng.randf()
	var tint := RandomNumberGenerator.new()
	tint.seed = 991+index
	# Exact same triangles for rendering and walking.
	for x in range(FLOOR.position.x,FLOOR.end.x):
		for z in range(FLOOR.position.y,FLOOR.end.y):
			if z>6 and absi(x)>34: continue
			var a := _corner(x,z)
			var b := _corner(x,z+1)
			var c := _corner(x+1,z+1)
			var d := _corner(x+1,z)
			var p := Vector2(x+0.5,z+0.5)
			var edge := minf(trail_distance(p)-1.05,minf(clearing(p)+2.4,glade(p)+1.4))
			var dirt := Color("504742").lerp(Color("46444b"),tint.randf())
			var moss := Color("1e3c36").lerp(Color("354745"),tint.randf())
			var col := dirt.lerp(moss,smoothstep(-0.63,0.86,edge+tint.randf_range(-.28,.28)))
			if here.lakes: col = col.lerp(Color("232b22"),.85*smoothstep(.1,-.5,ground(p.x,p.y)))
			g.tri(a,b,c,col)
			g.tri(a,c,d,col.darkened(tint.randf()*.09))
	# The shader draws the edge of the trail from this distance.
	var edges := {}
	for i in g.vertices.size():
		var v := Vector2(g.vertices[i].x,g.vertices[i].z)
		if not edges.has(v): edges[v] = minf(trail_distance(v)-1.05,minf(clearing(v)+2.4,glade(v)+1.4))
		g.effects[i] = Vector2(edges[v],0)
	var item := g.bake(self,"HollowFloor",false)
	item.material_override = Flora.surface_of(Flora.SOIL,true)
	var surface := CollisionShape3D.new()
	surface.shape = item.mesh.create_trimesh_shape()
	terrain.add_child(surface)

func _make_limit() -> void:
	# Tall ridges close off the playable area. Boxes catch gaps between boulders.
	for s in [-1,1]:
		solid_box(Vector3(22.5*s,3,2.5),Vector3(1,18,22))
		solid_box(Vector3(33.5*s,3,-7.5),Vector3(23,18,1))
		solid_box(Vector3(44.5*s,3,-49),Vector3(1,18,84))
	solid_box(Vector3(0,3,-90.5),Vector3(91,18,1))
	solid_box(Vector3(0,3,12.5),Vector3(46,18,1))
	# The old fence around the middle still rolls its dice.
	_mute = true
	var g := Batch.new()
	for i in 2:
		for j in range(-23,24,2): _crag(g,pos(j,-45 if i==0 else 12),rr(1.6,2.9),rr(2.2,5.2))
		for j in range(-45,13,2): _crag(g,pos(-22 if i==0 else 22,j),rr(1.7,2.45),rr(2.4,4.5))
	_mute = false
	g = Batch.new()
	var kept := rng.state
	rng.seed = 7103+index
	for s in [-1,1]:
		for j in range(-23,24,2): if s>0: _crag(g,pos(j,12),rr(1.6,2.9),rr(2.2,5.2))
		for j in range(-7,13,2): _crag(g,pos(22*s,j),rr(1.7,2.45),rr(2.4,4.5))
		for j in range(23,45,2): _crag(g,pos(j*s,-7),rr(1.7,2.6),rr(2.4,4.8))
		for j in range(-89,-7,2): _crag(g,pos(44*s,j),rr(1.7,2.6),rr(2.4,5.))
	for j in range(-43,44,2): _crag(g,pos(j,-90),rr(1.7,2.7),rr(2.4,5.2))
	rng.state = kept
	camera_surface(g)

## The layout stone only rolls the dice. The camera stops at the stone that is
## really drawn, otherwise it could end up inside.
func _crag(g: Batch, p: Vector3, size: float, height: float) -> void:
	boulder(Batch.new(),p,size,height)
	if _mute: return
	var look := deco.randi()%5
	var at := Transform3D(Basis(Vector3.UP,deco.randf()*TAU).scaled(Vector3(size,height,size)),p)
	g.vertices.append_array(at*Flora.hull("rock",look))
	put("rock",look,Flora.STONE,at,_tone(.72,1.12),12.,[0.,70.],true)

func boulder(g: Batch, p: Vector3, size: float, height: float) -> void:
	var tint := ROCK.lerp(Color("263136"),rr(0.18,0.86))
	var top := p + Vector3.UP*height + angle_dir(rr(0,TAU))*size*0.22
	var ring := []
	var base := []
	for i in 7:
		var dir := angle_dir(TAU*i/7.0)
		base.append(p + dir*size*rr(0.88,1.1) - Vector3.UP*size*0.34)
		ring.append(top + dir*size*rr(0.52,0.84) - Vector3.UP*height*rr(0.09,0.38))
	for i in 7:
		g.quad(base[i-1],ring[i-1],ring[i],base[i],tint.darkened(rr(0,0.12)))
		g.tri(ring[i],ring[i-1],top,tint.lerp(Color("537264"),rr(0,0.44)))

func _grow_woods() -> void:
	# Cluster by 12 m squares so the renderer can cull whole stands.
	for cx in range(-3,3):
		for cz in range(-5,2):
			var g := Batch.new()
			for i in range(24):
				var v := Vector2(cx*12+rr(0,12),cz*12+rr(0,12))
				var gap := clearing(v)
				if gap < 0 or _nearest_link(v,OLD)<2.05: continue
				# A few bare trunks stand in the water, the rest keeps to the land.
				if here.lakes and (shore(v)>-.3 and i%5 or shore(v)<-.3 and i%4==3): continue
				if here.has("huts") and not _green(v,i): continue
				var p := from_point(v)
				var near := CORE.grow(1.5).has_point(v)
				var radius := rr(0.18,0.51)
				# Trees of the middle give way to the new trails, their dice do not.
				_mute = not near or trail_distance(v)<2.05 or _stash(v)<1.9
				if near:
					var conflict := false
					var old := Vector3(v.x,_old_ground(v),v.y)
					for other in _old_trunks:
						if other.distance_squared_to(old)<2.45:
							conflict = true
							break
					if conflict: continue
					_old_trunks.append(old)
					if not _mute:
						trunks.append(p)
						cylinder(p,radius*1.14,5.0)
				_tree(Batch.new() if _mute else g,p,radius,near)
				_mute = false
			if g.vertices.size()>0 and absi(cx)<3 and cz>=-4: camera_surface(g)
	var g := Batch.new()
	for i in 112:
		var v := Vector2(rr(-20.0,20.0),rr(-43.0,10.0))
		if clearing(v)<0.4 or _nearest_link(v,OLD)<2.55: continue
		if here.lakes and (i%2 or shore(v)>-.6): continue
		if here.has("huts") and not _green(v,1): continue
		var size := rr(0.5,1.24)
		var height := rr(0.73,1.64)
		var p := from_point(v)
		_mute = trail_distance(v)<2.55 or _stash(v)<1.9
		_crag(g,p,size,height)
		if not _mute: cylinder(p,size*0.84,height+0.15)
		_mute = false
	camera_surface(g)

## Metres to the nearest hiding place or sleeping stump.
func _stash(v: Vector2) -> float:
	var best := INF
	for side in here.places+[here.stumps]:
		for at: Vector2 in side: best = minf(best,at.distance_to(v))
	return best

var _old_trunks: Array[Vector3] = []
## The middle stood between ridges before the land grew.
func _old_ground(v: Vector2) -> float:
	return ground(v.x,v.y)+3.6*(smoothstep(15,26,absf(v.x))*(1.-smoothstep(-16,-7,v.y))+smoothstep(41,53,-v.y))

## The new ground around the middle: thinner woods, more stones, and a dark
## ring of plain trees behind the fence.
func _grow_wilds() -> void:
	var kept := rng.state
	rng.seed = 52021+index
	var standing := {}
	for t in trunks: standing[Vector2i((Vector2(t.x,t.z)/2.).floor())] = Vector2(t.x,t.z)
	for cx in range(-5,5):
		for cz in range(-9,1):
			var g := Batch.new()
			for i in 38:
				var v := Vector2(cx*12+rr(0,12),cz*12+rr(0,12))
				if CORE.grow(1.5).has_point(v) or not FLOOR.grow(-2).has_point(Vector2i(v)): continue
				var home := Wilds.inside(v)
				if not home and (v.y>2. or i%3==0): continue
				if trail_distance(v)<2.1 or glade(v)<.3: continue
				if here.lakes and (shore(v)>-.3 and i%5): continue
				var p := from_point(v)
				var radius := rr(.18,.51)
				if home:
					var key := Vector2i((v/2.).floor())
					var tight := false
					for dx in range(-1,2):
						for dy in range(-1,2):
							var t = standing.get(key+Vector2i(dx,dy))
							if t!=null and t.distance_to(v)<1.7: tight = true
					if tight: continue
					standing[key] = v
					trunks.append(p)
					cylinder(p,radius*1.14,5.)
				_tree(g,p,radius,home)
			if g.vertices.size(): camera_surface(g)
	var g := Batch.new()
	for i in 260:
		var v := Vector2(rr(-42.,42.),rr(-88.,-11.))
		if CORE.has_point(v) or trail_distance(v)<2.6 or glade(v)<.9: continue
		if here.lakes and shore(v)>-.6: continue
		var size := rr(.5,1.35)
		var height := rr(.73,1.9)
		var p := from_point(v)
		_crag(g,p,size,height)
		cylinder(p,size*.84,height+.15)
	camera_surface(g)
	rng.state = kept

## The village is a clearing: no tree at a wall, few between the houses.
func _green(v: Vector2, i: int) -> bool:
	if Hamlet.indoors(here.huts,v,1.5): return false
	for f in here.fences:
		if Geometry2D.get_closest_point_to_segment(v,f[0],f[1]).distance_to(v)<1.4: return false
	for at in [Hamlet.WELL,Hamlet.CROW]+here.pumpkins: if v.distance_to(at)<2.: return false
	return absf(v.x)>9. or v.y< -32. or v.y>-15. or i%6==0

func _tree(g: Batch, p: Vector3, radius: float, near: bool) -> void:
	var h := rr(8.5,15.2)+radius*5.3
	# Leave a gap in the distant canopy for moonrise above the main trail.
	if p.z < -5 and absf(p.x-(6.4-p.z)*0.088)<3.4+0.08*(6.4-p.z):
		h = clampf(0.28*(6.4-p.z)-p.y,5.6,12.0)
	var dir := angle_dir(rr(0,TAU))
	var tip := p + Vector3.UP*h + dir*rr(0.6,2.5)
	var trunk := BARK.darkened(rr(0.04,0.39))
	var knee := p + Vector3.UP*3.0 + dir*0.08
	var dead := rng.randf()<(.28 if here.lakes.is_empty() else (1. if shore(Vector2(p.x,p.z))>-.3 else .42))
	g.beam(p-Vector3.UP*0.55,knee,radius*1.25,radius*0.86,trunk,7,false)
	g.beam(knee,tip,radius*0.86,0.013,trunk,7,false)
	if near:
		for j in 5:
			var side := angle_dir(j*1.257+dir.x)
			var q := p+side*radius*1.5
			var root := p+side*radius*rr(2.6,4.0)
			root.y = ground(root.x,root.z)-0.08
			g.beam(p+Vector3.UP*radius*1.8,q+Vector3.UP*0.15,radius*0.75,0.17,trunk,5,false)
			g.beam(q+Vector3.UP*0.15,root,0.18,0.02,trunk,5,false)
		for j in range(8 if dead else 4):
			var b := knee.lerp(tip,j*0.069) - Vector3.UP*0.4
			var out := angle_dir(j*2.4+dir.z*3)
			var mid := b+out*rr(0.56,1.55)+Vector3.UP*rr(-0.21,1.08)
			var end := mid+out*rr(0.42,1.15)+Vector3.UP*rr(0.16,1.44)
			g.beam(b,mid,radius*0.47,0.083,trunk,5,false)
			g.beam(mid,end,0.09,0.0,trunk,5,false)
			g.beam(mid.lerp(end,0.49),mid+Vector3.UP*1.1+out*0.14,0.056,0.0,trunk,4,false)
	if dead:
		_dress(p,tip,radius,0.,near)
		return
	var shade := Color("143534").lerp(Color("304846"),rr(0,0.68))
	var tiers := 5 if near else 4
	var broad := rr(1.68,2.65)
	var low := rr(3.0,5.0) if near else rr(1.5,3.5)
	_dress(p,tip,radius,broad,near)
	for j in tiers:
		var t := float(j)/tiers
		var center := p.lerp(tip,t)
		center.y += low*(1.0-t)
		var high := center+Vector3.UP*minf(4.5,maxf(0.65,h-(center.y-p.y)))
		var span := broad*(1.0-0.8*t)
		var count := 16 if near else 9
		var edge := PackedVector3Array()
		for s in count:
			var tooth := s%2
			edge.append(center+angle_dir(s*TAU/count+j*0.33)*span*(1.0-tooth*0.23)+Vector3.UP*(tooth*0.6+rr(-0.29,0.21)))
		for s in count:
			g.tri(edge[s-1],high,edge[s],shade.lightened(0.032*j).darkened(rr(0,0.23)))
			if near: g.tri(edge[s],center+Vector3.UP*0.33,edge[s-1],shade.darkened(0.23))

## The same tree as in the layout: same foot, tip, girth and width of crown.
func _dress(p: Vector3, tip: Vector3, radius: float, broad: float, near: bool) -> void:
	var turn := Basis(Vector3.UP,deco.randf()*TAU)
	# Giants: the picture is half as tall again as the layout.
	var lean := (tip-p)*1.5
	broad *= 1.12
	var girth := radius*1.16/Flora.GIRTH
	var variant := deco.randi()%5 if broad>0. else 5+deco.randi()%3
	var bark := _tone(.78,1.22)
	var trunk := Transform3D(Basis(turn.x*girth,lean/Flora.TALL,turn.z*girth),p)
	# Close trees borrow the shadow of their plain twin: same outline, far cheaper.
	if near:
		put("trunk",variant,Flora.BARK_KIND,trunk,bark,12.,[0.,NEAR],false)
		# Slimmer, so it stays inside the bark and does not stain it.
		put("fartrunk",variant,Flora.BARK_KIND,Transform3D(Basis(turn.x*girth*.68,lean/Flora.TALL,turn.z*girth*.68),p),bark,12.,[0.,NEAR],true)
	put("fartrunk",variant,Flora.BARK_KIND,trunk,bark,12.,[NEAR if near else 0.,70.],false)
	if broad<=0.: return
	# The lowest boughs stay above the heads whatever the height is.
	var low := clampf(lean.y*.36,4.4,6.6)
	var tall := (lean.y-low)/(Flora.TALL-3.4)
	var up := lean/lean.y
	var width := broad/Flora.CROWN
	var crown := Transform3D(Basis(turn.x*width,up*tall,turn.z*width),p+up*(low-3.4*tall))
	# Willows weep over the mire, firs are rare there.
	var crown_of := "weep" if here.lakes and variant%4 else "crown"
	if crown_of=="weep": crown = Transform3D(Basis(turn.x*width*1.25,up*tall,turn.z*width*1.25),crown.origin)
	var green := _tone(.62,1.1).lerp(Color(.8,.86,1.05),deco.randf()*.4)
	if near:
		put(crown_of,variant%3,Flora.LEAF,crown,green,12.,[0.,NEAR],false)
		put("farcrown",0,Flora.LEAF,crown,green,12.,[0.,NEAR],true)
	put("farcrown" if crown_of=="crown" else "farweep",0,Flora.LEAF,crown,green,12.,[NEAR if near else 0.,70.],false)

func _tone(lo: float, hi: float) -> Color:
	var v := deco.randf_range(lo,hi)
	return Color(v*deco.randf_range(.95,1.05),v,v*deco.randf_range(.95,1.05))

## Collects copies of one mesh inside one square of the forest.
func put(title: String, variant: int, kind: int, at: Transform3D, tint: Color, cell: float, span: Array, shadow: bool) -> void:
	if _mute: return
	var key := [title,variant,floori(at.origin.x/cell),floori(at.origin.z/cell),span[0]]
	if not _stands.has(key): _stands[key] = {"kind":kind,"span":span,"shadow":shadow,"at":[],"tint":[]}
	_stands[key].at.append(at)
	_stands[key].tint.append(tint)

func _plant() -> void:
	for key in _stands:
		var stand: Dictionary = _stands[key]
		if key[0] in Flora.LAYERED:
			var split: float = (PLANT_DETAIL if stand.span[1]<25. else TREE_DETAIL)[0]
			_layer(key,stand,[stand.span[0],split],false)
			_layer(key,stand,[split,stand.span[1]],true)
		else: _layer(key,stand,stand.span,false)
	_stands.clear()

func _layer(key: Array, stand: Dictionary, span: Array, simple: bool) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = Flora.piece(key[0],key[1],simple)
	many.instance_count = stand.at.size()
	for i in many.instance_count:
		many.set_instance_transform(i,stand.at[i])
		many.set_instance_color(i,stand.tint[i])
	var item := MultiMeshInstance3D.new()
	item.name = String(key[0]).capitalize()
	item.set_meta("piece",key[0])
	item.multimesh = many
	item.material_override = Flora.surface_of(stand.kind,stand.shadow)
	if key[0] in Flora.LAYERED: (_far_layer if simple else _near_layer).append(item)
	item.visibility_range_begin = span[0]
	item.visibility_range_end = span[1]
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if stand.shadow: item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key[0]=="rock" else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	if stand.span[1]<25.:
		_small_things.append(item)
		# A headless server forgets instance transforms, the test needs them.
		item.set_meta("places",stand.at)
	add_child(item)

const ROW := FLOOR.size.y+1
## Height and slope of the real facets, so flat things lie on the ground.
func lie(v: Vector2, turn: float, size: float) -> Transform3D:
	if _corners.is_empty():
		for x in range(FLOOR.position.x,FLOOR.end.x+1):
			for z in range(FLOOR.position.y,FLOOR.end.y+1): _corners.append(_corner(x,z))
	var cx := floori(v.x)
	var cz := floori(v.y)
	for shift in [Vector2i(0,0),Vector2i(-1,0),Vector2i(0,-1),Vector2i(1,0),Vector2i(0,1),Vector2i(-1,-1),Vector2i(1,1),Vector2i(-1,1),Vector2i(1,-1)]:
		var i: int = (cx+shift.x-FLOOR.position.x)*ROW+cz+shift.y-FLOOR.position.y
		if i<0 or i+ROW+1>=_corners.size(): continue
		for face in [[i,i+1,i+ROW+1],[i,i+ROW+1,i+ROW]]:
			var a := _corners[face[0]]
			var b := _corners[face[1]]
			var c := _corners[face[2]]
			if not Geometry2D.point_is_inside_triangle(v,Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(c.x,c.z)): continue
			var up := (b-a).cross(c-a).normalized()
			if up.y<0.: up = -up
			var y := a.y-(up.x*(v.x-a.x)+up.z*(v.y-a.z))/up.y
			var side := Vector3(cos(turn),0,sin(turn)).slide(up).normalized()
			return Transform3D(Basis(side,up,side.cross(up))*size,Vector3(v.x,y,v.y))
	return Transform3D(Basis(Vector3.UP,turn)*size,from_point(v))

func _small(title: String, variants: int, v: Vector2, size: float, kind := Flora.LEAF, tint := _tone(.72,1.15)) -> void:
	# One look per square keeps the number of draw calls low.
	var look := absi(hash([title,floori(v.x/6.),floori(v.y/6.)]))%variants
	put(title,look,kind,lie(v,deco.randf()*TAU,size),tint,6.,[0.,23.],false)

func _verge() -> void:
	for cx in range(-8,8):
		for cz in range(-15,2):
			# Plants grow in patches: every square prefers one of them.
			var taste := deco.randf()
			var middle := CORE.intersects(Rect2(cx*6,cz*6,6,6))
			for i in (138 if middle else 84):
				var v := Vector2(cx*6+deco.randf()*6.,cz*6+deco.randf()*6.)
				if not Wilds.inside(v): continue
				if here.has("huts") and Hamlet.indoors(here.huts,v,.12): continue
				var d := trail_distance(v)
				var gap := minf(clearing(v),glade(v)-1.9)
				var dice := deco.randf()
				if here.lakes:
					var depth := shore(v)
					if depth>-.9:
						_waterside(v,depth,d,gap,dice)
						continue
				if d<1.15 or gap<-1.9:
					# The camp floor stays clean around the fire.
					if gap<-3.2 and dice<.6: continue
					if i%3==0: _small("pebbles",2,v,deco.randf_range(.6,1.25),Flora.STONE)
					elif i%3==1 and dice<.55: _small("litter",3,v,deco.randf_range(.7,1.2))
					continue
				var edge := d<2.2 or gap<.5
				if dice<.1: _small("litter",3,v,deco.randf_range(.8,1.5))
				elif dice<.15: _small("pebbles",2,v,deco.randf_range(.8,1.9),Flora.STONE)
				elif dice<(.2 if edge else .165): _small("bells",2,v,deco.randf_range(.65,1.05))
				elif dice<.24+.05*taste: _small("caps",3,v,deco.randf_range(.6,1.25))
				elif dice<.3+.28*taste: _small("fern",2,v,deco.randf_range(.34,.62 if edge else .95))
				elif dice<.37+.28*taste and not edge: _small("shrub",2,v,deco.randf_range(.6,1.15))
				else: _small("grass",3,v,deco.randf_range(.26,.44 if edge else .68))
	# Rings of grass, caps and ferns hide where trunks meet the soil.
	for p in trunks:
		for i in 5:
			var v := Vector2(p.x,p.z)+Vector2.RIGHT.rotated(deco.randf()*TAU)*deco.randf_range(.5,1.)
			if trail_distance(v)<1.3: continue
			_small(["grass","caps","fern","litter","grass"][i],[3,3,2,3,3][i],v,[.5,1.3,.55,1.2,.4][i]*deco.randf_range(.8,1.2))
	# Old roots across the trail.
	for i in range(1,LINKS.size()):
		for t in [.3,.75]:
			var a: Vector2 = LINKS[i][0]
			var b: Vector2 = LINKS[i][1]
			var v := a.lerp(b,t+deco.randf_range(-.12,.12))
			if clearing(v)<-.5 or glade(v)<0. or shore(v)>-.8: continue
			var across := (b-a).angle()+PI*.5+deco.randf_range(-.35,.35)
			put("creeper",deco.randi()%3,Flora.BARK_KIND,lie(v,across,deco.randf_range(.9,1.35)),_tone(.7,.95),12.,[0.,30.],false)

## Reeds at the brink, lilies on open water, neither on the road.
func _waterside(v: Vector2, depth: float, d: float, gap: float, dice: float) -> void:
	if d<1.7 or gap<.3:
		if d<1.15 or gap<-1.5: return
		if dice<.3: _small("grass",3,v,deco.randf_range(.25,.4))
		return
	var bed := lake(v)
	# The ford opposite the fork stays open, so that the short way can be seen.
	var ford := absf(v.x+.4)<2.6 and v.y>-24.
	if bed<1.5:
		if dice<.13 and not ford: _small("reed",3,v,deco.randf_range(.75,1.2))
		elif dice<.3: _small("fern",2,v,deco.randf_range(.3,.6))
		elif dice<.5 and bed<.4: _small("grass",3,v,deco.randf_range(.35,.7))
	elif dice<.1:
		var at := Transform3D(Basis(Vector3.UP,deco.randf()*TAU)*deco.randf_range(.7,1.25),Vector3(v.x,Maps.WATER+.012,v.y))
		put("lily",absi(hash([floori(v.x/6.),floori(v.y/6.)]))%3,Flora.LEAF,at,_tone(.8,1.15),6.,[0.,23.],false)

func _webs() -> void:
	var made := 0
	for i in trunks.size():
		for j in i:
			var gap := trunks[i].distance_to(trunks[j])
			if made>=44 or gap<1.7 or gap>3.1: continue
			var mid := (trunks[i]+trunks[j])*.5
			var d := trail_distance(Vector2(mid.x,mid.z))
			# Beside the trail, never across it.
			if d<2.1 or d>4.6 or deco.randf()<.35: continue
			var along := (trunks[i]-trunks[j])
			along.y = 0.
			along = along.normalized()
			var r := gap*.5-.28
			mid.y = ground(mid.x,mid.z)+deco.randf_range(1.25,1.9)
			put("web",mini(made%3,2),Flora.LEAF,Transform3D(Basis(along*r,Vector3.UP*r*.85,along.cross(Vector3.UP)*r),mid),Color.WHITE,6.,[0.,16.],false)
			made += 1

func _moonbeams() -> void:
	moonlight.shader = preload("res://world/shaft.gdshader")
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = sheet
	many.instance_count = 74
	# Towards the moon, see _night() in trail.gd.
	var to_moon := Basis.from_euler(Vector3(deg_to_rad(-42),deg_to_rad(156),0)).z
	for i in many.instance_count:
		var k := 2+i%(LINKS.size()-2)
		var v: Vector2 = LINKS[k][0].lerp(LINKS[k][1],deco.randf())+Vector2(deco.randf_range(-4.5,4.5),deco.randf_range(-3.5,3.5))
		var side := to_moon.cross(Vector3.UP).normalized()
		many.set_instance_transform(i,Transform3D(Basis(side*deco.randf_range(.5,1.5),to_moon*deco.randf_range(8.,12.),side.cross(to_moon)),from_point(v)+to_moon*3.9))
	var beams := MultiMeshInstance3D.new()
	beams.name = "Moonbeams"
	_beams = beams
	beams.multimesh = many
	beams.material_override = moonlight
	beams.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beams)
	# Needles and leaves sink around the mage.
	var g := Batch.new()
	g.tri(Vector3(-.045,0,0),Vector3(0,.012,.022),Vector3(.05,0,0),Color("9a6a3c"))
	g.tri(Vector3(-.045,0,0),Vector3(.05,0,0),Vector3(0,.012,-.022),Color("6f4a33"))
	var leaf := g.bake(self,"Leaf",false)
	leaves.mesh = leaf.mesh
	leaves.material_override = Batch.shared
	leaf.queue_free()
	leaves.amount = 42
	leaves.lifetime = 9.
	leaves.preprocess = 7.
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaves.emission_box_extents = Vector3(9,2.,9)
	leaves.direction = Vector3(.5,-1,.2)
	leaves.spread = 25.
	leaves.gravity = Vector3(0,-.02,0)
	leaves.initial_velocity_min = .35
	leaves.initial_velocity_max = .75
	leaves.particle_flag_rotate_y = true
	leaves.angular_velocity_min = -140.
	leaves.angular_velocity_max = 140.
	leaves.angle_max = 360.
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaves.local_coords = false
	add_child(leaves)

## Called every frame with the place the camera looks from.
func follow(at: Vector3, dt: float) -> void:
	leaves.position = at+Vector3.UP*4.2
	watchers.watch(at,dt)
	if mire: mire.stir(at,dt)
	if hamlet: hamlet.stir(at,dt)

## Fewer small plants and no sheets of light for a modest graphics card. Trees,
## stones and everything that matters for the round stay the same.
func set_lush(on: bool) -> void:
	for item in _small_things:
		item.multimesh.visible_instance_count = -1 if on else ceili(item.multimesh.instance_count*.4)
		item.visibility_range_end = 23. if on else 13.
	for item in _near_layer: item.visibility_range_end = (PLANT_DETAIL if item in _small_things else TREE_DETAIL)[0 if on else 1]
	for item in _far_layer: item.visibility_range_begin = (PLANT_DETAIL if item in _small_things else TREE_DETAIL)[0 if on else 1]
	_beams.visible = on
	leaves.visible = on
	for kind in Flora.surfaces: Flora.surfaces[kind].set_shader_parameter("rich",on)

func redden(gloom: float) -> void:
	if mire: mire.redden(gloom)
	moonlight.set_shader_parameter("tint",Color("6bd9e6").lerp(Color("d9604f"),gloom))
