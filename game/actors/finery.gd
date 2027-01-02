extends "res://threat/flesh.gd"
## Clothes, belts and the staff of a mage. Everything hangs on the pieces of
## the GLB model, so spells that hide a robe or a hood hide its details too.
## Coordinates below are those of the standing model: Y up, +Z is the face.
const WEAVE_BLUE := Color("52577b")
const SUIT := [Color("52577b"),Color("503875"),Color("2f6256")]
const THREAD := Color("efaf5e")
const BRASS := Color("ffc46a")
const LEATHER := Color("955034")
const SKIN := Color("edbf8e")
const TWIG := Color("a16b3d")
const MINT := Color("8af7e6")
## Where the right hand closes around the staff.
const GRIP := Vector3(-.475,.478,.112)
## Height, half width and half depth of the robe, from tools/wizards.py.
const ROBE := [[.34,.5,.344],[.58,.398,.285],[.806,.322,.242],[.908,.331,.258],[.972,.342,.276]]
var mage
var item_name := "Finery"

static func dress_up(wizard) -> void:
	var k: int = wizard.look[0]
	for job in ["_robe","_sleeve_l","_sleeve_r","_hat","_sock_l","_sock_r"]:
		var key: String = {"_robe":"Coat","_sleeve_l":"ArmL","_sleeve_r":"ArmR","_hat":"Hood","_sock_l":"LegL","_sock_r":"LegR"}[job]
		for cloth in [true,false]:
			var g = load("res://actors/finery.gd").new()
			g.mage = wizard
			g.rng.seed = hash(job)+k
			g.mottle = .07
			g.call(job,k,cloth)
			if g.vertices.is_empty(): continue
			g._attach(wizard.pieces[key],wizard.rest[key],wizard.hood if cloth and key=="Hood" else wizard.fabric if cloth else wizard.plain)
	_staff(wizard)

## The cloth shader reads linear colours and keeps UV.x for the swinging tip.
func _attach(piece: Node3D, origin: Vector3, mat: Material) -> void:
	for i in vertices.size():
		vertices[i] -= origin
		colors[i] = colors[i].srgb_to_linear()
		effects[i] = Vector2.ZERO
	var item := bake(piece,item_name)
	item.material_override = mat

## Cloth hides its back faces, so the sides and the far cap are turned outwards.
func tube(points: Array, radii: Array, tint: Color, sides := 9, second := Color.TRANSPARENT) -> void:
	var from := vertices.size()
	super.tube(points,radii,tint,sides,second)
	var body := from+(points.size()-1)*sides*6
	for i in range(from,vertices.size(),3):
		if i>=body and i<body+sides*3: continue
		var v := vertices[i+1]
		vertices[i+1] = vertices[i+2]
		vertices[i+2] = v
		for j in 3: normals[i+j] = -normals[i+j]

static func flat(a: float) -> Vector3:
	return Vector3(sin(a),0,cos(a))

## A point on the robe. Angle 0 is the front.
func on_robe(a: float, y: float, out := 0.) -> Vector3:
	var low: Array = ROBE[0]
	var high: Array = ROBE[-1]
	for i in ROBE.size()-1:
		if y>=ROBE[i][0]:
			low = ROBE[i]
			high = ROBE[i+1]
	var t := clampf((y-low[0])/(high[0]-low[0]),0.,1.)
	return Vector3(sin(a)*(lerpf(low[1],high[1],t)+out),y,cos(a)*(lerpf(low[2],high[2],t)+out))

func band(y: float, high: float, out: float, tint: Color, sag := 0., from := 0., to := TAU, steps := 26) -> void:
	for i in steps:
		var a := lerpf(from,to,float(i)/steps)
		var b := lerpf(from,to,float(i+1)/steps)
		var da := -sag*(.5+.5*cos(a))
		var db := -sag*(.5+.5*cos(b))
		var p := [on_robe(a,y+da,out-.006),on_robe(a,y+da+high*.5,out+.008),on_robe(a,y+da+high,out-.006)]
		var q := [on_robe(b,y+db,out-.006),on_robe(b,y+db+high*.5,out+.008),on_robe(b,y+db+high,out-.006)]
		quad(p[0],q[0],q[1],p[1],shade_of(tint))
		quad(p[1],q[1],q[2],p[2],shade_of(tint))

