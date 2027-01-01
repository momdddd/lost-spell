extends SceneTree
## The listener in the forest for guide/listener: searching, chasing, catching, leaving.
const Woods := preload("res://world/woods.gd")
func _initialize(): call_deferred("run")
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	var g = current_scene
	var p = g.player
	var h = g.hunt
	p.set_physics_process(false)
	h.set_physics_process(false)
	g.hud.hud.hide()
	p.reset_at(Woods.pos(0.,-7.)+Vector3.UP*.05)
	p.view.rotation.x = .1
	h.yaw = .15
	for shot in [["search",3,-11.4],["chase",2,-10.6],["catch",2,-8.5],["leave",4,-11.]]:
		h.mode = shot[1]
		h.spot = Vector2(.1,shot[2])
		h.snap = true
		if shot[0]=="leave":
			p.bound = 0.
			p.rotation.y = 0.
			p.view.rotation.x = .1
		for i in 4: await process_frame
		for i in 40: h.shade.sway(1./60.,h.mode==2,h.mode==3)
		if shot[0]=="catch":
			p.bound = 3.
			for i in 4:
				await process_frame
				p._stare(.1)
			h.shade.sway(.2,true,false)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://%s.png" % shot[0])
	print("Rendered ",OS.get_user_data_dir())
	g.exit_walk()
