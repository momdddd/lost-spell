extends RefCounted
## All effects share the forest material. Build once for each apprentice.
const Batch := preload("res://world/facets.gd")
var wizard
var circles := Node3D.new()
var mushroom := Node3D.new()
var frost: MeshInstance3D
var crown: MeshInstance3D
## Two eyes stay in the air while the mage is invisible.
var eyes: MeshInstance3D
## Striped long johns and a nightcap, seen when only the robe is gone.
var pyjamas: MeshInstance3D
## The sheet under the mage's own hood after the third catch.
var spirit: MeshInstance3D
var ghost := false
var haunt := 0.
var spells := []
var model_id := 0
var bubble := Label3D.new()
var quip_left := 0.
var line := 0
const QUIPS := ["Не в суп!", "Я съедобный?!", "Где мой колпак?", "Только не в котёл!"]

func setup(mage: Node3D) -> void:
	wizard = mage
	mage.add_child(circles)
	mage.add_child(mushroom)
	for color in [Color("67faef"),Color("ffbd52"),Color("da80ff"),Color("a9e2ff"),Color("ff7d66"),Color("9fb0ff"),Color("ffd75e")]:
		var g := Batch.new()
		g.glow = 2.
		for j in 6:
			var a := TAU*j/6.
			g.hoop(Vector3.ZERO,.68,.023,color,a+.09,a+.96,14,false)
			g.hoop(Vector3.ZERO,.60,.005,color,a+.22,a+.82,10,false)
			var ray := Vector3(cos(a),0,sin(a))
			g.gem(ray*.674,Vector3(.036,.081,.036),Color("ffe8a0"))
			for k in 4:
				var spark := ray.rotated(Vector3.UP,k*.22)*(.62+.035*k)
				spark.y = .1+fmod(j*.51+k*.32,1.26)
				# Keep the air clear around the floating eyes.
				if spells.size()==5: spark.y = .06+spark.y*.2
				g.gem(spark,Vector3(.016,.036+.012*k,.016),color,4)
		var effect := g.bake(circles,"Orbit",false)
		effect.layers = 2
		spells.append(effect)
	mage.add_child(bubble)
	bubble.font = preload("res://ui/Lora.ttf")
	bubble.font_size = 42
	bubble.outline_size = 10
	bubble.pixel_size = .0032
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.modulate = Color("fff0ce")
	bubble.outline_modulate = Color("1b1124")
	bubble.layers = 2
	_make_mushroom()
	_make_frost()
	_make_disguise()
	_make_spirit()
	show_spell(0)

func _make_mushroom() -> void:
	# Feet and stride come from the fitted shoes. Scale about the ankles.
	var g := Batch.new()
	var milk := Color("ffe9bd")
	g.glow = .19
	g.beam(Vector3.UP*.06,Vector3.UP*.23,.21,.285,milk,14)
	g.beam(Vector3.UP*.23,Vector3.UP*.48,.285,.209,milk,14)
	for side in [-1.,1.]:
		g.gem(Vector3(side*.267,.20,.046),Vector3(.091,.106,.09),milk,8)
		g.gem(Vector3(side*.144,.242,.238),Vector3(.047,.027,.015),Color("f48378"),8)
	g.glow = 0.
	for side in [-1.,1.]:
		g.beam(Vector3(side*.094,.265,.253),Vector3(side*.094,.332,.231),.022,.021,Color("26182c"),8)
	g.beam(Vector3(-.049,.234,.281),Vector3(.049,.234,.281),.014,.014,Color("321633"))
	g.glow = .34
	g.beam(Vector3.UP*.40,Vector3.UP*.48,.24,.62,Color("ffce89"),20)
	for j in 20:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,j*TAU/20)
		g.beam(dir*.24+Vector3.UP*.40,dir*.588+Vector3.UP*.47,.014,.009,milk,4)
	g.beam(Vector3.UP*.48,Vector3.UP*.52,.62,.625,milk,20,false)
	g.glow = .25
	g.beam(Vector3.UP*.52,Vector3.UP*.677,.625,.53,Color("b42755"),20,false)
	g.beam(Vector3.UP*.677,Vector3.UP*.863,.53,.33,Color("ec415b"),20,false)
	g.beam(Vector3.UP*.863,Vector3.UP*.94,.33,.13,Color("ff655f"),20)
	g.glow = .6
	for j in 10:
		var dir := Vector3.BACK.rotated(Vector3.UP,j*TAU/10)
		var h := .72 if j%2==0 else .625
		var at := dir*(.478 if j%2==0 else .554)+Vector3.UP*h
		var n := (dir+Vector3.UP*.81).normalized()
		var r := .084 if j%2==0 else .049
		g.beam(at-n*.037,at+n*.016,r*1.13,r,milk,9)
	for j in 5:
		var dir := Vector3.BACK.rotated(Vector3.UP,(j+.5)*TAU/5.)
		var at := dir*.249+Vector3.UP*.89
		var n := (dir*.4+Vector3.UP).normalized()
		g.beam(at-n*.02,at+n*.012,.055,.049,milk,8)
	crown = g.bake(mushroom,"WildCap")
	crown.layers = 2

