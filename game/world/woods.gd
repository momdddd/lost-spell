extends Node3D
## The path is a loop with a short approach from camp. All coordinates use XZ.
const Batch := preload("res://world/facets.gd")
const SPAWN := Vector3(0,0.05,6.4)
const BELL := Vector3(0,0,-36.5)
const FIRE := Vector3(-1.85,0,1.05)
const GATE := Vector3(3.7,0,-2.1)
const TRACK := [
	Vector2(0,6), Vector2(0,1), Vector2(0,-4), Vector2(-1.4,-8),
	Vector2(0,-12), Vector2(-6,-15), Vector2(-10,-20), Vector2(-12.5,-25),
	Vector2(-9,-30), Vector2(-4,-32), Vector2(0,-34.7), Vector2(5,-33),
	Vector2(11.5,-29), Vector2(13,-23), Vector2(10,-18.5), Vector2(6,-15),
	Vector2(0,-12)
]
const BARK := Color("443542")
const ROCK := Color("465763")
const MINT := Color("8affef")
const BOUNDS := Rect2(-22,-45,44,57)
var rng := RandomNumberGenerator.new()
var terrain := StaticBody3D.new()
var obstacles := StaticBody3D.new()
var trunks: Array[Vector3] = []
var _cylinders := {}
var blockers := StaticBody3D.new()
const CAMERA_LAYER := 4

func camera_surface(mesh: MeshInstance3D) -> void:
	var collider := CollisionShape3D.new()
	var shape := mesh.mesh.create_trimesh_shape() as ConcavePolygonShape3D
	shape.backface_collision = true
	collider.shape = shape
	blockers.add_child(collider)


static func ground(x: float, z: float) -> float:
	var camp := smoothstep(6.8,12.0,Vector2(x,z).length())
	var grove := smoothstep(5.4,11.5,Vector2(x,z+36.5).length())
	var ridge := smoothstep(15,26,absf(x)) + smoothstep(8,17,z) + smoothstep(41,53,-z)
	var hills := 0.46*sin(x*0.4+z*0.13) + 0.33*cos(z*0.48-x*0.17) + 0.36*sin(z*0.18)
	return (hills+0.54)*camp*grove+ridge*3.6

static func pos(x: float,z: float) -> Vector3:
	return Vector3(x,ground(x,z),z)

static func from_point(p: Vector2) -> Vector3:
	return pos(p.x,p.y)

static func trail_distance(p: Vector2) -> float:
	var best := INF
	for i in range(1,TRACK.size()):
		var nearest := Geometry2D.get_closest_point_to_segment(p,TRACK[i-1],TRACK[i])
		best = minf(best,nearest.distance_squared_to(p))
	return sqrt(best)

static func clearing(p: Vector2) -> float:
	return minf(p.length()-6.45, p.distance_to(Vector2(0,-36.5))-5.15)

func rr(lo: float, hi: float) -> float:
	return rng.randf_range(lo,hi)

func angle_dir(a: float) -> Vector3:
	return Vector3(cos(a),0,sin(a))

func _ready() -> void:
	rng.seed = 86725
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
	_verge()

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
	# Exact same triangles for rendering and walking.
	for x in range(-34,34):
		for z in range(-55,23):
			var a := _corner(x,z)
			var b := _corner(x,z+1)
			var c := _corner(x+1,z+1)
			var d := _corner(x+1,z)
			var p := Vector2(x+0.5,z+0.5)
			var edge := minf(trail_distance(p)-1.05,clearing(p)+2.4)
			var dirt := Color("504742").lerp(Color("46444b"),rng.randf())
			var moss := Color("1e3c36").lerp(Color("354745"),rng.randf())
			var col := dirt.lerp(moss,smoothstep(-0.63,0.86,edge+rr(-0.28,0.28)))
			g.tri(a,b,c,col)
			g.tri(a,c,d,col.darkened(rr(0,0.09)))
	var item := g.bake(self,"HollowFloor",false)
	var surface := CollisionShape3D.new()
	surface.shape = item.mesh.create_trimesh_shape()
	terrain.add_child(surface)

