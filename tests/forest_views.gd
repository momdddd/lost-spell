extends SceneTree
## Close looks at the forest and the camp. Pictures go to user://.
const Woods := preload("res://world/woods.gd")
# name, where the camera stands, what it looks at
const SHOTS := [
	["supplies",Vector3(-3.1,1.5,3.),Vector3(-4.2,.9,.9)],
	["hearth",Vector3(-.6,1.5,2.9),Vector3(-1.85,.95,1.05)],
	["tent",Vector3(-.9,1.8,2.6),Vector3(-4.1,1.6,-1.6)],
	["gate",Vector3(3.,1.7,2.2),Vector3(3.7,2.1,-2.1)],
	["garland",Vector3(1.5,1.7,5.5),Vector3(-4.,4.,-3.)],
	["bell",Vector3(1.5,1.5,-33.4),Vector3(-.2,1.5,-36.5)],
	["lantern",Vector3(-9.2,2.3,-17.2),Vector3(-10.3,2.2,-18.3)],
	["stone",Vector3(-1.4,1.8,-38.),Vector3(-2.3,1.3,-40.4)],
]

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	var g = current_scene
	g.player.accepts_input = false
	g.player.hide()
	g.hud.hide()
	g.hunt.process_mode = Node.PROCESS_MODE_DISABLED
	if OS.get_cmdline_user_args().has("plain"): g.woods.set_lush(false)
	var camera := Camera3D.new()
	camera.fov = 62
	root.add_child(camera)
	camera.make_current()
	var list := SHOTS.duplicate()
	# The nearest thick tree and the forest floor beside the trail.
	var best: Vector3 = g.woods.trunks[0]
	for t in g.woods.trunks:
		if Vector2(t.x,t.z).distance_to(Vector2(-7.5,-17))<Vector2(best.x,best.z).distance_to(Vector2(-7.5,-17)): best = t
	list.append(["tree",Woods.pos(-7.5,-17.)+Vector3.UP*1.6,best+Vector3.UP*1.9])
	list.append(["floor",Woods.pos(-11.2,-22.)+Vector3.UP*1.5,Woods.pos(-13.4,-24.)])
	for s in list:
		camera.look_at_from_position(s[1],s[2])
		for i in 2: await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png("user://forest_"+s[0]+".png")!=OK: quit(1)
	print("PASS ",list.size()," pictures in ",ProjectSettings.globalize_path("user://"))
	g.exit_walk()
