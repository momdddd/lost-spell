extends Node3D
## The eight named places of the wide forest and the boards that lead to them.
## Solids stand in the middle or beyond the ring, so that the ring where a
## thing for the brew may lie is always free. Grown by woods.gd.
const Flora := preload("res://world/flora.gd")
const Wilds := preload("res://world/wilds.gd")
const Site := Wilds.Site
const GLOWS := [Color("9fe4ff"),Color("ff7a33"),Color("9cc4b0"),Color("c9c2ff"),Color("d8cfa4"),Color("ffe27a"),Color("a6b8ff"),Color("7dffcf")]
## Further away a light costs nothing and nobody sees it anyway.
const FADE := 26.
## How close a mage comes before the place is recognised.
const NEAR := 7.
var woods
var lights: Array[OmniLight3D] = []
var boards: Array[Label3D] = []
var clock := 0.

static func at_place(p: Vector3) -> Dictionary:
	for s in preload("res://world/woods.gd").here.sites:
		if Vector2(p.x,p.z).distance_to(s.at)<NEAR: return s
	return {}

func raise(land) -> void:
	woods = land
	for s in woods.here.sites: _site(s)
	for post in woods.here.posts:
		for s in woods.here.sites: if s.gate==post[1]: _board(post[0],[s],s.at-post[0])
	for way in woods.here.signs:
		var along: Vector2 = way[1]-way[0]
		var spot: Vector2 = way[0]+along.normalized()*2.+along.normalized().orthogonal()*1.55
		if woods._stash(spot)<2.2: spot -= along.normalized().orthogonal()*3.1
		if woods._stash(spot)<2.2: spot += along.normalized()*3.
		var near: Array = woods.here.sites.duplicate()
		near.sort_custom(func(a,b): return a.gate.distance_to(way[1])<b.gate.distance_to(way[1]))
		_board(spot,near.slice(0,2),along)

func _site(s: Dictionary) -> void:
	var g := Flora.new()
	g.rng.seed = 400+s.kind
	g.mottle = .12
	var spot := Node3D.new()
	spot.name = "Place%d" % s.kind
	add_child(spot)
	spot.position = woods.from_point(s.at)
	_middle = s.at
	_angle = (s.gate-s.at).angle()
	if s.kind in [Site.BONES,Site.OAK]: _angle -= PI*.5
	spot.rotation.y = -_angle
	[_spring,_embers,_graves,_webs,_bones,_oak,_nest,_circle][s.kind].call(g,s.at)
	var item := g.bake(spot,"Sight")
	item.material_override = Flora.surface_of(Flora.CRAFT)
	item.visibility_range_end = 60.
	var l := OmniLight3D.new()
	l.light_color = GLOWS[s.kind]
	l.light_energy = 1.7
	if s.kind==Site.GRAVES: l.omni_range = 9.5
	l.omni_range = 7.5
	l.position = Vector3(0,2.3,0)
	l.distance_fade_enabled = true
	l.distance_fade_begin = FADE
	l.distance_fade_length = 6.
	spot.add_child(l)
	lights.append(l)

## The open side of a place looks at the trail it is reached by.
var _middle := Vector2.ZERO
var _angle := 0.
func _stand(at: Vector2, r: float, h: float) -> void:
	woods.cylinder(woods.from_point(_middle+(at-_middle).rotated(_angle)),r,h)

## Water that froze in the middle of a leap.
func _spring(g, at: Vector2) -> void:
	_stand(at,1.25,3.)
	for i in 14:
		var d: Vector3 = Flora.flat(i*TAU/14.+.2*sin(i*3.))
		g.gem(d*1.5-Vector3.UP*.05,Vector3(.42,.16+.1*(i%3),.42),Color("5f7480"),6)
	for i in 11:
		var d: Vector3 = Flora.flat(i*2.4)
		var r := .16+.085*i
		var h := 3.2-.22*i
		g.glow = .22
		g.beam(d*r*.7,d*r+Vector3.UP*h*.62,.3,.22,Color("7fc4e6"),5)
		g.glow = .75
		g.beam(d*r+Vector3.UP*h*.62,d*r*1.25+Vector3.UP*h,.22,0.,Color("d5f6ff"),5)
	# Drops that never landed.
	for i in 16:
		var d: Vector3 = Flora.flat(i*2.1)*(1.2+.5*sin(i*1.7))
		g.glow = 1.3
		g.gem(d+Vector3.UP*(1.1+.9*absf(sin(i*2.3))),Vector3(.035,.075,.035),Color("e4fbff"),5)
	g.glow = .12
	for i in 9:
		var a: Vector3 = Flora.flat(i*TAU/9.)
		var b: Vector3 = Flora.flat((i+1)*TAU/9.)
		g.tri(Vector3.UP*.05,a*3.1+Vector3.UP*.035,b*3.1+Vector3.UP*.035,g.shade_of(Color("3f6578")))

