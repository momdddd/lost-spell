extends Node3D
## The listener is blind: a bark mask with sound slits, a hinged jaw and two
## torn ears taller than its head. It stalks upright on goat legs and drops on
## all fours in a chase. Every foot and hand is placed by threat/gait.gd and
## stays where it was put. The ears tell the player what it is doing: hanging
## on patrol, turning while it searches, upright in a chase, flat when it
## leaves. Forward is local +Z.
const Batch := preload("res://world/facets.gd")
const Flesh := preload("res://threat/flesh.gd")
const Gait := preload("res://threat/gait.gd")
const ASH := Color("2b3947")
const BARK := Color("45394a")
const COAL := Color("151a28")
const WOOD := Color("7b4c41")
const MOSS := Color("4f6f4c")
const BONE := Color("d8c199")
const BRONZE := Color("c88857")
const FIRE := Color("ff8544")
## Three times as tall as a mage.
const THIGH := .66
const SHIN := .64
const HOCK := .43
const UPPER := .88
const FORE := .95
## Left, right hind foot, then left and right hand.
const WALK := [0.,.5,.25,.75]
const GALLOP := [0.,.13,.5,.62]
## Changed by the other hunters, see gazer.gd and snuffer.gd.
var size := 1.18
## How low it goes while nothing happens, 0 upright.
var low := 0.
## It lies on its face, 0..1, see world/slicks.gd.
var floored := false
var flop := 0.
## Where it looks, relative to the body. Only the gazer needs it.
var gaze := 0.
signal stepped(at: Vector3, chasing: bool)
var gait := Gait.new(4)
var torso := Node3D.new()
var chest := Node3D.new()
var neck := Node3D.new()
var mask := Node3D.new()
var core: MeshInstance3D
var bones := []
var toes: Array[Node3D] = []
var hands: Array[Node3D] = []
var fingers := []
var rags: Array[Node3D] = []
var trophies: Array[Node3D] = []
var tongue: Array[Node3D] = []
var dust: Array[CPUParticles3D] = []
var puff := 0
var flame := OmniLight3D.new()
var time := 0.
var tension := 0.
## 0 upright, 1 on all fours.
var prowl := 0.
## 0..1 from the round clock. Grows the body and opens a second row of eyes.
var fury := 0.
var scowl := Node3D.new()
var ears: Array[Node3D] = []
var jaw := Node3D.new()
## Set by the hunt: walking away after a catch.
var leaving := false
## 1 right after a catch, fades within a second. Rears up, arms wide, jaw open.
var lunge := 0.
## 0..1, a mage hangs from the right hand, and where that mage is.
var grip := 0.
var prey := Vector3.ZERO
var perk := 0.
## Seconds since the teeth closed, below zero with an empty mouth, and for how
## long they stay closed. See _thrash().
var bite := -1.
var bite_for := 3.4
var fierce := 0.
## The place between the teeth, a mage hangs from it.
var maw := Node3D.new()
## Where the eyes of the bitten one are, seen from the teeth.
var ride := Vector3(.3,.06,.62)
var scraps: CPUParticles3D
var drops: CPUParticles3D
var _whip := 0.
var _late := 0.
var skin: ShaderMaterial

func _ready() -> void:
	skin = Flesh.skin(Color("6fc4c8"),.34)
	add_child(torso)
	torso.add_child(chest)
	chest.position = Vector3(0,.46,0)
	chest.add_child(neck)
	neck.position = Vector3(0,.82,.06)
	neck.add_child(mask)
	mask.position = Vector3(0,.3,.24)
	_build_hips()
	_build_chest()
	_build_mask()
	_build_jaw()
	mask.add_child(maw)
	maw.position = jaw.position+Vector3(0,-.02,.24)*jaw.scale
	scraps = _spill([Color("5e59a6"),Color("c9503f"),Color("e0b45c")],Vector3(.07,.006,.05),16,1.5,3.)
	drops = _spill([Color("7d1420"),Color("a51f2c")],Vector3(.02,.03,.02),26,.9,11.)
	for side in [-1.,1.]: _build_leg(side)
	for side in [-1.,1.]: _build_arm(side)
	var clod := Flesh.new()
	clod.gem(Vector3.ZERO,Vector3(.05,.035,.05),Color("4a5348"),5)
	var sample := clod.bake(self,"Clod",false)
	for i in 4:
		var d := CPUParticles3D.new()
		add_child(d)
		d.top_level = true
		d.mesh = sample.mesh
		d.material_override = Batch.shared
		d.emitting = false
		d.one_shot = true
		d.explosiveness = 1.
		d.amount = 9
		d.lifetime = .55
		d.direction = Vector3.UP
		d.spread = 62.
		d.initial_velocity_min = .9
		d.initial_velocity_max = 2.3
		d.gravity = Vector3.DOWN*8.
		d.scale_amount_min = .4
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dust.append(d)
	sample.queue_free()
	gait.landed.connect(_landed)

## Cloth and something darker, thrown out sideways by every jerk of the head.
func _spill(tints: Array, size_of: Vector3, number: int, life: float, pull: float) -> CPUParticles3D:
	var g := Flesh.new()
	g.gem(Vector3.ZERO,size_of,Color.WHITE,5)
	var sample := g.bake(self,"Scrap",false)
	var d := CPUParticles3D.new()
	add_child(d)
	d.top_level = true
	d.mesh = sample.mesh
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.roughness = .6
	# Nothing may cover the whole picture of the one who is bitten.
	cloth.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	cloth.distance_fade_min_distance = .35
	cloth.distance_fade_max_distance = .9
	d.material_override = cloth
	var ramp := Gradient.new()
	ramp.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	ramp.offsets = PackedFloat32Array(range(tints.size()).map(func(i): return float(i)/tints.size()))
	ramp.colors = PackedColorArray(tints)
	d.color_initial_ramp = ramp
	d.emitting = false
	d.one_shot = true
	d.explosiveness = .9
	d.amount = number
	d.lifetime = life
	d.spread = 38.
	d.initial_velocity_min = 1.8
	d.initial_velocity_max = 5.2
	d.angular_velocity_min = -400.
	d.angular_velocity_max = 400.
	d.damping_min = 1.
	d.damping_max = 2.5
	d.gravity = Vector3.DOWN*pull
	d.scale_amount_min = .5
	d.scale_amount_max = 1.5
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sample.queue_free()
	return d

