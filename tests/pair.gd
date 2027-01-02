extends SceneTree
## Run two separate Godot processes, giving one '-- host' and one '-- guest'.
const Woods := preload("res://world/woods.gd")
var game
var p
var k
var net
var host := false
var failed := false
var start := 0

func _initialize():
	call_deferred("run")

func check(ok: bool, label: String):
	if not ok:
		failed = true
		push_error("FAIL "+label)
	else: print("OK ",label)

func until(predicate: Callable, label: String, duration := 4300):
	var end := Time.get_ticks_msec()+duration
	while not predicate.call() and Time.get_ticks_msec()<end and not failed:
		await process_frame
	check(predicate.call(),label)

func delay(ms: int):
	var end := Time.get_ticks_msec()+ms
	while Time.get_ticks_msec()<end: await process_frame

func press(code: Key, shift := false):
	for down in [true,false]:
		var key := InputEventKey.new()
		key.shift_pressed = shift
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		Input.parse_input_event(key)
		Input.flush_buffered_events()

func cast_for_friend(number: int):
	if not OS.get_cmdline_user_args().has("voice"):
		press(KEY_1 if number==1 else KEY_3,true)
		return
	# Inject the helper status only, without any device access.
	var v = game.voice
	v._enter(v.Phase.LOADING)
	v._receive("R")
	v.key(true,true)
	v._receive("O")
	v.key(false,false)
	v._receive(str(number))
	check(v.ally and v.phase==v.Phase.READY,"voice target preserved on release")

