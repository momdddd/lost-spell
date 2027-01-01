extends RigidBody3D
## Only a free ingredient takes part in dynamics. The holder uses a local
## presentation mesh so sphere collisions can never push their camera.
const Batch := preload("res://world/facets.gd")
const NAMES := ["Лунный гриб","Сердце льда","Жар-цвет"]
const HUES := [Color("96f9db"),Color("ae99ff"),Color("ff995a")]
const ITEM_LAYER := 8
enum State { FREE, HELD, IN_POT }
var kind: int
var state := State.FREE
var home: Vector3
var holder: Node3D
var tossed := false
## Carried by the thief. Nobody can take it until the thief lets go.
var stolen := false
var loud := false
var age := 0.
var clock := 0.
var marker: MeshInstance3D
var art: MeshInstance3D
var glow := OmniLight3D.new()
var title: String:
	get: return NAMES[kind]

func create(index: int, start: Vector3) -> void:
	kind = index
	name = ["Mooncap","Iceheart","Emberbloom"][kind]
	home = start
	continuous_cd = true
	angular_damp = 2.45
	mass = [.27,.68,.19][kind]
	var hull := SphereShape3D.new()
	hull.radius = .195
	var col := CollisionShape3D.new()
	col.shape = hull
	add_child(col)
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = [.34,.19,.25][kind]
	physics_material_override.friction = .93
	var g := Batch.new()
	match index:
		0: mushroom(g)
		1: crystal(g)
		2: flower(g)
	art = g.bake(self,"Relic")
	glow.light_color = HUES[kind]
	glow.omni_range = 1.85
	glow.position.y = .28
	glow.light_energy = .65
	add_child(glow)
	g = Batch.new()
	g.glow = 2.4
	for j in 4:
		var p := Vector3(.08*sin(j*PI*.5),.113*cos(j*PI*.5),0)
		var q := Vector3(.08*sin((j+1)*PI*.5),.113*cos((j+1)*PI*.5),0)
		g.beam(p,q,.005,.005,HUES[kind],4)
	g.gem(Vector3.ZERO,Vector3(.019,.045,.019),Color("ffebc1"),5)
	marker = g.bake(self,"Beacon",false)
	respawn()

func mushroom(g: Batch) -> void:
	var base := Color("fbdcb2")
	var hat := Color("247a77")
	g.glow = .18
	g.beam(Vector3(0,-.19,0),Vector3(-.03,-.09,0),.075,.058,base,9)
	g.beam(Vector3(-.03,-.09,0),Vector3(0,.038,0),.058,.049,base,9)
	g.beam(Vector3(0,-.045,0),Vector3(0,-.012,0),.096,.048,Color("dfa76d"),8)
	g.glow = 1.3
	g.beam(Vector3.ZERO,Vector3.UP*.034,.064,.207,HUES[0],13)
	g.glow = .52
	g.beam(Vector3.UP*.034,Vector3.UP*.065,.213,.202,hat,13)
	g.beam(Vector3.UP*.065,Vector3.UP*.154,.202,.133,Color("299e8d"),13)
	g.beam(Vector3.UP*.154,Vector3.UP*.185,.133,.045,Color("59ceb4"),13)
	g.glow = 1.35
	for i in 12:
		var angle := float(i)*TAU/12
		var radius := .131+.038*sin(i*1.93)
		var at := Vector3(radius*sin(angle),.148-(radius-.132)*.9,radius*cos(angle))
		g.gem(at,Vector3.ONE*(.021+.007*cos(i*2.8)),Color("e5ffbf"),6)

func crystal(g: Batch) -> void:
	for i in 3:
		var stem := Vector3(0,-.161,0)
		var joint := Vector3(0,.08,0) if i==0 else Vector3(.116*(2*i-3),-.022,.015)
		var end := joint+(joint-stem).normalized()*(.162 if i==0 else .106)
		var size := .116 if i==0 else .064
		g.glow = .52
		g.beam(stem,joint,.033,size,Color("8053d0"),5)
		g.glow = 1.1
		g.beam(joint,end,size,0.,HUES[1],5)
		g.glow = 1.8
		g.gem(joint+Vector3.BACK*size*.88,Vector3(.016,.05,.016),Color("dafbff"),4)
	g.glow = .1
	g.beam(Vector3.DOWN*.19,Vector3.DOWN*.135,.043,.098,Color("604572"),7)
	g.beam(Vector3.DOWN*.135,Vector3.DOWN*.114,.1,.106,Color("ffc574"),7)

func flower(g: Batch) -> void:
	g.glow = .14
	g.beam(Vector3.DOWN*.195,Vector3.UP*.064,.02,.011,Color("498156"),6)
	for i in 5:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/5.)
		g.beam(Vector3.DOWN*.117,dir*.117+Vector3.DOWN*.04,.041,0,Color("609543"),5)
	for i in 9:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/9.)
		var joint := dir*.131+Vector3.UP*(.061+.034*cos(i*4.))
		g.glow = .61
		g.beam(Vector3.UP*.027,joint,.026,.07,Color("eb473a"),5)
		g.glow = .89
		g.beam(joint,dir*.193+Vector3.UP*(.164+.041*cos(i*4)),.07,0.,HUES[2],5)
	g.glow = 2.
	g.gem(Vector3.UP*.097,Vector3(.086,.092,.086),Color("ffce58"),8)

func respawn() -> void:
	holder = null
	stolen = false
	tossed = false
	loud = false
	age = 0.
	state = State.FREE
	collision_layer = ITEM_LAYER
	collision_mask = 1 | ITEM_LAYER
	freeze = true
	transform = Transform3D(Basis.IDENTITY,home)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	show()

func claim(by: Node3D) -> bool:
	if state!=State.FREE: return false
	holder = by
	state = State.HELD
	freeze = true
	collision_layer = 0
	collision_mask = 0
	tossed = false
	loud = false
	hide()
	return true

func release_at(at: Vector3, v: Vector3) -> void:
	holder = null
	stolen = false
	state = State.FREE
	age = 0.
	tossed = true
	collision_layer = ITEM_LAYER
	collision_mask = 1 | ITEM_LAYER
	transform = Transform3D(Basis.IDENTITY,at)
	freeze = false
	sleeping = false
	linear_velocity = v
	angular_velocity = Vector3(-3.15,2.5,.47)
	show()

func _process(dt: float) -> void:
	if state!=State.FREE: return
	clock += dt
	# Keep beacons upright even after a bad landing.
	marker.global_transform = Transform3D(Basis(Vector3.UP,clock*1.35),global_position+Vector3.UP*(.52+.048*sin(clock*3.)))
	glow.global_position = global_position+Vector3.UP*.27
	if not tossed:
		art.position.y = .048+.025*sin(clock*2.3)
		art.rotation.y = clock*.5
	else:
		art.transform = Transform3D.IDENTITY