func patch(a: float, y: float, w: float, h: float, tint: Color) -> void:
	var c := [on_robe(a-w,y-h*.9,.008),on_robe(a+w*.94,y-h,.008),on_robe(a+w,y+h*.95,.008),on_robe(a-w*.95,y+h,.008)]
	quad(c[0],c[1],c[2],c[3],tint)
	for i in 4:
		var p: Vector3 = c[i]
		var q: Vector3 = c[(i+1)%4]
		var mid: Vector3 = (c[0]+c[1]+c[2]+c[3])/4.
		for k in 3:
			var at := p.lerp(q,(k+.5)/3.)
			var d: Vector3 = (at-mid).normalized()*.016
			beam(at-d,at+d,.0045,.0045,THREAD,4)

## A little sign sewn on with a thick thread.
func sign_at(a: float, y: float, shape: Array, size: float, tint: Color) -> void:
	for line in shape:
		for i in line.size()-1:
			var p: Vector2 = line[i]*size
			var q: Vector2 = line[i+1]*size
			beam(on_robe(a+p.x*2.3,y+p.y,.008),on_robe(a+q.x*2.3,y+q.y,.008),.006,.006,tint,5)

func vial(at: Vector3, tint: Color, h := .11) -> void:
	tube([at,at+Vector3.DOWN*h*.3,at+Vector3.DOWN*h*.9,at+Vector3.DOWN*h],[Vector2.ONE*.012,Vector2.ONE*.026,Vector2.ONE*.028,Vector2.ONE*.016],tint,8,tint.lightened(.25))
	beam(at+Vector3.UP*.022,at,.014,.013,Color("d49a5f"),7)
	beam(at+Vector3.DOWN*.004,at+Vector3.DOWN*.014,.018,.018,LEATHER,7)

## The robe is cut higher in front, see tools/wizards.py.
static func hem(a: float) -> float:
	return .109*pow(absf(cos(a)),13.)+.032*sin(3.*a+.6)+.015*cos(6.*a)

