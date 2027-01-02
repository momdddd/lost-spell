extends Node
## Up to six peers on a trusted LAN. Fixed-layout numeric datagrams only.
## Host owns pickup, physics, recipe, bell and finish. Clients own movement.
## Everybody has a seat: 0 is the host, 1-5 are guests. A seat means the same
## mage on every computer, friends[] is the local list without the own mage.
const Partner := preload("res://net/partner.gd")
const Woods := preload("res://world/woods.gd")
const Item := preload("res://items/ingredient.gd")
const PORT := 24731
const PROTOCOL := 83000
const SEATS := 6
## Pose numbers of one mage: position, turn, speed, rise, flying, lamp, look. The last
## number holds the dye, the trinket, the staff and the gesture one over another.
const POSE_SIZE := 12
const SPELL_SIZE := preload("res://magic/enchantment.gd").WIDTH
## Present, pose, seconds in the claws, catches, magic.
const SEAT_SIZE := 1+POSE_SIZE+2+SPELL_SIZE
## Header, state, clock, recipe and three items.
const BASE_SIZE := 8+6*8
const HUNT_OFFSET := BASE_SIZE+SEATS*SEAT_SIZE
const THIEF_OFFSET := HUNT_OFFSET+preload("res://threat/hunt.gd").WIDTH
const SHROOM_OFFSET := THIEF_OFFSET+preload("res://threat/thief.gd").WIDTH
const HUGGER_OFFSET := SHROOM_OFFSET+preload("res://threat/shriekers.gd").WIDTH
const MAP_OFFSET := HUGGER_OFFSET+preload("res://threat/hugger.gd").WIDTH
const EVENT_OFFSET := MAP_OFFSET+1
const ERRAND_OFFSET := EVENT_OFFSET+preload("res://world/happenings.gd").WIDTH
const SLEEP_OFFSET := ERRAND_OFFSET+preload("res://world/errand.gd").WIDTH
const COURT_OFFSET := SLEEP_OFFSET+preload("res://threat/sleepers.gd").WIDTH
const LUG_OFFSET := COURT_OFFSET+preload("res://threat/courtier.gd").WIDTH
const MARVEL_OFFSET := LUG_OFFSET+preload("res://world/porter.gd").WIDTH
const TOTAL := MARVEL_OFFSET+preload("res://world/marvels.gd").WIDTH
const SNAPSHOT := 20
const POSE := 10
const LEAVE := 30
const ACTION := 40
## Around the fire, one place for every guest seat.
const SPAWNS := [Vector3(.91,.05,4.49),Vector3(-.95,.05,4.5),Vector3(1.85,.05,3.9),Vector3(-1.9,.05,3.85),Vector3(1.15,.05,5.7)]
enum Command { TAKE, PLACE, THROW, POUR, PASS, RECALL, RING, CAST, PEBBLE, RESCUE, WRIGGLE, LUG, LOB, HOP, MARVEL }
## Why the host says goodbye.
enum Bye { CLOSED, FULL, VERSION }
const BYES := ["Комната закрыта","В комнате уже шесть магов","У ведущего другая версия игры. Поставьте одинаковые."]
const ANY := "*"

class Guest:
	var seat := 0
	var latest := -1
	var limiter := 0
	var timeout := 0

var peer: ENetMultiplayerPeer
var game
var finder := preload("res://net/finder.gd").new()
var friends: Array[Partner] = []
## The own seat.
var me := 0
## Host only: connection id -> Guest.
var guests := {}
## Host only: refused connections and when to hang up.
var refused := {}
## Whoever matters right now: the nearest mage in the room.
var friend: Partner:
	get:
		var best := friends[0]
		var near := INF
		for f in friends:
			if not f.present: continue
			var d: float = f.position.distance_squared_to(game.player.position)
			if d<near:
				near = d
				best = f
		return best
var hosting := false
## Is anybody else here? Tests seat the first friend by hand.
var connected: bool:
	get:
		for f in friends:
			if f.present: return true
		return false
	set(on): friends[0].present = on
