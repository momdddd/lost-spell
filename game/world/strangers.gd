extends RefCounted
## Bodies for the events of world/happenings.gd. Forward is local +Z.
const Batch := preload("res://world/facets.gd")

## A witch broom that would rather fly alone. Returns the root.
static func broom(parent: Node3D) -> Node3D:
	var at := Node3D.new()
	parent.add_child(at)
	var g := Batch.new()
	var wood := Color("9a6a42")
	var last := Vector3(0,0,.95)
	for i in range(1,7):
		var next := Vector3(.045*sin(i*2.1),.05*sin(i*1.3),.95-.27*i)
		g.beam(last,next,.032,.034,wood.darkened(.05*(i%3)),6)
		last = next
	# Twigs fan out behind a red ribbon.
	for i in 22:
		var a := i*2.4
		var r := .05+.014*(i%5)
		var root := last+Vector3(cos(a)*r*.6,sin(a)*r*.6,.06)
		g.beam(root,root+Vector3(cos(a)*r*2.6,sin(a)*r*2.6,-.52-.05*(i%4)),.017,.004,Color("d9a65a").darkened(.08*(i%4)),4)
	g.beam(last+Vector3(0,0,.03),last+Vector3(0,0,-.07),.085,.1,Color("c2484c"),8)
	g.beam(last+Vector3(0,0,-.09),last+Vector3(0,0,-.12),.11,.112,Color("ffd27a"),8)
	g.glow = 2.4
	for i in 6: g.gem(last+Vector3(.16*sin(i*2.),.13*cos(i*3.1),-.75-.17*i),Vector3.ONE*(.035-.004*i),Color("ffe48f"),4)
	g.bake(at,"Broom",false)
	return at

## A hedgehog in boots two sizes too big. Returns [root, left boot, right boot].
static func hedgehog(parent: Node3D) -> Array:
	var at := Node3D.new()
	parent.add_child(at)
	var g := Batch.new()
	var coat := Color("6d5442")
	g.gem(Vector3(0,.25,-.02),Vector3(.15,.15,.19),coat,9)
	# Face: a pale cone with a nose.
	g.beam(Vector3(0,.23,.1),Vector3(0,.215,.29),.105,.02,Color("e7c79c"),8)
	g.gem(Vector3(0,.22,.3),Vector3(.024,.022,.022),Color("2a1d22"),6)
	for side in [-1.,1.]:
		g.gem(Vector3(side*.06,.275,.19),Vector3(.018,.022,.014),Color("1d141b"),6)
		g.gem(Vector3(side*.085,.35,.1),Vector3(.032,.038,.014),Color("c99a70"),6)
		g.beam(Vector3(side*.1,.2,.1),Vector3(side*.12,.15,.19),.02,.013,Color("e7c79c"),5)
	for ring in 5:
		for i in 9:
			var a := -1.45+2.9*i/8.
			var out := Vector3(sin(a),cos(a)*.95,-.35-.16*ring).normalized()
			var root := Vector3(0,.25,.07-.055*ring)+out*Vector3(.13,.13,.1)
			g.beam(root,root+out*(.1+.02*((i+ring)%2)),.018,.0,Color("3b2d2b") if (i+ring)%2 else Color("d8bd94"),4)
	# A leaf on the back, the gift.
	g.glow = .9
	g.tri(Vector3(0,.42,-.16),Vector3(.13,.52,-.1),Vector3(.02,.56,.05),Color("ffb347"))
	g.tri(Vector3(0,.42,-.16),Vector3(.02,.56,.05),Vector3(-.11,.53,-.06),Color("ff8f3f"))
	g.tri(Vector3(0,.42,-.16),Vector3(.02,.56,.05),Vector3(.13,.52,-.1),Color("e08a30"))
	g.tri(Vector3(0,.42,-.16),Vector3(-.11,.53,-.06),Vector3(.02,.56,.05),Color("c96f2c"))
	g.bake(at,"Hedgehog",false)
	var result := [at]
	for side in [-1.,1.]:
		g = Batch.new()
		g.beam(Vector3(0,.14,0),Vector3(0,.02,0),.062,.058,Color("b4434a"),8)
		g.beam(Vector3(0,.15,0),Vector3(0,.125,0),.072,.072,Color("f0d9a8"),8)
		g.gem(Vector3(0,.03,.05),Vector3(.062,.04,.1),Color("b4434a"),8)
		g.box(Vector3(0,.0,.035),Vector3(.11,.022,.2),Color("3a2a2a"))
		var boot := g.bake(at,"Boot",false)
		boot.position = Vector3(side*.075,.02,0)
		result.append(boot)
	return result
