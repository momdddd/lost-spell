extends SceneTree
## Staged frames for guide/repel. Saves before, after and recoil to user://.
const Woods := preload("res://world/woods.gd")
func _initialize(): call_deferred("run")
func shot(label: String):
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var path := "user://"+label+".png"
	root.get_texture().get_image().save_png(path)
	print("Rendered ",ProjectSettings.globalize_path(path))
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	var g = current_scene
	var p = g.player
	p.set_physics_process(false)
	p.reset_at(Woods.pos(0.,-7.)+Vector3.UP*.05)
	for i in 6:
		p.walk(Vector2.ZERO,false,1./60.)
		await physics_frame
	p.view.rotation.x = .06
	g.hunt.spot = Vector2(0.,-10.)
	g.hunt.snap = true
	await shot("before")
	g.cast_spell(5,false)
	for i in 12: await physics_frame
	await shot("after")
	g.hunt.spot = Vector2(-1.,-30.)
	p.magic.bag.assign([true])
	p.camera_mode(true)
	g.hud.context.position.x = 904
	g.hud.third_person = true
	g.hud.hud.queue_redraw()
	p.magic.cast(p.magic,5)
	for i in 16:
		p.walk(Vector2.ZERO,false,1./60.)
		await physics_frame
	await shot("recoil")
	g.exit_walk()
