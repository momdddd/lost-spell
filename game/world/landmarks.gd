extends Node3D
## The camp, the ruined gate and a bell. Interactions live in the walk controller.
const Batch := preload("res://world/facets.gd")
const Woods := preload("res://world/woods.gd")
const Flora := preload("res://world/flora.gd")
const TIMBER := Color("825637")
const WOOD := Color("503032")
const GOLD := Color("f5b55f")
const IRON := Color("3f3440")
const BRASS := Color("ca8940")
const CLOTH := Color("b3503d")
const BLUE := Color("82ffed")
var woods: Woods
var flame_light: OmniLight3D
var fire: MeshInstance3D
var sparks: Array[MeshInstance3D] = []
var chime: MeshInstance3D
var sign_light: OmniLight3D
var rune: MeshInstance3D
var arc: MeshInstance3D
var awakened := false
var portal_open := false
var veil: MeshInstance3D
## Lamps with a shadow. Low quality does without it.
var casters: Array[OmniLight3D] = []
var gate_lights: Array[OmniLight3D] = []
var swing := 0.0
var clock := 0.0
var lamps: Array[Vector3] = []
## The same lamps along the trail: light and glass of each.
var lanterns: Array[OmniLight3D] = []
var panes: Array[MeshInstance3D] = []
var soot := StandardMaterial3D.new()
const LANTERN := 1.22

func build(land: Woods) -> void:
	woods = land
	soot.albedo_color = Color("2b2622")
	_campfire()
	_tent()
	_portal()
	_belfry()
	_trail()
	# Worn surfaces for everything built by hand, stone for the gate.
	for child in find_children("*","MeshInstance3D",true,false):
		if child.name in [&"Kettle",&"Canvas",&"Supplies",&"Belfry",&"Bell",&"Lanterns"]: child.material_override = Flora.surface_of(Flora.CRAFT)
		elif child.name==&"Threshold": child.material_override = Flora.surface_of(Flora.STONE)
	preload("res://world/camp.gd").dress(self)
	Flora.calm(self)
	set_awake(false)
	set_portal(false)

func lamp(at: Vector3, color: Color, energy: float, radius: float, shadows := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = radius
	l.position = at
	l.shadow_enabled = shadows
	l.shadow_bias = 0.05
	# The land is wide: a lamp nobody can see is not drawn.
	l.distance_fade_enabled = true
	l.distance_fade_begin = 34.
	l.distance_fade_length = 8.
	add_child(l)
	if shadows: casters.append(l)
	return l

func _campfire() -> void:
	var p := Woods.FIRE
	woods.cylinder(p,0.89,1.7)
	var g := Batch.new()
	for i in 13:
		var axis := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/13)
		woods.boulder(g,p+axis*0.68,0.205,0.24+0.055*sin(i*4))
	for i in 5:
		var axis := Vector3.RIGHT.rotated(Vector3.UP,i*2.51)
		var top := p+Vector3.UP*0.36
		g.beam(p+Vector3.UP*0.086+axis*0.59,top,0.104,0.084,WOOD,7)
		g.beam(p+Vector3.UP*0.085+axis*0.6,top,0.078,0.015,GOLD,7)
	for s in [-1,1]:
		var foot := p+Vector3(0.88*s,0,0)
		var hinge := p+Vector3(0.63*s,1.62,0)
		for j in [-1,1]:
			var leg := foot+Vector3(0,0,j*0.38)
			g.beam(leg,leg.lerp(hinge,1.11),0.058,0.038,TIMBER,6)
		g.beam(hinge+Vector3.DOWN*0.08,hinge,0.078,0.078,BRASS,7)
	g.beam(p+Vector3(-0.87,1.64,0),p+Vector3(0.94,1.64,0),0.058,0.046,TIMBER)
	g.beam(p+Vector3.UP*1.6,p+Vector3.UP*1.33,0.017,0.017,IRON)
	g.hoop(p+Vector3.UP*1.02,0.334,0.023,IRON,0,PI)
	for i in 3:
		var radii := [0.17,0.32,0.34,0.292]
		g.beam(p+Vector3.UP*(0.749+0.107*i),p+Vector3.UP*(0.856+0.107*i),radii[i],radii[i+1],IRON,12)
	g.beam(p+Vector3.UP*1.065,p+Vector3.UP*1.11,0.34,0.34,BRASS,12)
	g.glow = 0.8
	g.beam(p+Vector3.UP*1.11,p+Vector3.UP*1.116,0.292,0.292,Color("ffa14b"),12)
	g.bake(self,"Kettle")
	g = Batch.new()
	for i in 12:
		var a := i*2.4
		var h := 0.42+0.19*sin(i*3.66)
		var base := Vector3(0.31*cos(a),0.18,0.31*sin(a))
		g.glow = 2.1
		g.beam(base,base*0.52+Vector3(0.085,h,0),0.14,0.0,Color("ff7126") if i%3 else Color("ffbc46"),5)
	g.glow = 2.7
	g.beam(Vector3.UP*0.22,Vector3.UP*0.75,0.32,0,Color("ffcb5b"),7)
	fire = g.bake(self,"Burning",false)
	fire.position = p
	for i in 31:
		g = Batch.new()
		g.glow = 4
		g.gem(Vector3.ZERO,Vector3(0.009,0.024,0.009),Color("ff9a33"),4)
		sparks.append(g.bake(self,"Spark",false))
	flame_light = lamp(p+Vector3(0,0.68,0.21),Color("ff852f"),9.2,7.2)
	lamp(p+Vector3(-0.8,1.6,-0.75),Color("ff9943"),1.56,4.7,true)

