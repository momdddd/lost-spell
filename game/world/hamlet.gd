extends Node3D
## The witch village: crooked huts asleep along one street, a well, fences and
## washing. Grown by woods.gd for a map with huts. When light wakes a hut its
## shutters fly open, its eyes follow the mage and its door drops like a jaw.
const Flora := preload("res://world/flora.gd")
const SIZE := Vector3(2.9,4.6,2.7)
const PLASTER := [Color("b49a7c"),Color("8f9a86"),Color("a58a90"),Color("a8946a"),Color("8793a0")]
const ROOF := [Color("5b4a78"),Color("7a4450"),Color("3f6468"),Color("6a5a3c"),Color("54466e")]
const TIMBER := Color("5a4036")
const WELL := Vector2(3.1,-22.6)
const CROW := Vector2(-9.6,-26.2)
var woods
var faces := []
var clock := 0.
var steam: Array[Node3D] = []
var lids: Array[OmniLight3D] = []

func raise(land) -> void:
	woods = land
	for i in woods.here.huts.size(): _hut(i,woods.here.huts[i])
	_well()
	_scarecrow()
	_fences()
	_washing()
	_pumpkins()

## Inside the walls or right at them.
static func indoors(huts: Array, v: Vector2, margin := 0.) -> bool:
	for h in huts:
		var d: Vector2 = (v-h[0]).rotated(h[1])
		if absf(d.x)<SIZE.x*.5+margin and absf(d.y)<SIZE.z*.5+margin: return true
	return false

