extends SceneTree
## Every hiding place as a player sees it from a few steps away, for guide/variety.
func _initialize(): call_deferred("run")
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	var g = current_scene
	var p = g.player
	p.set_physics_process(false)
	g.hunt.set_physics_process(false)
	g.hud.hide()
	var sheet := Image.create(1600,720,false,Image.FORMAT_RGB8)
	for side in 2:
		for n in 5:
			var at: Vector2 = g.kettle.PLACES[side][n]
			var item = g.kettle.items[1+side]
			item.home = g.kettle.resting(at)
			item.respawn()
			# Look from the trail towards the item.
			var from := Vector2.ZERO
			var best := INF
			for i in range(5,16):
				var near := Geometry2D.get_closest_point_to_segment(at,g.woods.TRACK[i],g.woods.TRACK[i+1]) if i<15 else g.woods.TRACK[i] as Vector2
				if near.distance_to(at)<best:
					best = near.distance_to(at)
					from = near
			from += (from-at).normalized()*1.2
			p.reset_at(g.woods.from_point(from)+Vector3.UP*.05)
			p.rotation.y = atan2(-(at-from).x,-(at-from).y)
			p.view.rotation.x = -.3
			p.reset_physics_interpolation()
			for i in 4: await process_frame
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			shot.resize(640,360,Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(shot,Rect2i(160,0,320,360),Vector2i(n*320,side*360))
	sheet.save_png("user://places.png")
	print("Rendered ",ProjectSettings.globalize_path("user://places.png"))
	g.exit_walk()
