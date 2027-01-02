extends SceneTree
func _initialize(): call_deferred("run")
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	var g = current_scene
	g.hud.options.set_quality(0)
	g.chosen_map = 1
	g.begin()
	g.hud.hud.hide()
	g.player.set_physics_process(false)
	var t = g.toad
	g.kettle.items[2].claim(t)
	t.spot = Vector2(-7.5,-21.)
	t.set_physics_process(false)
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.make_current()
	for i in 20: await process_frame
	cam.position = t.position+Vector3(1.1,1.1,1.1)
	cam.look_at(t.position+Vector3.UP*.3)
	for i in 4: await process_frame
	root.get_texture().get_image().save_png("/tmp/claude-0/s/506084234010/scratchpad/shots/swim.png")
	quit()
