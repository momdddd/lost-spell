extends SceneTree
## Reproduce the two UI states without accessing a microphone.
func _initialize(): call_deferred("run")
func shot(label: String):
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var file := "user://"+label+".png"
	root.get_texture().get_image().save_png(file)
	print(ProjectSettings.globalize_path(file))
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	var g = current_scene
	var v = g.voice
	g.toggle_pause()
	await shot("voice_menu")
	v.toggle.set_pressed_no_signal(true)
	v._enter(v.Phase.LOADING)
	v._receive("R")
	await shot("voice_enabled")
	g.toggle_pause()
	g.player.set_physics_process(false)
	g.player.view.rotation.x=-.055
	v.key(true,false)
	v._receive("O")
	v._receive("g")
	await shot("listening")
	v.key(false,false)
	v._receive("1")
	for i in 35: g.player.walk(Vector2.ZERO,false,1./60.)
	g.player.view.rotation.x=-.30
	await shot("lift_voice")
	g.exit_walk()
