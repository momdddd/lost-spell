extends SceneTree
## The whole way with a gamepad: menu, fitting room, forest, pause and back to
## the keyboard. Sticks move the mage only where the mouse can be captured, so
## run it once headless and once on a screen.
var g
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func frames(n := 3):
	for i in n: await process_frame
func button(b: JoyButton, down: bool):
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	e.pressure = 1. if down else 0.
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	Input.flush_buffered_events()
func tap(b: JoyButton):
	button(b,true)
	await frames()
	button(b,false)
	await frames()
func axis(a: JoyAxis, v: float):
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func focus() -> Control:
	return root.gui_get_focus_owner()
func run():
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
	var pad = g.pad
	var p = g.player
	await frames(4)
	check(not pad.using,"quiet without a pad")
	await tap(JOY_BUTTON_DPAD_DOWN)
	check(pad.using and focus()==g.title.buttons[1],"the cross walks through the menu")
	await tap(JOY_BUTTON_DPAD_UP)
	await tap(JOY_BUTTON_A)
	check(g.fitting.visible and not g.title.visible,"A starts")
	await frames()
	check(focus()==g.fitting.go,"the door to the forest is lit")
	await tap(JOY_BUTTON_DPAD_UP)
	check(focus()!=g.fitting.go and focus() is Button and focus().is_visible_in_tree(),"other buttons can be reached")
	g.fitting.open_net()
	await frames()
	check(g.fitting.net.is_ancestor_of(focus()),"the room panel has focus")
	await tap(JOY_BUTTON_B)
	check(not g.fitting.net.visible and g.fitting.visible,"B goes back one step")
	g.fitting.toggle_book()
	await frames()
	check(g.fitting.book.is_ancestor_of(focus()),"so has the diary")
	await tap(JOY_BUTTON_B)
	check(not g.fitting.book.visible,"B closes it")
	g.fitting.go.grab_focus()
	await tap(JOY_BUTTON_A)
	check(pad.playing(),"into the forest")
	await frames(4)
	g.hunt.set_physics_process(false)
	check(g.hud.context!=null and pad._boxes.any(func(l): return l.text=="L3") and pad._boxes.all(func(l): return l.text in pad.BOXES.values()),"%d hints name pad buttons" % pad._boxes.size())
	var lit: bool = p.lit
	await tap(JOY_BUTTON_Y)
	check(p.lit!=lit,"Y is the light")
	check(pad.chosen==1 and pad.frame.visible,"a spell is chosen")
	await tap(JOY_BUTTON_LEFT_SHOULDER)
	check(pad.chosen==7,"the bar goes round")
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(pad.chosen==2,"and back")
	p.magic.bag.assign([false])
	axis(JOY_AXIS_TRIGGER_RIGHT,.9)
	await frames()
	check(p.magic.code==2 and g.deeds.casts==1,"the right trigger casts once")
	check(g.hud.effect_hint.text.contains("(B) снять"),"and B is named to undo it")
	axis(JOY_AXIS_TRIGGER_RIGHT,0.)
	await tap(JOY_BUTTON_B)
	check(p.magic.code==0,"B undoes")
	var f = g.pair.friends[0]
	f.present = true
	f.position = p.position-p.basis.z*3.
	p.view.rotation.x = 0.
	p.magic.cooldown.fill(0.)
	p.magic.bag.assign([false])
	axis(JOY_AXIS_TRIGGER_LEFT,.9)
	axis(JOY_AXIS_TRIGGER_RIGHT,.9)
	await frames()
	check(p.magic.code==0 and f.magic.code==2,"the left trigger means a friend")
	f.forget()
	axis(JOY_AXIS_TRIGGER_LEFT,0.)
	axis(JOY_AXIS_TRIGGER_RIGHT,0.)
	g.kettle.items[0].claim(p)
	await tap(JOY_BUTTON_DPAD_RIGHT)
	check(g.kettle.items[0].tossed,"right on the cross throws")
	button(JOY_BUTTON_DPAD_UP,true)
	await frames()
	check(g.hud.guide.visible,"up shows the way")
	button(JOY_BUTTON_DPAD_UP,false)
	await frames()
	check(not g.hud.guide.visible,"while it is held")
	await tap(JOY_BUTTON_DPAD_DOWN)
	check(g.hunt.recharge>0.,"down throws a stone")
	# The wheel of gestures: the left trigger and up, then the right stick.
	axis(JOY_AXIS_TRIGGER_LEFT,.9)
	button(JOY_BUTTON_DPAD_UP,true)
	await frames()
	check(g.wheel.on and g.wheel.centre.text.contains("(LT ↑)"),"the wheel opens and names the button")
	axis(JOY_AXIS_RIGHT_X,1.)
	for i in 400:
		await process_frame
		if g.wheel.chosen in [2,3]: break
	check(g.wheel.chosen in [2,3],"the stick leans to the right")
	axis(JOY_AXIS_RIGHT_X,0.)
	g.wheel.push(Vector2(-300,-50))
	g.wheel.pointer = Vector2(0,-80)
	g.wheel.push(Vector2.ZERO)
	button(JOY_BUTTON_DPAD_UP,false)
	axis(JOY_AXIS_TRIGGER_LEFT,0.)
	await frames()
	check(p.gesture==1 and not g.wheel.on,"letting go waves")
	g.gestures.reset()
	await tap(JOY_BUTTON_RIGHT_STICK)
	check(p.third,"the camera")
	await tap(JOY_BUTTON_RIGHT_STICK)
	if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		p.reset_at(Vector3(0,.05,6.))
		p.rotation.y = 0.
		axis(JOY_AXIS_LEFT_Y,-.5)
		for i in 30: await physics_frame
		check(p.quiet and p.velocity.z<-1.2 and p.velocity.z>-1.8,"half a tilt is a silent step, %.2f m/s" % p.velocity.z)
		axis(JOY_AXIS_LEFT_Y,-1.)
		for i in 20: await physics_frame
		check(not p.quiet and p.velocity.z<-2.8,"full tilt walks")
		await tap(JOY_BUTTON_LEFT_STICK)
		for i in 12: await physics_frame
		check(p.velocity.z<-4.6,"a pressed stick runs, %.2f m/s" % p.velocity.z)
		axis(JOY_AXIS_LEFT_Y,0.)
		await frames(4)
		check(not pad.dash,"until it is let go")
		var turn: float = p.rotation.y
		axis(JOY_AXIS_RIGHT_X,1.)
		await frames(8)
		axis(JOY_AXIS_RIGHT_X,0.)
		check(angle_difference(turn,p.rotation.y)<-.05,"the right stick looks right")
		print("STICKS")
	p.bound = 7.
	g.hunt.mode = g.hunt.Mode.RETREAT
	await frames()
	await tap(JOY_BUTTON_A)
	check(g.hunt.tugs[0]==1,"A struggles")
	p.bound = 0.
	await frames()
	check(pad.say("Удерживай Q. Нажми E, жми Пробел, C камешек")=="Удерживай (↑). Нажми (X), жми (A), (↓) камешек","texts are translated")
	check(pad.say(pad.say("Нажми E   ·   X снять"))=="Нажми (X)   ·   (B) снять","only once")
	check(pad.say("посмотри на него и нажми 7")=="посмотри на него и выбери 7 и нажми (RT)","spells too")
	check(pad.say("ХА ДЕН ДЪК! LOST SPELL")=="ХА ДЕН ДЪК! LOST SPELL","names are left alone")
	await tap(JOY_BUTTON_START)
	check(g.hud.menu.visible and g.hud.menu.is_ancestor_of(focus()),"Start opens the pause")
	g.hud.options.open()
	await frames()
	check(g.hud.options.board.is_ancestor_of(focus()),"settings have focus")
	await tap(JOY_BUTTON_B)
	check(not g.hud.options.board.visible and g.hud.menu.visible,"B closes the settings")
	await tap(JOY_BUTTON_B)
	check(not g.hud.menu.visible and pad.playing(),"B goes on")
	button(JOY_BUTTON_DPAD_UP,true)
	await frames()
	pad._plugged(0,false)
	await frames()
	check(g.hud.menu.visible and not pad.using and not Input.is_physical_key_pressed(KEY_Q),"a lost pad pauses and lets every button go")
	await tap(JOY_BUTTON_B)
	check(pad.playing(),"a found one goes on")
	var key := InputEventKey.new()
	key.keycode = KEY_K
	key.physical_keycode = KEY_K
	key.pressed = true
	Input.parse_input_event(key)
	await frames()
	check(not pad.using and not pad.frame.visible and pad._boxes.any(func(l): return l.text=="Shift"),"the keyboard takes the hints back")
	check(g.fitting.go.focus_mode==Control.FOCUS_NONE,"and the fitting room its arrows")
	# A bigger company gets a longer task.
	for n in [[1,3],[2,3],[3,4],[4,4],[5,5],[6,5]]:
		for i in 5: g.pair.friends[i].present = i<n[0]-1
		g.errand.reset()
		g.errand.kind = 1
		g.errand.begin()
		check(g.errand.goals==n[1] and g.errand.marks.filter(func(m): return m.visible).size()==n[1],"%d mages look for %d" % n)
	g.pair.friends[0].falls = 3
	g.pair.friends[0].position = Vector3(0,0,-20)
	Input.parse_input_event(_hold_q())
	await frames()
	check(g.hud.guide.text.begins_with("Друг-призрак"),"Q leads to a ghost first")
	for m in g.pair.friends: m.forget()
	if not failed: print("PASS PAD")
	g.exit_walk(1 if failed else 0)
func _hold_q() -> InputEvent:
	var key := InputEventKey.new()
	key.keycode = KEY_Q
	key.physical_keycode = KEY_Q
	key.pressed = true
	return key
