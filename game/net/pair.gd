extends Node
## Two peers on a trusted LAN. Fixed-layout numeric datagrams only.
## Host owns pickup, physics, recipe, bell and finish. Clients own movement.
const Partner := preload("res://net/partner.gd")
const Woods := preload("res://world/woods.gd")
const Item := preload("res://items/ingredient.gd")
const PORT := 24731
const PROTOCOL := 73000
const BASE_SIZE := 43
const SPELL_SIZE := preload("res://magic/enchantment.gd").WIDTH
const HUNT_OFFSET := BASE_SIZE+2*SPELL_SIZE
const THIEF_OFFSET := HUNT_OFFSET+preload("res://threat/hunt.gd").WIDTH
const SHROOM_OFFSET := THIEF_OFFSET+preload("res://threat/thief.gd").WIDTH
const HUGGER_OFFSET := SHROOM_OFFSET+preload("res://threat/shriekers.gd").WIDTH
const MAP_OFFSET := HUGGER_OFFSET+preload("res://threat/hugger.gd").WIDTH
const EVENT_OFFSET := MAP_OFFSET+1
const ERRAND_OFFSET := EVENT_OFFSET+preload("res://world/happenings.gd").WIDTH
const SLEEP_OFFSET := ERRAND_OFFSET+preload("res://world/errand.gd").WIDTH
const TOTAL := SLEEP_OFFSET+preload("res://threat/sleepers.gd").WIDTH
const SNAPSHOT := 20
const POSE := 10
const LEAVE := 30
const ACTION := 40
const GUEST_SPAWN := Vector3(.91,.05,4.49)
enum Command { TAKE, PLACE, THROW, POUR, PASS, RECALL, RING, CAST, PEBBLE, RESCUE, WRIGGLE }
var peer: ENetMultiplayerPeer
var game
var friend := Partner.new()
var hosting := false
var connected := false
var remote := 0
var waiting := false
var ticker := 0.
var counter := 0
var latest := -1
var generation := 1
var timeout_at := 0
var limiter := 0
var room_ip := ""
var departed := 0
var active: bool:
	get: return peer!=null
var guest: bool:
	get: return active and not hosting

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	game = get_parent()
	add_child(friend)
	name = "Pair"

static func local_address(s: String) -> bool:
	if not s.is_valid_ip_address() or s.contains(":"): return false
	var oct := s.split(".")
	if oct.size()!=4: return false
	return oct[0]=="10" or s=="127.0.0.1" or (oct[0]=="192" and oct[1]=="168") or (oct[0]=="172" and int(oct[1])>=16 and int(oct[1])<=31)

static func addresses() -> PackedStringArray:
	var result := PackedStringArray()
	for ip in IP.get_local_addresses():
		if local_address(ip) and ip!="127.0.0.1": result.append(ip)
	result.sort()
	result.append("127.0.0.1")
	return result

func start(server: bool, ip: String) -> String:
	if active: return "Сначала выйди из текущей игры"
	if not local_address(ip): return "Введи локальный IPv4 ведущего"
	peer = ENetMultiplayerPeer.new()
	hosting = server
	room_ip = ip
	var err: Error
	if server:
		# Bind only to the interface explicitly chosen by the host.
		peer.set_bind_ip(ip)
		err = peer.create_server(PORT,1)
	else:
		err = peer.create_client(ip,PORT)
	if err!=OK:
		peer = null
		hosting = false
		return "Не удалось открыть комнату. Проверь адрес и порт." if server else "Не удалось подключиться"
	peer.peer_connected.connect(_arrived)
	# ENet still owns the connection while poll() emits this signal.
	# Close or replace the peer only after poll returns.
	departed = 0
	peer.peer_disconnected.connect(func(id: int): departed = id)
	waiting = not server
	timeout_at = Time.get_ticks_msec()+7500
	ticker = 0.
	counter = 0
	latest = -1
	generation = 1 if server else 0
	if server:
		game.fitting.apply()
		game.begin()
		refresh()
	return ""

func refresh() -> void:
	var line := ""
	if hosting:
		line = "Ведущий   ·   %d/2    %s" % [2 if connected else 1,room_ip]
	elif connected: line = "В гостях    ·    2/2"
	game.hud.session.text = line
	game.hud.session.visible = not line.is_empty()

func _arrived(id: int) -> void:
	remote = id
	latest = -1
	limiter = 0
	timeout_at = Time.get_ticks_msec()+7500
	if guest:
		game.player.reset_at(GUEST_SPAWN)
		game.player.rotation.y = 2.69
		# The selection is still on the fitting screen until the host replies.
		game.player.avatar.wand = game.fitting.allowed_wand()
		game.player.avatar.dress(game.fitting.style())
		game.player.avatar.wear(game.fitting.allowed())
		_send_pose(true)

