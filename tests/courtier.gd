extends SceneTree
## Bowscrape: comes unseen, asks, takes only the right and a fresh gesture,
## claps when ignored, can be left, fooled, frozen and never touches a mage.
const Woods := preload("res://world/woods.gd")
const Magic := preload("res://magic/enchantment.gd")
var g
var p
var h
var c
var s
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func ticks(n: int, axis := Vector2.ZERO, sprint := false):
	for i in n:
		p.walk(axis,sprint,1./60.)
		await physics_frame
func until(test: Callable, label: String, n := 900):
	for i in n:
		if test.call():
			check(true,label)
			return
		await ticks(1)
	check(false,label)
## The mage stands at z -9, he waits for an answer two steps away.
func meet(question := 2, gap := 2.6):
	g.begin()
	h.spot = Vector2(0,-40)
	h.mode = h.Mode.WAIT
	g.hugger.finish()
	p.reset_at(Woods.pos(-1.3,-9.)+Vector3.UP*.05)
	p.rotation.y = 0.
	await ticks(12)
	c.visits = 0
	c.spot = Vector2(-1.3,-9.-gap)
	c.target = 0
	c.blind = 0.
	c.asked = 1
	c._enter(c.Mode.ASK)
	c.ask = question
	c.left = c.PATIENCE[g.level]
	s.wait = 0.
	await ticks(2)
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	h = g.hunt
	c = g.courtier
	s = g.gestures
	p.set_physics_process(false)
	h.set_physics_process(false)
	g.journal.bows = 1
	await ticks(3)
	check(not c.out and not c.visible,"a forest opened directly is without him")
	g.polite = 1
	g.begin()
	check(c.out and c.visits==c.VISITS[g.level] and c.rest>=80. and c.mode==c.Mode.AWAY,"he takes his time")
	# He steps out where nobody looks, on every map.
	for map in 3:
		g.chosen_map = map
		g.begin()
		var came := 0
		for z in [-10.,-14.,-18.,-22.]:
			h.spot = Vector2(0,-60)
			h.mode = h.Mode.WAIT
			var near: Vector2 = h.routes.nearest(Vector2(0.,z))*h.routes.STEP
			p.reset_at(Woods.from_point(near)+Vector3.UP*.05)
			c._vanish()
			c.visits = 1
			for i in 8:
				p.rotation.y = i*TAU/8.
				c.rest = 0.
				if c.mode==c.Mode.AWAY: c._plan_visit(.1)
			if c.mode==c.Mode.COME:
				came += 1
				if c.spot.distance_to(near)<11. or c.spot.y>c.EDGE: check(false,"he appears too close")
		check(came>=2,"room to step out on map %d, %d of 4" % [map,came])
	g.chosen_map = 0
	# He walks up and asks. The first question ever is the finger on the lips.
	g.journal.bows = 0
	await meet()
	c.spot = Vector2(h.routes.nearest(Vector2(0,-20)))*h.routes.STEP
	c.asked = 0
	c.ask = 0
	c._enter(c.Mode.COME)
	await until(func(): return c.mode==c.Mode.ASK,"he comes up and stops")
	check(c.ask==2 and c.left>c.PATIENCE[g.level]*1.4 and c.spot.distance_to(c.flat(p.position))>2.,"the first question is easy")
	g.journal.bows = 1
	# Answers.
	await meet(1)
	await ticks(1)
	check(g.hud.trick.text.contains("Сюда!") and g.hud.status.text=="Расшаркун ждёт" and c.wish(p)==1,"the question stands on the screen")
	s.show_off(1)
	await ticks(3)
	check(c.mode==c.Mode.BOW,"the right gesture and he bows")
	await ticks(125)
	check(c.mode==c.Mode.GO and c.favoured(p),"thanks")
	h.set_physics_process(true)
	h.spot = Vector2(p.position.x,p.position.z-9.)
	h.mode = h.Mode.WAIT
	await ticks(60,Vector2.UP,true)
	check(h.mode!=h.Mode.FOLLOW and h.mode!=h.Mode.SEARCH or h.sniffed!=null,"a run right past the listener stays unheard")
	h.set_physics_process(false)
	await ticks(250)
	check(not c.favoured(p),"for five seconds")
	await meet(2)
	var had: float = c.left
	s.show_off(3)
	await ticks(3)
	check(c.mode==c.Mode.ASK and c.left<had-1.9 and c.left>had-2.5,"a wrong one costs two seconds")
	await ticks(1)
	s.cancel()
	s.wait = 0.
	p.avatar.gesture_mix = 0.
	await meet(5)
	s.show_off(5)
	await ticks(3)
	check(c.mode==c.Mode.HUFF,"nobody taunts him")
	# A gesture begun before the question is no answer.
	await meet(0)
	s.show_off(2)
	await ticks(3)
	c.ask = 2
	c.left = 5.
	await ticks(20)
	check(c.mode==c.Mode.ASK,"an old gesture does not count")
	# Ignored: three claps call the listener to him, not to the mage.
	await meet(2)
	c.left = .05
	h.spot = c.spot+Vector2(0,-15.)
	h.focus = 0.
	await ticks(50)
	check(c.mode==c.Mode.HUFF and h.mode==h.Mode.FOLLOW and h.target.distance_to(c.spot)<2.,"the claps lead the listener to him")
	check(p.bound==0.,"and he touches nobody")
	await until(func(): return c.mode==c.Mode.GO,"then he leaves",200)
	# Ways out.
	await meet(2)
	c.left = 2.
	p.reset_at(Woods.pos(-1.3,-9.)+Vector3.UP*.05)
	c.spot = Vector2(-1.3,-18.)
	c._enter(c.Mode.COME)
	c.left = .05
	await ticks(8)
	check(c.mode==c.Mode.GO and c.ask==0,"far enough away he lets it go")
	await meet(2)
	p.set_lamp(false)
	c.spot = Vector2(-1.3,-12.)
	await ticks(110)
	check(c.mode==c.Mode.GO and c.ask==c.Why.DARK,"nobody greets in the dark")
	p.set_lamp(true)
	await meet(2)
	c.startle(Woods.from_point(c.spot+Vector2(1,0)))
	check(c.mode==c.Mode.GO,"a stone is interesting")
	await meet(2)
	h.spot = c.spot+Vector2(0,-8)
	await ticks(2)
	check(c.mode==c.Mode.GO and c.ask==c.Why.LISTENER,"he is silent near the listener as well")
	await meet(2)
	p.bound = 2.
	await ticks(1)
	check(c.mode==c.Mode.GO,"a caught mage has other worries")
	p.bound = 0.
	# Spells.
	var aim: Vector3 = (Woods.from_point(Vector2(-1.3,-11.6))+Vector3.UP*1.4-p.position-Vector3.UP*1.2).normalized()
	await meet(2)
	check(g._foe(p,Magic.FREEZE,aim)==2 and g.spell_error(p,p,Magic.FREEZE,aim).is_empty(),"ice can be aimed at him")
	p.magic.bag.assign([false])
	g.perform_cast(p,p,Magic.FREEZE,aim)
	await ticks(3)
	check(c.iced>7. and c.ice.visible and h.frozen==0.,"frozen")
	await meet(2)
	p.magic.cooldown.fill(0.)
	p.magic.bag.assign([false])
	var stood: Vector2 = c.spot
	g.perform_cast(p,p,Magic.REPEL,aim)
	check(c.mode==c.Mode.GO and c.spot.distance_to(stood)>2.,"pushed away")
	for code in [3,-3,-6]:
		await meet(2)
		p.magic.apply(code,5.)
		await ticks(2)
		check(c.mode==c.Mode.GO,"no manners for %d" % code)
		p.magic.apply(0,0.)
	await meet(2)
	p.magic.apply(Magic.INVISIBLE,6.)
	await ticks(100)
	check(c.mode==c.Mode.GO and c.ask==c.Why.DARK,"the unseen are lost")
	p.magic.apply(0,0.)
	# The camp is closed to him.
	await meet(2)
	c._enter(c.Mode.COME)
	c.ask = 0
	p.reset_at(Woods.SPAWN)
	await ticks(1)
	check(c.mode==c.Mode.GO,"he does not follow into the camp")
	await until(func(): return c.mode==c.Mode.AWAY,"and is gone in the end",2100)
	check(not c.visible and c.rest>60.,"for a while")
	# A night of dim crystals or thick fog does not blind him.
	for night in [1,5]:
		var dared := 0
		for z in [-10.,-14.,-18.,-22.]:
			g.fate = night
			g.polite = 1
			g.begin()
			h.spot = Vector2(0,-60)
			h.mode = h.Mode.WAIT
			g.hugger.finish()
			var near: Vector2 = h.routes.nearest(Vector2(0.,z))*h.routes.STEP
			for turn in 8:
				if c.mode!=c.Mode.AWAY: break
				p.reset_at(Woods.from_point(near)+Vector3.UP*.05)
				p.rotation.y = turn*TAU/8.
				c.visits = 1
				c.rest = 0.
				await ticks(3)
			for i in 900:
				if c.mode==c.Mode.ASK or c.mode==c.Mode.GO: break
				await ticks(1)
			dared += int(c.mode==c.Mode.ASK)
		check(dared>=3,"night %d: he asks, %d of 4" % [night,dared])
	g.fate = 0
	# Pushed or frozen in the middle of the bow: no gift and no promise of one.
	for icy in [false,true]:
		await meet(2)
		c._enter(c.Mode.BOW)
		await ticks(30)
		if icy:
			c.freeze()
			c.iced = .2
			await ticks(20)
		else: c.repel(p)
		await ticks(3)
		check(c.mode==c.Mode.GO and c.ask==c.Why.HURT and c.soft<=0. and c.gift[0]<=0.,"hurt, no gift")
	# Five metres away he walks closer and still reads the answer.
	await meet(2,5.3)
	await ticks(2)
	check(c.mode==c.Mode.COME and c.wish(p)==2,"he comes closer with the question")
	s.show_off(2)
	await ticks(3)
	check(c.mode==c.Mode.BOW,"and takes the answer on the way")
	# A loud question is dropped before the listener could hear the answer.
	await meet(6)
	# Late at night the listener hears further.
	g.elapsed = g.limit-100.
	await ticks(1)
	check(h.carries(10.)>9.5,"sharp ears before dawn")
	h.spot = c.spot+Vector2(0,-h.carries(10.)-.5)
	check(h.spot.distance_to(c.spot)>9.,"the listener is not yet beside him")
	await ticks(1)
	check(c.mode==c.Mode.GO and c.ask==c.Why.LISTENER,"no dance for the listener")
	await meet(6)
	h.spot = Vector2(p.position.x,p.position.z)+Vector2(0,h.carries(10.)+1.3)
	h.spot.x += 6.
	s.show_off(6)
	await ticks(2)
	h.spot = Vector2(p.position.x,p.position.z)+Vector2(4.,0)
	h.mode = h.Mode.ROAM
	h.memory = 0.
	await ticks(110)
	check(h.mode!=h.Mode.FOLLOW,"the right dance is never heard")
	# Only the one he asked is tested.
	var guest = g.pair.friends[0]
	await meet(2)
	guest.present = true
	guest.position = p.position+Vector3(1,0,0)
	var patience: float = c.left
	guest.gesture = 4
	await ticks(2)
	check(c.left>patience-.5,"a chatting friend costs nothing")
	var rude: int = g.deeds.huffs
	c._judged([[guest,5]],p)
	await ticks(2)
	check(c.mode==c.Mode.HUFF and c.target==1 and g.deeds.huffs==rude,"the friend who taunts him is the rude one")
	c._enter(c.Mode.ASK)
	c.target = 0
	guest.forget()
	# Ice stops the gloves.
	await meet(2)
	c._enter(c.Mode.HUFF)
	await ticks(2)
	c.freeze()
	await ticks(150)
	check(c.clapped==c.claps or c.clapped<=1,"no clapping inside the ice")
	# The body holds together in every pose.
	var b = c.body
	for mode in range(1,6):
		for ask in [0,1,2,3,4,6]:
			for k in 30:
				b.animate(.03,mode,ask,false,Vector3(0,0,3))
				for i in 2:
					for bone in b.legs[i]+b.arms[i]+b.neck+[b.hands[i],b.boots[i]]:
						if not bone.transform.is_finite() or absf(bone.transform.basis.determinant())<.05 or bone.transform.basis.y.length()>1.25:
							check(false,"bones in pose %d %d" % [mode,ask])
							k = 99
	var d := PackedFloat32Array()
	c.append_to(d)
	check(d.size()==c.WIDTH,"eight numbers travel")
	g.finish_round()
	check(c.mode==c.Mode.AWAY and not c.out,"the night is over for him too")
	if failed: quit(1)
	else:
		print("PASS COURTIER")
		g.exit_walk()
