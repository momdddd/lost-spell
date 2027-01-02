extends Node3D
## Water, log road, drowned hut and wandering lights. Grown by woods.gd for a
## map with lakes. Solids go through woods.gd like everything else that stops a
## mage. The lights tell the truth: they go out where the listener walks.
const Flora := preload("res://world/flora.gd")
const Maps := preload("res://world/maps.gd")
const LIGHTS := 24
## The listener puts out a light from this far.
const AFRAID := 8.5
## Centre, size and turn of the drowned hut, and the sunken boat.
const HUT := Vector2(7.2,-27.3)
const HUT_TURN := -.62
const BOAT := Vector2(-4.6,-20.4)
const PLANK := Color("6f5a4b")
var woods
var water := ShaderMaterial.new()
var lights: Array[Node3D] = []
var homes: Array[Vector3] = []
var alive: Array[float] = []
var lamps: Array[OmniLight3D] = []
var rings: Array[MeshInstance3D] = []
var ages: Array[float] = []
var turn := 0
var clock := 0.
var sounds: Array[AudioStreamPlayer3D] = []
## Where each body made its last ring.
var wakes := {}
var dice := RandomNumberGenerator.new()

func flood(land) -> void:
	woods = land
	dice.seed = 3307
	_surface()
	_road()
	_hut()
	_boat()
	_lights()
	_rings()

func _surface() -> void:
	water.shader = preload("res://world/water.gdshader")
	var g := Flora.new()
	var half := Vector2.ZERO
	for pool in woods.here.lakes:
		half = pool[1]
		var from: Vector2 = pool[0]-half-Vector2.ONE
		for i in ceili(2.*half.x+2.):
			for j in ceili(2.*half.y+2.):
				var at := (from+Vector2(i,j)).floor()
				var corners := []
				var shallow := 0
				for c: Vector2 in [Vector2.ZERO,Vector2(0,1),Vector2.ONE,Vector2(1,0)]:
					var v := at+c
					var depth: float = Maps.WATER-woods.ground(v.x,v.y)
					if depth< -.12: shallow += 1
					corners.append([Vector3(v.x,Maps.WATER,v.y),Color(clampf(depth,0.,1.),0,0)])
				if shallow==4: continue
				for face in [[0,1,2],[0,2,3]]:
					g.tri(corners[face[0]][0],corners[face[1]][0],corners[face[2]][0],Color.BLACK)
					for k in 3: g.colors[g.colors.size()-3+k] = corners[face[k]][1]
	var item := g.bake(self,"Water",false)
	item.material_override = water

## Logs side by side wherever the trail crosses what would be water.
func _road() -> void:
	for link in woods.LINKS:
		var a: Vector2 = link[0]
		var b: Vector2 = link[1]
		var along := b-a
		var steps := floori(along.length()/.29)
		for i in steps:
			var v := a+along*(i+.5)/steps
			if woods.shore(v)< -.5 or v.distance_to(Vector2(woods.BELL.x,woods.BELL.z))<3.9: continue
			# A missing log here and there, the ground below still holds.
			if dice.randf()<.05: continue
			var at: Transform3D = woods.lie(v,along.angle()+PI*.5+dice.randf_range(-.09,.09),1.)
			at.origin += Vector3.UP*dice.randf_range(-.03,.015)
			woods.put("log",dice.randi()%4,Flora.CRAFT,at,woods._tone(.75,1.2),12.,[0.,34.],false)
			if i%9==4: _post(v,along.normalized().orthogonal()*(1. if (i/9)%2 else -1.))

func _post(v: Vector2, side: Vector2) -> void:
	var at: Vector3 = woods.from_point(v+side*1.2)
	var g := Flora.new()
	g.rng.seed = hash(v)
	g.mottle = .1
	var lean := Vector3(g.rr(-.12,.12),0,g.rr(-.12,.12))
	g.tube([at-Vector3.UP*.5,at+Vector3.UP*.4,at+Vector3.UP*.85+lean],[Vector2.ONE*.075,Vector2.ONE*.065,Vector2.ONE*.05],PLANK,6)
	for k in 3: g.beam(at+Vector3.UP*(.5+.05*k)+lean*.4,at+Vector3.UP*(.53+.05*k)+lean*.45,.082,.08,Color("a88d62"),7)
	g.rag(at+Vector3.UP*.56+lean*.5,at+Vector3.UP*.2+lean*.5+Vector3(.05,0,.03),Vector3(.05,0,.02),Vector3(.02,0,.05),Color("8e3f38"),.03)
	g.bake(self,"Post").material_override = Flora.surface_of(Flora.CRAFT)

