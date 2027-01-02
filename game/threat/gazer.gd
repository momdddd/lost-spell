extends "res://threat/shade.gd"
## Глазач. Deaf, and all eye: a lidless moon on a long neck that throws a beam
## over the forest. Whoever carries a light in that beam is seen. The rules are
## in hunt.gd, this is the body: same limbs as the listener, taller, thinner,
## never on all fours, with a big round eye that blinks.
const GLARE := preload("res://threat/glare.gdshader")
const R := .46
## Half width of the beam in radians, the same number decides who is seen.
const WIDE := .4
const LONG := 15.
var eye := Node3D.new()
var iris := Node3D.new()
var lids: Array[Node3D] = []
var beam := Node3D.new()
var ray := SpotLight3D.new()
var cone := MeshInstance3D.new()
var fog := ShaderMaterial.new()
var blink := 0.
var next_blink := 2.
var stare := 0.

func _init() -> void:
	size = 1.34

func _ready() -> void:
	super()
	mask.position = Vector3(0,.62,.3)
	# A longer neck between the same shoulders and the new head.
	var g := Flesh.new()
	g.tube([Vector3(0,.2,.1),Vector3(0,.38,.2),Vector3(0,.58,.24),Vector3(0,.74,.28)],[Vector2(.1,.1),Vector2(.075,.08),Vector2(.07,.07),Vector2(.13,.12)],BARK,9,COAL)
	for i in 4: g.claw(Vector3(0,.26+.11*i,.06+.04*i),Vector3(0,.36+.11*i,-.1+.04*i),Vector3(0,.01,-.03),.035,BONE.darkened(.25))
	g.grow(neck,"LongNeck",skin)
	core.hide()
	add_child(beam)
	beam.add_child(ray)
	ray.rotation.y = PI
	ray.spot_range = LONG+2.
	ray.spot_angle = rad_to_deg(WIDE)
	ray.spot_attenuation = .55
	ray.spot_angle_attenuation = .7
	ray.light_color = Color("fff0b0")
	ray.light_energy = 7.
	ray.shadow_enabled = true
	ray.shadow_bias = .08
	var shape := CylinderMesh.new()
	shape.top_radius = tan(WIDE)*LONG
	shape.bottom_radius = .1
	shape.height = LONG
	shape.radial_segments = 28
	shape.rings = 1
	shape.cap_top = false
	shape.cap_bottom = false
	fog.shader = GLARE
	cone.mesh = shape
	cone.material_override = fog
	cone.rotation.x = PI*.5
	cone.position.z = LONG*.5
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.add_child(cone)

## A piece of a ball around the middle, from the pole +Y down to `low`.
func _dome(g: Flesh, radius: float, low: float, tint: Color, second: Color) -> void:
	var rows := 5
	for i in rows:
		for k in 14:
			var p := []
			for c in [[i,k],[i,k+1],[i+1,k+1],[i+1,k]]:
				var up: float = low*c[0]/rows
				var a: float = TAU*c[1]/14.
				p.append(Vector3(sin(up)*cos(a),cos(up),sin(up)*sin(a))*radius)
			g.quad(p[3],p[2],p[1],p[0],g.shade_of(tint if (i+k)%3 else second))