func _hut(n: int, where: Array) -> void:
	var at: Vector2 = where[0]
	var site := Node3D.new()
	site.name = "Hut%d" % n
	add_child(site)
	var low := INF
	for c in [Vector2(-1.3,-1.2),Vector2(1.3,-1.2),Vector2(1.3,1.2),Vector2(-1.3,1.2)]:
		var v: Vector2 = at+c.rotated(-where[1])
		low = minf(low,woods.ground(v.x,v.y))
	site.position = Vector3(at.x,low,at.y)
	site.rotation.y = where[1]
	woods.solid_box(Vector3(at.x,low+SIZE.y*.5-.3,at.y),SIZE,where[1])
	var g := Flora.new()
	g.rng.seed = 310+n
	g.mottle = .12
	var wall: Color = PLASTER[n%5]
	var lean := .1*(1. if n%2 else -1.)
	# Foundation of field stones.
	for i in 22:
		var a := TAU*i/22.
		var p := Vector3(clampf(1.9*cos(a),-1.38,1.38),g.rr(.0,.12),clampf(1.9*sin(a),-1.28,1.28))
		g.gem(p,Vector3(g.rr(.16,.26),g.rr(.2,.34),g.rr(.16,.24)),g.shade_of(Color("5c6468")),6,i)
	# Plaster walls that bulge, wider above than below, like a fat face.
	var rings := [[.1,1.18,1.08],[.9,1.3,1.18],[1.7,1.4,1.27],[2.4,1.34,1.22]]
	for k in 3:
		var a: Array = rings[k]
		var b: Array = rings[k+1]
		var ca := [Vector3(-a[1],a[0],a[2]),Vector3(a[1],a[0],a[2]),Vector3(a[1],a[0],-a[2]),Vector3(-a[1],a[0],-a[2])]
		var cb := [Vector3(-b[1],b[0],b[2]),Vector3(b[1],b[0],b[2]),Vector3(b[1],b[0],-b[2]),Vector3(-b[1],b[0],-b[2])]
		for s in 4:
			# The front keeps a hole for the mouth.
			if s==0 and k<2:
				for side in [-1.,1.]:
					var q := [Vector3(side*a[1],a[0],a[2]),Vector3(side*.48,a[0],a[2]),Vector3(side*.48,b[0],b[2]),Vector3(side*b[1],b[0],b[2])]
					if side>0.: q.reverse()
					g.quad(q[0],q[1],q[2],q[3],g.shade_of(wall))
			else: g.quad(ca[s],ca[(s+1)%4],cb[(s+1)%4],cb[s],g.shade_of(wall))
	# Dark inside, with a red glow deep down the throat.
	g.box(Vector3(0,.95,.72),Vector3(1.,1.75,.06),Color("170f18"))
	for side in [-1.,1.]: g.box(Vector3(side*.5,.95,.95),Vector3(.05,1.7,.5),Color("21151d"))
	g.glow = .7
	g.gem(Vector3(0,.72,.78),Vector3(.2,.3,.05),Color("ff6a3a"),8)
	g.glow = 0.
	# Timber frame.
	for x in [-1.,1.]:
		for z in [-1.,1.]:
			g.beam(Vector3(x*1.2,.05,z*1.1),Vector3(x*1.42,2.45,z*1.29),.1,.09,g.shade_of(TIMBER),6)
		g.beam(Vector3(x*1.34,1.3,-1.24),Vector3(x*1.34,1.3,1.24),.07,.07,TIMBER,5)
		g.beam(Vector3(x*1.24,.3,-1.),Vector3(x*1.42,2.2,.9),.055,.055,g.shade_of(TIMBER),5)
		g.beam(Vector3(x*.56,.05,1.15),Vector3(x*.6,1.74,1.31),.085,.08,TIMBER,6)
	g.beam(Vector3(-.72,1.76,1.33),Vector3(.72,1.74,1.33),.1,.1,TIMBER,6)
	for z in [-1.27,1.27]: g.beam(Vector3(-1.5,2.42,z),Vector3(1.5,2.42,z),.11,.11,g.shade_of(TIMBER),6)
	# The roof is a witch hat, its tip bends over the street.
	var tone: Color = ROOF[n%5]
	var spine := [Vector3(0,2.34,0),Vector3(lean,3.1,.02),Vector3(lean*2.6,3.95,.12),Vector3(lean*5.,4.7,.42),Vector3(lean*6.6,4.98,.95)]
	var wide := [2.05,1.36,.78,.34,.02]
	g.tube(spine,wide.map(func(w): return Vector2(w,w*.93)),tone.darkened(.35),12,tone.darkened(.5))
	for row in 9:
		var t := row/9.
		var f := t*3.6
		var k := mini(int(f),3)
		var mid: Vector3 = spine[k].lerp(spine[k+1],f-k)
		var r: float = lerpf(wide[k],wide[k+1],f-k)
		var many := maxi(5,roundi(21.*r/2.))
		for i in many:
			var a := TAU*(i+.5*(row%2))/many
			var out := Vector3(cos(a),0,sin(a)*.93)
			var root := mid+out*(r+.015)+Vector3.UP*.16
			g.rag(root,mid+out*(r+.24*(1.-t)+.06)+Vector3.DOWN*(.3-.1*t),Vector3(-sin(a),0,cos(a))*(PI*r/many+.03),out*.05,g.shade_of(tone.lightened(.06*(i%3))),.02)
	# Ribbon and buckle.
	for i in 16:
		var a := TAU*i/16.
		var b := TAU*(i+1)/16.
		g.beam(Vector3(cos(a)*1.62+lean*.4,2.78,sin(a)*1.52),Vector3(cos(b)*1.62+lean*.4,2.78,sin(b)*1.52),.085,.085,[Color("d9a648"),Color("c2585a"),Color("9fc27a")][n%3],5)
	g.box(Vector3(lean*.4,2.8,1.6),Vector3(.42,.36,.08),Color("e8bd5c"))
	g.box(Vector3(lean*.4,2.8,1.65),Vector3(.22,.17,.05),tone.darkened(.5))
	# Chimney with a pot on top.
	var c := Vector3(-.95 if n%2 else .95,2.7,-.55)
	for k in 5: g.box(c+Vector3(.03*k*sin(n),.27*k,0),Vector3(.44,.25,.44),g.shade_of(Color("6d6f78")),Basis(Vector3.UP,.1*k))
	g.beam(c+Vector3(0,1.3,0),c+Vector3(0,1.55,0),.14,.19,Color("9a5b43"),8)
	# A nose: the lantern hook. And warts of moss.
	g.tube([Vector3(0,2.02,1.3),Vector3(0,1.98,1.58),Vector3(0,1.86,1.66)],[Vector2.ONE*.1,Vector2.ONE*.085,Vector2.ONE*.05],wall.darkened(.15),7)
	for i in 7: g.gem(Vector3(g.rr(-1.3,1.3),g.rr(.3,1.2),1.18),Vector3(.09,.07,.05),Color("5c7a45"),6)
	g.bake(site,"Walls").material_override = Flora.surface_of(Flora.CRAFT)
	# Eyes, lids and jaw move.
	var eyes := []
	for side in [-1.,1.]:
		var socket := Node3D.new()
		site.add_child(socket)
		socket.position = Vector3(side*.86,1.98,1.3)
		socket.rotation = Vector3(.06,0,side*-.1)
		g = Flora.new()
		g.box(Vector3.ZERO,Vector3(.6,.5,.06),Color("1b121c"))
		for b in [[Vector3(0,.27,.04),Vector3(.72,.08,.1)],[Vector3(0,-.27,.04),Vector3(.72,.08,.1)],[Vector3(.33,0,.04),Vector3(.08,.56,.1)],[Vector3(-.33,0,.04),Vector3(.08,.56,.1)]]: g.box(b[0],b[1],TIMBER)
		# A warm slit between the shutters while it sleeps.
		g.glow = 1.1
		g.box(Vector3(0,0,.05),Vector3(.035,.42,.02),Color("ffb257"))
		g.bake(socket,"Frame").material_override = Flora.surface_of(Flora.CRAFT)
		g = Flora.new()
		g.glow = 1.9
		g.gem(Vector3.ZERO,Vector3(.25,.21,.07),Color("ffd34a"),12)
		var ball := g.bake(socket,"Eye",false)
		ball.position.z = .03
		g = Flora.new()
		g.gem(Vector3.ZERO,Vector3(.06,.17,.05),Color("190d14"),8)
		var pupil := g.bake(socket,"Pupil",false)
		var shutters := []
		for half in [-1.,1.]:
			var hinge := Node3D.new()
			socket.add_child(hinge)
			hinge.position = Vector3(half*.3,0,.1)
			g = Flora.new()
			g.rng.seed = n*7+int(half)
			g.mottle = .1
			for k in 3: g.box(Vector3(-half*(.05+.095*k),0,0),Vector3(.088,.5,.035),g.shade_of(tone.lightened(.1)))
			for y in [-.16,.16]: g.box(Vector3(-half*.145,y,.025),Vector3(.28,.05,.025),TIMBER)
			g.bake(hinge,"Shutter",false).material_override = Flora.surface_of(Flora.CRAFT)
			shutters.append(hinge)
		eyes.append([ball,pupil,shutters])
	var jaw := Node3D.new()
	site.add_child(jaw)
	jaw.position = Vector3(0,.12,1.16)
	g = Flora.new()
	g.rng.seed = 90+n
	g.mottle = .12
	for k in 5: g.box(Vector3(-.38+.19*k,.79,.03),Vector3(.18,1.52+.05*(k%2),.07),g.shade_of(Color("7d5840")))
	for y in [.35,1.2]: g.box(Vector3(0,y,.08),Vector3(.92,.1,.04),Color("3f3440"))
	g.hoop(Vector3(.27,.8,.1),.07,.02,Color("d9a648"),0.,TAU,10)
	# Teeth on the inside of the door.
	for k in 5: _tooth(g,Vector3(-.36+.18*k,1.5,-.02),Vector3(-.36+.18*k,1.46,-.25),.055)
	g.bake(jaw,"Door").material_override = Flora.surface_of(Flora.CRAFT)
	g = Flora.new()
	for k in 4: _tooth(g,Vector3(-.3+.2*k,1.72,1.2),Vector3(-.3+.2*k,1.44,1.22),.06)
	g.bake(site,"Teeth",false)
	# A carpet for a tongue.
	g = Flora.new()
	g.quad(Vector3(-.22,0,0),Vector3(.22,0,0),Vector3(.26,-.05,1.3),Vector3(-.26,-.05,1.3),Color("b53a4a"))
	g.quad(Vector3(.22,-.01,0),Vector3(-.22,-.01,0),Vector3(-.26,-.06,1.3),Vector3(.26,-.06,1.3),Color("6e2030"))
	for s in [-.17,.17]: g.quad(Vector3(s-.02,.004,0),Vector3(s+.02,.004,0),Vector3(s*1.2+.02,-.046,1.3),Vector3(s*1.2-.02,-.046,1.3),Color("f0c368"))
	var tongue := g.bake(site,"Carpet",false)
	tongue.position = Vector3(0,.3,.9)
	var l := OmniLight3D.new()
	l.light_color = Color("ffb257")
	l.omni_range = 6.
	l.light_energy = 0.
	l.position = Vector3(0,1.7,2.2)
	site.add_child(l)
	faces.append({"site":site,"eyes":eyes,"jaw":jaw,"tongue":tongue,"light":l,"open":0.})
	# Puffs of sleep above the chimney.
	g = Flora.new()
	g.glow = .5
	for bar in [[Vector3(-.1,.11,0),Vector3(.1,.11,0)],[Vector3(.1,.11,0),Vector3(-.1,-.11,0)],[Vector3(-.1,-.11,0),Vector3(.1,-.11,0)]]: g.beam(bar[0],bar[1],.022,.022,Color("d9d2ff"),4)
	for k in 3:
		var z := g.bake(site,"Snore",false)
		z.set_meta("from",c+Vector3(0,1.7,0))
		steam.append(z)

