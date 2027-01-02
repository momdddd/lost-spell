extends Node
## Finds rooms in the home network without typing an address. The guest asks
## once a second on every own network, only an open room answers. Nothing is
## sent outside: both sides talk to private addresses only.
const PORT := 24732
const ASK := "LOST SPELL?"
const REPLY := "LOST SPELL!"
## A question is never shorter than the answer, so the room amplifies nothing.
const SIZE := 96
const EVERY := 1.
const FORGET := 3600
signal changed
var pair
var door: PacketPeerUDP
var ears: Array[PacketPeerUDP] = []
var number := 0
var tick := 0.
var seeking := false
## Room number -> {ip, protocol, mages, place, level, at}.
var rooms := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "Finder"

## The host listens for questions.
func open() -> void:
	shut()
	number = randi()%1000000
	door = PacketPeerUDP.new()
	# Without the door the room still works by address.
	if door.bind(PORT,"0.0.0.0")!=OK: door = null

func shut() -> void:
	if door: door.close()
	door = null

## The guest asks from every own address: a laptop often has virtual adapters.
func seek() -> void:
	rest()
	seeking = true
	tick = 0.
	for ip: String in pair.addresses():
		var ear := PacketPeerUDP.new()
		if ear.bind(0,ip)!=OK: continue
		ear.set_broadcast_enabled(true)
		ear.set_meta("ip",ip)
		ears.append(ear)

func rest() -> void:
	seeking = false
	for ear in ears: ear.close()
	ears.clear()
	if rooms.is_empty(): return
	rooms.clear()
	changed.emit()

func _ask() -> void:
	var line := ASK.to_utf8_buffer()
	line.resize(SIZE)
	for ear in ears:
		var ip: String = ear.get_meta("ip")
		var to := ["127.0.0.1"] if ip=="127.0.0.1" else ["255.255.255.255",ip.get_slice(".",0)+"."+ip.get_slice(".",1)+"."+ip.get_slice(".",2)+".255"]
		for at: String in to:
			ear.set_dest_address(at,PORT)
			ear.put_packet(line)

func answer() -> String:
	return "|".join([REPLY,pair.PROTOCOL,number,pair.room_ip,pair.mages().size(),pair.game.Woods.index,pair.game.level])

func _process(dt: float) -> void:
	if door:
		for i in mini(24,door.get_available_packet_count()):
			var line := door.get_packet()
			var who := door.get_packet_ip()
			if line.size()!=SIZE or not pair.local_address(who): continue
			if line.slice(0,ASK.length()).get_string_from_ascii()!=ASK: continue
			# A room for this computer only is nobody else's business.
			if pair.room_ip=="127.0.0.1" and who!="127.0.0.1": continue
			door.set_dest_address(who,door.get_packet_port())
			door.put_packet(answer().to_utf8_buffer())
	if not seeking: return
	tick -= dt
	if tick<=0.:
		tick = EVERY
		_ask()
	var news := false
	for ear in ears:
		for i in mini(24,ear.get_available_packet_count()):
			var line := ear.get_packet()
			if line.size()<=SIZE: news = hear(line.get_string_from_utf8(),ear.get_packet_ip()) or news
	var now := Time.get_ticks_msec()
	for key in rooms.keys():
		if now-rooms[key].at>FORGET:
			rooms.erase(key)
			news = true
	if news: changed.emit()

## Everything here came from the network: only known words and small numbers
## are kept. Returns true when the list looks different.
func hear(line: String, from: String) -> bool:
	var p := line.split("|")
	if p.size()!=7 or p[0]!=REPLY or not pair.local_address(from): return false
	for i in [1,2,4,5,6]:
		if not p[i].is_valid_int() or p[i].length()>9: return false
	# An open room is reached where it answered, a narrow one where it listens.
	var ip := from if p[3]=="*" else p[3]
	if not pair.local_address(ip): return false
	var key := int(p[2])
	var old: Dictionary = rooms.get(key,{})
	if old.is_empty() and rooms.size()>=8: return false
	# One room seen through two adapters: keep the better road while it answers.
	if not old.is_empty() and old.ip!=ip and pair.rank(old.ip)<=pair.rank(ip): return false
	var fresh := {"ip":ip,"protocol":int(p[1]),"mages":clampi(int(p[4]),1,pair.SEATS),"place":clampi(int(p[5]),0,pair.game.Maps.LIST.size()-1),"level":clampi(int(p[6]),0,pair.game.Difficulty.LEVELS.size()-1),"at":Time.get_ticks_msec()}
	rooms[key] = fresh
	if old.is_empty(): return true
	for word in ["ip","protocol","mages","place","level"]:
		if old[word]!=fresh[word]: return true
	return false

## Nearest networks first, always in the same order.
func list() -> Array:
	var all := rooms.values()
	all.sort_custom(func(a,b): return pair.rank(a.ip)<pair.rank(b.ip) or pair.rank(a.ip)==pair.rank(b.ip) and a.ip<b.ip)
	return all
