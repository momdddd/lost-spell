extends Node3D
## Rigid-piece character. Positive local Z is the direction the toes face.
const SUITS := [preload("res://actors/models/Quiet.glb"),preload("res://actors/models/Stargazer.glb"),preload("res://actors/models/Herbalist.glb")]
const WEAVE := preload("res://actors/weave.gdshader")
const NAMES := ["Тихоня","Звездочёт","Травник"]
const PAIRS := ["Высокие «Искры»","Кеды «Полночь»","Низкие «Мох»","Кривоносы","Ушастые тапки","Жабьи сапоги"]
const MOODS := ["Невозмутимость","Улыбка","Удивление","Тревога"]
const COLORS := ["Родной цвет","Сумерки","Лагуна"]
const DYES := [Vector3.ONE,Vector3(1.65,.61,1.3),Vector3(.52,1.59,1.54)]
const SAVE := "user://style.cfg"
var model: Node3D
var look := [0,0,0,0]
signal dressed
const Finery := preload("res://actors/finery.gd")
## Held in the right hand, see actors/finery.gd.
var staff: Node3D
var crystal: MeshInstance3D
var shining := true
const Trinket := preload("res://actors/trinket.gd")
## Worn on the hood, see actors/trinket.gd.
var trinket := 0
var ornament: Node3D
const Gear := preload("res://actors/gear.gd")
## Which staff, see actors/gear.gd. Takes effect with dress() or wield().
var wand := 0
var hood := ShaderMaterial.new()
var fabric := ShaderMaterial.new()
var plain := ShaderMaterial.new()
var mouth := ShaderMaterial.new()
var pieces := {}
var rest := {}
var time := 0.0
var offset := Vector2.ZERO
var spring_velocity := Vector2.ZERO
var airborne := 0.0
var stride := 0.0
var squash := 0.0
## Hanging from a claw by the hood: legs run in the air, arms fly.
var dangle := false
## Upside down in the claws.
var flipped := false
var _flip := 0.
## 1 when the feet fly away, 0 when it stands again.
var slip := 0.
## Seconds of the whole somersault, and of its parts: in the air, on the face.
const FLIP := 1.8
const LANDS := .56
const RISES := 1.16
## Height of the middle of a mage, everything turns around it.
const MIDDLE := .72
## Out cold. The last part of the somersault, getting up, comes afterwards.
var fainted := false
## The mouth that holds this mage, see threat/shade.gd.
var jaws: Node3D
var stars: Node3D
var _hang := 0.
## Set by world/gestures.gd: what is shown, for how long, how much of it is
## seen already, and where the listener is, seen from this mage.
var gesture := 0
var gesture_age := 0.
var gesture_mix := 0.
var attend := 0.
## Something floats at the right hand, so that arm is not free.
var loaded := false
## Both hands above the head, a mushroom stands on the hat.
var lifting := false
var _up := 0.
var _lips := Vector3.ONE

static func saved() -> Array:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE)!=OK: return [0,0,0,0]
	var result := []
	for field in ["suit","shoes","face","dye"]:
		var n = cfg.get_value("wizard",field,0)
		result.append(clampi(n,0,{"face":3,"shoes":PAIRS.size()-1}.get(field,2)) if n is int else 0)
	return result

func save() -> void:
	var cfg := ConfigFile.new()
	var keys := ["suit","shoes","face","dye"]
	for i in 4: cfg.set_value("wizard",keys[i],look[i])
	cfg.set_value("wizard","trinket",trinket)
	cfg.set_value("wizard","staff",wand)
	if cfg.save(SAVE)!=OK: push_warning("Не удалось сохранить облик.")

static func saved_trinket() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE)!=OK: return 0
	var n = cfg.get_value("wizard","trinket",0)
	return clampi(n,0,Trinket.COUNT-1) if n is int else 0

static func saved_wand() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE)!=OK: return 0
	var n = cfg.get_value("wizard","staff",0)
	return clampi(n,0,Gear.STAFFS.size()-1) if n is int else 0

func wield(kind: int) -> void:
	if kind==wand: return
	wand = kind
	dress(look)

