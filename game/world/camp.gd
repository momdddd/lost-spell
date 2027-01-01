extends "res://world/flora.gd"
## Lived-in details of the camp, the gate, the bell and the lamp posts.
## Everything stands on solids that are already there, hangs overhead or lies
## flat: a mage never walks through a prop, and no new solid is added.
const ROPE := Color("a98b5c")
const WAX := Color("efe3c4")
const IRONY := Color("4a4250")
const FLAGS := [Color("c5533f"),Color("e0a94d"),Color("4f9187"),Color("7b5aa0")]

static func dress(site) -> void:
	var camp = load("res://world/camp.gd").new()
	camp.rng.seed = 5150
	camp._supplies()
	camp._hearth(site.Woods.FIRE)
	camp.grow(site,"Belongings",surface_of(CRAFT))
	camp = load("res://world/camp.gd").new()
	camp.rng.seed = 5151
	camp._garland(site)
	camp.grow(site,"Garland",surface_of(CRAFT),false)
	camp = load("res://world/camp.gd").new()
	camp.rng.seed = 5152
	camp._chapel(site.Woods.BELL)
	camp._posts(site)
	camp.grow(site,"Offerings",surface_of(CRAFT))
	camp = load("res://world/camp.gd").new()
	camp.rng.seed = 5153
	camp._ruin()
	var vines: Node3D = camp.grow(site,"Overgrown",surface_of(BARK_KIND))
	vines.position = site.Woods.GATE
	vines.rotation.y = -.49
	_moths(site)

func candle(at: Vector3, h: float) -> void:
	tube([at,at+Vector3.UP*h*.5,at+Vector3.UP*h],[Vector2(.032,.03),Vector2(.026,.027),Vector2(.024,.022)],WAX,7)
	gem(at+Vector3(.02,.008,.01),Vector3(.045,.012,.05),shade_of(WAX),7)
	glow = 3.
	gem(at+Vector3.UP*(h+.035),Vector3(.011,.034,.011),Color("ffc062"),5)
	glow = 0.

func bottle(at: Vector3, r: float, h: float, tone: Color, light := 0.) -> void:
	glow = light
	tube([at,at+Vector3.UP*h*.1,at+Vector3.UP*h*.45,at+Vector3.UP*h*.68],[Vector2.ONE*r*.8,Vector2.ONE*r,Vector2.ONE*r*.95,Vector2.ONE*r*.36],tone,8)
	glow = 0.
	beam(at+Vector3.UP*h*.66,at+Vector3.UP*h*.9,r*.34,r*.38,tone.lightened(.25),7)
	beam(at+Vector3.UP*h*.88,at+Vector3.UP*h,r*.3,r*.34,Color("9a6f46"),6)
	beam(at+Vector3.UP*h*.68,at+Vector3.UP*h*.72,r*.45,r*.45,ROPE,7)

func book(at: Vector3, turn: float, size: Vector3, tone: Color) -> void:
	var r := Basis(Vector3.UP,turn)
	box(at,size*Vector3(.95,.7,.94),Color("e5d9b8"),r)
	for s in [-1.,1.]: box(at+Vector3.UP*size.y*.42*s,Vector3(size.x,size.y*.17,size.z),shade_of(tone),r)
	box(at-r.x*size.x*.5,Vector3(size.y*.2,size.y,size.z),tone.darkened(.15),r)
	box(at+Vector3.UP*size.y*.52,Vector3(size.x*.3,.004,size.z*.3),Color("e3b65c"),r*Basis(Vector3.UP,PI/4))

func rope(a: Vector3, b: Vector3, sag: float, width: float, tint := ROPE, steps := 9) -> void:
	var points := []
	var radii := []
	for i in steps+1:
		var t := float(i)/steps
		points.append(a.lerp(b,t)+Vector3.DOWN*sag*4.*t*(1.-t))
		radii.append(Vector2.ONE*width)
	tube(points,radii,tint,4,tint.darkened(.25))

func coil(at: Vector3, r: float, rows: int) -> void:
	for k in rows:
		var last := at+Vector3(r,.022+.036*k,0)
		for i in range(1,15):
			var p := at+flat(i*TAU/14.)*(r-.012*(k%2))+Vector3.UP*(.022+.036*k)
			beam(last,p,.02,.02,shade_of(ROPE),5,false)
			last = p

