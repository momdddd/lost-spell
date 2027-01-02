extends CharacterBody3D
## Local apprentice. Input and movement are separate to make replay tests deterministic.
signal footfall(running: bool)
signal landed(speed: float)
signal lamp_changed(lit: bool)
const Batch := preload("res://world/facets.gd")
## The mages are small, so the whole forest and everybody in it is huge. Every
## height of a mage is measured in BODY, the world itself keeps its size.
const BODY := .7
const SPEED := 2.5
const SPRINT := 4.35
const SNEAK := 1.36
## Above AUDIBLE a step can be heard, above RUNNING it is a run.
const AUDIBLE := 1.46
const RUNNING := 3.2
## Share of the speed that is left in the water of the mire.
const WADE := .68
const Woods := preload("res://world/woods.gd")
const EYE := 1.31*BODY
const PITCH_LIMIT := 1.44
const RADIUS := 0.26
const GRAVITY := 18.0
const TAKEOFF_SPEED := 4.6
const LEDGE_GRACE := 0.075
const INPUT_BUFFER := 0.1

var magic := preload("res://magic/enchantment.gd").new()
var eye_level := EYE
var bound := 0.
## Held by the claws of the listener, and where its hand is.
var hauled := false
var haul := Vector3.ZERO
## A mushroom in the arms of a friend, see world/porter.gd.
var lugged := false
var lug := Vector3.ZERO
var _tilt := 0.
## Catches since the last revival. The third one turns the mage into a ghost.
## All catches of this round, a revival does not forget them.
var falls_total := 0
var falls := 0:
	set(value):
		if value>falls: falls_total += 1
		falls = value
		magic.art.set_ghost(ghost,magic.code)
		_show_hand()
var ghost: bool:
	get: return falls>=3
var rising := false
## Velocity of one throw, consumed by the next walk step.
var shove := Vector3.ZERO
var quiet := false
var wading := false
## The hugger hangs on the back: no running, short steps.
var hugged := false
var view := Camera3D.new()
## Carries the eyes. Stands still except in a somersault and between teeth.
var neck := Node3D.new()
## What only the own eyes see. The camera of the diary leaves it out.
const HANDS := 1<<9
## Out cold after the teeth, lying where it was dropped.
var fainted := false
## The teeth move the eyes themselves, no swinging from a claw.
var mauled := false
var _bite := 0.
var _bitten := Transform3D.IDENTITY
var _peeking := false
var focus := Node3D.new()
var jewel: MeshInstance3D
var hand_art: MeshInstance3D
var light := OmniLight3D.new()
var sensitivity := 1.0
## Field of view and mouse direction from the settings.
var sight := 67.
var flipped := false
var sway_enabled := true
var lit := true
## Gravity of this night, and whether the crystal refuses to shine.
var weight := 1.
## A gift of the brew for the feet, see items/recipes.gd.
var pace := 1.
## Seconds the heels still burn, see world/marvels.gd.
var heels := 0.
var snuffed := false:
	set(value):
		if snuffed==value: return
		snuffed = value
		set_lamp(true)
## 0..1, the lamp gutters while the listener is close.
var unease := 0.
## After a catch the eyes are pulled to the listener for a second.
var stare := 0.
var stare_point := Vector3.ZERO
var phase := 0.0
var walking := 0.0
var clock := 0.0
var distance_walked := 0.0
var step_left := 0.35
var lean := Vector2.ZERO
var bob := 0.0
var accepts_input := true
var reached := 0.0
var _jump_request := 0.0
var _floor_grace := 0.0
var _landing := 0.0
var _arm_drift := 0.0