func wear(kind: int) -> void:
	trinket = kind
	if ornament: ornament.free()
	ornament = Trinket.build(kind,pieces.Hood)

func dress(style: Array) -> void:
	look = style.duplicate()
	if model:
		model.free()
		pieces.clear()
		rest.clear()
	model = SUITS[style[0]].instantiate()
	add_child(model)
	if style[1]>=Gear.FIRST_SHOE:
		for key in ["ShoeL","ShoeR"]: model.get_node(key).mesh = Gear.shoe(style[1]-Gear.FIRST_SHOE)
	elif style[1]!=style[0]:
		var donor: Node3D = SUITS[style[1]].instantiate()
		for key in ["ShoeL","ShoeR"]:
			model.get_node(key).mesh = donor.get_node(key).mesh
		donor.free()
	for mat in [plain,hood,fabric,mouth]: mat.shader = WEAVE
	for mat in [hood,fabric]:
		mat.set_shader_parameter("fabric",1.)
		mat.set_shader_parameter("dye",DYES[style[3]])
	for m in model.get_children():
		pieces[String(m.name)] = m
		rest[String(m.name)] = m.position
		m.material_override = plain
	pieces.Hood.material_override = hood
	pieces.Coat.material_override = fabric
	pieces.Mouth.material_override = mouth
	mouth.set_shader_parameter("smile",[0.,.026,0.,-.022][style[2]])
	ornament = null
	wear(trinket)
	_lips = Vector3(.38,2.52,1.5) if style[2]==2 else Vector3.ONE
	pieces.Mouth.scale = _lips
	Finery.dress_up(self)
	reset_motion()
	dressed.emit()

func shine(on: bool) -> void:
	shining = on
	if crystal: crystal.visible = on

func reset_motion() -> void:
	squash = 0
	offset = Vector2.ZERO
	spring_velocity = Vector2.ZERO
	airborne = 0.0
	stride = 0.0
	hood.set_shader_parameter("lag",offset)

func act(kind: int, age: float, mix: float, toward: float) -> void:
	gesture = kind
	gesture_age = age
	gesture_mix = mix
	attend = toward

func land(speed: float) -> void:
	squash = minf(1.,speed*.2)
	spring_velocity.y -= squash*1.5