func _robe(k: int, cloth: bool) -> void:
	if cloth:
		# Deep folds from the belt down, the back has more of them.
		for i in 13:
			var a := i*TAU/13.+.2*sin(i*2.1)
			var w := .03+.016*sin(i*1.7)
			var high := .6+.05*sin(i*2.3)
			for j in 4:
				var y0 := lerpf(.385,high,j/4.)
				var y1 := lerpf(.385,high,(j+1)/4.)
				var s0 := w*(1.-j/4.)
				var s1 := w*(1.-(j+1)/4.)
				var tone: Color = SUIT[k].lightened(.05)
				quad(on_robe(a-s0*1.6,y0),on_robe(a,y0,.027*(1.-j/5.)),on_robe(a,y1,.027*(1.-(j+1)/5.)),on_robe(a-s1*1.6,y1),tone)
				quad(on_robe(a,y0,.027*(1.-j/5.)),on_robe(a+s0*1.6,y0),on_robe(a+s1*1.6,y1),on_robe(a,y1,.027*(1.-(j+1)/5.)),tone.darkened(.16))
		if k==0:
			# A collar that hides half the face, and a pocket.
			for i in 2: band(.93+.035*i,.05,.012+.014*i,SUIT[0].lightened(.09-.1*i))
			for side in [-1.,1.]: quad(on_robe(.30*side-.19,.47,.02),on_robe(.30*side+.19,.47,.02),on_robe(.30*side+.2,.57,.026),on_robe(.30*side-.2,.57,.026),SUIT[0].lightened(.1))
		return
	# A hem with running stitches.
	for i in 44:
		var ends := []
		for a: float in [i*TAU/44.,i*TAU/44.+.085]:
			ends.append(on_robe(a,.37+hem(a),.016))
		beam(ends[0],ends[1],.005,.005,THREAD,4)
	match k:
		0:
			# Rope belt with a knot, a note in the pocket, mended places.
			for i in 2: band(.625+.02*i,.026,.016,Color("b79762"),.025)
			for s in [-1.,1.]: tube([on_robe(.34,.63,.03),on_robe(.34+.05*s,.57,.04),on_robe(.34+.09*s,.5,.045)],[Vector2.ONE*.013,Vector2.ONE*.012,Vector2.ONE*.016],Color("b79762"),6)
			gem(on_robe(.34,.625,.036),Vector3(.03,.028,.024),Color("c9a870"),8)
			for side in [-1.,1.]:
				for i in 7: beam(on_robe(.3*side-.18+.06*i,.562,.031),on_robe(.3*side-.15+.06*i,.562,.031),.005,.005,THREAD,4)
			var note := on_robe(-.32,.575,.03)
			box(note+Vector3(0,.03,0),Vector3(.075,.1,.006),Color("f3e6c4"),Basis(Vector3.BACK,.2))
			for i in 3: box(note+Vector3(0,.05-.02*i,.005),Vector3(.045,.005,.003),Color("6b5560"),Basis(Vector3.BACK,.2))
			patch(1.25,.5,.15,.055,Color("7f6a9c"))
			patch(2.9,.55,.2,.07,Color("5a7c86"))
		1:
			# Broad belt with a star buckle, a spyglass and a sewn sky.
			band(.62,.055,.016,Color("3b2340"),.03)
			for y in [.617,.672]: band(y,.008,.026,BRASS,.03)
			var c := on_robe(0,.617,.03)
			for i in 10:
				var p := c+Vector3(sin(i*PI/5.),cos(i*PI/5.),0)*(.052 if i%2==0 else .025)
				var q := c+Vector3(sin((i+1)*PI/5.),cos((i+1)*PI/5.),0)*(.025 if i%2==0 else .052)
				tri(c+Vector3.BACK*.022,q,p,shade_of(BRASS))
			var tip := on_robe(1.15,.67,.05)
			tube([tip,tip+Vector3(.02,-.09,.02),tip+Vector3(.022,-.1,.022),tip+Vector3(.045,-.2,.045)],[Vector2.ONE*.022,Vector2.ONE*.022,Vector2.ONE*.03,Vector2.ONE*.032],Color("b9793e"),9,BRASS)
			for i in 15:
				var a := .5+i*.37
				var y := .45+.035*sin(i*2.3)
				if i%3==0: sign_at(a,y,[[Vector2(-1,0),Vector2(1,0)],[Vector2(0,-1),Vector2(0,1)]],.022,Color("ffe2a0"))
				elif i%3==1: gem(on_robe(a,y,.008),Vector3(.012,.012,.008),BRASS,5)
				else: sign_at(a,y,[[Vector2(.5,1),Vector2(-.4,.6),Vector2(-.7,0),Vector2(-.4,-.6),Vector2(.5,-1)]],.026,Color("ffe2a0"))
		2:
			# A belt of samples and creeping embroidery.
			band(.615,.045,.015,LEATHER,.03)
			for i in 4: vial(on_robe(-.95+.27*i,.605-.006*i,.045),[Color("6bd6b6"),Color("e6b15b"),Color("d47fb3"),Color("8fb8ef")][i])
			box(on_robe(.12,.61,.03),Vector3(.07,.06,.02),BRASS,Basis(Vector3.UP,.12))
			box(on_robe(.12,.61,.036),Vector3(.04,.032,.022),LEATHER.darkened(.3),Basis(Vector3.UP,.12))
			var last := on_robe(1.3,.43,.008)
			for i in range(1,30):
				var a := 1.3+i*.15
				var p := on_robe(a,.445+.022*sin(i*.9),.008)
				beam(last,p,.005,.005,Color("a9c76a"),4)
				if i%2:
					var s := 1. if i%4==1 else -1.
					var leaf := on_robe(a+.05,.445+.022*sin(i*.9)+.035*s,.012)
					tri(p,on_robe(a+.06,.445+.022*sin(i*.9)+.012*s,.014),leaf,Color("c4dd7c"))
					tri(p,leaf,on_robe(a+.005,.445+.022*sin(i*.9)+.026*s,.014),Color("9cbd5c"))
				last = p
			patch(2.5,.56,.19,.065,Color("8a7a45"))

func _sleeve_l(k: int, cloth: bool) -> void: _sleeve(-1.,k,cloth)
func _sleeve_r(k: int, cloth: bool) -> void: _sleeve(1.,k,cloth)