func _landed(foot: int, at: Vector3) -> void:
	if foot>1 and prowl<.6: return
	if gait.speed<.5: return
	# In a gallop the first hind and the first front foot are loud enough.
	if prowl<.6 or foot%2==0: stepped.emit(at,prowl>.6)
	dust[puff].global_position = at+Vector3.UP*.04
	dust[puff].restart()
	puff = (puff+1)%dust.size()

func sway(dt: float, alert: bool, searching: bool) -> void:
	time += dt
	tension = lerpf(tension,float(alert),1.-exp(-dt*5.))
	lunge = move_toward(lunge,0.,dt*1.1)
	var burst := sin(minf(lunge*1.6,1.)*PI*.5)
	prowl = lerpf(prowl,1. if alert and lunge<=0. else low*(1.-burst),1.-exp(-dt*(14. if lunge>0. else 6.)))
	scale = Vector3.ONE*(size+.2*fury)
	flop = move_toward(flop,float(floored),dt*(3.4 if floored else 1.5))
	rotation.x = PI*.47*flop*flop
	_steps(dt)
	_body(dt,searching,burst)
	_limbs(burst)
	_head(dt,alert,searching,burst)
	_thrash(dt)

## A dog with a slipper. The head goes first, neck and shoulders follow, twice
## it stops, throws the catch up for a better hold and goes on harder.
func _thrash(dt: float) -> void:
	fierce = move_toward(fierce,float(bite>=0.),dt*(9. if bite>=0. else 3.))
	if fierce<=0.: return
	bite = bite+dt if bite>=0. else bite
	var age := maxf(bite,0.)
	var beat := age*TAU*(2.1+.5*minf(age/bite_for,1.))
	# Two holds divide the scene into three attacks.
	var third := fmod(age,bite_for/3.)/(bite_for/3.)
	var hold := smoothstep(0.,.1,third)*(1.-smoothstep(.16,.3,third)) if age>.3 else 1.-smoothstep(.12,.3,age)
	var swing := sin(beat)
	swing = signf(swing)*pow(absf(swing),.55)*(1.-hold)*float(bite>=0.)
	var before := _whip
	_whip = lerpf(_whip,swing,1.-exp(-dt*26.))
	_late = lerpf(_late,_whip,1.-exp(-dt*9.))
	if bite>=0. and signf(before)!=signf(_whip) and absf(swing)>.3: _tear(signf(_whip))
	var w := fierce
	torso.rotation.y += .16*_late*w
	torso.rotation.z += .1*_late*w
	chest.rotation.y += .34*_whip*w
	chest.rotation.x -= .18*hold*w
	neck.rotation = neck.rotation.lerp(Vector3(-.95-.45*hold+.12*absf(_whip),.55*_whip,.25*_late),w)
	mask.rotation = mask.rotation.lerp(Vector3(-.1-.3*hold+.16*absf(_late),.62*_whip,.5*_late),w)
	# Chewing while it holds still, clenched while it shakes.
	jaw.rotation.x = lerpf(jaw.rotation.x,.34+.3*hold*absf(sin(age*17.)),w)
	for i in tongue.size(): tongue[i].rotation = tongue[i].rotation.lerp(Vector3(-.1,.3*_late,0),w)
	for i in ears.size(): ears[i].rotation += Vector3(-.5,0,-.75*_late)*w
	maw.set_meta("whip",_whip)
	maw.set_meta("late",_late)

func _tear(side: float) -> void:
	for d in [scraps,drops]:
		d.global_position = maw.global_position
		d.direction = (global_basis.x*side+Vector3.UP*.55).normalized()
		d.restart()
	dust[puff].global_position = gait.at[2 if side>0. else 3]
	dust[puff].restart()
	puff = (puff+1)%dust.size()

func _steps(dt: float) -> void:
	var fast := clampf((gait.speed-1.6)/2.,0.,1.)
	gait.beats = GALLOP if prowl>.5 else WALK
	gait.stride = lerpf(lerpf(1.75,2.5,fast),3.3,prowl)*scale.x
	gait.swing = lerpf(lerpf(.4,.5,fast),.64,prowl)
	gait.lift = lerpf(.2,.34,prowl)
	var homes := []
	for side in [-1.,1.]: homes.append(to_global(Vector3(side*lerpf(.24,.31,prowl),0,lerpf(.1,-.42,prowl))))
	for side in [-1.,1.]: homes.append(to_global(Vector3(side*.38,0,.66)))
	gait.move(global_position,homes,dt)

func _body(dt: float, searching: bool, burst: float) -> void:
	var beat := gait.phase*TAU
	var pace := clampf(gait.speed/1.2,0.,1.)
	var walk := pace*(1.-prowl)
	var run := pace*prowl
	var breath := sin(time*(1.9+2.6*tension))
	# Weight goes over the planted foot, the spine coils and opens in a gallop.
	var shift := .055*sin(beat+.5)*walk
	torso.position = Vector3(shift,lerpf(1.3,1.13,prowl)-.045*cos(beat*2.)*walk+.085*sin(beat-.6)*run,lerpf(0.,-.5,prowl))
	torso.rotation = Vector3(lerpf(.17+.1*float(leaving),1.02,prowl)+.13*sin(beat+.9)*run-.2*burst,.13*sin(beat)*walk,-.05*sin(beat+.5)*walk)
	chest.rotation = Vector3(lerpf(.3,.16,prowl)+.022*breath-.16*sin(beat+.3)*run-.25*burst+.16*grip,-.2*sin(beat)*walk-.22*grip,.05*sin(beat+.5)*walk)
	chest.scale = Vector3(1.+.018*breath,1.,1.+.03*breath)
	core.scale = Vector3.ONE*(1.+.16*pow(maxf(0.,sin(time*(3.1+4.*tension))),3.))
	# Strips hang from the hips and trail behind in a run.
	var drag := clampf(gait.speed*.11,0.,.85)
	for i in rags.size():
		var flap := .07*sin(time*2.2+i*1.9)+.17*sin(beat*2.+i*1.3)*pace
		var goal := -torso.rotation.x+drag+flap
		rags[i].rotation.x = lerp_angle(rags[i].rotation.x,goal,1.-exp(-dt*9.))
		rags[i].rotation.z = .06*sin(time*1.7+i*2.4)
	for i in trophies.size():
		trophies[i].rotation.x = -torso.rotation.x+.5*drag+.3*sin(beat*2.+i*2.)*pace
		trophies[i].rotation.z = .1*sin(time*2.+i)+.22*sin(beat+i*1.7)*pace