func _gone(id: int) -> void:
	if not active or id!=remote: return
	if hosting:
		var lost = game.kettle.owned(friend)
		if lost: lost.respawn()
		# Nobody is left to revive the host.
		if game.player.ghost: game.player.falls = 1
		friend.forget()
		connected = false
		remote = 0
		refresh()
		game.hud.flash("Напарник вышел. Комната открыта",3.)
	else:
		stop("Связь с ведущим потеряна")

func stop(reason := "") -> void:
	if not active: return
	var was_waiting := waiting
	var old := peer
	peer = null
	if old.get_connection_status()!=MultiplayerPeer.CONNECTION_DISCONNECTED: old.close()
	remote = 0
	hosting = false
	waiting = false
	connected = false
	friend.forget()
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
		if not reason.is_empty(): game.hud.flash(reason+" · Одиночная игра",3.5)

func reset_round() -> void:
	if hosting: generation += 1
	if connected: _send_pose(true)

func _process(dt: float) -> void:
	if not active: return
	peer.poll()
	if departed!=0:
		var lost := departed
		departed = 0
		_gone(lost)
	if not active: return
	if guest and peer.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED:
		stop("Нет ответа. Сверь адрес с тем, что показан у ведущего.")
		return
	var now := Time.get_ticks_msec()
	if (waiting or remote!=0) and now>timeout_at:
		if guest:
			stop("Нет ответа. Сверь адрес с тем, что показан у ведущего.")
		else:
			peer.disconnect_peer(remote,true)
			_gone(remote)
		return
	for i in mini(96,peer.get_available_packet_count()):
		var sender := peer.get_packet_peer()
		var bytes := peer.get_packet()
		if sender!=remote or remote==0 or bytes.size()<12 or bytes.size()>TOTAL*4 or bytes.size()%4!=0: continue
		var msg := bytes.to_float32_array()
		if int(msg[0])!=PROTOCOL: continue
		var valid := true
		for n in msg:
			if not is_finite(n) or absf(n)>16000000.:
				valid = false
				break
		if not valid: continue
		if int(msg[1])==LEAVE:
			if hosting:
				peer.disconnect_peer(remote,true)
				_gone(remote)
			else: stop("Комната закрыта")
			return
		if hosting and msg[1]==ACTION and msg.size()==10 and connected:
			if now>=limiter and int(msg[2])==generation:
				limiter = now+60
				var cmd := int(msg[3])
				if cmd>=0 and cmd<=Command.WRIGGLE:
					var aim := Vector3(msg[5],msg[6],msg[7]).normalized()
					perform(friend,game.player,cmd,int(msg[4]),aim)
			continue
		if not ((hosting and msg.size()==16 and msg[1]==POSE) or (guest and msg.size()==TOTAL and msg[1]==SNAPSHOT)): continue
		if msg[2]<=latest: continue
		if absf(msg[3])>24. or absf(msg[4])>15. or msg[5]<-48. or msg[5]>15.: continue
		if hosting and connected and int(msg[15])!=generation: continue
		latest = int(msg[2])
		timeout_at = now+9000
		friend.receive(msg)
		if not connected:
			connected = true
			waiting = false
			if guest:
				game.kettle.replica = true
				game.fitting.apply()
			else:
				# Waiting for a friend in camp must not eat the shared night.
				if game.state==0 and game.kettle.done==0 and game.hunt.catches==0: game.elapsed = 0.
				_send_pose(true)
			refresh()
			game.hud.flash("Напарник в лесу   ·   G передать предмет",3.)
		if guest: _apply_world(msg)
	if not active or remote==0: return
	ticker += dt
	if ticker>=.05:
		ticker = 0.
		_send_pose(false)

func _send(msg: PackedFloat32Array, reliable: bool) -> void:
	if not active or remote==0 or peer.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED: return
	peer.set_target_peer(remote)
	peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	peer.put_packet(msg.to_byte_array())