var waiting := false
var ticker := 0.
var counter := 0
var latest := -1
var generation := 1
var timeout_at := 0
var room_ip := ""
var departed: Array[int] = []
var active: bool:
	get: return peer!=null
var guest: bool:
	get: return active and not hosting

func _init() -> void:
	for i in SEATS-1: friends.append(Partner.new())

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	game = get_parent()
	for f in friends: add_child(f)
	finder.pair = self
	add_child(finder)
	name = "Pair"

## Who sits there? The same seat is the same mage on every computer.
func mage(seat: int) -> Node3D:
	if seat==me: return game.player
	return friends[clampi(seat-(1 if seat>me else 0),0,SEATS-2)]

func seat_of(who: Node3D) -> int:
	if who==game.player: return me
	var i := friends.find(who)
	return i+(1 if i>=me else 0)

func here(who: Node3D) -> bool:
	return who==game.player or who.present

func crew() -> Array:
	return friends.filter(func(f): return f.present)

func mages() -> Array:
	var all: Array = [game.player]
	for f in friends:
		if f.present: all.append(f)
	return all

func _others(actor: Node3D) -> Array:
	return mages().filter(func(m): return m!=actor)

static func _nearest(actor: Node3D, all: Array) -> Node3D:
	var best: Node3D = null
	for m in all:
		if best==null or actor.position.distance_squared_to(m.position)<actor.position.distance_squared_to(best.position): best = m
	return best

## The nearest mage in the claws or in a hug, or null.
func needy(actor: Node3D) -> Node3D:
	return _nearest(actor,_others(actor).filter(func(m): return m.bound>0. or m.hugged))

## The nearest enchanted mage, or null.
func cursed(actor: Node3D) -> Node3D:
	return _nearest(actor,_others(actor).filter(func(m): return m.magic.code!=0))

func ghosts() -> Array:
	return mages().filter(func(m): return m.ghost)

## The one who has just cast a push: the longest wait among the others.
func thrower() -> Node3D:
	var best: Node3D = friend
	for f in crew():
		if f.magic.cooldown[5]>best.magic.cooldown[5]: best = f
	return best

## Whom does this command mean? The one the actor looks at, among those it can help.
func pick(actor: Node3D, cmd: int, index: int, aim: Vector3) -> Node3D:
	var all := _others(actor)
	if all.is_empty(): return friends[0]
	var slots: int = preload("res://magic/enchantment.gd").SLOTS
	var fits := func(_m): return true
	var aimed := false
	match cmd:
		Command.LUG: fits = func(m): return game.porter.can(actor,m)
		Command.RESCUE: fits = func(m): return m.bound>0. or m.hugged
		Command.PASS: fits = func(m): return not m.ghost and game.kettle.owned(m)==null and not game.porter.busy(m)
		Command.CAST:
			var number := index%slots
			aimed = number!=0
			if number==0: fits = func(m): return m.magic.code!=0
			elif number==preload("res://magic/enchantment.gd").REVIVE: fits = func(m): return m.ghost
			else: fits = func(m): return not m.ghost
	var some := all.filter(fits)
	if some.is_empty(): some = all
	if not aimed: return _nearest(actor,some)
	var best: Node3D = some[0]
	var score := -INF
	for m in some:
		var to: Vector3 = m.position-actor.position
		# Two in one line: the nearer one.
		var s := to.normalized().dot(aim)-.004*to.length() if to.length()<=8. else -1.-to.length()
		if s>score:
			score = s
			best = m
	return best

static func local_address(s: String) -> bool:
	if not s.is_valid_ip_address() or s.contains(":"): return false
	var oct := s.split(".")
	if oct.size()!=4: return false
	return oct[0]=="10" or s=="127.0.0.1" or (oct[0]=="192" and oct[1]=="168") or (oct[0]=="172" and int(oct[1])>=16 and int(oct[1])<=31)