func _tent() -> void:
	var site := Node3D.new()
	add_child(site)
	site.position = Vector3(-4.15,0,-1.77)
	site.rotation.y = 0.74
	woods.solid_box(site.position+Vector3.UP,Vector3(3.08,2.6,3.08),site.rotation.y)
	var g := Batch.new()
	var apex := Vector3(0,2.41,1.5)
	for side in [-1,1]:
		var foot := Vector3(1.68*side,0,1.5)
		var seam := foot.lerp(apex,0.55)-Vector3.UP*0.18
		var back := Vector3.FORWARD*3.06
		var canvas := Color("c18455")
		g.quad(foot,foot+back,seam+back,seam,canvas.darkened(0.14))
		g.quad(seam,seam+back,apex+back,apex,canvas)
		g.tri(foot+back,apex+back,Vector3(0,0,-1.56),canvas.darkened(0.37))
		g.tri(foot,apex,foot*0.43,Color("c69c66"))
		g.tri(foot*0.43,apex,Vector3(0,0,1.42),Color("342534"))
		for j in 2:
			var a := foot + back*j
			var top := apex + back*j
			var end := top.lerp(a,-0.13)
			g.beam(a,end,0.065,0.045,TIMBER)
			g.beam(top.lerp(a,-0.063),top.lerp(a,-0.093),0.055,0.054,BRASS)
			var peg := a+Vector3(side*0.55,0.18,0.32-j*0.71)
			g.beam(peg-Vector3.UP*0.22,peg+Vector3.UP*0.16,0.046,0.036,WOOD)
			g.beam(peg,seam+back*j,0.012,0.012,BRASS,4)
		for i in 4:
			var a := seam.lerp(apex,0.19+i*0.19)
			g.beam(a,a+Vector3.BACK*0.11,0.018,0.018,GOLD,4)
	g.beam(apex-Vector3.BACK*3.37,apex+Vector3.BACK*0.29,0.063,0.04,WOOD)
	g.beam(apex,apex-Vector3.UP*0.38,0.01,0.01,BRASS)
	_lantern(g,apex-Vector3.UP*0.59,0.79)
	g.bake(site,"Canvas")
	lamp(site.to_global(apex-Vector3.UP*0.64+Vector3.BACK*0.36),Color("ffae49"),0.8,3.5)
	g = Batch.new()
	for i in 2:
		var p := Vector3(-4.33,0.33,1.1)+Vector3(i*0.31,i*0.59,-i*0.02)
		var size := 0.68-0.12*i
		g.box(p,Vector3.ONE*size,TIMBER)
		for s in [-1,1]:
			g.box(p+Vector3(0,size*0.42*s,0),Vector3(size+0.04,0.07,size+0.055),WOOD)
			g.box(p+Vector3(size*0.4*s,0,0),Vector3(0.06,size,size+0.05),WOOD)
		g.box(p+Vector3.BACK*(size*0.52),Vector3(0.08,size,0.05),BRASS,Basis(Vector3.BACK,0.79))
	woods.solid_box(Vector3(-4.2,0.57,1.1),Vector3(1.01,1.14,0.68))
	g.bake(self,"Supplies")

