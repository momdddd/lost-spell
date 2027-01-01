extends SceneTree
## Staged frames for guide/ghost.
const Woods := preload("res://world/woods.gd")
var g
var p
func _initialize(): call_deferred("run")
func shot(label: String):
	for i in 4:
		p.walk(Vector2.ZERO,false,1./60.)
		g.hud.note_left = 0.
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "user://"+label+".png"
	root.get_texture().get_image().save_png(path)
	print("Rendered ",ProjectSettings.globalize_path(path))
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	p.set_physics_process(false)
	g.hunt.set_physics_process(false)
	g.hunt.spot = Vector2(-6.,-30.)
	p.reset_at(Woods.pos(0.,-7.)+Vector3.UP*.05)
	p.view.rotation.x = -.05
	# A stand-in partner. The flag only changes HUD text and the rules below.
	g.pair.connected = true
	var f = g.pair.friend
	var spot := Woods.pos(-.3,-9.9)+Vector3.UP*.7
	f.receive(PackedFloat32Array([0,0,0,spot.x,spot.y,spot.z,PI,0,0,1,1,1,0,1,0,1]))
	f.falls = 3
	f.magic.art.shout()
	p.falls = 1
	await shot("partner")
	f.magic.apply(-7,5.)
	f.position.y = Woods.ground(spot.x,spot.z)
	await shot("mushroom")
	f.magic.apply(0,0.)
	f.falls = 0
	f.hide()
	p.falls = 3
	p.rising = true
	for i in 90: p.walk(Vector2.ZERO,false,1./60.)
	p.view.rotation.x = -.18
	g.hunt.spot = Vector2(-1.,-14.)
	g.hunt.mode = g.hunt.Mode.FOLLOW
	g.hunt.snap = true
	await shot("flight")
	g.pair.connected = false
	g.exit_walk()
