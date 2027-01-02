extends SceneTree
## Events for the dull parts of a night: when they come, what they give,
## what they cost, and that nothing of them is left behind.
var failed := false
var g
var e
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func frames(n := 3):
	for i in n: await process_frame
func until(what: Callable, limit: int) -> int:
	for i in limit:
		if what.call(): return i
		await process_frame
	return -1
func put(p: Vector2, turn := 0.):
	g.player.reset_at(g.Woods.from_point(p)+Vector3.UP*.05)
	g.player.rotation.y = turn
func calm_listener():
	g.hunt.reset()
	g.hunt.spot = Vector2(0,-45)
	g.hunt.snap = true
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	e = g.happenings
	g.player.set_physics_process(false)
	g.hunt.set_physics_process(false)
	await frames(2100)
	check(e.serial==0 and not e.awake,"a forest opened directly has no events")
	# Both maps, or the one named after --.
	var only := OS.get_cmdline_user_args()
	for place in (2 if only.is_empty() else [int(only[0])]):
		g.chosen_map = place
		g.eventful = 1
		g.begin()
		calm_listener()
		put(Vector2(0,-9.))
		print("map ",place)
		# The forest waits, then steps in, and every kind comes once in eight.
		g.player.velocity = Vector3(1,0,0)
		await frames(60*20)
		check(e.serial==0,"twenty quiet seconds are left alone")
		var kinds := {}
		for i in 8:
			var n := await until(func(): return e.kind!=e.Kind.NONE,60*55)
			check(n>=0,"event %d comes by itself" % (i+1))
			kinds[e.kind] = true
			await until(func(): return e.kind==e.Kind.NONE,60*40)
		check(kinds.size()==8,"eight different ones")
		g.player.velocity = Vector3.ZERO
		e.awake = false
		e.gained = 0.
		# Every spot an event may take is dry, free and off the camp.
		var spots: Array = []
		for at in g.Woods.TRACK: spots.append_array(e._trail_points(at,0.,15.))
		check(spots.size()>60 and spots.all(func(s): return e._walkable(s[0]) and s[0].y< -5.),"%d good spots" % spots.size())
		# The star: time, and only for the one who comes.
		e._stop()
		put(Vector2(0,-9.))
		check(e.start(e.Kind.STAR),"a star falls")
		var before: float = g.remaining
		await frames(int(60*e.FALL)+30)
		check(e.star.visible and e._landed and e.gained==0.,"it lies and waits")
		put(e.from)
		await frames(4)
		check(e.kind==e.Kind.NONE and e.gained==20. and not e.star.visible,"caught")
		check(absf(g.remaining-before-20.+(60*e.FALL+34)/60.)<.2,"the night is twenty seconds longer")
		put(Vector2(0,-9.))
		e.start(e.Kind.STAR)
		await frames(int(60*e.LASTS[1])+5)
		check(e.kind==e.Kind.NONE and e.gained==20.,"a star nobody wants goes out")
		# The lamps: all out, then all back, the listener takes a walk.
		put(Vector2(0,-9.))
		calm_listener()
		e.start(e.Kind.DARK)
		check(g.hunt.mode==g.hunt.Mode.ROAM and not g.hunt.way.is_empty(),"the listener walks, no chase")
		await frames(60*6)
		check(g.site.lanterns.all(func(l): return not l.visible) and g.site.panes.all(func(p): return p.material_override==g.site.soot),"all %d lamps are out" % g.site.lanterns.size())
		await frames(60*10)
		check(e.kind==e.Kind.NONE and g.site.lanterns.all(func(l): return l.visible and is_equal_approx(l.light_energy,g.site.LANTERN)) and g.site.panes.all(func(p): return p.material_override!=g.site.soot),"and burn again")
		# The parade: watched quietly it bows, stamped at it scatters.
		for loud in [false,true]:
			var found := false
			for at in range(1,g.Woods.TRACK.size()-1):
				for turn in 8:
					put(g.Woods.TRACK[at],turn*TAU/8.)
					if g.player.position.z< -7. and e.start(e.Kind.PARADE):
						found = true
						break
				if found: break
			check(found,"a parade finds its way")
			g.hunt.spot = e.from+Vector2(0,-9.)
			g.hunt.mode = g.hunt.Mode.ROAM
			await frames(60*5)
			check(e.walkers.filter(func(w): return w.visible).size()>=5 and e.mood==e.Mood.MARCH,"they march")
			if loud:
				put(e._place(1)+Vector2(.9,0))
				g.player.velocity = Vector3(5,0,0)
				await frames(3)
				check(e.mood==e.Mood.PANIC and g.hunt.mode==g.hunt.Mode.FOLLOW and e.gained==35.,"they panic, the listener comes")
				g.player.velocity = Vector3.ZERO
			else:
				g.player.velocity = Vector3(1.2,0,0)
				put(e._place(1)+Vector2(.9,0))
				await until(func(): return e.mood!=e.Mood.MARCH,60*12)
				check(e.mood==e.Mood.BOW and e.gained==35.,"soft steps are fine, they bow and give fifteen seconds")
				g.player.velocity = Vector3.ZERO
			await until(func(): return e.kind==e.Kind.NONE,60*25)
			check(e.kind==e.Kind.NONE and e.walkers.all(func(w): return not w.visible),"they are gone")
			calm_listener()
		# Fog: short sight for all, deaf ears for the listener.
		e._stop()
		e.gained = 0.
		put(Vector2(0,-9.))
		calm_listener()
		g.hunt.spot = Vector2(0,-19.)
		g.hunt.mode = g.hunt.Mode.ROAM
		await frames(2)
		var clear: float = g._env.fog_depth_end
		check(e.start(e.Kind.FOG),"fog creeps in")
		await frames(60*6)
		check(g._env.fog_depth_end<clear*.55 and is_equal_approx(e.muffle,e.MUFFLE),"thick fog, soft steps")
		await frames(60*18)
		check(e.kind==e.Kind.NONE and e.muffle==1. and g._env.fog_depth_end>clear*.9,"the fog is gone")
		# The broom: whoever stands in its way gets a ride.
		check(e.start(e.Kind.BROOM),"a broom is loose")
		await frames(90)
		check(e.broom.visible and e._walkable(e.from) and e._walkable(e.to),"it flies over the trail")
		put(e._broom_at())
		await frames(3)
		check(e.kind==e.Kind.NONE and g.player.magic.code==2 and g.player.magic.cooldown[2]==0.,"caught, a free run")
		g.player.magic.reset()
		# The double: too close is a trap, a pebble is the answer.
		for clever in [false,true]:
			calm_listener()
			put(Vector2(0,-5.9))
			var made: bool = e.start(e.Kind.DOUBLE)
			for at in range(1,g.Woods.TRACK.size()-1):
				for turn in 8:
					if made: break
					put(g.Woods.TRACK[at],turn*TAU/8.)
					made = e.start(e.Kind.DOUBLE)
			check(made and e.twin.look[0]==g.player.avatar.look[0],"somebody waves")
			await frames(60)
			check(e.double.visible and e.mood==e.Mood.MARCH,"and waits")
			g.hunt.spot = e.from+Vector2(0,-8.)
			g.hunt.mode = g.hunt.Mode.ROAM
			if clever:
				g.hunt.impact.position = g.Woods.from_point(e.from+Vector2(1,0))
				g.hunt.flash = .78
				await frames(3)
				check(e.mood==e.Mood.BOW and e.gained==15.,"a pebble proves it")
			else:
				put(e.from+Vector2(0,2.5))
				await frames(3)
				check(e.mood==e.Mood.PANIC and g.hunt.mode==g.hunt.Mode.FOLLOW and e.gained==0.,"it was not a mage")
			await frames(90)
			check(e.kind==e.Kind.NONE and not e.double.visible,"it is gone")
		# The boots: they follow, a patient mage makes a friend.
		for hasty in [true,false]:
			calm_listener()
			g.hunt.flash = 0.
			put(Vector2(0,-9.))
			g.player.velocity = Vector3(1.5,0,0)
			check(e.start(e.Kind.BOOTS),"steps behind")
			await frames(160)
			check(e.hedgehog[0].visible and e.mood==e.Mood.MARCH,"they keep following")
			g.player.velocity = Vector3(5.6,0,0) if hasty else Vector3.ZERO
			await until(func(): return e.mood!=e.Mood.MARCH,60*4)
			check(e.mood==(e.Mood.PANIC if hasty else e.Mood.BOW) and e.gained==(15. if hasty else 25.),"running loses them" if hasty else "waiting wins a leaf")
			await frames(200)
			check(e.kind==e.Kind.NONE and not e.hedgehog[0].visible,"and they are off")
		# The chest: it names a spell and judges what it sees.
		for how in ["right","crooked","wrong","far","chased","sniffed","push"]:
			calm_listener()
			e._stop()
			e.gained = 0.
			g.player.magic.reset()
			var here := false
			for at in range(1,g.Woods.TRACK.size()-1):
				for turn in 8:
					if here: break
					put(g.Woods.TRACK[at],turn*TAU/8.)
					here = g.player.position.z< -7. and e.start(e.Kind.CHEST)
			check(here and e._walkable(e.from) and e._roomy(e.from,g.player) and int(e.to.x) in e.WISHES,"a chest asks for %d" % int(e.to.x))
			await frames(60)
			check(e.chest[0].visible and e.chest[2].text.contains(str(int(e.to.x))),"it says so")
			g.hunt.spot = e.from+Vector2(0,-9.)
			g.hunt.mode = g.hunt.Mode.ROAM
			var wish := int(e.to.x)
			put(e.from+Vector2(0,1.6 if how!="far" else 6.))
			g.player.magic.bag = [how=="crooked"] as Array[bool]
			if how in ["wrong","chased","sniffed"]: wish = 2 if wish!=2 else 1
			if how=="chased": g.hunt.mode = g.hunt.Mode.FOLLOW
			if how=="sniffed": g.hunt.mode = g.hunt.Mode.SEARCH
			if how=="push": e.spell(g.player,5,true)
			else:
				g.gestures.left = 3.
				g.player.gesture = 2
				g.cast_spell(wish,false)
				check(g.player.gesture==0,how+": a spell takes the finger off the lips")
			await frames(2)
			match how:
				"right","crooked":
					check(e.mood==e.Mood.BOW and e.gained==15. and g.player.magic.cooldown[wish]==0. and (e.to.y>0.)==(how=="crooked"),how+": a gift and the spell back")
					g.player.magic.apply(0,0.)
					g.cast_spell(wish,false)
					check(e.gained==15.,"only once")
				"wrong": check(e.mood==e.Mood.PANIC and g.hunt.mode==g.hunt.Mode.FOLLOW and e.gained==0.,"the wrong one calls the listener")
				_: check(e.mood==e.Mood.MARCH and e.gained==0.,how+": it does not care")
			if how in ["right","crooked","wrong"]:
				await frames(160)
				check(e.kind==e.Kind.NONE and not e.chest[0].visible,"and hops away")
		e._stop()
		g.player.magic.reset()
		# A guest sees the same from the numbers of the host.
		var told := []
		e._begin(e.Kind.CHEST,Vector2(0,-12.),Vector2(6,0))
		for step in 3:
			if step==1:
				e.to.y = 1.
				e._turn(e.Mood.BOW)
				e.gained += 15.
			if step==2: e._stop()
			var d := PackedFloat32Array()
			e.append_to(d)
			told.append(d)
		e.gained = 0.
		e.serial -= 1
		e.sync(told[0],0)
		check(e.kind==e.Kind.CHEST and e.chest[2].text.contains("6") and e.mood==e.Mood.MARCH,"a guest meets the chest")
		TranslationServer.set_locale("en")
		g._reword()
		check(e.chest[2].text.contains("Invisible") or not e.chest[2].text.contains("Невидим"),"it speaks the new language at once")
		TranslationServer.set_locale("ru")
		g._reword()
		e.sync(told[1],0)
		check(e.mood==e.Mood.BOW and e.chest[2].text=="Ням!" and g.hud.notice.text.contains("криво"),"hears it laugh")
		e.sync(told[2],0)
		check(e.kind==e.Kind.NONE and not e.chest[0].visible,"and sees it leave")
		e.gained = 0.
		g.player.velocity = Vector3.ZERO
	# A chase is not interrupted, an end cleans up.
	e.awake = true
	e.rest = 0.
	g.hunt.mode = g.hunt.Mode.FOLLOW
	var n: int = e.serial
	await frames(60*30)
	check(e.serial==n,"no events during a chase")
	g.hunt.mode = g.hunt.Mode.WAIT
	put(Vector2(0,-9.))
	e.start(e.Kind.DARK)
	await frames(300)
	g.finish_round(true)
	check(e.kind==e.Kind.NONE and g.site.lanterns.all(func(l): return l.visible),"dawn lights the lamps")
	g._continue()
	g._restart()
	check(e.gained==0. and e.serial==0 and absf(g.remaining-g.limit)<.1,"a new night owes nothing")
	if not failed: print("PASS HAPPENINGS")
	g.exit_walk(1 if failed else 0)
