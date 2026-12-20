extends SceneTree
func _initialize():
	call_deferred("run")
func press(key: Key):
	var e := InputEventKey.new()
	e.pressed = true
	e.physical_keycode = key
	current_scene._unhandled_key_input(e)
func run():
	if change_scene_to_file("res://lab/light_test.tscn") != OK:
		quit(1)
		return
	await scene_changed
	for i in range(6):
		await process_frame
	var lab := current_scene
	assert(lab.swirls.size()==62 and lab.embers.size()==23)
	assert(lab.portal.visible and lab.flame.visible and not lab.thin_mist)
	press(KEY_F2)
	assert(lab.details and lab.stats.text.contains("ОЗУ"))
	press(KEY_F2)
	print(lab.stats.text)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("user://test.png")==OK)
	for key in [KEY_1,KEY_2,KEY_3,KEY_H]:
		press(key)
	assert(not lab.portal.visible and not lab.flame.visible and lab.thin_mist and not lab.ui.visible)
	await process_frame
	for key in [KEY_1,KEY_2,KEY_3,KEY_H]:
		press(key)
	assert(lab.portal.visible and lab.flame.visible and not lab.thin_mist and lab.ui.visible)
	print("PASS light_test")
	quit()
