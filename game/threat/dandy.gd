extends Node3D
## The body of the courtier, see threat/courtier.gd for what he does. A heron
## in a tailcoat: knees that bend backwards, a bucket for a hat and two big
## white gloves, which are the first thing seen in the dark. He asks with the
## same poses a mage answers with. Forward is local +Z.
const Flesh := preload("res://threat/flesh.gd")
const Gait := preload("res://threat/gait.gd")
const COAT := Color("6a2f3d")
const LINING := Color("35202c")
const VEST := Color("c9963f")
const STRIPE := Color("d9cba6")
const TROUSERS := Color("3b3a4d")
const SKIN := Color("b99a7c")
const MOSS := Color("6f8a4b")
const GLOVE := Color("fff2d8")
const TIN := Color("8c9a9d")
const BOOT := Color("4a2c26")
const HIP := 1.1
const THIGH := .6
const SHIN := .64
const UPPER := .54
const FORE := .58
const NECK := .33
enum { AWAY, COME, ASK, BOW, HUFF, GO }
## When the gloves meet, in seconds of the huff.
const CLAPS := [.6,1.5,2.4]
var gait := Gait.new(2)
var body := Node3D.new()
var head := Node3D.new()
var bucket := Node3D.new()
var frog := Node3D.new()
var tails: Array[Node3D] = []
var legs := []
var boots: Array[Node3D] = []
var arms := []
var neck := []
var hands: Array[Node3D] = []
var index: Array[Node3D] = []
var rest: Array[Node3D] = []
var brows: Array[Node3D] = []
var lids: Array[Node3D] = []
var moustache := Node3D.new()
var skin: ShaderMaterial
var clock := 0.
var age := 0.
var _mode := AWAY
var _ask := 0
## Where the hands are now, in the space of the body.
var wrists := [Vector3(-.32,-.4,.1),Vector3(.32,-.4,.1)]
var points := [Vector3.DOWN,Vector3.DOWN]
var curl := [0.,0.]
var lean := 0.
var sink := 0.
var lifted := 0.
var turned := Vector3.ZERO
## Set when a wrong gesture was shown: he shakes his head until it is over.
var no := 0.

func _ready() -> void:
	skin = Flesh.skin(Color("c9a6a0"),.22)
	gait.beats = [0.,.5]
	gait.swing = .5
	gait.lift = .34
	gait.stride = 1.5
	add_child(body)
	_trunk()
	_head()
	for side in [-1.,1.]:
		_leg(side)
		_arm(side)

func animate(dt: float, mode: int, ask: int, frozen: bool, look: Vector3) -> void:
	if mode!=_mode or ask!=_ask and mode==ASK:
		_mode = mode
		_ask = ask
		age = 0.
	if frozen:
		_limbs()
		return
	clock += dt
	age += dt
	no = maxf(0.,no-dt)
	var homes := []
	for s in [-1.,1.]: homes.append(to_global(Vector3(s*.15,0,.02)))
	gait.move(global_position,homes,dt)
	var pace := clampf(gait.speed/2.4,0.,1.)
	var beat := gait.phase*TAU
	var bow := 0.
	if mode==BOW: bow = smoothstep(0.,.55,age)*(1.-smoothstep(1.25,1.75,age))
	var dance := mode==ASK and ask==6
	var low := .13 if mode==ASK and ask==2 else 0.
	lean = lerpf(lean,1.05*bow+(.1*pace if mode!=COME else .16*pace),1.-exp(-dt*14.))
	sink = lerpf(sink,low,1.-exp(-dt*9.))
	var hop := absf(sin(clock*7.5))*.07 if dance else 0.
	body.position = Vector3(.05*sin(clock*3.75) if dance else 0.,HIP-sink-.1*bow+hop+.05*absf(sin(beat))*pace+.008*sin(clock*2.1),-.22*bow)
	body.rotation = Vector3(lean,0.,(.09*sin(clock*3.75) if dance else 0.)+.045*sin(beat)*pace)
	_gesture(dt,mode,ask)
	_look(dt,mode,ask,look,pace,bow)
	_limbs()

