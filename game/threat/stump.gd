extends Node3D
## The body of the hugger, see threat/hugger.gd for what it does.
## Four roots fold out into legs, two dead branches are arms. With everything
## folded it is a stump like any other, apart from the nest on its head.
## Feet are planted by threat/gait.gd. Forward is local +Z.
const Flesh := preload("res://threat/flesh.gd")
const Gait := preload("res://threat/gait.gd")
const BARK := Color("6b4f3f")
const DARK := Color("43302d")
const WOOD := Color("b08a62")
const MOSS := Color("4f6b3c")
const TAN := Color("e0a560")
const THIGH := .31
const SHIN := .36
const UPPER := .47
const FORE := .5
## How much the body rises when it stands up on its roots.
const TALL := .4
const CORNERS := [Vector2(-1,1),Vector2(1,1),Vector2(-1,-1),Vector2(1,-1)]
enum { STAND, STALK, HUG, SULK }
var gait := Gait.new(4)
var body := Node3D.new()
var legs := []
var toes: Array[Node3D] = []
var arms := []
var hands: Array[Node3D] = []
var eyes: Array[Node3D] = []
var pupils: Array[Node3D] = []
var lids: Array[Node3D] = []
var brows: Array[Node3D] = []
var mouth := Node3D.new()
var blush := Node3D.new()
var nest := Node3D.new()
var chick := Node3D.new()
var clock := 0.
## 1 a plain stump, 0 on its feet.
var still := 1.
var open := 0.
var skin: ShaderMaterial

func _ready() -> void:
	skin = Flesh.skin(Color("9fb58a"),.2)
	gait.beats = [0.,.5,.5,0.]
	gait.swing = .46
	gait.lift = .15
	add_child(body)
	_trunk(body,skin,true)
	_face()
	_nest()
	for i in 4: _leg(i)
	for side in [-1.,1.]: _arm(side)

## Mode is one of the four above. Held are two world points for the hands in
## a hug, otherwise empty. Look is the way to whoever it thinks about.
func animate(dt: float, mode: int, frozen: bool, look: Vector3, held: Array) -> void:
	clock += dt
	var rest := 1. if frozen or mode==STAND else 0.
	# It drops in a blink and gets up slowly.
	still = move_toward(still,rest,dt*(8. if rest>still else 2.8))
	var up := 1.-still*still*(3.-2.*still)
	var hug := mode==HUG
	gait.stride = .95 if mode==STALK else 1.5
	var spread := lerpf(.5,.4,up)
	var homes := []
	for c in CORNERS: homes.append(to_global(Vector3(c.x*spread,0,c.y*spread*.9)))
	gait.move(global_position,homes,dt)
	var beat := gait.phase*TAU
	var pace := clampf(gait.speed/1.6,0.,1.)*up
	body.position = Vector3(.045*sin(beat)*pace,TALL*up+.035*absf(sin(beat))*pace,0)
	match mode:
		HUG: body.rotation = Vector3(.1+.03*sin(clock*5.),0,.07*sin(clock*2.6))
		SULK: body.rotation = Vector3(.2*up,0,.1*sin(beat)*pace)
		_: body.rotation = Vector3(.13*up,.07*sin(beat)*pace,.06*sin(beat)*pace)
	_legs(up,hug)
	_arms(mode,up,beat,pace,held)
	_mood(dt,mode,frozen,look,up)

func _legs(up: float, hug: bool) -> void:
	var back := global_transform.affine_inverse()
	for i in 4:
		var c: Vector2 = CORNERS[i]
		var hip := body.transform*Vector3(c.x*.2,.1,c.y*.18)
		var foot: Vector3 = back*gait.at[i]
		# A hugger dangles and kicks with delight.
		if hug: foot = body.transform*Vector3(c.x*.26,-.36+.07*sin(clock*11.+i*1.9),c.y*.3+.05*cos(clock*11.+i*1.9))
		elif still>0.:
			var flat := Vector3(c.x*.5,0,c.y*.45)
			foot = foot.lerp(flat,still)
			foot.y = maxf(foot.y,0.)
		foot.y += .035
		var far := hip.distance_to(foot)
		if far>THIGH+SHIN: foot = hip+(foot-hip)*(THIGH+SHIN)/far
		var knee := Flesh.joint(hip,foot,THIGH,SHIN,Vector3(c.x,lerpf(.35,.7,up),c.y))
		Flesh.span(legs[i][0],hip,knee,THIGH,Vector3.BACK)
		Flesh.span(legs[i][1],knee,foot,SHIN,Vector3.BACK)
		toes[i].position = foot
		toes[i].rotation.y = atan2(c.x,c.y)

