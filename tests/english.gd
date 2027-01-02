extends SceneTree
## Every Russian line of the code has an English one with the same gaps, and
## nothing on the screen stays Russian or runs out of its place.
const English := preload("res://ui/english.gd")
var g
var failed := false
var seen := {}
var cyrillic := RegEx.create_from_string("[А-Яа-яЁё]")
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)

func files(at: String) -> Array:
	var all := []
	for d in DirAccess.get_directories_at(at):
		if d!="lab" and not d.begins_with("."): all.append_array(files(at.path_join(d)))
	for f in DirAccess.get_files_at(at):
		if f.ends_with(".gd"): all.append(at.path_join(f))
	return all

func gaps(line: String) -> Array:
	return RegEx.create_from_string("%[0-9.]*[dsf]").search_all(line).map(func(m): return m.get_string())

func book():
	var used := {}
	var quote := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	for path: String in files("res://"):
		var text := FileAccess.get_file_as_string(path)
		for line in text.split("\n"):
			if line.strip_edges().begins_with("#") or line.contains("push_warning"): continue
			for m in quote.search_all(line):
				var words := m.get_string(1).c_unescape()
				if cyrillic.search(words)==null: continue
				if path.ends_with("ui/english.gd"): continue
				if English.WORDS.has(words): used[words] = true
				elif not path.ends_with("ui/pad.gd"): check(false,"no English in %s: %s" % [path,words])
	if used.is_empty(): print("No sources here, only the screens are checked")
	else:
		for line in English.WORDS:
			if not used.has(line): check(false,"nobody says: "+line)
		print("LINES ",used.size())
	for line: String in English.WORDS:
		if gaps(line)!=gaps(English.WORDS[line]): check(false,"other gaps: "+line)

