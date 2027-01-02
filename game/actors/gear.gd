extends RefCounted
## Won staffs and shoes, grown in code like the rest of the wardrobe. Numbers
## of staffs are TROPHIES 11.. and shoes TROPHIES 14.. in world/journal.gd.
const STAFFS := ["Кривой посох","Посох-метла","Когти Слухача","Месяц на палке"]
const FIRST_SHOE := 3
const SHOES := ["Кривоносы","Ушастые тапки","Жабьи сапоги"]
static var _shoes := {}

static func flat(a: float) -> Vector3:
	return Vector3(sin(a),0,cos(a))

## The top of a staff around the crystal at `c`. The wood ends at `foot`.
## Both the staff in the hand of a model and the one in first person use it.
static func head(g, kind: int, foot: Vector3, c: Vector3, s: float) -> void:
	var up := (c-foot).normalized()
	var x := up.cross(Vector3.BACK).normalized()
	var z := x.cross(up)
	var at := func(a: float, r: float, y: float) -> Vector3:
		return c+(x*cos(a)*r+z*sin(a)*r+up*y)*s
	match kind:
		1:
			# Twigs open like a nest, the crystal sits in the middle.
			for i in 26:
				var a := i*2.4
				var far := .5+.5*((i*7)%5)/4.
				var root := foot+(x*cos(a)+z*sin(a))*.02*s-up*.06*s
				var mid: Vector3 = at.call(a,.07+.035*far,-.07)
				var tip: Vector3 = at.call(a+.25,.095+.055*far,.05+.09*far)
				var tone := Color("d9a65a").darkened(.09*(i%4))
				g.beam(root,mid,.009*s,.008*s,tone,4)
				g.beam(mid,tip,.008*s,.002*s,tone,4)
			g.beam(foot-up*.05*s,foot+up*.02*s,.042*s,.05*s,Color("c2484c"),8)
			g.beam(foot-up*.075*s,foot-up*.05*s,.046*s,.046*s,Color("ffd27a"),8)
			for side in [-1.,1.]: g.rag(foot-up*.04*s+x*.03*side*s,foot-up*.2*s+x*.08*side*s+z*.03*s,z*.018*s,Vector3.ZERO,Color("c2484c"),.01)
		2:
			# Four talons close over the light. Bandage keeps them together.
			var hide := Color("37303f")
			for i in 4:
				var a := i*TAU/4.+.5
				var long := .15 if i else .1
				g.tube([foot,at.call(a,.1,-.1),at.call(a,.125,.01),at.call(a,.055,long)],[Vector2.ONE*.026*s,Vector2.ONE*.024*s,Vector2.ONE*.018*s,Vector2.ONE*.012*s],hide,6,hide.lightened(.08))
				g.beam(at.call(a,.058,long-.005),at.call(a,-.012,long+.055),.013*s,.0,Color("e9dcc0"),5)
				g.gem(at.call(a,.105,-.1),Vector3.ONE*.027*s,hide.lightened(.1),6)
			for i in 5: g.beam(foot+up*(.012*i-.07)*s,foot+up*(.012*i-.06)*s,(.037+.004*(i%2))*s,(.037+.004*(i%2))*s,Color("c9b996").darkened(.08*(i%2)),8)
			g.rag(foot-up*.05*s+x*.035*s,foot-up*.19*s+x*.06*s,z*.014*s,Vector3.ZERO,Color("c9b996"),.01)
		3:
			# A crescent that hugs the crystal, stars hang from its horns.
			g.glow = .35
			var gold := Color("ffd98a")
			var before := []
			for i in 15:
				var t := i/14.
				var a := lerpf(-3.9,.76,t)
				var w := .042*sin(PI*t)+.002
				var mid: Vector3 = c+(x*cos(a)+up*sin(a))*.135*s
				var out := (x*cos(a)+up*sin(a))*w*s
				var thick := z*(.012+.014*sin(PI*t))*s
				var now := [mid+out,mid+thick,mid-out,mid-thick]
				if before:
					for k in 4: g.quad(before[k],before[(k+1)%4],now[(k+1)%4],now[k],gold.darkened(.07*k))
				before = now
			g.beam(foot,c-up*.13*s,.026*s,.03*s,gold,8)
			g.glow = 1.3
			for side in [-1.,1.]:
				var tip: Vector3 = c+(x*side*.72+up*.69)*.135*s
				var drop: Vector3 = tip-Vector3.UP*(.075+.02*side)*s
				g.beam(tip,drop,.003*s,.003*s,gold,3)
				g.gem(drop-Vector3.UP*.018*s,Vector3(.018,.028,.01)*s,Color("fff0b0"),4)
			g.glow = 0.

