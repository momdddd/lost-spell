extends SceneTree
## The fitting screen with the difficulty button, for guide/levels.
func _initialize(): call_deferred("run")
func run():
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	current_scene.title.play.emit()
	current_scene.fitting.level = 1
	current_scene.fitting.show_level()
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://fitting.png")
	print("Rendered ",ProjectSettings.globalize_path("user://fitting.png"))
	current_scene.exit_walk()