static func _tooth(g, root: Vector3, tip: Vector3, wide: float) -> void:
	g.beam(root,tip,wide,.0,Color("efe2c0"),5)

func _well() -> void:
	var p: Vector3 = woods.from_point(WELL)
	woods.cylinder(p,.78,1.9)
	var g := Flora.new()
	g.rng.seed = 5
	g.mottle = .12
	for row in 4:
		for i in 11:
			var a := TAU*(i+.5*(row%2))/11.
			g.box(p+Vector3(cos(a)*.68,.1+.21*row,sin(a)*.68),Vector3(.36,.2,.22),g.shade_of(Color("66717a")),Basis(Vector3.UP,-a+PI*.5))
	g.beam(p+Vector3.UP*.5,p+Vector3.UP*.52,.6,.6,Color("0c1a24"),12)
	for s in [-1.,1.]: g.beam(p+Vector3(s*.66,.3,0),p+Vector3(s*.6,2.05,0),.07,.06,TIMBER,6)
	g.beam(p+Vector3(-.75,1.62,0),p+Vector3(.75,1.62,0),.06,.06,Color("8a6b52"),7)
	for s in [-1.,1.]:
		for i in 6: g.rag(p+Vector3(-.75+.3*i,2.34,0),p+Vector3(-.75+.3*i,1.86,s*.66),Vector3(.17,0,0),Vector3(0,.05,0),g.shade_of(Color("54466e")),.03)
	g.beam(p+Vector3(.12,1.6,0),p+Vector3(.12,1.12,0),.012,.012,Color("cdb98a"),4)
	g.beam(p+Vector3(.12,.88,0),p+Vector3(.12,1.12,0),.1,.14,Color("8a6b52"),8)
	g.bake(self,"Well").material_override = Flora.surface_of(Flora.CRAFT)

