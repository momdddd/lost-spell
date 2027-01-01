extends "res://threat/flesh.gd"
## Shared meshes of the forest. woods.gd decides where they stand, and only
## woods.gd owns collision: nothing here may change where a mage can walk.
## Trees are 12 m tall with a trunk radius of .34 and a crown radius of 2.1.
const TALL := 12.
const GIRTH := .34
const CROWN := 2.1
const WOOD := Color("7d6673")
const NEEDLE := Color("2f5f54")
const MOSS := Color("4d7a4f")
const SHADER := preload("res://world/forest.gdshader")
const STILL := preload("res://world/forest_still.gdshader")
## Drawn with fewer facets from a few steps away. Same outline, same dice.
const LAYERED := ["caps","fern","grass","shrub","bells","pebbles","litter","reed","trunk","crown","weep"]
enum { BARK_KIND, LEAF, STONE, SOIL, CRAFT }
var bow := 0.
## Set while the lighter version of a piece is being built.
var plain := false
static var _grain: ImageTexture3D
static var library := {}
static var surfaces := {}
## Triangles of every piece, for shapes that stop the camera.
static var hulls := {}

static func surface_of(kind: int, still := false) -> ShaderMaterial:
	var key := kind+(100 if still else 0)
	if not surfaces.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = STILL if still else SHADER
		mat.set_shader_parameter("kind",kind)
		mat.set_shader_parameter("grain_box",grain())
		surfaces[key] = mat
	return surfaces[key]

## 64 x 64 x 64 random grey points that repeat without a seam.
static func grain() -> ImageTexture3D:
	if _grain: return _grain
	var dice := RandomNumberGenerator.new()
	dice.seed = 64
	var sheets: Array[Image] = []
	for z in 64:
		var bytes := PackedByteArray()
		bytes.resize(4096)
		for i in range(0,4096,4): bytes.encode_u32(i,dice.randi())
		sheets.append(Image.create_from_data(64,64,false,Image.FORMAT_R8,bytes))
	_grain = ImageTexture3D.new()
	_grain.create(Image.FORMAT_R8,64,64,64,false,sheets)
	return _grain

## Everything below that casts a shadow gets a material without wind, or a
## windless twin for the shadow alone. A lamp then keeps its finished shadow
## until something really moves near it.
static func calm(root: Node) -> void:
	for item: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if item.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_ON or not item.mesh is ArrayMesh: continue
		var mat := item.material_override as ShaderMaterial
		if not mat or not mat.shader in [SHADER,SURFACE]: continue
		var quiet := surface_of(mat.get_shader_parameter("kind"),true) if mat.shader==SHADER else still_surface()
		var uv: PackedVector2Array = item.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		var sways := false
		for v in uv:
			if v.y>0.:
				sways = true
				break
		if not sways:
			item.material_override = quiet
			continue
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var twin := MeshInstance3D.new()
		twin.name = "Shadow"
		twin.mesh = item.mesh
		twin.material_override = quiet
		twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		item.add_child(twin)

## Every mesh is built once per run of the game and then only placed.
static func piece(title: String, variant: int, simple := false) -> ArrayMesh:
	var key := title+str(variant)+("-" if simple else "")
	if not library.has(key):
		var g = load("res://world/flora.gd").new()
		g.plain = simple
		g.rng.seed = (title+str(variant)).hash()
		g.mottle = .13
		g.call("_"+title,variant)
		library[key] = g._finish()
		hulls[key] = g.vertices
	return library[key]

func _finish() -> ArrayMesh:
	var holder := Node3D.new()
	var mesh: ArrayMesh = bake(holder,"Piece").mesh
	holder.free()
	return mesh