## Hands travel to the next pose within a quarter of a second.
func _gesture(dt: float, mode: int, ask: int) -> void:
	# On the way they hang without a twitch. That is the frightening part.
	var goal := [Vector3(-.34,-.44,.1),Vector3(.34,-.44,.1)]
	var aim := [Vector3(0,-1,.12),Vector3(0,-1,.12)]
	var fist := [.15,.15]
	var wave := sin(clock*9.)
	match mode:
		ASK:
			goal[0] = Vector3(-.17,.1,.24)
			aim[0] = Vector3(.9,.1,.2)
			match ask:
				1:
					goal[1] = Vector3(.56+.15*wave,1.2,.16)
					aim[1] = Vector3(.5*wave,1,.05)
				2:
					goal[1] = Vector3(.05,.8,.43)
					aim[1] = Vector3(-.06,1,-.08)
					fist[1] = 1.
				3:
					goal[1] = Vector3(.3,.56,1.02+.04*sin(clock*4.))
					aim[1] = Vector3(-.05,.04,1)
					fist[1] = 1.
				4:
					goal[1] = Vector3(.34,.92,.1)
					aim[1] = Vector3(-.25,1,.15)
				6:
					goal[0] = Vector3(-.86,.55-.3*sin(clock*7.5),.2)
					goal[1] = Vector3(.86,.55+.3*sin(clock*7.5),.2)
					aim = [Vector3(-.8,.7,.1),Vector3(.8,.7,.1)]
		BOW:
			# The right hand sweeps, the left one takes off the bucket.
			var up := smoothstep(.1,.5,age)*(1.-smoothstep(1.35,1.75,age))
			goal[0] = Vector3(-.3,-.1,.2).lerp(Vector3(-.3,1.28,.2),up)
			aim[0] = Vector3(.5,1.,.1)
			goal[1] = Vector3(.3,.1,.2).lerp(Vector3(.85,.35,.35),up)
			aim[1] = Vector3(1,.1,.3)
		HUFF:
			var gap := .42
			for c: float in CLAPS: gap = minf(gap,.045+2.2*absf(age-c))
			goal = [Vector3(-gap,1.42,.3),Vector3(gap,1.42,.3)]
			aim = [Vector3(.1,1,.2),Vector3(-.1,1,.2)]
		GO:
			var beat := gait.phase*TAU
			goal = [Vector3(-.34,-.3,.18+.22*sin(beat)),Vector3(.34,-.3,.18-.22*sin(beat))]
	var quick := 1.-exp(-dt*(26. if mode==HUFF else 13.))
	for i in 2:
		wrists[i] = (wrists[i] as Vector3).lerp(goal[i],quick)
		points[i] = (points[i] as Vector3).lerp((aim[i] as Vector3).normalized(),quick)
		curl[i] = lerpf(curl[i],fist[i],quick)

func _look(dt: float, mode: int, ask: int, look: Vector3, pace: float, bow: float) -> void:
	var aside := clampf(atan2(look.x,look.z),-.8,.8) if look.length()>.3 and mode!=GO else 0.
	var tilt := 0.
	match mode:
		ASK: tilt = [0.,-.1,.12,0.,-.42,0.,.16*sin(clock*7.5)][ask]
		HUFF: tilt = .06*sin(clock*21.)
	if no>0.: aside += .5*sin(no*15.)
	# The head comes a moment after the body, like that of a wading bird.
	turned = turned.lerp(Vector3(-lean*.55+.1*bow+.1*sin(gait.phase*TAU*2.)*pace,aside,tilt),1.-exp(-dt*6.5))
	head.position = Vector3(0,.98-.05*bow,.2+.05*sin(gait.phase*TAU*2.)*pace)
	head.rotation = turned
	lifted = lerpf(lifted,smoothstep(.15,.5,age)*(1.-smoothstep(1.35,1.75,age)) if mode==BOW else 0.,1.-exp(-dt*18.))
	bucket.position = Vector3(-.05*lifted,.15+.4*lifted-(.06 if mode==HUFF else 0.),-.02)
	bucket.rotation = Vector3(-.12-.3*lifted,0,.14+.3*lifted)
	frog.visible = lifted>.05
	# The tenant bows as well, slightly late.
	var late := smoothstep(.45,.75,age)*(1.-smoothstep(1.,1.25,age)) if mode==BOW else 0.
	frog.rotation.x = .8*late
	var cross := mode==HUFF or no>0.
	for i in 2:
		var side := 1. if i else -1.
		brows[i].rotation.z = lerpf(brows[i].rotation.z,side*(.5 if cross else -.22),1.-exp(-dt*10.))
		var shut := .95 if fmod(clock+.03*i,3.7)<.11 or bow>.5 else .0
		lids[i].rotation.x = -1.3+1.5*shut
	moustache.rotation.z = .05*sin(clock*2.3)+(.1*sin(clock*24.) if mode==HUFF else 0.)
	for i in 2:
		tails[i].rotation.x = .1+.35*pace+.1*sin(clock*3.+i)+.16*sin(gait.phase*TAU+i*PI)*pace-lean*.8
		tails[i].rotation.z = (i*2-1)*.05

