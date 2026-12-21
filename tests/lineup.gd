extends SceneTree
func _initialize():
	call_deferred("run")

func run():
	var studio=preload("res://actors/studio.gd").new()
	root.add_child(studio)
	studio.cam.size = 2.58
	for i in 3:
		var model=preload("res://actors/wizard.gd").new()
		studio.add_child(model)
		model.dress([i,i,i,0])
		model.position.x=1.47*(i-1)-.055
		studio.pedestal(model.position.x)
		model.rotation.y=[.34,-.09,-.42][i]
		model.animate(.016,0.,false,0.,0.)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var path="user://lineup.png"
	print(ProjectSettings.globalize_path(path))
	root.get_texture().get_image().save_png(path)
	quit()