func _ready() -> void:
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.57*BODY
	capsule.radius = RADIUS
	collision.shape = capsule
	collision.position = Vector3.UP * capsule.height/2.0
	add_child(collision)
	floor_snap_length = 0.33
	floor_stop_on_slope = true
	floor_constant_speed = true
	view.name = "Eyes"
	view.position.y = EYE
	view.near = 0.022
	view.far = 78.0
	view.fov = sight
	view.current = true
	add_child(neck)
	neck.add_child(view)
	focus.name = "Wand"
	view.add_child(focus)
	focus.scale = Vector3.ONE*0.48
	_make_wand()
	add_child(light)
	light.light_color = Color("8affe8")
	light.omni_range = 7.4
	light.omni_attenuation = 1.18
	light.light_cull_mask = 1
	light.shadow_bias = .06
	light.shadow_normal_bias = 1.4
	light.light_energy = 1.65
	light.position.y = EYE
	_pose(0.0)
	_body()
	_make_grip()

func stare_at(point: Vector3) -> void:
	stare = .9
	stare_point = point

func _stare(dt: float) -> void:
	if stare<=0.: return
	stare = maxf(0.,stare-dt)
	view.fov = lerpf(sight,52.,sin(minf(stare/.9,1.)*PI))
	var to := stare_point-(global_position+Vector3.UP*eye_level)
	var pull := 1.-exp(-dt*13.)
	rotation.y = lerp_angle(rotation.y,atan2(-to.x,-to.z),pull)
	view.rotation.x = lerp_angle(view.rotation.x,clampf(atan2(to.y,Vector2(to.x,to.z).length()),-PITCH_LIMIT,PITCH_LIMIT),pull)

func launch(dir: Vector3) -> void:
	# Nobody can hold on to that. A guest hears of it from the host a bit later.
	lugged = false
	dir.y = 0.
	shove = dir.normalized()*9.+Vector3.UP*6.

func reset_at(p: Vector3) -> void:
	velocity = Vector3.ZERO
	shove = Vector3.ZERO
	eye_level = EYE
	quiet = false
	lugged = false
	slip = 0.
	fainted = false
	avatar.fainted = false
	_bite = 0.
	neck.transform = Transform3D.IDENTITY
	stare = 0.
	view.fov = sight
	global_position = p
	rotation = Vector3.ZERO
	view.rotation = Vector3(-0.042,0,0)
	phase = 0.0
	distance_walked = 0
	walking = 0.0
	step_left = 0.35
	_jump_request = 0.0
	_floor_grace = 0.0
	_landing = 0.0
	_arm_drift = 0.0
	reached = 0.0
	lean = Vector2.ZERO
	set_lamp(true)
	reset_physics_interpolation()
	avatar.reset_motion()

## While the wheel of gestures is open the mouse chooses there.
var wheel
## What the mage shows now, see world/gestures.gd.
var gesture := 0
## Set by ui/pad.gd: the left stick and a pressed run.
var stick := Vector2.ZERO
var dash := false

func _unhandled_input(event: InputEvent) -> void:
	if not accepts_input or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED: return
	if event is InputEventMouseMotion:
		look(event.screen_relative)
	elif event.is_action_pressed("jump"):
		request_jump()

func request_jump() -> void:
	# One request per key press. An early tap can be used just after touching down.
	_jump_request = INPUT_BUFFER

func look(pixels: Vector2) -> void:
	if wheel and wheel.on:
		wheel.push(pixels)
		return
	rotation.y = wrapf(rotation.y-pixels.x*0.0023*sensitivity,-PI,PI)
	view.rotation.x = clampf(view.rotation.x-pixels.y*0.0023*sensitivity*(-1. if flipped else 1.),-PITCH_LIMIT,PITCH_LIMIT)
	lean = (lean-pixels*0.00023).limit_length(0.052)

func _physics_process(dt: float) -> void:
	if not accepts_input or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		# The room keeps running while a menu is open.
		rising = false
		if shove!=Vector3.ZERO or not is_on_floor() or magic.code or ghost or hauled or lugged or slip>0.: walk(Vector2.ZERO,false,dt)
		return
	var input_axis := Input.get_vector("west","east","north","south")
	quiet = Input.is_physical_key_pressed(KEY_CTRL)
	if stick!=Vector2.ZERO:
		input_axis = stick.normalized()
		quiet = quiet or stick.length()<preload("res://ui/pad.gd").SOFT
	rising = ghost and Input.is_physical_key_pressed(KEY_SPACE)
	walk(input_axis,Input.is_action_pressed("run") or dash,dt)