func _sleeve(x: float, k: int, cloth: bool) -> void:
	var path := [Vector3(.27*x,.865,0),Vector3(.325*x,.80,.012),Vector3(.372*x,.725,.025),Vector3(.418*x,.652,.04),Vector3(.446*x,.59,.056)]
	var flare: float = [.071,.094,.062][k]
	if cloth:
		item_name = "Sleeve"
		tube(path,[Vector2.ONE*.058,Vector2.ONE*.07,Vector2.ONE*.064,Vector2.ONE*(flare*.9),Vector2.ONE*flare],SUIT[k],11,SUIT[k].darkened(.1))
		# Cuffs belong to the robe and vanish together with it.
		var along: Vector3 = (path[4]-path[3]).normalized()
		beam(path[4]-along*.03,path[4]-along*.004,flare*1.03,flare*1.05,[Color("b79762"),BRASS,Color("a9c76a")][k],12)
		beam(path[4]-along*.002,path[4]+along*.002,flare*.9,flare*.85,Color("21141e"),12)
		return
	# Fingers. The right hand is closed around the staff.
	var palm := Vector3(.475*x,.478,.099)
	for i in 4:
		var from := palm+Vector3(.012*x-.004*x*i,.03-.021*i,.03)
		if x<0.: tube([from+Vector3(.03,0,-.012),from+Vector3(.02,0,.022),from+Vector3(-.016,0,.024)],[Vector2.ONE*.015,Vector2.ONE*.015,Vector2.ONE*.011],SKIN,6)
		else: tube([palm+Vector3(.02-.014*i,-.02,.012),palm+Vector3(.022-.015*i,-.062,.022),palm+Vector3(.018-.013*i,-.083,.034)],[Vector2.ONE*.014,Vector2.ONE*.013,Vector2.ONE*.008],SKIN,6)
	if k==1:
		for i in 2: beam(palm+Vector3(0,.052+.014*i,-.004),palm+Vector3(0,.06+.014*i,-.004),.042,.042,BRASS,10)
	if k==2: tube([palm+Vector3(-.03*x,.06,0),palm+Vector3(0,.06,.034),palm+Vector3(.03*x,.065,0)],[Vector2.ONE*.008,Vector2.ONE*.011,Vector2.ONE*.008],Color("7b9a4c"),5)

func _sock_l(k: int, cloth: bool) -> void: _sock(-1.,k,cloth)
func _sock_r(k: int, cloth: bool) -> void: _sock(1.,k,cloth)

## Nobody here owns two equal socks.
func _sock(x: float, k: int, cloth: bool) -> void:
	if cloth: return
	var tones: Array = [[Color("e9dcc2"),Color("c9503f")],[Color("f0b64f"),Color("4b3a7d")],[Color("e0813a"),Color("e9dcc2")]][k]
	if x<0.: tones = [tones[1],tones[0].lerp(Color("5aa58e"),.55)]
	var top := .33 if x>0. else .285
	var rows := 7
	for i in rows:
		var y := lerpf(.15,top,float(i)/rows)
		var h := (top-.15)/rows
		beam(Vector3(.158*x,y,0),Vector3(.158*x,y+h,0),.044+.002*(i%2),.044+.002*(i%2),tones[i%2],10)
	beam(Vector3(.158*x,top-.004,0),Vector3(.158*x,top+.022,0),.05,.049,tones[0],10)

