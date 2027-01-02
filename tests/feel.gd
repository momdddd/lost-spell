extends SceneTree
## Menus come and go smoothly, answer with a sound, and no rule waits for them.
var g
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func rest(ms: int):
	var until := Time.get_ticks_msec()+ms
	while Time.get_ticks_msec()<until: await process_frame
func copies() -> Array:
	return g.feel.get_children().filter(func(n): return n is Control and not n.is_queued_for_deletion())

func run():
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	g = current_scene
	g.errands = 0
	g.cook = 0
	g.eventful = 0
	var f = g.feel
	await rest(60)
	check(f.music.playing and f.music.bus==&"Music","the camp tune plays on the first screen")
	await rest(500)
	# One theme for everything that can be pressed.
	var bare := 0
	for b: BaseButton in root.find_children("*","BaseButton",true,false):
		if b is CheckBox: continue
		for state in ["normal","hover","pressed","focus","disabled"]:
			if not b.get_theme_stylebox(state) is StyleBoxFlat: bare += 1
	check(bare==0,"every button has five faces")
	for letter in "Жщёъ¤Qg7": if letter!="¤" and not ThemeDB.get_project_theme().default_font.has_char(letter.unicode_at(0)): check(false,"no letter "+letter)
	# Settings open, close, and are closed again halfway in.
	g.title.settings()
	await process_frame
	await process_frame
	var board = g.hud.options.board
	check(board.visible and board.modulate.a<1. and board.scale.x<1.,"settings grow in")
	check(not copies().is_empty(),"the first page fades out")
	check(copies().all(func(c): return not c.find_children("*","Label",true,false).any(func(l): return l.text=="Привал")),"the pause menu nobody opened does not flash")
	for c in copies():
		for n in [c]+c.find_children("*","Control",true,false):
			if n.mouse_filter!=Control.MOUSE_FILTER_IGNORE or n.focus_mode!=Control.FOCUS_NONE:
				check(false,"a fading copy can be pressed: "+str(n))
				break
	g.hud.options.close()
	check(not board.visible and board.modulate.a==1. and board.scale==Vector2.ONE,"closed halfway, whole for the next time")
	await rest(450)
	check(copies().is_empty() and g.title.page.modulate.a==1.,"nothing is left over")
	for i in 7:
		g.title.settings()
		if i%2: await process_frame
		g.hud.options.close()
	await rest(450)
	check(copies().is_empty() and g.title.page.visible and g.title.page.modulate.a==1. and not g.hud.menu.visible,"opening in a hurry breaks nothing")
	# Sounds: a press is heard, a dead button is not.
	f.heard.clear()
	g.title.buttons[4].pressed.emit()
	check(f.heard.has("tap") and f.players.tap.bus==&"Interface","a press is heard")
	g.title.show_about(false)
	f.heard.clear()
	g.fitting.level_button.disabled = true
	g.fitting.level_button.mouse_entered.emit()
	check(not f.heard.has("touch"),"a disabled button stays silent")
	g.fitting.level_button.disabled = false
	# The forest is quiet: no tune between the player and the listener.
	g.title.play.emit()
	await rest(300)
	check(f.music.playing,"the tune goes on in the fitting room")
	g.fitting.go.pressed.emit()
	await rest(1700)
	check(not f.music.playing,"no music in the forest")
	# A room keeps the forest alive, so its fitting room stays silent.
	g.open_fitting()
	await rest(200)
	check(f.music.playing,"alone the tune comes back")
	check(g.pair.start(true,"127.0.0.1")=="","a room opens")
	await rest(1700)
	check(not f.music.playing,"in a room it does not")
	g.pair.stop()
	g.fitting.open_net()
	g.hunt.drag.play()
	g.audio.chill(Vector3.ZERO)
	g.begin()
	check(not g.hunt.drag.playing and not g.audio.frost.playing and g.audio.fire.playing,"the last night does not ring on in the new one")
	await rest(300)
	g.open_fitting()
	await process_frame
	check(copies().all(func(c): return not c.find_children("*","LineEdit",true,false)),"the room panel left open does not flash")
	g.begin()
	await rest(1700)
	# A file broken by hand.
	var mix := ConfigFile.new()
	for pair in [["enabled","abc"],["Forest",[1]],["Magic",NAN],["Creatures",35.]]: mix.set_value("audio",pair[0],pair[1])
	mix.save(g.audio.MIX_FILE)
	var level: int = g.audio.levels.Forest
	g.audio._load_mix()
	check(g.audio.enabled and g.audio.levels.Forest==level and g.audio.levels.Creatures==35,"a broken volume file is read where it can be")
	g.toggle_pause()
	check(g.hud.menu.visible and not f.music.playing,"none in the pause either")
	await rest(300)
	check(g.hud.sheet.modulate.a==1. and g.hud.menu.modulate.a==1.,"moves while the forest stands still")
	g.toggle_pause()
	check(not g.hud.menu.visible and not paused,"the forest goes on at once")
	# Each answer is its own file.
	var files := {}
	for key in g.audio.ANSWERS: files[g.audio.ANSWERS[key][0]] = key
	check(files.size()==g.audio.ANSWERS.size() and g.hunt.roar.bus==&"Creatures","every event has its own voice")
	if failed: quit(1)
	else:
		print("PASS FEEL")
		g.exit_walk()
