extends SceneTree
func _initialize(): call_deferred("run")
func shot(label: String) -> void:
	for i in 2: await process_frame
	await RenderingServer.frame_post_draw
	var photo := root.get_texture().get_image()
	print("Rendered ",label, " ",photo.get_size())
	photo.save_png("user://"+label+".png")
func run():
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	current_scene.title.play.emit()
	var room=current_scene.fitting
	room.refresh([0,0,0,0])
	await shot("tailor")
	room.toggle_zoom()
	room.measure=1.
	await shot("shoe")
	room.toggle_zoom()
	room.refresh([2,2,1,0])
	room.measure=0.
	room.hero.rotation.y=-.19
	await shot("green")
	room.apply()
	var input := InputEventKey.new()
	input.physical_keycode=KEY_V
	input.pressed=true
	current_scene._input(input)
	current_scene.hud.note_left=0.
	for i in 4: await physics_frame
	await shot("chase")
	current_scene.exit_walk()