## The dice must fall the same way in both versions, or a fern would change its
## shape in front of the player. So the full part is built, its dice are kept,
## and then it is replaced by a part with fewer sides.
func tube(points: Array, radii: Array, tint: Color, sides := 9, second := Color.TRANSPARENT) -> void:
	var start := vertices.size()
	super(points,radii,tint,sides,second)
	if not plain: return
	var dice := rng.state
	_drop(start)
	# Open ends: nobody sees them from there.
	var thin := 3 if sides<7 else 4
	var before := []
	for i in points.size():
		var dir: Vector3 = (points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		var x := Vector3.RIGHT if absf(dir.x)<.8 else Vector3.BACK
		x = (x-dir*x.dot(dir)).normalized()
		var z := x.cross(dir)
		var r: Vector2 = radii[i]
		var ring := []
		for k in thin: ring.append(points[i]+x*cos(TAU*k/thin)*r.x+z*sin(TAU*k/thin)*r.y)
		for k in (thin if i else 0):
			var n := (k+1)%thin
			quad(before[k],before[n],ring[n],ring[k],shade_of(tint if second.a==0. or (k+i)%3 else second))
		before = ring
	rng.state = dice

func beam(a: Vector3, b: Vector3, r1: float, r2: float, tint: Color, sides := 6, capped := true) -> void:
	super(a,b,r1,r2,tint,mini(sides,3) if plain else sides,capped and not plain)

func gem(center: Vector3, half_size: Vector3, tint: Color, sides := 6, spin := 0.0) -> void:
	super(center,half_size,tint,(3 if sides<7 else 4) if plain else sides,spin)

func _drop(start: int) -> void:
	vertices.resize(start)
	normals.resize(start)
	colors.resize(start)
	effects.resize(start)

static func hull(title: String, variant: int) -> PackedVector3Array:
	piece(title,variant)
	return hulls[title+str(variant)]

static func flat(a: float) -> Vector3:
	return Vector3(cos(a),0,sin(a))

func rr(lo: float, hi: float) -> float:
	return rng.randf_range(lo,hi)

## Ridged trunk: every second side stands out, more so near the ground.
func _stem(sides: int, rings: Array) -> void:
	var before := []
	# The same for the detailed trunk and its plain twin.
	var phase := bow
	for r in rings:
		var y: float = r[0]
		var ring := []
		for k in sides:
			var a := TAU*k/sides+.05*y
			var ridge := 1.+(.13 if k%2 else -.07)+.1*sin(a*3.+phase+y*.5)
			var bend := Vector3(.1*sin(y*.55+phase),0,.1*cos(y*.47+phase))*smoothstep(0.,2.5,y)*(1.-y/TALL)
			ring.append(Vector3(cos(a)*r[1]*ridge,y,sin(a)*r[1]*ridge)+bend)
		for k in (sides if before else 0):
			var n := (k+1)%sides
			quad(before[k],ring[k],ring[n],before[n],shade_of(WOOD))
		before = ring

func _limb(at: Vector3, out: Vector3, length: float, width: float, rise: float, twigs: int, drape: bool) -> void:
	var side := out.cross(Vector3.UP)
	var p1 := at+out*length*.36+Vector3.UP*rise*length*.12+side*rr(-.1,.1)
	var p2 := at+out*length*.72+Vector3.UP*rise*length*.45+side*rr(-.16,.16)
	var p3 := at+out*length+Vector3.UP*rise*length*.95
	tube([at-out*.12,p1,p2,p3],[Vector2.ONE*width,Vector2.ONE*width*.66,Vector2.ONE*width*.36,Vector2.ONE*.006],WOOD,6)
	for i in twigs:
		var root := p1.lerp(p3,rr(.1,.75))
		var d := (out*rr(.2,.9)+side*(1. if i%2 else -1.)*rr(.5,1.)+Vector3.UP*rr(.1,1.1)).normalized()
		var l := length*rr(.22,.42)
		beam(root,root+d*l,width*.24,.003,shade_of(WOOD),4,false)
		beam(root+d*l*.5,root+d*l*.5+(d+Vector3.UP*.7+out*.3).normalized()*l*.5,width*.13,.002,shade_of(WOOD),3,false)
	if drape:
		# Beard moss.
		for i in 4:
			var root := at.lerp(p2,.3+.2*i)+Vector3.DOWN*.03
			rag(root,root+Vector3.DOWN*rr(.3,.85)+out*.04,(p2-at).normalized()*rr(.05,.11),side*.03,MOSS.lerp(Color("7fa08a"),rng.randf()),.03)

func _trunk(variant: int) -> void:
	var dead := variant>=5
	bow = variant*1.3
	_stem(12,[[-.6,.62],[-.05,.54],[.22,.43],[.6,.375],[1.3,.335],[2.3,.305],[3.4,.28],[5.,.235],[7.2,.165],[9.6,.085],[11.9,.008]])
	for i in 7:
		var d := flat(i*TAU/7.+rr(-.2,.2))
		var s := d.cross(Vector3.UP)*rr(-.28,.28)
		var l := rr(1.,1.55)
		tube([d*.2+Vector3.UP*.72,d*.45+Vector3.UP*.24,d*l*.68+s*.5+Vector3.UP*.07,d*l+s+Vector3.DOWN*.22],[Vector2.ONE*.13,Vector2(.13,.15),Vector2(.075,.09),Vector2.ONE*.02],WOOD,6)
		if i%2: tube([d*l*.6+s*.4+Vector3.UP*.08,d*l*.85-s*.9+Vector3.UP*.02,d*l*1.1-s*1.6+Vector3.DOWN*.2],[Vector2.ONE*.05,Vector2.ONE*.04,Vector2.ONE*.01],WOOD,5)
	# Loose plates of bark.
	for i in 12:
		var d := flat(i*2.4)
		var y := rr(.5,4.2)
		var r := lerpf(.37,.25,y/4.2)
		rag(d*r*1.04+Vector3.UP*(y+.3),d*r*1.2+Vector3.UP*(y-.3),d.cross(Vector3.UP)*rr(.05,.1),d*.03,WOOD.lightened(.06))
	for i in (11 if dead else 6):
		var y := rr(2.4,8.6) if dead else rr(2.1,4.4)
		_limb(Vector3.UP*y,flat(i*2.4+variant),rr(1.1,2.5) if dead else rr(.55,1.5),lerpf(.13,.05,y/9.),rr(.1,1.) if dead else rr(-.25,.5),5 if dead else 3,i%2==0)
	# A knot hole with a rim. Something may live in there.
	if variant%3==0:
		var a := rr(0,TAU)
		var at := flat(a)*.325+Vector3.UP*1.75
		var s := flat(a).cross(Vector3.UP)
		for k in 9:
			var u := TAU*k/9.
			var w := TAU*(k+1)/9.
			beam(at+s*cos(u)*.12+Vector3.UP*sin(u)*.19,at+s*cos(w)*.12+Vector3.UP*sin(w)*.19,.04,.04,shade_of(WOOD.lightened(.1)),5,false)
			tri(at+flat(a)*.015,at+flat(a)*.012+s*cos(u)*.12+Vector3.UP*sin(u)*.19,at+flat(a)*.012+s*cos(w)*.12+Vector3.UP*sin(w)*.19,Color("120c16"))
	# Shelf fungi climb one side.
	var turn := rr(0,TAU)
	for i in (6 if variant%2 else 3):
		var a := turn+rr(-.5,.5)
		var y := .7+.27*i+rr(-.08,.08)
		var out := flat(a)
		var r := rr(.09,.19)
		var at := out*.32+Vector3.UP*y
		var tone := Color("c98b5a") if variant%2 else Color("9fe0cf")
		glow = 0. if variant%2 else .55
		for k in 6:
			var u := -PI*.5+PI*k/6.
			var w := -PI*.5+PI*(k+1)/6.
			var p := at+flat(a+u)*r*(.6+.5*cos(u))
			var q := at+flat(a+w)*r*(.6+.5*cos(w))
			tri(at+Vector3.UP*.045,q,p,shade_of(tone))
			tri(at+Vector3.DOWN*.05,p,q,shade_of(Color("efe0c0")))
		glow = 0.
	if variant%2==0:
		# Ivy winds around the trunk.
		for i in 46:
			var y := .1+i*.075
			var a := turn+i*.21+.5*sin(i*.7)
			var d := flat(a)
			var p := d*(lerpf(.43,.31,clampf(y/2.,0.,1.))+.02)+Vector3.UP*y
			var s := d.cross(Vector3.UP)
			var l := rr(.06,.11)
			wind = .006
			var tone := shade_of(Color("47805a"))
			tri(p,p+s*l+Vector3.UP*l*.3+d*.03,p+Vector3.DOWN*l*1.3+d*.05,tone)
			tri(p,p+Vector3.DOWN*l*1.3+d*.05,p-s*l+Vector3.UP*l*.3+d*.03,tone.darkened(.12))
			wind = 0.

## Drooping fir boughs in uneven tiers.
func _crown(variant: int) -> void:
	var tiers := 8
	for j in tiers:
		var t := float(j)/(tiers-1)
		var y := lerpf(3.9,11.1,pow(t,.92))+rr(-.15,.15)
		var span := CROWN*lerpf(1.08,.2,t)
		var count := roundi(lerpf(11.,6.,t))
		var tone := NEEDLE.darkened(.3*(1.-t)).lerp(Color("4b7a63"),.15+.25*t)
		for i in count:
			if j<3 and rng.randf()<.08: continue
			_bough(Vector3.UP*(y+rr(-.18,.25)),flat(TAU*(i+rr(-.25,.25))/count+j*.6),span*rr(.78,1.14),lerpf(.62,.36,t),tone)
	tube([Vector3.UP*10.6,Vector3.UP*11.5,Vector3.UP*12.1],[Vector2.ONE*.16,Vector2.ONE*.07,Vector2.ONE*.005],NEEDLE,5)

func _bough(at: Vector3, out: Vector3, length: float, fall: float, tone: Color) -> void:
	var side := out.cross(Vector3.UP)
	var spine := [at+Vector3.UP*.22,at+out*length*.36+Vector3.UP*.16,at+out*length*.72-Vector3.UP*length*fall*.3,at+out*length-Vector3.UP*length*fall*.72]
	var wide := [.1,.34,.29,.0]
	for i in 3:
		var a: Vector3 = spine[i]
		var b: Vector3 = spine[i+1]
		for s in [-1.,1.]:
			wind = .018*(i+1)
			# Saw-toothed halves hang from the spine.
			var w0: float = wide[i]*length
			var w1: float = wide[i+1]*length
			var outer: Vector3 = a.lerp(b,.25)+side*s*maxf(w0,.14*length)+Vector3.DOWN*w0*.5
			var tooth: Vector3 = a.lerp(b,1.08)+side*s*(w1+.1*length)+Vector3.DOWN*(w1*.62+.1*length)
			tri(a,outer,a.lerp(b,.6),shade_of(tone))
			tri(a.lerp(b,.3),tooth,b,shade_of(tone.lightened(.05*(i+1))))
			if i<2 and plain: shade_of(tone)
			elif i<2:
				var drip: Vector3 = a.lerp(b,.75)+side*s*w1*.5+Vector3.DOWN*(.24*length)
				tri(a.lerp(b,.45)+side*s*w1*.3,drip,b+side*s*w1*.35,shade_of(tone.darkened(.16)))
	wind = 0.

## Seen only through the fog.
func _farcrown(_variant: int) -> void:
	for j in 5:
		var t := j/4.
		var y := lerpf(3.6,10.2,t)
		var span := CROWN*lerpf(1.1,.34,t)
		var tone := NEEDLE.darkened(.2*(1.-t))
		for i in 9:
			var a := flat(TAU*i/9.+j*.7)*span*(1. if i%2 else .78)+Vector3.UP*(y-(.9 if i%2 else .35)*(1.-.5*t))
			var b := flat(TAU*(i+1)/9.+j*.7)*span*(.78 if i%2 else 1.)+Vector3.UP*(y-(.35 if i%2 else .9)*(1.-.5*t))
			tri(a,Vector3.UP*(y+2.1),b,shade_of(tone))

func _fartrunk(variant: int) -> void:
	bow = variant*1.3
	_stem(6,[[-.6,.55],[.3,.4],[3.,.29],[7.,.17],[11.9,.01]])
	if variant>=5:
		for i in 7:
			var y := 2.6+.9*i
			var d := flat(i*2.4+variant)
			beam(Vector3.UP*y,Vector3.UP*(y+.7)+d*rr(1.,2.1),.09,.005,shade_of(WOOD),4,false)

## Base radius 1, height 1. Ledges, a flat foot and a few chips around it.
func _rock(variant: int) -> void:
	var tone := Color("6d7d87") if variant%2 else Color("5f6c7a")
	var rings := []
	var sides := 11
	var phase := rr(0,TAU)
	var shift := flat(phase)*.16
	for j in 6:
		var y: float = [-.34,.06,.36,.66,.88,1.][j]
		var r: float = [1.12,1.05,.97,.84,.58,.16][j]
		var ring := []
		for k in sides:
			var a := TAU*k/sides
			# Broad flat cuts keep it angular.
			var cut := 1.-.17*pow(absf(sin(a*1.5+phase)),3.)-.1*pow(absf(cos(a*2.5+j*.35)),4.)
			ring.append(flat(a+.07*j)*r*cut*rr(.95,1.05)+Vector3.UP*(y+rr(-.035,.035))+shift*clampf(y,0.,1.))
		rings.append(ring)
	for j in 5:
		for k in sides:
			var n := (k+1)%sides
			if (k+j)%2:
				tri(rings[j][k],rings[j+1][k],rings[j+1][n],shade_of(tone))
				tri(rings[j][k],rings[j+1][n],rings[j][n],shade_of(tone))
			else:
				tri(rings[j][k],rings[j+1][k],rings[j][n],shade_of(tone))
				tri(rings[j][n],rings[j+1][k],rings[j+1][n],shade_of(tone))
	for k in sides: tri(rings[5][k],shift+Vector3.UP*1.03,rings[5][(k+1)%sides],shade_of(tone))
	for k in 5:
		var d := flat(k*2.4+phase)*rr(1.05,1.3)
		gem(d,Vector3(rr(.07,.17),rr(.05,.12),rr(.07,.15)),shade_of(tone),6,rr(0,2))

## Standing stone with a carved spiral. Base radius .66, height 1, glows a little.
func _menhir(variant: int) -> void:
	var tone := Color("64747f")
	var sides := 7
	var rings := []
	for j in 7:
		var t := j/6.
		var ring := []
		for k in sides:
			var a := TAU*k/sides+.06*j
			ring.append(flat(a)*lerpf(.68,.34,t)*rr(.93,1.06)+Vector3.UP*(t-.03+(rr(-.035,.035) if j else -.1)))
		rings.append(ring)
	for j in 6:
		for k in sides:
			var n := (k+1)%sides
			tri(rings[j][k],rings[j+1][k],rings[j+1][n],shade_of(tone))
			tri(rings[j][k],rings[j+1][n],rings[j][n],shade_of(tone))
	var peak := flat(variant)*.1+Vector3.UP*1.05
	for k in sides: tri(rings[6][k],peak,rings[6][(k+1)%sides],shade_of(tone))

func _grass(variant: int) -> void:
	for i in 11:
		var d := flat(i*2.4+variant)
		var s := d.cross(Vector3.UP)
		var root := d*rr(.02,.17)+Vector3.DOWN*.04
		var h := rr(.55,1.15)
		var lean := rr(.12,.5)
		var w := rr(.016,.03)
		var tone := shade_of(Color("3f7059").lerp(Color("86a065"),rng.randf()*.8))
		var mid := root+Vector3.UP*h*.55+d*lean*.3
		var tip := root+Vector3.UP*h*rr(.82,1.)+d*lean
		if plain:
			wind = .03
			tri(root-s*w*1.3,root+s*w*1.3,tip,tone.darkened(.1))
			wind = 0.
			continue
		quad(root-s*w,root+s*w,mid+s*w*.8,mid-s*w*.8,tone.darkened(.2))
		wind = .05
		tri(mid-s*w*.8,mid+s*w*.8,tip,tone)
		wind = 0.
	# Seed heads on some tufts.
	if variant==2:
		for i in 3:
			var d := flat(i*2.1)
			var top := d*.2+Vector3.UP*rr(1.1,1.35)
			beam(d*.04,top,.006,.004,Color("7f9468"),3,false)
			wind = .04
			for k in 4: gem(top+Vector3.DOWN*.06*k+d*.01,Vector3(.016,.035,.016),shade_of(Color("c2a878")),4)
			wind = 0.

func _fern(variant: int) -> void:
	var fronds := 8
	for i in fronds:
		var d := flat(TAU*(i+rr(-.25,.25))/fronds)
		var s := d.cross(Vector3.UP)
		var l := rr(.7,1.05)
		var tone := shade_of(Color("3d7a56") if variant else Color("5a7f4a"))
		var last := Vector3.DOWN*.03
		for k in range(1,8):
			var t := k/7.
			var p := d*l*t+Vector3.UP*l*(1.25*t-1.05*t*t)*rr(.96,1.04)
			wind = .03*t
			var w := .2*l*sin(PI*minf(1.,t*.82+.2))
			# Every second pair of leaves, each as long as two.
			if plain and k%2==0: continue
			for side in [-1.,1.]:
				var tip: Vector3 = p+s*side*w+d*.07*l-Vector3.UP*w*.35
				tri(last,tip,p.lerp(last,-.12),tone.lightened(.03*k) if side>0. else tone.darkened(.1))
			last = p
		wind = 0.
	# A young curl in the middle.
	var curl := []
	for k in 7: curl.append(Vector3(.05*sin(k*.9)*k/6.,.1*k-.012*maxf(0.,k-4)*k,.03*cos(k*1.1)))
	tube(curl,[.014,.014,.013,.012,.012,.011,.004].map(func(r): return Vector2(r,r)),Color("7f9a58"),5)

func _shrub(variant: int) -> void:
	for i in 6:
		var d := flat(i*2.4)
		var top := d*rr(.2,.45)+Vector3.UP*rr(.45,.95)
		tube([d*.03,top*.5+Vector3.UP*.06,top],[Vector2.ONE*.018,Vector2.ONE*.012,Vector2.ONE*.003],WOOD,4)
		for k in 9:
			var p := (d*.03).lerp(top,.35+.08*k)
			var out := flat(k*2.4+i)
			var s := out.cross(Vector3.UP)
			var l := rr(.09,.16)
			var tone := shade_of(Color("3b6b52") if variant else Color("6a5a45"))
			wind = .022
			tri(p,p+out*l*.55+s*l*.38,p+out*l+Vector3.DOWN*l*.2,tone)
			tri(p,p+out*l+Vector3.DOWN*l*.2,p+out*l*.55-s*l*.38,tone.darkened(.13))
			wind = 0.
		if i%2==0:
			glow = .5
			for k in 3: gem(top+flat(k*2.1)*.035+Vector3.DOWN*.03,Vector3.ONE*.021,Color("e2604f") if variant else Color("8fd8ff"),6)
			glow = 0.

## Small brown and honey caps. Never violet: that means a shrieker.
func _caps(variant: int) -> void:
	var tone: Color = [Color("c27a45"),Color("e0b46a"),Color("9a5a44")][variant]
	for i in 6:
		var at := flat(i*2.4)*rr(.03,.2)
		var h := rr(.08,.24)
		var r := h*rr(.36,.55)
		var lean := flat(i*1.7)*.03
		tube([at+Vector3.DOWN*.03,at+lean*.5+Vector3.UP*h*.5,at+lean+Vector3.UP*h],[Vector2.ONE*r*.3,Vector2.ONE*r*.22,Vector2.ONE*r*.24],Color("e6d8bd"),5)
		var c := at+lean+Vector3.UP*h
		if plain:
			# A cone over a flat underside. The full cap uses 64 dice.
			var dice := rng.state
			for n in 64: shade_of(tone)
			var after := rng.state
			rng.state = dice
			for k in 6:
				var a := c+flat(k*TAU/6.)*r+Vector3.UP*.005
				var b := c+flat((k+1)*TAU/6.)*r+Vector3.UP*.005
				tri(a,c+Vector3.UP*r*.78,b,shade_of(tone))
				tri(a,b,c,tone.darkened(.2))
			rng.state = after
			continue
		tube([c+Vector3.UP*-.012,c+Vector3.UP*.005,c+Vector3.UP*r*.45,c+Vector3.UP*r*.72],[Vector2.ONE*r*.3,Vector2.ONE*r,Vector2.ONE*r*.74,Vector2.ONE*r*.12],tone,8,tone.lightened(.12))

## Night bells: a bent stalk, two leaves and glowing cups.
func _bells(variant: int) -> void:
	for i in 3+variant:
		var d := flat(i*2.1+variant)
		var s := d.cross(Vector3.UP)
		var h := rr(.3,.55)
		var at := d*rr(.03,.12)
		var top := at+Vector3.UP*h+d*.1
		tube([at+Vector3.DOWN*.04,at+Vector3.UP*h*.6,top,top+d*.1+Vector3.DOWN*.05],[Vector2.ONE*.009,Vector2.ONE*.008,Vector2.ONE*.006,Vector2.ONE*.004],Color("4b8a74"),4)
		for k in 2:
			var leaf := d.rotated(Vector3.UP,1.4+k*2.6)
			rag(at,at+leaf*.2+Vector3.UP*.17,leaf.cross(Vector3.UP)*.03,Vector3.UP*.05,Color("3f7f66"),.006)
		for k in 3:
			var c := at.lerp(top,.72+.14*k)+d*(.04+.035*k)+s*(.035 if k%2 else -.035)
			wind = .012
			glow = 1.5
			if plain:
				beam(c+Vector3.DOWN*.085,c,.05,.006,Color("93fce8"),3)
				glow = 0.
				wind = 0.
				continue
			for u in 5:
				var e := flat(u*TAU/5.)
				var f := flat((u+1)*TAU/5.)
				quad(c,c+e*.026+Vector3.DOWN*.022,c+(e+f)*.5*.05+Vector3.DOWN*.085,c+f*.026+Vector3.DOWN*.022,Color("93fce8"))
			glow = 2.4
			gem(c+Vector3.DOWN*.055,Vector3(.008,.018,.008),Color("fff2b0"),4)
			glow = 0.
			wind = 0.

## Fallen leaves, a twig and a cone, all of it flat enough to step over.
func _litter(variant: int) -> void:
	for i in 9:
		var at := flat(i*2.4)*rr(.05,.42)+Vector3.UP*rr(.012,.035)
		var d := flat(rr(0,TAU))
		var s := d.cross(Vector3.UP)*rr(.022,.04)
		var l := rr(.05,.095)
		var tone := shade_of([Color("a2643a"),Color("7e4c3a"),Color("b08a4a"),Color("58664a")][(i+variant)%4])
		tri(at-d*l,at+s+Vector3.UP*.016,at+d*l,tone)
		tri(at-d*l,at+d*l,at-s+Vector3.UP*.02,tone.darkened(.15))
	if variant==1:
		tube([Vector3(-.3,.02,.05),Vector3(-.05,.045,0),Vector3(.3,.02,.1)],[Vector2.ONE*.016,Vector2.ONE*.013,Vector2.ONE*.004],WOOD,5)
		beam(Vector3(-.05,.04,0),Vector3(.1,.05,-.16),.009,.003,WOOD,4)
	elif variant==2:
		for k in 4: beam(Vector3(.1+.03*k,.035,0),Vector3(.13+.03*k,.035,0),.036-.006*k,.018-.003*k,shade_of(Color("7d5a42")),7)

func _pebbles(variant: int) -> void:
	for i in 7:
		var at := flat(i*2.4+variant)*rr(.03,.4)
		var r := rr(.025,.085)
		gem(at+Vector3.UP*r*.16,Vector3(r,r*.5,r*.78),shade_of(Color("7f858a") if i%3 else Color("a2937c")),7,rr(0,2))

## A root that crossed the trail long ago. Lies along X, one metre each way.
func _creeper(variant: int) -> void:
	var points := []
	var radii := []
	for i in 8:
		var t := i/7.
		points.append(Vector3(lerpf(-1.1,1.1,t),.018+.03*sin(t*9.+variant),.13*sin(t*7.+variant*2.)))
		radii.append(Vector2.ONE*lerpf(.062,.016,t))
	tube(points,radii,WOOD,6)
	for i in [2,4,5]:
		var d := Vector3(.4,-.02,.34*(1. if i%2 else -1.))
		tube([points[i],points[i]+d*.6+Vector3.UP*.01,points[i]+d],[Vector2.ONE*.032,Vector2.ONE*.022,Vector2.ONE*.006],WOOD,5)

## Unit web in the XY plane, threads thicker than life so they can be seen.
func _web(variant: int) -> void:
	glow = .32
	var tone := Color("b9d6de")
	var arms := 11
	var thread := func(a: Vector3, b: Vector3, w: float):
		var s := (b-a).cross(Vector3.BACK).normalized()*w
		quad(a-s,a+s,b+s,b-s,tone)
	var reach := []
	for i in arms: reach.append(rr(.8,1.05))
	for i in arms:
		var d := Vector3(cos(i*TAU/arms),sin(i*TAU/arms),0)
		thread.call(Vector3.ZERO,d*reach[i],.0035)
		for k in range(1,9):
			if rng.randf()<.07: continue
			var e := Vector3(cos((i+1)*TAU/arms),sin((i+1)*TAU/arms),0)
			var t := k/8.6
			var p: Vector3 = d*reach[i]*t
			var q: Vector3 = e*reach[(i+1)%arms]*t
			var sag := (p+q)*.5*.93
			thread.call(p,sag,.0024)
			thread.call(sag,q,.0024)
	# Dew, and the owner on one of them.
	glow = 1.4
	for i in 12: gem(Vector3(cos(i*2.4),sin(i*2.4),0)*rr(.2,.85),Vector3.ONE*.008,Color("cfffff"),4)
	if variant==0:
		glow = 0.
		gem(Vector3(.03,.05,.03),Vector3(.04,.055,.035),Color("2b2030"),7)
		gem(Vector3(.03,-.015,.03),Vector3(.024,.024,.024),Color("2b2030"),6)
		for s in [-1.,1.]:
			for k in 4:
				var knee := Vector3(.03+s*(.075+.01*k),.03-.03*k+.05,.06)
				beam(Vector3(.03,.01,.03),knee,.005,.004,Color("2b2030"),3)
				beam(knee,Vector3(.03+s*.11,.05-.05*k,.005),.004,.002,Color("2b2030"),3)

## ---- the mire ----

## Reeds with brown cattails, taller than a mage's belt.
func _reed(variant: int) -> void:
	for i in 9+2*variant:
		var d := flat(i*2.4+variant)
		var s := d.cross(Vector3.UP)
		var root := d*rr(.03,.34)+Vector3.DOWN*.5
		var h := rr(1.5,2.3)
		var lean := rr(.05,.34)
		var tone := shade_of(Color("5f7d49").lerp(Color("9a9a58"),rng.randf()*.7))
		if i%3==variant%3:
			var top := root+Vector3.UP*h*1.05+d*lean*.5
			tube([root,root.lerp(top,.5)+d*.02,top],[Vector2.ONE*.014,Vector2.ONE*.011,Vector2.ONE*.006],tone,4)
			wind = .03
			tube([top-Vector3.UP*.3,top-Vector3.UP*.26,top-Vector3.UP*.06,top-Vector3.UP*.02],[Vector2.ONE*.008,Vector2.ONE*.036,Vector2.ONE*.034,Vector2.ONE*.006],Color("6b4427"),7)
			wind = 0.
			continue
		var w := rr(.018,.032)
		var mid := root+Vector3.UP*h*.6+d*lean*.35
		var tip := root+Vector3.UP*h*rr(.86,1.)+d*lean
		quad(root-s*w,root+s*w,mid+s*w,mid-s*w,tone.darkened(.25))
		wind = .05
		tri(mid-s*w,mid+s*w,tip,tone)
		wind = 0.

## Three pads and, now and then, a flower that glows a little.
func _lily(variant: int) -> void:
	for k in 3:
		var c := flat(k*2.1+variant)*(.0 if k==0 else rr(.38,.55))+Vector3.UP*.006*k
		var r := rr(.17,.29)
		var tone := shade_of(Color("3f7a48").lerp(Color("7d9a4a"),rng.randf()*.5))
		var gap := rng.randi()%11
		for i in 11:
			if i==gap: continue
			var a := flat(TAU*i/11.)*r+Vector3.UP*(.018 if i%2 else .006)
			var b := flat(TAU*(i+1)/11.)*r+Vector3.UP*(.006 if i%2 else .018)
			tri(c,c+b,c+a,tone.darkened(.1*(i%2)))
	if variant==1: return
	glow = .35
	for ring in 2:
		for i in 8:
			var d := flat((i+.5*ring)*TAU/8.)
			var s := d.cross(Vector3.UP)*.032
			var mid := d*(.07-.02*ring)+Vector3.UP*(.05+.035*ring)
			tri(Vector3.UP*.02,mid-s,mid+s,Color("f2c6da"))
			tri(mid-s,d*(.13-.05*ring)+Vector3.UP*(.1+.05*ring),mid+s,Color("fff0f5") if ring else Color("f0a9c6"))
	glow = 1.2
	gem(Vector3.UP*.075,Vector3(.024,.024,.024),Color("ffd862"),6)
	glow = 0.

## One log of the road, lying along X. Bark, pale cut ends, a little moss.
func _log(variant: int) -> void:
	var half := 1.12+.07*variant
	var r := .125-.012*(variant%3)
	var points := []
	var radii := []
	for i in 5:
		var t := i/4.
		points.append(Vector3(lerpf(-half,half,t),.02*sin(t*5.+variant),.03*sin(t*4.+variant*2.)))
		radii.append(Vector2.ONE*r*rr(.9,1.08))
	tube(points,radii,Color("8a6c55"),7)
	for side in [0,4]:
		var out := -1. if side==0 else 1.
		beam(points[side],points[side]+Vector3(out*.012,0,0),r*.86,r*.84,Color("c2a077"),7)
	for i in 3:
		var at: Vector3 = points[1+i]+Vector3(rr(-.15,.15),r*.86,rr(-.04,.04))
		gem(at,Vector3(rr(.08,.2),.022,rr(.04,.08)),shade_of(MOSS),6,i)
	if variant==2: beam(points[2]+Vector3.UP*r*.6,points[2]+Vector3(.05,r+.16,.03),.035,.02,WOOD,5)

## Hanging boughs of a willow. Shares the measures of the fir crown.
func _weep(variant: int) -> void:
	for i in 15:
		var out := flat(i*2.4+variant)
		var y := rr(6.6,10.6)
		var reach := CROWN*rr(.45,1.12)*(1.25-y/18.)
		var top := Vector3.UP*y
		var knee := top+out*reach*.6+Vector3.UP*rr(.2,.8)
		var end := top+out*reach+Vector3.DOWN*rr(.1,.5)
		tube([top-Vector3.UP*.5,knee,end],[Vector2.ONE*.07,Vector2.ONE*.04,Vector2.ONE*.012],WOOD,5)
		for k in 8:
			var root := knee.lerp(end,k/7.)+Vector3(rr(-.12,.12),0,rr(-.12,.12))
			var side := out.cross(Vector3.UP).rotated(Vector3.UP,rr(-.9,.9))*rr(.07,.15)
			var drop := rr(1.5,3.9)*(1. if y<9. else 1.25)
			var low := maxf(3.5,root.y-drop)
			var tone := shade_of(Color("5f7f4c").lerp(Color("93a05a"),rng.randf()*.6))
			var mid := root.lerp(Vector3(root.x+out.x*.12,low,root.z+out.z*.12),.5)
			wind = .03
			quad(root-side*.5,root+side*.5,mid+side,mid-side,tone.darkened(.16))
			wind = .07
			tri(mid-side,mid+side,Vector3(root.x+out.x*.2,low,root.z+out.z*.2),tone)
			wind = 0.
	# A round cap of leaves hides where the boughs begin.
	for i in 16:
		var d := flat(i*2.4)*rr(.2,.95)
		var at := Vector3.UP*rr(9.2,11.2)+d
		gem(at,Vector3(rr(.35,.6),rr(.2,.4),rr(.35,.6)),shade_of(Color("5b7a48")),6,i)

func _farweep(_variant: int) -> void:
	for i in 13:
		var a := flat(i*TAU/13.)
		var b := flat((i+1)*TAU/13.)
		var r := CROWN*(.95 if i%2 else .75)
		var tone := shade_of(Color("5b7a48"))
		tri(Vector3.UP*11.3,b*r+Vector3.UP*8.6,a*r+Vector3.UP*8.6,tone)
		quad(a*r+Vector3.UP*8.6,b*r+Vector3.UP*8.6,b*r*1.08+Vector3.UP*rr(4.6,6.2),a*r*1.08+Vector3.UP*rr(4.,5.8),tone.darkened(.15))