func _hat(k: int, cloth: bool) -> void:
	# The cone leans to +X. A ring around it at a height near the base.
	var cone := func(a: float, t: float, out: float) -> Vector3:
		var c := Vector3(lerpf(-.008,.035,t),lerpf(1.199,1.377,t),0)
		var rx := lerpf(.343,.276,t)+out
		var rz: float = lerpf(.302,[.246,.225,.254][k],t)+out
		return c+Vector3(sin(a)*rx*.985,-sin(a)*rx*.2*t,cos(a)*rz)
	if cloth: return
	match k:
		0:
			# A darned hole and a safety pin.
			var at: Vector3 = cone.call(-.55,.35,.012)
			for i in 4:
				beam(at+Vector3(-.05,-.045+.03*i,-.01),at+Vector3(.05,-.04+.03*i,.014),.006,.006,Color("d06a55"),4)
				beam(at+Vector3(-.04+.027*i,-.06,0),at+Vector3(-.035+.027*i,.06,.004),.006,.006,Color("e9b27a"),4)
			for i in 30:
				var a := i*TAU/30.
				if absf(wrapf(a,-PI,PI))<.5: continue
				beam(Vector3(-.019,.965,0)+flat(a)*Vector3(.446,0,.386),Vector3(-.019,.965,0)+flat(a+.12)*Vector3(.446,0,.386),.006,.006,THREAD,4)
		1:
			# Ribbon with a buckle and moons around the crown.
			for i in 26:
				var a := i*TAU/26.
				var b := (i+1)*TAU/26.
				quad(cone.call(a,-.28,.016),cone.call(b,-.28,.016),cone.call(b,.1,.014),cone.call(a,.1,.014),shade_of(Color("2e1c44")))
				quad(cone.call(a,.07,.02),cone.call(b,.07,.02),cone.call(b,.13,.018),cone.call(a,.13,.018),BRASS)
			for i in 9:
				var a := i*TAU/9.+.34
				var c: Vector3 = cone.call(a,-.1,.024)
				var side := flat(a).cross(Vector3.UP)
				for j in 6:
					var u := -1.9+.63*j
					var p := c+(side*cos(u)+Vector3.UP*sin(u))*.026
					var q := c+(side*cos(u+.63)+Vector3.UP*sin(u+.63))*.026
					beam(p,q,.0035+.004*sin(PI*j/6.),.0035+.004*sin(PI*(j+1)/6.),Color("ffe2a0"),4)
			var b0: Vector3 = cone.call(0,-.1,.03)
			for s in [-1.,1.]:
				box(b0+Vector3(.045*s,0,0),Vector3(.014,.09,.014),BRASS)
				box(b0+Vector3(0,.04*s,0),Vector3(.1,.014,.014),BRASS)
		2:
			# Moss, two small mushrooms and a ladybird took a seat.
			for i in 16:
				var p: Vector3 = cone.call(2.2+.09*i,.12*sin(i*1.9),.004)
				gem(p,Vector3(.034,.022,.034)*(.7+.4*absf(sin(i*3.1))),shade_of(Color("7fa04a")),6,i)
			for m in [[2.6,.2,1.],[2.95,.0,.7]]:
				var p: Vector3 = cone.call(m[0],m[1],.01)
				var out := (flat(m[0])*.6+Vector3.UP).normalized()
				var s: float = m[2]
				beam(p,p+out*.085*s,.018*s,.013*s,Color("f2e3c6"),7)
				tube([p+out*.07*s,p+out*.082*s,p+out*.12*s,p+out*.14*s],[Vector2.ONE*.02*s,Vector2.ONE*.055*s,Vector2.ONE*.04*s,Vector2.ONE*.008*s],Color("d9823f"),9,Color("e79a52"))
			var bug: Vector3 = cone.call(.55,.4,.014)
			gem(bug,Vector3(.024,.018,.022),Color("d8402f"),8)
			for s in [-1.,1.]: gem(bug+Vector3(.01*s,.008,.014),Vector3.ONE*.006,Color("21141e"),5)
			gem(bug+Vector3(.02,0,.01),Vector3.ONE*.011,Color("21141e"),6)

## The staff the first person sees in front of them. It stands in the right
## hand, stays upright while the arm swings and leans forward for a spell.
static func _staff(wizard) -> void:
	var k: int = wizard.look[0]
	var g = load("res://actors/finery.gd").new()
	g.rng.seed = 41+k
	g.mottle = .12
	g._wood(k,wizard.wand)
	var hold := Node3D.new()
	hold.name = "Staff"
	wizard.pieces.ArmL.add_child(hold)
	hold.position = GRIP-wizard.rest.ArmL
	var wood := g.bake(hold,"Wood") as MeshInstance3D
	wood.material_override = Batch.shared
	g = load("res://actors/finery.gd").new()
	g.glow = .9
	g.gem(Vector3.ZERO,Vector3(.05,.085,.05),Color("9bfffc"),5)
	g.glow = 2.6
	g.gem(Vector3.ZERO,Vector3(.022,.045,.022),Color("d8fff8"),5)
	for s in [-1.,1.] if wizard.wand==0 else []: g.hoop(Vector3.UP*.01*s,.088,.005,Color("68e0da"),s*PI*.5,s*PI*.5+2.2,12,false)
	var gem_art := g.bake(hold,"Everlight",false) as MeshInstance3D
	gem_art.position = CROOK
	wizard.staff = hold
	wizard.crystal = gem_art
	gem_art.visible = wizard.shining

