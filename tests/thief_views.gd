extends SceneTree
## The thief up close for guide/thief: sneaking, carrying loot, fleeing.
const Woods := preload("res://world/woods.gd")
func _initialize(): call_deferred("run")
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	var g = current_scene
	var p = g.player
	var t = g.thief
	p.set_physics_process(false)
	g.hunt.set_physics_process(false)
	t.set_physics_process(false)
	p.reset_at(Woods.pos(0.,-7.)+Vector3.UP*.05)
	p.view.rotation.x = -.2
	g.hud.hud.hide()
	p.camera_mode(false)
	for shot in [["sneak",1,Vector2(-.2,-9.6),.5],["carry",2,Vector2(.3,-10.),.7],["flee",3,Vector2(-.5,-10.2),2.6]]:
		t.mode = shot[1]
		t.prey = g.kettle.items[2] if shot[1]==2 else null
		t.yaw = shot[3]
		t.snap = true
		for i in 5:
			t.spot = shot[2]+Vector2(0,.05*i)
			await process_frame
		if shot[1]!=2: g.hud.note_left = 0.
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://%s.png" % shot[0])
	print("Rendered ",OS.get_user_data_dir())
	g.exit_walk()
