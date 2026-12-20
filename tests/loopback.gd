extends SceneTree
## Проверка транспорта ENet только на этом компьютере.
## Сервер выбирает свободный порт. Два клиента подтверждают разные пакеты.
var server := ENetMultiplayerPeer.new()
var clients: Array[ENetMultiplayerPeer] = []
var replies := {}
var sent := {}
var deadline := 0

func _initialize():
	server.set_bind_ip("127.0.0.1")
	if server.create_server(0, 2) != OK:
		finish(false)
		return
	var port := server.host.get_local_port()
	for i in range(2):
		var peer := ENetMultiplayerPeer.new()
		peer.set_bind_ip("127.0.0.1")
		if peer.create_client("127.0.0.1",port) != OK:
			finish(false)
			return
		clients.append(peer)
	deadline = Time.get_ticks_msec() + 5000

func _process(_dt: float) -> bool:
	if Time.get_ticks_msec() > deadline:
		finish(false)
		return true
	server.poll()
	while server.get_available_packet_count():
		var source := server.get_packet_peer()
		var packet := server.get_packet()
		server.set_target_peer(source)
		server.put_packet(packet)
	for peer in clients:
		peer.poll()
		if peer.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED: continue
		var id := peer.get_unique_id()
		if not sent.has(id):
			peer.set_target_peer(1)
			peer.put_packet(("test_"+str(id)).to_utf8_buffer())
			sent[id] = true
		while peer.get_available_packet_count():
			var sender := peer.get_packet_peer()
			if peer.get_packet().get_string_from_utf8()=="test_"+str(id) and sender==1:
				replies[id] = true
	if replies.size()==2:
		finish(true)
		return true
	return false

func finish(ok: bool):
	for c in clients: c.close()
	server.close()
	print("PASS ENet 2/2" if ok else "FAIL ENet")
	quit(0 if ok else 1)