func _arms(mode: int, up: float, beat: float, pace: float, held: Array) -> void:
	var back := global_transform.affine_inverse()
	for i in 2:
		var side := 1. if i else -1.
		var root := body.transform*Vector3(side*.29,.63,.02)
		# Folded they stick up like two dead branches.
		var twig := body.transform*Vector3(side*.5,1.38+.12*i,-.1)
		var wrist: Vector3
		match mode:
			HUG: wrist = back*(held[i] as Vector3) if held.size()==2 else body.transform*Vector3(side*.2,.7,.75)
			SULK: wrist = body.transform*Vector3(side*.19,.52+.02*sin(clock*13.),.45)
			_: wrist = body.transform*Vector3(side*(.44+.05*sin(clock*3.+i*2.)),.6+.06*sin(beat+i*PI)*pace,.78)
		wrist = wrist.lerp(twig,1.-up)
		var reach := root.distance_to(wrist)
		if mode!=HUG and reach>UPPER+FORE: wrist = root+(wrist-root)*(UPPER+FORE)/reach
		var pole := Vector3(side,-.5,-.2).lerp(Vector3(side,-.2,-.6),1.-up)
		# Around a mage the arms get longer, as branches do in fairy tales.
		var long := 1.36 if mode==HUG else 1.
		if mode==HUG: pole = Vector3(side,-.15,.1)
		var elbow := Flesh.joint(root,wrist,UPPER*long,FORE*long,pole)
		Flesh.span(arms[i][0],root,elbow,UPPER,Vector3.BACK)
		Flesh.span(arms[i][1],elbow,wrist,FORE,Vector3.BACK)
		hands[i].position = wrist
		var along := (wrist-elbow).normalized()
		var spin := Basis.looking_at(along,Vector3.UP if absf(along.y)<.95 else Vector3.BACK,true)
		if mode==HUG: spin = spin*Basis(Vector3.UP,-side*(.9+.12*sin(clock*6.+i)))
		elif mode==SULK and up>.5: spin = Basis.looking_at(Vector3(-side*.15,1.,-.1).normalized(),Vector3.BACK,true)
		elif up>.5: spin = spin*Basis(Vector3.RIGHT,-.3+.25*sin(clock*5.+i*1.4))
		hands[i].basis = spin

func _mood(dt: float, mode: int, frozen: bool, look: Vector3, up: float) -> void:
	# A watched stump cannot help peeking with one eye.
	var near := look.length()<9.
	var peek := frozen or mode==STAND
	var moment := fmod(clock,3.6)
	var wide := 0.
	if not peek: wide = [0.,1.,.35,.75][mode]
	open = move_toward(open,wide,dt*(12. if wide<open else 4.))
	var aside := clampf(atan2(look.x,look.z),-.9,.9) if look.length()>.2 else 0.
	for i in 2:
		var side := 1. if i else -1.
		var slit := open
		if peek and near and i==(int(clock/3.6)%2) and moment>2.6 and moment<3.2: slit = maxf(slit,.42)
		if open>.9 and fmod(clock+.05*i,3.1)<.1: slit = .1
		lids[i].rotation.x = lerpf(1.25,-.75,slit)
		lids[i].scale = Vector3.ONE
		pupils[i].visible = slit>.08
		pupils[i].position.x = .03*aside+.006*sin(clock*2.7)
		pupils[i].position.y = .012*sin(clock*1.9) if mode!=SULK else -.022
		pupils[i].scale = Vector3.ONE*(1.25 if mode==HUG else 1.)
		brows[i].position.y = .855+.03*open+(.02 if mode==SULK else 0.)
		brows[i].rotation.z = side*(.42 if mode==SULK else -.1)*up
	var smile: float = [.12,.5,1.,.3][mode]*up
	mouth.scale = Vector3(1.+.25*smile,maxf(.1,smile*(1.+.12*sin(clock*9.)*float(mode==HUG))),1.)
	blush.visible = up>.3 and mode in [HUG,SULK]
	blush.scale = Vector3.ONE*(1.+.08*sin(clock*6.))
	nest.rotation.z = .12*sin(clock*7.)*up*clampf(gait.speed,0.,1.)
	chick.position.y = lerpf(-.1,.03,up)+.012*absf(sin(clock*8.))*up
	chick.rotation.y = .7*sin(clock*1.3)