## A hut on four legs that walked into the water and regretted it.
func _hut() -> void:
	var site := Node3D.new()
	site.name = "Hut"
	add_child(site)
	site.position = Vector3(HUT.x,Maps.WATER,HUT.y)
	site.rotation = Vector3(.05,HUT_TURN,-.085)
	woods.solid_box(Vector3(HUT.x,1.4,HUT.y),Vector3(2.7,4.4,2.5),HUT_TURN)
	var g := Flora.new()
	g.rng.seed = 77
	g.mottle = .14
	# Legs with knees and toes.
	for x in [-1.,1.]:
		for z in [-1.,1.]:
			var hip := Vector3(x*.95,.62,z*.85)
			g.tube([hip,hip+Vector3(x*.34,-.2,z*.26),hip+Vector3(x*.2,-.85,z*.2),hip+Vector3(x*.3,-1.5,z*.3)],[Vector2.ONE*.15,Vector2.ONE*.17,Vector2.ONE*.1,Vector2.ONE*.13],Color("8a6b52"),7)
	g.box(Vector3(0,.66,0),Vector3(2.5,.16,2.3),PLANK.darkened(.2))
	# Walls of round logs, the corners stick out.
	for k in 7:
		var y := .84+.235*k
		for s in [-1.,1.]:
			var tone := g.shade_of(Color("7b6250"))
			g.beam(Vector3(-1.22-.05*(k%2),y,s*.98),Vector3(1.2+.06*(k%2),y,s*.98),.125,.125,tone,7)
			g.beam(Vector3(s*1.03,y+.11,-1.16),Vector3(s*1.03,y+.11,1.16),.122,.122,tone.darkened(.1),7)
	# Gables and a shaggy roof that has slipped to one side.
	for z in [-.98,.98]:
		for k in 5:
			var w := 1.05*(1.-k/5.)
			g.beam(Vector3(-w,2.48+.2*k,z),Vector3(w,2.48+.2*k,z),.11,.11,g.shade_of(Color("7b6250")),6)
	for s in [-1.,1.]:
		for row in 7:
			for i in 9:
				var t := row/7.
				var x: float = s*lerpf(1.52,.05,t)
				var y := lerpf(2.22,3.62,t)
				var z := -1.34+.335*i+.1*(row%2)
				if row==2 and i in [5,6] and s>0.: continue
				var d := Vector3(s*.36,-.34,0)
				g.rag(Vector3(x-s*.12,y+.14,z),Vector3(x,y+.14,z)+d*g.rr(.8,1.15),Vector3(0,0,.19),Vector3(s*.05,.06,0),g.shade_of(Color("5d5a3c") if (row+i)%3 else Color("47603c")),.04)
	g.beam(Vector3(0,3.66,-1.4),Vector3(0,3.7,1.42),.1,.09,WOOD_RIDGE,6)
	# A carved bird looks out from the ridge.
	g.tube([Vector3(0,3.7,1.4),Vector3(0,3.98,1.62),Vector3(0,4.1,1.86),Vector3(0,4.02,2.1)],[Vector2.ONE*.09,Vector2.ONE*.08,Vector2.ONE*.1,Vector2.ONE*.01],WOOD_RIDGE,7)
	# Crooked chimney with one last wisp of warmth.
	for k in 4: g.box(Vector3(-.62+.03*k,3.05+.24*k,-.5),Vector3(.38,.22,.38),g.shade_of(Color("6d6f72")),Basis(Vector3.UP,.12*k))
	# The door hangs on one hinge, the steps are gone.
	g.box(Vector3(-.25,1.48,1.13),Vector3(.72,1.24,.05),Color("231b22"))
	for i in 3: g.box(Vector3(-.5+.235*i+.1,1.42-.03*i,1.24+.05*i),Vector3(.22,1.2,.05),g.shade_of(Color("85603f")),Basis(Vector3.BACK,.13)*Basis(Vector3.UP,-.35))
	# One window is lit. Nobody has lived here for a hundred years.
	g.glow = 1.25
	g.box(Vector3(.66,1.66,1.12),Vector3(.42,.42,.03),Color("ffc065"))
	g.box(Vector3(-1.16,1.7,.1),Vector3(.03,.4,.44),Color("ffb257"))
	g.box(Vector3(1.16,1.72,-.1),Vector3(.03,.4,.44),Color("ffb257"))
	g.glow = 0.
	for b in [[Vector3(.66,1.66,1.145),Vector3(.045,.5,.04)],[Vector3(.66,1.66,1.145),Vector3(.5,.045,.04)],[Vector3(-1.185,1.7,.1),Vector3(.04,.46,.045)],[Vector3(-1.185,1.7,.1),Vector3(.04,.045,.52)],[Vector3(1.185,1.72,-.1),Vector3(.04,.46,.045)],[Vector3(1.185,1.72,-.1),Vector3(.04,.045,.52)]]:
		g.box(b[0],b[1],Color("4a352d"))
	for s in [-1.,1.]: g.box(Vector3(.66+s*.36,1.64,1.17),Vector3(.24,.5,.035),g.shade_of(Color("70483c")),Basis(Vector3.UP,-s*.5)*Basis(Vector3.BACK,.1*(s+1.)))
	# Things the previous owner was fond of.
	for i in 5: g.rag(Vector3(-1.1+.5*i,2.3,1.3),Vector3(-1.08+.5*i,1.98-.06*(i%2),1.32),Vector3(.05,0,0),Vector3(0,0,.03),[Color("7f8f50"),Color("a86a5a"),Color("88794b")][i%3],.03)
	var mesh := g.bake(site,"Walls")
	mesh.material_override = Flora.surface_of(Flora.CRAFT)
	for at in [Vector3(.66,1.66,1.5),Vector3(1.6,1.7,-.1),Vector3(-1.6,1.7,.1)]:
		var l := OmniLight3D.new()
		l.light_color = Color("ffab52")
		l.light_energy = 2.1
		l.omni_range = 5.5
		l.position = at
		site.add_child(l)

