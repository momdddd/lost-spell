extends RigidBody3D
## Only a free ingredient takes part in dynamics. The holder uses a local
## presentation mesh so sphere collisions can never push their camera.
const Batch := preload("res://world/facets.gd")
const NAMES := ["Лунный гриб","Сердце льда","Жар-цвет","Мандрагора-ворчун","Паучий шёлк","Зуб великана","Громовой жёлудь","Перо Ночницы","Глаз-ягода"]
const HUES := [Color("96f9db"),Color("ae99ff"),Color("ff995a"),Color("c8e07a"),Color("dfe2ff"),Color("f1e3b4"),Color("ffe45c"),Color("8fa4ff"),Color("ff7f9d")]
const ITEM_LAYER := 8
enum State { FREE, HELD, IN_POT, ABSENT }
## The number of the slot, the same all night. What lies in it is the sort.
var kind: int
var sort := -1
static var _looks := {}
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
	get: return NAMES[sort]

func create(index: int, start: Vector3) -> void:
	kind = index
	name = "Part%d" % kind
	home = start
	continuous_cd = true
	angular_damp = 2.45
	var hull := SphereShape3D.new()
	hull.radius = .195
	var col := CollisionShape3D.new()
	col.shape = hull
	add_child(col)
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = .93
	art = MeshInstance3D.new()
	art.name = "Relic"
	art.material_override = Batch.still_surface()
	add_child(art)
	glow.omni_range = 1.85
	glow.position.y = .28
	glow.light_energy = .65
	add_child(glow)
	marker = MeshInstance3D.new()
	marker.name = "Beacon"
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.material_override = Batch.still_surface()
	add_child(marker)
	become(index)
	respawn()

## Another sort of thing for the same slot.
func become(what: int) -> void:
	if sort==what: return
	sort = what
	mass = [.27,.68,.19,.45,.16,.6,.34,.12,.24][sort]
	physics_material_override.bounce = [.34,.19,.25,.1,.3,.2,.42,.05,.5][sort]
	glow.light_color = HUES[sort]
	art.mesh = look(sort)[0]
	marker.mesh = look(sort)[1]

## The mesh of a sort and its beacon, baked once. The book shows them as well.
static func look(what: int) -> Array:
	if _looks.has(what): return _looks[what]
	var made = load("res://items/ingredient.gd").new()
	var g := Batch.new()
	made.call(["mushroom","crystal","flower","mandrake","silk","tooth","acorn","feather","berry"][what],g)
	var thing := g.bake(made,"Relic")
	_looks[what] = [thing.mesh,made._beacon(what)]
	made.free()
	return _looks[what]

func _beacon(what: int) -> Mesh:
	var g := Batch.new()
	g.glow = 2.4
	for j in 4:
		var p := Vector3(.08*sin(j*PI*.5),.113*cos(j*PI*.5),0)
		var q := Vector3(.08*sin((j+1)*PI*.5),.113*cos((j+1)*PI*.5),0)
		g.beam(p,q,.005,.005,HUES[what],4)
	g.gem(Vector3.ZERO,Vector3(.019,.045,.019),Color("ffebc1"),5)
	return g.bake(self,"Beacon",false).mesh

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

## A root that was asleep and would like to speak to somebody in charge.
func mandrake(g: Batch) -> void:
	var skin := Color("b98b56")
	g.glow = .22
	g.gem(Vector3(0,-.05,0),Vector3(.125,.15,.115),skin,9)
	g.gem(Vector3(0,.075,0),Vector3(.1,.095,.095),skin.lightened(.08),9)
	for s in [-1.,1.]:
		g.beam(Vector3(s*.08,-.02,0),Vector3(s*.19,-.1,.03),.036,.016,skin,6)
		g.beam(Vector3(s*.19,-.1,.03),Vector3(s*.2,-.16,.06),.018,.004,skin,5)
		g.beam(Vector3(s*.055,-.13,0),Vector3(s*.085,-.2,.03),.05,.02,skin.darkened(.1),6)
		g.glow = 0.
		g.gem(Vector3(s*.04,.095,.085),Vector3(.019,.016,.012),Color("2a1a14"),6)
		g.beam(Vector3(s*.065,.135,.085),Vector3(s*.018,.112,.095),.009,.009,Color("5a3a24"),4)
		g.glow = .22
	g.beam(Vector3(-.04,.035,.092),Vector3(.04,.03,.092),.011,.014,Color("3a211a"),5)
	g.glow = .9
	for i in 7:
		var d := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/7.)
		g.beam(Vector3.UP*.15,d*.09+Vector3.UP*.25,.018,.03,Color("7fae4a"),5)
		g.beam(d*.09+Vector3.UP*.25,d*.17+Vector3.UP*(.24+.04*(i%2)),.03,0.,Color("c8e07a"),5)

