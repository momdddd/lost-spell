extends SceneTree
## The mire for guide/mire.
const Woods := preload("res://world/woods.gd")
var g
var p
func _initialize(): call_deferred("run")
func snap(title: String, at: Vector2, look: Vector2, tilt := -.06, up := 0.):
	p.reset_at(Woods.from_point(at)+Vector3.UP*(.05+up))
	var d := look-at
	p.rotation.y = atan2(-d.x,-d.y)
	p.view.rotation.x = tilt
	g.hud.note_left = 0.
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://Trail/%s.png" % title)
func run():
	DirAccess.make_dir_recursive_absolute("user://Trail")
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	p.set_physics_process(false)
	g.hunt.set_physics_process(false)
	g.hunt.hide()
	var t := Time.get_ticks_msec()
	g.chosen_map = 1
	g.begin()
	print("res:// travel ",Time.get_ticks_msec()-t)
	g.hud.hud.hide()
	await snap("fork",Vector2(0,-11),Vector2(0,-25))
	await snap("road",Vector2(-14.2,-24.8),Vector2(-4,-26.3),-.1)
	await snap("hut",Vector2(1.5,-31.5),Vector2(7.2,-27.3))
	await snap("island",Vector2(-3.,-23),Vector2(7.2,-27.3))
	await snap("bell",Vector2(1.4,-33),Vector2(0,-25.5),-.02)
	await snap("wade",Vector2(-2,-18.4),Vector2(-4.6,-20.4),-.25)
	await snap("west",Vector2(-12,-17.6),Vector2(-16,-24))
	await snap("over",Vector2(0,-9),Vector2(0,-25),-.6,11.)
	g.exit_walk()