## One mesh for the left and the right foot, origin as in the GLB models.
static func shoe(kind: int) -> Mesh:
	if _shoes.has(kind): return _shoes[kind]
	var g = load("res://actors/finery.gd").new()
	g.rng.seed = 600+kind
	g.mottle = .05
	match kind:
		0: _witch(g)
		1: _bunny(g)
		2: _toad(g)
	for i in g.colors.size():
		g.colors[i] = g.colors[i].srgb_to_linear()
		g.effects[i] = Vector2.ZERO
	var holder := Node3D.new()
	_shoes[kind] = (g.bake(holder,"Shoe") as MeshInstance3D).mesh
	holder.free()
	return _shoes[kind]

static func _witch(g) -> void:
	var skin := Color("6b3f78")
	# Shaft with a striped stocking, a long toe that curls up.
	g.tube([Vector3(0,-.05,-.05),Vector3(0,.03,-.055),Vector3(0,.1,-.05)],[Vector2(.082,.092),Vector2(.07,.078),Vector2(.088,.09)],skin,10)
	for i in 3: g.beam(Vector3(0,.1+.02*i,-.05),Vector3(0,.12+.02*i,-.05),.082-.003*i,.082-.003*i,Color("f0e4cc") if i%2 else Color("3c2a4a"),10)
	g.tube([Vector3(0,-.062,-.13),Vector3(0,-.055,-.03),Vector3(0,-.06,.1),Vector3(0,-.055,.2),Vector3(0,-.01,.285),Vector3(0,.07,.315),Vector3(0,.115,.275),Vector3(0,.095,.235)],
		[Vector2(.072,.045),Vector2(.092,.062),Vector2(.088,.05),Vector2(.058,.036),Vector2(.036,.028),Vector2(.022,.022),Vector2(.014,.014),Vector2(.006,.006)],skin,10,skin.darkened(.12))
	g.gem(Vector3(0,.088,.228),Vector3.ONE*.024,Color("ffc46a"),8)
	g.box(Vector3(0,-.103,.03),Vector3(.15,.024,.26),Color("2b1c2e"))
	g.box(Vector3(0,-.09,-.1),Vector3(.125,.05,.09),Color("2b1c2e"))
	# Strap and a square buckle.
	g.tube([Vector3(-.094,-.06,.04),Vector3(-.07,-.012,.045),Vector3(0,.004,.05),Vector3(.07,-.012,.045),Vector3(.094,-.06,.04)],[Vector2(.02,.02),Vector2(.02,.018),Vector2(.02,.018),Vector2(.02,.018),Vector2(.02,.02)],Color("2b1c2e"),6)
	for s in [-1.,1.]:
		g.box(Vector3(s*.03,.026,.05),Vector3(.014,.018,.068),Color("ffc46a"))
		g.box(Vector3(0,.026,.05+s*.027),Vector3(.072,.018,.014),Color("ffc46a"))