func _lantern(g: Batch,p: Vector3, size: float, glass := g) -> void:
	var up := Vector3.UP*size
	glass.glow = 1.85
	glass.beam(p-up*0.162,p+up*0.158,0.132*size,0.142*size,Color("ffbb50"),6)
	g.glow = 0.0
	g.beam(p-up*0.225,p-up*0.152,0.112*size,0.185*size,IRON)
	g.beam(p+up*0.15,p+up*0.276,0.21*size,0.053*size,IRON)
	for i in 4:
		var at := p + Vector3.RIGHT.rotated(Vector3.UP,i*PI/2)*size*0.14
		g.beam(at-up*0.167,at+up*0.162,0.014*size,0.014*size,WOOD,4)

func _portal() -> void:
	var site := Node3D.new()
	add_child(site)
	site.position = Woods.GATE
	site.rotation.y = -0.49
	woods.solid_box(Woods.GATE+Vector3.UP*1.6,Vector3(4.21,3.75,0.89),site.rotation.y)
	var g := Batch.new()
	var center := Vector3.UP*1.84
	for i in 17:
		var angle := i*TAU/17
		var axis := Vector3(cos(angle),sin(angle),0)
		var p := center+axis*1.84
		if i==3 or i==5: p += axis*0.33
		var r := Basis(Vector3.BACK,angle)
		var depth := 0.56+0.09*sin(i*5.3)
		g.box(p,Vector3(0.62,0.54+0.063*cos(i*8.7),depth),Color("405463").lightened(0.054*(i%3)),r)
		for side in [-1,1]:
			var at := p+Vector3.BACK*float(side)*(depth*0.5+0.009)
			g.glow = 2.1
			if i%3==0:
				g.gem(at,Vector3(0.048,0.127,0.032),BLUE,4)
			else:
				g.box(at,Vector3(0.21,0.024,0.014),BLUE,r)
				g.box(at-axis*0.062,Vector3(0.047,0.048,0.019),BLUE,r.rotated(Vector3.BACK,PI/4))
			g.glow = 0
	for i in 3:
		g.box(Vector3.UP*i*0.102,Vector3(4.32-i*0.37,0.14,1.95-i*0.35),Color("344654"))
	g.glow = 2.3
	for i in 8:
		g.hoop(center,1.49,0.033,BLUE,i*PI/4,i*PI/4+0.61,12)
	g.bake(site,"Threshold")
	g = Batch.new()
	g.glow = 3.1
	g.hoop(Vector3.ZERO,1.386,0.014,BLUE,0,TAU,90)
	for i in 27:
		var a := i*2.4
		var p := Vector3(cos(a),sin(a),0.057*sin(i*3.3))*(1.36+0.08*sin(i*0.42))
		g.gem(p,Vector3(0.019,0.056,0.019),BLUE,4)
	arc = g.bake(site,"Orbit",false)
	arc.position = center
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE*2.89
	var shimmer := MeshInstance3D.new()
	shimmer.mesh = mesh
	var flow := ShaderMaterial.new()
	flow.shader = preload("res://lab/veil.gdshader")
	shimmer.material_override = flow
	veil = shimmer
	shimmer.position = center
	shimmer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	site.add_child(shimmer)
	gate_lights = [lamp(site.to_global(center+Vector3.BACK*0.62),Color("58ffec"),3.3,5.4),
		lamp(site.to_global(Vector3(0,0.62,-0.6)),Color("54d9dd"),1.8,3.8)]