## Somebody sneezed in the middle of a fire spell.
func _embers(g, at: Vector2) -> void:
	_stand(at,1.,3.)
	for i in 11:
		var a: Vector3 = Flora.flat(i*TAU/11.)
		var b: Vector3 = Flora.flat((i+1)*TAU/11.)
		g.tri(Vector3.UP*.05,a*3.5+Vector3.UP*.03,b*3.5+Vector3.UP*.03,g.shade_of(Color("1d1718")))
	for i in 7:
		var d: Vector3 = Flora.flat(i*TAU/7.)
		g.beam(d*1.25-Vector3.UP*.1,d*.72+Vector3.UP*(1.5+.9*(i%3)),.4,.1,g.shade_of(Color("2a2022")),6)
		g.glow = 2.
		g.beam(d*1.17+Vector3.UP*.22,d*.86+Vector3.UP*1.15,.12,.03,Color("ff6a22"),4)
		g.glow = 0.
	for i in 6:
		var p := Vector2.from_angle(i*TAU/6.+.5)*3.95
		_stand(at+p,.2,3.)
		var foot := Vector3(p.x,-.1,p.y)
		g.beam(foot,foot+Vector3(.3*sin(i*2.),2.2+.7*sin(i*4.),.3*cos(i*3.)),.19,.04,Color("241c1e"),6)
		g.beam(foot+Vector3.UP*1.3,foot+Vector3(.5*sin(i*5.),1.9,.5*cos(i*5.)),.07,0.,Color("241c1e"),5)
	for i in 30:
		var d: Vector3 = Flora.flat(i*2.4)*(1.3+.07*i)
		g.glow = 1.6 if i%3 else .5
		g.gem(d+Vector3.UP*.06,Vector3(.06,.035,.06),Color("ff8a3c"),5)

## Every stone has a hat. Some of them still fit.
func _graves(g, at: Vector2) -> void:
	_stand(at,1.,1.2)
	var stone := Color("66707a")
	g.box(Vector3(0,.3,0),Vector3(1.05,.66,1.75),g.shade_of(stone))
	g.box(Vector3(.08,.69,.05),Vector3(1.2,.14,1.95),g.shade_of(stone.lightened(.12)),Basis(Vector3.UP,.16))
	g.glow = 1.1
	g.gem(Vector3(-.42,.35,.89),Vector3(.05,.05,.02),Color("9dffd0"),6)
	g.gem(Vector3(-.22,.35,.89),Vector3(.05,.05,.02),Color("9dffd0"),6)
	g.glow = 0.
	for i in 8:
		var p := Vector2.from_angle(i*TAU/8.+TAU/16.)*3.9
		_stand(at+p,.3,1.4)
		var foot := Vector3(p.x,0,p.y)
		var turn := Basis(Vector3.UP,-p.angle()+PI*.5+.3*sin(i*2.))*Basis(Vector3.BACK,.17*sin(i*3.7))*Basis(Vector3.RIGHT,.13*cos(i*2.9))
		var h := .95+.28*(i%3)
		g.box(foot+turn.y*h*.45,Vector3(.72,h,.17),g.shade_of(stone),turn)
		g.gem(foot+turn.y*h*.92,Vector3(.36,.24,.1),g.shade_of(stone),8)
		g.box(foot+turn.y*.02+turn.z*.55,Vector3(.62,.12,.95),g.shade_of(Color("3b332e")),turn)
		for s in [-1.,1.]: g.box(foot+turn*Vector3(0,h*(.6+.09*s),s*.09),Vector3(.38,.03,.02),Color("303841"),turn)
		if i%2:
			# A candle for those who did not come back.
			g.box(foot+turn.z*.62+Vector3.UP*.2,Vector3(.09,.22,.09),Color("d8cfb4"))
			g.glow = 2.6
			g.gem(foot+turn.z*.62+Vector3.UP*.37,Vector3(.035,.075,.035),Color("a8ffd8"),6)
			g.glow = 0.
			continue
		# A pointed hat, bent by the weather.
		var tone: Color = [Color("5c3f78"),Color("3c5f73"),Color("7a4034"),Color("566238")][i/2]
		var top: Vector3 = foot+turn.y*(h*.92+.2)
		g.beam(top,top+Vector3.UP*.03,.34,.33,g.shade_of(tone),9)
		g.beam(top,top+Vector3(.05,.32,0),.2,.11,g.shade_of(tone),8)
		g.beam(top+Vector3(.05,.32,0),top+Vector3(.26,.5,.03),.11,0.,g.shade_of(tone),7)