## Home routers first, virtual adapters and this computer last.
static func rank(ip: String) -> int:
	if ip.begins_with("192.168.56.") or ip.begins_with("192.168.99."): return 3
	if ip.begins_with("192.168."): return 0
	if ip.begins_with("10."): return 1
	if ip.begins_with("172."): return 2
	return 4

static func addresses() -> PackedStringArray:
	var result := []
	for ip in IP.get_local_addresses():
		if local_address(ip) and ip!="127.0.0.1" and ip not in result: result.append(ip)
	result.sort_custom(func(a,b): return rank(a)<rank(b) or rank(a)==rank(b) and a<b)
	result.append("127.0.0.1")
	return PackedStringArray(result)

func start(server: bool, ip: String) -> String:
	if active: return "Сначала выйди из текущей игры"
	if not local_address(ip) and not (server and ip==ANY): return "Впиши адрес с экрана ведущего, например 192.168.1.5"
	peer = ENetMultiplayerPeer.new()
	hosting = server
	room_ip = ip
	var err: Error
	if server:
		# A chosen address opens one network. Any opens all of them, strangers
		# from outside are refused in _arrived.
		peer.set_bind_ip(ip)
		# One more than there are seats, to say that the room is full.
		err = peer.create_server(PORT,SEATS)
	else:
		err = peer.create_client(ip,PORT)
	if err!=OK:
		peer = null
		hosting = false
		return "Не удалось открыть комнату. Проверь адрес и порт." if server else "Не удалось подключиться"
	peer.peer_connected.connect(_arrived)
	# ENet still owns the connection while poll() emits this signal.
	# Close or replace the peer only after poll returns.
	departed.clear()
	guests.clear()
	refused.clear()
	me = 0
	peer.peer_disconnected.connect(func(id: int): departed.append(id))
	waiting = not server
	timeout_at = Time.get_ticks_msec()+7500
	ticker = 0.
	counter = 0
	latest = -1
	generation = 1 if server else 0
	finder.rest()
	if server:
		finder.open()
		game.fitting.apply()
		game.begin()
		refresh()
	return ""

func refresh() -> void:
	var line := ""
	if hosting:
		line = tr("Ведущий   ·   %d/%d    %s") % [mages().size(),SEATS,addresses()[0] if room_ip==ANY else room_ip]
	elif connected: line = tr("В гостях    ·    %d/%d") % [mages().size(),SEATS]
	game.hud.session.text = line
	game.hud.session.visible = not line.is_empty()

static func from_home(ip: String) -> bool:
	return local_address(ip.trim_prefix("::ffff:"))

func _arrived(id: int) -> void:
	if hosting:
		if not from_home(peer.get_peer(id).get_remote_address()):
			refused[id] = 0
			return
		var g := Guest.new()
		var taken := guests.values().map(func(other): return other.seat)
		for seat in range(1,SEATS):
			if seat not in taken:
				g.seat = seat
				break
		if g.seat==0:
			_refuse(id,Bye.FULL)
			return
		g.timeout = Time.get_ticks_msec()+7500
		guests[id] = g
		return
	latest = -1
	timeout_at = Time.get_ticks_msec()+7500
	game.player.reset_at(SPAWNS[0])
	game.player.rotation.y = 2.69
	# The selection is still on the fitting screen until the host replies.
	game.player.avatar.wand = game.fitting.allowed_wand()
	game.player.avatar.dress(game.fitting.style())
	game.player.avatar.wear(game.fitting.allowed())
	_send_pose(true)

## Tell why, then give the message a moment to arrive.
func _refuse(id: int, why: Bye) -> void:
	_send_to(id,PackedFloat32Array([PROTOCOL,LEAVE,why]),true)
	refused[id] = Time.get_ticks_msec()+1500

func _gone(id: int) -> void:
	if not active: return
	if not hosting:
		if id==1: stop("Связь с ведущим потеряна")
		return
	refused.erase(id)
	if not guests.has(id): return
	var f: Partner = mage(guests[id].seat)
	guests.erase(id)
	if not f.present: return
	var lost = game.kettle.owned(f)
	if lost: lost.respawn()
	game.porter.leave(f)
	f.forget()
	# Nobody is left to revive the host.
	if ghosts().size()==mages().size(): game.player.falls = 1
	refresh()
	game.hud.flash("Напарник вышел. Комната открыта",3.)
	if connected: _send_pose(true)

