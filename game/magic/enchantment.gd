extends Node
## Positive codes are clean casts, negative codes are mishaps. The caster
## owns the cooldown, even when the spell lands on someone else.
signal changed(code: int)
const Art := preload("res://magic/spell_art.gd")
## Effects 1-3 enchant a mage. Freeze (4) targets the listener; its mishap
## freezes the caster in place instead. Repel (5) throws the listener or the
## partner; its mishap always throws the caster backwards. Invisible (6)
## stops the listener from catching a mage, steps stay audible. Its mishap
## hides only the robe. Revive (7) works on a ghost partner and shields them
## from a catch for a moment; its mishap puts the ghost into a mushroom.
const FREEZE := 4
const REPEL := 5
const INVISIBLE := 6
const REVIVE := 7
const LEARNED := 7
const SLOTS := 8
const ICE := 5.
const DURATION := [0.,4.5,4.,7.,3.,1.1,6.,5.]
const DELAY := [0.,6.,6.,9.,12.,8.,14.,12.]
const NAMES := ["","Левитация","Разгон","Прыгучий гриб","Заморозка","ХА ДЕН ДЪК!","Невидимость","Вернулся к жизни!"]
const MISHAPS := ["","Воздушная икота!","Ботинки сбежали!","Гриб перерос!","Примёрз к тропе!","Отдача! Полетел сам","Пропала только мантия!","Призрак вселился в гриб!"]
const COLORS := [Color.WHITE,Color("71f9ef"),Color("ffbf59"),Color("e4a1ff"),Color("bfe8ff"),Color("ff8f7a"),Color("b7c4ff"),Color("ffe27a")]
const WIDTH := 2+LEARNED
var code := 0
var left := 0.
var cooldown := [0.,0.,0.,0.,0.,0.,0.,0.]
var bag: Array[bool] = [false]
## Set for a night of wild magic.
var wild := false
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

## Returns true for a clean cast. A clean freeze, or a repel without a
## partner target, changes no mage: the caller hands it to the listener.
func cast(target, number: int) -> bool:
	if number==0:
		target.apply(0,0.)
		return true
	if bag.is_empty():
		bag = [true,wild,false]
		bag.shuffle()
	cooldown[number] = DELAY[number]*(.5 if wild else 1.)
	var mishap: bool = bag.pop_back()
	if not mishap and (number==FREEZE or (number==REPEL and target==self)): return true
	if mishap and number==REPEL: target = self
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
	elif art.ghost: art.idle(dt)

func append_to(d: PackedFloat32Array) -> void:
	d.append_array(PackedFloat32Array([code,left]))
	for i in range(1,LEARNED+1): d.append(cooldown[i])

func sync(d: PackedFloat32Array, offset: int) -> void:
	var value := clampi(int(d[offset]),-LEARNED,LEARNED)
	var seconds := clampf(d[offset+1],0.,DURATION[absi(value)])
	for i in range(1,LEARNED+1):
		cooldown[i] = clampf(d[offset+i+1],0.,DELAY[i])
	apply(value if seconds>0. else 0,seconds)