## The owner is out. The pantry is not empty.
func _webs(g, at: Vector2) -> void:
	_stand(at,.55,2.4)
	var bark := Color("3b3138")
	var feet := []
	for i in 6:
		var p := Vector2.from_angle((i+.5)*TAU/6.)*3.95
		_stand(at+p,.24,4.)
		feet.append(Vector3(p.x,0,p.y))
		g.tube([feet[i]-Vector3.UP*.3,feet[i]*.9+Vector3.UP*1.7,feet[i]*.55+Vector3.UP*3.4,Vector3.UP*4.2],[Vector2.ONE*.25,Vector2.ONE*.18,Vector2.ONE*.12,Vector2.ONE*.05],bark,7)
	var silk := Color("cfd2e6")
	g.glow = .35
	for i in 6:
		for k in 7:
			var t := .2+.11*k
			var a: Vector3 = feet[i]*lerpf(.97,.4,t)+Vector3.UP*lerpf(.8,4.1,t)
			var b: Vector3 = feet[(i+1)%6]*lerpf(.97,.4,t)+Vector3.UP*lerpf(.8,4.1,t)
			if t<.5 and i%2: continue
			var mid: Vector3 = (a+b)*.5*.93-Vector3.UP*.13
			g.beam(a,mid,.011,.011,silk,3)
			g.beam(mid,b,.011,.011,silk,3)
	# Three bundles on threads. One was a mage with good boots.
	for i in 3:
		var d: Vector3 = Flora.flat(i*TAU/3.)*.36
		var y := 1.35+.35*i
		g.beam(d+Vector3.UP*y,Vector3.UP*4.,.016,.012,silk,4)
		g.gem(d+Vector3.UP*(y-.35),Vector3(.27,.62,.27),g.shade_of(Color("b9bccb")),8)
		for k in 4: g.beam(d+Vector3(-.2,y-.55+.17*k,.2),d+Vector3(.22,y-.5+.17*k,-.18),.03,.03,silk,4)
	for s in [-1.,1.]: g.box(Flora.flat(0.)*.36+Vector3(.09*s,.36,.02),Vector3(.13,.2,.27),Color("a8452f") if s>0. else Color("2f6aa8"))
	g.glow = 0.

## He sat down to rest. That was some time ago.
func _bones(g, at: Vector2) -> void:
	_stand(at,.4,.8)
	var bone := Color("cfc4a0")
	g.glow = .07
	for i in 5:
		var z := -2.5+1.25*i
		var w := 3.7-.13*absf(i-2.)*2.
		for s in [-1.,1.]:
			_stand(at+Vector2(s*w,z),.2,3.)
			g.tube([Vector3(s*w,-.25,z),Vector3(s*w*1.02,1.6,z+.1),Vector3(s*w*.72,3.1,z+.15),Vector3(s*.2,3.75,z+.05)],[Vector2.ONE*.1,Vector2.ONE*.17,Vector2.ONE*.16,Vector2.ONE*.12],g.shade_of(bone),7)
		g.gem(Vector3(0,3.8,z),Vector3(.36,.27,.34),g.shade_of(bone),7)
		g.beam(Vector3(0,3.9,z),Vector3(0,4.35,z+.2),.1,0.,bone,5)
	for s in [-1.,1.]:
		g.glow = .9
		for k in 4: g.gem(Vector3(s*(1.15+.3*k),.1,-4.4+.35*k),Vector3(.08,.1,.08),Color("ffe2a0"),6)
	g.glow = .22
	# The skull looks at whoever comes.
	var head := Vector3(0,.95,-4.9)
	_stand(at+Vector2(0,-4.9),1.15,2.)
	g.tube([head+Vector3(0,.1,-1.25),head+Vector3(0,.2,-.95),head+Vector3(0,.25,-.2),head+Vector3(0,.12,.55),head+Vector3(0,-.02,.98)],[Vector2(.3,.3),Vector2(.95,.8),Vector2(1.2,1.),Vector2(1.,.85),Vector2(.72,.6)],bone,12)
	g.gem(head+Vector3(0,0,.95),Vector3(.74,.62,.1),g.shade_of(bone),8)
	g.box(head+Vector3(0,-.72,.55),Vector3(1.15,.5,.8),g.shade_of(bone.darkened(.1)))
	for s in [-1.,1.]: g.beam(head+Vector3(s*.75,-.1,.7),head+Vector3(s*.3,-.25,1.08),.16,.1,g.shade_of(bone),6)
	g.glow = 0.
	for s in [-1.,1.]: g.gem(head+Vector3(s*.43,.14,1.02),Vector3(.27,.3,.16),Color("171318"),8)
	g.gem(head+Vector3(0,-.24,1.1),Vector3(.12,.17,.1),Color("171318"),6)
	for k in 6: g.box(head+Vector3(-.45+.18*k,-.62,1.02),Vector3(.13,.2+.05*(k%2),.07),Color("eee3bd"))
	g.glow = 1.6
	for s in [-1.,1.]: g.gem(head+Vector3(s*.43,.12,1.19),Vector3(.07,.07,.04),Color("ffdf8a"),6)
	g.glow = .07
	g.gem(Vector3(0,.25,0),Vector3(.4,.3,.3),g.shade_of(bone),7)
	g.beam(Vector3(-.5,.2,.2),Vector3(.55,.25,-.15),.11,.09,bone,6)