func stop(reason := "") -> void:
	if not active: return
	var was_waiting := waiting
	var old := peer
	peer = null
	if old.get_connection_status()!=MultiplayerPeer.CONNECTION_DISCONNECTED: old.close()
	hosting = false
	waiting = false
	guests.clear()
	refused.clear()
	finder.shut()
	for f in friends: f.forget()
	me = 0
	game.kettle.replica = false
	refresh()
	if game.closing: return
	if was_waiting:
		game.fitting.set_status(reason,false)
	else:
		game.fitting.hide()
		game.fitting.set_process(false)
		game.fitting.stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
		game.begin()
		if not reason.is_empty(): game.hud.flash(tr(reason)+tr(" · Одиночная игра"),3.5)

func reset_round() -> void:
	if hosting: generation += 1
	if connected: _send_pose(true)

func _process(dt: float) -> void:
	if not active: return
	peer.poll()
	while active and not departed.is_empty(): _gone(departed.pop_front())
	if not active: return
	if guest and peer.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED:
		stop(_silence())
		return
	var now := Time.get_ticks_msec()
	if guest and now>timeout_at:
		stop(_silence())
		return
	for id: int in refused.keys():
		if now<refused[id]: continue
		refused.erase(id)
		peer.disconnect_peer(id,true)
	for id: int in guests.keys():
		if now<=guests[id].timeout: continue
		peer.disconnect_peer(id,true)
		_gone(id)
	for i in mini(256,peer.get_available_packet_count()):
		var sender := peer.get_packet_peer()
		var bytes := peer.get_packet()
		if bytes.size()<12 or bytes.size()>TOTAL*4 or bytes.size()%4!=0: continue
		if hosting and not guests.has(sender) or guest and sender!=1: continue
		var msg := bytes.to_float32_array()
		var valid := true
		for n in msg:
			if not is_finite(n) or absf(n)>16000000.:
				valid = false
				break
		if not valid: continue
		if int(msg[0])!=PROTOCOL:
			if hosting:
				guests.erase(sender)
				_refuse(sender,Bye.VERSION)
			elif waiting:
				stop(BYES[Bye.VERSION])
				return
			continue
		if hosting: _from_guest(sender,msg,now)
		elif int(msg[1])==LEAVE:
			stop(BYES[clampi(int(msg[2]),0,BYES.size()-1)])
			return
		elif msg.size()==TOTAL and msg[1]==SNAPSHOT: _from_host(msg,now)
		if not active: return
	ticker += dt
	if ticker>=.05:
		ticker = 0.
		_send_pose(false)

func _silence() -> String:
	if not waiting: return "Связь с ведущим потеряна"
	if room_ip=="127.0.0.1": return "На этом компьютере комнаты нет. Для игры с другом впиши адрес с его экрана."
	return tr("%s не отвечает. Одна ли у вас сеть? На компьютере ведущего разреши игре доступ в брандмауэре Windows.") % room_ip

static func _pose_ok(d: PackedFloat32Array, at: int) -> bool:
	return absf(d[at])<=46. and absf(d[at+1])<=15. and d[at+2]>=-92. and d[at+2]<=15.