func _scarecrow() -> void:
	var p: Vector3 = woods.from_point(CROW)
	woods.cylinder(p,.25,2.3)
	var g := Flora.new()
	g.rng.seed = 8
	g.mottle = .1
	g.beam(p-Vector3.UP*.3,p+Vector3.UP*1.9,.06,.05,TIMBER,6)
	g.beam(p+Vector3(-.85,1.38,0),p+Vector3(.85,1.5,0),.045,.045,TIMBER,6)
	g.tube([p+Vector3(0,.55,0),p+Vector3(0,1.,0),p+Vector3(0,1.5,0)],[Vector2(.4,.3),Vector2(.27,.22),Vector2(.2,.16)],Color("7a5a86"),9)
	for s in [-1.,1.]:
		g.tube([p+Vector3(s*.1,1.43,0),p+Vector3(s*.5,1.42,0),p+Vector3(s*.74,1.38,0)],[Vector2.ONE*.12,Vector2.ONE*.1,Vector2.ONE*.13],Color("7a5a86"),7)
		for k in 5: g.beam(p+Vector3(s*.74,1.4,0),p+Vector3(s*.95,1.32+.05*k,.06*(k-2)),.012,.003,Color("e0bd6a"),3)
	# A pumpkin head that grins at the street.
	for i in 9:
		var a := TAU*i/9.
		g.gem(p+Vector3(cos(a)*.1,1.84,sin(a)*.1),Vector3(.15,.2,.15),g.shade_of(Color("d9772e")),7,a)
	g.glow = 1.8
	for s in [-1.,1.]: g.tri(p+Vector3(.23,1.9,s*.03),p+Vector3(.22,1.99,s*.13),p+Vector3(.21,1.87,s*.14),Color("ffe07a")) if s<0. else g.tri(p+Vector3(.21,1.87,s*.14),p+Vector3(.22,1.99,s*.13),p+Vector3(.23,1.9,s*.03),Color("ffe07a"))
	for k in 5: g.box(p+Vector3(.235-.006*absf(k-2),1.76+.014*absf(k-2),-.1+.05*k),Vector3(.03,.03,.04),Color("ffe07a"))
	g.glow = 0.
	g.beam(p+Vector3.UP*2.02,p+Vector3.UP*2.05,.34,.33,Color("4a3a5c"),10)
	g.tube([p+Vector3.UP*2.05,p+Vector3(.05,2.3,0),p+Vector3(.2,2.48,.05)],[Vector2.ONE*.19,Vector2.ONE*.1,Vector2.ONE*.01],Color("4a3a5c"),9)
	g.bake(self,"Scarecrow").material_override = Flora.surface_of(Flora.CRAFT)

