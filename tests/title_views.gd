extends SceneTree
## The first screen, for guide/title.
var g
func _initialize(): call_deferred("run")
func snap(title: String):
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://title/%s.png" % title)
func run():
	DirAccess.make_dir_recursive_absolute("user://title")
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	g = current_scene
	var t = g.title
	for i in 40: t._process(.05)
	await snap("start")
	for i in 260:
		t._process(.05)
		if t.clock>10.9: break
	await snap("listen")
	t.show_about(true)
	await snap("about")
	t.show_about(false)
	t.play.emit()
	g.fitting.apply()
	g.toggle_pause()
	await snap("pause")
	g.exit_walk()
