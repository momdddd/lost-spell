extends SceneTree
## Settings act at once, survive a restart, and nonsense on disk is refused.
const Options := preload("res://ui/options.gd")
var g
var o
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func tap(code: Key):
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await process_frame
func open():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	await process_frame
	g = current_scene
	o = g.hud.options
func write(text: String):
	var f := FileAccess.open(Options.SAVE,FileAccess.WRITE)
	f.store_string(text)
	f.close()
func run():
	for path in [Options.SAVE,"user://forest.cfg"]: DirAccess.remove_absolute(path)
	await open()
	var p = g.player
	check(o.values==Options.USUAL and p.view.fov==67. and not g._env.adjustment_enabled and root.scaling_3d_scale==1. and root.msaa_3d==Viewport.MSAA_2X,"the picture is as it was before settings")
	await tap(KEY_ESCAPE)
	check(g.hud.menu.visible and g.hud.sheet.visible and not o.board.visible,"pause")
	g.hud.options_button.pressed.emit()
	check(o.board.visible and not g.hud.sheet.visible,"settings open")
	o.choices.quality[0].pressed.emit()
	check(o.values.quality==0 and is_equal_approx(root.scaling_3d_scale,.67) and root.msaa_3d==Viewport.MSAA_DISABLED and not g._env.glow_enabled and not g.hud.lush.button_pressed and g._moon.directional_shadow_max_distance<20.,"low quality is lighter")
	g.hud.sensitivity.value = 1.5
	g.hud.sway.button_pressed = false
	o.rows.fov[0].value = 80.
	o.rows.light[0].value = 1.25
	o.rows.flip[0].button_pressed = true
	o.step("cap")
	check(p.sensitivity==1.5 and not p.sway_enabled and p.view.fov==80. and g._env.adjustment_enabled and is_equal_approx(g._env.adjustment_brightness,1.25) and Engine.max_fps==30,"everything acts at once")
	p.view.rotation.x = 0.
	p.look(Vector2(0,10))
	check(p.view.rotation.x>0.,"the mouse is turned over")
	await tap(KEY_ESCAPE)
	check(g.hud.menu.visible and g.hud.sheet.visible and not o.board.visible and paused,"Esc leaves only the settings")
	await tap(KEY_ESCAPE)
	check(not g.hud.menu.visible and not paused,"and then the pause")
	p.reset_at(Vector3(0,.05,5))
	check(p.view.fov==80.,"a new start keeps the view")
	await open()
	check(o.values.quality==0 and is_equal_approx(g.player.sensitivity,1.5) and g.player.view.fov==80. and g.player.flipped and not g.player.sway_enabled and not g.hud.lush.button_pressed and g.hud.sensitivity.value==1.5,"read back in the next game")
	o.restore()
	check(o.values==Options.USUAL and g.player.view.fov==67. and Engine.max_fps==0 and g.hud.lush.button_pressed,"back to usual")
	# Out of range, wrong type, and a file that cannot be read.
	write("[options]\nquality=9\nfov=500.0\nmouse=\"fast\"\nlight=nan\ncap=-3\n")
	o.read()
	check(o.values.quality==2 and o.values.fov==85. and o.values.mouse==1. and o.values.light==1. and o.values.cap==0,"nonsense is put right")
	write("[options\nquality=")
	print("The next parse error is expected")
	o.read()
	o.put("fov",70.)
	o.save()
	check(FileAccess.get_file_as_string(Options.SAVE)=="[options\nquality=","damaged file is kept")
	# The first start picks the quality by the time of the graphics card.
	DirAccess.remove_absolute(Options.SAVE)
	for it in [[30.,0],[17.,1],[5.,2]]:
		DirAccess.remove_absolute(Options.SAVE)
		o.read()
		g.hud.lush.button_pressed = true
		o.warming = 0.
		o.samples.clear()
		var settled := 0
		# One long frame while shaders are built must not decide anything.
		for i in 400: settled += int(o.tune(1./60.,400. if i%40==0 else it[0]))
		check(settled==1 and o.values.quality==it[1] and g.hud.lush.button_pressed==(it[1]>0),"%d ms give quality %d" % it)
	o.read()
	check(not o.fresh and not o.tune(9.,99.) and o.values.quality==2,"asked only once")
	DirAccess.remove_absolute(Options.SAVE)
	o.read()
	for i in 400: o.tune(1./60.,0.)
	check(o.fresh and o.values.quality==2,"a silent card keeps the full picture")
	# The hint about a slow computer.
	o.values.quality = 2
	var told := 0
	for i in 3000: told += int(o.watch(1./60.,60. if i<600 else 20.))
	check(told==1,"a slow game is mentioned once")
	o.advised = false
	o.slow_for = 0.
	for i in 3000: told += int(o.watch(1./60.,20. if i%100<30 else 60.))
	check(told==1,"short hiccups are not")
	for path in [Options.SAVE,"user://forest.cfg"]: DirAccess.remove_absolute(path)
	if not failed: print("PASS OPTIONS")
	o.unsaved = false
	g.exit_walk(1 if failed else 0)
