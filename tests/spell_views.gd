extends SceneTree
## Reproducible compositions with a staged partner, using the in-game renderer.
func _initialize(): call_deferred("run")
func shot(label: String):
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var path := "user://"+label+".png"
	print("Rendered ",ProjectSettings.globalize_path(path))
	root.get_texture().get_image().save_png(path)

func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	var g = current_scene
	var p = g.player
	p.set_physics_process(false)
	var f = g.pair.friend
	for i in 6:
		p.walk(Vector2.ZERO,false,1./60.)
		await physics_frame
	p.view.rotation.x = -.053
	g.pair.connected = true
	g.pair.refresh()
	f.receive(PackedFloat32Array([0,0,0,.025,.01,2.89,2.91,0,0,0,0,1,1,1,0,0]))
	f.magic.apply(-3,5.)
	g.hud.note_left = 0.
	await shot("duet")
	f.position = Vector3(-.47,1.95,2.78)
	f.magic.apply(1,2.8)
	p.view.rotation.x = .306
	g.hud.note_left = 0.
	await shot("floating")
	g.pair.connected = false
	g.pair.refresh()
	f.forget()
	p.view.rotation.x = -.072
	p.camera_mode(true)
	g.hud.context.position.x = 904
	g.hud.third_person = true
	g.hud.hud.queue_redraw()
	g.cast_spell(3,false)
	g.hud.note_left = 0.
	for i in 12: await physics_frame
	await shot("solo")
	g.exit_walk()