func animate(dt: float, speed: float, air: bool, vy: float, turn: float, reach := 0.) -> void:
	dt = minf(dt,.06)
	time += dt
	stride += dt*speed*(3.65 if speed>4 else 4.35)
	airborne = move_toward(airborne,float(air),dt*8.)
	squash = move_toward(squash,0,dt*4.)
	slip = move_toward(slip,0.,dt/FLIP)
	if fainted: slip = 1.-RISES/FLIP
	_flip = move_toward(_flip,float(flipped and dangle),dt*3.)
	_hang = move_toward(_hang,float(dangle),dt*5.)
	stride += dt*17.*_hang
	var run := clampf(speed/5.65,0,1)*(1.-_hang)
	var walk := clampf(speed/2.,0.,1.)*(1.-airborne)
	var bounce := absf(sin(stride))*walk
	var dip := sin(squash*PI)
	var lift := .01*sin(time*2.85)+(.028+.046*run)*bounce-.073*dip
	var swing := cos(stride)*walk
	var roll := .063*swing+.017*sin(time*1.9)
	var slope := .19*run+.082*dip-.065*airborne
	model.rotation = Vector3(slope-.28*_hang+.12*_hang*sin(time*6.),0,roll+.16*_hang*sin(time*4.3))
	model.position = Vector3(.035*swing,0,-.42*slope)
	if _flip>0.:
		model.rotation.z += PI*_flip
		model.position.y += 1.55*_flip
	if slip>0.:
		# A somersault backwards that is a quarter short: it lands on its face.
		var now := somersault((1.-slip)*FLIP)
		model.rotation = Vector3(-now.turn,0,.1*sin(time*9.)*now.lie*(0. if fainted else 1.))
		model.position = Vector3(0,now.middle,0)-model.basis*Vector3.UP*MIDDLE
	for key in ["Coat","Face","Hood","Mouth","ArmL","ArmR"]:
		pieces[key].position = rest[key]+Vector3.UP*lift
	if trinket in [5,10]: ornament.rotation.y = time*.7
	pieces.Hood.rotation.z = -.023*sin(time*2.4)-.035*swing
	pieces.Coat.rotation.y = -.073*swing
	for side in [-1.,1.]:
		var suffix := "R" if side>0 else "L"
		var leg: MeshInstance3D = pieces["Leg"+suffix]
		var shoe: MeshInstance3D = pieces["Shoe"+suffix]
		var arm: MeshInstance3D = pieces["Arm"+suffix]
		var kick: float = side*(swing*(.48+.38*run)+airborne*.58*(1.-_hang)+_hang*.95*sin(stride))
		var up := .106*maxf(0.,-side*sin(stride))*walk+.069*airborne
		var foot: Vector3 = rest["Shoe"+suffix]+Vector3(0,up,.30*sin(kick))
		# Keep the stance foot at floor height despite upper body roll.
		foot.y += slope*foot.z-roll*foot.x
		shoe.position = foot
		shoe.rotation = Vector3(-slope-.32*kick+.13*airborne,side*.08,-roll)
		leg.position = rest["Leg"+suffix]+Vector3.UP*lift
		var delta := leg.position-foot
		leg.rotation = Vector3(atan2(delta.z,delta.y),0,0)
		leg.scale.y = delta.length()/.296
		arm.rotation = Vector3(kick*.98-(1.24*reach if side<0 else 0.),0,side*(.045*sin(time*3.1)+airborne*.82*(1.-_hang)+.15*run+_hang*(1.9+.45*sin(time*19.+side))))
	_act(lift)
	_raise(dt)
	_topple()
	_bitten()
	# The staff stands while the arm swings and dips forward for a spell.
	staff.basis = pieces.ArmL.basis.inverse()*Basis.from_euler(Vector3(.05+.62*reach+.1*run,0,.05-.06*swing))
	crystal.rotation.y = time*1.2
	# Tip follows a damped spring, driven by yaw, vertical velocity and foot impact.
	var target := Vector2(.018*sin(time*2.35)-.047*swing-.012*clampf(turn,-6,6),-.017*vy-.06*bounce+.019*sin(time*2.8))
	for i in 3:
		spring_velocity += (161.*(target-offset)-11.*spring_velocity)*dt/3.
		offset = (offset+spring_velocity*dt/3.).limit_length(.128)
	hood.set_shader_parameter("lag",offset*(.56 if look[0]==2 else 1.))

## The somersault at this second: how far it has turned backwards, how high the
## middle of the body is, how tight the ball is and how flat it lies. The eyes of
## the own mage follow the same numbers, see walker.gd.
static func somersault(t: float) -> Dictionary:
	var turn := .55*smoothstep(0.,.14,t)+(1.5*PI-.55)*clampf((t-.12)/(LANDS-.12),0.,1.)
	turn += .5*PI*smoothstep(RISES,FLIP-.06,t)
	var middle := MIDDLE
	if t<LANDS: middle = lerpf(MIDDLE,.2,pow(t/LANDS,3.))+.95*sin(PI*pow(t/LANDS,.85))
	elif t<RISES:
		# Two bounces on the belly.
		middle = .2+.17*maxf(0.,sin(PI*(t-LANDS)/.22))*float(t<LANDS+.22)+.06*maxf(0.,sin(PI*(t-LANDS-.22)/.14))*float(t>LANDS+.22 and t<LANDS+.36)
	else: middle = lerpf(.2,MIDDLE,smoothstep(RISES,FLIP-.1,t))
	return {"turn":turn,"middle":middle,"tuck":smoothstep(.1,.24,t)*(1.-smoothstep(.4,LANDS,t)),
		"lie":smoothstep(LANDS-.05,LANDS+.03,t)*(1.-smoothstep(RISES,RISES+.34,t)),"kick":smoothstep(0.,.07,t)*(1.-smoothstep(.1,.24,t)),
		"push":smoothstep(RISES-.16,RISES+.05,t)*(1.-smoothstep(RISES+.2,FLIP-.1,t))}