func _belfry() -> void:
	var p := Woods.BELL
	var g := Batch.new()
	for side in [-1,1]:
		var foot := p+Vector3.RIGHT*1.22*float(side)
		var top := p+Vector3(side*1.04,3.44,0)
		woods.cylinder(foot,0.21,4)
		g.beam(foot,top,0.196,0.155,WOOD,7)
		for j in [-1,1]:
			g.beam(foot+Vector3.BACK*0.58*j,foot+Vector3.UP*1.16,0.092,0.056,TIMBER)
		g.beam(foot.lerp(top,0.62),p+Vector3.UP*3.16,0.084,0.076,TIMBER)
		for j in range(6):
			var v := foot.lerp(top,0.37+0.044*j)
			g.beam(v,v+Vector3.UP*0.068,0.201,0.202,BRASS if j%4==0 else CLOTH)
		g.glow = 1.75
		g.gem(foot.lerp(top,0.27)+Vector3.BACK*0.194,Vector3(0.063,0.164,0.055),BLUE)
		g.glow = 0
	g.beam(p+Vector3(-1.6,3.04,0),p+Vector3(1.56,3.04,0),0.176,0.155,TIMBER,7)
	g.beam(p+Vector3.UP*2.43,p+Vector3.UP*3.28,0.054,0.054,IRON)
	g.hoop(p+Vector3.UP*3.68,0.5,0.079,BRASS,PI*0.85,PI*2.15,27)
	g.glow = 2.4
	g.gem(p+Vector3.UP*3.65,Vector3(0.135,0.36,0.128),BLUE)
	g.bake(self,"Belfry")
	woods.cylinder(p,0.42,2.7)
	g = Batch.new()
	var radii := [0.054,0.29,0.376,0.463,0.63,0.637]
	var ys := [0.0,-0.14,-0.31,-0.82,-1.013,-1.11]
	for j in 5:
		g.beam(Vector3.UP*ys[j+1],Vector3.UP*ys[j],radii[j+1],radii[j],BRASS if j!=3 else GOLD,16,false)
	for j in [-0.328,-0.735,-0.948]:
		var rad := 0.402 if j>-0.6 else (0.458 if j>-0.85 else 0.602)
		g.beam(Vector3.UP*j,Vector3.UP*(j+0.042),rad,rad,IRON,16,false)
	g.beam(Vector3.DOWN*0.5,Vector3.DOWN*1.26,0.044,0.034,IRON)
	g.gem(Vector3.DOWN*1.23,Vector3(0.129,0.162,0.129),IRON,9)
	g.glow = 2.65
	g.gem(Vector3(0,-0.53,0.421),Vector3(0.076,0.153,0.044),BLUE)
	chime = g.bake(self,"Bell")
	chime.position = p+Vector3.UP*2.65
	g = Batch.new()
	g.glow = 2.65
	g.hoop(Vector3.ZERO,1.1,0.022,BLUE,0,TAU,56,false)
	g.hoop(Vector3.ZERO,1.17,0.011,BLUE,0,TAU,56,false)
	rune = g.bake(self,"Echo",false)
	rune.position = p+Vector3.UP*0.042
	sign_light = lamp(p+Vector3(0,1.4,0.84),Color("77fffd"),2.85,6.25)
	lamp(p+Vector3(-0.65,2.98,1.48),Color("ffb557"),3.6,4.85,true)
	for i in 12:
		var at := p+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12)*4.5
		if at.z>p.z+0.4: continue
		if Woods.index and Woods.trail_distance(Vector2(at.x,at.z))<1.35: continue
		g = Batch.new()
		var h := 1.7+sin(i*5.64)
		var stone := MeshInstance3D.new()
		stone.mesh = Flora.piece("menhir",i%3)
		stone.material_override = Flora.surface_of(Flora.STONE)
		stone.position = at
		stone.scale.y = h
		stone.rotation.y = i*1.3
		add_child(stone)
		# Runes on the face that looks at the bell.
		var face := (p-at).normalized()
		var turn := Basis.looking_at(-face,Vector3.UP)
		for k in 3:
			var mark := at+Vector3.UP*h*(.42+.15*k)+face*(.68-.34*(.42+.15*k)-.01)
			g.glow = 1.1
			g.box(mark,Vector3(.13,.022,.03),BLUE,turn*Basis(Vector3.BACK,.7*(k-1)+.4*sin(i*3.1)))
			g.box(mark+Vector3.UP*.05,Vector3(.022,.11,.03),BLUE,turn*Basis(Vector3.BACK,.5*sin(i*1.7+k)))
		g.glow = 1.85
		g.gem(at+Vector3.UP*(h+0.17),Vector3(0.082,0.19,0.082),BLUE)
		woods.cylinder(at,0.54,h+0.36)
		g.bake(self,"StandingStone")

