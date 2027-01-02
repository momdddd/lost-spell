extends SceneTree
## The wheel on B: what every gesture does, who hears it and what ends it.
const Woods := preload("res://world/woods.gd")
const Gestures := preload("res://world/gestures.gd")
var g
var p
var h
var s
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func advance(count: int, axis := Vector2.ZERO):
	for i in count:
		p.walk(axis,false,1./60.)
		await physics_frame
func place(x: float, z: float):
	h.reset()
	h.recharge = 0.
	s.reset()
	p.reset_at(Woods.pos(x,z)+Vector3.UP*.04)
	await advance(12)
	h.reset()
	s.reset()
func key(code: Key, down: bool):
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func heard(kind: int, far: float) -> bool:
	await place(-1.3,-7.)
	h.spot = Vector2(p.position.x,p.position.z)+Vector2(0,-far)
	s.show_off(kind)
	await advance(4)
	return h.mode==h.Mode.FOLLOW

func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	h = g.hunt
	s = g.gestures
	g.hud.hide_lesson()
	p.set_physics_process(false)
	await advance(15)
	# The wheel.
	check(g.wheel._way(1).is_equal_approx(Vector2.UP),"number one is on top")
	for i in 6:
		g.wheel.open()
		g.wheel.push(g.wheel._way(i+1)*200.)
		if g.wheel.chosen!=i+1: check(false,"leaning picks the wrong one: %d" % (i+1))
		g.wheel.close()
	g.wheel.open()
	var facing: float = p.rotation.y
	p.look(Vector2(300,0))
	check(p.rotation.y==facing and g.wheel.chosen==3-1 or g.wheel.chosen==3,"the eyes stand still meanwhile")
	g.wheel.pointer = Vector2.ZERO
	g.wheel.push(Vector2.ZERO)
	g.wheel.opened -= 1000
	g.wheel.finish()
	check(p.gesture==0 and not g.wheel.on,"the middle means nothing")
	key(KEY_B,true)
	check(g.wheel.on,"B opens it")
	key(KEY_B,false)
	check(p.gesture==Gestures.Kind.HUSH,"a quick tap repeats the last one")
	await place(-1.3,-7.)
	g.wheel.open()
	g.toggle_pause()
	await process_frame
	await process_frame
	check(not g.wheel.on,"the pause closes the wheel")
	g.toggle_pause()
	p.accepts_input = true
	# Noise.
	check(await heard(1,5.) and not await heard(1,9.),"a call is heard nearby")
	check(await heard(5,18.) and not await heard(5,21.),"a taunt is heard far away")
	check(not await heard(2,2.) and not await heard(3,2.) and not await heard(4,2.),"three are silent")
	await place(-1.3,-7.)
	h.spot = Vector2(p.position.x,p.position.z)+Vector2(0,-15.)
	s.show_off(5)
	await advance(4)
	check(h.recharge>4. and h.focus>0. and not h.pebble(p,Vector3.FORWARD),"a taunt takes the breath of a pebble")
	p.reset_at(Woods.SPAWN)
	s.reset()
	h.reset()
	await advance(12)
	s.show_off(5)
	await advance(4)
	check(h.mode!=h.Mode.FOLLOW,"nobody is taunted from camp")
	# One at a time, and walking ends the quiet ones.
	await place(-1.3,-7.)
	check(s.show_off(2) and not s.show_off(5),"one at a time")
	await advance(20)
	p.quiet = true
	await advance(12,Vector2.UP)
	p.quiet = false
	check(p.gesture==0 and not s.show_off(1),"steps end it, then there is a pause")
	await place(-1.3,-7.)
	s.show_off(1)
	await advance(14,Vector2.UP)
	check(p.gesture==1,"a wave goes on while walking")
	await advance(100)
	check(p.gesture==0 and p.avatar.gesture_mix==0.,"and ends by itself")
	# A spark lies where the mage looked, no farther than twelve metres.
	await place(-1.3,-7.)
	p.view.rotation.x = -.5
	s.show_off(3)
	await advance(3)
	var a = s.of(p)
	var far: float = Vector2(a.spark.position.x-p.position.x,a.spark.position.z-p.position.z).length()
	check(a.spark.visible and far>1. and far<4.5,"a spark on the ground, %.1f m" % far)
	check(Gestures.kind_of(p.gesture)==3 and p.gesture<=102,"the distance travels inside the number")
	# The finger on the lips: the listener gives up, once in twenty seconds.
	for second in 2:
		if second: h.reset()
		else: await place(-1.3,-9.)
		s.cancel()
		s.wait = 0.
		p.avatar.gesture_mix = 0.
		h.spot = Vector2(p.position.x,p.position.z)+Vector2(.5,-.7)
		h.mode = h.Mode.ROAM
		if not second: s.of(p).tired = 0.
		s.of(p).spared = 0.
		await advance(2)
		if h.sniffed!=p: check(false,"it sniffs at the mage")
		s.show_off(2)
		await advance(128)
		if second==0: check(p.bound==0. and p.falls==0 and h.mode==h.Mode.ROAM and s.spared(p),"it smells nobody and walks on")
		else: check(p.falls==1,"the second time in a row it is not fooled")
	p.falls = 0
	p.bound = 0.
	await place(-1.3,-9.)
	s.show_off(2)
	await advance(2)
	h.mode = h.Mode.FOLLOW
	h.spot = Vector2(p.position.x,p.position.z)+Vector2(0,-.5)
	h.target = h.spot
	h.way = PackedVector2Array([h.spot])
	h.memory = 5.
	await advance(3)
	check(p.bound>0. and p.gesture==0,"no finger stops a chase, and the claws end any gesture")
	check(not s.show_off(1),"nothing to show from the claws")
	g.begin()
	await advance(4)
	# The stump likes dancing.
	var b = g.hugger
	p.reset_at(Woods.pos(-1.3,-7.)+Vector3.UP*.04)
	await advance(12)
	b.home = 0
	b.iced = 0.
	b.mode = b.Mode.STALK
	b.spot = Vector2(p.position.x,p.position.z)+Vector2(0,3.)
	s.reset()
	s.show_off(6)
	await advance(3)
	check(b.wait>5. and b.mode==b.Mode.STAND,"the stump stops to watch the dance")
	b.home = -1
	# Ghosts.
	s.reset()
	h.reset()
	p.falls = 3
	check(not s.show_off(6) and s.show_off(1),"a ghost calls but does not dance")
	await advance(3)
	check(h.mode!=h.Mode.FOLLOW,"and nobody alive hears it")
	p.falls = 0
	s.reset()
	# No crooked necks, on any suit, with a full hand as well.
	var m = p.avatar
	for suit in 3:
		m.dress([suit,0,2,0])
		m.animate(.016,0.,false,0.,0.)
		var lips: Vector3 = m.pieces.Mouth.scale
		for k in range(1,7):
			m.loaded = k%2==0
			m.act(k,.8,1.,1.)
			m.animate(.016,0.,false,0.,0.)
			for piece in m.pieces.values(): if not piece.transform.is_finite(): check(false,"broken pose")
			m.act(0,0.,0.,0.)
			m.animate(.016,0.,false,0.,0.)
			if m.pieces.Mouth.scale!=lips or m.pieces.Face.rotation!=Vector3.ZERO or m.model.rotation.y!=0. or absf(m.pieces.Hood.rotation.x)>.001: check(false,"gesture %d leaves a trace" % k)
	if not failed: print("OK every pose is put back")
	p.accepts_input = true
	# Three catches alone end the night, so a new one is needed.
	g._restart()
	p.accepts_input = true
	# Words go away by themselves and with the night.
	await place(-1.3,-7.)
	s.show_off(1)
	await advance(3)
	check(p.magic.art.bubble.visible,"words over the head")
	await advance(200)
	check(not p.magic.art.bubble.visible,"and gone three seconds later")
	s.show_off(1)
	await advance(3)
	g.begin()
	check(not p.magic.art.bubble.visible,"a new night starts in silence")
	p.accepts_input = true
	# Spells: a new one ends a gesture, an old one running out does not.
	await place(-1.3,-7.)
	p.magic.apply(1,.05)
	s.show_off(1)
	await advance(8)
	p.magic.apply(0,0.)
	await advance(3)
	check(p.gesture==1,"a spell that ends leaves the gesture alone")
	p.magic.cooldown[4] = 9.
	await advance(2)
	check(p.gesture==0,"a new spell ends it")
	p.magic.cooldown[4] = 0.
	# The third catch.
	s.reset()
	s.show_off(6)
	await advance(2)
	p.falls = 3
	await advance(2)
	check(p.gesture==0,"the third catch ends it too")
	g._restart()
	p.accepts_input = true
	# A choice made meanwhile waits for its turn.
	await place(-1.3,-7.)
	s.show_off(1)
	s.choose(4)
	await advance(2)
	check(p.gesture==0 and s.next==4,"the next one waits")
	await advance(80)
	check(p.gesture==4,"and comes")
	# A nervous second tap does not take the finger off the lips.
	await place(-1.3,-7.)
	p.magic.cooldown[6] = 9.
	await advance(2)
	s.choose(2)
	await advance(20)
	s.choose(2)
	await advance(10)
	check(p.gesture==2 and s.left>2. and s.next==0,"the same choice again changes nothing")
	# Pointing somewhere else is a new wish, the same way is not.
	p.magic.cooldown.fill(0.)
	await place(-1.3,-7.)
	await advance(2)
	s.choose(3)
	await advance(10)
	s.choose(3)
	check(p.gesture%8==3 and s.next==0,"pointing twice at one thing")
	p.rotation.y += 1.2
	s.choose(3)
	check(p.gesture==0 and s.next==3,"pointing at another one")
	await advance(90)
	check(p.gesture%8==3,"comes in its turn")
	await place(-1.3,-7.)
	p.magic.cooldown[6] = 9.
	await advance(2)
	s.choose(2)
	await advance(10)
	# A late snapshot lifts a cooldown by a hair, a new spell by seconds.
	for i in 30:
		p.magic.cooldown[6] += .04
		await advance(1)
	check(p.gesture==2,"a trembling cooldown is no spell")
	p.magic.cooldown[2] = 6.
	await advance(2)
	check(p.gesture==0,"a spell is")
	p.magic.cooldown.fill(0.)
	# Nothing waits behind the claws.
	await place(-1.3,-7.)
	s.show_off(1)
	s.choose(4)
	p.bound = 2.
	await advance(3)
	check(s.next==0,"the claws end the queue")
	p.bound = 0.
	# After the night the listener is not told.
	g.state = g.Phase.SAFE
	g.hud.notice.text = ""
	await advance(120)
	check(not g.hud.notice.text.begins_with("Слухач "),"nobody listens after the end")
	g.state = 0
	p.accepts_input = true
	# Two mages side by side: one finger is enough, and no finger is no help.
	var f = g.pair.friends[0]
	for who in 3:
		await place(-1.3,-9.)
		f.present = true
		f.initialized = true
		f.position = p.position+Vector3(.6,0,0)
		f.falls = 0
		f.bound = 0.
		h.spot = Vector2(p.position.x+.3,p.position.z-.6)
		h.mode = h.Mode.ROAM
		h.way.clear()
		await advance(2)
		if who==0: s.show_off(2)
		elif who==1: f.gesture = 2
		for i in 400:
			if h.catches or h.mode==h.Mode.ROAM and i>10: break
			await advance(1)
		if who<2: check(h.catches==0 and h.mode==h.Mode.ROAM,"two mages, %s hushes" % ["the host","the friend"][who])
		else: check(h.catches==1,"two mages and no finger: somebody is caught")
		f.gesture = 0
		p.bound = 0.
		p.falls = 0
	# The friend leaves with the finger on the lips.
	await place(-1.3,3.)
	f.position = Woods.pos(-1.3,-12.)
	f.falls = 0
	f.bound = 0.
	f.gesture = 2
	h.spot = Vector2(f.position.x+.3,f.position.z-.6)
	h.mode = h.Mode.ROAM
	h.way.clear()
	await advance(20)
	check(h.sniffed==f,"the friend is sniffed")
	f.forget()
	await advance(420)
	check(h.sniffed==null and h.mode!=h.Mode.SEARCH,"and forgotten after leaving")
	g.begin()
	if failed: quit(1)
	else:
		print("PASS GESTURES")
		g.exit_walk()
