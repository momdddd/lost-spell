extends Node3D
## Physical world inventory. Ownership and transfer checks are separate from
## input, HUD and held meshes. One free -> held -> in-pot transition per item.
const Woods := preload("res://world/woods.gd")
const Item := preload("res://items/ingredient.gd")
const Batch := preload("res://world/facets.gd")
const POT := Woods.FIRE+Vector3.UP*.85
## The mushroom teaches pickup in camp. Each trail hides one of the others.
const Recipes := preload("res://items/recipes.gd")
const Wilds := Woods.Wilds
## The mushroom, up to three parts from the forest and two wrong ones.
const SLOTS := 6
const MUSHROOM := Vector2(-1.01,4.15)
## Hiding places on the left and the right trail. Each was checked for room
## around it and a path from camp; tests/variety.gd repeats the check.
var PLACES: Array:
	get: return Woods.here.places
const REACH := 2.55
signal heard(what: String, pitch: float)
signal message(text: String,seconds: float)
signal held_changed(person: Node3D,mesh: Mesh)
var items: Array[Item] = []
var done := 0
## Which one of recipes.gd is asked for tonight.
var recipe := 0
var need: int:
	get: return Recipes.LIST[recipe].parts.size()+1
var replica := false
var brew: MeshInstance3D
var froth: Array[MeshInstance3D] = []
var shine := OmniLight3D.new()
var elapsed := 0.
var burst := 0.
var completed: bool:
	get: return done>=need

func _ready() -> void:
	for i in SLOTS:
		var obj := Item.new()
		add_child(obj)
		obj.create(i,resting(MUSHROOM if i==0 else PLACES[(i-1)%2][0]))
		items.append(obj)
	var g := Batch.new()
	g.glow = 1.5
	g.beam(Vector3.ZERO,Vector3.UP*.012,.286,.287,Color("6bf1d7"),24)
	brew = g.bake(self,"Brew",false)
	brew.position = POT
	g = Batch.new()
	g.glow = 2.2
	g.gem(Vector3.ZERO,Vector3(.025,.041,.025),Color("a0ffef"),6)
	var b := g.bake(self,"Bubble",false)
	froth.append(b)
	for i in 23:
		var copy := b.duplicate() as MeshInstance3D
		add_child(copy)
		froth.append(copy)
	shine.light_color = Color("50ffdb")
	shine.position = POT+Vector3.UP*.33
	shine.omni_range = 3.
	add_child(shine)
	reset()

static func resting(p: Vector2) -> Vector3:
	return Woods.from_point(p)+Vector3.UP*.226

## Crystal and flower always lie on different trails, which one is where varies.
func scatter(rng: RandomNumberGenerator) -> void:
	var side := rng.randi()%2
	for i in [1,2]:
		var places: Array = PLACES[(side+i)%2]
		items[i].home = resting(places[rng.randi()%places.size()])
		items[i].respawn()

## Lays out the night of a recipe. Its parts lie at the places the book names,
## two that are not in it lie at others. The moon brew stays as scattered.
func lay(n: int, rng: RandomNumberGenerator) -> void:
	assign(n)
	if n==0: return
	var parts: Array = Recipes.LIST[n].parts
	var others := range(1,Item.NAMES.size()).filter(func(s): return not s in parts)
	for i in 2:
		var pick: int = others[rng.randi()%others.size()]
		others.erase(pick)
		items[4+i].become(pick)
	for i in range(1,SLOTS):
		items[i].home = resting(_ring(Recipes.site(items[i].sort),rng))
		items[i].respawn()

## The slots a recipe uses, the rest is empty.
func assign(n: int) -> void:
	recipe = clampi(n,0,Recipes.LIST.size()-1)
	var parts := Recipes.parts(recipe)
	for i in range(1,SLOTS):
		if i<parts.size(): items[i].become(parts[i])
		if recipe==0 and i>=parts.size(): items[i].vanish()

## Free ground around the landmark of a place.
func _ring(kind: int, rng: RandomNumberGenerator) -> Vector2:
	var s := Wilds.site_of(Woods.here,kind)
	var from := rng.randf()*TAU
	var routes = get_parent().hunt.routes
	for k in 12:
		var p: Vector2 = s.at+Vector2.from_angle(from+k*TAU/12.)*Wilds.RING
		var cell := Vector2i((p/routes.STEP).round())
		if routes.AREA.has_point(cell) and not routes.grid.is_point_solid(cell): return p
	return s.at+(s.gate-s.at).normalized()*Wilds.RING

## Does tonight's recipe ask for it? Everything else the cauldron spits out.
func wanted(item: Item) -> bool:
	return item.kind<need

## The gift of a finished brew works until dawn.
func gift(brew_kind: int) -> bool:
	return completed and recipe==brew_kind

func reset() -> void:
	for item in items:
		if item.holder: held_changed.emit(item.holder,null)
		item.respawn()
	done = 0
	assign(0)
	elapsed = 0
	burst = 0.
	brew.hide()
	shine.hide()
	for b in froth: b.hide()

func owned(by: Node3D) -> Item:
	for item in items:
		if item.holder==by and item.state==Item.State.HELD: return item
	return null

func next_item(by: Node3D, reachable := false) -> Item:
	var best: Item
	var distance := INF
	for item in items:
		if item.state!=Item.State.FREE and (reachable or not item.stolen): continue
		if not reachable and not wanted(item): continue
		var d := item.global_position.distance_to(by.global_position)
		if d>=distance: continue
		if reachable and (d>REACH or not clear(by,item.global_position)): continue
		distance = d
		best = item
	return best