func _limbs(burst: float) -> void:
	var back := global_transform.affine_inverse()
	for i in 2:
		var side := 1. if i else -1.
		var foot: Vector3 = back*gait.at[i]
		# The legs bicycle in the air behind it.
		if flop>0.: foot = foot.lerp(Vector3(side*.3,.35+.3*sin(time*11.+i*PI),-.3-.35*cos(time*11.+i*PI)),flop)
		var up: float = sin(PI*gait.air[i])
		var hip := torso.transform*Vector3(side*.17,-.02,-.02)
		# The heel rises when the foot leaves the ground behind the body.
		var behind := clampf((torso.position.z-foot.z)*.55,-.15,.5)
		var heel := foot+Vector3(0,.34+.1*behind,-.24-.14*up)
		var far := hip.distance_to(heel)
		if far>THIGH+SHIN: heel = hip+(heel-hip)*(THIGH+SHIN)/far
		var knee := Flesh.joint(hip,heel,THIGH,SHIN,Vector3(side*.3,.15,1.))
		Flesh.span(bones[i][0],hip,knee,THIGH,Vector3.BACK)
		Flesh.span(bones[i][1],knee,heel,SHIN,Vector3.BACK)
		Flesh.span(bones[i][2],heel,foot+Vector3.UP*.05,HOCK,Vector3.BACK)
		toes[i].position = foot
		toes[i].rotation = Vector3(.85*up+.5*maxf(0.,behind)*up,side*.14,0)
	var spine := torso.transform*chest.transform
	for i in 2:
		var side := 1. if i else -1.
		var j := i+2
		var root := spine*Vector3(side*.43,.64,.02)
		var up: float = sin(PI*gait.air[j])
		# Arms swing against the legs while it walks upright.
		var stroll := sin(gait.phase*TAU+(0. if i else PI))*clampf(gait.speed/1.4,0.,1.2)
		var hang := Vector3(side*(.62+.03*sin(time*1.3+i)),1.06+.05*absf(stroll),.38+.3*stroll+.03*sin(time*1.7+i*2.))
		if leaving: hang += Vector3(-side*.1,-.05,.05)
		hang = hang.lerp(Vector3(side*.92,2.25+.1*sin(time*31.+i),.98),burst)
		if grip>0.:
			# One hand keeps the hood, the other helps with the first grab.
			var hood: Vector3 = back*(prey+Vector3.UP*1.3)
			if i==1: hang = hang.lerp(hood+Vector3(0.,.06,-.16),grip)
			else: hang = hang.lerp(hood+Vector3(-.3,-.25,0),grip*smoothstep(0.,.35,lunge))
		var ground: Vector3 = back*gait.at[j]+Vector3(0,.15,-.1)
		var wrist := hang.lerp(ground,smoothstep(.15,.95,prowl))
		if flop>0.: wrist = wrist.lerp(Vector3(side*1.1,2.3+.2*sin(time*8.+i*2.),.25),flop)
		var far := root.distance_to(wrist)
		if far>UPPER+FORE: wrist = root+(wrist-root)*(UPPER+FORE)/far
		var elbow := Flesh.joint(root,wrist,UPPER,FORE,Vector3(side*(.55+.5*prowl),.1+.35*prowl,-1.))
		Flesh.span(bones[j][0],root,elbow,UPPER,Vector3.BACK)
		Flesh.span(bones[j][1],elbow,wrist,FORE,Vector3.BACK)
		hands[i].position = wrist
		hands[i].rotation = Vector3(lerpf(1.15,.06+.9*up,prowl)-1.5*burst,-side*lerpf(.25,-.12,prowl),side*.12*(1.-prowl))
		var curl := lerpf(.34+.12*sin(time*1.4+i),.02+.62*up,prowl)
		curl = lerpf(curl,-.18+.22*sin(time*26.),burst)
		if i==1: curl = lerpf(curl,.78,grip)
		for k in 4:
			var ripple := .1*sin(time*3.1-k*.8+i)*(1.-prowl)
			fingers[i*4+k][0].rotation.x = curl*.75+ripple
			fingers[i*4+k][1].rotation.x = curl*1.15+ripple+.12

