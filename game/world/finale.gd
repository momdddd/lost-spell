extends Node3D
## What everybody sees behind the result of the night: the mages who got away
## dance by the portal, or the listener shows off its catch. Only a picture,
## played by each computer for itself. It runs while the round stands still.
const Wizard := preload("res://actors/wizard.gd")
const Shade := preload("res://threat/shade.gd")
const Woods := preload("res://world/woods.gd")
const Gestures := preload("res://world/gestures.gd")
const EYE := Vector3(-.35,1.45,7.1)
const AIM := Vector3(-.62,1.5,0.)
## The board with the result stands on the left, so the stage is on the right.
const STAGE := Vector3(1.72,0,2.75)
const PLACES := [Vector3.ZERO,Vector3(-1.05,0,-.5),Vector3(1.05,0,-.55),Vector3(-.55,0,-1.6),Vector3(.62,0,-1.65),Vector3(1.75,0,-1.5)]
const LURK := [Vector3.ZERO,Vector3(-1.5,0,.1),Vector3(1.35,0,-.7),Vector3(-1.1,0,-1.5),Vector3(.9,0,-1.9),Vector3(1.95,0,-1.6)]
const BEAT := 3.
## Dances, teases the forest left behind, dances again, waves.
const STEPS := [Gestures.Kind.DANCE,Gestures.Kind.TEASE,Gestures.Kind.DANCE,Gestures.Kind.CALL]
var game
var on := false
var won := false
var clock := 0.
var cast: Array[Wizard] = []
var stalker: Shade
var cam := Camera3D.new()
var lamp := OmniLight3D.new()
var sparks := CPUParticles3D.new()

## A crowd and the long ears need more room.
func _back(count: int) -> Vector3:
	return Vector3(.45,0,-1.5) if not won else Vector3(.3,0,-1.3) if count>3 else Vector3.ZERO

func _ready() -> void:
	game = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	# After the friends have shown themselves for this frame.
	process_priority = 50
	cam.fov = 50.
	cam.far = 78.
	add_child(cam)
	lamp.position = STAGE+Vector3(-.9,2.7,2.1)
	lamp.omni_range = 7.5
	add_child(lamp)
	var bit := BoxMesh.new()
	bit.size = Vector3(.045,.07,.012)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.emission_enabled = true
	paint.emission = Color("ffd9a0")
	paint.emission_energy_multiplier = .25
	bit.material = paint
	sparks.mesh = bit
	sparks.amount = 70
	sparks.lifetime = 4.5
	sparks.preprocess = 2.5
	sparks.position = STAGE+Vector3(0,3.5,-.6)
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents = Vector3(2.4,.1,1.3)
	sparks.direction = Vector3.DOWN
	sparks.spread = 35.
	sparks.gravity = Vector3(0,-.35,0)
	sparks.initial_velocity_min = .2
	sparks.initial_velocity_max = .6
	sparks.angle_max = 360.
	sparks.angular_velocity_min = -240.
	sparks.angular_velocity_max = 240.
	sparks.particle_flag_rotate_y = true
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.,.34,.67])
	ramp.colors = PackedColorArray([Color("71f9ef"),Color("ffbf59"),Color("e4a1ff")])
	ramp.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	sparks.color_initial_ramp = ramp
	sparks.emitting = false
	add_child(sparks)
	hide()
	set_process(false)

func play() -> void:
	if on: return
	on = true
	won = game.state!=game.Phase.LOST
	clock = 0.
	var all: Array = game.pair.mages()
	while cast.size()<all.size():
		var m := Wizard.new()
		add_child(m)
		cast.append(m)
	for i in cast.size():
		var m := cast[i]
		m.visible = i<all.size()
		if not m.visible: continue
		var who: Wizard = game.player.avatar if all[i]==game.player else all[i].mage
		m.trinket = who.trinket
		m.wand = who.wand
		m.dress(who.look)
		m.reset_motion()
		m.shine(true)
		m.dangle = not won and i==0
		var at: Vector3 = STAGE+(PLACES if won else LURK)[i]+_back(all.size())
		m.position = Woods.pos(at.x,at.z)
		m.rotation = Vector3(0,_to_eye(at)+.13*(i%3-1),0)
	if not won and not stalker:
		stalker = Shade.new()
		add_child(stalker)
	if stalker:
		stalker.visible = not won
		stalker.position = Woods.pos(STAGE.x+.55,STAGE.z-3.)
		stalker.rotation.y = _to_eye(stalker.position)-.12
		stalker.fury = .6
		stalker.grip = 1.
	lamp.light_color = Color("ffd6a0") if won else Color("ff9a78")
	lamp.light_energy = 1.5 if won else .7
	sparks.emitting = won
	sparks.visible = won
	game.hud.stand_aside(true)
	_stir(true)
	show()
	cam.make_current()
	set_process(true)
	_process(0.)

func stop() -> void:
	if not on: return
	on = false
	hide()
	set_process(false)
	sparks.emitting = false
	game.hud.stand_aside(false)
	_stir(false)
	for m in game.pair.friends: m.visible = m.present
	game.player.show()
	if not game.title.visible: game.player.camera_mode(game.player.third)

## Fire, trees and wind go on behind the board as they do behind the first screen.
func _stir(stirred: bool) -> void:
	var mode := Node.PROCESS_MODE_ALWAYS if stirred else Node.PROCESS_MODE_INHERIT
	for node in [game.site,game.woods,game.audio.wind,game.audio.fire]: node.process_mode = mode

func _to_eye(from: Vector3) -> float:
	return atan2(EYE.x-from.x,EYE.z-from.z)

func _process(dt: float) -> void:
	if not game.hud.menu.visible or game.fitting.visible or game.title.visible or not game.finished:
		stop()
		return
	clock += dt
	# The real ones stand at the gate, in the middle of the picture.
	game.player.hide()
	for m in game.pair.friends: m.hide()
	var drift := 1. if game.hud.options.values.sway else 0.
	cam.position = EYE+Vector3(.16*sin(clock*.19),.05*sin(clock*.27),0)*drift
	cam.look_at(AIM+Vector3(.08*sin(clock*.15),0,0)*drift)
	game.woods.follow(cam.global_position,dt)
	if won: _dance(dt)
	else: _gloat(dt)

func _dance(dt: float) -> void:
	for i in cast.size():
		if not cast[i].visible: continue
		var t := clock+.38*i
		var age := fposmod(t,BEAT)
		var step: int = STEPS[(int(t/BEAT)+i)%STEPS.size()]
		cast[i].act(step,age,clampf(minf(age*6.,(BEAT-age)*6.),0.,1.),0.)
		cast[i].animate(dt,0.,false,0.,0.)

func _gloat(dt: float) -> void:
	# It sniffs at the catch from time to time, and looks proud in between.
	var mood := fposmod(clock,7.)
	if mood<dt and clock>1.: stalker.lunge = .8
	var hand: Vector3 = stalker.to_global(Vector3(.42,0.,1.42))
	cast[0].position = Vector3(hand.x,Woods.ground(hand.x,hand.z)+.42+.04*sin(clock*3.1),hand.z)
	stalker.prey = cast[0].global_position
	stalker.grip = 1.
	stalker.sway(dt,false,mood>4.2)
	for i in cast.size():
		if not cast[i].visible: continue
		# Friends stand right behind it and hope to stay unnoticed.
		if i: cast[i].act(Gestures.Kind.HUSH,clock+i,minf(clock*2.,1.),0.)
		cast[i].animate(dt,0.,false,0.,0.)