func _from_guest(id: int, msg: PackedFloat32Array, now: int) -> void:
	var g: Guest = guests[id]
	var f: Partner = mage(g.seat)
	if msg[1]==ACTION and msg.size()==10 and f.present:
		# Taps against the teeth come fast, hunt.gd has its own measure for them.
		var tap: bool = int(msg[3])==Command.WRIGGLE
		if (now<g.limiter and not tap) or int(msg[2])!=generation: return
		if not tap: g.limiter = now+60
		var cmd := int(msg[3])
		if cmd<0 or cmd>Command.MARVEL: return
		var aim := Vector3(msg[5],msg[6],msg[7]).normalized()
		# The guest names whom it means. A wrong name falls back to a guess.
		var seat := int(msg[8])
		var other := mage(seat) if seat>=0 and seat<SEATS and seat!=g.seat else null
		if other==null or not here(other): other = pick(f,cmd,int(msg[4]),aim)
		perform(f,other,cmd,int(msg[4]),aim)
		return
	if msg[1]!=POSE or msg.size()!=16: return
	if msg[2]<=g.latest or not _pose_ok(msg,3): return
	if f.present and int(msg[15])!=generation: return
	g.latest = int(msg[2])
	g.timeout = now+9000
	f.receive(msg)
	if f.present: return
	f.present = true
	# Waiting for a friend in camp must not eat the shared night.
	if game.state==0 and game.kettle.done==0 and game.hunt.catches==0: game.elapsed = 0.
	_send_pose(true)
	refresh()
	game.hud.flash("Напарник в лесу   ·   G передать предмет",3.)

func _from_host(msg: PackedFloat32Array, now: int) -> void:
	if msg[2]<=latest: return
	var seat := int(msg[4])
	if seat<1 or seat>=SEATS: return
	latest = int(msg[2])
	timeout_at = now+9000
	me = seat
	var count := mages().size()
	if waiting:
		waiting = false
		game.kettle.replica = true
		game.fitting.apply()
		game.hud.flash("Напарник в лесу   ·   G передать предмет",3.)
	for s in SEATS:
		if s==me: continue
		var f: Partner = mage(s)
		var at := BASE_SIZE+s*SEAT_SIZE
		if msg[at]<.5:
			if f.present: f.forget()
			continue
		if not _pose_ok(msg,at+1): continue
		var pose := PackedFloat32Array([0,0,0])
		pose.append_array(msg.slice(at+1,at+1+POSE_SIZE))
		f.receive(pose)
		f.present = true
	_apply_world(msg)
	if not active: return
	var size := mages().size()
	if size==count: return
	refresh()
	if count>1: game.hud.flash(tr("Пришёл ещё один маг. Вас %d") % size if size>count else tr("Один маг вышел. Вас %d") % size,2.5)

func _send_to(id: int, msg: PackedFloat32Array, reliable: bool) -> void:
	if not active or peer.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED: return
	peer.set_target_peer(id)
	peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	peer.put_packet(msg.to_byte_array())

func _own_pose() -> PackedFloat32Array:
	var p = game.player
	var look: Array = p.avatar.look
	var speed := Vector2(p.velocity.x,p.velocity.z).length() if p.accepts_input else 0.
	return PackedFloat32Array([p.position.x,p.position.y,p.position.z,p.rotation.y,speed,p.velocity.y,
		0 if p.is_on_floor() else 1,int(p.lit),look[0],look[1],look[2],look[3]+10*p.avatar.trinket+1000*p.avatar.wand+100000*p.gesture])

func _send_pose(reliable: bool) -> void:
	if not active or hosting and guests.is_empty(): return
	counter += 1
	if not hosting:
		var d := PackedFloat32Array([PROTOCOL,POSE,counter])
		d.append_array(_own_pose())
		d.append(generation)
		_send_to(1,d,reliable)
		return
	var d := snapshot()
	for id: int in guests:
		if not mage(guests[id].seat).present: continue
		d[4] = guests[id].seat
		_send_to(id,d,reliable)

