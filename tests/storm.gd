extends SceneTree
## Up to six real copies of the game in one room, and everybody presses
## everything for a while. Then the hands are taken off the keys and all copies
## have to agree about the night. Start one '-- host N SECONDS FOLDER SEED' and
## N-1 '-- guest N SECONDS FOLDER SEED K' processes, K from 1. The last guest leaves
## in the middle and comes back. The folder is shared and holds the answers.
const Woods := preload("res://world/woods.gd")
const Magic := preload("res://magic/enchantment.gd")
const KEYS := [KEY_1,KEY_2,KEY_3,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_X,KEY_R,KEY_G,KEY_V,KEY_C,KEY_E,KEY_E,KEY_E,KEY_E,KEY_F,KEY_SPACE,KEY_SPACE,KEY_B]
const WALK := [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SHIFT]
var game
var p
var net
var host := false
var failed := false
var size := 6
var number := 0
var folder := ""
var dice := RandomNumberGenerator.new()
var held := {}
## How often each thing was seen, so a quiet storm does not pass for a test.
var met := {}
var worst := 0.
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func until(test: Callable, label: String, ms := 15000) -> bool:
	var end := Time.get_ticks_msec()+ms
	while not test.call() and Time.get_ticks_msec()<end: await process_frame
	check(test.call(),label)
	return test.call()
func delay(ms: int):
	var end := Time.get_ticks_msec()+ms
	while Time.get_ticks_msec()<end: await process_frame
func key(code: Key, down: bool, shift := false):
	var e := InputEventKey.new()
	e.shift_pressed = shift
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
func mark(what: String): met[what] = met.get(what,0)+1
## Somewhere interesting: beside a friend, an ingredient, the listener or the bell.
func jump():
	# A mushroom friend is not to be missed.
	var soft: Array = net.crew().filter(func(m): return game.porter._soft(m) and not m.ghost)
	if not soft.is_empty() and dice.randf()<.7:
		p.reset_at(soft[0].position+Vector3(.9,.05,0))
		for down in [true,false]: key(KEY_E,down)
		return
	var spots := [Woods.FIRE,Woods.BELL,Woods.GATE]
	for m in net.crew(): spots.append_array([m.position,m.position])
	for it in game.kettle.items: if it.visible: spots.append(it.position)
	if game.errand.active: spots.append(Woods.from_point(game.errand.spots[game.errand.nearest(p.position)]))
	if game.hunt.visible: spots.append(Woods.from_point(game.hunt.spot+Vector2(0,4)))
	if game.hugger.home>=0: spots.append(game.hugger.position)
	if dice.randf()<.35:
		var wild: Dictionary = Woods.here.sites[dice.randi()%8]
		spots = [Woods.from_point(wild.at+(wild.gate-wild.at).normalized()*2.7)]
	if game.happenings.kind: spots.append(Woods.from_point(game.happenings.from))
	var at: Vector3 = spots[dice.randi()%spots.size()]
	var cell: Vector2i = game.hunt.routes.nearest(Vector2(at.x+dice.randf_range(-1.5,1.5),at.z+dice.randf_range(-1.5,1.5)))
	p.reset_at(Woods.from_point(Vector2(cell)*game.hunt.routes.STEP)+Vector3.UP*.05)
	p.look_at(Vector3(at.x,p.position.y,at.z+.01))
## The host hurries the night along, so that half a minute is enough for all of it.
var stage := 0
func nudge():
	if game.finished: return
	stage += 1
	match stage%7:
		1: game.happenings.start(dice.randi_range(1,game.happenings.Kind.size()-1))
		2:
			var k = game.kettle
			if k.done<3 and not game.errand.active:
				for it in k.items.slice(0,k.need):
					it.holder = null
					it.state = it.State.IN_POT
					it.hide()
				k.done = k.need
				game.errand.kind = dice.randi_range(1,game.errand.KINDS)
				game.errand.begin()
		3:
			var all: Array = net.mages().filter(func(m): return not m.ghost)
			if all.size()>1: all[dice.randi()%all.size()].falls = 3
		4:
			game.courtier.visits = 2
			game.courtier.rest = 0.
			game.courtier.out = true
		5: if game.errand.active: game.errand._complete(game.errand.nearest(p.position),0.)
		6:
			if not net.ghosts().is_empty(): net.ghosts()[0].falls = 0
			var crew: Array = net.mages().filter(func(m): return not m.ghost and m.bound<=0.)
			if not crew.is_empty(): crew[dice.randi()%crew.size()].magic.apply(3,9.)
		0:
			if stage%14==0: game.finish_round(dice.randf()<.5)
			else:
				# A catch is not left to chance.
				var h = game.hunt
				var free: Array = net.mages().filter(func(m): return not m.ghost and not game.porter.busy(m))
				if not free.is_empty() and h.captive()==null:
					var m: Node3D = free[dice.randi()%free.size()]
					h.frozen = 0.
					h.spot = Vector2(h.routes.nearest(Vector2(m.position.x,m.position.z)))*h.routes.STEP
					m.bound = h.out+3.
					h.mode = h.Mode.RETREAT
					h.memory = 6.