func _fences() -> void:
	var g := Flora.new()
	g.rng.seed = 21
	g.mottle = .12
	for f in woods.here.fences:
		var a: Vector2 = f[0]
		var b: Vector2 = f[1]
		var along := (b-a).normalized()
		var long := a.distance_to(b)
		var mid := (a+b)*.5
		var turn := -along.angle()
		woods.solid_box(Vector3(mid.x,woods.ground(mid.x,mid.y)+.6,mid.y),Vector3(long,1.5,.16),turn)
		for i in ceili(long/.2):
			var v := a+along*.2*(i+.5)
			if g.rng.randf()<.1: continue
			var p: Vector3 = woods.from_point(v)
			var tilt := Vector3(g.rr(-.05,.05),0,g.rr(-.05,.05))
			g.beam(p-Vector3.UP*.1,p+Vector3.UP*g.rr(.75,1.)+tilt,.045,.03,g.shade_of(Color("8b7560")),5)
		for y in [.35,.68]: g.beam(woods.from_point(a)+Vector3.UP*y,woods.from_point(b)+Vector3.UP*y,.03,.03,TIMBER,5)
	g.bake(self,"Fences").material_override = Flora.surface_of(Flora.CRAFT)

## Ropes over the street with striped stockings, herbs and paper moons.
func _washing() -> void:
	var g := Flora.new()
	g.rng.seed = 33
	for r in woods.here.ropes:
		var a: Vector3 = woods.from_point(r[0])+Vector3.UP*3.
		var b: Vector3 = woods.from_point(r[1])+Vector3.UP*3.
		var before := a
		for i in range(1,11):
			var t := i/10.
			var p := a.lerp(b,t)-Vector3.UP*sin(PI*t)*.45
			g.beam(before,p,.012,.012,Color("cdb98a"),4)
			if i<10:
				var side := (b-a).normalized()
				match i%4:
					0:
						for k in 5: g.beam(p-Vector3.UP*.12*k,p-Vector3.UP*.12*(k+1),.06,.055,Color("e9e0cf") if k%2 else Color("b4434a"),6)
						g.gem(p-Vector3.UP*.63+side*.07,Vector3(.13,.05,.07),Color("b4434a"),6)
					1:
						for k in 4: g.rag(p,p+Vector3(.05*(k-1.5),-.42,.03*k),side*.03,Vector3.ZERO,Color("7d9650"),.02)
					2:
						g.glow = 1.3
						g.gem(p-Vector3.UP*.2,Vector3(.1,.13,.1),[Color("ffc065"),Color("c59bff"),Color("8affd0")][i%3],8)
						g.glow = 0.
					3: g.rag(p,p-Vector3.UP*.5,side*.19,Vector3(.03,0,.03),[Color("7a5a86"),Color("5f7f86")][(i/4)%2],.04)
			before = p
	g.bake(self,"Washing",false)