func run():
	host=OS.get_cmdline_user_args().has("host")
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	current_scene.title.play.emit()
	game=current_scene
	game.thirst=0
	p=game.player
	k=game.kettle
	net=game.pair
	p.set_physics_process(false)
	# The host plays night 17, where the listener waits at the fork. The guest
	# notes where that night hides things, then starts from a different one.
	game.night = 17
	game.crowd = 0
	# One side alone prefers the mire, the other has to follow or come back.
	if OS.get_cmdline_user_args().has("mire"): game.chosen_map = 1
	if OS.get_cmdline_user_args().has("hamlet"): game.chosen_map = 2
	game.clingy = 1 if OS.get_cmdline_user_args().has("hug") else 0
	game.polite = 0
	game.eventful = 0
	game.errands = 0
	game.cook = 0
	game.fate = 2 if host else 1
	game.begin()
	var flower: Vector3 = k.items[2].home
	if not host:
		game.chosen_map = 0
		game.night = 2
		game.begin()
		check(not k.items[2].home.is_equal_approx(flower),"guest had another night")
	game.open_fitting()
	var f=game.fitting
	f.refresh([0,1,1,0] if host else [2,2,2,1])
	f.open_net()
	if host:
		check(f.local.get_selected_metadata()=="*","the whole home network is default")
		f.level = 2
		if OS.get_cmdline_user_args().has("day"): f.place = f.DAY
		f.create()
		# Network checks need a second ingredient near camp, not a long walk.
		k.items[1].home=Vector3(2.15,.226,.73)
		k.items[1].respawn()
		check(game.level==(1 if game.day else 2),"host level applied")
		check(net.hosting and not paused,"host listening")
		if net.hosting: press(KEY_E)
		print("READY")
	else:
		# Nobody types an address: the room shows up by itself.
		await until(func():return f.found[0].visible and f.found[0].text.begins_with("Этот компьютер   ·   1/6"),"the room is found")
		check(f.found[0].text.contains("Ночь" if OS.get_cmdline_user_args().has("day") else "Кошмар") and not f.nobody.visible,"with its level")
		f.enter_room(0)
	# The guest grows up to three wide forests before it looks for the room.
	await until(func():return net.connected and net.friend.visible,"two processes connected",30000)
	if failed:
		game.exit_walk(1)
		return
	if OS.get_cmdline_user_args().has("day"):
		await daily()
		if not failed: print("PASS DAY PAIR")
		game.exit_walk(1 if failed else 0)
		return
	check(net.friend.mage.look[0]==(2 if host else 0),"appearance")
	p.avatar.wear(10 if host else 3)
	p.avatar.wand = 3 if host else 2
	p.avatar.dress([p.avatar.look[0],5 if host else 3,p.avatar.look[2],p.avatar.look[3]])
	await until(func():return net.friend.mage.trinket==(3 if host else 10) and net.friend.mage.wand==(2 if host else 3) and net.friend.mage.look[1]==(3 if host else 5) and net.friend.mage.look[3]==(1 if host else 0),"trinkets travel with the dye")
	await until(func():return k.items[2].home.is_equal_approx(flower) and k.items[1].home.is_equal_approx(Vector3(2.15,.226,.73)),"both see the same night")
	await until(func():return game.omen==2 and p.magic.wild and net.friend.magic.wild and p.lit,"guest follows host omen")
	if host:
		# Leave the guest time to see the odd night.
		await delay(1200)
		game.omen = 0
	else: await until(func():return game.omen==0 and not p.magic.wild,"omen ends for both")
	game.fate = 0
	# A scream reaches the guest once, with the same mushrooms on both sides.
	if host:
		game.shriekers.plant(513)
		await delay(300)
		game.hunt.frozen = 2.
		game.shriekers.scream(9)
		game.hunt.frozen = 0.
		await delay(500)
		game.shriekers.plant(0)
	else:
		await until(func():return game.shriekers.grown==513 and game.shriekers.spent==512 and game.shriekers.age[9]<1.3 and game.shriekers.caps[9].visible,"guest hears the mushroom")
		await until(func():return game.shriekers.grown==0,"mushrooms gone")
	# A parade and a star: started by the host, seen and paid out on both sides.
	var e = game.happenings
	if host:
		e._begin(e.Kind.PARADE,Vector2(-4,-3),Vector2(4,-3))
		e.age = 4.
		await delay(400)
		e._turn(e.Mood.PANIC)
		await delay(400)
		e._begin(e.Kind.STAR,Vector2(0,-9),Vector2.ZERO)
		e.age = 1.6
		await delay(400)
		e._win(20.)
		e._begin(e.Kind.DOUBLE,Vector2(0,-9),Vector2.ZERO)
		await delay(300)
		e._turn(e.Mood.PANIC)
		await delay(300)
		e._begin(e.Kind.FOG,Vector2(0,-9),Vector2.ZERO)
		e.age = 6.
		await delay(300)
		e._stop()
		await delay(200)
	else:
		await until(func():return e.kind==e.Kind.PARADE and e.walkers[0].visible and e.to==Vector2(4,-3) and e.age>3.9,"guest sees the parade")
		await until(func():return e.mood==e.Mood.PANIC,"and how it scatters")
		await until(func():return e.kind==e.Kind.STAR and e.star.visible and not e.walkers[0].visible,"then the star")
		await until(func():return e.kind==e.Kind.DOUBLE and e.double.visible and e.twin.look[0]==net.friend.mage.look[0],"somebody like the host waves")
		await until(func():return e.mood==e.Mood.PANIC,"and laughs")
		await until(func():return e.murk>.9 and not e.double.visible,"fog for both")
		await until(func():return e.kind==e.Kind.NONE and e.gained==20. and not e.star.visible,"the gift is shared")
	check(e.gained==20.,"both have twenty seconds more")
	# The rest of this test counts plain seconds.
	if host:
		await delay(300)
		e.gained = 0.
	else: await until(func():return e.gained==0.,"the count follows the host")
	# The task before the bell: same places, progress and end on both sides.
	var job = game.errand
	if host:
		job.kind = job.Kind.CIRCLES
		job.begin()
		await delay(300)
		job.charge[1] = .5
		job._complete(0,0.)
		await delay(400)
		job._complete(1,0.)
		job._complete(2,0.)
		await delay(400)
		job.reset()
	else:
		await until(func():return job.active and job.marks[0].visible and job.spots[0]!=Vector2.ZERO,"guest sees the task")
		await until(func():return job.done==1 and not job.marks[0].visible and job.blocks,"and the first circle lit")
		await until(func():return job.done==3 and not job.blocks,"then all of them")
		await until(func():return job.kind==0,"the task is taken away")
	# A heist, started by the host and watched by the guest.
	var loot = k.items[2]
	if host:
		game.thief.set_physics_process(false)
		game.thief.spot = Vector2(loot.home.x,loot.home.z)
		game.thief.prey = loot
		game.thief._steal()
		await delay(700)
		game.thief.set_physics_process(true)
		game.thief._stash()
		flower = loot.home
		game.thief._vanish()
		game.thief.wait = 9999.
	else:
		await until(func():return loot.stolen and not loot.visible and game.thief.visible and game.thief.loot.visible,"guest sees the thief with loot")
		await until(func():return not loot.stolen and loot.visible and game.thief.mode==0,"guest sees loot hidden again")
	await until(func():return game.level==2 and game.chosen==(2 if host else 1),"guest follows host level")
	var place := 1 if OS.get_cmdline_user_args().has("mire") else 2 if OS.get_cmdline_user_args().has("hamlet") else 0
	check(Woods.index==place and (game.woods.mire!=null)==(place==1) and (game.woods.hamlet!=null)==(place==2),"both are in the same place")
	if place==2:
		# The guest's own light wakes a hut for both, in the dark it sleeps on.
		var s = game.sleepers
		if host:
			game.hunt.set_physics_process(false)
			game.hunt.spot = Vector2(0,-41)
			p.reset_at(Vector3(1.3,.05,2.))
			p.lit = false
			await until(func():return s.mood[1]>.5,"the guest's light stirs a hut",9000)
			await until(func():return s.mood[1]>1.,"and wakes it",6000)
			await until(func():return s.mood[1]==0.,"it sleeps again",16000)
		else:
			p.reset_at(Woods.from_point(Vector2(.5,-18.8))+Vector3.UP*.05)
			p.lit = true
			await until(func():return s.mood[1]>1.,"the guest wakes a hut",12000)
			p.lit = false
			await until(func():return game.woods.hamlet.faces[1].open>.5,"its eyes are open")
			await until(func():return s.mood[1]==0.,"it sleeps again",16000)
		if not failed: print("PASS HAMLET PAIR")
		game.exit_walk(1 if failed else 0)
		return
	if OS.get_cmdline_user_args().has("hug"):
		await cuddling()
		if not failed: print("PASS HUG")
		game.exit_walk(1 if failed else 0)
		return
	if OS.get_cmdline_user_args().has("gesture"):
		await gesturing()
		if not failed: print("PASS GESTURE PAIR")
		game.exit_walk(1 if failed else 0)
		return
	if OS.get_cmdline_user_args().has("lug"):
		await carrying()
		if not failed: print("PASS LUG PAIR")
		game.exit_walk(1 if failed else 0)
		return
	if OS.get_cmdline_user_args().has("odd"):
		await wondering()
		if not failed: print("PASS ODD PAIR")
		game.exit_walk(1 if failed else 0)
		return
	if OS.get_cmdline_user_args().has("bow"):
		await greeting()
		if not failed: print("PASS BOW PAIR")
		game.exit_walk(1 if failed else 0)
		return
	if OS.get_cmdline_user_args().has("ghost"):
		await haunting()
		if not failed: print("PASS GHOST")
		game.exit_walk(1 if failed else 0)
		return
	if OS.get_cmdline_user_args().has("reverse"):
		if host:
			await until(func():return game.hunt.mode==game.hunt.Mode.FOLLOW,"guest sprint heard by host")
			p.position = game.hunt.shade.position
			await until(func():return p.bound>0.,"host caught")
			await until(func():return p.bound==0.,"guest rescued host")
			await delay(230)
			net.stop()
			check(not net.active,"host closed room")
		else:
			p.reset_at(Vector3(-1.3,.045,-7.))
			for i in 31:
				p.walk(Vector2.UP,true,1./60.)
				await physics_frame
			p.velocity = Vector3.ZERO
			await until(func():return net.friend.bound>0.,"guest sees trapped host")
			p.position = net.friend.position+Vector3.BACK*1.65
			await delay(180)
			check(game.can_rescue(),"guest in range")
			press(KEY_E)
			await until(func():return net.friend.bound==0.,"guest confirmed rescue")
			await until(func():return not net.active,"host closed first")
			check(not paused and not net.friend.visible and not k.replica,"returned to solo")
		if not failed: print("PASS REVERSE")
		game.exit_walk(1 if failed else 0)
		return
	if host:
		await until(func():return not net.friend.lamp.visible,"remote lamp")
		cast_for_friend(1)
		check(net.friend.magic.code==1,"levitation cast by host")
		await until(func():return net.friend.position.y>1.2,"guest rose")
		await until(func():return net.friend.magic.code==0,"guest cancelled lift")
		await until(func():return p.magic.code==3,"guest transformed host")
		check(p.magic.art.mushroom.visible,"mushroom art")
		await until(func():return p.magic.code==0,"guest rescued host")
		net.friend.magic.bag.assign([true])
		await until(func():return net.friend.magic.code==-2,"host rolled runaway shoes for guest")
		await delay(200)
		press(KEY_X)
		check(net.friend.magic.code==0,"host stopped runaway")
		net.friend.magic.bag.assign([false])
		await until(func():return p.magic.code==5,"guest threw host")
		var thrown: Vector3 = p.position
		for i in 50:
			p.walk(Vector2.ZERO,false,1./60.)
			await physics_frame
		check(p.position.distance_to(thrown)>2.,"host flew")
		p.position = thrown
		p.velocity = Vector3.ZERO
		await until(func():return p.magic.code==0,"throw ended")
		net.friend.magic.bag.assign([false])
		await until(func():return net.friend.magic.code==6 and not net.friend.mage.pieces.Coat.visible,"host sees guest vanish")
		await until(func():return net.friend.magic.code==0 and net.friend.mage.pieces.Coat.visible,"host sees guest return")
		await delay(200)
		press(KEY_G)
		await until(func():return k.owned(net.friend)==k.items[0],"host passed mushroom")
		await until(func():return k.items[0].tossed,"guest throw")
		await delay(300)
		press(KEY_R)
		await until(func():return k.done==1,"shared recipe")
		await until(func():return game.hunt.recharge>0.,"guest threw stone")
		await until(func():return game.hunt.focus>0.,"host heard impact")
		await until(func():return net.friend.bound>0.,"host simulated capture")
		check(not game.can_rescue(),"cannot rescue from camp")
		check(game.hunt.captive()==net.friend,"host sees who is dragged")
		var grabbed := Time.get_ticks_msec()
		await delay(2100)
		check(game.hunt.style==game.hunt.Style.MAUL and game.hunt.tugs[game.hunt.actors.find(net.friend)]==3,"tugs of the guest count, %s" % [game.hunt.tugs])
		p.position=net.friend.position+Vector3.BACK*1.68
		await delay(240)
		press(KEY_E)
		check(net.friend.bound==0.,"host freed guest")
		press(KEY_ESCAPE)
		check(game.hud.menu.visible and not paused,"local menu")
		await until(func():return game.state==1,"guest rang bell")
		press(KEY_ESCAPE)
		await delay(150)
		check(game.state==1 and not game.portal_open,"bell alone does not open portal")
		for it in k.items.slice(0,k.need):
			it.holder=null
			it.state=it.State.IN_POT
			it.hide()
		k.done=3
		p.position=Vector3(2.7,0,-.3)
		await until(func():return game.site.portal_open,"portal opened")
		await until(func():return game.state==2,"both left")
		await delay(390)
		game._restart()
		# The same lair on every map, in front of the guest.
		game.hunt.spot = Vector2(game.hunt.routes.nearest(game.hunt.START))*.5
		await until(func():return game.hunt.frozen>0. and game.hunt.ice.visible,"host froze listener for guest",6000)
		check(net.friend.magic.cooldown[4]>0. and net.friend.magic.code==0,"freeze cooldown on guest")
		await until(func():return net.connected and k.owned(net.friend)==k.items[0],"guest collected after restart",9000)
		game.elapsed=game.limit
		await until(func():return game.state==3,"host lost at dawn")
		await until(func():return not net.connected,"disconnect")
		check(k.items[0].visible and k.items[0].holder==null,"released on disconnect")
	else:
		await until(func():return k.owned(net.friend)==k.items[0],"late join item")
		press(KEY_F)
		await until(func():return p.magic.code==1,"lift replicated")
		for i in 28:
			p.walk(Vector2.ZERO,false,1./60.)
			await physics_frame
		press(KEY_X)
		await until(func():return p.magic.code==0,"dispel replicated")
		for i in 45:
			p.walk(Vector2.ZERO,false,1./60.)
			await physics_frame
		cast_for_friend(3)
		await until(func():return net.friend.magic.code==3,"host now a mushroom")
		check(p.magic.cooldown[3]>0.,"cooldown on caster")
		await delay(180)
		press(KEY_X)
		await until(func():return net.friend.magic.code==0,"rescued partner")
		await delay(150)
		press(KEY_2)
		await until(func():return p.magic.code==-2,"guest got same mishap")
		await until(func():return p.magic.code==0,"rescued from runaway")
		await delay(150)
		press(KEY_5,true)
		await until(func():return net.friend.magic.code==5,"throw replicated")
		check(p.magic.cooldown[5]>0. and p.magic.code==0,"throw cooldown on caster")
		await until(func():return net.friend.magic.code==0,"throw over")
		await delay(150)
		press(KEY_6)
		await until(func():return p.magic.code==6 and p.magic.art.eyes.visible,"guest invisible")
		await delay(250)
		press(KEY_X)
		await until(func():return p.magic.code==0,"guest visible")
		await until(func():return p.carried==k.items[0].art.mesh,"receive from host")
		game.drop(true)
		await until(func():return k.items[0].tossed,"authoritative throw")
		await until(func():return not k.items[0].tossed,"host recall")
		p.position=Vector3(2.,.04,1.55)
		await delay(160)
		press(KEY_E)
		await until(func():return k.owned(p)==k.items[1],"guest pickup")
		p.position=Vector3(-1.05,.03,3.2)
		await delay(140)
		press(KEY_E)
		await until(func():return k.done==1,"guest deposit")
		p.position=Vector3(-1.28,.08,-7.)
		p.rotation.y=-.48
		await delay(200)
		press(KEY_C)
		await until(func():return game.hunt.recharge>0. and not game.hunt.stone.visible and game.hunt.flash>0. and game.hunt.impact.position.z< -5.,"guest sees stone impact")
		print("Impact ",game.hunt.impact.position," mode ",game.hunt.mode," at ",game.hunt.spot)
		check(game.hunt.mode==game.hunt.Mode.FOLLOW,"same listener mode")
		p.position=game.hunt.shade.position
		await until(func():return p.bound>0.,"guest is caught")
		await until(func():return p.hauled and game.hunt.captive()==p,"guest hangs in the claws")
		await delay(1150)
		for i in 3:
			press(KEY_SPACE)
			await delay(170)
		check(p.mauled and p._bite>.9 and not p.focus.visible,"the face in front of the eyes")
		check(game.hunt.catches==1,"shared catch count")
		await until(func():return p.bound==0.,"cooperative rescue")
		p.position=Woods.BELL+Vector3(0,.06,1.6)
		await delay(200)
		press(KEY_E)
		await until(func():return game.state==1,"shared bell")
		await until(func():return game.site.portal_open and k.done==3,"guest sees open portal")
		check(absf(game.remaining-(game.limit-game.elapsed-game.rules.cost))<.01,"shared catch costs time")
		p.position=Vector3(2.9,.03,-.2)
		await until(func():return game.state==2,"team finish")
		await until(func():return game.state==0 and k.done==0 and not game.hud.menu.visible,"replay")
		# On the trail of either map, with no trunk in between.
		p.reset_at(Vector3(1.1 if place else -1.,.04,-7.))
		p.rotation.y = 0.
		p.view.rotation.x = 0.
		await delay(200)
		press(KEY_4)
		await until(func():return game.hunt.frozen>0. and game.hunt.ice.visible and p.magic.cooldown[4]>0.,"guest froze listener")
		check(p.magic.code==0,"first freeze is clean")
		p.position=Vector3(0,0,5.28)
		await delay(230)
		press(KEY_E)
		await until(func():return k.owned(p)==k.items[0],"guest holds on exit")
		await until(func():return game.state==3 and game.hud.title.text=="Рассвет настал","guest sees defeat")
		await delay(200)
	if not failed: print("PASS PAIR HOST" if host else "PASS PAIR GUEST")
	game.exit_walk(1 if failed else 0)