func snapshot() -> PackedFloat32Array:
	var d := PackedFloat32Array([PROTOCOL,SNAPSHOT,counter,generation,0,game.state,game.elapsed,game.kettle.done+10*game.kettle.recipe])
	for it in game.kettle.items:
		var mode := 0
		if it.state==Item.State.IN_POT: mode = 3
		elif it.state==Item.State.ABSENT: mode = 6
		elif it.stolen: mode = 5
		elif it.holder: mode = 10+seat_of(it.holder)
		elif it.tossed: mode = 4
		d.append_array(PackedFloat32Array([mode,it.position.x,it.position.y,it.position.z,
			it.rotation.x,it.rotation.y,it.rotation.z,it.sort]))
	for seat in SEATS:
		var m := mage(seat)
		d.append(int(here(m)))
		d.append_array(_own_pose() if m==game.player else m.pose)
		d.append_array(PackedFloat32Array([m.bound,m.falls]))
		m.magic.append_to(d)
	game.hunt.append_to(d)
	game.thief.append_to(d)
	game.shriekers.append_to(d)
	game.hugger.append_to(d)
	# The map and, behind it, the number of the day.
	d.append(Woods.index+10*game.day)
	game.happenings.append_to(d)
	game.errand.append_to(d)
	game.sleepers.append_to(d)
	game.courtier.append_to(d)
	game.porter.append_to(d)
	game.marvels.append_to(d)
	return d

func request(cmd: int, item: int, dir: Vector3) -> void:
	var other := pick(game.player,cmd,item,dir)
	if hosting:
		perform(game.player,other,cmd,item,dir)
	elif connected:
		if cmd==Command.PEBBLE and not game.player.ghost: game.deeds.pebbles += 1
		_send_pose(true)
		_send_to(1,PackedFloat32Array([PROTOCOL,ACTION,generation,cmd,item,dir.x,dir.y,dir.z,seat_of(other),0]),true)

func perform(actor: Node3D, other: Node3D, cmd: int, index: int, aim: Vector3) -> void:
	if cmd==Command.WRIGGLE:
		game.hunt.wriggle(actor)
		return
	if actor.bound>0. or (actor.ghost and cmd!=Command.PEBBLE): return
	var k = game.kettle
	var it = k.owned(actor)
	var ok := false
	match cmd:
		Command.PEBBLE:
			ok = game.hunt.boo(actor) if actor.ghost else game.hunt.pebble(actor,aim)
		Command.LUG: ok = game.porter.lift(actor,other)
		Command.LOB: ok = game.porter.lob(actor,index==1)
		Command.MARVEL: ok = game.marvels.use(actor)
		Command.HOP: ok = game.porter.hop(actor)
		Command.RESCUE:
			ok = game.hugger.peel(actor,other) or game.hunt.rescue(actor,other)
		Command.CAST:
			var slots: int = preload("res://magic/enchantment.gd").SLOTS
			if index>=0 and index<2*slots and (connected or index<slots):
				if game.spell_error(actor,other,index,aim).is_empty():
					game.perform_cast(actor,other,index,aim)
					ok = true
		Command.RING:
			if game.state==0 and actor.position.distance_to(Woods.BELL)<=2.7 and not game.errand.blocks:
				game.ring_bell(actor)
				ok = true
		Command.RECALL:
			k.recall()
			ok = true
		Command.TAKE:
			if index>=0 and index<k.items.size() and game.porter.burden(actor)==null and game.porter.carrier(actor)==null:
				ok = k.take(actor,k.items[index])
		_:
			if it and it.kind==index:
				match cmd:
					Command.POUR: ok = k.add_to_pot(actor)
					Command.PASS:
						if connected and not other.ghost and not game.porter.busy(other): ok = k.hand_over(actor,other)
						if ok and game.player in [actor,other]: game.hud.flash("Предмет передан",1.7)
					Command.THROW,Command.PLACE:
						ok = k.toss(actor,aim,cmd==Command.THROW)
	if ok and actor==game.player: game.player.reached = .86
	if not ok and actor==game.player and cmd==Command.PASS: game.hud.flash("Подойди ближе к напарнику со свободными руками",2.)
	if connected: _send_pose(true)