func walk(axis: Vector2, running: bool, dt: float) -> void:
	if hauled and bound>0.:
		# The hand pulls, walls still stop the body.
		velocity = ((haul-position)*9.).limit_length(7.5)
		shove = Vector3.ZERO
		_jump_request = 0.
		_floor_grace = 0.
		move_and_slide()
		walking = move_toward(walking,0.,dt*8)
		return
	if lugged:
		velocity = ((lug-position)*14.).limit_length(11.)
		shove = Vector3.ZERO
		_floor_grace = 0.
		move_and_slide()
		walking = move_toward(walking,0.,dt*8)
		return
	if slip>0.:
		axis = Vector2.ZERO
		_jump_request = 0.
	var grounded := is_on_floor()
	_floor_grace = LEDGE_GRACE if grounded else maxf(0.0,_floor_grace-dt)
	if magic.code==-2: axis = Vector2.UP
	if absi(magic.code)==5:
		axis = Vector2.ZERO
		_jump_request = 0.
	if bound>0. or magic.code==-4:
		shove = Vector3.ZERO
		axis = Vector2.ZERO
		velocity.x = 0.
		velocity.z = 0.
		_jump_request = 0.
	var direction := basis * Vector3(axis.x,0,axis.y).limit_length()
	var speed := SPRINT if running and axis.y < -0.1 else SPEED
	speed *= pace
	if absi(magic.code)==2: speed *= 1.62
	elif heels>0.:
		speed *= 1.32
		quiet = false
	if quiet and magic.code!=-2: speed = SNEAK
	if hugged: speed = minf(speed,1.6)
	wading = Woods.wading(position) and not ghost and absi(magic.code)!=1
	if wading: speed *= WADE
	var floating := ghost and magic.code!=-7
	if floating: speed *= 1.3
	var acceleration := 23.0 if not direction.is_zero_approx() else 32.0
	if not grounded:
		acceleration = 9.5 if not direction.is_zero_approx() else 4.0
	elif slip>0.: acceleration = 4.5
	var lateral := Vector2(velocity.x,velocity.z).move_toward(Vector2(direction.x,direction.z)*speed,acceleration*dt)
	velocity.x = lateral.x
	velocity.z = lateral.y
	if absi(magic.code)==1:
		# Relative to terrain, so repeated lifts cannot stack to arbitrary heights.
		var floor_y := preload("res://world/woods.gd").ground(position.x,position.z)
		var hiccup := .54*sin(magic.left*6.) if magic.code<0 else .08*sin(magic.left*3.)
		velocity.y = clampf((floor_y+1.95+hiccup-position.y)*5.,-4.,5.)
		_jump_request = 0.
		_floor_grace = 0.
	elif floating:
		# Hold Space to look over the forest.
		var base := preload("res://world/woods.gd").ground(position.x,position.z)
		velocity.y = clampf((base+(3.3 if rising else .75)+.1*sin(clock*1.9)-position.y)*3.5,-4.,4.)
		_jump_request = 0.
		_floor_grace = 0.
	elif _jump_request>0.0 and _floor_grace>0.0:
		velocity.y = 6.7 if magic.code==3 else TAKEOFF_SPEED
		if absi(magic.code)==3 or magic.code==-7: magic.art.quip()
		_jump_request = 0.0
		_floor_grace = 0.0
	else:
		velocity.y = -0.7 if grounded else maxf(-35.0,velocity.y-GRAVITY*weight*dt)
	if shove!=Vector3.ZERO:
		velocity = shove
		shove = Vector3.ZERO
		_floor_grace = 0.
	_jump_request = maxf(0.0,_jump_request-dt)
	var fall_speed := -velocity.y
	var before := position
	move_and_slide()
	var distance := Vector2(position.x-before.x,position.z-before.z).length()
	distance_walked += distance
	var pace := clampf(distance/(SPEED*dt),0.0,1.0) if is_on_floor() else 0.0
	walking = move_toward(walking,pace,dt*8)
	if is_on_floor():
		if not grounded and fall_speed>2.7:
			_landing = clampf(fall_speed/TAKEOFF_SPEED,0.0,1.3)
			step_left = 0.88
			landed.emit(fall_speed)
			return
		step_left -= distance
		var stride := 1.35 if speed>RUNNING else 1.05
		phase = fmod(phase + PI*distance/stride, TAU)
		if step_left<=0:
			step_left = stride
			if speed>AUDIBLE: footfall.emit(speed>RUNNING)

