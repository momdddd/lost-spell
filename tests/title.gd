extends SceneTree
## The first screen: where every button leads, and the way back from a night.
const Wizard := preload("res://actors/wizard.gd")
const KEEP := ["user://style.cfg","user://place.cfg","user://difficulty.cfg","user://options.cfg"]
var g
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func tap(code: Key):
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	await process_frame
func frames(n := 3):
	for i in n: await process_frame
func run():
	for f in KEEP: DirAccess.remove_absolute(f)
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	await frames()
	g = current_scene
	var t = g.title
	var room = g.fitting
	check(t.visible and paused and not room.visible and not g.hud.hud.visible and t.cam.current and t.buttons[0].has_focus(),"the title comes first")
	check(t.mage.look==Wizard.saved() and not g.hunt.shade.visible,"the mage is the chosen one")
	await tap(KEY_ESCAPE)
	await tap(KEY_TAB)
	await tap(KEY_T)
	check(t.visible and not g.hud.menu.visible and not room.visible and paused,"game keys do nothing here")
	t.buttons[0].grab_focus()
	await tap(KEY_DOWN)
	check(t.buttons[1].has_focus(),"arrows walk over the buttons")
	# The passer-by: appears, stops, leaves, comes again.
	var before: float = g.elapsed
	var seen := 0
	var visits := 0
	var was := false
	for i in 1200:
		t._process(.05)
		if t.stalker.visible:
			seen += 1
			if not was: visits += 1
		was = t.stalker.visible
		if not t.stalker.position.is_finite() or not t.mage.transform.is_finite(): check(false,"motion stays finite")
	check(visits==2 and seen<1100 and g.elapsed==before,"the listener passes by and the night stands still")
	# Settings open over the title and lead back to it.
	t.buttons[3].pressed.emit()
	check(g.hud.options.board.visible and not t.page.visible and not g.hud.sheet.visible,"settings")
	g.hud.options.rows.fov[0].value = 75.
	await tap(KEY_ESCAPE)
	check(t.page.visible and not g.hud.menu.visible and not g.hud.options.board.visible and t.visible and paused and g.hud.options.values.fov==75.,"Esc returns to the title")
	t.buttons[4].pressed.emit()
	check(t.about.visible,"about")
	await tap(KEY_ESCAPE)
	check(not t.about.visible and t.visible,"and closed")
	# Play leads to the fitting screen, its choice survives the way back.
	t.buttons[0].grab_focus()
	await tap(KEY_ENTER)
	check(room.visible and not t.visible and room.menu_button.visible and g.player.view.current and not t.mage.visible and paused,"play opens the fitting screen")
	room.choose(0,1)
	room.next_place()
	await tap(KEY_ESCAPE)
	check(t.visible and not room.visible and t.mage.look==room.hero.look and Wizard.saved()==room.hero.look and g.Woods.index==1 and paused,"back with the new look and place")
	t.buttons[2].pressed.emit()
	check(room.visible and room.book.visible,"diary")
	room.go_back()
	t.buttons[1].pressed.emit()
	check(room.net.visible and not room.panel.visible,"two players")
	room.go_back()
	check(t.visible and not room.net.visible and not g.pair.active,"and back")
	g.title.play.emit()
	check(room.panel.visible and not room.net.visible and not room.book.visible,"no leftovers")
	await tap(KEY_ENTER)
	await frames()
	check(not room.visible and not t.visible and not paused and g.hud.hud.visible and g.player.view.current and g.player.view.fov==75.,"into the forest")
	check(g.site.process_mode==Node.PROCESS_MODE_INHERIT and g.hunt.shade.visible and g.thief.process_mode==Node.PROCESS_MODE_INHERIT,"the forest is as usual")
	# All of it without a microphone.
	check(not g.voice.toggle.button_pressed and g.voice.phase==g.voice.Phase.OFF,"voice is off")
	g.cast_spell(1,false)
	check(g.player.magic.code!=0 or g.player.magic.cooldown[1]>0.,"and keys cast spells")
	await tap(KEY_TAB)
	check(room.visible and not room.menu_button.visible,"no way to the title from a walk")
	await tap(KEY_ESCAPE)
	check(not room.visible and not paused,"Esc goes on walking")
	# Back to the title from the pause, even with a room open.
	g.open_fitting()
	room.open_net()
	room.create()
	check(g.pair.hosting,"a room is open")
	g.toggle_pause()
	check(g.hud.menu.visible,"pause")
	g.hud.title_requested.emit()
	g.hud.title_requested.emit()
	await scene_changed
	await frames()
	check(current_scene!=g and current_scene.title.visible and paused and not current_scene.pair.active and not current_scene.closing,"a fresh title")
	g = current_scene
	g.title.play.emit()
	g.fitting.open_net()
	check(g.pair.start(true,"127.0.0.1").is_empty(),"the port is free again")
	for f in KEEP: DirAccess.remove_absolute(f)
	if not failed: print("PASS TITLE")
	g.exit_walk(1 if failed else 0)
