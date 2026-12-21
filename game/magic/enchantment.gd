extends Node
## Positive codes are clean casts, negative codes are mishaps. The caster
## owns the cooldown, even when the spell lands on someone else.
signal changed(code: int)
const Art := preload("res://magic/spell_art.gd")
## Effects 1-3 enchant a mage. Freeze (4) targets the listener; its mishap
## freezes the caster in place instead. Numbers 5-7 are reserved for the
## planned repel, invisibility and revival formulas.
const FREEZE := 4
const LEARNED := 4
const SLOTS := 8
const ICE := 5.
const DURATION := [0.,4.5,4.,7.,3.]
const DELAY := [0.,6.,6.,9.,12.]
const NAMES := ["","Левитация","Разгон","Прыгучий гриб","Заморозка"]
const MISHAPS := ["","Воздушная икота!","Ботинки сбежали!","Гриб перерос!","Примёрз к тропе!"]
const COLORS := [Color.WHITE,Color("71f9ef"),Color("ffbf59"),Color("e4a1ff"),Color("bfe8ff")]
const WIDTH := 6
var code := 0
var left := 0.
var cooldown := [0.,0.,0.,0.,0.]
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
	for i in range(1,LEARNED+1):
		cooldown[i] = maxf(0.,cooldown[i]-dt)
	if code:
		left = maxf(0.,left-dt)
		if left<=0.: apply(0,0.)

## Returns true for a clean cast. A clean freeze changes no mage, the
## caller hands it to the listener.
func cast(target, number: int) -> bool:
	if number==0:
		target.apply(0,0.)
		return true
	if bag.is_empty():
		bag = [true,false,false]
		bag.shuffle()
	cooldown[number] = DELAY[number]
	var mishap: bool = bag.pop_back()
	if number==FREEZE and not mishap: return true
	target.apply(-number if mishap else number,DURATION[number])
	return not mishap

func apply(value: int, time: float) -> void:
	left = time
	if code==value: return
	code = value
	art.show_spell(code)
	changed.emit(code)

func _process(dt: float) -> void:
	if code: art.animate(DURATION[absi(code)]-left,code,dt)

func append_to(d: PackedFloat32Array) -> void:
	d.append_array(PackedFloat32Array([code,left,cooldown[1],cooldown[2],cooldown[3],cooldown[4]]))

func sync(d: PackedFloat32Array, offset: int) -> void:
	var value := clampi(int(d[offset]),-LEARNED,3)
	var seconds := clampf(d[offset+1],0.,DURATION[absi(value)])
	for i in range(1,LEARNED+1):
		cooldown[i] = clampf(d[offset+i+1],0.,DELAY[i])
	apply(value if seconds>0. else 0,seconds)
