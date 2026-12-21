extends Node
## Positive codes are clean casts, negative codes are mishaps. The caster
## owns the cooldown, even when the spell lands on someone else.
signal changed(code: int)
const Art := preload("res://magic/spell_art.gd")
const DURATION := [0.,4.5,4.,7.]
const DELAY := [0.,6.,6.,9.]
const NAMES := ["","Левитация","Разгон","Прыгучий гриб"]
const MISHAPS := ["","Воздушная икота!","Ботинки сбежали!","Гриб перерос!"]
const COLORS := [Color.WHITE,Color("71f9ef"),Color("ffbf59"),Color("e4a1ff")]
const WIDTH := 5
var code := 0
var left := 0.
var cooldown := [0.,0.,0.,0.]
var bag: Array[bool] = [false]
var art := Art.new()

func setup(mage: Node3D) -> void:
	art.setup(mage)
	reset()

func reset() -> void:
	bag = [false]
	cooldown.fill(0.)
	apply(0,0.)

func _physics_process(dt: float) -> void:
	for i in range(1,4):
		cooldown[i] = maxf(0.,cooldown[i]-dt)
	if code:
		left = maxf(0.,left-dt)
		if left<=0.: apply(0,0.)

func cast(target, number: int) -> void:
	if number==0:
		target.apply(0,0.)
		return
	if bag.is_empty():
		bag = [true,false,false]
		bag.shuffle()
	cooldown[number] = DELAY[number]
	target.apply(-number if bag.pop_back() else number,DURATION[number])

func apply(value: int, time: float) -> void:
	left = time
	if code==value: return
	code = value
	art.show_spell(code)
	changed.emit(code)

func _process(dt: float) -> void:
	if code: art.animate(DURATION[absi(code)]-left,code,dt)

func append_to(d: PackedFloat32Array) -> void:
	d.append_array(PackedFloat32Array([code,left,cooldown[1],cooldown[2],cooldown[3]]))

func sync(d: PackedFloat32Array, offset: int) -> void:
	var value := clampi(int(d[offset]),-3,3)
	var seconds := clampf(d[offset+1],0.,DURATION[absi(value)])
	for i in range(1,4):
		cooldown[i] = clampf(d[offset+i+1],0.,DELAY[i])
	apply(value if seconds>0. else 0,seconds)