func _trail() -> void:
	var g := Batch.new()
	for point: Vector2 in Woods.here.lamps:
		var p := Woods.from_point(point)
		var top := p+Vector3.UP*2.05
		var side := -1 if p.x>0 else 1
		var lamp_pos := top+Vector3(side*0.51,-0.5,0)
		woods.cylinder(p,0.125,2.6)
		g.beam(p-Vector3.UP*0.2,top+Vector3.UP*0.23,0.103,0.072,TIMBER)
		g.beam(top-Vector3.RIGHT*side*0.18,top+Vector3.RIGHT*side*0.74,0.051,0.055,TIMBER)
		g.beam(top-Vector3.UP*0.51,top+Vector3.RIGHT*side*0.46,0.045,0.044,WOOD)
		g.beam(lamp_pos,lamp_pos+Vector3.UP*0.53,0.009,0.009,IRON)
		g.beam(p+Vector3.UP*0.84,p+Vector3.UP*1.13,0.112,0.104,CLOTH)
		g.beam(p+Vector3.UP*1.04,p+Vector3.UP*1.09,0.115,0.115,BRASS)
		var glass := Batch.new()
		_lantern(g,lamp_pos,0.84,glass)
		lamps.append(lamp_pos)
		lanterns.append(lamp(lamp_pos,Color("ffa43b"),LANTERN,3.77))
		panes.append(glass.bake(self,"Glass",false))
	g.bake(self,"Lanterns")

## 1 burns as usual, 0 is blown out.
func dim(i: int, level: float) -> void:
	lanterns[i].light_energy = LANTERN*level
	lanterns[i].visible = level>.01
	var dark := level<.5
	if dark!=(panes[i].material_override==soot): panes[i].material_override = soot if dark else Batch.still_surface()

func set_awake(value: bool) -> void:
	awakened = value
	swing = 1.0 if value else 0.0
	sign_light.light_color = Color("ff982f") if value else Color("7effe0")
	rune.visible = value

## The stones always glow faintly. The passage itself appears only when open.
func set_portal(value: bool) -> void:
	portal_open = value
	veil.visible = value
	arc.visible = value
	gate_lights[0].light_energy = 4.6 if value else .7
	gate_lights[1].light_energy = 2.6 if value else .4

func _process(dt: float) -> void:
	clock += dt
	fire.scale.y = 0.95+0.115*sin(clock*8)+0.065*cos(clock*15.8)
	flame_light.light_energy = 5.2+0.49*sin(clock*8)+0.38*cos(clock*15.8)
	for i in sparks.size():
		var t := fmod(i*0.313+clock*(0.36+0.061*(i%6)),1.0)
		sparks[i].position = Woods.FIRE+Vector3(0.27*sin(i*11+t*4)+0.43*t,0.37+t*1.94,0.32*cos(i+t))
		sparks[i].scale = Vector3.ONE*(1-t)
		sparks[i].rotation.z = i+t*6
	arc.rotation.z = clock*0.24
	if swing<=0.: return
	swing = move_toward(swing,0.0,dt*0.22)
	chime.rotation.z = 0.55*sin((1.0-swing)*30)*swing*swing
