extends "res://threat/shade.gd"
## Нюхач. Blind and deaf, one enormous nose. It goes on all fours with the
## snout on the ground along the trail of a mage, and whoever stands still
## smells stronger every second. The rules are in hunt.gd.
var snout := Node3D.new()
var nose := Node3D.new()
var flaps: Array[Node3D] = []
var puffing := 0.

func _init() -> void:
	size = 1.3
	low = .93
	ride = Vector3(.62,.34,1.05)

func _ready() -> void:
	super()
	# A hump overgrown with the forest floor it sleeps under.
	var g := Flesh.new()
	g.rng.seed = 77
	g.gem(Vector3(0,.5,-.3),Vector3(.42,.34,.3),BARK,10)
	g.gem(Vector3(.1,.72,-.34),Vector3(.3,.2,.24),g.shade_of(MOSS),9)
	for i in 11:
		var a := i*2.4
		var at := Vector3(cos(a)*.3,.5+.25*sin(a),-.42-.1*absf(sin(a*1.7)))
		var out := Vector3(cos(a)*.4,.25*sin(a),-1.).normalized()
		var h := .12+.07*(i%3)
		g.beam(at,at+out*h,.022,.016,BONE,6)
		g.glow = .5
		g.beam(at+out*h*.85,at+out*(h+.08),.1+.02*(i%2),.015,Color("c76a4a") if i%2 else Color("b88a4e"),8)
		g.glow = 0.
	for i in 14:
		var a := i*2.4
		g.rag(Vector3(cos(a)*.36,.5+.2*sin(a),-.3),Vector3(cos(a)*.6,.34+.24*sin(a),-.75),Vector3(.06,.04,0),Vector3(0,.05,-.1),[MOSS.darkened(.3),ASH,BARK][i%3],.01)
	g.grow(chest,"Hump",skin)
	core.hide()