func bundle(at: Vector3, length: float, tone: Color) -> void:
	beam(at,at+Vector3.DOWN*length*.4,.014,.02,ROPE,5)
	for i in 11:
		var d := flat(i*2.4)
		var tip := at+Vector3.DOWN*length*rr(.75,1.05)+d*rr(.04,.11)
		rag(at+Vector3.DOWN*length*.3+d*.01,tip,d.cross(Vector3.UP)*.02,d*.03,tone,.004)

func _supplies() -> void:
	# On the upper crate: books, a candle and the brewing notes.
	book(Vector3(-4.06,1.25,1.02),.3,Vector3(.3,.06,.22),Color("7c3f4c"))
	book(Vector3(-4.05,1.31,1.03),-.2,Vector3(.25,.05,.19),Color("3c6a69"))
	candle(Vector3(-4.06,1.335,1.03),.12)
	bottle(Vector3(-3.86,1.22,1.18),.05,.2,Color("5fd6a8"),.5)
	bottle(Vector3(-3.83,1.22,1.03),.04,.15,Color("c981e6"),.5)
	# A jar and a rope on the ledge of the lower one.
	bottle(Vector3(-4.57,.71,1.2),.055,.19,Color("e59a4e"),.35)
	coil(Vector3(-4.52,.7,.98),.085,3)
	# Scrolls lean against the crates.
	for i in 3:
		var foot := Vector3(-4.62+.1*i,.02,1.49)
		tube([foot,foot+Vector3(.04*i-.03,.3,-.03),foot+Vector3(.08*i-.06,.58,-.06)],[Vector2.ONE*.034,Vector2.ONE*.032,Vector2.ONE*.034],Color("d8c79b"),8)
		beam(foot+Vector3(.04*i-.03,.28,-.028),foot+Vector3(.045*i-.033,.32,-.032),.038,.038,FLAGS[i],8)
	# The tent: patches, seams, loose threads and a fringe on the ground line.
	var tent := Transform3D(Basis(Vector3.UP,.74),Vector3(-4.15,0,-1.77))
	for side in [-1.,1.]:
		var foot := Vector3(1.68*side,0,1.5)
		var apex := Vector3(0,2.41,1.5)
		var seam := foot.lerp(apex,.55)-Vector3.UP*.18
		for patch in [[.3,.55,.26,0],[.62,1.9,.32,1],[.45,2.5,.22,2]]:
			var up: float = patch[0]
			var a: Vector3 = seam.lerp(apex,up)+Vector3.FORWARD*patch[1]
			var right: Vector3 = Vector3.BACK*patch[2]*.5
			var high: Vector3 = (apex-seam).normalized()*patch[2]*.5
			var out: Vector3 = high.cross(right).normalized()*.014
			if out.y<0.: out = -out
			a += out
			var tone: Color = FLAGS[patch[3]].lerp(Color("a5764e"),.45)
			quad(tent*(a-right-high),tent*(a+right-high*.9),tent*(a+right*.93+high),tent*(a-right*1.04+high*.95),tone)
			for k in 8:
				var at: Vector3 = a+[right,high,-right,-high][k%4]+([high,right][k%2])*(.5 if k<4 else -.5)+out
				beam(tent*(at-[right,high][k%2]*.16),tent*(at+[right,high][k%2]*.16),.006,.006,WAX,3)
		for i in 15:
			var at := foot+Vector3.FORWARD*(.1+i*.2)+Vector3(side*.02,.06,0)
			rag(tent*at,tent*(at+Vector3(side*.1,-.07,rr(-.04,.04))),tent.basis*Vector3.BACK*.07,Vector3.UP*.02,Color("8b5a3c"))
		# Split firewood under the eaves, inside the tent's own solid.
		for i in 9:
			var row := i/5
			var at := Vector3(side*(1.5-.09*row),.06+.1*row,-.1-.22*(i%5)-.1*row)
			if side<0.: continue
			beam(tent*(at+Vector3(0,0,.1)),tent*(at-Vector3(0,0,.1)),.055,.05,shade_of(Color("7a5138")),6)
			beam(tent*(at+Vector3(0,0,.102)),tent*(at+Vector3(0,0,.1)),.042,.046,Color("d0a672"),6)
	# Charms at the entrance.
	for i in 3:
		var at := tent*Vector3(-.42+.42*i,2.41-.6*absf(i-1.)-.04,1.62)
		rope(at,at+Vector3.DOWN*.3,0.,.005,ROPE,2)
		glow = .7 if i==1 else 0.
		if i==1: gem(at+Vector3.DOWN*.34,Vector3(.03,.05,.012),Color("ffe08a"),5)
		else: claw(at+Vector3.DOWN*.28,at+Vector3.DOWN*.43,Vector3(.02,0,0),.015,Color("e6dcc0"))
		glow = 0.

