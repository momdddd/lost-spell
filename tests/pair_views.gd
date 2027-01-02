extends SceneTree
func _initialize():
	call_deferred("run")
func shot(label: String):
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image()
	result.save_png("user://"+label+".png")
	print("CAPTURE ",label)
func run():
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	current_scene.title.play.emit()
	var g = current_scene
	var f = g.fitting
	g.player.set_physics_process(false)
	g.player.set_process(true)
	var is_host := OS.get_cmdline_user_args().has("host")
	f.refresh([0,1,0,0] if is_host else [2,2,1,0])
	f.open_net()
	f.local.select(f.local.item_count-1)
	if is_host:
		await shot("room")
		f.create()
		for i in 5:
			g.player.walk(Vector2.ZERO,false,1.0/60.0)
			await physics_frame
		print("READY")
		g.player.view.rotation.x = -.16
		g.interact()
		while not g.pair.connected: await process_frame
		g.pair.request(g.pair.Command.PASS,0,Vector3.ZERO)
		await shot("together")
		g.hud.note_left=0.
		g.player.camera_mode(true)
		g.hud.third_person = true
		g.hud.hud.queue_redraw()
		await shot("partners")
	else:
		f.join()
		g.player.set_physics_process(true)
		while not g.pair.connected: await process_frame
		for i in 8:
			g.player.walk(Vector2.ZERO,false,1.0/60.0)
			await physics_frame
		while g.pair.connected: await process_frame
	g.exit_walk()