## Bark, rings and moss. Ordinary stumps of the forest use the same trunk.
static func _trunk(parent: Node3D, mat: ShaderMaterial, alive: bool, variant := 0) -> void:
	var g := Flesh.new()
	g.rng.seed = 21+variant
	var high: float = [.84,.72,.95,.62,.8,.7,.9][variant]
	g.tube([Vector3(0,-.04,0),Vector3(0,.07,0),Vector3(.01,.22,0),Vector3(0,high*.55,.01),Vector3(-.01,high*.85,0),Vector3(0,high,0)],[Vector2(.4,.38),Vector2(.37,.35),Vector2(.315,.3),Vector2(.295,.285),Vector2(.305,.295),Vector2(.315,.3)],BARK,13,DARK)
	# Plates of bark standing off the trunk, torn at the lower end.
	for i in 19:
		var a := i*TAU/19.+.12*sin(i*3.)
		# The face needs a clear forehead.
		var front := alive and cos(a)>.55
		var d := Vector3(sin(a),0,cos(a))
		var top := high*(.97-.1*absf(sin(i*1.9)))
		if front: top = .36
		var low := top-(.2+.2*absf(sin(i*2.7)))
		g.rag(d*.298+Vector3.UP*top,d*.345+Vector3.UP*low,d.cross(Vector3.UP)*(.034+.014*sin(i*5.)),d*.022,BARK.lightened(.08) if i%3 else DARK.lightened(.06))
		if i%2 and not front: g.rag(d*.3+Vector3.UP*(low+.06),d*.375+Vector3.UP*.02,d.cross(Vector3.UP)*.035,d*.01,DARK.lightened(.12))
	# The cut: pale wood with rings and a crack.
	for r in [.285,.22,.155,.09,.035]: g.beam(Vector3.UP*(high-.004),Vector3.UP*(high+.006+.02*(.3-r)),r,r*.97,WOOD if int(r*100)%2 else WOOD.darkened(.2),14)
	for k in 3:
		var d := Vector3(sin(k*2.1+.4),0,cos(k*2.1+.4))
		g.beam(d*.03+Vector3.UP*(high+.014),d*.27+Vector3.UP*(high+.01),.005,.008,DARK,4)
	# Splinters where the tree broke off.
	for k in 7:
		var a := PI+(k-3)*.27
		var d := Vector3(sin(a),0,cos(a))*.27
		g.claw(d+Vector3.UP*(high-.03),d*1.02+Vector3.UP*(high+.07+.13*absf(sin(k*2.3+variant))),Vector3(0,.0,-.01),.05,WOOD.darkened(.12) if k%2 else BARK)
	# Moss on the shoulders, shelf fungi and two small caps.
	for k in 15:
		var a := 1.9+k*.19+variant
		if alive and cos(a)>.3: continue
		var d := Vector3(sin(a),0,cos(a))
		g.gem(d*.3+Vector3.UP*(high-.02-.05*absf(sin(k*1.7))),Vector3(.065,.035,.055)*(.7+.5*absf(sin(k*2.9))),g.shade_of(MOSS),6,k)
	for k in 3:
		var a := -1.75-.28*k+variant*.5
		if alive: a = -1.75-.28*k
		var d := Vector3(sin(a),0,cos(a))
		var at := d*.31+Vector3.UP*(.3+.11*k)
		g.beam(at-Vector3.UP*.012,at+Vector3.UP*.016,.06+.02*(k%2),.075+.02*(k%2),TAN.darkened(.1*k),9)
		g.beam(at-Vector3.UP*.02,at-Vector3.UP*.012,.05,.065,Color("f2dfb8"),9)
	for k in 2:
		var at := Vector3(.19-.3*k,high,-.1)
		g.beam(at,at+Vector3.UP*(.07+.03*k),.012,.009,Color("f2e3c6"),6)
		g.tube([at+Vector3.UP*(.06+.03*k),at+Vector3.UP*(.075+.03*k),at+Vector3.UP*(.11+.03*k)],[Vector2.ONE*.018,Vector2.ONE*.042,Vector2.ONE*.008],TAN,8)
	g.grow(parent,"Trunk",mat)

