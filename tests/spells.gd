extends SceneTree
var g
var p
var m
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if not ok:
		failed = true
		push_error("FAIL "+label)
	else: print("OK ",label)
func step(count: int, axis := Vector2.ZERO):
	for i in count:
		p.walk(axis,false,1./60.)
		await physics_frame
func press(key: Key):
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.pressed = true
	g._input(e)
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	m = p.magic
	p.set_physics_process(false)
	await step(18)
	press(KEY_1)
	await step(54)
	check(m.code==1 and p.position.y>1.78 and p.position.y<2.14,"first cast lifts player")
	press(KEY_3)
	check(m.code==1 and m.cooldown[3]==0.,"active effect protected")
	press(KEY_X)
	await step(50)
	check(not m.code and p.is_on_floor(),"land after X")
	press(KEY_1)
	check(not m.code,"cooldown prevents repeated lift")
	m.bag.assign([false])
	press(KEY_2)
	await step(20,Vector2.UP)
	check(p.velocity.z< -p.SPEED*1.5,"speed boost")
	press(KEY_X)
	await step(12)
	check(absf(p.velocity.z)<.01,"braking")
	m.bag.assign([false])
	press(KEY_3)
	press(KEY_V)
	await step(8)
	check(m.art.mushroom.is_visible_in_tree() and p.avatar.pieces.ShoeR.visible and not p.avatar.pieces.Hood.visible,"cap with selected shoes")
	p.request_jump()
	await step(25)
	check(p.position.y>1.2,"spring jump")
	check(m.art.bubble.visible,"jump quip")
	p.avatar.dress([2,1,1,1])
	await process_frame
	await process_frame
	check(not p.avatar.pieces.Coat.visible,"outfit change under spell")
	press(KEY_X)
	check(p.avatar.pieces.Hood.visible and not m.art.mushroom.visible,"restore outfit")
	g.begin()
	await step(12)
	m.bag.assign([true])
	press(KEY_1)
	await step(58)
	var low := INF
	var high := -INF
	for i in 75:
		await step(1)
		low = minf(low,p.position.y)
		high = maxf(high,p.position.y)
	print("Hiccup range ",low," to ",high)
	check(m.code==-1 and high-low>.55 and high<2.55 and low>1.35,"hiccup")
	await step(204)
	check(m.code==0 and p.is_on_floor(),"timed landing")
	m.bag.assign([true])
	press(KEY_2)
	await step(20)
	check(m.code==-2 and p.velocity.z< -4.,"runaway shoes")
	press(KEY_X)
	await step(18)
	check(p.velocity.length()<1.,"cancel runaway")
	m.bag.assign([true])
	press(KEY_3)
	check(m.code==-3 and m.art.mushroom.scale.y>1.7,"overgrown mushroom")
	var t: float = m.left
	g.toggle_pause()
	for i in 10: await process_frame
	check(m.left==t,"solo pause freezes magic")
	g.toggle_pause()
	g.begin()
	check(not m.code and m.cooldown.max()==0. and not m.art.circles.visible,"clean restart")
	for cycle in 4:
		var failures := 0
		for i in (4 if cycle==0 else 3):
			m.cast(m,1)
			if m.code<0: failures += 1
			m.cast(m,0)
		check(failures==1,"one mishap per shuffled trio")
	var h = g.hunt
	var ahead: Vector3 = -p.view.global_basis.z
	ahead.y = 0.
	ahead = ahead.normalized()
	h.spot = Vector2(p.position.x+ahead.x*30.,p.position.z+ahead.z*30.)
	check(g.spell_error(p,g.pair.friend,4,ahead)=="Слухач слишком далеко","freeze range")
	h.spot = Vector2(p.position.x+ahead.x*6.,p.position.z+ahead.z*6.)
	var why: String = g.spell_error(p,g.pair.friend,4,ahead)
	check(why.is_empty(),"freeze allowed in sight "+why)
	check(not g.spell_error(p,g.pair.friend,4,-ahead).is_empty(),"freeze needs aim")
	check(not g.spell_error(p,g.pair.friend,12,ahead).is_empty(),"freeze has no partner form")
	check(not g.spell_error(p,g.pair.friend,8+7,ahead).is_empty(),"revival needs a partner formula locked")
	m.bag.assign([false])
	var at: Vector2 = h.spot
	press(KEY_4)
	check(h.frozen>4.9 and m.code==0 and m.cooldown[4]>11.,"clean freeze hits listener")
	check(not h.hear(p.position,60.,true),"frozen listener is deaf")
	await step(60)
	check(h.spot==at and h.ice.visible,"frozen listener stands in ice")
	check(g.spell_error(p,g.pair.friend,4,ahead)!="","freeze cooldown")
	await step(250)
	check(h.frozen==0. and not h.ice.visible and h.mode==h.Mode.SEARCH,"thaw into search")
	m.cooldown[4] = 0.
	m.bag.assign([true])
	var before: Vector3 = p.position
	press(KEY_4)
	check(m.code==-4 and h.frozen==0. and m.art.frost.visible,"freeze mishap on caster")
	await step(40,Vector2.UP)
	p.request_jump()
	await step(20,Vector2.UP)
	check(Vector2(p.position.x-before.x,p.position.z-before.z).length()<.05 and p.position.y<before.y+.1,"stuck to trail")
	await step(130)
	check(m.code==0 and not m.art.frost.visible,"ice melts")
	# Repel in open forest: the left trail, listener four metres ahead.
	g.begin()
	p.reset_at(preload("res://world/woods.gd").pos(0.,-7.)+Vector3.UP*.05)
	await step(6)
	h.spot = Vector2(0.,-15.9)
	check(g.spell_error(p,g.pair.friend,5,Vector3.FORWARD)=="Слухач слишком далеко","repel range")
	h.spot = Vector2(0.,-10.)
	why = g.spell_error(p,g.pair.friend,5,Vector3.FORWARD)
	check(why.is_empty(),"repel allowed "+why)
	m.bag.assign([false])
	press(KEY_5)
	print("Repelled to ",h.spot)
	check(h.spot.distance_to(Vector2(0.,-10.))>5. and m.code==0 and m.cooldown[5]>7. and h.mode==h.Mode.SEARCH and h.flash>0.,"repel throws listener")
	check(not h.routes.grid.is_point_solid(Vector2i((h.spot/.5).round())),"listener lands on free ground")
	var held: Vector2 = h.spot
	await step(60)
	check(h.spot==held and p.bound==0.,"listener is stunned")
	h.spot = Vector2(0.,-10.)
	m.cooldown[5] = 0.
	m.bag.assign([true])
	before = p.position
	press(KEY_5)
	check(m.code==-5 and h.spot==Vector2(0.,-10.),"repel mishap spares listener")
	var top := 0.
	for i in 62:
		await step(1,Vector2.UP)
		top = maxf(top,p.position.y-before.y)
	print("Recoil ",p.position.z-before.z," m, height ",top)
	check(p.position.z-before.z>3. and p.position.z-before.z<9. and top>.6 and top<1.6,"caster flies backwards")
	h.spot = Vector2(0.,-30.)
	await step(30)
	check(m.code==0 and p.is_on_floor(),"caster lands")
	p.position = Vector3(0.,p.position.y,-10.)
	h.spot = Vector2(0.,-10.)
	h.stunned = .5
	await step(12)
	check(p.bound==0.,"no catch while stunned")
	# Invisible: a listener standing on top of the mage grabs nothing.
	h.stunned = 0.
	m.reset()
	m.bag.assign([false])
	press(KEY_6)
	check(m.code==6 and not p.hand_art.visible and p.jewel.visible,"invisible hand, visible crystal")
	check(m.art.eyes.visible and not p.avatar.pieces.Coat.visible and not p.avatar.pieces.ShoeL.visible and p.avatar.pieces.Mouth.visible,"only eyes and mouth stay")
	h.spot = Vector2(p.position.x,p.position.z)
	h.mode = h.Mode.SEARCH
	h.memory = 9.
	await step(30)
	check(p.bound==0. and h.catches==0,"invisible mage is not caught")
	h.steps[0] = 1.35
	p.velocity = Vector3(5.,0,0)
	h.mode = h.Mode.SEARCH
	h._listen(0,.05)
	check(h.mode==h.Mode.FOLLOW,"steps of invisible mage are heard")
	p.velocity = Vector3.ZERO
	h.mode = h.Mode.SEARCH
	h.memory = 9.
	h.way.clear()
	m.left = .05
	await step(110)
	check(m.code==0 and p.hand_art.visible and p.bound>0.,"caught after it ends")
	h.reset()
	m.reset()
	m.bag.assign([true])
	press(KEY_6)
	check(m.code==-6 and m.art.pyjamas.visible and not p.avatar.pieces.Coat.visible and p.avatar.pieces.Face.visible and p.hand_art.visible,"mishap hides only the robe")
	h.spot = Vector2(p.position.x,p.position.z)
	h.mode = h.Mode.SEARCH
	h.memory = 9.
	await step(110)
	check(p.bound>0. and m.code==0 and p.avatar.pieces.Coat.visible and not m.art.pyjamas.visible,"mishap gives no cover, robe returns")
	h.reset()
	h.spot = Vector2(0.,-7.)
	h.repel(p)
	check(h.spot.y<=-6.,"listener never pushed into camp")
	g.begin()
	await step(6)
	var f = g.pair.friend
	g.pair.connected = true
	f.position = p.position+Vector3.FORWARD*10
	check(not g.spell_error(p,f,9,Vector3.FORWARD).is_empty(),"range check")
	f.position = p.position+Vector3.FORWARD*2
	check(not g.spell_error(p,f,10,Vector3.BACK).is_empty(),"aim check")
	g.woods.solid_box(p.position+Vector3(0,1,-1),Vector3(2,3,.24))
	await physics_frame
	await physics_frame
	check(not g.spell_error(p,f,10,Vector3.FORWARD).is_empty(),"wall blocks magic")
	g.pair.connected = false
	m.apply(-2,4.)
	await step(48)
	check(p.position.z>5.60,"wall stops runaway")
	if not failed: print("PASS SPELLS")
	g.exit_walk(1 if failed else 0)