const WOOD_RIDGE := Color("8f6f4e")

func _boat() -> void:
	var site := Node3D.new()
	site.name = "Boat"
	add_child(site)
	site.position = Vector3(BOAT.x,Maps.WATER-.16,BOAT.y)
	site.rotation = Vector3(-.2,.9,.16)
	woods.cylinder(Vector3(BOAT.x,-.6,BOAT.y),.75,1.5)
	var g := Flora.new()
	g.rng.seed = 12
	g.mottle = .14
	for s in [-1.,1.]:
		for k in 3:
			var wide := .28+.13*k
			var y := .12+.17*k
			var before := Vector3(0,y+.16,-1.5-.06*k)
			for i in range(1,9):
				var t := i/8.
				var p := Vector3(s*wide*sin(PI*lerpf(.06,.9,t))*1.35,y+.16*pow(absf(t*2.-1.),2.),lerpf(-1.5,1.35,t))
				if not (k==2 and s>0. and i in [4,5]):
					g.quad(before,before+Vector3(s*.03,.17,0),p+Vector3(s*.03,.17,0),p,g.shade_of(Color("77604f")))
				before = p
	for z in [-.5,.45]: g.box(Vector3(0,.42,z),Vector3(.95,.05,.24),g.shade_of(Color("8a6d52")))
	g.tube([Vector3(.25,.42,-.9),Vector3(.5,.75,.1),Vector3(.72,1.05,1.)],[Vector2.ONE*.03,Vector2.ONE*.028,Vector2.ONE*.026],Color("a08060"),6)
	g.box(Vector3(.78,1.12,1.2),Vector3(.2,.04,.46),Color("a08060"),Basis(Vector3.RIGHT,-.3))
	g.bake(site,"Hull").material_override = Flora.surface_of(Flora.CRAFT)

func _lights() -> void:
	for attempt in 1500:
		if lights.size()>=LIGHTS: break
		var v := Vector2(dice.randf_range(-40,40),dice.randf_range(-86,-10))
		if woods.lake(v)<.7 or v.distance_to(HUT)<2.6: continue
		var p := Vector3(v.x,Maps.WATER+dice.randf_range(.55,1.3),v.y)
		if homes.any(func(other): return other.distance_to(p)<3.2): continue
		var g := Flora.new()
		g.glow = 2.6
		var tone := Color("8dffb0") if lights.size()%3 else Color("8fd8ff")
		g.gem(Vector3.ZERO,Vector3(.05,.065,.05),Color("f2ffe0"),7)
		g.glow = 1.
		for k in 5:
			var d := Flora.flat(k*TAU/5.)
			g.tri(d*.05+Vector3.DOWN*.02,Vector3.UP*.2+d*.02,d.rotated(Vector3.UP,.8)*.05+Vector3.DOWN*.02,tone)
		var at := g.bake(self,"Wisp",false)
		at.position = p
		lights.append(at)
		homes.append(p)
		alive.append(1.)
	# Only the nearest few are worth a real light.
	for i in 5:
		var l := OmniLight3D.new()
		l.light_color = Color("7dffb4")
		l.omni_range = 4.2
		l.light_energy = 0.
		add_child(l)
		lamps.append(l)