func _limbs() -> void:
	var back := global_transform.affine_inverse()
	for i in 2:
		var side := 1. if i else -1.
		var hip := body.transform*Vector3(side*.11,-.03,0)
		var foot: Vector3 = back*gait.at[i]+Vector3.UP*.085
		var far := hip.distance_to(foot)
		if far>THIGH+SHIN-.01: foot = hip+(foot-hip)*(THIGH+SHIN-.01)/far
		var knee := Flesh.joint(hip,foot,THIGH,SHIN,Vector3(side*.12,0,-1))
		Flesh.span(legs[i][0],hip,knee,THIGH,Vector3.BACK)
		Flesh.span(legs[i][1],knee,foot,SHIN,Vector3.BACK)
		boots[i].position = foot
		boots[i].rotation.x = clampf((foot.y-.1)*1.3,0.,.7)
		var shoulder := body.transform*Vector3(side*.25,.5,.02)
		var wrist := body.transform*(wrists[i] as Vector3)
		var reach := shoulder.distance_to(wrist)
		if reach>UPPER+FORE-.01: wrist = shoulder+(wrist-shoulder)*(UPPER+FORE-.01)/reach
		var elbow := Flesh.joint(shoulder,wrist,UPPER,FORE,Vector3(side,-.55,-.5))
		Flesh.span(arms[i][0],shoulder,elbow,UPPER,Vector3.BACK)
		Flesh.span(arms[i][1],elbow,wrist,FORE,Vector3.BACK)
		hands[i].position = wrist
		var dir: Vector3 = (body.basis*(points[i] as Vector3)).normalized()
		hands[i].basis = Basis.looking_at(dir,Vector3.UP if absf(dir.y)<.8 else Vector3.BACK if dir.y<0. else Vector3.FORWARD,true)
		rest[i].rotation.x = 2.5*curl[i]
		index[i].rotation.x = .1
	# An S of two bones from the collar to the chin.
	var low := Vector3(0,.6,.03)
	var high := head.position+Vector3(0,-.13,-.02)
	var bend := Flesh.joint(low,high,NECK,NECK,Vector3(0,0,-1))
	Flesh.span(neck[0],low,bend,NECK,Vector3.BACK)
	Flesh.span(neck[1],bend,high,NECK,Vector3.BACK)

func _bone(parent: Node3D, w: float, l: float, tint: Color, second := Color.TRANSPARENT, extra := Callable()) -> Node3D:
	var bone := Node3D.new()
	parent.add_child(bone)
	var g := Flesh.new()
	g.rng.seed = int(l*1000)
	g.mottle = .08
	g.tube([Vector3(0,.02,0),Vector3(0,-l*.25,0),Vector3(0,-l*.6,0),Vector3(0,-l-.01,0)],[Vector2.ONE*w,Vector2.ONE*w*1.08,Vector2.ONE*w*.82,Vector2.ONE*w*.74],tint,9,second)
	g.gem(Vector3.ZERO,Vector3.ONE*w*1.1,tint,8)
	if extra.is_valid(): extra.call(g)
	g.grow(bone,"Bone",skin)
	return bone

