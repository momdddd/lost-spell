extends SceneTree
## Staged frames for guide/night: the same place at the start and in fury.
const Woods := preload("res://world/woods.gd")
var g
func _initialize(): call_deferred("run")
func shot(label: String, far: float):
	g.hunt.mode = g.hunt.Mode.FOLLOW
	g.hunt.spot = Vector2(-1.05,far)
	g.hunt.snap = true
	g._gloom = -1.
	for i in 5: await process_frame
	g.hud.note_left = 0.
	await process_frame
	await RenderingServer.frame_post_draw
	var path := "user://"+label+".png"
	root.get_texture().get_image().save_png(path)
	print(Time.get_ticks_msec()," ms Rendered ",ProjectSettings.globalize_path(path))
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	var p = g.player
	p.set_physics_process(false)
	g.hunt.set_physics_process(false)
	p.reset_at(Woods.pos(-1.25,-8.)+Vector3.UP*.04)
	p.view.rotation.x = .04
	await shot("calm",-13.85)
	g.elapsed = g.limit*g.rules.fury
	g._told = 2
	await shot("fury",-13.85)
	await shot("close",-11.3)
	g.exit_walk()
