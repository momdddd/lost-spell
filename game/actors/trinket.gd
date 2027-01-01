extends RefCounted
## Things to wear on the hood. Numbers match TROPHIES in world/journal.gd.
## Origin sits at the base of the hood, +Z is the direction of the face.
const Batch := preload("res://world/facets.gd")
const COUNT := 8

static func build(kind: int, parent: Node3D) -> Node3D:
	var at := Node3D.new()
	at.name = "Trinket"
	parent.add_child(at)
	var g := Batch.new()
	match kind:
		1: _feather(g)
		2: _bell(g)
		3: _mushroom(g)
		4: _crown(g)
		5: _fireflies(g)
		6: _ears(g)
		7: _lily(g)
	if kind>0: g.bake(at,"Piece",false)
	return at

static func _feather(g: Batch) -> void:
	var root := Vector3(-.33,.06,.2)
	var tip := root+Vector3(-.2,.62,-.12)
	g.beam(root,tip,.012,.004,Color("fff0d0"),5)
	for i in 9:
		var t := .2+.085*i
		var p := root.lerp(tip,t)
		var w := .11*sin(PI*(t-.1))+.03
		for side in [-1.,1.]:
			g.tri(p,p+Vector3(side*w,.1,.02*side),p+Vector3(-.02,.1,0),Color("3f7f9c") if i<6 else Color("ffcf7d"))
			g.tri(p,p+Vector3(-.02,.1,0),p+Vector3(side*w,.1,.02*side),Color("2d5f7e") if i<6 else Color("e8a857"))
	g.gem(root,Vector3(.035,.035,.035),Color("ffc067"),7)

static func _bell(g: Batch) -> void:
	var p := Vector3(0,-.16,.4)
	for side in [-1.,1.]:
		g.tri(p+Vector3(0,.05,0),p+Vector3(side*.15,.11,0),p+Vector3(side*.13,-.01,0),Color("c2484c"))
		g.tri(p+Vector3(0,.05,0),p+Vector3(side*.13,-.01,0),p+Vector3(side*.15,.11,0),Color("8f2f3a"))
	g.glow = .25
	g.beam(p+Vector3.UP*.03,p-Vector3.UP*.05,.025,.065,Color("ffc458"),9)
	g.beam(p-Vector3.UP*.05,p-Vector3.UP*.07,.078,.074,Color("ffdb86"),9)
	g.gem(p-Vector3.UP*.085,Vector3(.022,.026,.022),Color("5d4030"),6)

static func _mushroom(g: Batch) -> void:
	for m in [[Vector3(-.33,.15,.2),1.25],[Vector3(-.27,.36,.19),.8]]:
		var p: Vector3 = m[0]
		var k: float = m[1]
		g.beam(p,p+Vector3.UP*.12*k,.035*k,.03*k,Color("f2dcb4"),7)
		g.beam(p+Vector3.UP*.1*k,p+Vector3.UP*.13*k,.12*k,.13*k,Color("f2dcb4"),9)
		g.beam(p+Vector3.UP*.13*k,p+Vector3.UP*.21*k,.13*k,.05*k,Color("c8463f"),9)
		for i in 5:
			var d := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/5.)
			g.gem(p+Vector3.UP*.17*k+d*.092*k,Vector3.ONE*.021*k,Color("fff0d2"),5)

static func _crown(g: Batch) -> void:
	g.glow = .35
	var silver := Color("cfe6ff")
	for i in 11:
		var a := TAU*i/11.
		var b := TAU*(i+1)/11.
		var p := Vector3(sin(a)*.48,.1,cos(a)*.34)
		var q := Vector3(sin(b)*.48,.1,cos(b)*.34)
		var top := (p+q)*.5*1.06+Vector3.UP*(.16 if i%2 else .1)
		g.quad(p,q,q+Vector3.UP*.05,p+Vector3.UP*.05,silver)
		g.quad(q,p,p+Vector3.UP*.05,q+Vector3.UP*.05,Color("7f98c4"))
		g.tri(p+Vector3.UP*.05,q+Vector3.UP*.05,top,silver)
		g.tri(q+Vector3.UP*.05,p+Vector3.UP*.05,top,Color("7f98c4"))
	g.glow = 1.6
	# A crescent over the brow.
	for i in 8:
		var a := -2.1+.525*i
		var b := a+.525
		var c := Vector3(0,.3,.44)
		var outer := [Vector3(cos(a),sin(a),0)*.1,Vector3(cos(b),sin(b),0)*.1]
		var inner := [Vector3(cos(a)*.072+.035*(1.-absf(a)/2.2),sin(a)*.082,0),Vector3(cos(b)*.072+.035*(1.-absf(b)/2.2),sin(b)*.082,0)]
		g.quad(c+inner[0],c+outer[0],c+outer[1],c+inner[1],Color("fff3c4"))
		g.quad(c+outer[0],c+inner[0],c+inner[1],c+outer[1],Color("fff3c4"))