## What has to be true in every frame.
func watch():
	for m in net.mages():
		if not m.position.is_finite() or m.position.length()>150. or m.position.y<-8.: check(false,"a mage is lost at %s, seat %d" % [m.position,net.seat_of(m)])
	if not is_finite(game.remaining) or game.hunt.spot.length()>120.: check(false,"the night is broken")
	var c = game.porter
	for i in 6:
		var v: int = c.by[i]
		if v>=0 and v<c.THROWN:
			if host and (v==i or not net.here(net.mage(v)) or not net.here(net.mage(i))): check(false,"seat %d is carried by nobody, %d" % [i,v])
			mark("carried")
		elif v>=c.THROWN: mark("thrown")
	if game.hunt.captive(): mark("dragged")
	if not net.ghosts().is_empty(): mark("ghosts")
	if game.finished: mark("finished")
	if game.errand.active: mark("errand")
	if game.happenings.kind: mark("event %d" % game.happenings.kind)
	for k in 8: if game.marvels.age[k]<1.: mark("place %d" % k)
	if game.marvels.wearer>=0: mark("shell")
	if game.courtier.mode: mark("bowscrape")
	for m in net.mages(): if m.magic.code: mark("spell %d" % absi(m.magic.code))
func storm(seconds: float):
	var end := Time.get_ticks_msec()+int(seconds*1000.)
	var next := 0
	var hop := 0
	var lull := 0
	var push := Time.get_ticks_msec()+2000
	while Time.get_ticks_msec()<end and not failed:
		await process_frame
		if not net.active or not net.connected:
			if host: continue
			check(false,"thrown out of the room: "+game.fitting.status.text)
			return
		watch()
		var now := Time.get_ticks_msec()
		if now>=hop:
			hop = now+dice.randi_range(1500,4500)
			if not p.ghost and p.bound<=0. and not p.lugged and not paused: jump()
		if host and now>=push:
			push = now+1300
			nudge()
		if now<next: continue
		next = now+dice.randi_range(40,260)
		if game.finished and host and dice.randf()<.06:
			game._restart()
			mark("new nights")
		# Menus are opened now and then, and closed again.
		if paused or game.fitting.visible or game.hud.menu.visible:
			lull += 1
			if lull>4:
				lull = 0
				key(KEY_ENTER if game.fitting.visible else KEY_ESCAPE,true)
				key(KEY_ENTER if game.fitting.visible else KEY_ESCAPE,false)
				if game.hud.menu.visible and game.finished: game._continue()
			continue
		var roll := dice.randf()
		if roll<.3:
			var code: Key = WALK[dice.randi()%WALK.size()]
			held[code] = not held.get(code,false)
			key(code,held[code])
		elif roll<.34:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			for down in [true,false]:
				e = e.duplicate()
				e.pressed = down
				Input.parse_input_event(e)
		elif roll<.4: game.gestures.choose(dice.randi_range(1,6))
		elif roll<.41: for down in [true,false]: key(KEY_TAB if dice.randf()<.5 else KEY_ESCAPE,down)
		else:
			var code: Key = KEYS[dice.randi()%KEYS.size()]
			var shift := dice.randf()<.5
			# The cooldowns would leave most of the presses without an answer.
			if host and dice.randf()<.3: for m in net.mages(): m.magic.cooldown.fill(0.)
			for down in [true,false]: key(code,down,shift)
	for code in WALK: key(code,false)
	for i in 3: await process_frame
	if game.fitting.visible: game.fitting.apply()
	if game.hud.menu.visible: game._continue()