## A ball of thread that never ends.
func silk(g: Batch) -> void:
	g.glow = .5
	g.gem(Vector3.ZERO,Vector3(.135,.13,.135),Color("aeb3d6"),10)
	g.glow = .95
	for k in 7:
		var turn := Basis(Vector3(sin(k*2.1),cos(k*1.3),sin(k*3.7)).normalized(),k*.9)
		var last := turn*Vector3(.145,0,0)
		for i in range(1,15):
			var a := TAU*i/14.
			var next := turn*Vector3(cos(a)*.145,.012*sin(a*3.),sin(a)*.145)
			g.beam(last,next,.009,.009,Color("eef0ff"),4)
			last = next
	g.beam(Vector3(.14,-.03,0),Vector3(.23,-.15,.07),.008,.006,Color("eef0ff"),4)
	g.beam(Vector3(.23,-.15,.07),Vector3(.12,-.185,.17),.006,.004,Color("eef0ff"),4)

## Bigger than a shoe, with a hole big enough for a mouse.
func tooth(g: Batch) -> void:
	var bone := Color("efe3c0")
	g.glow = .42
	g.gem(Vector3(0,.07,0),Vector3(.155,.115,.13),bone,8)
	for i in 4:
		var d := Vector3(1 if i%2 else -1,0,1 if i>1 else -1)
		g.gem(Vector3(d.x*.075,.14,d.z*.058),Vector3(.07,.05,.06),bone.lightened(.1),7)
		g.beam(Vector3(d.x*.075,.03,d.z*.05),Vector3(d.x*(.1+.02*i),-.185,d.z*.055),.068,.014,bone.darkened(.08),7)
	g.glow = 0.
	g.gem(Vector3(.05,.09,.118),Vector3(.035,.032,.02),Color("3a2a26"),7)
	g.glow = 1.3
	g.hoop(Vector3(0,-.03,0),.155,.02,Color("ffd27a"),0.,TAU,18,false)

## It fell during a storm and kept some of it.
func acorn(g: Batch) -> void:
	g.glow = .2
	g.beam(Vector3.DOWN*.19,Vector3.DOWN*.1,0.,.09,Color("8a5a2c"),10)
	g.beam(Vector3.DOWN*.1,Vector3.UP*.03,.09,.135,Color("a86f34"),10)
	g.beam(Vector3.UP*.03,Vector3.UP*.1,.165,.15,Color("5b4030"),11)
	g.beam(Vector3.UP*.1,Vector3.UP*.165,.15,.05,Color("6b4b36"),11)
	g.beam(Vector3.UP*.16,Vector3(.03,.24,0),.022,.016,Color("4a3326"),6)
	g.glow = 2.1
	for k in 4:
		var d := Vector3.BACK.rotated(Vector3.UP,k*TAU/4.+.3)
		var side := d.cross(Vector3.UP)
		var last := d*.145+Vector3.UP*.025
		for i in 3:
			var next := d*(.13-.025*i)+side*(.035 if i%2 else -.035)+Vector3.DOWN*(.03+.05*i)
			g.beam(last,next,.011,.009,HUES[6],4)
			last = next

func feather(g: Batch) -> void:
	var last := Vector3(-.06,-.19,0)
	for i in range(1,10):
		var t := i/9.
		var next := Vector3(-.06+.17*t*t,-.19+.43*t,.03*sin(t*3.))
		g.glow = 1.2
		g.beam(last,next,.013*(1.15-t),.012*(1.05-t),Color("dfe6ff"),5)
		if i>2:
			var w := .125*sin(PI*clampf((t-.18)/.86,0.,1.))+.012
			for s in [-1.,1.]:
				g.glow = .75 if i%3 else 1.6
				var tip := next+Vector3(s*w,.055-.02*s,.022*s)
				g.tri(last,next,tip,HUES[7].darkened(.25*(i%2)))
				g.tri(next,last,tip,HUES[7].darkened(.1+.25*(i%2)))
		last = next

## Three berries on a stem. They have been following you.
func berry(g: Batch) -> void:
	g.glow = .15
	for i in 3:
		var d := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/3.+.5)
		var at := d*.1+Vector3.DOWN*(.08-.06*(i%2))
		g.glow = .15
		g.beam(Vector3.UP*.2,at+Vector3.UP*.07,.014,.01,Color("5c8a4a"),5)
		g.glow = .6
		g.gem(at,Vector3.ONE*.09,Color("f6e6df"),11)
		g.glow = 1.2
		g.gem(at+d*.062,Vector3.ONE*.045,HUES[8],9)
		g.glow = 0.
		g.gem(at+d*.092,Vector3.ONE*.022,Color("1d1016"),7)
	g.glow = .5
	for s in [-1.,1.]: g.gem(Vector3(s*.07,.2,0),Vector3(.075,.014,.04),Color("7fb45a"),6)

## Nothing lies here tonight.
func vanish() -> void:
	respawn()
	state = State.ABSENT
	collision_layer = 0
	collision_mask = 0
	hide()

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
