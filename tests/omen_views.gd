extends SceneTree
## One frame of every odd night for guide/omens.
const Woods := preload("res://world/woods.gd")
func _initialize(): call_deferred("run")
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	var g = current_scene
	g.player.set_physics_process(false)
	g.hunt.set_physics_process(false)
	for n in range(1,g.Omens.NIGHTS.size()):
		g.fate = n
		g._restart()
		g.player.reset_at(Woods.pos(0.,-2.)+Vector3.UP*(1.9 if n==3 else .05))
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://omen%d.png" % n)
	print("Rendered ",OS.get_user_data_dir())
	g.exit_walk()