func _make_frost() -> void:
	# Ice around the boots only, so the chosen shoes stay readable.
	var g := Batch.new()
	g.glow = .55
	for j in 9:
		var a := j*TAU/9.+.2*sin(j*2.3)
		var r := .27+.06*cos(j*1.7)
		var h := .16+.13*absf(sin(j*1.9))
		g.gem(Vector3(cos(a)*r,h*.8,sin(a)*r),Vector3(.085,h,.085),Color("bfe8ff") if j%2 else Color("e8f7ff"),5,a)
	g.glow = .3
	g.beam(Vector3.UP*.01,Vector3.UP*.07,.42,.36,Color("9fd6f2"),12)
	frost = g.bake(wizard,"Frost",false)
	frost.layers = 2
	frost.hide()

func _make_disguise() -> void:
	var g := Batch.new()
	g.glow = 1.6
	for side in [-1.,1.]:
		g.gem(Vector3(side*.115,1.11,.25),Vector3(.082,.105,.04),Color("fff3b8"),10)
	g.glow = 0.
	for side in [-1.,1.]:
		g.gem(Vector3(side*.1,1.1,.285),Vector3(.03,.055,.03),Color("1b1830"),8)
	eyes = g.bake(wizard,"Eyes",false)
	g = Batch.new()
	g.glow = .22
	var milk := Color("fff0d6")
	var stripe := Color("e2574f")
	# Belly profile from hips to collar, one colour per ring.
	var size := [.2,.255,.285,.29,.28,.262,.24,.2,.13]
	for i in 8:
		g.beam(Vector3.UP*(.37+.062*i),Vector3.UP*(.432+.062*i),size[i],size[i+1],stripe if i%2 else milk,16)
	for side in [-1.,1.]:
		for i in 3:
			g.beam(Vector3(side*.13,.42-.06*i,0),Vector3(side*.15,.36-.06*i,0),.105-.006*i,.1-.006*i,milk if i%2 else stripe,10)
	for i in 3:
		g.gem(Vector3(0,.55+.1*i,.292-.022*i),Vector3(.022,.022,.014),Color("5b3a52"),8)
	# A small nightcap that was under the hood the whole time.
	g.beam(Vector3(0,1.19,-.01),Vector3(0,1.25,-.01),.25,.245,milk,16)
	g.beam(Vector3(0,1.25,-.01),Vector3(.06,1.42,-.04),.235,.13,stripe,14)
	g.beam(Vector3(.06,1.42,-.04),Vector3(.24,1.43,-.06),.13,.05,milk,12)
	g.gem(Vector3(.06,1.42,-.04),Vector3(.135,.12,.135),stripe,12)
	for side in [-1.,1.]:
		g.gem(Vector3(side*.1,1.1,.245),Vector3(.026,.044,.03),Color("231a2c"),8)
	g.gem(Vector3(.29,1.41,-.06),Vector3(.07,.062,.062),milk,8)
	pyjamas = g.bake(wizard,"Pyjamas")
	for mesh in [eyes,pyjamas]:
		mesh.layers = 2
		mesh.hide()

func _make_spirit() -> void:
	var g := Batch.new()
	var pale := Color("d5f6ff")
	g.glow = .6
	var size := [.3,.34,.33,.3,.265,.25,.262,.25,.15]
	for i in 8:
		g.beam(Vector3.UP*(.34+.12*i),Vector3.UP*(.46+.12*i),size[i],size[i+1],pale if i%2 else Color("bfeaf8"),16)
	# Ragged hem instead of feet.
	for j in 9:
		var d := Vector3.BACK.rotated(Vector3.UP,j*TAU/9.)
		g.beam(d*.2+Vector3.UP*.42,d*.27+Vector3.UP*(.08+.1*(j%2)),.13,.004,pale,6)
	for side in [-1.,1.]:
		g.beam(Vector3(side*.24,.84,.05),Vector3(side*.5,.94,.24),.1,.065,pale,8)
		g.gem(Vector3(side*.53,.93,.27),Vector3(.075,.07,.075),pale,8)
	g.glow = 0.
	for side in [-1.,1.]:
		g.gem(Vector3(side*.098,1.09,.245),Vector3(.046,.072,.03),Color("182033"),10)
	g.gem(Vector3(0,.96,.255),Vector3(.04,.055,.03),Color("182033"),10)
	spirit = g.bake(wizard,"Spirit",false)
	spirit.layers = 2
	spirit.hide()