## All words on the screen now, as the player sees them.
func read(where: String):
	await process_frame
	await process_frame
	var n := 0
	for node in root.find_children("*","Control",true,false):
		if not (node is Label or node is Button) or not node.is_visible_in_tree() or not node.text: continue
		var words: String = node.text if node.auto_translate_mode==Node.AUTO_TRANSLATE_MODE_DISABLED else node.tr(node.text)
		if words=="Русский": continue
		n += 1
		if seen.has(where+words): continue
		seen[where+words] = true
		if words!="Language / Язык" and cyrillic.search(words): check(false,"%s is still Russian: %s" % [where,words])
		var font: Font = node.get_theme_font("font")
		var px: int = node.get_theme_font_size("font_size")
		var wide := font.get_string_size(words.get_slice("\n",0),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		if node is Button:
			if wide>node.size.x-10. and not node is CheckBox: check(false,"%s, a narrow button: %s" % [where,words])
			continue
		if node.autowrap_mode!=TextServer.AUTOWRAP_OFF: continue
		# The nearest panel, or the whole screen.
		var box: Control = node.get_parent()
		while box and not box is Panel and box.get_parent() is Control: box = box.get_parent()
		var edge: float = box.global_position.x+box.size.x if box is Panel else 1280.
		var left: float = node.global_position.x
		if node.horizontal_alignment==HORIZONTAL_ALIGNMENT_CENTER: left += (node.size.x-wide)*.5
		elif node.horizontal_alignment==HORIZONTAL_ALIGNMENT_RIGHT: left += node.size.x-wide
		if left+wide>edge+1. or left<(box.global_position.x if box is Panel else 0.)-1.: check(false,"%s, out of place by %d: %s" % [where,ceili(left+wide-edge),words])
	check(n>3,"%s: %d lines" % [where,n])

func run():
	book()
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	g = current_scene
	g.night = 17
	g.crowd = 0
	g.clingy = 0
	g.polite = 0
	g.eventful = 0
	g.errands = 0
	g.cook = 0
	g.fate = 0
	var o = g.hud.options
	check(o.russian() and TranslationServer.get_locale()=="ru" and g.title.buttons[0].tr("Играть")=="Играть","from the project it starts in Russian")
	g.journal.wins = 1
	g.title.other.pressed.emit()
	check(not o.russian() and TranslationServer.get_locale()=="en" and g.title.other.text=="Русский","one button makes it English")
	o.read()
	check(o.values.lang==o.ENGLISH,"it is remembered")
	await read("menu")
	g.title.show_about(true)
	await read("about")
	g.title.show_about(false)
	o.restore()
	check(not o.russian(),"the usual settings keep the language")
	g.title.settings()
	await read("settings")
	o.close()
	g.title.play.emit()
	var fit = g.fitting
	g.journal.rounds = 12
	for place in 3:
		for i in 6:
			fit.choose(i,1)
		fit.next_level()
		fit.next_place()
		await read("fitting")
	for i in 9:
		fit.choose(4,1)
		fit.choose(5,1)
		fit.choose(1,1)
		await read("fitting")
	fit.toggle_run()
	await read("fitting")
	fit.toggle_book()
	await read("diary")
	fit.next_page()
	await read("diary")
	g.chronicle.nights.clear()
	g.chronicle.nights.append({"day":"","end":2,"level":2,"place":2,"omen":0,"time":3599,"spare":1,"falls":3,"pair":5,"revived":9,"item":599,"half":599,"brew":3599,"bell":3599,"lull":3599,"lull_at":3599})
	fit.next_page()
	await read("diary")
	g.journal.met = (1<<12)-1
	fit.next_page()
	await read("diary")
	fit.toggle_book()
	fit.open_net()
	await read("room")
	fit.back()
	fit.apply()
	g.begin()
	g.hunt.set_physics_process(false)
	var p = g.player
	g.hud.info.show()
	await read("forest")
	for lesson in preload("res://world/primer.gd").LESSONS:
		g.hud.show_lesson(lesson[1],lesson[2],g.tr("%d из %d") % [1,7],false)
		await read("lesson")
	var key := InputEventKey.new()
	key.keycode = KEY_Q
	key.physical_keycode = KEY_Q
	key.pressed = true
	Input.parse_input_event(key)
	await read("guide")
	g.kettle.items[0].claim(p)
	await read("in hand")
	for i in range(1,8):
		p.magic.cooldown.fill(0.)
		p.magic.bag.assign([i%2==0])
		g.cast_spell(i,false)
		await read("spell %d" % i)
		p.magic.reset()
	# Everything that is only ever a passing message must fit in one line.
	var font: Font = g.hud.notice.get_theme_font("font")
	for line: String in English.WORDS:
		var words: String = English.WORDS[line]
		if font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x>1260. and not words.contains("firewall") and not words.contains("Firewall"): check(false,"too long for a message: "+words)
	for omen in preload("res://world/omens.gd").NIGHTS:
		g.hud.show_omen(omen.name,omen.hint)
		await read("odd night")
	for kind in [1,2,3]:
		g.errand.reset()
		g.errand.kind = kind
		for i in 3: g.kettle.done = 3
		g.errand.begin()
		await read("task %d" % kind)
	g.errand.reset()
	g.kettle.done = 0
	p.reset_at(Vector3(0,.05,-9))
	p.bound = 2.
	await read("claws")
	p.bound = 0.
	g.toggle_pause()
	await read("pause")
	g.toggle_pause()
	# A bundle of pad buttons instead of keys, in English too.
	check(g.pad.say("Press 1. Mash Space, Hold Q, LMB to throw")=="pick 1 and press (RT). Mash (A), Hold (↑), (→) to throw","the gamepad speaks English")
	g.pad.use(true)
	await read("gamepad")
	g.pad.use(false)
	for lost in [true,false]:
		g.begin()
		g.hunt.set_physics_process(false)
		g.finish_round(lost)
		for i in 90: await process_frame
		if not g.hud.menu.visible: g.toggle_pause()
		await read("the end")
	# Every silly title, at its own place.
	var deeds := FileAccess.get_file_as_string("res://world/deeds.gd")
	for m in RegEx.create_from_string("return \"([^\"%]+)\"").search_all(deeds):
		g.hud.show_report(m.get_string(1),"",g.chronicle.nights[-1])
		await read("the end")
	o.step("lang")
	check(o.russian() and g.hud.continue_button.tr("Продолжить")=="Продолжить" and g.hud.session.tr("Котёл")=="Котёл","and back to Russian")
	if not failed: print("PASS ENGLISH")
	g.exit_walk(1 if failed else 0)