func set_lamp(on: bool) -> void:
	on = on and not snuffed
	lit = on
	light.visible = on
	jewel.visible = on
	avatar.shine(on)
	lamp_changed.emit(lit)

## Both feet left the ground at once. The slide keeps the way of the run.
const SLIP := Wizard.FLIP
var slip := 0.
func slide() -> void:
	slip = SLIP
	var run := Vector3(velocity.x,0,velocity.z)
	shove = run.normalized()*3.1+Vector3.UP*2.4

func _process(dt: float) -> void:
	clock += dt
	_stare(dt)
	_tilt = move_toward(_tilt,float(hauled and bound>0. and not mauled),dt*3.)
	# Here and not in walk(): an open menu or the end of a night do not freeze it.
	slip = maxf(0.,slip-dt) if bound<=0. and not ghost and not lugged else 0.
	if fainted and not ghost: slip = SLIP-Wizard.RISES
	avatar.fainted = fainted and not ghost
	avatar.slip = slip/SLIP
	view.rotation.z = _tilt*(.13*sin(clock*3.1)+.05*sin(clock*11.)+float(avatar.flipped)*(2.7+.15*sin(clock*9.))) if sway_enabled else 0.
	_pose(dt)
	_tumble(dt)

## The eyes fly with the head through the somersault, chin up on the ground.
func _tumble(dt: float) -> void:
	_bite = move_toward(_bite,0.,dt*3.)
	if slip<=0.:
		if _bite<=0.:
			neck.transform = Transform3D.IDENTITY
			if not third and not _peeking: focus.show()
		else: neck.transform = Transform3D.IDENTITY.interpolate_with(_bitten,_bite*_bite*(3.-2.*_bite))
		_peek(false)
		return
	var t := SLIP-slip
	var now := Wizard.somersault(t)
	var reach: float = EYE/BODY-Wizard.MIDDLE
	var eye := Vector3(0,now.middle+cos(now.turn)*reach,sin(now.turn)*reach*.55)*BODY
	eye.y = maxf(eye.y,.2)
	var nod := 0.
	if sway_enabled:
		# A little behind the body: first the own boots go past, then the sky.
		var late := Wizard.somersault(maxf(0.,t-.05))
		nod = lerpf(minf(late.turn+(.5*PI-.25)*smoothstep(Wizard.LANDS+.03,Wizard.LANDS+.27,t),TAU-.25),TAU,smoothstep(Wizard.RISES+.1,SLIP,t))
		eye += Vector3(.012*sin(clock*40.),.02*sin(clock*33.),0)*clampf(1.-absf(t-Wizard.LANDS)*7.,0.,1.)
	# The eyes sit in the front of the face, or the coat fills the picture.
	eye += Basis(Vector3.RIGHT,nod)*Vector3(0,.03,-.17)*smoothstep(.1,.2,t)
	eye.y = maxf(eye.y,.2)
	# At both ends it meets the usual place of the eyes.
	eye = view.position.lerp(eye,smoothstep(0.,.1,t)*(1.-smoothstep(SLIP-.3,SLIP,t)))
	neck.transform = Transform3D(Basis(Vector3.RIGHT,nod),eye)*Transform3D(Basis.IDENTITY,-view.position)
	_peek(t<Wizard.RISES+.25 and not third and bound<=0.)