## Third catch, ghost shout, botched and clean revival, then total defeat.
func haunting():
	var h = game.hunt
	var f = net.friend
	if host:
		await until(func():return f.position.z< -8.,"guest in forest")
		check(k.take(f,k.items[2]) or k.items[2].claim(f),"guest holds item")
		f.falls = 2
		h.spot = Vector2(f.position.x,f.position.z)
		h.mode = h.Mode.SEARCH
		h.memory = 5.
		await until(func():return f.ghost,"third catch makes a ghost",11000)
		check(f.bound==0. and k.owned(f)==null and not game.finished,"ghost drops item, round goes on")
		check(f.mage.pieces.Hood.visible and not f.mage.pieces.Coat.visible and f.magic.art.spirit.visible,"ghost keeps the hat")
		h.mode = h.Mode.SEARCH
		h.memory = 9.
		h.spot = Vector2(f.position.x,f.position.z-7.)
		await until(func():return h.recharge>0.,"guest shouted")
		check(h.mode==h.Mode.FOLLOW and h.focus>0.,"shout lures listener")
		check(h.way.size()>0 and f.ghost,"ghost is never caught twice")
		h.mode = h.Mode.RETREAT
		h.memory = 60.
		h.way.clear()
		p.reset_at(f.position+Vector3(0,0,3.5))
		p.velocity = Vector3.ZERO
		await delay(100)
		p.look_at(Vector3(f.position.x,p.position.y,f.position.z))
		p.view.rotation.x = 0.
		p.magic.bag.assign([true])
		press(KEY_7)
		check(f.magic.code==-7 and f.ghost and f.magic.art.mushroom.visible,"botched revival puts ghost in mushroom")
		await delay(300)
		press(KEY_X,true)
		check(f.magic.code==0 and f.magic.art.spirit.visible,"ghost leaves mushroom")
		p.magic.cooldown[7] = 0.
		p.magic.bag.assign([false])
		press(KEY_7)
		check(not f.ghost and f.falls==1 and f.magic.code==7,"revived with two lives")
		check(f.mage.pieces.Coat.visible and not f.magic.art.spirit.visible,"body is back")
		await delay(500)
		f.falls = 3
		p.falls = 3
		await until(func():return game.state==3,"two ghosts lose")
		check(game.hud.title.text=="Слухач победил","defeat names the listener")
		await delay(600)
		game._restart()
		check(not p.ghost and not f.ghost,"new round revives both")
		await delay(300)
		p.falls = 3
		await until(func():return not net.connected,"guest left")
		check(not p.ghost and game.state==0,"host left alone gets a body back")
	else:
		p.reset_at(Vector3(-1.2,.05,-9.))
		await until(func():return p.ghost,"guest knows it is a ghost",14000)
		for i in 70:
			p.walk(Vector2.ZERO,false,1./60.)
			await physics_frame
		check(p.position.y>.4 and not p.hand_art.visible,"ghost floats")
		check(not game.spell_error(p,f,1,Vector3.FORWARD).is_empty(),"ghost casts nothing")
		await delay(200)
		press(KEY_C)
		await until(func():return h.recharge>0. and p.magic.art.bubble.text=="Бу-у-у!","guest hears own shout")
		await until(func():return p.magic.code==-7,"guest in mushroom")
		await until(func():return p.magic.code!=-7,"guest out of mushroom")
		await until(func():return not p.ghost and p.falls==1 and p.hand_art.visible,"guest lives again")
		await until(func():return game.state==3,"guest sees defeat")
		check(game.hud.title.text=="Слухач победил","same reason on guest")
		await until(func():return f.ghost and game.state==0,"guest sees host ghost in new round")
		check(not p.ghost and not game.finished,"guest plays on")