func _build_mask() -> void:
	var g := Flesh.new()
	g.rng.seed = 15
	# A flat skull without a face: the eyes were sewn up long ago.
	g.tube([Vector3(0,.12,-.3),Vector3(0,.16,-.1),Vector3(0,.12,.12),Vector3(0,.04,.3)],[Vector2(.14,.14),Vector2(.3,.25),Vector2(.28,.23),Vector2(.2,.18)],BARK,11,COAL)
	for side in [-1.,1.]:
		for i in 4:
			var at := Vector3(side*(.11+.035*i),.27-.012*i,.1+.02*i)
			g.beam(at+Vector3(-.012,.05,-.03),at+Vector3(.012,-.02,.05),.011,.011,BONE,4)
		g.beam(Vector3(side*.09,.285,.1),Vector3(side*.25,.24,.17),.014,.01,COAL,5)
		for i in 3: g.claw(Vector3(side*(.12+.07*i),.3-.05*i,-.14),Vector3(side*(.2+.12*i),.5-.08*i,-.36),Vector3(0,.03,-.02),.05,BARK)
		# Tusks of old roots.
		g.claw(Vector3(side*.17,-.06,.26),Vector3(side*.3,.14,.5),Vector3(side*.06,-.1,.04),.045,BONE)
	g.grow(mask,"Skull",skin)
	mask.add_child(snout)
	snout.position = Vector3(0,.03,.26)
	g = Flesh.new()
	g.rng.seed = 16
	g.tube([Vector3(0,.02,-.06),Vector3(0,.03,.14),Vector3(0,0,.34),Vector3(0,-.03,.52),Vector3(0,-.03,.64)],[Vector2(.2,.18),Vector2(.17,.15),Vector2(.15,.13),Vector2(.19,.16),Vector2(.2,.17)],WOOD,11,BARK)
	for i in 5: g.hoop(Vector3(0,.02-.012*i,.06+.1*i),.165-.006*i,.016,BARK.darkened(.3),.3,PI-.3,12)
	for side in [-1.,1.]:
		for i in 6:
			var root := Vector3(side*.15,-.04-.02*(i%3),.3+.05*i)
			g.tube([root,root+Vector3(side*(.2+.04*i),-.02,.06),root+Vector3(side*(.4+.05*i),-.16+.05*(i%3),.1)],[Vector2(.009,.009),Vector2(.006,.006),Vector2(.001,.001)],BONE,4)
	g.grow(snout,"Snout",skin)
	# The wet nose itself, pink, with two holes one could fall into.
	snout.add_child(nose)
	nose.position = Vector3(0,-.02,.66)
	g = Flesh.new()
	g.mottle = .05
	g.gem(Vector3(0,.03,0),Vector3(.27,.2,.15),Color("7c3a42"),12)
	g.gem(Vector3(0,.13,.02),Vector3(.15,.09,.12),Color("934a50"),9)
	g.glow = .9
	g.gem(Vector3(-.09,.17,.06),Vector3(.035,.018,.03),Color("ffe9e6"),5)
	g.glow = 0.
	g.grow(nose,"Nose",skin)
	for side in [-1.,1.]:
		var hole := Node3D.new()
		nose.add_child(hole)
		hole.position = Vector3(side*.115,.01,.1)
		g = Flesh.new()
		g.mottle = .03
		g.gem(Vector3.ZERO,Vector3(.085,.1,.07),Color("12060a"),10)
		for k in 10:
			var a := k*TAU/10.
			var b := (k+1)*TAU/10.
			g.beam(Vector3(cos(a)*.088,sin(a)*.1,.02),Vector3(cos(b)*.088,sin(b)*.1,.02),.022,.022,Color("a04450"),5)
		g.grow(hole,"Nostril",skin)
		flaps.append(hole)
		var ear := Node3D.new()
		mask.add_child(ear)
		ear.position = Vector3(side*.26,.18,-.12)
		g = Flesh.new()
		g.rag(Vector3.ZERO,Vector3(side*.1,.42,0),Vector3(.1,0,0),Vector3(0,0,-.06),BARK,.004)
		g.rag(Vector3(0,0,.02),Vector3(side*.08,.34,.02),Vector3(.06,0,0),Vector3(0,0,-.04),Color("7a3f40"),.004)
		g.grow(ear,"Ear",skin)
		ears.append(ear)

func _build_jaw() -> void:
	super()
	jaw.position = Vector3(0,-.16,.3)
	jaw.scale = Vector3(1.05,1.,1.5)
	flame.position = Vector3(0,-.1,.9)
	flame.omni_range = 2.4

func _head(dt: float, alert: bool, searching: bool, burst: float) -> void:
	super(dt,alert,searching,burst)
	var lean := torso.rotation.x+chest.rotation.x
	# Short greedy sniffs, a long one when it has found something.
	var rate := lerpf(7.,15.,tension)
	puffing = .5+.5*sin(time*rate)*(1. if sin(time*1.1)>-.3 or alert else .15)
	var ground := (1.-burst)*(1.-grip)*lerpf(1.,.35,tension)
	neck.rotation.x = -lean*.35+.42*ground
	neck.rotation.y = (.3*sin(time*1.9)+.16*sin(time*4.3))*(1.-.7*tension)
	mask.rotation.x = -lean*.35+.2*ground-.55*(1.-ground)+.05*sin(time*rate)
	mask.rotation.y = .22*sin(time*2.7)*(1.-tension)
	mask.rotation.z = .16*sin(time*1.9)*(1.-tension)
	snout.rotation.y = .12*sin(time*3.7)
	snout.rotation.x = .07*sin(time*rate)
	nose.scale = Vector3(1.+.1*puffing,1.+.08*puffing,1.-.05*puffing)
	for i in 2:
		flaps[i].scale = Vector3.ONE*(.72+.5*puffing)
	flame.light_color = Color("ff9a86")
	flame.light_energy = .35+.5*tension
	scowl.hide()