## A stump that is nothing but a stump.
static func plain(parent: Node3D, variant: int) -> Node3D:
	var at := Node3D.new()
	parent.add_child(at)
	var mat := Flesh.skin(Color("9fb58a"),.2)
	_trunk(at,mat,false,variant)
	var g := Flesh.new()
	g.rng.seed = variant
	for c in CORNERS:
		var d := Vector3(c.x,0,c.y*.9).rotated(Vector3.UP,.3*sin(variant*2.+c.x))
		g.tube([d*.2+Vector3.UP*.13,d*.36+Vector3.UP*.2,d*.5+Vector3.UP*.07,d*.62-Vector3.UP*.03],[Vector2.ONE*.09,Vector2.ONE*.075,Vector2.ONE*.055,Vector2.ONE*.02],BARK,7,DARK)
	for side in [-1.,1.]:
		if variant%3==0 and side>0.: continue
		var tip := Vector3(side*.5,1.1+.16*sin(variant*3.+side),-.1)
		g.tube([Vector3(side*.27,.58,0),Vector3(side*.43,.72,-.03),tip],[Vector2.ONE*.05,Vector2.ONE*.036,Vector2.ONE*.01],BARK,6,DARK)
		g.tube([Vector3(side*.44,.76,-.03),Vector3(side*.57,.9,.03),Vector3(side*.6,1.02,.05)],[Vector2.ONE*.022,Vector2.ONE*.014,Vector2.ONE*.004],BARK,5)
	g.grow(at,"Roots",mat)
	return at