func _pumpkins() -> void:
	var g := Flora.new()
	g.rng.seed = 44
	g.mottle = .08
	for v: Vector2 in woods.here.pumpkins:
		for k in 4:
			var at: Vector2 = v+Vector2(g.rr(-.55,.55),g.rr(-.55,.55))
			var p: Vector3 = woods.from_point(at)
			var s := g.rr(.13,.28)
			for i in 7:
				var a := TAU*i/7.
				g.gem(p+Vector3(cos(a)*s*.5,s*.7,sin(a)*s*.5),Vector3(s*.62,s*.8,s*.62),g.shade_of(Color("d9772e")),6,a)
			g.beam(p+Vector3.UP*s*1.35,p+Vector3(.04,s*1.9,.02),.025,.015,Color("5f7a3c"),5)
	g.bake(self,"Pumpkins").material_override = Flora.surface_of(Flora.CRAFT)

## Called every frame, the camera tells where to look.
func stir(eye: Vector3, dt: float) -> void:
	clock += dt
	var game: Node = woods.get_parent()
	var moods: Array = game.sleepers.mood if "sleepers" in game else []
	for i in faces.size():
		var f: Dictionary = faces[i]
		var m: float = moods[i] if moods else 0.
		var awake := m>1.
		f.open = move_toward(f.open,1. if awake else 0.,dt*(7. if awake else .9))
		var o: float = f.open
		var shiver := m*.5 if not awake else 0.
		f.site.scale = Vector3(1.+.01*sin(clock*1.3+i),1.+.014*sin(clock*1.3+i+PI),1.)
		f.site.rotation.z = .02*shiver*sin(clock*37.)+.03*o*sin(clock*21.)*maxf(0.,m-1.6)*2.5
		var look: Vector3 = f.site.to_local(eye)
		for e in 2:
			var eye_of: Array = f.eyes[e]
			eye_of[0].visible = o>.05 or shiver>.1
			eye_of[1].visible = eye_of[0].visible
			var aim := (look-Vector3((-.86 if e==0 else .86),1.98,1.3)).normalized()
			eye_of[1].position = Vector3(clampf(aim.x,-.9,.9)*.13,clampf(aim.y,-.8,.8)*.1,.085)
			var gap := maxf(o,shiver*(.45+.2*sin(clock*19.+e)))
			for half in 2: eye_of[2][half].rotation.y = (-1. if half==0 else 1.)*-2.1*gap
		f.jaw.rotation.x = 1.25*o+.07*shiver*absf(sin(clock*15.))+.16*o*sin(clock*13.)*maxf(0.,m-1.6)*2.5
		f.tongue.visible = o>.1
		f.tongue.scale.z = maxf(.05,o)*(1.+.08*sin(clock*9.))
		f.tongue.rotation.x = .28*o
		f.light.light_energy = 2.6*o+.9*shiver
		f.light.visible = f.light.light_energy>.01
	for k in steam.size():
		var z := steam[k]
		var i := k/3
		var t := fmod(clock*.16+(k%3)/3.+i*.13,1.)
		z.visible = (moods.is_empty() or moods[i]<.2)
		z.position = z.get_meta("from")+Vector3(.3*sin(t*5.+i),1.5*t,0)
		z.scale = Vector3.ONE*(.5+1.1*t)*clampf(minf(t,1.-t)*6.,.01,1.)
		z.rotation.z = .3*sin(t*6.)