func _put_foot(suffix: String, foot: Vector3, tilt: float) -> void:
	var shoe: MeshInstance3D = pieces["Shoe"+suffix]
	var leg: MeshInstance3D = pieces["Leg"+suffix]
	shoe.position = foot
	shoe.rotation.x = tilt
	var delta := leg.position-foot
	leg.rotation = Vector3(atan2(delta.z,delta.y),0,-atan2(delta.x,delta.y)*.6)
	leg.scale.y = clampf(delta.length()/.296,.35,1.9)

## Arms, legs and the hat during the somersault. Nothing here moves together.
func _topple() -> void:
	var flat := 0.
	if slip>0.:
		var t := (1.-slip)*FLIP
		var now := somersault(t)
		flat = now.lie
		for side in [-1.,1.]:
			var suffix := "R" if side>0 else "L"
			var late := .05 if side>0. else 0.
			var own := somersault(maxf(0.,t-late))
			var twitch := (.05*sin(time*13.+side) if not fainted else .03*maxf(0.,sin(time*2.3+side*2.)))*flat
			var rest_at: Vector3 = rest["Shoe"+suffix]
			# Heels shoot forward, knees come to the chin, then all four fly apart.
			var foot: Vector3 = rest_at+Vector3(0,.16,.5)*own.kick+Vector3(-side*.02,.3,.3)*own.tuck+Vector3(side*.2,.05+twitch,-.03)*flat+Vector3(side*.02,.2,.16)*now.push
			_put_foot(suffix,foot,-.9*own.kick-.7*own.tuck+.9*flat)
			var whirl := clampf(t/.2,0.,1.)*(1.-smoothstep(.14,.28,t))
			var arm := Vector3(-1.45*own.tuck,0,side*.5*own.tuck)
			arm = arm.lerp(Vector3(-time*23.-side,0,side*1.3),whirl)
			arm = arm.lerp(Vector3(-.5+.1*side,0,side*(1.75+.5*twitch)),flat)
			arm = arm.lerp(Vector3(-1.5,0,side*.35),now.push)
			pieces["Arm"+suffix].rotation = arm
		# The hat arrives a moment after its owner.
		var pop := maxf(0.,sin(PI*clampf((t-LANDS)/.46,0.,1.)))
		pieces.Hood.position += Vector3(.05*pop,.34*pop,.05*pop)
		pieces.Hood.rotation += Vector3(.5*pop,1.4*pop,.35*pop)
		pieces.Hood.scale.y = 1.-.22*sin(PI*clampf((t-LANDS-.44)/.2,0.,1.))
	elif _up<=0.: pieces.Hood.scale.y = 1.
	if flat>.4 and stars==null: _make_stars()
	if stars==null: return
	stars.visible = flat>.4
	if stars.visible:
		stars.position = model.transform*Vector3(0,1.25,.1)+Vector3.UP*.42
		stars.rotation = Vector3(.16*sin(time*2.),time*3.4,0)

func _make_stars() -> void:
	var g := preload("res://world/facets.gd").new()
	g.glow = 1.6
	for i in 5:
		var at := Vector3(cos(i*TAU/5.),.05*sin(i*2.),sin(i*TAU/5.))*.34
		for k in 2: g.gem(at,Vector3(.045,.014,.045) if k else Vector3(.014,.05,.014),Color("ffe48a") if i%2 else Color("fff6cf"),4)
	stars = g.bake(self,"Stars",false)