## The walking stump: both sides agree who is hugged, either one can help.
func cuddling():
	var h = game.hugger
	var f = net.friend
	if host:
		game.hunt.set_physics_process(false)
		game.hunt.mode = game.hunt.Mode.WAIT
		game.hunt.hide()
		game.hunt.spot = Vector2(0,-40)
		await until(func():return f.position.z< -8.,"guest in forest")
		p.reset_at(f.position+Vector3(0,0,1.7))
		p.rotation.y = PI
		await delay(250)
		# The guest faces the stump, so it has to wait.
		h.spot = Vector2(h.game.hunt.routes.nearest(h.flat(f.position)+Vector2(0,-4.)))*.5
		h.wait = 0.
		h.mode = h.Mode.STAND
		await delay(500)
		check(h.seen and h.mode!=h.Mode.HUG,"the guest's eyes stop it")
		await until(func():return f.hugged and not p.hugged,"guest hugged once it turned away",6000)
		await delay(500)
		check(game.can_rescue(),"host may help")
		game.interact()
		check(not f.hugged and h.mode==h.Mode.SULK,"host pulled it off")
		await delay(400)
		h.spot = h.flat(p.position)+Vector2(0,.6)
		h._hug(0)
		await until(func():return not p.hugged,"guest pulled it off the host")
		await delay(400)
		h._hug(1)
		await until(func():return not net.connected,"guest left")
		await delay(150)
		check(h.mode!=h.Mode.HUG and not f.hugged,"nobody is hugged after leaving")
	else:
		p.reset_at(Vector3(-1.2,.05,-9.))
		p.rotation.y = 0.
		await until(func():return h.home>=0 and h.seen,"guest sees a stump standing still",6000)
		await delay(700)
		p.rotation.y = PI
		await until(func():return p.hugged and h.mode==h.Mode.HUG,"guest knows it is hugged",6000)
		await process_frame
		check(game.deeds.hugs==1,"the hug is counted")
		await until(func():return not p.hugged,"host helped")
		await until(func():return f.hugged,"guest sees the host hugged")
		check(game.can_rescue(),"guest may help")
		game.interact()
		await until(func():return not f.hugged,"guest helped")
		await until(func():return p.hugged,"hugged again on exit")

