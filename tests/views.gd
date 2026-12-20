extends SceneTree
const Woods := preload("res://world/woods.gd")
func _initialize() -> void:
	call_deferred("run")

func shot(label: String) -> void:
	for i in 2: await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	var path := "user://"+label+".png"
	print(label," ",ProjectSettings.globalize_path(path), "  ",picture.get_size())
	if picture.save_png(path)!=OK: quit(1)

func run() -> void:
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	await shot("camp")
	if not OS.get_cmdline_user_args().has("camp"):
		var player = current_scene.player
		player.accepts_input = false
		player.reset_at(Woods.pos(-1.4,-8)+Vector3.UP*0.06)
		await shot("fork")
		player.reset_at(Vector3(0,0,-31.4))
		player.view.rotation.x = 0.11
		await shot("bell")
		player.reset_at(Woods.pos(-7.2,-16.5)+Vector3.UP*0.05)
		player.rotation.y = 0.64
		await shot("path")
		current_scene.toggle_pause()
		await shot("pause")
	current_scene.exit_walk()