## Across the mouth like a slipper in the teeth of a dog: the body follows every
## jerk of the head, arms and legs come later.
func _bitten() -> void:
	if jaws==null: return
	var at := jaws.global_transform.orthonormalized()
	var whip: float = jaws.get_meta("whip",0.)
	var late: float = jaws.get_meta("late",0.)
	var size := global_basis.get_scale().x
	# Belly in the teeth, head to the left of the beast, face up.
	var lay := at.basis*Basis.from_euler(Vector3(.25*late,0,PI*.5+.22*late))*Basis(Vector3.UP,.35)
	var frame := Transform3D(lay.scaled(Vector3.ONE*size),at.origin-lay*Vector3.UP*MIDDLE*size)
	model.global_transform = frame
	for side in [-1.,1.]:
		var suffix := "R" if side>0 else "L"
		_put_foot(suffix,rest["Shoe"+suffix]+Vector3(side*.05+.3*late,.1+.06*sin(time*17.+side),.28*whip+.14*sin(time*15.+side*2.)),.5*whip)
		pieces["Arm"+suffix].rotation = Vector3(1.1*late+.4*sin(time*16.+side),0,side*1.7-.8*late)
	pieces.Hood.rotation += Vector3(.25*late,0,.4*late)

## Lays the gesture over the walk. Everything animate() does not set by itself
## is put back here, so a broken gesture leaves no crooked neck.
func _raise(dt: float) -> void:
	_up = move_toward(_up,float(lifting),dt*6.)
	if _up<=0.: return
	var w := _up*_up*(3.-2.*_up)
	pieces.ArmR.rotation = pieces.ArmR.rotation.lerp(Vector3(-.15,0,2.35),w)
	pieces.ArmL.rotation = pieces.ArmL.rotation.lerp(Vector3(-.15,0,-2.35),w)
	pieces.ArmR.position += Vector3(.06,.2,.08)*w
	pieces.ArmL.position += Vector3(-.06,.2,.08)*w
	# The hat gives way under the weight.
	pieces.Hood.scale.y = lerpf(1.,.8,w)
	model.position.y -= .05*w

func _act(lift: float) -> void:
	for key in ["Hood","Face","Mouth"]:
		pieces[key].rotation.y = 0.
		pieces[key].rotation.x = 0.
	pieces.Mouth.scale = _lips
	var w := gesture_mix*(1.-_hang)
	if gesture==0 or w<=0.: return
	w = w*w*(3.-2.*w)
	var t := gesture_age
	var free := 0. if loaded else w
	var hand: Vector3 = pieces.ArmR.rotation
	# The sleeves are short, so the hand is carried out of the coat as well.
	var shift := Vector3.ZERO
	var head := 0.
	match gesture:
		1:
			hand = Vector3(0,0,1.7+.25*sin(t*12.))
			model.rotation.x -= .09*w
			model.position.y += .03*absf(sin(t*6.))*w
		2:
			hand = Vector3(-2.05,0,-.62)
			shift = Vector3(-.12,.04,.34)
			model.position.y -= .05*w
			pieces.Hood.rotation.x = .1*w
		3:
			hand = Vector3(-1.5-.07*sin(minf(t*9.,PI)),0,.1)
			model.rotation.x += .1*w
		4:
			head = clampf(attend,-.6,.6)+.05*sin(t*5.)
			hand = Vector3(-.45,0,2.25)
			shift = Vector3(.1,.16,.12)
			pieces.Hood.rotation.z += .16*signf(attend)*w
		5:
			hand = Vector3(.3*sin(t*16.),0,1.7+.2*sin(t*16.))
			pieces.Hood.rotation.z += .2*sin(t*16.)*w
			pieces.Mouth.scale = _lips*Vector3(1.+.35*w,1.+1.6*w,1.)
			model.position.y += .09*absf(sin(t*9.))*w
		6:
			hand = Vector3(0,0,1.15+.55*sin(t*7.5))
			pieces.ArmL.rotation = pieces.ArmL.rotation.lerp(Vector3(0,0,-1.15+.45*sin(t*7.5)),w)
			model.position.y += .13*absf(sin(t*7.5))*w
			model.rotation.z += .09*sin(t*7.5)*w
			# Two turns on the spot, none with a full hand.
			if not loaded: model.rotation.y = TAU*2.*smoothstep(.35,2.65,t)
	pieces.ArmR.rotation = pieces.ArmR.rotation.lerp(hand,free)
	pieces.ArmR.position += shift*free
	if head:
		for key in ["Hood","Face","Mouth"]:
			pieces[key].rotation.y = head*w
			pieces[key].position = (rest[key] as Vector3).rotated(Vector3.UP,head*w)+Vector3.UP*lift