## The friend's gestures arrive in the pose: seen, heard and acted upon.
func gesturing():
	var s = game.gestures
	var friend = net.friend
	p.accepts_input = true
	if host:
		# Out of earshot of a call, within that of a taunt.
		game.hunt.reset()
		game.hunt.spot = Vector2(game.hunt.routes.nearest(Vector2(-1.3,-24.)))*game.hunt.routes.STEP
		game.hunt.target = game.hunt.spot
		game.hunt.mode = game.hunt.Mode.WAIT
		await until(func():return friend.gesture==1 and s.of(friend).mix>.5,"guest waves",9000)
		check(game.hud.notice.text.begins_with("Друг зовёт: ") and friend.mage.wand==2 and friend.mage.trinket==3 and friend.mage.look[3]==1,"the call is told, the clothes stay on")
		await until(func():return friend.gesture%8==3 and s.of(friend).spark.visible,"guest points",6000)
		check(s.of(friend).spark.position.distance_to(Woods.pos(friend.position.x,friend.position.z))>1.,"the spark lies ahead of the guest")
		await until(func():return friend.gesture==5,"guest taunts",6000)
		await until(func():return game.hunt.mode==game.hunt.Mode.FOLLOW,"and the host's listener comes")
		await until(func():return friend.gesture==0,"gone again")
		await settle()
		s.show_off(2)
		check(p.gesture==2,"host hushes")
		await until(func():return not net.connected,"guest left first",9000)
		check(friend.gesture==0,"nothing left in the empty seat")
	else:
		p.reset_at(Vector3(-1.3,.045,-7.))
		await settle()
		await delay(500)
		for kind in [1,3,5]:
			s.wait = 0.
			check(s.show_off(kind),"guest shows %d" % kind)
			await until(func():return p.gesture==0,"finished",3500)
			await delay(500)
		await until(func():return friend.gesture==2 and friend.magic.art.bubble.visible,"guest sees the finger on the lips",6000)
		await delay(300)
		net.stop()