func clear(by: Node3D, point: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(by.global_position+Vector3.UP*.8,point,1)
	ray.exclude = [by.get_rid()] if by is CollisionObject3D else []
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

## Only the own hand is heard, and the same on every computer.
static func pluck_pitch(kind: int) -> float:
	return .93+(kind%4)*.09

func take(by: Node3D, item: Item) -> bool:
	if not item or owned(by) or not items.has(item): return false
	if by.global_position.distance_to(item.global_position)>REACH or not clear(by,item.global_position): return false
	if not item.claim(by): return false
	held_changed.emit(by,item.art.mesh)
	if by is CharacterBody3D: heard.emit("pluck",pluck_pitch(item.sort))
	return true

func hand_over(by: Node3D, receiver: Node3D) -> bool:
	var item := owned(by)
	if not item or not receiver or owned(receiver): return false
	if by.global_position.distance_to(receiver.global_position)>2.2: return false
	var ray := PhysicsRayQueryParameters3D.create(by.global_position+Vector3.UP,receiver.global_position+Vector3.UP,1)
	var excluded: Array[RID] = []
	for person in [by,receiver]:
		if person is CollisionObject3D: excluded.append(person.get_rid())
	ray.exclude = excluded
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return false
	item.holder = receiver
	held_changed.emit(by,null)
	held_changed.emit(receiver,item.art.mesh)
	return true

func near_pot(by: Node3D) -> bool:
	return by.global_position.distance_to(Woods.FIRE)<2.72

func add_to_pot(by: Node3D) -> bool:
	var item := owned(by)
	if not item or not near_pot(by): return false
	if not wanted(item):
		_spit(by,item)
		return true
	item.holder = null
	item.state = Item.State.IN_POT
	held_changed.emit(by,null)
	done += 1
	burst = 1.
	shine.show()
	brew.show()
	heard.emit("brewed" if completed else "drop",1. if completed else .84+done*.14)
	if completed:
		# The long way was worth it: a lost life comes back.
		if recipe:
			for m in get_parent().pair.mages():
				if m.falls in [1,2]: m.falls -= 1
		message.emit(tr("Отвар готов!")+"   "+tr(Recipes.LIST[recipe].gift),4.)
	else:
		message.emit(tr("%s   ·   В котле %d из %d") % [tr(item.title),done,need],1.75)
	return true

const SPAT := "Котёл сплюнул! Этого в рецепте нет   ·   Z   Книга"
## The cauldron has taste. What it does not want flies back over the head.
func _spit(by: Node3D, item: Item) -> void:
	var back := by.global_position-Woods.FIRE
	back.y = 0.
	item.release_at(POT+Vector3.UP*.75,back.normalized()*3.1+Vector3.UP*5.6)
	held_changed.emit(by,null)
	belch()
	if by==get_parent().player: message.emit(SPAT,3.)

func belch() -> void:
	burst = 1.
	heard.emit("spit",1.)

func toss(by: Node3D, aim: Vector3, strong: bool) -> bool:
	var item := owned(by)
	if not item: return false
	var dir := aim.normalized()
	var origin := by.global_position+Vector3.UP*.85
	# Sweep the launch volume to avoid spawning behind a thin wall.
	var params := PhysicsShapeQueryParameters3D.new()
	var probe := SphereShape3D.new()
	probe.radius = .205
	params.shape = probe
	params.transform.origin = origin
	params.motion = dir*.68
	params.collision_mask = 1 | Item.ITEM_LAYER
	if by is CollisionObject3D: params.exclude = [by.get_rid()]
	var space := get_world_3d().direct_space_state
	var fraction := space.cast_motion(params)[0]
	var at := origin+params.motion*maxf(0.,fraction-.045)
	params.transform.origin = at
	params.motion = Vector3.ZERO
	if not space.intersect_shape(params,1).is_empty():
		message.emit("Отойди от препятствия",1.4)
		return false
	var v := dir*(7.2 if strong else 1.05)+Vector3.UP*(2.25 if strong else .08)
	item.loud = strong
	item.release_at(at,v)
	held_changed.emit(by,null)
	return true

func recall() -> void:
	var count := 0
	for item in items:
		if item.state==Item.State.FREE and item.tossed:
			item.respawn()
			count += 1
	if count>0: message.emit("Брошенные ингредиенты снова на своих местах",2.)


func _physics_process(dt: float) -> void:
	if replica: return
	for obj in items:
		if obj.state!=Item.State.FREE or not obj.tossed: continue
		obj.age += dt
		if obj.position.y< -3 or not Woods.BOUNDS.has_point(Vector2(obj.position.x,obj.position.z)) or obj.age>45.:
			obj.respawn()
			message.emit(tr(obj.title)+tr(" вернулся на поляну"),1.8)

func _process(dt: float) -> void:
	if done==0 and burst<=0.: return
	elapsed += dt
	burst = maxf(0.,burst-dt*.74)
	shine.light_energy = .42*done+1.25*burst
	for i in froth.size():
		var b := froth[i]
		b.visible = i<done*4 or burst>.02
		var t := fmod(i*.43+elapsed*(.65+.19*cos(i)),1.)
		var r := .24+.16*t*burst
		b.position = POT+Vector3(r*sin(7.4*i+t),t*(.41+.32*float(done)+burst),r*cos(7.4*i+t))
		b.scale = Vector3.ONE*(1.-t)*(.64+burst)
