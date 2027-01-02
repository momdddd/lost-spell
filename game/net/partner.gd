extends Node3D
## Position is the last accepted pose for distance checks. Only the child
## presentation is smoothed, so lag cannot change ownership decisions.
const Wizard := preload("res://actors/wizard.gd")
const BODY := preload("res://actors/walker.gd").BODY
const Batch := preload("res://world/facets.gd")
## Does somebody sit in this seat?
var present := false
## The last accepted pose, passed on to the other guests.
var pose := PackedFloat32Array([0,0,0,0,0,0,0,0,0,0,0,0])
var magic := preload("res://magic/enchantment.gd").new()
var bound := 0.
## What the mage shows now, see world/gestures.gd.
var gesture := 0
var hugged := false
## Where the mushroom is held, INF when nobody carries it.
var lug := Vector3.INF
var falls := 0:
	set(value):
		falls = value
		magic.art.set_ghost(ghost,magic.code)
var ghost: bool:
	get: return falls>=3
var visual := Node3D.new()
var mage := Wizard.new()
var held := MeshInstance3D.new()
var lamp := OmniLight3D.new()
var speed := 0.
var vertical := 0.
var flying := false
var yaw := 0.
var initialized := false
var sway := 0.

func _ready() -> void:
	add_child(visual)
	visual.scale = Vector3.ONE*BODY
	visual.add_child(mage)
	mage.rotation.y = PI
	mage.dress([0,0,0,0])
	add_child(magic)
	magic.setup(mage)
	visual.add_child(held)
	held.material_override = Batch.shared
	held.layers = 2
	held.hide()
	visual.add_child(lamp)
	lamp.position = Vector3(.48,1.42,-.3)
	lamp.light_color = Color("7cebd7")
	lamp.light_energy = .85
	lamp.omni_range = 4.6
	hide()

func carry(mesh: Mesh) -> void:
	held.mesh = mesh
	held.visible = mesh!=null

func forget() -> void:
	initialized = false
	present = false
	pose.fill(0.)
	bound = 0.
	gesture = 0
	hugged = false
	lug = Vector3.INF
	falls = 0
	magic.reset()
	carry(null)
	hide()

func receive(data: PackedFloat32Array) -> void:
	pose = data.slice(3,15)
	var pos := Vector3(data[3],data[4],data[5])
	var style := [clampi(int(data[11]),0,2),clampi(int(data[12]),0,Wizard.PAIRS.size()-1),clampi(int(data[13]),0,3),clampi(int(data[14])%10,0,2)]
	var wand := clampi(int(data[14])%100000/1000,0,Wizard.Gear.STAFFS.size()-1)
	if style!=mage.look or wand!=mage.wand:
		mage.wand = wand
		mage.dress(style)
	var trinket := clampi(int(data[14])%1000/10,0,Wizard.Trinket.COUNT-1)
	if trinket!=mage.trinket: mage.wear(trinket)
	gesture = clampi(int(data[14])/100000,0,102)
	yaw = data[6]
	speed = clampf(data[7],0.,9.2)
	if flying and data[9]<.5: mage.land(absf(vertical))
	if not flying and data[9]>.5 and data[8]>2. and absi(magic.code)==3: magic.art.quip()
	vertical = clampf(data[8],-10.,8.)
	flying = data[9]>.5
	lamp.visible = data[10]>.5
	mage.shine(lamp.visible)
	var old := visual.global_position
	position = pos
	if not initialized or old.distance_to(pos)>2.8:
		visual.position = Vector3.ZERO
		visual.rotation.y = yaw
		initialized = true
		show()
	else:
		visual.global_position = old

func _process(dt: float) -> void:
	if not initialized: return
	sway += dt
	var blend := 1.-exp(-16.*dt)
	if lug!=Vector3.INF: visual.global_position = visual.global_position.lerp(lug,1.-exp(-26.*dt))
	else: visual.position = visual.position.lerp(Vector3.ZERO,blend)
	var turn := angle_difference(visual.rotation.y,yaw)
	visual.rotation.y += turn*blend
	mage.loaded = held.visible
	mage.animate(dt,speed/BODY,flying,vertical,turn*12.)
	if held.visible:
		mage.pieces.ArmR.rotation.z = 1.75
		mage.pieces.ArmR.rotation.x = -.18
		held.position = Vector3(-1.39 if magic.code==-3 else -.768,1.20+.042*sin(sway*2.8),-.09)
		held.rotation.y = sway*.55