func _trunk() -> void:
	var g := Flesh.new()
	g.rng.seed = 41
	g.mottle = .09
	# A pear in a tailcoat.
	g.tube([Vector3(0,-.12,0),Vector3(0,.0,.01),Vector3(0,.16,.02),Vector3(0,.34,.01),Vector3(0,.5,0),Vector3(0,.6,.01),Vector3(0,.65,.01)],[Vector2(.17,.15),Vector2(.27,.235),Vector2(.285,.25),Vector2(.25,.205),Vector2(.245,.175),Vector2(.16,.13),Vector2(.1,.095)],COAT,14,COAT.darkened(.1))
	# The waistcoat bulges out between the lapels.
	g.tube([Vector3(0,-.06,.12),Vector3(0,.08,.165),Vector3(0,.26,.15),Vector3(0,.46,.1)],[Vector2(.1,.1),Vector2(.17,.14),Vector2(.14,.11),Vector2(.07,.075)],VEST,11,VEST.darkened(.12))
	for s in [-1.,1.]:
		g.rag(Vector3(s*.09,.55,.13),Vector3(s*.19,.12,.25),Vector3(.045,0,-.02*s),Vector3(0,0,.03),LINING.lightened(.12))
		g.gem(Vector3(s*.235,.53,0),Vector3(.085,.06,.09),COAT.lightened(.07),8)
	# Acorn buttons and a watch chain that lost its watch.
	g.glow = .12
	for k in 4: g.gem(Vector3(0,.01+.1*k,.302-.014*k-.03*float(k==3)),Vector3(.018,.018,.012),Color("f0cf85"),7)
	for k in 9:
		var t := k/8.
		g.gem(Vector3(.02+.14*t,.14-.05*sin(t*PI),.305-.07*t),Vector3.ONE*.008,Color("f0cf85"),5)
	g.glow = 0.
	# A bow tie made of two leaves, a toadstool in the buttonhole.
	for s in [-1.,1.]: g.rag(Vector3(0,.6,.12),Vector3(s*.15,.62+.02*s,.13),Vector3(0,.045,0),Vector3(0,0,.03),Color("c8703a"))
	g.gem(Vector3(0,.6,.135),Vector3(.022,.026,.02),Color("8b4a2c"),7)
	g.beam(Vector3(-.17,.4,.17),Vector3(-.175,.45,.19),.008,.007,GLOVE,5)
	g.tube([Vector3(-.175,.44,.19),Vector3(-.176,.455,.19),Vector3(-.177,.48,.19)],[Vector2.ONE*.012,Vector2.ONE*.032,Vector2.ONE*.006],Color("d1483f"),8)
	# Patches: an elegant coat that has lived in a forest.
	for k in 5: g.rag(Vector3(.2*sin(k*1.9+2.),.3-.07*k,-.2),Vector3(.22*sin(k*1.9+2.),.2-.07*k,-.235),Vector3(.035,0,0),Vector3.ZERO,MOSS.darkened(.1*k))
	g.grow(body,"Coat",skin)
	for s in [-1.,1.]:
		var tail := Node3D.new()
		body.add_child(tail)
		tail.position = Vector3(s*.11,.02,-.17)
		g = Flesh.new()
		g.rng.seed = 5
		g.mottle = .07
		g.rag(Vector3.ZERO,Vector3(s*.05,-.76,-.1),Vector3(.115,0,0),Vector3(0,0,-.07),COAT)
		g.rag(Vector3(0,0,.012),Vector3(s*.05,-.74,-.085),Vector3(.1,0,0),Vector3(0,0,-.07),LINING)
		g.grow(tail,"Tail",skin)
		tails.append(tail)
	for i in 2: neck.append(_bone(body,.058,NECK,SKIN,SKIN.darkened(.12)))

