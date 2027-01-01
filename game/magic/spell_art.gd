extends RefCounted
## All effects share the forest material. Build once for each apprentice.
const Batch := preload("res://world/facets.gd")
var wizard
var circles := Node3D.new()
var mushroom := Node3D.new()
var frost: MeshInstance3D
var crown: MeshInstance3D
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
	for color in [Color("67faef"),Color("ffbd52"),Color("da80ff"),Color("a9e2ff"),Color("ff7d66")]:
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

func show_spell(code: int) -> void:
	bubble.hide()
	quip_left = 0.
	model_id = wizard.model.get_instance_id()
	mushroom.visible = absi(code)==3
	for key in wizard.pieces:
		if not (key.begins_with("Shoe") or key.begins_with("Leg")):
			wizard.pieces[key].visible = not mushroom.visible
	circles.visible = code!=0
	for i in spells.size(): spells[i].visible = absi(code)==i+1
	frost.visible = code==-4
	if absi(code)==5:
		bubble.text = "Ой-ой-ой!" if code<0 else "За что-о-о?!"
		bubble.position.y = 2.25
		bubble.show()
		quip_left = 1.1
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
	if mushroom.visible:
		mushroom.rotation.z = wizard.model.rotation.z
		crown.position.y = .044*absf(sin(wizard.stride))-.075*sin(PI*wizard.squash)
		crown.scale.y = 1.+.025*sin(5.*t)-.08*sin(PI*wizard.squash)