func _head(dt: float, alert: bool, searching: bool, burst: float) -> void:
	var lean := torso.rotation.x+chest.rotation.x
	# Slow sniffing circles while it searches, a dead level stare in a chase.
	var sniffing := float(searching)*(1.-tension)
	neck.rotation.x = -lean*.5+.3*prowl+.14*sniffing*sin(time*3.3)
	neck.rotation.y = .34*sniffing*sin(time*1.25)+.1*sin(time*.9)*(1.-tension)
	mask.rotation.x = -lean*.5-.3*prowl+.1*(1.-prowl)+.2*sniffing+.28*float(leaving)-.06*burst
	mask.rotation.y = (.5 if searching else .12)*sin(time*2.45)*(1.-.8*tension)
	mask.rotation.z = .07*sin(time*2.1)*(1.-.6*tension)+.34*sniffing
	# It keeps looking at what it caught, pleased with itself.
	neck.rotation.y += .5*grip*(1.-.6*burst)
	mask.rotation.y += .42*grip
	mask.rotation.x += .2*grip
	perk = lerpf(perk,1. if alert else (.72 if searching else (-.55 if leaving else 0.)),1.-exp(-dt*7.))
	var stream := clampf(gait.speed*.11,0.,.7)*prowl
	for i in 2:
		var side := 1. if i else -1.
		# Each ear hunts for sound on its own. The chase locks both forward.
		var seek := sin(time*(1.3 if i else 1.7)+i*2.1)
		ears[i].rotation.z = -side*lerpf(1.25,.34,clampf(perk,-.8,1.))+side*.05*sin(time*2.5)
		ears[i].rotation.y = side*.35*(1.-maxf(perk,0.))+seek*(.75 if searching else .3)*(1.-tension)
		ears[i].rotation.x = .12*tension-stream-.5*maxf(-perk,0.)+.1*seek*(1.-tension)
		# Quick flicks, like a cat bothered by a fly.
		ears[i].rotation.z += side*.22*pow(maxf(0.,sin(time*1.1+i*2.6)),40.)
	jaw.rotation.x = .1+.16*grip*(1.+sin(time*7.))+.42*tension+.07*sin(time*9.)*tension+.72*burst
	var taste := maxf(sniffing,maxf(burst,.75*tension))
	for i in tongue.size():
		tongue[i].rotation.x = lerpf(-.12,.42,taste)+.16*sin(time*5.-i*.9)*taste
		tongue[i].rotation.y = .2*sin(time*3.7-i*.8)*taste
	# In a gallop it hangs out of the corner of the mouth and flaps behind.
	var pant := prowl*tension
	tongue[0].scale = Vector3(1.+.25*pant,1.,lerpf(.35,1.,taste)+.75*pant)
	for i in tongue.size():
		tongue[i].rotation.y += (.34-.05*i)*pant
		tongue[i].rotation.x += (.1+.22*sin(gait.phase*TAU-i*.9))*pant
	flame.light_energy = (.52+.83*tension+.12*sin(time*5.))*(1.+.9*fury)
	flame.light_color = FIRE.lerp(Color("ff2a18"),fury)
	scowl.visible = fury>.3
	scowl.scale = Vector3.ONE*lerpf(.6,1.,clampf((fury-.3)/.4,0.,1.))
	# Short broken twitches of the head, only once it is angry.
	if fury>.3: mask.rotation.z += .3*fury*signf(sin(time*23.))*pow(maxf(0.,sin(time*1.7)),12.)

func _build_hips() -> void:
	var g := Flesh.new()
	g.tube([Vector3(0,-.16,-.03),Vector3(0,-.03,-.03),Vector3(0,.13,-.02),Vector3(0,.32,0),Vector3(0,.52,.01)],[Vector2(.1,.09),Vector2(.23,.18),Vector2(.215,.17),Vector2(.135,.12),Vector2(.16,.14)],BARK,10,COAL)
	for side in [-1.,1.]:
		g.tube([Vector3(side*.07,.16,.13),Vector3(side*.2,.14,.07),Vector3(side*.26,.02,-.02)],[Vector2(.03,.03),Vector2(.05,.045),Vector2(.02,.02)],WOOD,6)
		# Sinews between pelvis and ribs.
		for z in [-.07,.09]: g.beam(Vector3(side*.15,.1,z),Vector3(side*.1,.5,z*1.1),.026,.018,g.shade_of(WOOD),5)
	for i in 5: g.claw(Vector3(0,.02+.12*i,-.15),Vector3(0,.1+.13*i,-.33),Vector3(0,.03,-.02),.05,BONE.darkened(.35))
	# A rope of roots for a belt.
	for i in 14:
		var a := TAU*i/14.
		var b := TAU*(i+1)/14.
		g.beam(Vector3(sin(a)*.235,.09+.02*(i%2),cos(a)*.19-.02),Vector3(sin(b)*.235,.09+.02*((i+1)%2),cos(b)*.19-.02),.03,.03,g.shade_of(Color("8b6a43")),5)
	g.grow(torso,"Pelvis",skin)
	for i in 9:
		var a := TAU*(i+.5)/9.
		var strip := Node3D.new()
		torso.add_child(strip)
		strip.position = Vector3(sin(a)*.22,.07,cos(a)*.175-.02)
		g = Flesh.new()
		g.rng.seed = 40+i
		var long: float = [.62,.8,.5,.92,.7][i%5]*(.72 if cos(a)>.3 else 1.)
		var out := Vector3(sin(a),0,cos(a))
		var wide := Vector3(cos(a),0,-sin(a))*.085
		g.rag(Vector3.ZERO,Vector3.DOWN*long+out*.1,wide,out*.05,[ASH,BARK,COAL][i%3],.012)
		g.rag(out*.015,Vector3.DOWN*long*.55+out*.11,wide*.7,out*.04,[MOSS.darkened(.25),ASH,WOOD.darkened(.35)][i%3],.01)
		g.grow(strip,"Strip",skin)
		rags.append(strip)
	# What is left of earlier apprentices: a hat, a sneaker, a bell.
	for i in 3:
		var t := Node3D.new()
		torso.add_child(t)
		t.position = [Vector3(.25,.07,.06),Vector3(-.25,.07,.03),Vector3(-.13,.06,.17)][i]
		g = Flesh.new()
		g.beam(Vector3.ZERO,Vector3.DOWN*.15,.009,.009,BONE,4)
		if i==0:
			g.beam(Vector3.DOWN*.37,Vector3.DOWN*.355,.15,.14,Color("5e59a6"),9)
			g.tube([Vector3(0,-.355,0),Vector3(.01,-.25,0),Vector3(.04,-.15,.01),Vector3(.1,-.13,.01)],[Vector2(.095,.095),Vector2(.065,.065),Vector2(.03,.03),Vector2(.006,.006)],Color("6f69bd"),8)
			g.beam(Vector3.DOWN*.35,Vector3.DOWN*.32,.099,.092,Color("e0b45c"),9)
		elif i==1:
			g.box(Vector3(0,-.27,.03),Vector3(.1,.035,.25),Color("ece3d2"))
			g.tube([Vector3(0,-.15,-.04),Vector3(0,-.2,-.03),Vector3(0,-.25,-.01)],[Vector2(.045,.05),Vector2(.048,.06),Vector2(.05,.09)],Color("b4434a"),7)
			g.gem(Vector3(0,-.235,.08),Vector3(.05,.045,.085),Color("b4434a"),7)
			for k in 3: g.beam(Vector3(-.025,-.2-.012*k,.035+.03*k),Vector3(.025,-.2-.012*k,.035+.03*k),.006,.006,Color.WHITE,4)
		else:
			g.glow = .2
			g.beam(Vector3.DOWN*.14,Vector3.DOWN*.22,.02,.055,BRONZE,8)
			g.beam(Vector3.DOWN*.22,Vector3.DOWN*.24,.062,.06,Color("e3aa6c"),8)
			g.gem(Vector3.DOWN*.25,Vector3(.016,.022,.016),COAL,5)
		g.grow(t,"Trophy",skin)
		trophies.append(t)