static func _fireflies(g: Batch) -> void:
	for i in 7:
		var a := i*TAU/7.
		var p := Vector3(sin(a)*.62,.16+.2*sin(i*2.3),cos(a)*.62)
		g.glow = 2.6
		g.gem(p,Vector3(.026,.034,.026),Color("e6ff8a"),6)
		g.glow = .6
		for side in [-1.,1.]:
			g.tri(p,p+Vector3(side*.06,.05,.02),p+Vector3(side*.05,.01,-.02),Color("d6fff2"))
			g.tri(p,p+Vector3(side*.05,.01,-.02),p+Vector3(side*.06,.05,.02),Color("d6fff2"))

## A water lily with a small frog that has no intention of leaving.
static func _lily(g: Batch) -> void:
	var c := Vector3(-.24,.3,.24)
	for i in 9:
		if i==7: continue
		var a := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/9.)*.23
		var b := Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/9.)*.23
		g.tri(c,c+b,c+a,Color("5f9a55") if i%2 else Color("4c8549"))
		g.tri(c,c+a,c+b,Color("35603c"))
	for ring in 2:
		for i in 7:
			var d := Vector3.RIGHT.rotated(Vector3.UP,(i+.5*ring)*TAU/7.)
			var s := d.cross(Vector3.UP)*(.045-.012*ring)
			var root := c+Vector3.UP*.02
			var mid := root+d*(.09-.03*ring)+Vector3.UP*(.03+.03*ring)
			var tip := root+d*(.16-.06*ring)+Vector3.UP*(.09+.05*ring)
			var tone := Color("ffe3ee") if ring else Color("f5b6cf")
			for face in [[root,mid-s,mid+s],[mid-s,tip,mid+s]]:
				g.tri(face[0],face[1],face[2],tone)
				g.tri(face[0],face[2],face[1],tone.darkened(.12))
	g.glow = .9
	g.gem(c+Vector3.UP*.05,Vector3(.03,.03,.03),Color("ffd862"),7)
	g.glow = 0.
	var f := c+Vector3(.17,.045,.06)
	g.gem(f,Vector3(.055,.042,.06),Color("7fbf4f"),8)
	g.gem(f+Vector3(0,.02,.045),Vector3(.045,.03,.035),Color("94d05e"),8)
	for side in [-1.,1.]:
		g.gem(f+Vector3(side*.026,.05,.05),Vector3.ONE*.017,Color("fff6c8"),6)
		g.gem(f+Vector3(side*.027,.052,.064),Vector3.ONE*.008,Color("1a1620"),5)
		g.gem(f+Vector3(side*.055,-.015,-.01),Vector3(.022,.03,.04),Color("6aa743"),6)

static func _ears(g: Batch) -> void:
	for side in [-1.,1.]:
		var root := Vector3(side*(.3 if side<0. else .36),.16,.1)
		var tip := root+Vector3(side*.34,.42,-.02)
		var across := Vector3(side*.12,.1,0)*Vector3(-1,1,1)
		var mid := root.lerp(tip,.5)
		for face in 2:
			var back := Vector3(0,0,-.02*face)
			var tone := Color("a05a48") if face==0 else Color("2a2834")
			for strip in [[root,mid+across,mid+Vector3(0,0,-.05)],[mid+across,tip,mid+Vector3(0,0,-.05)],[mid-across,root,mid+Vector3(0,0,-.05)],[tip,mid-across,mid+Vector3(0,0,-.05)]]:
				g.tri(strip[0]+back,strip[1]+back,strip[2]+back,tone)
				g.tri(strip[1]+back,strip[0]+back,strip[2]+back,tone)
		g.hoop(mid+across*.9,.035,.01,Color("c88857"),0.,TAU,10)