func _make_limit() -> void:
	# Tall ridges close off the playable area. Boxes catch gaps between boulders.
	for s in [-1,1]:
		solid_box(Vector3(22.5*s,3,-16.5),Vector3(1,18,60))
	solid_box(Vector3(0,3,-45.5),Vector3(46,18,1))
	solid_box(Vector3(0,3,12.5),Vector3(46,18,1))
	var g := Batch.new()
	for i in 2:
		for j in range(-23,24,2):
			var p := pos(j,-45 if i==0 else 12)
			boulder(g,p,rr(1.6,2.9),rr(2.2,5.2))
		for j in range(-45,13,2):
			var p := pos(-22 if i==0 else 22,j)
			boulder(g,p,rr(1.7,2.45),rr(2.4,4.5))
	camera_surface(g.bake(self,"Ridges"))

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
				if gap < 0 or trail_distance(v)<2.05: continue
				var p := from_point(v)
				var near := BOUNDS.grow(1.5).has_point(v)
				var radius := rr(0.18,0.51)
				if near:
					var conflict := false
					for other in trunks:
						if other.distance_squared_to(p)<2.45:
							conflict = true
							break
					if conflict: continue
					trunks.append(p)
					cylinder(p,radius*1.14,5.0)
				_tree(g,p,radius,near)
			if g.vertices.size()>0:
				var pines := g.bake(self,"Pines")
				if absi(cx)<3 and cz>=-4: camera_surface(pines)
	var g := Batch.new()
	for i in 112:
		var v := Vector2(rr(-20.0,20.0),rr(-43.0,10.0))
		if clearing(v)<0.4 or trail_distance(v)<2.55: continue
		var size := rr(0.5,1.24)
		var height := rr(0.73,1.64)
		var p := from_point(v)
		boulder(g,p,size,height)
		cylinder(p,size*0.84,height+0.15)
	camera_surface(g.bake(self,"Outcrops"))

func _tree(g: Batch, p: Vector3, radius: float, near: bool) -> void:
	var h := rr(8.5,15.2)+radius*5.3
	# Leave a gap in the distant canopy for moonrise above the main trail.
	if p.z < -5 and absf(p.x-(6.4-p.z)*0.088)<3.4+0.08*(6.4-p.z):
		h = clampf(0.28*(6.4-p.z)-p.y,5.6,12.0)
	var dir := angle_dir(rr(0,TAU))
	var tip := p + Vector3.UP*h + dir*rr(0.6,2.5)
	var trunk := BARK.darkened(rr(0.04,0.39))
	var knee := p + Vector3.UP*3.0 + dir*0.08
	var dead := rng.randf()<0.28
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
	if dead: return
	var shade := Color("143534").lerp(Color("304846"),rr(0,0.68))
	var tiers := 5 if near else 4
	var broad := rr(1.68,2.65)
	var low := rr(3.0,5.0) if near else rr(1.5,3.5)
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

func _verge() -> void:
	for cx in range(-2,2):
		for cz in range(-4,1):
			var g := Batch.new()
			for i in 495:
				var v := Vector2(cx*12+rr(0,12),cz*12+rr(0,12))
				if not BOUNDS.has_point(v): continue
				var p := from_point(v)
				var d := trail_distance(v)
				var gap := clearing(v)
				if d<1.18 or gap < -2.0:
					if i%3==0:
						var r := rr(0.035,0.21)
						g.gem(p,Vector3(r,rr(0.025,0.065),r*0.72),ROCK.lerp(Color("a29174"),rng.randf()),5)
					continue
				if i%10==0:
					boulder(g,p,rr(0.09,0.32),rr(0.07,0.24))
					continue
				if i%6==0 and (d<2.17 or gap<0.4):
					flowers(g,p,rr(0.58,1.1))
				else:
					var fern := i%8==0
					var scale := rr(0.14,0.38)*(1.61 if fern else 1.0)
					var tint := Color("29564a").lerp(Color("638054"),rng.randf())
					g.wind = 0.019
					for j in (9 if fern else 5):
						var axis := angle_dir(j*2.41+i)
						var right := axis.cross(Vector3.UP)
						var leaf := p+axis*rr(0.025,0.18)-Vector3.UP*0.045
						var tip := leaf+(Vector3.UP*rr(0.65,1.42)+axis*rr(0.28,1.17))*scale
						if fern:
							var elbow := leaf.lerp(tip,0.58)+Vector3.UP*scale*0.25
							var w := scale*right*0.118
							g.tri(leaf,elbow+w,elbow-w,tint)
							g.tri(elbow-w,elbow+w,tip,tint.lightened(0.07))
						else:
							g.tri(leaf-right*0.032,leaf+right*0.032,tip,tint)
					g.wind = 0
			g.bake(self,"Verge",false)

func flowers(g: Batch, p: Vector3, size: float) -> void:
	for j in 3:
		var center := p+Vector3.UP*(0.12+j*0.059)*size+angle_dir(j*2.4)*0.119
		g.beam(center-Vector3.UP*0.31,center,0.009,0.008,Color("40847c"),3,false)
		g.glow = 1.45
		for k in 5:
			var dir := angle_dir(k*1.257+j)
			var side := dir.cross(Vector3.UP)*0.047*size
			var point := center+(dir*0.122+Vector3.UP*0.069)*size
			var ridge := center.lerp(point,0.47)
			g.quad(center,ridge+side,point,ridge-side,Color("93fce8"))
		g.glow = 0