const Batch := preload("res://world/facets.gd")
const Gear := preload("res://actors/gear.gd")
const CROOK := Vector3(.0,.93,.045)

func _wood(k: int, wand := 0) -> void:
	var low := -.43
	tube([Vector3(.005,low,0),Vector3(-.008,-.2,.006),Vector3(.006,.06,-.004),Vector3(-.008,.34,.005),Vector3(.006,.6,-.008),Vector3(0,.76,-.02)],
		[Vector2.ONE*.017,Vector2.ONE*.021,Vector2.ONE*.022,Vector2.ONE*.023,Vector2.ONE*.026,Vector2.ONE*.03],TWIG,8,TWIG.darkened(.14))
	# The fork that holds the crystal.
	if wand: Gear.head(self,wand,Vector3(0,.745,-.018),CROOK,1.)
	else: for i in 3:
		var d := flat(i*TAU/3.+.3)
		var foot := Vector3(0,.74,-.018)
		var c := CROOK
		tube([foot,c+d*.1+Vector3.DOWN*.09,c+d*.115+Vector3.UP*.01,c+d*.06+Vector3.UP*(.1+.03*i)],[Vector2.ONE*.022,Vector2.ONE*.016,Vector2.ONE*.012,Vector2.ONE*.003],TWIG,6)
	beam(Vector3(.005,low-.012,0),Vector3(.004,low+.05,0),.02,.024,Color("8d7c86"),8)
	for y in [.64,.69]: beam(Vector3(0,y,-.01),Vector3(0,y+.014,-.012),.035,.035,BRASS,9)
	# Grip of leather cord.
	for i in 7: beam(Vector3(-.026,-.062+.02*i,0),Vector3(.026,-.052+.02*i,0),.009,.009,shade_of(LEATHER),5)
	for i in 7: beam(Vector3(0,-.067+.02*i,-.026),Vector3(0,-.057+.02*i,.026),.009,.009,shade_of(LEATHER),5)
	match k:
		0:
			# A strip of the old scarf.
			beam(Vector3(0,.5,0),Vector3(0,.545,0),.034,.036,Color("c9503f"),9)
			for s in [-1.,1.]: rag(Vector3(.02*s,.51,.02),Vector3(.07*s,.33+.03*s,.05),Vector3(.02,0,.01),Vector3.ZERO,Color("c9503f"),.012)
		1:
			# Little moon and star on threads.
			for s in [-1.,1.]:
				var at := Vector3(.05*s,.66,.02)
				beam(Vector3(.03*s,.69,0),at,.003,.003,THREAD,3)
				beam(at,at+Vector3.DOWN*(.08+.03*s),.003,.003,THREAD,3)
				glow = .5
				gem(at+Vector3.DOWN*(.1+.03*s),Vector3(.022,.03,.008),Color("ffe2a0"),4 if s>0. else 7)
				glow = 0.
		2:
			# It still grows.
			for i in 7:
				var y := .2+.08*i
				var d := flat(i*2.2)
				var s := d.cross(Vector3.UP)
				var p := Vector3(0,y,0)+d*.022
				var tone := shade_of(Color("8fb552"))
				wind = .004
				tri(p,p+d*.05+s*.03+Vector3.UP*.03,p+d*.11+Vector3.UP*.05,tone)
				tri(p,p+d*.11+Vector3.UP*.05,p+d*.05-s*.03+Vector3.UP*.03,tone.darkened(.15))
				wind = 0.

## Colour of the sleeve in first person.
static func sleeve_of(look: Array, dyes: Array) -> Color:
	var c: Color = SUIT[look[0]].srgb_to_linear()
	var d: Vector3 = dyes[look[3]]
	return Color(minf(1.,c.r*d.x),minf(1.,c.g*d.y),minf(1.,c.b*d.z)).linear_to_srgb().lightened(.06)