func _face() -> void:
	for side in [-1.,1.]:
		# A knot in the bark with an eye inside.
		var eye := Node3D.new()
		body.add_child(eye)
		eye.position = Vector3(side*.125,.67,.262)
		eye.rotation.y = side*.3
		var g := Flesh.new()
		g.rng.seed = 3
		for k in 12:
			var a := k*TAU/12.
			var b := (k+1)*TAU/12.
			g.beam(Vector3(cos(a)*.098,sin(a)*.1,.012),Vector3(cos(b)*.098,sin(b)*.1,.012),.027,.027,g.shade_of(DARK.lightened(.1)),6)
		g.grow(eye,"Knot",skin,false)
		g = Flesh.new()
		g.mottle = .02
		g.glow = .7
		g.tube([Vector3(0,-.086,0),Vector3(0,-.056,0),Vector3.ZERO,Vector3(0,.056,0),Vector3(0,.086,0)],[Vector2(.01,.01),Vector2(.064,.05),Vector2(.084,.066),Vector2(.064,.05),Vector2(.01,.01)],Color("fff3cf"),12)
		g.bake(eye,"Eye",false)
		eyes.append(eye)
		var pupil := Node3D.new()
		eye.add_child(pupil)
		pupil.position.z = .06
		g = Flesh.new()
		g.glow = .5
		g.gem(Vector3(0,0,-.008),Vector3(.047,.052,.02),Color("69a84f"),9)
		g.glow = 0.
		g.gem(Vector3(0,0,.004),Vector3(.029,.034,.016),Color("1b1712"),9)
		g.glow = 2.
		g.gem(Vector3(-.012,.016,.018),Vector3(.01,.011,.005),Color.WHITE,5)
		g.gem(Vector3(.011,-.012,.018),Vector3(.005,.006,.004),Color.WHITE,5)
		g.bake(pupil,"Pupil",false)
		pupils.append(pupil)
		var lid := Node3D.new()
		eye.add_child(lid)
		g = Flesh.new()
		for i in 5:
			for k in 8:
				var a0 := PI*i/5.
				var a1 := PI*(i+1)/5.
				var b0 := PI*k/8.-PI/2.
				var b1 := PI*(k+1)/8.-PI/2.
				var at := func(a: float,b: float): return Vector3(sin(b)*.094,cos(b)*sin(a)*.094,cos(b)*cos(a)*.084)
				g.quad(at.call(a0,b0),at.call(a0,b1),at.call(a1,b1),at.call(a1,b0),g.shade_of(BARK))
		g.grow(lid,"Lid",skin,false)
		lids.append(lid)
		# Mossy eyebrows say most of what it feels.
		var brow := Node3D.new()
		body.add_child(brow)
		brow.position = Vector3(side*.13,.855,.285)
		g = Flesh.new()
		g.rng.seed = 8
		for k in 6: g.gem(Vector3((k-2.5)*.032,.012*sin(k*1.2),0),Vector3(.027,.024,.026),g.shade_of(MOSS),6,k)
		for k in 5: g.rag(Vector3((k-2)*.035,-.01,.01),Vector3((k-2)*.04,-.05-.01*(k%2),.02),Vector3(.011,0,0),Vector3.ZERO,MOSS.lightened(.1),.002)
		g.grow(brow,"Brow",skin,false)
		brows.append(brow)
	# A nose: the stub of a branch.
	var g := Flesh.new()
	g.tube([Vector3(0,.59,.27),Vector3(.006,.585,.35),Vector3(.0,.57,.4)],[Vector2.ONE*.048,Vector2.ONE*.04,Vector2.ONE*.036],BARK,8,DARK)
	g.beam(Vector3(0,.571,.396),Vector3(-.001,.569,.406),.033,.031,WOOD,8)
	g.beam(Vector3(0,.57,.4),Vector3(-.001,.5685,.409),.014,.013,WOOD.darkened(.25),7)
	g.grow(body,"Nose",skin,false)
	body.add_child(mouth)
	mouth.position = Vector3(0,.46,.29)
	g = Flesh.new()
	g.mottle = .04
	# A wide smile, a tongue like a leaf and three pegs for teeth.
	for k in 8:
		var a := -.95+k*.2375
		var b := a+.2375
		var p := Vector3(sin(a)*.15,-.05*cos(a*1.2)-.015+.055*absf(sin(a)),.016*cos(a))
		var q := Vector3(sin(b)*.15,-.05*cos(b*1.2)-.015+.055*absf(sin(b)),.016*cos(b))
		var t := Vector3(p.x,.05+.02*absf(sin(a)),p.z)
		var u := Vector3(q.x,.05+.02*absf(sin(b)),q.z)
		g.quad(p,q,u,t,Color("2b1514"))
		g.beam(p,q,.016,.016,g.shade_of(DARK),5)
		g.beam(t,u,.016,.016,g.shade_of(DARK),5)
	g.glow = .25
	g.gem(Vector3(.01,-.03,.02),Vector3(.06,.02,.012),Color("d9747d"),8)
	g.glow = .1
	for k in 3: g.box(Vector3(-.055+.05*k,.032,.024),Vector3(.026,.034+.008*(k%2),.014),Color("f1dfb4"),Basis(Vector3.BACK,.12*(k-1)))
	g.grow(mouth,"Smile",skin,false)
	body.add_child(blush)
	g = Flesh.new()
	g.glow = .45
	for side in [-1.,1.]: g.gem(Vector3(side*.215,.56,.225),Vector3(.045,.03,.02),Color("f08a7c"),8)
	g.bake(blush,"Blush",false)

