extends SceneTree
## Control path only. This test never opens a device.
var failed := false
var g
var v
var m

func _initialize(): call_deferred("run")

func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)

func key(down: bool):
	var e := InputEventKey.new()
	e.physical_keycode = KEY_T
	e.pressed = down
	g._input(e)

func attempt(code: String):
	key(true)
	v._receive("O")
	v._receive("h")
	key(false)
	v._receive(code)

func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	v = g.voice
	m = g.player.magic
	check(v.phase==v.Phase.OFF and not v.toggle.button_pressed and v.process.is_empty(),"off on launch")
	attempt("1")
	check(not m.code,"no command while disabled")
	v._enter(v.Phase.LOADING)
	v._receive("R")
	key(true)
	v._receive("O")
	v._receive("g")
	check(v.sub.text=="Вейкапиус  ·  Спидариус  ·  Трансириус","spoken words in spell order")
	check(v.sub.position.x+v.sub.get_minimum_size().x<=v.panel.size.x-6,"voice hint fits")
	check(v.volume>.5 and v.phase==v.Phase.HELD and not m.code,"meter before release")
	key(false)
	v._receive("1")
	check(m.code==1 and v.phase==v.Phase.READY,"voice lift")
	m.apply(0,0.)
	v._receive("3")
	check(not m.code,"stale response ignored")
	attempt("1")
	check(not m.code,"cooldown")
	for i in [2,3]:
		m.reset()
		attempt(str(i))
		check(m.code==i,"voice spell "+str(i))
	m.reset()
	for code in ["S","M","L","0"]:
		attempt(code)
		check(not m.code and v.phase==v.Phase.READY,"recovery "+code)
	key(true)
	g.toggle_pause()
	v._receive("3")
	check(not m.code and v.phase==v.Phase.DRAIN,"cancel on menu")
	g.toggle_pause()
	v._receive("X")
	key(true)
	key(false)
	g.player.bound = 3.
	v._receive("2")
	g.player.bound = 0.
	v._receive("X")
	check(not m.code,"roots cancel pending recognition")
	key(true)
	g.open_fitting()
	v._receive("3")
	check(not m.code and v.phase==v.Phase.DRAIN,"fitting cancels capture")
	v._receive("X")
	g.begin()
	key(true)
	v.enable(false)
	v._receive("1")
	check(not m.code and not v.panel.visible,"disabled and hidden")
	g.cast_spell(1,false)
	check(m.code==1,"keyboard still works")
	if not failed: print("PASS VOICE")
	g.exit_walk(1 if failed else 0)