## From the inside only the body below the hood can be seen.
func _peek(on: bool) -> void:
	if on==_peeking: return
	_peeking = on
	focus.visible = not on and not third
	avatar.visible = third or on
	for key in ["Hood","Face","Mouth"]:
		for m in [avatar.pieces[key]]+avatar.pieces[key].find_children("*","GeometryInstance3D",true,false): m.layers = 0 if on else 1

## Between the teeth. Called after the beast has moved its head, so the face
## stands still in front of the eyes and the forest flies around it.
func bitten(at: Transform3D, hard: float) -> void:
	_bite = minf(1.,_bite+hard)
	focus.hide()
	_bitten = global_transform.affine_inverse()*at*view.transform.affine_inverse()
	neck.transform = Transform3D.IDENTITY.interpolate_with(_bitten,_bite*_bite*(3.-2.*_bite))

func _pose(dt: float) -> void:
	var strength := walking if sway_enabled else 0.0
	_landing = move_toward(_landing,0.0,dt*5.8)
	var dip := 0.027*sin(minf(_landing,1.0)*PI) if sway_enabled else 0.0
	bob = 0.018*sin(phase*2)*strength-dip
	var height := .72*BODY if magic.code in [3,-7] else (1.47*BODY if magic.code==-3 else EYE)
	if slip>.3: height = .3
	eye_level = lerpf(eye_level,height,1.-exp(-dt*12.))
	view.position.y = eye_level+bob
	boom.position.y = lerpf(boom.position.y,(.89 if magic.code==3 else 1.25)*BODY,1.-exp(-dt*9.))
	lean = lean.lerp(Vector2.ZERO,1-exp(-dt*8.0))
	reached = move_toward(reached,0,dt*2.4)
	var lift := sin(reached*PI)
	_follow(dt,lift)
	_grip_pose()
	var wave := sin(clock*2.5)*0.003
	var move := Vector3(0.016*sin(phase),0.013*sin(phase*2.0),0.008*cos(phase))*strength
	var lift_speed := 0.0 if is_on_floor() or not sway_enabled else clampf(velocity.y/TAKEOFF_SPEED,-1,1)
	_arm_drift = lerpf(_arm_drift,lift_speed,1-exp(-dt*11.0))
	move.y -= 0.021*_arm_drift+dip*0.52
	focus.position = (Vector3(0.281,-0.207+wave,-0.35)+move+Vector3(lean.x,-lean.y,0)+Vector3(-0.05,0.023,-0.09)*lift)*0.48
	focus.rotation = Vector3(0.06*cos(phase)*strength-0.39*lift,-0.46+0.1*sin(phase)*strength,-0.04*sin(clock*1.8))
	_show(dt)
	jewel.rotation.y = clock*1.2
	jewel.position.y = 0.21+0.006*sin(clock*2.9)
	light.position = Vector3.UP*(eye_level+.12)+(view.transform.basis.x*.3-view.transform.basis.z*.22)*(0. if third else 1.)+(Vector3(.48,0,-.42) if third else Vector3.ZERO)
	light.light_energy = (1.-.6*_tilt)*(2.60+0.11*sin(clock*2.9))*(1.-unease*(.3+.3*sin(clock*17.)*sin(clock*7.3)))*(1.-.6*(avatar.gesture_mix if avatar.gesture==2 else 0.))
	# Right over the ground it would blind.
	light.light_energy *= 1.-.75*clampf((.95-neck.transform.basis.y.y)*2.,0.,1.) if slip>0. and not third else 1.

