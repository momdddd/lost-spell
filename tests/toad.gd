extends SceneTree
## The bag toad: called and left, keeps an ingredient, burps unless hushed,
## follows over land and water, waits for a caught mage and stays out of a room.
const Woods := preload("res://world/woods.gd")
var g
var p
var t
var k
var h
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func ticks(n: int, axis := Vector2.ZERO):
	for i in n:
		p.walk(axis,false,1./60.)
		await physics_frame
func put(at: Vector2):
	p.reset_at(Woods.from_point(at)+Vector3.UP*.05)
func beside(): put(t.spot+Vector2(0,1.3))
func fresh(item := 1):
	g._restart()
	h.mode = h.Mode.WAIT
	h.spot = Vector2(0,-40.)
	beside()
	await ticks(3)
	if item<0: return
	check(k.items[item].claim(p),"something in the hand")
	g.interact()
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	t = g.toad
	k = g.kettle
	h = g.hunt
	p.set_physics_process(false)
	h.set_physics_process(false)
	g.thief.set_physics_process(false)
	# At home.
	await fresh(-1)
	var ball := PhysicsShapeQueryParameters3D.new()
	ball.shape = SphereShape3D.new()
	ball.shape.radius = .32
	ball.transform.origin = t.position+Vector3.UP*.5
	ball.collision_mask = 1
	check(p.get_world_3d().direct_space_state.intersect_shape(ball).is_empty(),"nothing stands in her place")
	check(t.visible and t.spot.distance_to(t.HOME)<.8 and k.items[0].position.distance_to(t.position)>1.9 and Vector2(Woods.SPAWN.x,Woods.SPAWN.z).distance_to(t.spot)>t.REACH,"she sits in the camp, out of the way")
	check(g.hud.key_hint.text=="Позвать жабу" and g.hud.context.visible,"the key is told")
	await ticks(90)
	check(t.spot.distance_to(t.HOME)<.8,"and does not move by herself")
	g.interact()
	check(t.follows and g.toad.offer(p)=="Оставить жабу","called")
	put(Vector2(0,-9.))
	var most := 0.
	for i in 500:
		await ticks(1)
		most = maxf(most,t.position.y-Woods.ground(t.spot.x,t.spot.y))
		if t.hop==0. and t.spot.distance_to(Vector2(0,-9.))<t.NEAR: break
	check(t.spot.distance_to(Vector2(0,-9.))<t.NEAR+.1 and most>.2,"she hops after the mage, %.1f m high" % most)
	await ticks(30)
	var there: Vector2 = t.spot
	await ticks(60)
	check(t.spot==there,"and is content nearby")
	g.interact()
	check(not t.follows,"left")
	put(Vector2(0,-2.))
	await ticks(120)
	check(t.spot==there,"she stays")
	# In the camp she hops in the steps of the mage, around the fire and not through it.
	await fresh(-1)
	g.interact()
	var close := INF
	var walk := [Vector2(.8,1.5),Vector2(.4,-.8),Vector2(-1.9,-1.4),Vector2(-.2,-4.),Vector2(0,-9.),Vector2(0,-4.),Vector2(.4,-.8),Vector2(.8,3.)]
	var on := Vector2(p.position.x,p.position.z)
	for q in walk:
		while on.distance_to(q)>.05:
			on = on.move_toward(q,.05)
			put(on)
			await ticks(1)
			close = minf(close,t.spot.distance_to(Vector2(Woods.FIRE.x,Woods.FIRE.z)))
	await ticks(200)
	check(t.spot.distance_to(on)<t.NEAR+.1 and close>.9,"there and back through the camp, %.1f m from the fire" % close)
	# The belly.
	for item in 3:
		await fresh(item)
		check(t.load_()==k.items[item] and k.owned(p)==null and t.follows and not k.items[item].visible and not g.thief._tempting(k.items[item]),"swallowed %d" % item)
		await ticks(2)
		check(g.hud.key_hint.text=="Забрать у жабы","and offered back")
		g.interact()
		check(k.owned(p)==k.items[item] and t.load_()==null and p.carried!=null,"returned")
		g.interact()
		p.reset_at(Woods.FIRE+Vector3(0,.05,1.7))
		t.spot = Vector2(Woods.FIRE.x,Woods.FIRE.z+2.2)
		await ticks(3)
		check(t.offer(p)=="Забрать у жабы","at the kettle")
		g.interact()
		g.interact()
		check(k.done==1 and k.owned(p)==null,"and into the brew")
	await fresh(1)
	k.items[2].claim(p)
	check(t.offer(p)=="","one belly, one item")
	g.interact()
	check(k.owned(p)==null and t.load_()==k.items[1],"the second one goes on the ground")
	# The way to her belly when nothing else is left.
	k.items[2].state = k.items[2].State.IN_POT
	k.items[0].state = k.items[0].State.IN_POT
	check(k.next_item(p)==null and t.load_()!=null,"only she has the last one")
	# The burp.
	await fresh(1)
	put(Vector2(0,-12.))
	t.spot = Vector2(0,-13.)
	t.wait = .01
	h.spot = Vector2(0,-22.)
	h.mode = h.Mode.ROAM
	h.focus = 0.
	await ticks(3)
	check(t.swell>0. and h.mode==h.Mode.ROAM,"she swells first")
	await ticks(215)
	check(t.burps==1 and h.mode==h.Mode.FOLLOW and h.target.distance_to(t.spot)<1.5 and t.swell==0.,"then the listener hears it")
	t.wait = .01
	h.mode = h.Mode.ROAM
	await ticks(5)
	p.accepts_input = true
	g.gestures.reset()
	g.gestures.show_off(2)
	await ticks(5)
	check(t.swell==0. and t.wait>12. and t.burps==1,"hushed in time")
	g.gestures.reset()
	# Too far away it does not help.
	put(Vector2(0,-7.))
	t.wait = .01
	await ticks(3)
	g.gestures.show_off(2)
	await ticks(215)
	check(t.burps==2,"a finger far away is none")
	g.gestures.reset()
	# Out and in again is no cure.
	await fresh(1)
	put(Vector2(0,-12.))
	t.spot = Vector2(0,-13.2)
	t.wait = .01
	for i in 130:
		await ticks(5)
		g.interact()
		if t.burps: break
	check(t.burps==1,"no trick with the key")
	# A short way home is enough for a burp.
	await fresh(1)
	put(Vector2(0,-12.))
	t.spot = Vector2(0,-13.2)
	t.hop = 0.
	await ticks(520)
	check(t.burps==1,"the first one comes soon")
	# The camp is quiet, an empty belly too.
	await fresh(1)
	t.wait = .01
	await ticks(200)
	check(t.burps==0,"no burps in the camp")
	# Caught: she waits there with the item.
	put(Vector2(0,-12.))
	t.spot = Vector2(0,-14.5)
	t.hop = 0.
	p.bound = 3.
	there = t.spot
	check(t.offer(p)=="","no favours for a dragged mage")
	put(Vector2(0,-4.))
	p.bound = 3.
	await ticks(60)
	check(t.spot==there and t.load_()!=null,"she waits for a dragged mage")
	p.bound = 0.
	# The listener is near: she lies flat.
	h.spot = t.spot+Vector2(0,-3.)
	h.show()
	await ticks(60)
	check(t.spot==there and t.body.scale.y<.8,"flat while he is close")
	h.spot = Vector2(0,-40.)
	# Every map has a way and a home.
	for map in 3:
		g.chosen_map = map
		await fresh(-1)
		check(t.spot.distance_to(t.HOME)<1. and t.visible,"a home on map %d" % map)
		ball.transform.origin = t.position+Vector3.UP*.5
		check(p.get_world_3d().direct_space_state.intersect_shape(ball).is_empty(),"and a free one")
		g.interact()
		for q in [Woods.TRACK[3],Woods.TRACK[6]]:
			put(q)
			for i in 900:
				await ticks(1)
				if t.hop==0. and t.spot.distance_to(Vector2(p.position.x,p.position.z))<t.NEAR+.05: break
			check(t.spot.distance_to(Vector2(p.position.x,p.position.z))<t.NEAR+.1,"she finds the mage, map %d" % map)
	# Deep water: the eyes stay above it.
	g.chosen_map = 1
	await fresh(-1)
	t.spot = Vector2(-7.5,-21.)
	t.hop = 0.
	await ticks(3)
	check(Woods.wet(t.spot) and t.position.y+.46>Woods.Maps.WATER+.2,"she swims")
	g.chosen_map = 0
	# A new night, an open room.
	await fresh(1)
	g._restart()
	check(t.load_()==null and not t.follows and k.items[1].state==k.items[1].State.FREE,"a new night, an empty belly")
	await fresh(1)
	check(g.pair.start(true,"127.0.0.1")=="","a room")
	await ticks(3)
	check(not t.visible and t.load_()==null and t.offer(p)=="","friends do without her")
	g.pair.stop()
	await ticks(3)
	check(t.visible,"alone again, there she is")
	# The night is over.
	await fresh(1)
	g.finish_round()
	check(t.offer(p)=="","no errands after the night")
	if not failed: print("PASS TOAD")
	g.exit_walk(1 if failed else 0)