func _apply_world(d: PackedFloat32Array) -> void:
	var k = game.kettle
	var p = game.player
	# The host chose the place. Growing it takes a moment, the link survives.
	game.day = clampi(int(d[MAP_OFFSET]),0,10000000)/10
	game.travel(clampi(int(d[MAP_OFFSET])%10,0,Woods.Maps.LIST.size()-1))
	if generation!=int(d[3]):
		generation = int(d[3])
		game.begin()
		p.reset_at(SPAWNS[me-1])
		p.rotation.y = 2.69
		p.reset_physics_interpolation()
	# The own mage last: a push looks for the friend who has just cast it.
	for i in range(1,SEATS+1):
		var seat := (me+i)%SEATS
		var m := mage(seat)
		if not here(m): continue
		var at := BASE_SIZE+seat*SEAT_SIZE+1+POSE_SIZE
		m.magic.sync(d,at+2)
		m.bound = clampf(d[at],0.,12.)
		m.falls = clampi(int(d[at+1]),0,3)
	game.hunt.sync(d,HUNT_OFFSET)
	game.thief.sync(d,THIEF_OFFSET)
	game.shriekers.sync(d,SHROOM_OFFSET)
	game.hugger.sync(d,HUGGER_OFFSET)
	game.happenings.sync(d,EVENT_OFFSET)
	game.errand.sync(d,ERRAND_OFFSET)
	game.sleepers.sync(d,SLEEP_OFFSET)
	game.courtier.sync(d,COURT_OFFSET)
	game.porter.sync(d,LUG_OFFSET)
	game.marvels.sync(d,MARVEL_OFFSET)
	var count := 0
	var hands := {}
	k.recipe = clampi(int(d[7])/10,0,k.Recipes.LIST.size()-1)
	for i: int in k.SLOTS:
		var off := 8+8*i
		var it = k.items[i]
		var mode := int(d[off])
		it.become(clampi(int(d[off+7]),0,Item.NAMES.size()-1))
		if mode==6:
			if it.state!=Item.State.ABSENT: it.vanish()
			continue
		if mode==0:
			var home := Vector3(d[off+1],d[off+2],d[off+3])
			if it.state!=Item.State.FREE or it.tossed or not it.home.is_equal_approx(home):
				it.home = home
				it.respawn()
		elif mode==4:
			# It was in somebody's hands and the cauldron did not want it.
			if it.holder and not k.wanted(it) and k.near_pot(it.holder) and d[off+2]>k.POT.y+.5 and Vector2(d[off+1]-k.POT.x,d[off+3]-k.POT.z).length()<1.1:
				k.belch()
				if it.holder==p: game.hud.flash(k.SPAT,3.)
			var pos := Vector3(d[off+1],d[off+2],d[off+3])
			it.freeze = true
			it.position = pos
			it.rotation = Vector3(d[off+4],d[off+5],d[off+6])
			it.tossed = true
			it.stolen = false
			it.state = Item.State.FREE
			it.holder = null
			it.show()
		elif mode==5:
			it.hide()
			it.state = Item.State.HELD
			it.holder = null
			it.stolen = true
			it.position = Vector3(d[off+1],d[off+2],d[off+3])
		elif mode==3 or mode>=10 and mode<10+SEATS:
			it.hide()
			it.state = Item.State.IN_POT if mode==3 else Item.State.HELD
			it.holder = null
			if mode==3: count += 1
			else:
				it.holder = mage(mode-10)
				hands[it.holder] = it.art.mesh
	for m in mages():
		var mesh: Mesh = hands.get(m)
		if m!=p:
			if mesh!=m.held.mesh: m.carry(mesh)
		elif mesh!=p.carried:
			p.carry(mesh)
			p.reached = .71
			for it in k.items:
				if it.holder==p: game.audio.say("pluck",k.pluck_pitch(it.sort))
	if k.done!=count:
		k.done = count
		k.burst = 1.
		k.shine.visible = count>0
		k.brew.visible = count>0
		if count: game.audio.say("brewed" if k.completed else "drop",1. if k.completed else .84+.14*count)
		game.hud.flash(tr("Отвар готов!")+"   "+tr(k.Recipes.LIST[k.recipe].gift) if k.completed else tr("В котле %d из %d") % [count,k.need],4. if k.completed else 2.)
	game.elapsed = d[6]
	if game.state==0 and (d[5]==1 or d[5]==2): game.ring_bell(friend)
	if not game.finished and d[5]>=2: game.finish_round(d[5]==3)
