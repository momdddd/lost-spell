extends SceneTree
## The walking stump up close for guide/hugger.
const Woods := preload("res://world/woods.gd")
var g
var p
var h
func _initialize(): call_deferred("run")
func snap(title: String):
	g.hud.note_left = 0.
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://hug_%s.png" % title)
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	h = g.hugger
	p.set_physics_process(false)
	g.hunt.set_physics_process(false)
	g.hunt.hide()
	h.set_physics_process(false)
	g.clingy = 1
	g.begin()
	p.reset_at(Woods.pos(0.,-9.)+Vector3.UP*.05)
	p.view.rotation.x = -.2
	g.hud.hud.hide()
	p.camera_mode(false)
	# An honest stump on the left, a hugger on the right.
	h.plain[0].position = Woods.pos(-.85,-11.2)
	h.plain[0].rotation.y = .4
	h.home = 3
	h._show()
	for shot in [["stump",0,Vector2(.75,-11.2),false],["stalk",1,Vector2(0,-11.),false],["caught",1,Vector2(0,-10.8),true],["shy",3,Vector2(.1,-10.8),false]]:
		if shot[0]!="stump": h.plain[0].hide()
		h.mode = shot[1]
		h.seen = shot[3]
		h.yaw = .15 if shot[1]!=3 else .5
		h.spot = shot[2]
		h.snap = true
		for i in 26:
			h.spot = shot[2]+Vector2(0,.012*i*float(shot[1]==1 and not shot[3]))
			h._process(1./60.)
		await snap(shot[0])
	h.spot = Vector2(0,-9.)
	h.mode = h.Mode.HUG
	h.target = 0
	h._mark()
	for i in 40: h._process(1./60.)
	await snap("hug_first")
	p.camera_mode(true)
	for i in 40: h._process(1./60.)
	for i in 12: await process_frame
	await snap("hug_third")
	# From the front, as a partner sees it.
	var eye := Camera3D.new()
	g.add_child(eye)
	eye.fov = 46
	eye.position = p.position+Vector3(1.3,1.5,-2.6)
	eye.look_at(p.position+Vector3.UP*.8)
	eye.current = true
	await snap("hug_front")
	g.exit_walk()