## From inside the hood only the staff can be seen showing something.
func _show(_dt: float) -> void:
	var w: float = avatar.gesture_mix
	if w<=0.: return
	var t: float = avatar.gesture_age
	var move := Vector3.ZERO
	var turn := Vector3.ZERO
	match avatar.gesture:
		1:
			move = Vector3(-.05,.06,-.03)
			turn.z = .42*sin(t*12.)
		2:
			move = Vector3(-.03,-.085,.02)
			turn.x = .16
		3:
			move = Vector3(-.09,.04,-.16)
			turn = Vector3(-.62,.3,0)
		4:
			move.y = -.04
			if sway_enabled: view.rotation.z += .06*w*clampf(-avatar.attend,-1.,1.)
		5:
			move.y = .05*absf(sin(t*9.))
			turn.z = .6*sin(t*16.)
		6:
			move = Vector3(.03*sin(t*7.5),.05*absf(sin(t*7.5)),0)
			turn = Vector3(0,.3*sin(t*3.75),.45*sin(t*7.5))
	focus.position += move*w*.48
	focus.rotation += turn*w

func _make_wand() -> void:
	# Camera-local geometry. Scaled toward the near plane so the hand fits inside the capsule.
	hand_art = MeshInstance3D.new()
	hand_art.layers = HANDS
	hand_art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	focus.add_child(hand_art)
	_make_hand()
	var g := Batch.new()
	for i in 5:
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/5)*0.026
		var b := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+1)/5)*0.026
		g.glow = 0.65+0.3*(i%3)
		g.tri(a,b,Vector3.UP*0.043,Color("9bfffc"))
		g.glow = 0.22+0.29*(i%3)
		g.tri(b,a,Vector3.DOWN*0.036,Color("4be0d1"))
	g.glow = 3.1
	for s in [-1,1]:
		g.hoop(Vector3(0,s*0.005,0),0.048,0.0024,Color("68e0da"),s*PI/2.0,s*PI/2.0+2.2,15,false)
		g.gem(Vector3(0.041*s,0.026*s,0.014*s),Vector3(0.003,0.007,0.003),Color("ccfff5"),4)
	jewel = g.bake(focus,"Everlight",false)
	jewel.layers = HANDS
	jewel.position = Vector3(-0.013,0.21,-0.141)