func _rings() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(.62,.85,.72,.34)
	var g := Flora.new()
	g.hoop(Vector3.ZERO,1.,.035,Color.WHITE,0.,TAU,26,false)
	g.hoop(Vector3.ZERO,.68,.022,Color.WHITE,0.,TAU,22,false)
	var first := g.bake(self,"Ring",false)
	for i in 14:
		var ring := MeshInstance3D.new()
		ring.mesh = first.mesh
		ring.material_override = mat.duplicate()
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.hide()
		add_child(ring)
		rings.append(ring)
		ages.append(9.)
	first.queue_free()
	for i in 3:
		var s := AudioStreamPlayer3D.new()
		s.bus = &"Forest"
		s.unit_size = 6.
		s.max_distance = 26.
		s.max_db = -6.
		add_child(s)
		sounds.append(s)

func ripple(at: Vector3, size := 1.) -> void:
	var i := turn%rings.size()
	turn += 1
	ages[i] = 0.
	rings[i].position = Vector3(at.x,Maps.WATER+.02,at.z)
	rings[i].set_meta("size",size)
	rings[i].show()

## Somebody else steps into the water. The own steps play without a place.
func splash(at: Vector3, size: float) -> void:
	ripple(at,size)
	var s := sounds[turn%sounds.size()]
	s.stream = [preload("res://sound/splash0.wav"),preload("res://sound/splash1.wav")][turn%2]
	s.position = at
	s.pitch_scale = lerpf(1.1,.72,clampf(size-1.,0.,1.))*dice.randf_range(.93,1.07)
	s.volume_db = -9.+3.*size
	if s.is_inside_tree(): s.play()

## Rings around every wading body. `heard` adds the sound of a step.
func wake(who: Node3D, heard: bool) -> void:
	var at := who.global_position
	if not woods.wading(at):
		wakes.erase(who)
		return
	if wakes.has(who) and at.distance_to(wakes[who])<.75: return
	var fresh: bool = not wakes.has(who)
	wakes[who] = at
	if heard or fresh: splash(at,1.)
	else: ripple(at)

func redden(gloom: float) -> void:
	water.set_shader_parameter("fury",gloom)

## Called every frame. The listener is the parent's business, so it is asked for.
func stir(eye: Vector3, dt: float) -> void:
	clock += dt
	for i in rings.size():
		if ages[i]>1.5: continue
		ages[i] += dt
		rings[i].visible = ages[i]<1.5
		var t := ages[i]/1.5
		rings[i].scale = Vector3.ONE*lerpf(.18,1.35,sqrt(t))*float(rings[i].get_meta("size",1.))
		rings[i].material_override.albedo_color.a = .36*(1.-t)
	var game: Node = woods.get_parent()
	var danger := Vector3(0,-99,0)
	if "hunt" in game and game.hunt.visible and not game.finished: danger = game.hunt.shade.position
	var order := []
	for i in lights.size():
		var away := homes[i].distance_to(danger)
		alive[i] = move_toward(alive[i],0. if away<AFRAID else 1.,dt*(2.6 if away<AFRAID else .4))
		var at := lights[i]
		at.position = homes[i]+Vector3(.5*sin(clock*.37+i*1.9),.16*sin(clock*1.1+i),.5*cos(clock*.31+i*2.7))
		at.visible = alive[i]>.02
		at.scale = Vector3.ONE*maxf(.02,alive[i])*(1.+.12*sin(clock*5.+i*2.))
		order.append([eye.distance_squared_to(at.position)+(0. if at.visible else 9999.),i])
	order.sort_custom(func(a,b): return a[0]<b[0])
	for k in lamps.size():
		var i: int = order[k][1]
		lamps[k].position = lights[i].position
		lamps[k].light_energy = .95*alive[i]*(1.-smoothstep(200.,420.,order[k][0]))