## Feet on the ground: nobody presses keys here, so the physics is ours.
func settle():
	for i in 12:
		p.walk(Vector2.ZERO,false,1./60.)
		await physics_frame

## The polite one asks the host, the guest answers for both.
func greeting():
	var c = game.courtier
	var s = game.gestures
	p.accepts_input = true
	p.reset_at(Vector3(-1.3 if host else -2.2,.045,-9.))
	await settle()
	if host:
		game.hunt.reset()
		game.hunt.spot = Vector2(game.hunt.routes.nearest(Vector2(0,-40.)))*game.hunt.routes.STEP
		game.hunt.mode = game.hunt.Mode.WAIT
		await until(func():return net.friend.position.distance_to(p.position)<2.5,"guest is beside",6000)
		game.hunt.set_physics_process(false)
		c.spot = Vector2(-1.7,-11.8)
		# The guest is asked, a wrong gesture of anybody else would cost nothing.
		c.target = 1
		c.asked = 1
		c.ask = 3
		c.left = 9.
		c._enter(c.Mode.ASK)
		await until(func():return c.mode==c.Mode.BOW,"the guest's answer counts",8000)
		await until(func():return c.mode==c.Mode.GO and c.favoured(p) and c.favoured(net.friend),"both are thanked",4000)
		await until(func():return not net.connected,"guest left first",9000)
	else:
		await until(func():return c.mode==c.Mode.ASK and c.ask==3 and c.visible,"the guest sees the question",9000)
		await delay(300)
		check(game.hud.trick.text.contains("Вон там!"),"and reads it")
		check(s.show_off(2),"a wrong gesture first")
		await until(func():return c.body.no>0.,"he shakes his head here too")
		s.cancel()
		s.wait = 0.
		await delay(400)
		check(s.show_off(3),"then the right one")
		# The host plays the hardest level, there he asks twice.
		await until(func():return c.mode==c.Mode.ASK and c.ask!=3,"one more question")
		s.cancel()
		s.wait = 0.
		await delay(400)
		check(s.show_off(c.ask),"and one more answer")
		await until(func():return c.mode==c.Mode.BOW,"he bows")
		await until(func():return c.soft>0. and game.journal.bows==1,"thanks for the guest",4000)
		await delay(300)
		net.stop()