func _hearth(at: Vector3) -> void:
	# Ash and embers under the logs.
	for i in 26:
		var p := at+flat(i*2.4)*rr(.05,.55)+Vector3.UP*.02
		glow = 1.9 if i%3==0 else 0.
		gem(p,Vector3(rr(.02,.06),rr(.012,.03),rr(.02,.05)),Color("ff6a2a") if i%3==0 else shade_of(Color("3b353c")),5,i)
	glow = 0.
	# The cross-bar carries herbs, a ladle and a small pan.
	for i in 3: bundle(at+Vector3([-.62,-.46,.5][i],1.6,0.),[.3,.24,.27][i],[Color("6f8a4b"),Color("a86a84"),Color("8a8a4e")][i])
	var hook := at+Vector3(.72,1.6,.0)
	rope(hook,hook+Vector3.DOWN*.1,0.,.006,IRONY,2)
	beam(hook+Vector3.DOWN*.1,hook+Vector3.DOWN*.43,.01,.012,IRONY,5)
	gem(hook+Vector3(0,-.46,.02),Vector3(.055,.04,.055),IRONY,8)
	# Chain links above the kettle and rope at the joints.
	for i in 5: gem(at+Vector3.UP*(1.56-.05*i),Vector3(.016 if i%2 else .007,.03,.007 if i%2 else .016),shade_of(IRONY),6)
	for s in [-1.,1.]:
		for k in 4: beam(at+Vector3(.63*s-.045,1.585+.022*k,-.05),at+Vector3(.63*s+.045,1.6+.022*k,.05),.014,.014,shade_of(ROPE),5)
	# Rivets and a thick lip on the kettle, a spoon inside, foam on top.
	for i in 12:
		gem(at+flat(i*TAU/12.)*.337+Vector3.UP*.99,Vector3(.014,.014,.014),Color("caa05c"),5)
	tube([at+Vector3(.05,1.06,.02),at+Vector3(.2,1.3,.08),at+Vector3(.31,1.5,.13)],[Vector2.ONE*.016,Vector2.ONE*.014,Vector2.ONE*.018],Color("9a6a42"),6)
	glow = 1.
	for i in 9:
		var r := rr(.016,.045)
		gem(at+flat(i*2.4)*rr(.04,.22)+Vector3.UP*1.118,Vector3(r,r*.8,r),Color("ffbf6b"),7)
	glow = 0.

## Flags and paper lamps high above the clearing.
func _garland(site) -> void:
	var tent := Vector3(-4.15,0,-1.77)
	var posts := []
	for p in site.woods.trunks:
		if p.length()<11.5 and p.distance_to(tent)>2.5: posts.append(p)
	# Two trees on either side of the camp, clear of the way to the gate.
	posts.sort_custom(func(a,b): return a.length()<b.length())
	var apex := tent+Vector3(.3,2.62,.3)
	var used := 0
	for p in posts:
		if used==3: break
		var to: Vector3 = p-apex
		to.y = 0.
		if to.length()<4. or to.length()>11.: continue
		if used and absf(wrapf(Vector2(to.x,to.z).angle()-site.get_meta("garland",9.),-PI,PI))<.8: continue
		site.set_meta("garland",Vector2(to.x,to.z).angle())
		used += 1
		var end: Vector3 = p+Vector3.UP*4.4-to.normalized()*.3
		var sag := .35
		rope(apex,end,sag,.009,ROPE,16)
		var along := (end-apex).normalized()
		var count := int(to.length()/.42)
		for i in range(1,count):
			var t := float(i)/count
			var at := apex.lerp(end,t)+Vector3.DOWN*sag*4.*t*(1.-t)
			if i%5==3:
				glow = 1.7
				tube([at+Vector3.DOWN*.06,at+Vector3.DOWN*.12,at+Vector3.DOWN*.2,at+Vector3.DOWN*.25],[Vector2.ONE*.03,Vector2.ONE*.075,Vector2.ONE*.07,Vector2.ONE*.03],[Color("ffb65a"),Color("ff8f5f"),Color("ffd98a")][i%3],8)
				glow = 0.
				beam(at,at+Vector3.DOWN*.07,.006,.006,ROPE,3)
			else:
				wind = .03
				tri(at-along*.1,at+Vector3.DOWN*rr(.2,.27),at+along*.1,shade_of(FLAGS[i%4]))
				wind = 0.
	site.remove_meta("garland")

