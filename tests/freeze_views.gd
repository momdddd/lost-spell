extends SceneTree
## Staged frames for guide/freeze. Saves listener.png and mishap.png to user://.
func _initialize(): call_deferred("run")
func shot(label: String):
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var path := "user://"+label+".png"
	root.get_texture().get_image().save_png(path)
	print("Rendered ",ProjectSettings.globalize_path(path))
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	var g = current_scene
	var p = g.player
	p.set_physics_process(false)
	p.reset_at(Vector3(-1.,.04,-8.))
	p.rotation.y = 0.
	for i in 6:
		p.walk(Vector2.ZERO,false,1./60.)
		await physics_frame
	p.view.rotation.x = .05
	var h = g.hunt
	h.spot = Vector2(-1.,-13.5)
	h.snap = true
	for i in 4: await physics_frame
	g.cast_spell(4,false)
	for i in 20: await physics_frame
	await shot("listener")
	h.frozen = 0.
	for i in 4: await process_frame
	p.magic.cooldown[4] = 0.
	p.magic.bag.assign([true])
	p.camera_mode(true)
	g.hud.context.position.x = 904
	g.hud.third_person = true
	g.hud.hud.queue_redraw()
	h.spot = Vector2(-1.,-30.)
	p.magic.apply(-4,3.)
	for i in 12: await physics_frame
	await shot("mishap")
	g.exit_walk()