## Sleeve, hand and staff in the colours of the chosen suit.
func _make_hand() -> void:
	var g := Finery.new()
	g.rng.seed = 7
	g.mottle = .07
	var look: Array = avatar.look
	var robe := Finery.sleeve_of(look,Wizard.DYES)
	var trim: Color = [Color("b79762"),Color("ffc067"),Color("a9c76a")][look[0]]
	var wood := Color("a16b3d")
	var skin := Color("dba878")
	var palm := Vector3(0.01,-0.009,0.008)
	var wrist := Vector3(0.07,-0.068,0.08)
	var arm := Vector3(0.17,-0.19,0.191)
	var along := (wrist-arm).normalized()
	# Folds of the sleeve, gathered near the cuff.
	var path := []
	var radii := []
	for i in 9:
		var t := i/8.
		path.append(arm.lerp(wrist,t))
		radii.append(Vector2.ONE*(lerpf(.099,.073,t)+(.0065 if i%2 else -.003)*(.4+t)))
	g.tube(path,radii,robe,12,robe.darkened(.1))
	g.beam(wrist-along*.03,wrist+along*.016,.08,.085,robe.darkened(.32),12)
	for at in [-.029,.008]: g.beam(wrist+along*at,wrist+along*(at+.009),.0845,.0855,trim,12)
	var side := along.cross(Vector3.UP).normalized()
	var high := side.cross(along)
	for i in 9:
		var d := side*cos(i*TAU/9.)+high*sin(i*TAU/9.)
		var p := wrist-along*.011+d*.083
		if look[0]==1: g.gem(p,Vector3(.006,.006,.006),Color("ffe2a0"),4)
		else: g.beam(p-along*.007,p+along*.007,.003,.003,trim.lightened(.2),4)
	g.beam(wrist+along*.0162,wrist+along*.017,.08,.078,Color("21141e"),12)
	# Wrist, palm and four fingers closed around the wood.
	g.tube([wrist-along*.02,wrist.lerp(palm,.5),palm],[Vector2(.04,.036),Vector2(.041,.036),Vector2(.05,.044)],skin,9)
	g.gem(palm,Vector3(.056,.05,.05),skin,9)
	var fork := Vector3(-0.026,0.121,-0.095)
	var butt := Vector3(0.032,-0.098,0.083)
	var up := (fork-butt).normalized()
	for i in 4:
		var c := butt.lerp(fork,.56-.085*i)
		var out := Vector3(-.9,-.1,.35).slide(up).normalized()
		var face := out.cross(up)
		var knuckle := c-out*.03+face*.018+Vector3(.02,0,0)
		g.tube([knuckle,c+face*.031-out*.004,c+face*.019+out*.025,c-face*.008+out*.026],[Vector2.ONE*.0145,Vector2.ONE*.014,Vector2.ONE*.0125,Vector2.ONE*.0085],skin,7)
		g.gem(c-face*.01+out*.0295,Vector3(.006,.005,.006),skin.lightened(.35),5)
	g.tube([palm+Vector3(.03,.02,0),Vector3(.018,.04,.004),Vector3(-.012,.041,-.004)],[Vector2.ONE*.019,Vector2.ONE*.016,Vector2.ONE*.01],skin.lightened(.03),7)
	# The staff: crooked wood, cord, brass and something from the owner.
	var bend := Vector3(-0.046,0.154,-0.132)
	var tip := Vector3(-0.01,0.169,-0.146)
	g.tube([butt,butt.lerp(fork,.35)+Vector3(.002,0,.002),butt.lerp(fork,.7)-Vector3(.003,0,0),fork],[Vector2.ONE*.0165,Vector2.ONE*.0175,Vector2.ONE*.0155,Vector2.ONE*.0165],wood,9,wood.darkened(.16))
	if avatar.wand: Finery.Gear.head(g,avatar.wand,fork,Vector3(-0.013,0.21,-0.141),.5)
	else:
		g.tube([fork,bend,tip],[Vector2.ONE*.0155,Vector2.ONE*.012,Vector2.ONE*.004],wood,7)
		g.tube([fork,Vector3(.004,.146,-.112),Vector3(.018,.168,-.133)],[Vector2.ONE*.012,Vector2.ONE*.008,Vector2.ONE*.002],wood,6)
		g.tube([fork,Vector3(-.03,.142,-.085),Vector3(-.024,.172,-.1)],[Vector2.ONE*.01,Vector2.ONE*.007,Vector2.ONE*.002],wood,6)
	for n in [.77,.8,.93]: g.beam(butt.lerp(fork,n),butt.lerp(fork,n+.018),.0195,.0195,trim if n<.9 else Color("ffc067"),9)
	for i in 5: g.beam(butt.lerp(fork,.83+.018*i),butt.lerp(fork,.842+.018*i),.0178,.0178,Color("7a4630") if i%2 else Color("955034"),8)
	var charm := butt.lerp(fork,.79)+Vector3(-.018,0,.008)
	match look[0]:
		0:
			for s in [-1.,1.]: g.rag(charm,charm+Vector3(-.012+.014*s,-.062,.012),Vector3(.007,0,.004),Vector3.ZERO,Color("c9503f"))
		1:
			g.beam(charm,charm+Vector3.DOWN*.034,.0012,.0012,Color("efaf5e"),3)
			g.glow = .5
			g.gem(charm+Vector3.DOWN*.045,Vector3(.009,.014,.004),Color("ffe2a0"),4)
			g.glow = 0.
		2:
			for i in 4:
				var p := butt.lerp(fork,.86+.045*i)
				var d := Vector3(-1. if i%2 else .8,.3,.5).normalized()*.016
				var s := d.cross(up).normalized()*.009
				g.tri(p+d,p+d*2.+s,p+d*3.4+Vector3.UP*.012,Color("9cc25a"))
				g.tri(p+d,p+d*3.4+Vector3.UP*.012,p+d*2.-s,Color("7fa348"))
	var art := g.bake(focus,"Glove",false)
	hand_art.mesh = art.mesh
	hand_art.material_override = Batch.shared
	art.free()

