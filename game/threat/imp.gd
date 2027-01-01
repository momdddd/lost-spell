extends Node3D
## The body of the forest thief, see threat/thief.gd for what it does.
## Shaggy, hooded in a mushroom cap, in two odd sneakers that are not its own.
## Feet are planted by threat/gait.gd. Forward is local +Z.
const Flesh := preload("res://threat/flesh.gd")
const Gait := preload("res://threat/gait.gd")
const FUR := Color("7a5443")
const DARK := Color("533a35")
const PALE := Color("e6c199")
const CAP := Color("c0453f")
const CREAM := Color("f5dfba")
const THIGH := .2
const SHIN := .2
const UPPER := .25
const FORE := .25
enum { HIDE, SNEAK, CARRY, FLEE }
var gait := Gait.new(2)
var body := Node3D.new()
var head := Node3D.new()
var cap := Node3D.new()
var bones := []
var shoes: Array[Node3D] = []
var hands: Array[Node3D] = []
var ears: Array[Node3D] = []
var eyes: Array[Node3D] = []
var pupils: Array[Node3D] = []
var lids: Array[Node3D] = []
var jaw := Node3D.new()
var sack := Node3D.new()
var tail: Array[Node3D] = []
var scarf: Array[Node3D] = []
var clock := 0.
var skin: ShaderMaterial
var bounce := Vector2.ZERO
var was_height := 0.

func _ready() -> void:
	skin = Flesh.skin(Color("d8b98a"),.26)
	gait.beats = [0.,.5]
	add_child(body)
	body.add_child(head)
	head.position = Vector3(0,.36,.05)
	_build_body()
	_build_head()
	for side in [-1.,1.]: _build_limbs(side)

## Everything visible moves here. Look is the way to whatever it watches.
func animate(dt: float, mode: int, look: Vector3) -> void:
	clock += dt
	gait.stride = [.7,.78,1.15,1.6][mode]
	gait.swing = [.5,.46,.55,.62][mode]
	gait.lift = [.06,.13,.1,.17][mode]
	var wide := .12 if mode==SNEAK else .1
	gait.move(global_position,[to_global(Vector3(-wide,0,.02)),to_global(Vector3(wide,0,.02))],dt)
	var beat := gait.phase*TAU
	var pace := clampf(gait.speed/1.5,0.,1.)
	# Tiptoe with a low back, stagger under the loot, or bolt leaning forward.
	var low: float = [0.,-.06,-.03,-.01][mode]
	var height: float = .4+low+[.01,.03,.035,.06][mode]*absf(sin(beat))*pace
	body.position = Vector3(.03*sin(beat)*pace,height,0)
	body.rotation = Vector3([0.,.34,-.1,.42][mode],.14*sin(beat)*pace,[.05,.07,.15,.1][mode]*sin(beat)*pace)
	# Soft parts lag behind the hips.
	var push := clampf((height-was_height)/maxf(dt,.001),-2.,2.)
	was_height = height
	bounce.y += (-bounce.x*190.-bounce.y*13.-push*16.)*minf(dt,.03)
	bounce.x = clampf(bounce.x+bounce.y*minf(dt,.03),-.16,.16)
	head.rotation.x = -body.rotation.x*.85+([0.,.1,-.22,0.][mode] as float)+.05*sin(beat*2.)*pace
	var aside := clampf(atan2(look.x,look.z),-1.,1.) if look.length()>.1 else 0.
	head.rotation.y = lerp_angle(head.rotation.y,aside*(.8 if mode!=FLEE else .25)+.1*sin(clock*1.7),1.-exp(-dt*8.))
	head.rotation.z = .08*sin(clock*2.3)
	cap.rotation.x = -.32+bounce.x*1.2
	cap.scale = Vector3(1.-bounce.x*.5,1.+bounce.x*1.3,1.-bounce.x*.5)
	sack.scale = Vector3(1.-bounce.x*.8,1.+bounce.x*1.6,1.-bounce.x*.8)
	sack.rotation.z = .16*sin(beat+.8)*pace
	for i in 2:
		var side := 1. if i else -1.
		ears[i].rotation.z = -side*[.5,.05,.55,1.05][mode]-side*bounce.x*3.
		ears[i].rotation.y = side*[.2,-.35,.1,.8][mode]+.12*sin(clock*3.1+i*2.)
		var blink := 1. if fmod(clock+.06*i,2.7)<.11 else 0.
		lids[i].rotation.x = lerpf([-.2,.15,-.45,-.95][mode],1.2,blink)
		pupils[i].scale = Vector3.ONE*([1.,1.15,1.,.62][mode]+.06*sin(clock*13.)*float(mode==FLEE))
		pupils[i].position.x = .022*clampf(aside-head.rotation.y,-1.,1.)+.008*sin(clock*2.1)
	jaw.rotation.x = [.0,.06,.3,.62][mode]+(.16*absf(sin(clock*17.)) if mode!=SNEAK else 0.)
	for i in tail.size(): tail[i].rotation = Vector3([.1,.2,.05,-.14][mode]+.07*sin(beat*2.-i*.9)*pace,.24*sin(clock*(3.+4.*pace)-i*.8),0)
	for i in scarf.size(): scarf[i].rotation = Vector3(clampf(gait.speed*.13,0.,.75)+.16*sin(clock*9.-i*1.1)*(.3+pace),0,.14*sin(clock*5.-i))
	_limbs(mode,beat,pace)

