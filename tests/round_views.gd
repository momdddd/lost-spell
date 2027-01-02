extends SceneTree
## Staged frames for guide/round. Saves closed, crystal, portal and dawn to user://.
const Woods := preload("res://world/woods.gd")
func _initialize(): call_deferred("run")
func shot(label: String):
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var path := "user://"+label+".png"
	root.get_texture().get_image().save_png(path)
	print("Rendered ",ProjectSettings.globalize_path(path))
func face(p, at: Vector3, target: Vector3):
	p.reset_at(at)
	var d := target-at
	p.rotation.y = atan2(-d.x,-d.z)
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	var g = current_scene
	var p = g.player
	p.set_physics_process(false)
	face(p,Vector3(1.4,.05,2.4),Woods.GATE)
	await shot("closed")
	var home: Vector3 = g.kettle.items[1].home
	face(p,home+Vector3(.5,-.1,2.1),home)
	p.view.rotation.x = -.35
	await shot("crystal")
	p.view.rotation.x = 0.
	g.kettle.done = 3
	p.reset_at(Woods.BELL+Vector3(0,.05,1.9))
	g.ring_bell()
	face(p,Vector3(1.4,.05,2.4),Woods.GATE)
	g.elapsed = 489.
	await shot("portal")
	g.elapsed = g.limit
	await shot("dawn")
	g.exit_walk()