## Lightning hit it twice: the first time it argued.
func _oak(g, at: Vector2) -> void:
	_stand(at,1.45,6.)
	var bark := Color("4a382f")
	for s in [-1.,1.]:
		g.tube([Vector3(s*.62,-.3,0),Vector3(s*.95,1.5,.1),Vector3(s*1.9,3.5,.15),Vector3(s*3.4,5.2,.5)],[Vector2(.78,1.2),Vector2(.6,.86),Vector2(.5,.56),Vector2(.1,.1)],bark,9)
		g.tube([Vector3(s*1.3,3.2,.1),Vector3(s*1.2,4.6,-.7),Vector3(s*1.7,6.2,-1.2)],[Vector2.ONE*.3,Vector2.ONE*.2,Vector2.ONE*.03],bark,7)
		g.tube([Vector3(s*2.1,4.3,.3),Vector3(s*3.2,4.5,-.5),Vector3(s*3.9,5.1,-.4)],[Vector2.ONE*.17,Vector2.ONE*.1,Vector2.ONE*.01],bark,6)
		# The inside is pale and still warm.
		g.glow = .55
		g.tube([Vector3(s*.3,.1,0),Vector3(s*.5,1.6,.1),Vector3(s*1.42,3.5,.15)],[Vector2(.3,.9),Vector2(.24,.62),Vector2(.1,.3)],Color("c98a4c"),7)
		g.glow = 0.
		for k in 4:
			var d := Vector3(s,0,-1.+.65*k).normalized()
			g.beam(d*.9+Vector3.UP*.45,d*(1.75+.2*(k%2))-Vector3.UP*.08,.3,.05,g.shade_of(bark),6)
	# What is left of the lightning still jumps in the gap.
	g.glow = 2.2
	for side in [-.62,0.,.62]:
		var last := Vector3(0,.1,side)
		for k in 8:
			var wide := .1+.05*k
			var next := Vector3(wide*(1. if k%2 else -1.),.1+.36*(k+1),side*(1.-.06*k))
			g.beam(last,next,.045,.04,Color("ffe98f"),4)
			last = next
	g.glow = 0.

## It is a bird. It only looks like a hill when it sleeps, and tonight it flies.
func _nest(g, at: Vector2) -> void:
	_stand(at,1.15,2.6)
	g.tube([Vector3(0,-.3,0),Vector3(.05,.7,0),Vector3(0,1.55,0)],[Vector2.ONE*1.15,Vector2.ONE*.85,Vector2.ONE*1.1],Color("4d3d33"),10)
	for i in 74:
		var a := i*2.399
		var level := i%5
		var r := 1.05+.17*level
		var p: Vector3 = Flora.flat(a)*r+Vector3.UP*(1.5+.17*level)
		var along: Vector3 = Flora.flat(a+PI*.5+.35*sin(i*1.9))*(.55+.2*sin(i*3.1))+Vector3.UP*.13*sin(i*2.7)
		g.beam(p-along,p+along,.045,.03,g.shade_of(Color("7b6248") if i%3 else Color("57463a")),5)
	for i in 3:
		g.glow = .5
		g.gem(Flora.flat(i*2.1)*.42+Vector3.UP*2.12,Vector3(.33,.46,.33),[Color("a9bdf2"),Color("c7b2ee"),Color("9fdde8")][i],9)
	g.glow = .3
	for i in 9:
		var d: Vector3 = Flora.flat(i*2.2)*(2.9+.5*sin(i*2.))
		g.rag(d+Vector3.UP*.08,d+Vector3(.5*cos(i*1.),.05,.5*sin(i*1.)),Vector3(.06,0,.06),Vector3(.01,.01,0),Color("8f9fe0"),.02)
	g.glow = 0.

