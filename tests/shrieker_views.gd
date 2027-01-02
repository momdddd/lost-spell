extends SceneTree
## Mushroom asleep and screaming, and the report after a night, for guide/shriekers.
const Woods := preload("res://world/woods.gd")
var g
func _initialize(): call_deferred("run")
func shot(label: String, n := 5):
	for i in n: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://%s.png" % label)
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	g.journal.writable = false
	g.player.set_physics_process(false)
	g.shriekers.plant(3)
	var at: Vector2 = g.shriekers.SPOTS[0]
	var p = g.player
	p.reset_at(Woods.pos(at.x+1.,at.y+2.4)+Vector3.UP*.05)
	p.look_at(Vector3(at.x,p.position.y,at.y))
	p.view.rotation.x = -.45
	await shot("asleep",8)
	g.shriekers.scream(0)
	g.shriekers.set_process(false)
	g.shriekers.age[0] = .45
	g.shriekers._process(0.)
	await shot("scream")
	g.shriekers.set_process(true)
	g.deeds.shrieks = 3
	g.deeds.casts = 5
	g.deeds.mishaps = 2
	p.distance_walked = 214.
	g.finish_round()
	await shot("report",30)
	print("Rendered")
	g.exit_walk()