func _send_pose(reliable: bool) -> void:
	var p = game.player
	counter += 1
	var look: Array = p.avatar.look
	var speed := Vector2(p.velocity.x,p.velocity.z).length() if p.accepts_input else 0.
	var d := PackedFloat32Array([PROTOCOL,SNAPSHOT if hosting else POSE,counter,
		p.position.x,p.position.y,p.position.z,p.rotation.y,speed,p.velocity.y,
		0 if p.is_on_floor() else 1,int(p.lit),look[0],look[1],look[2],look[3]+10*p.avatar.trinket+1000*p.avatar.wand,generation])
	if hosting:
		d.append_array(PackedFloat32Array([game.state,game.elapsed,game.kettle.done]))
		for it in game.kettle.items:
			var mode := 0
			if it.state==Item.State.IN_POT: mode = 3
			elif it.holder==p: mode = 1
			elif it.holder==friend: mode = 2
			elif it.stolen: mode = 5
			elif it.tossed: mode = 4
			d.append_array(PackedFloat32Array([mode,it.position.x,it.position.y,it.position.z,
				it.rotation.x,it.rotation.y,it.rotation.z,it.kind]))
		p.magic.append_to(d)
		friend.magic.append_to(d)
		game.hunt.append_to(d)
		game.thief.append_to(d)
		game.shriekers.append_to(d)
		game.hugger.append_to(d)
		d.append(Woods.index)
		game.happenings.append_to(d)
		game.errand.append_to(d)
		game.sleepers.append_to(d)
	_send(d,reliable)

func request(cmd: int, item: int, dir: Vector3) -> void:
	if hosting:
		perform(game.player,friend,cmd,item,dir)
	elif connected:
		if cmd==Command.PEBBLE and not game.player.ghost: game.deeds.pebbles += 1
		_send_pose(true)
		_send(PackedFloat32Array([PROTOCOL,ACTION,generation,cmd,item,dir.x,dir.y,dir.z,0,0]),true)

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
			if index>=0 and index<k.items.size():
				ok = k.take(actor,k.items[index])
		_:
			if it and it.kind==index:
				match cmd:
					Command.POUR: ok = k.add_to_pot(actor)
					Command.PASS:
						if connected and not other.ghost: ok = k.hand_over(actor,other)
						if ok: game.hud.flash("Предмет передан",1.7)
					Command.THROW,Command.PLACE:
						ok = k.toss(actor,aim,cmd==Command.THROW)
	if ok and actor==game.player: game.player.reached = .86
	if not ok and actor==game.player and cmd==Command.PASS: game.hud.flash("Подойди ближе к напарнику со свободными руками",2.)
	if connected: _send_pose(true)

func _apply_world(d: PackedFloat32Array) -> void:
	var k = game.kettle
	var p = game.player
	# The host chose the place. Growing it takes a moment, the link survives.
	game.travel(clampi(int(d[MAP_OFFSET]),0,Woods.Maps.LIST.size()-1))
	if generation!=int(d[15]):
		generation = int(d[15])
		game.begin()
		p.reset_at(GUEST_SPAWN)
		p.rotation.y = 2.69
		p.reset_physics_interpolation()
	friend.magic.sync(d,BASE_SIZE)
	p.magic.sync(d,BASE_SIZE+SPELL_SIZE)
	game.hunt.sync(d,HUNT_OFFSET)
	game.thief.sync(d,THIEF_OFFSET)
	game.shriekers.sync(d,SHROOM_OFFSET)
	game.hugger.sync(d,HUGGER_OFFSET)
	game.happenings.sync(d,EVENT_OFFSET)
	game.errand.sync(d,ERRAND_OFFSET)
	game.sleepers.sync(d,SLEEP_OFFSET)
	var count := 0
	var mine: Mesh
	var theirs: Mesh
	for i in 3:
		var off := 19+8*i
		var it = k.items[i]
		var mode := int(d[off])
		if mode==0:
			var home := Vector3(d[off+1],d[off+2],d[off+3])
			if it.state!=Item.State.FREE or it.tossed or not it.home.is_equal_approx(home):
				it.home = home
				it.respawn()
		elif mode==4:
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
		elif mode>=1 and mode<=3:
			it.hide()
			it.state = Item.State.IN_POT if mode==3 else Item.State.HELD
			it.holder = null
			if mode==1:
				it.holder = friend
				theirs = it.art.mesh
			elif mode==2:
				it.holder = p
				mine = it.art.mesh
			else: count += 1
	if mine!=p.carried:
		p.carry(mine)
		p.reached = .71
		if mine: k.chirp(1.)
	if theirs!=friend.held.mesh: friend.carry(theirs)
	if k.done!=count:
		k.done = count
		k.burst = 1.
		k.shine.visible = count>0
		k.brew.visible = count>0
		k.chirp(.79+.165*count)
		game.hud.flash("Отвар готов!" if count==3 else "В котле %d из 3"%count,2.)
	game.elapsed = d[17]
	if game.state==0 and (d[16]==1 or d[16]==2): game.ring_bell(friend)
	if not game.finished and d[16]>=2: game.finish_round(d[16]==3)