static func _bunny(g) -> void:
	var fur := Color("efe3e6")
	g.gem(Vector3(0,-.055,.045),Vector3(.125,.075,.175),fur,12)
	g.gem(Vector3(0,-.045,.15),Vector3(.1,.075,.09),fur.lightened(.1),11)
	g.tube([Vector3(0,-.07,-.06),Vector3(0,-.01,-.07),Vector3(0,.045,-.06)],[Vector2(.1,.1),Vector2(.095,.095),Vector2(.1,.1)],fur.darkened(.05),12)
	# A woolly cuff.
	for i in 12: g.gem(Vector3(.092*cos(i*TAU/12.),.055,-.06+.092*sin(i*TAU/12.)),Vector3(.035,.03,.035),Color("f6c5d0"),6,i)
	g.beam(Vector3(0,.05,-.06),Vector3(0,.075,-.06),.085,.08,Color("4b3550"),10)
	# Sleepy face, one ear flops.
	for s in [-1.,1.]:
		g.gem(Vector3(s*.046,-.015,.213),Vector3(.014,.017,.01),Color("1f1620"),7)
		g.gem(Vector3(s*.07,-.045,.208),Vector3(.02,.012,.01),Color("f3a5b4"),6)
		var bend := Vector3(s*.11,.1,.045) if s>0. else Vector3(s*.075,.15,.06)
		var tip := Vector3(s*.2,.04,.03) if s>0. else Vector3(s*.1,.24,.02)
		g.tube([Vector3(s*.045,.01,.1),bend,tip],[Vector2(.03,.02),Vector2(.038,.016),Vector2(.008,.006)],fur,8)
		g.tube([Vector3(s*.05,.03,.116),bend+Vector3(0,0,.012),tip.lerp(bend,.25)+Vector3(0,0,.012)],[Vector2(.012,.008),Vector2(.02,.008),Vector2(.006,.004)],Color("f3a5b4"),6)
	g.gem(Vector3(0,-.04,.235),Vector3(.016,.012,.012),Color("d9607a"),6)
	for s in [-1.,1.]: g.box(Vector3(s*.011,-.066,.228),Vector3(.018,.026,.012),Color("fffdf4"))
	g.gem(Vector3(0,-.02,-.17),Vector3.ONE*.038,Color("ffffff"),7)
	g.gem(Vector3(0,-.1,.045),Vector3(.118,.015,.18),Color("8d6a86"),12)

static func _toad(g) -> void:
	var skin := Color("5d9a3e")
	g.tube([Vector3(0,-.06,-.055),Vector3(0,.03,-.06),Vector3(0,.125,-.055)],[Vector2(.1,.105),Vector2(.088,.092),Vector2(.098,.1)],skin,12)
	g.beam(Vector3(0,.115,-.055),Vector3(0,.145,-.055),.108,.108,Color("c9df7a"),12)
	g.beam(Vector3(0,.1455,-.055),Vector3(0,.146,-.055),.09,.09,Color("26331e"),12)
	g.gem(Vector3(0,-.055,.09),Vector3(.128,.065,.165),skin,12)
	g.gem(Vector3(0,-.075,.1),Vector3(.13,.04,.168),Color("d4e08c"),12)
	# A grin from side to side and eyes on top.
	for i in 9:
		var a := lerpf(-1.25,1.25,i/8.)
		var b := lerpf(-1.25,1.25,(i+1)/8.) if i<8 else 1.25
		if i<8: g.beam(Vector3(.126*sin(a),-.05+.02*absf(sin(a)),.09+.166*cos(a)),Vector3(.126*sin(b),-.05+.02*absf(sin(b)),.09+.166*cos(b)),.007,.007,Color("2f4a24"),4)
	for s in [-1.,1.]:
		g.gem(Vector3(s*.06,.012,.13),Vector3.ONE*.042,skin.lightened(.08),9)
		g.gem(Vector3(s*.062,.022,.148),Vector3.ONE*.033,Color("ffe98a"),9)
		g.box(Vector3(s*.063,.024,.181),Vector3(.034,.009,.006),Color("1c1a14"))
		g.gem(Vector3(s*.02,-.02,.246),Vector3.ONE*.006,Color("2f4a24"),4)
		for k in 3: g.gem(Vector3(s*(.085+.01*(k%2)),.0+.045*k,-.02+.02*k),Vector3.ONE*(.018-.003*k),Color("7fb858"),6)
		# Webbed toes.
		for k in 3: g.gem(Vector3(s*(.05+.035*k),-.1,.235-.05*k),Vector3(.02,.014,.035),skin.lightened(.12),6)
	g.gem(Vector3(0,-.1,.07),Vector3(.125,.015,.18),Color("35512a"),12)
