extends SceneTree
## Staged in the real forest, movement held for each camera position.
const Woods := preload("res://world/woods.gd")
var g
var p
var h
func _initialize(): call_deferred("run")
func shot(label: String, eye: Vector2, target: Vector2):
	p.reset_at(Woods.from_point(eye)+Vector3.UP*.04)
	p.rotation.y = atan2(eye.x-target.x,eye.y-target.y)
	var at := Woods.from_point(target)
	p.view.rotation.x = atan2(at.y+.6-p.position.y,eye.distance_to(target))
	h.spot = target
	h.yaw = p.rotation.y
	h.snap = true
	g.hud.note_left = 0.
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	var file := "user://"+label+".png"
	root.get_texture().get_image().save_png(file)
	print(ProjectSettings.globalize_path(file))
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	h = g.hunt
	p.set_physics_process(false)
	h.set_physics_process(false)
	h.mode = h.Mode.FOLLOW
	await shot("listener",Vector2(-1.25,-8.),Vector2(-1.05,-13.85))
	h.mode = h.Mode.SEARCH
	await shot("trees",Vector2(-6,-15),Vector2(-9.8,-19.7))
	h.mode = h.Mode.FOLLOW
	h._echo(Woods.pos(2.5,-13.3))
	await shot("lure",Vector2(-1.,-8.3),Vector2(-.8,-14.8))
	g.exit_walk()
