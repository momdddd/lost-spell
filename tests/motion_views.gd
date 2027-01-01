extends SceneTree
## A creature walking past a side camera, for looking at the gait frame by frame.
## Usage: -- listener|thief <mode> <speed> [front]
const Woods := preload("res://world/woods.gd")
func _initialize(): call_deferred("run")
func run():
	var args := OS.get_cmdline_user_args()
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	var g = current_scene
	g.hud.hud.hide()
	g.player.set_physics_process(false)
	g.player.reset_at(Vector3(0,.05,4))
	g.player.view.get_child(0).hide()
	g.hunt.set_physics_process(false)
	g.thief.set_physics_process(false)
	var thief: bool = args[0]=="thief"
	var who = g.thief if thief else g.hunt
	who.mode = int(args[1])
	# Nothing but the creature and a strip of the real ground.
	for node in g.get_children():
		if node is Node3D and node!=who: node.hide()
	var floor_batch := preload("res://world/facets.gd").new()
	for k in range(-30,20):
		for x in range(-5,5): floor_batch.quad(Woods.pos(x,k+1),Woods.pos(x+1,k+1),Woods.pos(x+1,k),Woods.pos(x,k),Color("5d7a78") if (k+x)%2 else Color("4b6664"))
	floor_batch.bake(g,"Strip")
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.fov = 40.
	cam.current = true
	var sun := DirectionalLight3D.new()
	g.add_child(sun)
	sun.light_energy = 1.1
	sun.rotation = Vector3(-.7,.5,0)
	var z := -14.
	var size := .36 if thief else 1.
	for i in 86:
		z += float(args[2])/60.
		who.spot = Vector2(0,z)
		who.yaw = 0.
		if thief: who._process(1./60.)
		else: who._process(1./60.)
		if i>=50 and (i-50)%5==0:
			var at := Woods.pos(0,z)+Vector3.UP*1.45*size
			cam.position = at+(Vector3(2.2,.3,5.6) if args.size()>3 else Vector3(6.2,.5,1.2))*size
			cam.look_at(at)
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://m%d.png" % ((i-50)/5))
	g.exit_walk()
