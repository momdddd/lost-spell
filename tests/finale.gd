extends SceneTree
## The picture behind the result: it comes with the board, goes with it, and
## leaves the real mages and the camera as they were.
var g
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func frames(n := 4):
	for i in n: await process_frame
func dancers() -> int:
	return g.finale.cast.filter(func(m): return m.visible).size()
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	var f = g.finale
	var eye = root.get_camera_3d()
	g.toggle_pause()
	await frames()
	check(not f.on and g.hud.wash.visible and g.hud.sheet.position.x==344.,"an ordinary pause stays as it was")
	g.toggle_pause()
	g.finish_round()
	await frames()
	check(f.on and f.won and dancers()==1 and root.get_camera_3d()==f.cam and g.hud.sheet.position.x<60. and not g.player.visible,"a win is danced")
	var before: float = f.clock
	await frames(20)
	check(paused and f.clock>before and f.cast[0].gesture>0,"while the round stands still")
	g.hud.options.open()
	await frames()
	check(f.on,"settings do not stop it")
	g.hud.options.close()
	g.feel._process(1.)
	check(g.feel.music.playing,"with the camp tune")
	g._continue()
	await frames()
	check(not f.on and g.player.visible and root.get_camera_3d()==eye and g.hud.wash.visible and g.site.process_mode==Node.PROCESS_MODE_INHERIT,"walking on puts everything back")
	g.toggle_pause()
	await frames()
	check(f.on,"and the menu brings it again")
	g.open_fitting()
	await frames()
	check(not f.on,"the fitting room has its own stage")
	# From behind, with friends, caught.
	g.begin()
	g.player.camera_mode(true)
	await frames()
	eye = root.get_camera_3d()
	for i in 5: g.pair.friends[i].present = true
	g.finish_round(true)
	await frames()
	check(f.on and not f.won and dancers()==6 and f.stalker.visible and f.cast[0].dangle and not f.cast[1].dangle,"the listener shows its catch, five hide behind it")
	check(not f.sparks.visible and not g.pair.friends[0].visible,"no feast, and no mage stands there twice")
	g.feel._process(2.)
	await frames(10)
	check(not g.feel.music.playing,"no dance tune for a lost night")
	g.begin()
	await frames()
	check(not f.on and root.get_camera_3d()==eye and g.player.third and g.pair.friends[0].visible and not f.visible,"the next night begins with the same eyes")
	for i in 5: g.pair.friends[i].forget()
	g.finish_round()
	await frames()
	check(dancers()==1 and not f.stalker.visible and not f.cast[0].dangle,"alone again")
	if failed: quit(1)
	else:
		print("PASS FINALE")
		g.exit_walk()