## The guest plays with the named places, the host sees everything.
func wondering():
	var m = game.marvels
	var h = game.hunt
	var Site = m.Wilds.Site
	p.accepts_input = true
	h.set_physics_process(false)
	var beside := func(kind: int, back: float, side := 0.):
		var s: Dictionary = m.Wilds.site_of(Woods.here,kind)
		var out: Vector2 = (s.gate-s.at).normalized()
		p.reset_at(Woods.from_point(s.at+out*back+out.orthogonal()*side)+Vector3.UP*.05)
		p.look_at(Woods.from_point(s.at)*Vector3(1,0,1)+Vector3.UP*p.position.y)
	var stop := [false]
	var walk := func():
		while not stop[0]:
			p.walk(Vector2.ZERO,false,1./60.)
			await physics_frame
	walk.call()
	if host: h.spot = Vector2(0,-30)
	# Both stand under the oak, the guest tickles it.
	beside.call(Site.OAK,2.7,.8 if host else -.8)
	await until(func():return net.friend.position.distance_to(p.position)<2.5,"both are under the oak",9000)
	var from: Vector3 = p.position
	if not host: game.interact()
	await until(func():return m.serial[Site.OAK]==1 and m.seat[Site.OAK]==1,"both know who did it")
	await until(func():return m.words.visible and m.words.text=="АПЧХИ!","it sneezes")
	await delay(1300)
	check(p.position.distance_to(from)>3. and net.friend.position.distance_to(from)>2.5,"and blows both away")
	# The shell of the guest against the teeth of the host's monster.
	if not host:
		beside.call(Site.NEST,2.7)
		await delay(500)
		game.interact()
	await until(func():return m.wearer==1,"the guest has hatched",9000)
	await delay(300)
	if host:
		check(m.shell.visible and m.shell.get_parent()==net.friend.mage,"the host sees an egg with legs")
		var near: Vector3 = net.friend.position
		h.spot = Vector2(near.x+.6,near.z)
		h.mode = h.Mode.FOLLOW
		h.visible = true
		h._trap(net.friend)
		check(net.friend.bound==0. and net.friend.falls==0,"the bite breaks the shell")
	from = p.position
	await until(func():return m.wearer==-1 and m.detail[Site.NEST]==m.CAUGHT,"both know",6000)
	await delay(900)
	if not host: check(p.position.distance_to(from)>2. and game.deeds.hatched==1,"the guest flies away alive")
	# Together through the circle.
	if host: h.spot = Vector2(0,-30)
	beside.call(Site.CIRCLE,2.7,.8 if host else -.8)
	await delay(700)
	if not host: game.interact()
	await until(func():return m.serial[Site.CIRCLE]==1,"the stones count",9000)
	await delay(2600)
	var to: Vector2 = m.spot_of(m.detail[Site.CIRCLE])
	check(Vector2(p.position.x,p.position.z).distance_to(to)<4. and p.position.distance_to(net.friend.position)<2.5,"both land in the same place")
	if host: await until(func():return not net.connected,"guest left first",9000)
	else:
		await delay(500)
		net.stop()
	stop[0] = true