func _build_mask() -> void:
	mask.add_child(eye)
	eye.position = Vector3(0,.2,.1)
	var g := Flesh.new()
	g.mottle = .04
	g.glow = .55
	_dome(g,R,PI,Color("e9dfae"),Color("d8c890"))
	g.glow = .2
	# Veins creep in from the edge.
	for i in 9:
		var a := i*TAU/9.+.2
		var side := Vector3(cos(a),sin(a),0)
		g.beam((side*.96+Vector3.BACK*.3).normalized()*R*1.005,(side*.62+Vector3(.1*sin(i*3.),.1*cos(i*5.),.78)).normalized()*R*1.01,.014,.002,Color("a83b32"),4)
	g.grow(eye,"Ball",skin)
	eye.add_child(iris)
	g = Flesh.new()
	g.mottle = .1
	for i in 20:
		var a := i*TAU/20.
		var b := (i+1)*TAU/20.
		var p := func(at: float, wide: float) -> Vector3: return Vector3(cos(at)*sin(wide),sin(at)*sin(wide),cos(wide))*R*1.02
		g.glow = 1.5
		g.quad(p.call(a,.2),p.call(a,.52),p.call(b,.52),p.call(b,.2),Color("ff9d2e") if i%2 else Color("ffc24f"))
		g.glow = 0.
		g.quad(p.call(a,.52),p.call(a,.58),p.call(b,.58),p.call(b,.52),Color("3a1d16"))
		g.tri(Vector3(0,0,R*1.03),p.call(a,.2),p.call(b,.2),Color("050308"))
	g.glow = 2.2
	g.gem(Vector3(-.09,.12,R*.99),Vector3(.03,.04,.012),Color("fffbe6"),6)
	g.grow(iris,"Iris",skin,false)
	# Two lids of bark with lashes, they turn around the ball.
	for top in [1.,-1.]:
		var lid := Node3D.new()
		eye.add_child(lid)
		g = Flesh.new()
		g.rng.seed = 31
		_dome(g,R*1.09,PI*.5,BARK,WOOD)
		for i in 8:
			var a := PI*(.12+.76*i/7.)
			var root := Vector3(cos(a),.02,sin(a))*R*1.07
			g.claw(root,root*1.42+Vector3(0,.16+.05*sin(i*2.),.04),Vector3(0,-.03,.03),.026,BONE.darkened(.3))
		for i in 6: g.gem(Vector3(.3*sin(i*2.1)*R,R*(.98+.05*(i%2)),-.25*R+.12*i*R),Vector3(.08,.05,.08),g.shade_of(MOSS),6)
		g.grow(lid,"Lid",skin)
		lid.rotation.z = 0. if top>0. else PI
		lids.append(lid)
	# A crest behind the eye, and a small surprised mouth hangs below it.
	g = Flesh.new()
	g.rng.seed = 9
	g.beam(Vector3(0,-.28,.02),Vector3(0,.05,-.16),.17,.24,BARK,9)
	for i in 9:
		var a := PI*(.06+.11*i)
		var root := Vector3(cos(a)*.36,.2+sin(a)*.36,-.16)
		g.claw(root,root+Vector3(cos(a)*.3,sin(a)*(.34+.1*(i%2)),-.16),Vector3(0,.02,-.05),.055,BARK)
	for side in [-1.,1.]: g.tube([Vector3(side*.1,-.2,.1),Vector3(side*.3,-.12,.05),Vector3(side*.46,.06,-.06)],[Vector2(.05,.05),Vector2(.06,.05),Vector2(.02,.02)],WOOD,7)
	g.grow(mask,"Socket",skin)
	for side in [-1.,1.]:
		var stub := Node3D.new()
		mask.add_child(stub)
		stub.position = Vector3(side*.3,-.05,-.1)
		ears.append(stub)

func _build_jaw() -> void:
	super()
	jaw.position = Vector3(0,-.36,.16)
	jaw.scale = Vector3.ONE*.95
	flame.omni_range = 2.6

func sway(dt: float, alert: bool, searching: bool) -> void:
	super(dt,alert,searching)
	# It runs upright, arms thrown forward, and never drops to the ground.
	prowl = 0.
	next_blink -= dt
	if next_blink<=0.:
		blink = 1.
		next_blink = randf_range(1.6,4.8) if not alert else randf_range(3.,6.)
	blink = move_toward(blink,0.,dt*5.)

func _limbs(burst: float) -> void:
	super(maxf(burst,.42*tension))

func _head(dt: float, alert: bool, searching: bool, burst: float) -> void:
	super(dt,alert,searching,burst)
	stare = lerpf(stare,1. if alert else 0.,1.-exp(-dt*6.))
	# The neck carries the head, the eye always looks where the beam goes.
	var lean := torso.rotation.x+chest.rotation.x
	neck.rotation = Vector3(-lean*.7+.06*sin(time*1.3),gaze*.5,.1*sin(time*.9))
	mask.rotation = Vector3(-lean*.3+.1,gaze*.45,.12*sin(time*.7)*(1.-stare))
	var shut := sin(minf(blink,1.)*PI)
	var open := lerpf(lerpf(.62,1.05,stare),.95 if searching else .62,float(searching)*(1.-stare))-.28*float(leaving)
	# Lids meet in the middle of the eye.
	lids[0].rotation.x = lerpf(-open,.06,shut)
	lids[1].rotation.x = lerpf(open,-.06,shut)
	iris.rotation = Vector3(.16+.05*sin(time*2.3),.1*sin(time*3.1)*(1.-stare),0)
	iris.scale = Vector3.ONE*lerpf(1.,1.12,stare)
	flame.light_color = Color("ffe0a0")
	flame.light_energy = .8
	scowl.hide()
	var back := global_transform.affine_inverse()
	beam.position = back*(eye.global_position)
	var down := atan2(eye.global_position.y-global_position.y-.5,lerpf(9.5,7.,stare))
	beam.rotation = Vector3(down,gaze,0)
	beam.scale = Vector3.ONE/scale.x
	var power := (1.-shut)*(0. if leaving or lunge>.2 or flop>.2 else 1.)
	ray.light_energy = 7.*power*lerpf(1.,1.5,stare)
	ray.light_color = Color("fff0b0").lerp(Color("ff8a4a"),stare)
	ray.visible = power>.02
	cone.visible = ray.visible
	fog.set_shader_parameter("tint",ray.light_color)
	fog.set_shader_parameter("power",power*lerpf(1.,1.5,stare))
