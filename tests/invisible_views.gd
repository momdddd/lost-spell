extends SceneTree
## Staged frames for guide/invisible.
const Woods := preload("res://world/woods.gd")
var g
var p
func _initialize(): call_deferred("run")
func shot(label: String):
	for i in 4:
		p.walk(Vector2.ZERO,false,1./60.)
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "user://"+label+".png"
	root.get_texture().get_image().save_png(path)
	print("Rendered ",ProjectSettings.globalize_path(path))
func partner(spot: Vector3, code: int):
	var f = g.pair.friend
	f.receive(PackedFloat32Array([0,0,0,spot.x,spot.y,spot.z,PI,0,0,0,1,1,0,1,0,1]))
	f.magic.apply(code,6.)
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	p.set_physics_process(false)
	g.hunt.set_physics_process(false)
	p.reset_at(Woods.pos(0.,-7.)+Vector3.UP*.05)
	p.view.rotation.x = .02
	p.magic.apply(6,6.)
	g.hunt.spot = Vector2(0.,-10.2)
	g.hunt.snap = true
	await shot("hidden")
	g.hunt.spot = Vector2(-6.,-30.)
	p.magic.apply(0,0.)
	p.view.rotation.x = -.16
	partner(Woods.pos(-.5,-9.4),6)
	await shot("eyes")
	partner(Woods.pos(-.5,-9.4),-6)
	await shot("mishap")
	g.exit_walk()