func _limbs(mode: int, beat: float, pace: float) -> void:
	var back := global_transform.affine_inverse()
	for i in 2:
		var side := 1. if i else -1.
		var foot: Vector3 = back*gait.at[i]
		var up: float = sin(PI*gait.air[i])
		var hip := body.transform*Vector3(side*.1,-.05,0)
		var ankle := foot+Vector3(0,.085,-.045-.03*up)
		var far := hip.distance_to(ankle)
		if far>THIGH+SHIN: ankle = hip+(ankle-hip)*(THIGH+SHIN)/far
		var knee := Flesh.joint(hip,ankle,THIGH,SHIN,Vector3(side*.55,.1,1.))
		Flesh.span(bones[i][0],hip,knee,THIGH,Vector3.BACK)
		Flesh.span(bones[i][1],knee,ankle,SHIN,Vector3.BACK)
		shoes[i].position = ankle
		# Tiptoe: the sneaker tips forward before it touches the ground.
		shoes[i].rotation = Vector3((.75 if mode==SNEAK else .5)*up,side*.2,0)
		var root := body.transform*Vector3(side*.19,.2,.02)
		var swing := sin(beat+(0. if i else PI))*pace
		var wrist: Vector3
		match mode:
			SNEAK: wrist = Vector3(side*(.13+.02*sin(clock*6.+i)),.52+.03*sin(clock*7.+i*2.),.37+.05*swing)
			CARRY: wrist = Vector3(side*.17,1.,.06+.03*swing)
			FLEE: wrist = Vector3(side*(.4+.07*sin(clock*23.+i)),.83+.16*sin(clock*21.+i*2.4),.08)
			_: wrist = Vector3(side*.28,.3,.1+.12*swing)
		var reach := root.distance_to(wrist)
		if reach>UPPER+FORE: wrist = root+(wrist-root)*(UPPER+FORE)/reach
		var elbow := Flesh.joint(root,wrist,UPPER,FORE,Vector3(side*.9,-.5,-.5))
		Flesh.span(bones[i][2],root,elbow,UPPER,Vector3.BACK)
		Flesh.span(bones[i][3],elbow,wrist,FORE,Vector3.BACK)
		hands[i].position = wrist
		match mode:
			SNEAK: hands[i].rotation = Vector3(.3+.25*sin(clock*9.+i*2.),-side*.4,0)
			CARRY: hands[i].rotation = Vector3(-1.5,0,side*.35)
			FLEE: hands[i].rotation = Vector3(-1.2+.6*sin(clock*25.+i),0,-side*.5)
			_: hands[i].rotation = Vector3(1.2,0,0)

func _tufts(g: Flesh, center: Vector3, half: Vector3, rows: int, length: float, front: float) -> void:
	# Fur in overlapping locks, left out on the belly.
	for row in rows:
		var v := lerpf(.8,-.7,float(row)/maxi(1,rows-1))
		var number := 11
		for i in number:
			var a := TAU*(i+.5*(row%2))/number
			if cos(a)>front and v<.55: continue
			var out := Vector3(sin(a)*sqrt(1.-v*v),v,cos(a)*sqrt(1.-v*v))
			var root := center+out*half*.97
			var tip := root+out*length*.55+Vector3.DOWN*length
			g.rag(root,tip,Vector3(cos(a),0,-sin(a))*length*.42,out*length*.14,[FUR,DARK,FUR.lightened(.1)][(i+row)%3],.002)

