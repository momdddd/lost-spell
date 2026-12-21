extends SceneTree
func _initialize(): call_deferred("run")
func shot(label: String):
	for i in 2: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	print("Rendered ",label)
	image.save_png("user://"+label+".png")
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	var game=current_scene
	var p=game.player
	p.set_physics_process(false)
	for i in 3:
		p.walk(Vector2.ZERO,false,1./60.)
		await physics_frame
	await shot("ingredients")
	game.interact()
	await shot("lift")
	var event := InputEventKey.new()
	event.physical_keycode=KEY_V
	event.pressed=true
	game._input(event)
	game.hud.note_left=0.
	p.reached=0.
	for i in 4: await physics_frame
	await shot("carry")
	game._input(event)
	for i in 3:
		if i:
			p.position=game.kettle.items[i].home+Vector3(0,-.2,.72)
			game.interact()
		p.position=Vector3(-1.24,.02,3.18)
		p.rotation.y=.28
		p.view.rotation.x=-.14
		game.interact()
		if i==2:
			game.kettle.elapsed=.27
			await shot("brew")
	game.exit_walk()
