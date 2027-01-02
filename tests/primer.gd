extends SceneTree
## Lessons of the first night: shown once, done in any order, F1 puts them away.
const Journal := preload("res://world/journal.gd")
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
func key(code: Key, down: bool):
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func lesson() -> String:
	return g.primer.LESSONS[g.primer.step][0] if g.primer.step<7 else "end"
func run():
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Journal.SAVE))
	# Opened directly the forest has no lessons, so other tests are not disturbed.
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	await frames()
	check(not current_scene.primer.active and not current_scene.hud.lesson.visible,"no lessons without the fitting screen")
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	current_scene.title.play.emit()
	g = current_scene
	await frames()
	check(g.primer.active and not g.hud.lesson.visible,"lessons wait for the fitting screen")
	g.fitting.applied.emit(g.player.avatar.look)
	g.fitting.hide()
	await frames()
	check(g.hud.lesson.visible and lesson()=="walk","the first lesson is walking")
	g.hunt.set_physics_process(false)
	# A spell cast too early is counted and its lesson is skipped later.
	g.cast_spell(1,false)
	await frames()
	check(lesson()=="walk" and g.primer.learned.has("cast"),"a spell ahead of time is remembered")
	g.player.distance_walked = 5.
	await frames(4)
	check(g.hud.lesson_done and lesson()=="walk","a tick is shown first")
	await frames(90)
	check(lesson()=="take","then the mushroom")
	var k = g.kettle
	var item = k.items[0]
	g.player.magic.apply(0,0.)
	g.player.position = item.position+Vector3(0,0,1.2)
	check(k.take(g.player,item),"mushroom in hand")
	await frames(90)
	check(lesson()=="brew","then the kettle")
	g.player.position = g.Woods.FIRE+Vector3(0,0,1.7)
	check(k.add_to_pot(g.player),"mushroom in the kettle")
	await frames(90)
	check(lesson()=="hush","the spell lesson is skipped")
	g.player.set_physics_process(false)
	g.player.quiet = true
	g.player.velocity = Vector3(1.5,0,0)
	await frames(150)
	check(lesson()=="toss","quiet steps")
	g.deeds.pebbles = 1
	await frames(90)
	check(lesson()=="seek","pebble")
	key(KEY_Q,true)
	await frames(130)
	key(KEY_Q,false)
	check(lesson()=="end" and g.hud.lesson_title.text=="Дальше сам","the last card")
	await frames(600)
	check(not g.primer.active and not g.hud.lesson.visible,"the card leaves")
	g.begin()
	await frames()
	check(g.primer.active and g.hud.lesson.visible,"an unfinished first night teaches again")
	key(KEY_F1,true)
	key(KEY_F1,false)
	await frames()
	check(not g.primer.active and not g.hud.lesson.visible,"F1 puts the lessons away")
	g.begin()
	await frames()
	check(not g.primer.active,"and they stay away")
	g.primer.dismissed = false
	g.journal.rounds = 1
	g.begin()
	await frames()
	check(not g.primer.active,"no lessons on the second night")
	if not failed: print("PASS First-night lessons")
	g.exit_walk(1 if failed else 0)