func _nest() -> void:
	body.add_child(nest)
	nest.position = Vector3(.04,.86,.03)
	var g := Flesh.new()
	g.rng.seed = 6
	for k in 34:
		var a := k*.77
		var r := .13+.02*sin(k*2.)
		var d := Vector3(sin(a),0,cos(a))
		var s := d.cross(Vector3.UP)
		var y := .012+.014*(k%5)
		g.beam(d*r-s*.085+Vector3.UP*y,d*(r+.012)+s*.085+Vector3.UP*(y+.02*sin(k)),.007,.005,g.shade_of(TAN if k%3 else BARK.lightened(.2)),4)
	g.beam(Vector3.ZERO,Vector3.UP*.02,.13,.12,DARK,10)
	g.gem(Vector3(-.06,.05,.04),Vector3(.035,.046,.035),Color("bfe3de"),8)
	g.grow(nest,"Nest",skin,false)
	# Somebody lives here and is used to the travelling.
	nest.add_child(chick)
	g = Flesh.new()
	g.glow = .12
	g.gem(Vector3(.03,.05,0),Vector3(.045,.045,.05),Color("f2cf6b"),8)
	g.gem(Vector3(.03,.1,.018),Vector3(.034,.033,.034),Color("f7dc86"),8)
	g.claw(Vector3(.03,.095,.045),Vector3(.03,.088,.078),Vector3.ZERO,.011,Color("e58a3a"))
	for side in [-1.,1.]: g.gem(Vector3(.03+side*.017,.107,.045),Vector3(.006,.007,.005),Color("201a1c"),5)
	for k in 3: g.rag(Vector3(.03,.125,.01),Vector3(.02+.01*k,.165,0),Vector3(.006,0,0),Vector3.ZERO,Color("f7dc86"),.003)
	g.grow(chick,"Chick",skin,false)

func _root(w: float, l: float, number: int) -> Node3D:
	var bone := Node3D.new()
	add_child(bone)
	var g := Flesh.new()
	g.rng.seed = number
	g.tube([Vector3(0,.03,0),Vector3(.008,-l*.3,0),Vector3(-.008,-l*.7,.006),Vector3(0,-l-.02,0)],[Vector2.ONE*w*1.1,Vector2.ONE*w*.9,Vector2.ONE*w*.86,Vector2.ONE*w*.74],BARK,7,DARK)
	for k in 5:
		var a := k*2.4+number
		var d := Vector3(sin(a),0,cos(a))
		g.rag(d*w*.9+Vector3.DOWN*l*(.1+.13*k),d*w*1.35+Vector3.DOWN*l*(.35+.13*k),d.cross(Vector3.UP)*.02,d*.006,BARK.lightened(.08))
	g.gem(Vector3(0,-.01,0),Vector3.ONE*w*1.2,g.shade_of(DARK.lightened(.08)),7)
	g.grow(bone,"Root",skin)
	return bone

func _leg(i: int) -> void:
	legs.append([_root(.08,THIGH,i),_root(.06,SHIN,i+4)])
	var toe := Node3D.new()
	add_child(toe)
	var g := Flesh.new()
	g.rng.seed = i
	for k in 4:
		var a: float = [-.75,-.1,.6,2.7][k]
		var d := Vector3(sin(a),0,cos(a))
		var l: float = [.15,.19,.15,.09][k]
		g.tube([Vector3.UP*.01,d*l*.5+Vector3.UP*.012,d*l-Vector3.UP*.03],[Vector2.ONE*.05,Vector2.ONE*.032,Vector2.ONE*.008],BARK,6,DARK)
	g.grow(toe,"Toes",skin)
	toes.append(toe)

func _arm(side: float) -> void:
	arms.append([_root(.05,UPPER,int(side)+10),_root(.04,FORE,int(side)+14)])
	var hand := Node3D.new()
	add_child(hand)
	var g := Flesh.new()
	g.rng.seed = int(side)+3
	for k in 4:
		var a: float = [-.5,-.08,.34,side*-1.25][k]
		var d := Vector3(sin(a),.0,cos(a))
		var l: float = [.17,.2,.17,.12][k]
		g.tube([Vector3.ZERO,d*l*.55+Vector3.UP*.018,d*l-Vector3.UP*.012],[Vector2.ONE*.03,Vector2.ONE*.018,Vector2.ONE*.006],BARK,6,DARK)
	# The last leaf of the year.
	if side>0.: g.rag(Vector3(.02,.01,.1),Vector3(.1,.06,.17),Vector3(.02,0,-.03),Vector3(0,.02,0),Color("c8703a"),.004)
	g.grow(hand,"Twigs",skin)
	hands.append(hand)
