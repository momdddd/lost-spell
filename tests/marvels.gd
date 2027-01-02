extends SceneTree
## What the eight named places do, alone: every gift with its price, what the
## monster does about it, and that a resting place stays quiet.
const Woods := preload("res://world/woods.gd")
const Wilds := preload("res://world/wilds.gd")
const Site := Wilds.Site
var g
var p
var m
var h
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func ticks(n: int): for i in n: await physics_frame
func secs(s: float): await ticks(int(s*60))
func flat() -> Vector2: return Vector2(p.position.x,p.position.z)
func visit(kind: int):
	g.begin()
	h.set_physics_process(false)
	h.visible = true
	h.spot = Vector2(0,-30)
	h.mode = h.Mode.ROAM
	g.thief.set_physics_process(false)
	var s: Dictionary = Wilds.site_of(Woods.here,kind)
	# Nothing to pick up here: a part at the feet comes first.
	for it in g.kettle.items: if it.kind: it.position = Vector3(0,.3,-6)
	p.reset_at(Woods.from_point(s.at+(s.gate-s.at).normalized()*2.6)+Vector3.UP*.05)
	p.look_at(Woods.from_point(s.at)*Vector3(1,0,1)+Vector3.UP*p.position.y)
	await ticks(4)
func press(code: Key):
	for down in [true,false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	await physics_frame
func run():
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	g = current_scene
	g.title.play.emit()
	for key in ["crowd","clingy","eventful","errands","polite","fate","brood","greasy","cook"]: g.set(key,0)
	p = g.player
	m = g.marvels
	h = g.hunt
	g.night = 5
	g.fitting.apply()
	for map in 3:
		g.chosen_map = map
		for kind in 8:
			await visit(kind)
			g._process(.02)
			if m.ready_for(p)!=kind or g.hud.key_hint.text!=m.ACTS[kind] or not g.hud.context.visible: check(false,"map %d place %d answers" % [map,kind])
	check(true,"every place can be reached and says what it does")
	g.chosen_map = 0
	# The spring.
	await visit(Site.SPRING)
	p.magic.mana = 3.
	await press(KEY_E)
	check(p.magic.mana>=99. and m.rest[Site.SPRING]>44.,"a sip fills the mana")
	await press(KEY_E)
	check(m.serial[Site.SPRING]==1,"the place rests")
	h.spot = flat()+Vector2(5,0)
	h.mode = h.Mode.ROAM
	h.focus = 0.
	var top := 0.
	for i in 240:
		await physics_frame
		top = maxf(top,p.velocity.y)
	check(top>2. and h.mode==h.Mode.FOLLOW,"a hiccup makes the mage hop and is heard")
	check(m.cured,"and a chase cures it")
	# The coals.
	await visit(Site.EMBERS)
	p.quiet = true
	await press(KEY_E)
	check(p.heels>11.,"the heels burn")
	await secs(12.2)
	check(p.heels==0.,"twelve seconds")
	# The tomb.
	await visit(Site.GRAVES)
	await press(KEY_E)
	await secs(3.)
	var s: Dictionary = Wilds.site_of(Woods.here,Site.GRAVES)
	var way: Vector2 = (h.spot-s.at).normalized()
	var point: Vector3 = -m.hand.global_basis.z
	check(m.hand.visible and Vector2(point.x,point.z).normalized().dot(way)>.97,"a hand points at the monster")
	h.spot = s.at+Vector2(-9,7)
	await secs(2.)
	point = -m.hand.global_basis.z
	check(Vector2(point.x,point.z).normalized().dot(Vector2(-9,7).normalized())>.97,"and follows it")
	await secs(8.)
	check(not m.hand.visible,"then sleeps again")
	# The web.
	await visit(Site.WEBS)
	var from: Vector3 = p.position
	p.rotation.y += PI
	await press(KEY_E)
	top = 0.
	for i in 110:
		await physics_frame
		top = maxf(top,p.position.y-from.y)
	check(top>1.5 and p.position.distance_to(from)>4.,"the web throws a mage, %.1f up and %.1f away" % [top,p.position.distance_to(from)])
	await visit(Site.WEBS)
	h.spot = m.spot_of(Site.WEBS)+Vector2(2.,0)
	await ticks(3)
	check(h.tumbled==0.,"a monster that walks is careful")
	h.mode = h.Mode.FOLLOW
	await ticks(2)
	check(h.tumbled>2.5 and m.rest[Site.WEBS]>39.,"one that runs is caught")
	# The ribs.
	await visit(Site.BONES)
	await press(KEY_E)
	await secs(3.5)
	check(h.mode==h.Mode.ROAM,"silence first")
	await secs(1.)
	check(h.mode==h.Mode.FOLLOW and h.target.distance_to(m.spot_of(Site.BONES))<1.,"then the monster comes to the concert")
	# The oak.
	await visit(Site.OAK)
	from = p.position
	h.spot = m.spot_of(Site.OAK)+(Wilds.site_of(Woods.here,Site.OAK).gate-m.spot_of(Site.OAK)).normalized()*4.5
	var gap: float = h.spot.distance_to(m.spot_of(Site.OAK))
	await press(KEY_E)
	await secs(1.5)
	check(h.tumbled==0. and p.position.distance_to(from)<.3,"the oak takes a breath")
	await secs(.3)
	check(h.tumbled>2. and h.spot.distance_to(m.spot_of(Site.OAK))>gap+.9,"and sneezes the monster away")
	await secs(1.)
	check(p.position.distance_to(from)>3.,"the mage as well")
	check(g.deeds.title(false,0,0)=="Аллергия на монстров","that is worth a title")
	# The shell.
	await visit(Site.NEST)
	await press(KEY_E)
	check(m.wearer==0 and m.ready_for(p)<0,"one shell for one mage")
	p.third = true
	await ticks(2)
	check(m.shell.visible and m.shell.get_parent()==p.avatar,"it is worn")
	p.third = false
	await ticks(2)
	check(not m.shell.visible and g.hud._egg.visible,"from inside only the edge is seen")
	p.reset_at(Woods.from_point(Vector2(0,-25))+Vector3.UP*.05)
	h.spot = Vector2(.6,-25)
	h.mode = h.Mode.FOLLOW
	await ticks(2)
	h._trap(p)
	check(p.bound==0. and p.falls==0 and m.wearer==-1 and h.tumbled>2.,"the teeth break the shell, not the mage")
	h.tumbled = 0.
	h.mode = h.Mode.FOLLOW
	h.spot = flat()+Vector2(.5,0)
	h._trap(p)
	check(p.bound>0.,"the next bite is real")
	# The circle.
	for n in 6:
		await visit(Site.CIRCLE)
		await press(KEY_E)
		await secs(1.3)
		if flat().distance_to(m.spot_of(Site.CIRCLE))>4.: check(false,"the stones are counting")
		await secs(.6)
		var to: int = m.detail[Site.CIRCLE]
		if to==Site.CIRCLE or flat().distance_to(m.spot_of(to))>3.9: check(false,"thrown to place %d" % to)
		var cell: Vector2i = h.routes.nearest(flat())
		if (Vector2(cell)*h.routes.STEP).distance_to(flat())>.9: check(false,"landed inside something, place %d" % to)
	check(true,"the circle throws to another place")
	# The own somersault, the toad at the heels and a frozen mage.
	await visit(Site.WEBS)
	p.third = true
	await press(KEY_E)
	await ticks(12)
	check(p.slip>0. and p.avatar.slip>0.,"the web turns the mage over")
	p.third = false
	await visit(Site.SPRING)
	g.toad.visible = true
	g.toad.position = p.position+Vector3(.8,0,0)
	check(not g.toad.offer(p).is_empty(),"the toad is at the heels")
	await press(KEY_E)
	check(m.serial[Site.SPRING]==1,"the toad does not stand in the way")
	await visit(Site.WEBS)
	p.magic.apply(-4,4.)
	check(m.ready_for(p)<0,"frozen boots do not jump")
	p.magic.apply(0,0.)
	# Far away it blows nobody over, and twice E drops nothing.
	await visit(Site.OAK)
	g.kettle.items[1].claim(p)
	await press(KEY_E)
	await press(KEY_E)
	check(m.serial[Site.OAK]==1 and g.kettle.owned(p)!=null,"a second E drops nothing")
	h.spot = m.spot_of(Site.OAK)+Vector2(0,14)
	await secs(2.6)
	check(g.deeds.sneezed==0,"no title without a fall")
	# The end of the night leaves nothing behind.
	await visit(Site.NEST)
	await press(KEY_E)
	m._event(Site.GRAVES,0,0)
	m._event(Site.BONES,0,0)
	m._event(Site.EMBERS,0,0)
	m.age[Site.GRAVES] = 3.
	m.age[Site.BONES] = 6.
	await ticks(5)
	check(m.hand.visible and p.heels>0.,"everything at once")
	g.finish_round()
	await ticks(5)
	check(not m.hand.visible and p.heels==0. and not g.hud._egg.visible and not m.notes.any(func(n): return n.visible) and m.wearer<0,"gone with the night")
	# A part in the hands does not stop the magic, a part at the feet does.
	await visit(Site.OAK)
	g.kettle.items[1].claim(p)
	await press(KEY_E)
	check(m.serial[Site.OAK]==1 and g.kettle.owned(p)!=null,"with full hands")
	await visit(Site.OAK)
	g.kettle.items[1].position = p.position+Vector3(0,.2,.5)
	await press(KEY_E)
	check(m.serial[Site.OAK]==0 and g.kettle.owned(p)!=null,"a part comes first")
	# The snapshot.
	await visit(Site.OAK)
	m.use(p)
	m.wearer = 3
	var d := PackedFloat32Array([7.])
	m.append_to(d)
	check(d.size()==1+m.WIDTH,"its size")
	m.reset()
	m.sync(d,1)
	check(m.serial[Site.OAK]==1 and m.wearer==3 and m.rest[Site.OAK]>44. and m.age[Site.OAK]<.1,"and its way back")
	m.reset()
	g.magical = 0
	await visit(Site.OAK)
	check(m.ready_for(p)==-1,"tests can switch it off")
	print("PASS MARVELS" if not failed else "FAILED MARVELS")
	g.exit_walk(1 if failed else 0)