func _build_body() -> void:
	var g := Flesh.new()
	g.rng.seed = 5
	g.tube([Vector3(0,-.14,0),Vector3(0,-.07,.01),Vector3(0,.05,.02),Vector3(0,.17,.01),Vector3(0,.28,.02),Vector3(0,.33,.03)],[Vector2(.09,.08),Vector2(.19,.17),Vector2(.225,.2),Vector2(.2,.175),Vector2(.135,.12),Vector2(.08,.08)],FUR,11,DARK)
	g.gem(Vector3(0,.05,.13),Vector3(.15,.17,.13),PALE,9)
	g.gem(Vector3(0,.02,.258),Vector3(.014,.014,.01),DARK,5)
	_tufts(g,Vector3(0,.07,.0),Vector3(.225,.24,.2),5,.1,.45)
	# Strap of the sack.
	for i in 8:
		var t := i/8.
		var n := (i+1)/8.
		var p := Vector3(lerpf(-.17,.2,t),lerpf(.25,-.03,t),.2*sin(PI*(.18+.64*t))+.03)
		var q := Vector3(lerpf(-.17,.2,n),lerpf(.25,-.03,n),.2*sin(PI*(.18+.64*n))+.03)
		g.beam(p,q,.022,.022,g.shade_of(Color("6d5233")),5)
	g.grow(body,"Body",skin)
	# A striped scarf with a loose end.
	g = Flesh.new()
	for i in 12:
		var a := TAU*i/12.
		var b := TAU*(i+1)/12.
		g.beam(Vector3(sin(a)*.135,.3+.012*(i%2),cos(a)*.125+.03),Vector3(sin(b)*.135,.3+.012*((i+1)%2),cos(b)*.125+.03),.042,.042,Color("3f7f78") if i%2 else Color("e2b04f"),6)
	g.grow(body,"Scarf",skin)
	var at: Node3D = body
	for i in 4:
		var link := Node3D.new()
		at.add_child(link)
		link.position = Vector3(-.11,.3,-.08) if i==0 else Vector3(0,-.085,0)
		g = Flesh.new()
		g.box(Vector3(0,-.042,0),Vector3(.075-.004*i,.09,.018),Color("3f7f78") if i%2 else Color("e2b04f"))
		if i==3: for k in 4: g.beam(Vector3(-.026+.017*k,-.085,0),Vector3(-.03+.02*k,-.125,0),.007,.004,CREAM,4)
		g.grow(link,"ScarfEnd",skin)
		scarf.append(link)
		at = link
	# A bushy tail of four links.
	at = body
	for i in 4:
		var link := Node3D.new()
		at.add_child(link)
		link.position = Vector3(0,-.06,-.16) if i==0 else Vector3(0,.045,-.085)
		g = Flesh.new()
		g.rng.seed = i
		var w: float = [.045,.075,.085,.055][i]
		g.tube([Vector3.ZERO,Vector3(0,.02,-.045),Vector3(0,.045,-.095)],[Vector2(w*.8,w*.8),Vector2(w,w),Vector2(w*.7,w*.7)],FUR if i<3 else CREAM,7,DARK if i<3 else PALE)
		for k in 7:
			var a := TAU*k/7.
			var out := Vector3(sin(a),cos(a),0)
			g.rag(out*w*.85+Vector3(0,.01,-.01),out*w*1.5+Vector3(0,.05,-.13),Vector3(cos(a),-sin(a),0)*.03,out*.012,FUR.lightened(.08) if i<3 else CREAM,.002)
		g.grow(link,"Tail",skin)
		tail.append(link)
		at = link
	# The sack with stolen things sticking out.
	body.add_child(sack)
	sack.position = Vector3(.03,.13,-.22)
	g = Flesh.new()
	g.rng.seed = 9
	var cloth := Color("8a7746")
	g.tube([Vector3(0,-.2,0),Vector3(0,-.13,-.02),Vector3(0,.0,-.03),Vector3(0,.12,-.01),Vector3(0,.19,0),Vector3(0,.25,0)],[Vector2(.08,.07),Vector2(.17,.14),Vector2(.19,.16),Vector2(.12,.1),Vector2(.045,.045),Vector2(.09,.08)],cloth,9,cloth.darkened(.2))
	g.hoop(Vector3(0,.19,.0),.06,.03,Color("c9a25a"),0.,TAU,10,false)
	for patch in [[Vector3(.07,-.03,-.175),Color("4f8379")],[Vector3(-.08,.03,-.16),Color("a9504a")]]:
		g.box(patch[0],Vector3(.1,.09,.02),patch[1],Basis(Vector3.UP,-patch[0].x*3.))
		for k in 4: g.beam(patch[0]+Vector3(-.055+.037*k,.05,-.012),patch[0]+Vector3(-.05+.037*k,.03,-.016),.005,.005,CREAM,4)
	g.beam(Vector3(.02,.2,0),Vector3(.11,.4,-.03),.012,.012,Color("b98a52"),5)
	g.gem(Vector3(.125,.43,-.035),Vector3(.035,.05,.02),Color("b98a52"),7)
	g.beam(Vector3(-.03,.22,.01),Vector3(-.06,.3,.01),.032,.03,Color("7fb7a6"),7)
	g.beam(Vector3(-.06,.3,.01),Vector3(-.072,.34,.01),.014,.014,Color("7fb7a6"),6)
	g.grow(sack,"Sack",skin)