func _head() -> void:
	body.add_child(head)
	var g := Flesh.new()
	g.rng.seed = 13
	g.mottle = .07
	g.tube([Vector3(0,-.17,.0),Vector3(0,-.12,.02),Vector3(0,-.02,.02),Vector3(0,.09,0),Vector3(0,.17,-.01)],[Vector2(.05,.05),Vector2(.11,.115),Vector2(.15,.145),Vector2(.14,.135),Vector2(.07,.07)],SKIN,11)
	# A nose to look down along.
	g.tube([Vector3(0,.03,.14),Vector3(0,.0,.24),Vector3(0,-.05,.36),Vector3(0,-.085,.43)],[Vector2(.034,.04),Vector2(.036,.036),Vector2(.027,.027),Vector2(.014,.012)],SKIN.lightened(.06),8)
	for s in [-1.,1.]:
		g.claw(Vector3(s*.14,.0,-.01),Vector3(s*.27,.09,-.05),Vector3(s*.01,.02,0),.045,SKIN.darkened(.06))
		g.gem(Vector3(s*.095,-.055,.105),Vector3(.035,.026,.03),Color("d98a72"),7)
	g.grow(head,"Head",skin)
	for s in [-1.,1.]:
		var eye := Node3D.new()
		head.add_child(eye)
		eye.position = Vector3(s*.068,.045,.125)
		g = Flesh.new()
		g.mottle = 0.
		g.glow = .5
		g.gem(Vector3.ZERO,Vector3(.036,.04,.026),Color("fff6da"),10)
		g.glow = 0.
		g.gem(Vector3(-s*.004,-.004,.02),Vector3(.014,.018,.01),Color("20151c"),8)
		g.glow = 1.6
		g.gem(Vector3(.005,.008,.029),Vector3.ONE*.004,Color.WHITE,5)
		g.bake(eye,"Eye",false)
		var lid := Node3D.new()
		eye.add_child(lid)
		g = Flesh.new()
		g.mottle = .03
		g.tube([Vector3(-.044,0,.006),Vector3(-.02,.008,.032),Vector3(.02,.008,.032),Vector3(.044,0,.006)],[Vector2(.02,.008),Vector2(.034,.01),Vector2(.034,.01),Vector2(.02,.008)],SKIN.darkened(.1),6)
		g.grow(lid,"Lid",skin,false)
		lids.append(lid)
		var brow := Node3D.new()
		head.add_child(brow)
		brow.position = Vector3(s*.068,.108,.13)
		g = Flesh.new()
		for k in 4: g.gem(Vector3((k-1.5)*.022,.004*sin(k*2.),.006),Vector3(.019,.014,.016),g.shade_of(MOSS.darkened(.1)),6,k)
		g.grow(brow,"Brow",skin,false)
		brows.append(brow)
	# The monocle shines, so the dark shows two gloves and a ring.
	g = Flesh.new()
	g.glow = 1.1
	g.hoop(Vector3(.068,.045,.165),.058,.011,Color("ffd98a"),0.,TAU,18)
	g.glow = .3
	for k in 7:
		var t := k/6.
		g.gem(Vector3(.126+.02*t,.03-.2*t,.15-.09*t),Vector3.ONE*.006,Color("f0cf85"),5)
	g.bake(head,"Monocle",false)
	head.add_child(moustache)
	moustache.position = Vector3(0,-.065,.16)
	g = Flesh.new()
	g.rng.seed = 2
	for s in [-1.,1.]:
		for k in 5: g.rag(Vector3(s*(.012+.02*k),.006-.004*k,.02-.008*k),Vector3(s*(.1+.045*k),-.085+.035*k,-.005),Vector3(0,.022,.006),Vector3(0,-.02,.03),MOSS.lightened(.05*(k%3)))
		g.claw(Vector3(s*.16,-.01,.0),Vector3(s*.26,.07,-.02),Vector3(s*.02,-.03,0),.02,MOSS.darkened(.08))
	g.grow(moustache,"Moustache",skin,false)
	head.add_child(bucket)
	g = Flesh.new()
	g.rng.seed = 7
	g.mottle = .07
	# An upturned bucket with a handle and a hole that whistles.
	g.beam(Vector3(0,-.02,0),Vector3(0,.26,0),.205,.15,TIN,14)
	for y in [.01,.2]: g.beam(Vector3(0,y-.012,0),Vector3(0,y+.012,0),.212-.2*y,.21-.2*y,TIN.darkened(.3),14)
	g.hoop(Vector3(0,.0,.02),.215,.008,TIN.darkened(.35),PI*1.05,PI*1.95,14)
	g.gem(Vector3(.09,.13,.155),Vector3(.022,.028,.012),Color("1d2428"),6)
	g.rag(Vector3(-.1,.06,.165),Vector3(-.06,.17,.145),Vector3(.03,0,.0),Vector3.ZERO,Color("b0603a"))
	for k in 3: g.rag(Vector3(.17,.05,-.06),Vector3(.3+.04*k,.24-.07*k,-.12),Vector3(0,.02,.02),Vector3(.02,.02,0),[MOSS,Color("c8703a"),MOSS.lightened(.15)][k])
	g.grow(bucket,"Bucket",skin)
	head.add_child(frog)
	frog.position = Vector3(0,.18,0)
	g = Flesh.new()
	g.mottle = .05
	g.glow = .1
	g.gem(Vector3(0,.03,0),Vector3(.075,.05,.075),Color("7fb04f"),9)
	g.gem(Vector3(0,.08,.03),Vector3(.06,.04,.05),Color("8fc15c"),9)
	for s in [-1.,1.]:
		g.gem(Vector3(s*.032,.115,.045),Vector3(.018,.02,.018),Color("8fc15c"),7)
		g.gem(Vector3(s*.034,.118,.06),Vector3(.009,.011,.006),Color("231c14"),6)
		g.gem(Vector3(s*.07,.012,.05),Vector3(.028,.014,.035),Color("6f9c45"),6)
	g.gem(Vector3(0,.05,.06),Vector3(.035,.022,.02),Color("e6e7a8"),7)
	g.grow(frog,"Frog",skin,false)