func _build_chest() -> void:
	var g := Flesh.new()
	g.rng.seed = 7
	# A dark hollow trunk, the ribs grow around it.
	g.tube([Vector3(0,-.04,0),Vector3(0,.14,-.05),Vector3(0,.36,-.1),Vector3(0,.58,-.08),Vector3(0,.78,-.01),Vector3(0,.9,.06)],[Vector2(.14,.12),Vector2(.17,.11),Vector2(.22,.11),Vector2(.27,.13),Vector2(.21,.14),Vector2(.11,.11)],COAL,10,ASH.darkened(.3))
	for side in [-1.,1.]:
		for i in 6:
			var y := .08+.108*i
			var w: float = [.22,.27,.31,.335,.33,.29][i]
			var d: float = [.15,.19,.22,.23,.21,.17][i]
			var gap := .035+.012*absf(i-3.)
			var curve := [Vector3(side*.05,y+.1,-.17),Vector3(side*w*.72,y+.09,-.13),Vector3(side*w,y+.04,.0),Vector3(side*w*.78,y-.01,d*.72),Vector3(side*gap*1.6,y-.05,d)]
			var bark := [Vector2(.03,.03),Vector2(.036,.03),Vector2(.034,.026),Vector2(.028,.022),Vector2(.01,.01)]
			g.tube(curve,bark,BONE.darkened(.42) if i%2 else WOOD,6)
		# Shoulder knots and collar bones.
		g.gem(Vector3(side*.42,.65,.01),Vector3(.15,.16,.15),g.shade_of(BARK),8)
		g.gem(Vector3(side*.45,.72,-.02),Vector3(.11,.1,.12),g.shade_of(MOSS),7)
		g.tube([Vector3(side*.05,.74,.16),Vector3(side*.24,.76,.15),Vector3(side*.42,.7,.05)],[Vector2(.03,.03),Vector2(.04,.035),Vector2(.05,.045)],WOOD,6)
		for k in 3:
			var root := Vector3(side*(.36+.07*k),.75-.03*k,-.05-.02*k)
			g.claw(root,root+Vector3(side*(.1+.05*k),.3-.05*k,-.13),Vector3(side*.05,.02,0),.05,BARK.lightened(.06))
	for i in 7:
		var y := .02+.13*i
		var z := [-.11,-.16,-.2,-.22,-.2,-.16,-.1][i] as float
		g.gem(Vector3(0,y,z),Vector3(.055,.06,.07),g.shade_of(BONE.darkened(.3)),6)
		g.claw(Vector3(0,y+.02,z-.03),Vector3(0,y+.15,z-.24-.05*sin(i*PI/6.)),Vector3(0,-.01,-.03),.044,BONE.darkened(.25))
	# Overlapping shingles over the back and shoulders: bark, ash, then moss.
	for row in 4:
		var number := 9-row
		for i in number:
			var a := PI+(float(i)/(number-1)-.5)*3.5
			var out := Vector3(sin(a),0,cos(a))
			var y := .84-.13*row
			var ring := .17+.05*row
			var root := Vector3(out.x*ring*1.35,y,out.z*ring*.75-.03)
			var tip := root+out*(.15+.03*row)+Vector3.DOWN*(.3+.09*row+.06*sin(i*2.7+row))
			g.rag(root,tip,Vector3(out.z,0,-out.x)*(.085+.01*row),out*.05,[BARK,ASH,MOSS.darkened(.2),BARK.darkened(.2)][(row+i)%4],.004)
	g.grow(chest,"Ribcage",skin)
	g = Flesh.new()
	g.glow = 1.5
	g.gem(Vector3.ZERO,Vector3(.085,.17,.075),FIRE,7)
	g.glow = 2.6
	g.gem(Vector3(0,.01,.03),Vector3(.04,.1,.055),Color("ffd08a"),6)
	g.glow = .8
	for i in 6:
		var d := Vector3(cos(i*TAU/6.),sin(i*TAU/6.)*1.3,0)
		g.beam(d*.06,d*.17+Vector3(0,0,-.03),.012,.004,Color("c64a2a"),4)
	core = g.bake(chest,"Ember",false)
	core.position = Vector3(0,.4,.07)
	g = Flesh.new()
	g.tube([Vector3(0,-.05,-.03),Vector3(0,.1,.03),Vector3(0,.22,.11),Vector3(0,.31,.2)],[Vector2(.13,.13),Vector2(.095,.1),Vector2(.09,.095),Vector2(.11,.1)],BARK,9,COAL)
	for i in 5:
		var x := -.07+.035*i
		g.beam(Vector3(x*1.3,-.06,.09),Vector3(x,.25,.24),.018,.013,g.shade_of(WOOD),5)
	for i in 3: g.claw(Vector3(0,.02+.1*i,-.08+.07*i),Vector3(0,.16+.1*i,-.26+.06*i),Vector3(0,.01,-.03),.04,BONE.darkened(.25))
	g.grow(neck,"Neck",skin)