func _build_head() -> void:
	var g := Flesh.new()
	g.rng.seed = 11
	g.tube([Vector3(0,-.07,0),Vector3(0,0,.01),Vector3(0,.1,.015),Vector3(0,.2,0),Vector3(0,.27,-.03)],[Vector2(.1,.09),Vector2(.185,.155),Vector2(.2,.165),Vector2(.17,.15),Vector2(.08,.08)],FUR,11,DARK)
	_tufts(g,Vector3(0,.08,-.01),Vector3(.195,.17,.165),3,.085,.1)
	# Cheeks, a long snout and a wet nose.
	for side in [-1.,1.]:
		g.gem(Vector3(side*.085,.005,.13),Vector3(.075,.065,.07),g.shade_of(PALE),8)
		for i in 3: g.beam(Vector3(side*.1,.012-.016*i,.185),Vector3(side*(.27+.02*i),.05-.045*i,.17),.0045,.001,CREAM,4)
		g.rag(Vector3(side*.15,.0,.07),Vector3(side*.24,-.1,.07),Vector3(.0,.035,.02),Vector3(side*.01,0,.01),FUR.lightened(.1))
	g.tube([Vector3(0,.045,.12),Vector3(0,.035,.2),Vector3(0,.03,.25)],[Vector2(.065,.055),Vector2(.045,.04),Vector2(.03,.028)],PALE,8)
	g.gem(Vector3(0,.045,.265),Vector3(.042,.033,.036),Color("3a2029"),8)
	g.gem(Vector3(-.012,.06,.285),Vector3(.01,.007,.01),Color("d9b7b7"),5)
	# Two crooked buck teeth.
	g.box(Vector3(-.019,-.035,.2),Vector3(.034,.06,.014),Color("fff4d8"),Basis(Vector3.BACK,.07))
	g.box(Vector3(.019,-.03,.2),Vector3(.032,.05,.014),Color("f4e4bd"),Basis(Vector3.BACK,-.09))
	g.grow(head,"Head",skin)
	head.add_child(jaw)
	jaw.position = Vector3(0,-.02,.07)
	g = Flesh.new()
	g.tube([Vector3(0,-.01,0),Vector3(0,-.03,.07),Vector3(0,-.025,.13)],[Vector2(.09,.03),Vector2(.07,.028),Vector2(.03,.018)],PALE,8)
	g.gem(Vector3(0,-.002,.06),Vector3(.055,.012,.055),Color("8e2f42"),7)
	g.gem(Vector3(.008,.008,.08),Vector3(.03,.012,.045),Color("df7380"),7)
	g.grow(jaw,"Chin",skin)
	for side in [-1.,1.]:
		var ear := Node3D.new()
		head.add_child(ear)
		ear.position = Vector3(side*.165,.12,-.01)
		g = Flesh.new()
		g.rng.seed = 2
		var rim := []
		for i in 6:
			var t := i/5.
			var w := .025+.075*sin(PI*pow(t,.7))
			rim.append([Vector3(side*.34*t,w-.03*t,0),Vector3(side*.34*t,-.02*t,-.035*sin(PI*t)),Vector3(side*.34*t,-w-.03*t,.012)])
		for i in 5:
			for half in 2:
				var a: Vector3 = rim[i][half]
				var b: Vector3 = rim[i][half+1]
				var c: Vector3 = rim[i+1][half+1]
				var d: Vector3 = rim[i+1][half]
				g.quad(a,b,c,d,g.shade_of(Color("d98f7c")))
				var off := Vector3.FORWARD*.014
				g.quad(b+off,a+off,d+off,c+off,g.shade_of(FUR))
		for k in 3: g.rag(Vector3(side*(.03+.03*k),0,.01),Vector3(side*(.1+.04*k),.02-.03*k,.035),Vector3(0,.014,0),Vector3(0,0,.01),CREAM,.002)
		g.beam(Vector3(side*.3,-.04,.005),Vector3(side*.3,-.07,.005),.016,.016,Color("e8b457"),7)
		g.grow(ear,"Ear",skin)
		ears.append(ear)
		# Eyeball, iris and a heavy lid, each on its own.
		var eye := Node3D.new()
		head.add_child(eye)
		eye.position = Vector3(side*.085,.115,.125)
		g = Flesh.new()
		g.mottle = .02
		g.glow = .75
		g.tube([Vector3(0,-.085,0),Vector3(0,-.055,0),Vector3.ZERO,Vector3(0,.055,0),Vector3(0,.085,0)],[Vector2(.01,.01),Vector2(.066,.056),Vector2(.084,.072),Vector2(.066,.056),Vector2(.01,.01)],Color("fff0b4"),12)
		g.bake(eye,"Eye",false)
		eyes.append(eye)
		var pupil := Node3D.new()
		eye.add_child(pupil)
		pupil.position.z = .066
		g = Flesh.new()
		g.glow = .5
		g.gem(Vector3(-side*.012,0,-.008),Vector3(.046,.052,.02),Color("d98a2e"),9)
		g.glow = 0.
		g.gem(Vector3(-side*.012,0,.004),Vector3(.026,.038,.016),Color("1c1018"),8)
		g.glow = 2.
		g.gem(Vector3(-side*.012-.012,.016,.018),Vector3(.008,.01,.005),Color.WHITE,5)
		g.bake(pupil,"Pupil",false)
		pupils.append(pupil)
		var lid := Node3D.new()
		eye.add_child(lid)
		g = Flesh.new()
		for i in 4:
			for k in 8:
				var a0 := PI*i/8.
				var a1 := PI*(i+1)/8.
				var b0 := PI*k/8.-PI/2.
				var b1 := PI*(k+1)/8.-PI/2.
				var at := func(a: float,b: float): return Vector3(sin(b)*.092,cos(b)*sin(a)*.096,cos(b)*cos(a)*.082)
				g.quad(at.call(a0,b0),at.call(a0,b1),at.call(a1,b1),at.call(a1,b0),g.shade_of(DARK))
		g.grow(lid,"Lid",skin,false)
		lids.append(lid)
	# The mushroom cap sits on the back of the head, gills underneath.
	head.add_child(cap)
	cap.position = Vector3(0,.2,-.05)
	g = Flesh.new()
	g.rng.seed = 4
	g.tube([Vector3(0,-.02,0),Vector3(0,.02,0),Vector3(0,.06,0),Vector3(0,.15,0),Vector3(0,.23,0),Vector3(0,.275,-.01)],[Vector2(.1,.1),Vector2(.31,.3),Vector2(.33,.32),Vector2(.27,.26),Vector2(.14,.14),Vector2(.03,.03)],CAP,14,CAP.lightened(.08))
	for i in 22:
		var a := TAU*i/22.
		var d := Vector3(sin(a),0,cos(a))
		g.quad(d*.1+Vector3.DOWN*.025,d*.305+Vector3.UP*.018,d*.3+Vector3.DOWN*.012,d*.12+Vector3.DOWN*.055,CREAM if i%2 else CREAM.darkened(.18))
	for i in 9:
		var a := i*2.4
		var y: float = [.07,.12,.18,.09,.2,.14,.08,.17,.11][i]
		var r := lerpf(.325,.13,clampf((y-.05)/.19,0.,1.))
		g.gem(Vector3(sin(a)*r,y,cos(a)*r),Vector3(.045,.03,.045)*(1.1-.35*float(i%3)/2.),Color("ffeccb"),7)
	g.claw(Vector3(.02,.26,-.01),Vector3(.06,.4,-.03),Vector3(-.02,.01,0),.012,Color("5e8a52"))
	g.rag(Vector3(.05,.36,-.02),Vector3(.15,.42,-.02),Vector3(0,.03,.012),Vector3(0,.02,0),Color("7fae62"),.01)
	g.grow(cap,"Cap",skin)

