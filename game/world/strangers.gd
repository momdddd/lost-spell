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

## A travelling chest with opinions. Returns [root, lid, words].
static func chest(parent: Node3D) -> Array:
	var at := Node3D.new()
	parent.add_child(at)
	var wood := Color("8a5636")
	var brass := Color("e2b355")
	var g := Batch.new()
	g.box(Vector3(0,.3,0),Vector3(.74,.34,.48),wood)
	for i in 3: g.box(Vector3(0,.19+.11*i,.243),Vector3(.72,.012,.008),wood.darkened(.4))
	for side in [-1.,1.]:
		g.box(Vector3(side*.33,.3,0),Vector3(.07,.36,.51),brass)
		# Lion feet, turned out a little.
		for front in [-1.,1.]:
			g.beam(Vector3(side*.29,.15,front*.17),Vector3(side*.32,.04,front*.2),.06,.045,brass.darkened(.15),6)
			g.gem(Vector3(side*.32,.035,front*.22),Vector3(.07,.04,.09),brass,6)
	# The inside is dark, the teeth are not.
	g.box(Vector3(0,.472,0),Vector3(.58,.012,.42),Color("2a1220"))
	for i in 6:
		var x := -.23+.092*i
		g.beam(Vector3(x,.46,.215),Vector3(x,.545,.222),.036,.0,Color("fff3d6"),4)
	g.glow = .5
	# A long tongue hangs over the edge.
	g.box(Vector3(.05,.485,.12),Vector3(.2,.03,.3),Color("e2607c"))
	g.box(Vector3(.05,.4,.27),Vector3(.19,.2,.03),Color("e2607c"))
	g.gem(Vector3(.05,.3,.27),Vector3(.095,.06,.02),Color("e2607c"),8)
	g.bake(at,"Chest")
	var lid := Node3D.new()
	at.add_child(lid)
	lid.position = Vector3(0,.48,-.24)
	g = Batch.new()
	# Half a barrel made of planks.
	for i in 6:
		var a := PI*(i+.5)/6.
		g.box(Vector3(0,.03+.17*sin(a),.24-.225*cos(a)),Vector3(.74,.05,.135),wood.lightened(.05*(i%2)),Basis(Vector3.RIGHT,-(a-PI/2.)))
		for side in [-1.,1.]: g.box(Vector3(side*.33,.035+.18*sin(a),.24-.235*cos(a)),Vector3(.075,.055,.14),brass,Basis(Vector3.RIGHT,-(a-PI/2.)))
	for side in [-1.,1.]: g.gem(Vector3(side*.35,.06,.24),Vector3(.02,.12,.2),wood.darkened(.15),8)
	for i in 5:
		var x := -.19+.095*i
		g.beam(Vector3(x,.035,.45),Vector3(x,-.045,.455),.034,.0,Color("fff3d6"),4)
	g.glow = 1.3
	for side in [-1.,1.]:
		g.gem(Vector3(side*.15,.18,.435),Vector3(.085,.095,.05),Color("fff6de"),9)
	g.glow = 0.
	for side in [-1.,1.]:
		g.gem(Vector3(side*.135,.17,.482),Vector3(.034,.05,.014),Color("2b1b2e"),7)
		g.box(Vector3(side*.16,.285,.43),Vector3(.17,.035,.05),brass.darkened(.25),Basis(Vector3.FORWARD,side*.3))
	g.bake(lid,"Lid")
	var words := Label3D.new()
	at.add_child(words)
	words.font = preload("res://ui/Lora.ttf")
	words.font_size = 46
	words.outline_size = 12
	words.pixel_size = .0036
	words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	words.modulate = Color("fff0ce")
	words.outline_modulate = Color("1b1124")
	words.position.y = 1.25
	at.hide()
	return [at,lid,words]
