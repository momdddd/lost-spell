extends SceneTree
## The night is written down as it went: steps, the longest lull, how it ended.
const Chronicle := preload("res://world/chronicle.gd")
var failed := false
var g
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func frames(n := 3):
	for i in n: await process_frame
func erase(): DirAccess.remove_absolute(ProjectSettings.globalize_path(Chronicle.SAVE))
func run():
	erase()
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	g = current_scene
	# Standing in the menus is not a night.
	await frames(2400)
	g.title.play.emit()
	await frames(2400)
	g.fate = 0
	g.crowd = 0
	g.clingy = 0
	g.polite = 0
	g.eventful = 0
	g.errands = 0
	g.cook = 0
	g.begin()
	g.player.set_physics_process(false)
	g.hunt.set_physics_process(false)
	var c = g.chronicle
	check(c.nights.is_empty(),"menus are not written down")
	await frames(600)
	g.kettle.done = 1
	await frames(1800)
	g.kettle.done = 3
	await frames(60)
	g.player.falls = 1
	await frames(300)
	g.ring_bell(g.player)
	g.player.reset_at(g.Woods.BELL+Vector3(0,.05,1.9))
	g.ring_bell()
	await frames(60)
	g.player.reset_at(g.Woods.GATE+Vector3(.2,.05,0))
	await frames()
	check(g.state==g.Phase.SAFE and c.nights.size()==1,"a win is one line")
	var n: Dictionary = c.nights[0]
	print(n)
	check(n.end==Chronicle.End.WON and n.falls==1 and n.pair==0 and n.revived==0,"how it ended")
	check(absi(n.item-10)<=1 and absi(n.half-40)<=1 and absi(n.brew-40)<=1 and absi(n.bell-46)<=1 and n.time>=n.bell,"when it happened")
	check(absi(n.lull-30)<=1 and absi(n.lull_at-10)<=1,"the longest lull")
	check(g.hud.steps.visible and g.hud.steps.text.contains("0:10") and g.hud.calm.text.contains("0:30"),"shown at the end")
	g._continue()
	g._restart()
	check(c.nights.size()==1 and c.item<0. and c.lull==0.,"a finished night is not also given up")
	g.toggle_pause()
	check(not g.hud.steps.visible and not g.hud.calm.visible,"an ordinary pause has no numbers")
	g._continue()
	await frames(300)
	g._restart()
	check(c.nights.size()==1,"five seconds do not count")
	await frames(2100)
	g._restart()
	check(c.nights.size()==2 and c.nights[1].end==Chronicle.End.LEFT and c.nights[1].item==-1,"a dropped night is noted")
	# A chase is not boring.
	g.hunt.mode = g.hunt.Mode.FOLLOW
	await frames(600)
	check(c.lull<1.,"no lull in a chase, %.1f" % c.lull)
	g.hunt.mode = g.hunt.Mode.WAIT
	g.player.falls = 3
	await frames()
	check(g.taken and c.nights.size()==3 and c.nights[2].end==Chronicle.End.TAKEN,"taken by the listener")
	# The diary shows the newest first.
	g._continue()
	g.open_fitting()
	g.fitting.toggle_book()
	check(g.fitting.awards.visible and not g.fitting.past.visible,"awards come first")
	g.fitting.page_button.pressed.emit()
	check(g.fitting.wardrobe.visible and not g.fitting.past.visible,"more awards on the second page")
	g.fitting.page_button.pressed.emit()
	check(g.fitting.past.visible and g.fitting.past_lines[0].text.begins_with("Поймали") and g.fitting.past_lines[6].text.begins_with("Победа") and g.fitting.past_lines[9].text=="","three nights on the page")
	g.fitting.toggle_book()
	check(g.fitting.panel.visible and not g.fitting.book.visible,"and back")
	var again = Chronicle.new()
	check(again.nights==c.nights,"read back from disk")
	for i in 40: again.nights.append(n)
	again._closed = false
	again._write(g,Chronicle.End.LEFT)
	check(Chronicle.new().nights.size()==Chronicle.KEEP,"only the last ones are kept")
	# Strange values are tamed, a damaged file is left alone.
	var cfg := ConfigFile.new()
	cfg.set_value("nights","list",[5,{"end":99,"level":"x","place":-4,"day":7}])
	cfg.save(Chronicle.SAVE)
	var odd = Chronicle.new()
	check(odd.nights.size()==1 and odd.nights[0].end==3 and odd.nights[0].level==0 and Chronicle.headline(odd.nights[0])!="","strange values")
	var f := FileAccess.open(Chronicle.SAVE,FileAccess.WRITE)
	f.store_string("[nights\nlist=oops")
	f.close()
	print("The next parse error is expected")
	var broken = Chronicle.new()
	broken._write(g,Chronicle.End.LEFT)
	check(broken.nights.size()==1 and FileAccess.get_file_as_string(Chronicle.SAVE).contains("oops"),"damaged file is kept")
	erase()
	if not failed: print("PASS CHRONICLE")
	g.exit_walk(1 if failed else 0)