func _chapel(p: Vector3) -> void:
	# The bell rope and its worn knot.
	rope(p+Vector3(0,1.42,0),p+Vector3(.02,.62,.05),0.,.014,ROPE,6)
	gem(p+Vector3(.02,.6,.05),Vector3(.045,.06,.045),shade_of(ROPE),7)
	for i in 7: rag(p+Vector3(.02,.57,.05),p+Vector3(.02,.57,.05)+flat(i*.9)*.05+Vector3.DOWN*.15,flat(i*.9+1.5)*.008,Vector3.ZERO,ROPE)
	# Wishes on paper tags along the beam.
	for i in 13:
		var at := p+Vector3(-1.45+.24*i,2.9,.15 if i%2 else -.15)
		if absf(at.x)<.2: continue
		var h := rr(.12,.3)
		beam(at+Vector3.UP*.05,at+Vector3.DOWN*h,.004,.004,ROPE,3)
		wind = .016
		var low := at+Vector3.DOWN*(h+.2)
		quad(at+Vector3(-.04,-h,0),low+Vector3(-.04,0,.01),low+Vector3(.04,.015,.01),at+Vector3(.04,-h,0),shade_of([WAX,Color("e6b4a0"),Color("b9d8cf")][i%3]))
		quad(at+Vector3(-.006,-h-.03,.012),at+Vector3(-.006,-h-.15,.014),at+Vector3(.006,-h-.15,.014),at+Vector3(.006,-h-.03,.012),Color("7b3540"))
		wind = 0.
	# Candles and gifts at the posts.
	for side in [-1.,1.]:
		var foot := p+Vector3(1.22*side,.0,0.)
		for i in 5:
			var d := flat(i*1.3+(0. if side>0. else .5))
			candle(foot+d*rr(.24,.33),rr(.06,.2))
		for i in 5:
			var d := flat(i*1.25+.6)
			gem(foot+d*.3+Vector3.UP*.03,Vector3(rr(.05,.1),rr(.03,.06),rr(.05,.08)),shade_of(Color("6d7d87")),7,i)
		# Iron straps with nails.
		for y in [.5,2.5]:
			var at := foot.lerp(p+Vector3(side*1.04,3.44,0),y/3.44)
			beam(at-Vector3.UP*.035,at+Vector3.UP*.035,.207,.204,IRONY,7)
			for k in 7: gem(at+flat(k*TAU/7.+.45)*.2,Vector3.ONE*.014,Color("b9a27c"),5)
	# Carved ends of the cross-beam.
	for side in [-1.,1.]:
		var end := p+Vector3(1.62*side,3.04,0)
		claw(end,end+Vector3(.34*side,.3,0),Vector3(.1*side,-.06,0),.13,Color("7a4f36"))
		claw(end,end+Vector3(.22*side,-.24,0),Vector3(.08*side,.03,0),.09,Color("6a4331"))