func _build_limbs(side: float) -> void:
	var set := []
	for part in 4:
		var bone := Node3D.new()
		add_child(bone)
		var l: float = [THIGH,SHIN,UPPER,FORE][part]
		var w: float = [.066,.048,.045,.038][part]
		var g := Flesh.new()
		g.rng.seed = part
		g.tube([Vector3(0,.02,0),Vector3(0,-l*.3,0),Vector3(0,-l*.75,0),Vector3(0,-l-.01,0)],[Vector2(w*.8,w*.8),Vector2(w*1.1,w*1.15),Vector2(w*.8,w*.8),Vector2(w*.7,w*.7)],FUR,7,DARK)
		for i in 6:
			var a := i*2.4
			var out := Vector3(sin(a),0,cos(a))
			g.rag(out*w*.8+Vector3.DOWN*l*(.05+.1*i),out*w*1.7+Vector3.DOWN*l*(.4+.1*i),Vector3(cos(a),0,-sin(a))*.026,out*.01,FUR.lightened(.06),.001)
		if part==1:
			# Striped socks, of course not a pair.
			for k in 3: g.beam(Vector3.DOWN*l*(.55+.15*k),Vector3.DOWN*l*(.7+.15*k),.043,.043,(CREAM if k%2 else Color("d9654f")) if side<0. else (Color("e2b04f") if k%2 else Color("4a6fa0")),8)
		g.grow(bone,"Limb",skin)
		set.append(bone)
	bones.append(set)
	# One red high-top, one blue low sneaker, both far too big.
	var tint := Color("bb3f45") if side<0. else Color("3d5f9a")
	var shoe := Node3D.new()
	add_child(shoe)
	var g := Flesh.new()
	g.mottle = .08
	var sole := Color("f3ead8")
	g.tube([Vector3(0,-.066,-.085),Vector3(0,-.07,-.03),Vector3(0,-.07,.07),Vector3(0,-.066,.16),Vector3(0,-.058,.205)],[Vector2(.05,.02),Vector2(.066,.022),Vector2(.072,.022),Vector2(.066,.024),Vector2(.035,.022)],sole,10)
	g.tube([Vector3(0,-.03,-.085),Vector3(0,-.022,-.02),Vector3(0,-.03,.07),Vector3(0,-.04,.15),Vector3(0,-.046,.19)],[Vector2(.042,.035),Vector2(.056,.05),Vector2(.06,.042),Vector2(.056,.033),Vector2(.03,.02)],tint,9)
	g.gem(Vector3(0,-.038,.16),Vector3(.053,.03,.045),sole,8)
	g.tube([Vector3(0,-.02,-.03),Vector3(0,.03,-.025),Vector3(0,.06 if side<0. else .035,-.025)],[Vector2(.054,.058),Vector2(.055,.056),Vector2(.06,.06)],tint,8)
	for k in 4:
		var z := .025+.028*k
		g.beam(Vector3(-.03,.018-.014*k,z),Vector3(.03,.01-.014*k,z+.014),.0065,.0065,Color.WHITE,4)
	g.beam(Vector3(0,.022,.02),Vector3(side*.07,.0,.05),.005,.005,Color.WHITE,4)
	g.beam(Vector3(0,.022,.02),Vector3(-side*.05,-.01,.07),.005,.005,Color.WHITE,4)
	g.grow(shoe,"Sneaker",skin)
	shoes.append(shoe)
	var hand := Node3D.new()
	add_child(hand)
	g = Flesh.new()
	g.gem(Vector3(0,0,.03),Vector3(.048,.03,.05),PALE,8)
	for i in 4:
		var turn: float = [-.45,0.,.45,-side*1.5][i]
		var d := Vector3(sin(turn),0,cos(turn))
		var l: float = [.085,.1,.085,.06][i]
		g.tube([Vector3(0,0,.045)+d*.02,Vector3(0,.008,.045)+d*l*.6,Vector3(0,-.004,.045)+d*l],[Vector2(.018,.017),Vector2(.014,.014),Vector2(.017,.016)],PALE,6)
		g.claw(Vector3(0,0,.045)+d*l,Vector3(0,-.014,.045)+d*(l+.032),Vector3.ZERO,.01,DARK)
	g.grow(hand,"Paw",skin)
	hands.append(hand)