func _build_mask() -> void:
	var g := Flesh.new()
	g.rng.seed = 3
	g.mottle = .07
	g.gem(Vector3(0,.08,-.02),Vector3(.33,.52,.29),COAL,10)
	for side in [-1.,1.]:
		g.beam(Vector3(side*.12,.2,-.04),Vector3(side*.34,.34,-.05),.13,.1,BARK)
		# Two overlapping plates: a long cheek and a brow above it.
		var chin := Vector3(side*.068,-.344,.32)
		var brow := Vector3(side*.205,.29,.21)
		g.beam(chin,brow,.04,.152,WOOD,7)
		g.beam(brow,brow+Vector3(side*.13,.34,-.06),.153,.005,BARK,7)
		g.beam(chin,Vector3(side*.01,-.52,.32),.044,.002,BRONZE,5)
		g.tube([Vector3(side*.1,.16,.375),Vector3(side*.2,.25,.35),Vector3(side*.33,.28,.24),Vector3(side*.42,.37,.1)],[Vector2(.022,.022),Vector2(.045,.032),Vector2(.05,.035),Vector2(.008,.008)],BARK.lightened(.08),6)
		for i in 4:
			# Carved grooves and bronze nails along the cheek.
			var y := .17-.1*i
			var x := .285-.05*i
			g.beam(Vector3(side*x,y,.3-.006*i),Vector3(side*(x-.085),y-.045,.372-.004*i),.011,.004,COAL,4)
			g.gem(Vector3(side*(x+.012),y+.045,.285),Vector3(.016,.016,.016),BRONZE,5)
		# Short branches crown the head.
		for i in 3:
			var root := Vector3(side*(.05+.07*i),.45-.04*i,-.06)
			var tip := root+Vector3(side*(.05+.1*i),.34-.07*i,-.11)
			g.claw(root,tip,Vector3(side*.04,.02,-.03),.05,BARK)
			g.beam(root.lerp(tip,.5),root.lerp(tip,.5)+Vector3(side*.1,.11,.02),.018,.002,g.shade_of(BARK),4)
		# Thin feelers below the jaw line.
		for i in 3: g.tube([Vector3(side*(.13+.035*i),-.2+.05*i,.22-.05*i),Vector3(side*(.17+.05*i),-.38+.03*i,.24-.05*i),Vector3(side*(.15+.05*i),-.56+.06*i,.2-.05*i)],[Vector2(.016,.016),Vector2(.011,.011),Vector2(.002,.002)],WOOD,5)
		g.gem(Vector3(side*.03,-.13,.385),Vector3(.014,.032,.02),COAL,5)
	g.gem(Vector3(0,.37,.26),Vector3(.07,.1,.05),g.shade_of(MOSS),7)
	g.gem(Vector3(-.12,.44,.17),Vector3(.1,.06,.08),g.shade_of(MOSS),7)
	# Upper row of fangs.
	for i in range(-3,4):
		var root := Vector3(.033*i,-.25-.006*absf(i),.35-.018*absf(i))
		g.claw(root,root+Vector3(0,-.12+.016*absf(i),.012),Vector3(0,0,.006),.016,BONE)
	g.glow = 2.8
	for i in [-1,0,1]:
		g.gem(Vector3(.087*i,.024,.357),Vector3(.024,.234-.108*abs(i),.03),FIRE,5)
	# Cracks that glow from the inside.
	g.glow = 1.3
	for crack in [[Vector3(.1,.28,.352),Vector3(.15,.37,.33),Vector3(.13,.46,.27)],[Vector3(-.17,.02,.35),Vector3(-.21,-.06,.335),Vector3(-.18,-.13,.34)]]:
		for i in 2: g.beam(crack[i],crack[i+1],.008,.005,FIRE,4)
	g.glow = .92
	for i in 3:
		g.hoop(Vector3(0,.08,-.15),.53+i*.048,.012,BRONZE,.16+i*.29,PI-.16-i*.29,26)
	g.grow(mask,"ListeningMask",skin)
	for side in [-1.,1.]:
		var ear := Node3D.new()
		mask.add_child(ear)
		ear.position = Vector3(side*.3,.3,-.05)
		_ear(ear,side)
		ears.append(ear)

func _build_jaw() -> void:
	mask.add_child(jaw)
	jaw.position = Vector3(0,-.27,.14)
	jaw.scale = Vector3.ONE*1.25
	var g := Flesh.new()
	g.rng.seed = 5
	g.tube([Vector3(0,-.02,-.04),Vector3(0,-.08,.06),Vector3(0,-.12,.15),Vector3(0,-.13,.23)],[Vector2(.16,.06),Vector2(.14,.05),Vector2(.1,.045),Vector2(.04,.03)],BARK,8,COAL)
	for side in [-1.,1.]:
		g.tube([Vector3(side*.17,.05,-.03),Vector3(side*.15,-.03,.08),Vector3(side*.09,-.09,.19),Vector3(side*.02,-.12,.26)],[Vector2(.045,.04),Vector2(.035,.035),Vector2(.03,.03),Vector2(.02,.02)],WOOD,6)
		for i in 3: g.tube([Vector3(side*(.03+.035*i),-.14,.2-.05*i),Vector3(side*(.035+.04*i),-.27-.03*i,.2-.05*i),Vector3(side*(.03+.03*i),-.36-.05*(i%2),.16-.04*i)],[Vector2(.018,.018),Vector2(.012,.012),Vector2(.001,.001)],MOSS.darkened(.1) if i%2 else WOOD,5)
	for i in range(-3,4):
		var tooth := Vector3(.038*i,-.075+.01*absf(i),.25-.027*absf(i))
		g.claw(tooth,tooth+Vector3(.004*i,.13-.015*absf(i),.012),Vector3(0,0,.01),.017,Color("f0d8a8"))
	g.glow = 1.5
	g.gem(Vector3(0,-.03,.06),Vector3(.1,.03,.09),FIRE,7)
	g.grow(jaw,"Jaw",skin)
	var at: Node3D = jaw
	for i in 5:
		var link := Node3D.new()
		at.add_child(link)
		link.position = Vector3(0,-.025,.08) if i==0 else Vector3(0,0,.095)
		g = Flesh.new()
		g.glow = .35
		var w := .05-.008*i
		g.tube([Vector3.ZERO,Vector3(0,.004,.05),Vector3(0,0,.1)],[Vector2(w,.018),Vector2(w-.003,.02),Vector2(w-.008,.014)],Color("a5384a"),7)
		g.grow(link,"Tongue",skin,false)
		tongue.append(link)
		at = link
	mask.add_child(scowl)
	g = Flesh.new()
	g.glow = 3.2
	for side in [-1.,1.]:
		for i in 3:
			g.gem(Vector3(side*(.15+.07*i),.1+.13*i,.42-.03*i),Vector3(.036,.085-.014*i,.03),Color("ff3b22"),5)
	g.bake(scowl,"Scowl",false)
	mask.add_child(flame)
	flame.position = Vector3(0,-.14,.58)
	flame.omni_range = 2.8
	flame.light_color = FIRE