const Finery := preload("res://actors/finery.gd")
const Wizard := preload("res://actors/wizard.gd")
var avatar := Wizard.new()
var chase := Camera3D.new()
var boom := SpringArm3D.new()
var third := false
var last_yaw := 0.

func _body() -> void:
	add_child(avatar)
	avatar.dressed.connect(_make_hand)
	avatar.wand = Wizard.saved_wand()
	avatar.dress(Wizard.saved())
	avatar.wear(Wizard.saved_trinket())
	avatar.rotation.y = PI
	avatar.scale = Vector3.ONE*BODY
	add_child(magic)
	magic.setup(avatar)
	# In first person an invisible mage sees only the floating crystal.
	magic.changed.connect(func(_code: int): _show_hand())
	landed.connect(avatar.land)
	add_child(boom)
	boom.position.y = 1.25*BODY
	boom.spring_length = 3.22*BODY
	boom.collision_mask = 1 | preload("res://world/woods.gd").CAMERA_LAYER
	boom.margin = .12
	var probe := SphereShape3D.new()
	probe.radius = .15
	boom.shape = probe
	boom.add_excluded_object(get_rid())
	boom.add_child(chase)
	chase.near = .034
	chase.far = view.far
	chase.fov = 54
	camera_mode(false)

func _show_hand() -> void:
	hand_art.visible = magic.code!=magic.INVISIBLE and not ghost

func camera_mode(outside: bool) -> void:
	third = outside
	_peek(false)
	focus.visible = not third
	avatar.visible = third
	boom.set_physics_process_internal(third)
	if third:
		chase.make_current()
		last_yaw = rotation.y
	else: view.make_current()

func _follow(dt: float, lift: float) -> void:
	if not third:
		if slip>0.: avatar.animate(dt,0.,not is_on_floor(),0.,0.)
		return
	boom.rotation.x = clampf(view.rotation.x-.20,-1.18,.68)
	avatar.visible = boom.get_hit_length()>.6
	var turn := wrapf(rotation.y-last_yaw,-PI,PI)/maxf(.001,dt)
	last_yaw = rotation.y
	var motion := Vector2(velocity.x,velocity.z).length() if walking>.02 else 0.
	avatar.loaded = carried!=null
	avatar.animate(dt,motion/BODY,not is_on_floor(),velocity.y,turn,lift)
	if carried:
		avatar.pieces.ArmR.rotation.z = 1.75
		avatar.pieces.ArmR.rotation.x = -.18

var held_art := MeshInstance3D.new()
var hand_spell := Node3D.new()
var carried: Mesh

func _make_grip() -> void:
	add_child(hand_spell)
	hand_spell.hide()
	hand_spell.add_child(held_art)
	held_art.layers = HANDS
	held_art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var g := Batch.new()
	g.glow = 1.5
	for i in 3:
		g.hoop(Vector3.DOWN*.056,.201,.005,Color("91edda"),i*TAU/3,i*TAU/3+1.55,14,false)
		var p := Vector3.RIGHT.rotated(Vector3.UP,-i*TAU/3)*.202
		g.gem(p-Vector3.UP*.056,Vector3(.01,.026,.01),Color("ffcf7d"),5)
	var ring := g.bake(hand_spell,"Lift",false)
	ring.layers = HANDS
	held_art.material_override = ring.material_override

func carry(mesh: Mesh) -> void:
	carried = mesh
	held_art.mesh = mesh
	hand_spell.visible = mesh!=null
	_grip_pose()

func _grip_pose() -> void:
	if not carried: return
	hand_spell.visible = not third or avatar.visible
	if third:
		hand_spell.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*BODY),Vector3(-1.39 if magic.code==-3 else -.768,1.20+.042*sin(clock*2.8),-.09)*BODY)
	else:
		var point := Vector3(-.172,-.070+.005*sin(clock*2.85)+.003*walking*cos(phase),-.293)
		hand_spell.transform = neck.transform*view.transform*Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.29),point)
	hand_spell.rotate_object_local(Vector3.UP,clock*1.35)
	held_art.rotation.y = -clock*.78