func set_ghost(on: bool, code: int) -> void:
	if ghost==on: return
	ghost = on
	show_spell(code)

func shout() -> void:
	bubble.text = "Бу-у-у!"
	bubble.position.y = 1.95
	bubble.show()
	quip_left = 1.4

## Words of a gesture, over the hood or over the mushroom.
func remark(words: String, seconds: float) -> void:
	bubble.text = words
	bubble.position.y = .57+.94*mushroom.scale.y if mushroom.visible else 2.25
	bubble.show()
	quip_left = seconds

func hush() -> void:
	quip_left = 0.
	bubble.hide()

## Ghosts float and words fade even when no spell is running.
func idle(dt: float) -> void:
	if ghost: _haunt(dt)
	if bubble.visible:
		quip_left -= dt
		if quip_left<=0.: bubble.hide()
	if ghost and wizard.model.get_instance_id()!=model_id: show_spell(0)

func _haunt(dt: float) -> void:
	haunt += dt
	spirit.position.y = wizard.pieces.Face.position.y-wizard.rest.Face.y
	spirit.rotation = Vector3(.07*sin(haunt*2.1),0,.06*sin(haunt*1.6))

func show_spell(code: int) -> void:
	bubble.hide()
	quip_left = 0.
	model_id = wizard.model.get_instance_id()
	mushroom.visible = absi(code)==3 or code==-7
	spirit.visible = ghost and not mushroom.visible
	for key in wizard.pieces:
		var limb: bool = key.begins_with("Shoe") or key.begins_with("Leg")
		var shown: bool = limb or not mushroom.visible
		if code==6: shown = key=="Mouth"
		elif code==-6: shown = not key in ["Hood","Coat"]
		if spirit.visible: shown = key=="Hood"
		wizard.pieces[key].visible = shown
	for key in ["ArmL","ArmR"]:
		var sleeve = wizard.pieces[key].get_node_or_null("Sleeve")
		if sleeve: sleeve.visible = code!=-6
	eyes.visible = code==6
	pyjamas.visible = code==-6
	circles.visible = code!=0
	for i in spells.size(): spells[i].visible = absi(code)==i+1
	frost.visible = code==-4
	if absi(code)==5:
		bubble.text = "Ой-ой-ой!" if code<0 else "За что-о-о?!"
		bubble.position.y = 2.25
		bubble.show()
		quip_left = 1.1
	elif code==-6:
		bubble.text = "А где мантия?!"
		bubble.position.y = 1.85
		bubble.show()
		quip_left = 2.2
	elif absi(code)==7:
		bubble.text = "Я что, гриб?!" if code<0 else "Я живой!"
		bubble.position.y = 1.5 if code<0 else 1.95
		bubble.show()
		quip_left = 1.8
	mushroom.position.y = .27
	mushroom.scale = Vector3.ONE*(1.84 if code==-3 else 1.)
	circles.scale = Vector3.ONE*(1.74 if code==-3 else 1.)

func quip() -> void:
	if not mushroom.visible or quip_left>.55: return
	bubble.text = QUIPS[line]
	line = (line+1)%QUIPS.size()
	bubble.position.y = .57+.94*mushroom.scale.y
	bubble.show()
	quip_left = 1.25

func animate(t: float, code: int, dt: float) -> void:
	if bubble.visible:
		quip_left -= dt
		if quip_left<=0.: bubble.hide()
	if wizard.model.get_instance_id()!=model_id: show_spell(code)
	circles.rotation.y = t*(2.5 if code<0 else 1.2)
	circles.position.y = .075+.041*sin(t*4.)
	circles.rotation.z = .15*cos(t*2.) if absi(code)==1 else 0.
	if spirit.visible: _haunt(dt)
	if eyes.visible: eyes.position.y = wizard.pieces.Face.position.y-wizard.rest.Face.y
	if pyjamas.visible: pyjamas.position.y = wizard.pieces.Face.position.y-wizard.rest.Face.y
	if mushroom.visible:
		mushroom.rotation.z = wizard.model.rotation.z
		crown.position.y = .044*absf(sin(wizard.stride))-.075*sin(PI*wizard.squash)
		crown.scale.y = 1.+.025*sin(5.*t)-.08*sin(PI*wizard.squash)