## The host carries the guest and throws, then the other way round.
func carrying():
	var c = game.porter
	p.accepts_input = true
	p.reset_at(Vector3(-1.3 if host else -2.4,.045,-9.))
	p.rotation.y = PI
	await settle()
	game.hunt.set_physics_process(false)
	var stop := [false]
	var walk := func():
		while not stop[0]:
			p.walk(Vector2.ZERO,false,1./60.)
			await physics_frame
	walk.call()
	if host:
		game.hunt.spot = Vector2(0,-55.)
		await until(func():return net.friend.position.distance_to(p.position)<2.,"guest is beside",6000)
		# The hands are still full from the steps before.
		game.drop(false)
		await delay(300)
		check(game.kettle.owned(p)==null,"hands are free")
		net.friend.magic.apply(3,7.)
		await delay(400)
		game.interact()
		check(c.burden(p)==net.friend,"E lifts the mushroom")
		await delay(900)
		check(net.friend.position.distance_to(c._place(p))<.5,"it hangs in the arms")
		var from: Vector3 = net.friend.position
		game.drop(true)
		await until(func():return c.by[1]==-1 and game.deeds.lobs==1,"thrown and landed")
		check(from.distance_to(net.friend.position)>3.,"%.1f m away" % from.distance_to(net.friend.position))
		p.magic.apply(3,9.)
		await until(func():return p.lugged,"the guest lifts the host",7000)
		await delay(600)
		check(p.position.distance_to(c._place(net.friend))<.5,"the host hangs there")
		p.request_jump()
		await until(func():return not p.lugged and c.by[0]==-1,"and jumps off")
		# Once more, and the guest blows itself off the hat.
		p.magic.apply(0,0.)
		await delay(700)
		net.friend.magic.apply(3,7.)
		await until(func():return c.can(p,net.friend),"the guest is a mushroom again",6000)
		c.lift(p,net.friend)
		net._send_pose(true)
		await delay(700)
		net.friend.magic.bag.assign([true])
		await until(func():return net.friend.magic.code==-5,"its push goes wrong",6000)
		await until(func():return c.by[1]==-1,"nobody holds it")
		await until(func():return not net.connected,"guest left first",9000)
	else:
		await until(func():return p.lugged,"the guest is carried",9000)
		await delay(500)
		check(game.hud.grip_hint.text.contains("Спрыгнуть"),"with a hint")
		await until(func():return c.by[1]>=10 or not p.lugged,"thrown")
		await until(func():return not p.lugged and p.is_on_floor() and c.by[1]==-1,"landed")
		await until(func():return net.friend.magic.code==3,"the host is a mushroom now")
		p.reset_at(net.friend.position+Vector3(1.2,.1,0))
		await until(func():return p.magic.code==0 and c.nearest(p)!=null,"within reach",8000)
		await delay(200)
		game.interact()
		await until(func():return c.burden(p)!=null,"the host is lifted")
		await until(func():return c.burden(p)==null,"and jumps off",4000)
		await until(func():return p.lugged,"carried again",9000)
		await delay(900)
		p.view.rotation.x = 0.
		var start: Vector3 = p.position
		var look: Vector3 = net.friend.position+Vector3.UP-p.position-Vector3.UP
		net.request(net.Command.CAST,13,look.normalized())
		await delay(900)
		check(Vector2(start.x-p.position.x,start.z-p.position.z).length()>1.5,"flies %.1f m" % start.distance_to(p.position))
		await delay(300)
		net.stop()
	stop[0] = true

## The host has chosen the night of the day, both play and both keep the record.
func daily():
	var D = game.DayNight
	var today: int = D.today()
	await until(func():return game.day==today and Woods.index==D.place_of(today) and game.level==D.LEVEL,"the day is the same for both")
	if host:
		await delay(1500)
		game.elapsed = game.limit-150.
		game.finish_round()
		check(game.journal.day_time(today)!="","the host keeps the record")
		await until(func():return not net.connected,"guest left first",9000)
	else:
		game.journal.day = 0
		await until(func():return game.finished,"the night is over",9000)
		check(absi(game.journal.day_best-150)<=3 and game.journal.day==today,"the guest keeps it too, %d" % game.journal.day_best)
		await delay(500)
		net.stop()
		await delay(200)
		game._restart()
		check(game.day==0,"alone again in an ordinary night")