## Nine stones had a meeting. It is not over.
func _circle(g, at: Vector2) -> void:
	_stand(at,.95,1.)
	g.gem(Vector3(0,.4,0),Vector3(1.05,.5,1.05),g.shade_of(Color("59656c")),9)
	g.beam(Vector3(0,.74,0),Vector3(0,.87,0),.84,.8,Color("6b7980"),9)
	g.glow = 1.5
	g.hoop(Vector3(0,.885,0),.62,.05,GLOWS[7],0.,TAU,24,false)
	g.glow = 0.
	for i in 9:
		if i==8: continue
		var p := Vector2.from_angle(i*TAU/9.+.6)*3.95
		_stand(at+p,.42,2.5)
		var foot := Vector3(p.x,0,p.y)
		var h := 2.+.55*sin(i*2.6)
		var turn := Basis(Vector3.UP,-p.angle()+PI*.5)*Basis(Vector3.BACK,.08*sin(i*3.))
		g.tube([foot-Vector3.UP*.3,foot+turn.y*h*.5,foot+turn.y*h],[Vector2(.45,.34),Vector2(.4,.3),Vector2(.2,.16)],Color("5b6870"),7)
		g.glow = 1.3
		var face: Vector3 = -Vector3(p.x,0,p.y).normalized()
		for k in 3: g.box(foot+turn.y*h*(.38+.15*k)+face*.36,Vector3(.16,.03,.05),GLOWS[7],turn*Basis(Vector3.BACK,.6*(k-1)))
		g.glow = 0.

## A plank with a point. The names can be read from the trail.
func _board(at: Vector2, places: Array, toward: Vector2) -> void:
	var foot: Vector3 = woods.from_point(at)
	var g := Flora.new()
	g.rng.seed = hash(at)
	g.mottle = .1
	var turn := Basis(Vector3.UP,-toward.angle())
	var wood := Color("7d5c40")
	for i in places.size():
		var y := 1.62-.4*i
		var lean: Basis = turn*Basis(Vector3.BACK,.05*sin(at.x+i*2.))
		# In front of the post on both sides, or it hides the first letter.
		var middle := foot+Vector3.UP*y+lean.x*.62
		g.box(middle,Vector3(1.5,.3,.06),g.shade_of(wood),lean)
		for s in [-1.,1.]: g.tri(middle+lean*Vector3(.75,-.21,.03*s),middle+lean*Vector3(1.02,0,0),middle+lean*Vector3(.75,.21,.03*s),wood) if s<0. else g.tri(middle+lean*Vector3(.75,.21,.03),middle+lean*Vector3(1.02,0,0),middle+lean*Vector3(.75,-.21,.03),wood)
		for s in [-1.,1.]:
			var words := Label3D.new()
			words.text = Wilds.NAMES[places[i].kind]
			words.font = preload("res://ui/Lora.ttf")
			words.font_size = 46
			words.pixel_size = .0034
			words.modulate = Color("f4dfae")
			words.outline_size = 10
			words.outline_modulate = Color("2a1a12")
			words.double_sided = false
			words.visibility_range_end = 13.
			add_child(words)
			words.transform = Transform3D(lean if s>0. else lean*Basis(Vector3.UP,PI),middle+lean.x*.16+lean.z*.036*s)
			boards.append(words)
	if places.size()>1:
		g.beam(foot-Vector3.UP*.2,foot+Vector3.UP*2.,.07,.055,wood.darkened(.2),6)
		_middle = at
		_stand(at,.12,2.)
	var item := g.bake(self,"Board")
	item.material_override = Flora.surface_of(Flora.CRAFT)
	item.visibility_range_end = 40.

func _process(dt: float) -> void:
	clock += dt
	for i in lights.size(): lights[i].light_energy = 1.7+.3*sin(clock*1.3+i*2.)