## What everybody has to agree about.
func view() -> Dictionary:
	var k = game.kettle
	var all := {"state":game.state,"level":game.level,"omen":game.omen,"day":game.day,"map":Woods.index,"recipe":k.recipe,"sorts":k.items.map(func(i): return i.sort if i.visible else -1),"brew":k.done,"task":[game.errand.kind,game.errand.done,game.errand.goals,game.errand.open],"carry":game.porter.by.duplicate(),"seats":[],"ghosts":[],"items":[],"bound":[],"codes":[]}
	for m in net.mages():
		all.seats.append(net.seat_of(m))
		if m.ghost: all.ghosts.append(net.seat_of(m))
		if m.bound>0.: all.bound.append(net.seat_of(m))
		if m.magic.code: all.codes.append([net.seat_of(m),m.magic.code])
	for it in k.items: all.items.append([it.visible,net.seat_of(it.holder) if it.holder else -1])
	for list in [all.seats,all.ghosts,all.bound,all.codes]: list.sort()
	return all
func places() -> Array:
	var out := []
	for s in 6: out.append(net.mage(s).position if net.here(net.mage(s)) else Vector3.ZERO)
	return out
func run():
	var args := OS.get_cmdline_user_args()
	host = args[0]=="host"
	size = int(args[1])
	var seconds := float(args[2])
	folder = args[3]
	if not host: number = int(args[5])
	dice.seed = int(args[4])*100+number
	print("SEED ",args[4])
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	game = current_scene
	game.title.play.emit()
	p = game.player
	net = game.pair
	# Grown up enough to meet everything.
	game.journal.rounds = 5
	game.open_fitting()
	var f = game.fitting
	f.open_net()
	if host:
		f.create()
		print("READY")
	else:
		if not await until(func():return f.found[0].visible,"the room is found"): return finish()
		f.enter_room(0)
		if not await until(func():return net.connected,"let in"): return finish()
	if not await until(func():return net.mages().size()==size,"all are here",40000): return finish()
	if number==size-1 and size>2 and not host:
		await storm(seconds*.4)
		if failed: return finish()
		net.stop()
		await delay(1200)
		game.open_fitting()
		f.open_net()
		if not await until(func():return f.found[0].visible,"the room is found again"): return finish()
		f.enter_room(0)
		if not await until(func():return net.connected,"let in again"): return finish()
		await storm(seconds*.6-4.)
	else: await storm(seconds)
	if failed: return finish()
	if host:
		if game.finished: game._restart()
		await delay(4500)
		# Nothing moves from here on: everybody looks at the same still picture.
		for what in [game,game.hunt,game.porter,game.thief,game.hugger,game.courtier,game.happenings,game.errand,game.kettle]: what.set_physics_process(false)
		for m in net.mages(): m.magic.set_physics_process(false)
		await delay(2500)
		store("host",{"view":view(),"places":places(),"met":met})
		await until(func():return range(1,size).all(func(i):return FileAccess.file_exists(folder.path_join("guest%d" % i))),"all have answered",20000)
		print("MET ",met)
		if seconds>=30.:
			for what in ["ghosts","errand","finished","new nights","dragged"]: check(met.get(what,0)>0,"the storm has seen: "+what)
	else:
		if not await until(func():return FileAccess.file_exists(folder.path_join("host")),"the host has looked",40000): return finish()
		await delay(300)
		var told: Dictionary = str_to_var(FileAccess.get_file_as_string(folder.path_join("host")))
		var mine := view()
		for part in told.view: check(told.view[part]==mine[part],"%s: %s and %s" % [part,told.view[part],mine[part]])
		var there := places()
		for s in 6: check(told.places[s].distance_to(there[s])<1.,"seat %d stands in one place, %.2f m" % [s,told.places[s].distance_to(there[s])])
		store("guest%d" % number,{"ok":not failed})
		await delay(500)
	finish()
func store(title: String, what: Dictionary):
	var at := folder.path_join(title)
	var file := FileAccess.open(at+".part",FileAccess.WRITE)
	file.store_string(var_to_str(what))
	file.close()
	DirAccess.rename_absolute(at+".part",at)
func finish():
	if not failed: print("PASS STORM ","HOST" if host else str(number))
	game.exit_walk(1 if failed else 0)