func _leg(side: float) -> void:
	var a := _bone(self,.082,THIGH,TROUSERS,STRIPE.darkened(.25))
	var b := _bone(self,.056,SHIN,TROUSERS.darkened(.1),STRIPE.darkened(.35))
	legs.append([a,b])
	var boot := Node3D.new()
	add_child(boot)
	var g := Flesh.new()
	g.rng.seed = 9
	g.mottle = .08
	g.tube([Vector3(0,.12,-.01),Vector3(0,.03,-.01),Vector3(0,-.03,.0)],[Vector2(.062,.066),Vector2(.06,.064),Vector2(.062,.08)],BOOT,9)
	g.tube([Vector3(0,-.035,-.09),Vector3(0,-.03,.03),Vector3(0,-.045,.15),Vector3(0,-.02,.25),Vector3(0,.055,.3)],[Vector2(.05,.045),Vector2(.066,.058),Vector2(.06,.038),Vector2(.034,.026),Vector2(.012,.012)],BOOT.lightened(.08),9)
	g.claw(Vector3(0,.05,.298),Vector3(0,.12,.24),Vector3(0,.02,.02),.014,Color("f0cf85"))
	g.box(Vector3(0,-.07,-.07),Vector3(.09,.05,.07),LINING)
	g.beam(Vector3(0,.1,-.01),Vector3(0,.135,-.01),.07,.076,STRIPE,9)
	for k in 3: g.gem(Vector3(side*.062,.02+.035*k,.02),Vector3(.008,.01,.01),Color("f0cf85"),5)
	g.grow(boot,"Boot",skin)
	boots.append(boot)

func _arm(side: float) -> void:
	var a := _bone(self,.066,UPPER,COAT)
	var b := _bone(self,.05,FORE,COAT.darkened(.06),Color.TRANSPARENT,func(g):
		g.beam(Vector3(0,-FORE+.1,0),Vector3(0,-FORE-.0,0),.058,.07,VEST,9)
		g.beam(Vector3(0,-FORE-.0,0),Vector3(0,-FORE-.03,0),.056,.06,GLOVE,9))
	arms.append([a,b])
	var hand := Node3D.new()
	add_child(hand)
	var g := Flesh.new()
	g.mottle = .03
	g.glow = .3
	g.tube([Vector3(0,0,-.03),Vector3(0,0,.03),Vector3(0,0,.1),Vector3(0,0,.14)],[Vector2(.045,.04),Vector2(.07,.038),Vector2(.072,.034),Vector2(.06,.028)],GLOVE,9)
	g.tube([Vector3(-side*.05,0,.03),Vector3(-side*.105,.01,.08),Vector3(-side*.115,.01,.14)],[Vector2.ONE*.026,Vector2.ONE*.022,Vector2.ONE*.018],GLOVE,7)
	for k in 3: g.beam(Vector3((k-1)*.03,.036,.03),Vector3((k-1)*.03,.033,.1),.005,.005,GLOVE.darkened(.35),4)
	g.bake(hand,"Glove",false)
	hands.append(hand)
	var first := Node3D.new()
	hand.add_child(first)
	first.position = Vector3(-side*.048,0,.13)
	g = Flesh.new()
	g.mottle = .03
	g.glow = .34
	g.tube([Vector3.ZERO,Vector3(0,.006,.08),Vector3(0,0,.17),Vector3(0,0,.19)],[Vector2.ONE*.023,Vector2.ONE*.02,Vector2.ONE*.018,Vector2.ONE*.008],GLOVE,7)
	g.bake(first,"Index",false)
	index.append(first)
	var others := Node3D.new()
	hand.add_child(others)
	others.position = Vector3(side*.016,0,.13)
	g = Flesh.new()
	g.mottle = .03
	g.glow = .3
	for k in 3:
		var l: float = [.18,.165,.13][k]
		var x := side*(-.016+.042*k)
		g.tube([Vector3(x,0,0),Vector3(x*1.15,.006,l*.5),Vector3(x*1.25,0,l*.9),Vector3(x*1.25,0,l)],[Vector2.ONE*.023,Vector2.ONE*.02,Vector2.ONE*.017,Vector2.ONE*.008],GLOVE,7)
	g.bake(others,"Fingers",false)
	rest.append(others)