func _posts(site) -> void:
	for lamp in site.lamps:
		var side: float = -1. if lamp.x>0. else 1.
		# lamp = ground + (side*.51, 1.55, 0)
		var foot: Vector3 = lamp-Vector3(side*.51,1.55,0)
		for i in 7:
			var d := flat(i*TAU/7.+rr(-.2,.2))
			var r := rr(.05,.11)
			gem(foot+d*.16+Vector3.UP*.02,Vector3(r,r*.8,r),shade_of(Color("6b7882")),7,i)
		# Rope lashing, a wooden pointer and a nailed charm.
		for k in 5: beam(foot+Vector3(-.08,1.98+.03*k,-.075),foot+Vector3(.08,1.995+.03*k,.075),.016,.016,shade_of(ROPE),5)
		var r := Basis(Vector3.UP,rr(-.5,.5))*Basis(Vector3.BACK,rr(-.12,.12))
		var at := foot+Vector3(0,1.42,.1)
		box(at,Vector3(.44,.12,.025),shade_of(Color("8a6242")),r)
		tri(at+r*Vector3(.22,.1,0),at+r*Vector3(.22,-.1,0),at+r*Vector3(.36,0,0),shade_of(Color("8a6242")))
		for k in 3: box(at+r*Vector3(-.12+.1*k,0,.016),Vector3(.045,.014,.006),Color("e9c178"),r*Basis(Vector3.BACK,.6*(k-1)))
		for k in 2: gem(at+r*Vector3(-.19+.36*k,0,.018),Vector3.ONE*.012,IRONY,5)
		wind = .02
		rag(foot+Vector3(0,.84,.11),foot+Vector3(.05,.5,.16),Vector3(.045,0,0),Vector3(0,0,.03),FLAGS[0],.02)
		wind = 0.
		# Soot and a ring above the glass.
		hoop(lamp+Vector3.UP*.27,.045,.012,IRONY,0,TAU,10)

func _ruin() -> void:
	# Roots hold the broken ring together. Local space of the gate.
	var center := Vector3.UP*1.84
	for s in [-1.,1.]:
		for j in 3:
			var points := []
			var radii := []
			var reach := 10-2*j
			for i in reach+1:
				var t := float(i)/reach
				var a: float = -PI*.5+s*(.42+t*(1.9-.45*j))
				var r := 2.2+.07*sin(i*2.1+j)-.05*j
				points.append(center+Vector3(cos(a)*r,sin(a)*r,.24*sin(i*1.3+j*2.)+(.16*(j-1))))
				radii.append(Vector2.ONE*lerpf(.085-.015*j,.012,t))
			tube(points,radii,WOOD,6)
			for i in range(3,reach):
				if (i+j)%2: continue
				var at: Vector3 = points[i]
				wind = .008
				for k in 4:
					var d := Vector3(cos(k*1.9+i),sin(k*1.9+i),.5*sin(i+k)).normalized()
					var side := d.cross(Vector3.BACK)*.045
					tri(at,at+d*.1+side,at+d*.19,shade_of(Color("4d8a5e")))
					tri(at,at+d*.19,at+d*.1-side,shade_of(Color("3f7552")))
				wind = 0.
	# Ivy tails hang from the top, above every head.
	for i in 7:
		var x := -1.05+.35*i
		var top := center+Vector3(x,sqrt(4.2-x*x),.3 if i%2 else -.3)
		var l := rr(.35,.8)
		beam(top,top+Vector3.DOWN*l,.009,.004,WOOD,4)
		for k in 7:
			var at := top+Vector3.DOWN*l*(.1+.14*k)
			var d := Vector3(.055 if k%2 else -.055,-.02,.02)
			wind = .004*k
			tri(at,at+d+Vector3.UP*.025,at+d*1.2+Vector3.DOWN*.06,shade_of(Color("4d8a5e")))
			wind = 0.
	# Rubble on the steps.
	for i in 14:
		var at := Vector3(rr(-1.9,1.9),.09,rr(-.8,.8))
		if absf(at.x)<1.3 and i%3: continue
		gem(at,Vector3(rr(.04,.13),rr(.03,.08),rr(.04,.11)),shade_of(Color("53646f")),6,i)

static func _moths(site) -> void:
	var g := preload("res://world/facets.gd").new()
	for s in [-1.,1.]:
		g.tri(Vector3(0,0,-.03),Vector3(s*.055,0,-.035),Vector3(0,0,.015),Color("ecd9ac"))
		g.tri(Vector3(0,0,.0),Vector3(s*.035,0,.035),Vector3(0,0,.03),Color("c6a678"))
	var wings := g.bake(site,"Wings",false)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = wings.mesh
	wings.queue_free()
	many.instance_count = site.lamps.size()*4
	var dice := RandomNumberGenerator.new()
	dice.seed = 88
	for i in many.instance_count:
		many.set_instance_transform(i,Transform3D(Basis.IDENTITY,site.lamps[i/4]))
		many.set_instance_custom_data(i,Color(dice.randf_range(.22,.55),dice.randf_range(1.4,3.2),dice.randf(),0))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/moth.gdshader")
	var item := MultiMeshInstance3D.new()
	item.name = "Moths"
	item.multimesh = many
	item.material_override = mat
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	site.add_child(item)