func _bone(title: String, points: Array, radii: Array, tint: Color, detail: Callable, second := COAL) -> Node3D:
	var at := Node3D.new()
	add_child(at)
	var g := Flesh.new()
	g.rng.seed = title.hash()
	g.tube(points,radii,tint,9,second)
	detail.call(g)
	g.grow(at,title,skin)
	return at

func _build_leg(side: float) -> void:
	var thigh := _bone("Thigh",[Vector3(0,.08,0),Vector3(0,-.08,0),Vector3(0,-.27,.015),Vector3(0,-.5,.01),Vector3(0,-.68,0)],[Vector2(.08,.09),Vector2(.135,.155),Vector2(.125,.145),Vector2(.075,.085),Vector2(.07,.075)],BARK,func(g):
		for i in 9:
			var a := i*2.4
			var out := Vector3(sin(a),0,cos(a))
			g.rag(out*.11+Vector3.DOWN*(.03+.035*i),out*.16+Vector3.DOWN*(.25+.04*i),Vector3(out.z,0,-out.x)*.055,out*.03,[ASH,COAL,MOSS.darkened(.3)][i%3],.004)
		g.gem(Vector3(0,-.66,.055),Vector3(.065,.085,.05),g.shade_of(WOOD),7)
		g.claw(Vector3(0,-.63,.08),Vector3(0,-.52,.2),Vector3(0,-.01,.02),.035,BONE.darkened(.3)))
	var shin := _bone("Shin",[Vector3(0,.03,0),Vector3(0,-.12,-.03),Vector3(0,-.32,-.025),Vector3(0,-.52,0),Vector3(0,-.66,0)],[Vector2(.065,.07),Vector2(.08,.1),Vector2(.055,.07),Vector2(.042,.048),Vector2(.05,.055)],ASH,func(g):
		g.tube([Vector3(0,-.04,.07),Vector3(0,-.3,.05),Vector3(0,-.58,.045)],[Vector2(.02,.02),Vector2(.018,.018),Vector2(.014,.014)],WOOD,5)
		for i in 5: g.rag(Vector3(.03*sin(i*2.),-.08-.07*i,-.08+.01*i),Vector3(.04*sin(i*2.),-.24-.07*i,-.17+.016*i),Vector3(.035,0,0),Vector3(0,0,-.02),[COAL,BARK,MOSS.darkened(.3)][i%3],.004)
		g.claw(Vector3(0,-.62,-.04),Vector3(0,-.53,-.19),Vector3(0,-.01,-.02),.034,BONE.darkened(.25)))
	var hock := _bone("Hock",[Vector3(0,.03,0),Vector3(0,-.1,0),Vector3(0,-.3,0),Vector3(0,-.45,0)],[Vector2(.05,.055),Vector2(.042,.045),Vector2(.045,.05),Vector2(.07,.06)],BARK,func(g):
		for i in 3: g.beam(Vector3(-.03+.03*i,-.02,.04),Vector3(-.045+.045*i,-.42,.05),.013,.018,g.shade_of(WOOD),5)
		for i in 4:
			var a := i*TAU/4.+.4
			g.hoop(Vector3(0,-.12,0),.056,.016,BRONZE,a,a+1.3,5,false))
	bones.append([thigh,shin,hock])
	var toe := Node3D.new()
	add_child(toe)
	var g := Flesh.new()
	g.rng.seed = 12
	g.gem(Vector3(0,.07,0),Vector3(.09,.07,.1),g.shade_of(BARK),8)
	for i in 3:
		var turn := (i-1)*.48+side*.05
		var d := Vector3(sin(turn),0,cos(turn))
		g.tube([d*.03+Vector3.UP*.075,d*.14+Vector3.UP*.095,d*.235+Vector3.UP*.05],[Vector2(.05,.045),Vector2(.045,.045),Vector2(.034,.034)],WOOD if i==1 else BARK,7)
		g.claw(d*.22+Vector3.UP*.055,d*.4+Vector3.UP*.006,Vector3.UP*.028,.034,BONE.darkened(.1))
	g.claw(Vector3(0,.06,-.06),Vector3(0,.008,-.22),Vector3.UP*.02,.035,BONE.darkened(.2))
	g.grow(toe,"Talons",skin)
	toes.append(toe)

