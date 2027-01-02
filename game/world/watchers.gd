extends Node3D
## Pairs of eyes in the dark between the trees. They blink, follow the mage and
## shut when somebody comes near. Harmless and only for the eye.
const Flora := preload("res://world/flora.gd")
const COUNT := 26
const SHY := 7.
var pairs: Array[Node3D] = []
var open := []
var clock := 0.

func settle(woods) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 914
	for attempt in 900:
		if pairs.size()>=COUNT: break
		var v := Vector2(dice.randf_range(-40,40),dice.randf_range(-86,-6))
		if not woods.Wilds.inside(v): continue
		var d: float = woods.trail_distance(v)
		if d<3.4 or d>7.5 or woods.clearing(v)<2.: continue
		var p: Vector3 = woods.from_point(v)
		# Apart from each other and never inside a trunk.
		if pairs.any(func(other): return other.position.distance_to(p)<6.): continue
		if woods.trunks.any(func(t): return t.distance_to(p)<1.): continue
		var at := Node3D.new()
		add_child(at)
		at.position = p+Vector3.UP*dice.randf_range(.35,1.5)
		var g := Flora.new()
		var size := dice.randf_range(.6,1.1)
		var tone: Color = [Color("f3e27a"),Color("a6f08a"),Color("9fd8ff")][pairs.size()%3]
		for side in [-1.,1.]:
			g.glow = 1.5
			g.gem(Vector3(side*.07*size,0,0),Vector3(.042,.038,.012)*size,tone,10)
			g.glow = 0.
			g.gem(Vector3(side*.07*size,0,.012*size),Vector3(.012,.03,.006)*size,Color("14101a"),6)
		g.bake(at,"Eyes",false)
		pairs.append(at)
		open.append(1.)

func watch(mage: Vector3, dt: float) -> void:
	clock += dt
	for i in pairs.size():
		var at := pairs[i]
		var near := at.global_position.distance_to(mage)
		# One pair after another closes for a while, like something moved on.
		var away := sin(clock*.19+i*2.3)<-.55
		open[i] = move_toward(open[i],0. if near<SHY or near>26. or away else 1.,dt*(7. if near<SHY else 2.5))
		var blink := .05 if fmod(clock+i*1.7,4.3+.4*i)<.13 else 1.
		at.visible = open[i]>.02
		at.scale.y = maxf(.02,open[i]*blink)
		if at.visible:
			var to := mage-at.global_position
			at.rotation.y = atan2(to.x,to.z)
