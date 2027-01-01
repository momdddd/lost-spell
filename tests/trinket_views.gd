extends SceneTree
## All trinkets in a row for guide/journal.
func _initialize(): call_deferred("run")
func run():
	var studio=preload("res://actors/studio.gd").new()
	root.add_child(studio)
	studio.cam.size = 3.1
	for i in 6:
		var model=preload("res://actors/wizard.gd").new()
		studio.add_child(model)
		model.dress([i%3,i%3,1,i/3])
		model.wear(i+1)
		model.position.x=.93*(i-2.5)
		model.rotation.y=.12
		model.animate(.016,0.,false,0.,0.)
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://trinkets.png")
	change_scene_to_file("res://world/edition.tscn")
	studio.queue_free()
	await scene_changed
	current_scene.title.play.emit()
	var g = current_scene
	g.journal.writable = false
	for n in 5: g.journal.finish(n>0,1,n,1 if n<3 else 0,100+n*17)
	g.journal.foiled = 2
	g.fitting.choose(4,1)
	for shot in ["fitting","journal"]:
		if shot=="journal": g.fitting.toggle_book()
		for i in 5: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://%s.png" % shot)
	print("Rendered ",OS.get_user_data_dir())
	g.exit_walk()