func _build_arm(side: float) -> void:
	var upper := _bone("UpperArm",[Vector3(0,.06,0),Vector3(0,-.1,0),Vector3(0,-.3,.01),Vector3(0,-.62,0),Vector3(0,-.9,0)],[Vector2(.08,.08),Vector2(.11,.115),Vector2(.085,.095),Vector2(.055,.06),Vector2(.062,.065)],BARK,func(g):
		for i in 9:
			var a := i*2.4+.6
			var out := Vector3(sin(a),0,cos(a))
			g.rag(out*.085+Vector3.DOWN*(.02+.045*i),out*.15+Vector3.DOWN*(.3+.045*i),Vector3(out.z,0,-out.x)*.05,out*.03,[MOSS.darkened(.15),ASH,COAL][i%3],.006)
		g.tube([Vector3(0,-.15,.1),Vector3(0,-.5,.07),Vector3(0,-.85,.05)],[Vector2(.02,.02),Vector2(.018,.018),Vector2(.014,.014)],WOOD,5)
		g.claw(Vector3(0,-.86,-.04),Vector3(0,-.74,-.27),Vector3(0,-.02,-.04),.05,BONE.darkened(.25)))
	var fore := _bone("Forearm",[Vector3(0,.03,0),Vector3(0,-.15,0),Vector3(0,-.38,0),Vector3(0,-.72,0),Vector3(0,-.97,0)],[Vector2(.06,.062),Vector2(.085,.09),Vector2(.07,.075),Vector2(.045,.048),Vector2(.05,.05)],ASH,func(g):
		for i in 3: g.tube([Vector3(-.05+.05*i,-.06,.055),Vector3(-.035+.035*i,-.5,.06),Vector3(-.03+.03*i,-.94,.04)],[Vector2(.018,.018),Vector2(.016,.016),Vector2(.012,.012)],WOOD,5)
		for i in 3: g.claw(Vector3(0,-.16-.17*i,-.07+.01*i),Vector3(0,-.06-.17*i,-.22+.03*i),Vector3(0,-.01,-.02),.036,BONE.darkened(.3))
		# Bronze bands with a glowing inlay.
		for y in [-.8,-.87]: g.beam(Vector3.UP*y,Vector3.UP*(y-.035),.064,.066,BRONZE,10)
		g.glow = 1.1
		g.gem(Vector3(0,-.84,.065),Vector3(.018,.03,.014),FIRE,5)
		g.glow = 0.
		for i in 3: g.rag(Vector3(.03*(i-1),-.3-.12*i,-.06),Vector3(.05*(i-1),-.68-.08*i,-.13),Vector3(.04,0,0),Vector3(0,0,-.03),[ASH,BARK,MOSS.darkened(.2)][i],.014))
	bones.append([upper,fore])
	var hand := Node3D.new()
	add_child(hand)
	var g := Flesh.new()
	g.tube([Vector3(0,0,-.03),Vector3(0,.005,.06),Vector3(0,0,.17)],[Vector2(.05,.045),Vector2(.09,.045),Vector2(.1,.035)],BARK,8,ASH)
	for i in 4: g.gem(Vector3(-.075+.05*i,.03,.165),Vector3(.022,.02,.026),g.shade_of(BRONZE.darkened(.2)),6)
	g.grow(hand,"Palm",skin)
	hands.append(hand)
	for i in 4:
		# Three long fingers and a thumb on the inner side.
		var thumb := i==3
		var base := Node3D.new()
		hand.add_child(base)
		base.position = Vector3(-side*.085,0,.05) if thumb else Vector3(-.072+.072*i,0,.165)
		base.rotation.y = -side*.85 if thumb else .26*(i-1)
		var l: float = .13 if thumb else [.19,.22,.18][i]
		g = Flesh.new()
		g.tube([Vector3.ZERO,Vector3(0,.008,l*.5),Vector3(0,0,l)],[Vector2(.034,.032),Vector2(.026,.026),Vector2(.031,.03)],ASH,7)
		g.grow(base,"Finger",skin)
		var tip := Node3D.new()
		base.add_child(tip)
		tip.position.z = l
		g = Flesh.new()
		g.tube([Vector3.ZERO,Vector3(0,.004,l*.4),Vector3(0,0,l*.72)],[Vector2(.03,.029),Vector2(.022,.022),Vector2(.025,.025)],BARK,7)
		g.claw(Vector3(0,.002,l*.66),Vector3(0,-.055,l*.66+.24),Vector3(0,.018,0),.025,BONE)
		g.grow(tip,"Claw",skin)
		fingers.append([base,tip])

## A cupped leaf of bark with a torn rim. Opens towards +Z, grows along +Y.
func _ear(at: Node3D, side: float) -> void:
	var g := Flesh.new()
	g.rng.seed = 21
	g.mottle = .07
	var rows := 9
	var rim: Array = []
	for i in rows+1:
		var t := float(i)/rows
		var w := .07+.3*sin(PI*pow(t,.75))*(1.-.25*t)
		var y := 1.22*t
		var back := -.17*sin(PI*t)
		# Every other rib sticks out of the rim, one bite is missing.
		var tear := .72 if i==5 and side>0. else 1.+.16*float(i%2)
		rim.append([Vector3(-w*tear,y+.05*float(i%2),.02),Vector3(-w*.5,y+.01,back*.8),Vector3(0,y,back),Vector3(w*.5,y+.01,back*.8),Vector3(w*tear,y+.06*float(i%2),.02)])
	for i in rows:
		for half in 4:
			var a: Vector3 = rim[i][half]
			var b: Vector3 = rim[i][half+1]
			var c: Vector3 = rim[i+1][half+1]
			var d: Vector3 = rim[i+1][half]
			g.glow = .1
			g.quad(a,b,c,d,g.shade_of(Color("6a3a36") if half in [1,2] else Color("53302f")))
			g.glow = 0.
			var off := Vector3.FORWARD*.022
			g.quad(b+off,a+off,d+off,c+off,g.shade_of(ASH if i%2 else BARK))
		# Veins run from the middle to the rim.
		if i>0 and i<rows-1:
			g.glow = .25
			for half in [0,4]: g.beam(rim[i][2]+Vector3.BACK*.012,rim[i+1][half]*Vector3(.9,1,1)+Vector3.BACK*.012,.011,.003,Color("a04a3c"),4)
			g.glow = 0.
	g.beam(Vector3(0,-.12,0),Vector3(0,.1,-.03),.09,.1,BARK,7)
	g.tube([Vector3(0,.05,-.05),Vector3(0,.6,-.2),Vector3(0,1.3,-.03)],[Vector2(.035,.035),Vector2(.025,.025),Vector2(.004,.004)],BARK,6)
	for i in 5: g.rag(Vector3(side*.02*(i-2),.02+.05*i,.05),Vector3(side*.05*(i-2),.24+.06*i,.1),Vector3(.02,0,0),Vector3(0,0,.03),MOSS.darkened(.1),.004)
	g.hoop(Vector3(side*.33,.6,.02),.06,.014,BRONZE,0.,TAU,12)
	g.beam(Vector3(side*.33,.54,.02),Vector3(side*.33,.36,.02),.006,.006,BRONZE,4)
	g.gem(Vector3(side*.33,.3,.02),Vector3(.03,.08,.03),BRONZE,6)
	g.grow(at,"Ear",skin)
