extends SceneTree
## Run two separate Godot processes, giving one '-- host' and one '-- guest'.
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

func press(code: Key):
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		Input.parse_input_event(key)
		Input.flush_buffered_events()

func run():
	host=OS.get_cmdline_user_args().has("host")
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	game=current_scene
	p=game.player
	k=game.kettle
	net=game.pair
	p.set_physics_process(false)
	var f=game.fitting
	f.refresh([0,1,1,0] if host else [2,2,2,1])
	f.open_net()
	if host:
		f.local.select(f.local.item_count-1)
		f.create()
		check(net.hosting and not paused,"host listening")
		if net.hosting: press(KEY_E)
		print("READY")
	else:
		f.ip.text="127.0.0.1"
		f.join()
	await until(func():return net.connected and net.friend.visible,"two processes connected",9500)
	if failed:
		game.exit_walk(1)
		return
	check(net.friend.mage.look[0]==(2 if host else 0),"appearance")
	if OS.get_cmdline_user_args().has("reverse"):
		if host:
			await delay(340)
			net.stop()
			check(not net.active,"host closed room")
		else:
			await until(func():return not net.active,"host closed first")
			check(not paused and not net.friend.visible and not k.replica,"returned to solo")
		if not failed: print("PASS REVERSE")
		game.exit_walk(1 if failed else 0)
		return
	if host:
		await until(func():return not net.friend.lamp.visible,"remote lamp")
		press(KEY_G)
		await until(func():return k.owned(net.friend)==k.items[0],"host passed mushroom")
		await until(func():return k.items[0].tossed,"guest throw")
		await delay(300)
		press(KEY_R)
		await until(func():return k.done==1,"shared recipe")
		press(KEY_ESCAPE)
		check(game.hud.menu.visible and not paused,"local menu")
		await until(func():return game.state==1,"guest rang bell")
		press(KEY_ESCAPE)
		p.position=Vector3(-1.35,0,3.08)
		await until(func():return game.state==2,"both home")
		await delay(390)
		game._restart()
		await until(func():return net.connected and k.owned(net.friend)==k.items[0],"guest collected after restart")
		await until(func():return not net.connected,"disconnect")
		check(k.items[0].visible and k.items[0].holder==null,"released on disconnect")
	else:
		await until(func():return k.owned(net.friend)==k.items[0],"late join item")
		press(KEY_F)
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
		p.position=Vector3(0,.06,-34.9)
		await delay(200)
		press(KEY_E)
		await until(func():return game.state==1,"shared bell")
		p.position=Vector3(-.55,.03,2.61)
		await until(func():return game.state==2,"team finish")
		await until(func():return game.state==0 and k.done==0 and not game.hud.menu.visible,"replay")
		p.position=Vector3(0,0,5.28)
		await delay(230)
		press(KEY_E)
		await until(func():return k.owned(p)==k.items[0],"guest holds on exit")
		await delay(200)
	if not failed: print("PASS PAIR HOST" if host else "PASS PAIR GUEST")
	game.exit_walk(1 if failed else 0)
