extends SceneTree
## A room for six. Start one '-- host N' and N-1 '-- guest N K' processes, K
## from 1. With the word full one more guest knocks and is turned away.
const Woods := preload("res://world/woods.gd")
var game
var p
var k
var net
var host := false
var failed := false
var size := 6
var number := 0

func _initialize():
	call_deferred("run")

func check(ok: bool, label: String):
	if not ok:
		failed = true
		push_error("FAIL "+label)
	else: print("OK ",label)

func until(predicate: Callable, label: String, duration := 9000):
	var end := Time.get_ticks_msec()+duration
	while not predicate.call() and Time.get_ticks_msec()<end and not failed: await process_frame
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

## Everybody stands in a ring in the forest, in the order of the seats.
func place(seat: int) -> Vector3:
	return Vector3(1.4*cos(.9*seat),.05,-9.+1.4*sin(.9*seat))

func look_at_seat(seat: int):
	var to: Vector3 = net.mage(seat).position
	p.look_at(Vector3(to.x,p.position.y,to.z))
	p.view.rotation.x = 0.

func run():
	var args := OS.get_cmdline_user_args()
	host = args[0]=="host"
	size = int(args[1])
	if not host: number = int(args[2])
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	game = current_scene
	game.title.play.emit()
	p = game.player
	k = game.kettle
	net = game.pair
	p.set_physics_process(false)
	game.night = 17
	game.crowd = 0
	game.clingy = 0
	game.polite = 0
	game.eventful = 0
	game.errands = 0
	# A recipe with four parts and two wrong ones around it.
	game.cook = 2
	game.fate = 0
	game.open_fitting()
	var f = game.fitting
	f.open_net()
	if host:
		f.create()
		game.hunt.set_physics_process(false)
		print("READY")
		await until(func():return net.mages().size()==size,"everybody came",40000)
		print("SEATED")
	else:
		await until(func():return f.found[0].visible,"the room is found")
		print("FOUND ",f.found[0].text)
		f.enter_room(0)
		if number>=size:
			# One too many.
			await until(func():return not net.active and f.status.text=="В комнате уже шесть магов","the seventh hears why")
			finish()
			return
		await until(func():return net.connected,"let in")
		p.avatar.wear(net.me)
		await until(func():return net.mages().size()==size,"everybody is here",40000)
	check(game.hud.session.text.contains("%d/%d" % [size,net.SEATS]),"the corner counts mages")
	# The seat is the same mage everywhere: trinkets tell them apart.
	await until(func():return range(1,size).all(func(s):return s==net.me or net.mage(s).mage.trinket==s),"every seat wears its own trinket")
	p.reset_at(place(net.me))
	await until(func():return range(size).all(func(s):return net.mage(s).position.distance_to(place(s))<.3),"all stand in a ring")
	check(net.friends.filter(func(m):return m.visible).size()==size-1,"and are drawn")
	await delay(900)
	# Seat 1 looks at the last one and enchants nobody else.
	if net.me==1:
		look_at_seat(size-1)
		await delay(150)
		press(KEY_1,true)
	await until(func():return net.mage(size-1).magic.code==1,"the last one floats")
	check(range(size-1).all(func(s):return net.mage(s).magic.code==0),"only that one")
	await delay(300)
	if net.me==0: press(KEY_X,true)
	await until(func():return net.mage(size-1).magic.code==0,"and lands")
	# The mushroom goes to the nearest neighbour, seen by everybody.
	if host: k.items[0].claim(p)
	await until(func():return k.owned(net.mage(0))==k.items[0],"the host holds the mushroom")
	await delay(400)
	if host: press(KEY_G)
	await until(func():return k.owned(net.mage(1))==k.items[0],"seat 1 has it now")
	check((p.carried if net.me==1 else net.mage(1).held.mesh)==k.items[0].art.mesh,"in the right hand")
	await delay(400)
	# Nobody knows the recipe before the book was opened. A wrong part flies out
	# of the pot, and whoever poured it is told why.
	check(k.recipe==2 and not game.tome.known,"the recipe is the same, and still in the book")
	if host: k.items[0].respawn()
	if net.me==1: p.reset_at(Woods.FIRE+Vector3(0,.05,1.9))
	await until(func():return k.near_pot(net.mage(1)),"seat 1 is at the pot")
	await delay(300)
	if host:
		k.items[4].claim(net.mage(1))
		k.held_changed.emit(net.mage(1),k.items[4].art.mesh)
	await until(func():return k.owned(net.mage(1))==k.items[4],"with a wrong part")
	await delay(400)
	if net.me==1: press(KEY_E)
	await until(func():return k.items[4].state==0 and k.burst>.1,"the pot spits, everybody sees it")
	check((game.hud.notice.text==k.SPAT)==(net.me==1) and k.done==0,"and only the cook is told")
	await delay(700)
	if net.me==1: p.reset_at(place(1))
	await delay(500)
	# The listener drags seat 2, the host tears it away.
	var h = game.hunt
	if host:
		h.spot = h.routes.nearest(Vector2(place(2).x,place(2).z))*h.routes.STEP
		net.mage(2).bound = 6.
		h.mode = h.Mode.RETREAT
		h.memory = 60.
	await until(func():return h.captive()==net.mage(2),"everybody sees who is dragged")
	check(p.hauled==(net.me==2) or net.me!=2,"and only that one hangs")
	await delay(500)
	if host:
		p.position = net.mage(2).position+Vector3(0,0,1.3)
		check(game.can_rescue(),"the host is close enough")
		press(KEY_E)
	await until(func():return net.mage(2).bound==0.,"freed")
	await delay(400)
	# A ghost among the living does not end the night.
	if host: net.mage(1).falls = 3
	await until(func():return net.mage(1).ghost,"seat 1 is a ghost")
	check(net.ghosts().size()==1 and not game.finished,"the night goes on")
	await delay(400)
	if host:
		net.mage(1).falls = 0
		p.position = place(0)
		k.items[0].claim(p)
		for it in k.items.slice(0,k.need):
			it.holder = null
			it.state = it.State.IN_POT
			it.hide()
		k.done = k.need
		game.state = 1
	await until(func():return game.site.portal_open,"portal is open for all")
	await delay(300)
	# The task of a bigger company is longer, and the same for all.
	if host:
		game.errand.kind = 1
		game.errand.begin()
	var goals := clampi(2+ceili(size*.5),3,5)
	await until(func():return game.errand.open and game.errand.goals==goals and game.errand.marks.filter(func(m):return m.visible).size()==goals,"%d shards for %d mages" % [goals,size])
	await delay(300)
	if host:
		for i in goals: game.errand._complete(i,0.)
	await until(func():return game.errand.done==goals and not game.errand.blocks,"all of them found")
	# The last one dawdles, and nobody leaves without them.
	if net.me!=size-1: p.position = Woods.GATE+Vector3(.3*net.me-.7,.05,.5)
	if host:
		await until(func():return game.hud.tip.text.contains("%d из %d" % [size-1,size]) or size==2,"the host knows who is missing")
		check(not game.finished,"nobody is left behind")
		await delay(500)
	else: await delay(1500)
	if net.me==size-1: p.position = Woods.GATE+Vector3(0,.05,1.)
	await until(func():return game.state==2,"the whole team wins")
	check(game.chronicle.nights[-1].pair==size-1,"the diary knows how many")
	await delay(500)
	if host: game._restart()
	await until(func():return game.state==0 and k.done==0,"another night")
	await delay(600)
	# One guest leaves, the others stay together in their seats.
	if net.me==1:
		finish()
		return
	await until(func():return net.mages().size()==size-1,"one left")
	check(net.active and net.mage(size-1).position!=Vector3.ZERO and (net.me==1 or not net.mage(1).present),"the seat is free, the rest stay")
	check(game.hud.session.text.contains("%d/%d" % [size-1,net.SEATS]),"the corner counts again")
	await delay(900)
	if host:
		net.stop()
		check(not net.connected and net.mages().size()==1,"the host closed the room")
	else:
		await until(func():return not net.active,"the room is closed")
		check(net.me==0 and not net.connected and not k.replica and net.friends.all(func(m):return not m.visible),"back to a solo night")
	finish()

func finish():
	if not failed: print("PASS PARTY ","HOST" if host else number)
	game.exit_walk(1 if failed else 0)
