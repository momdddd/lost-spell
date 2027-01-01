extends SceneTree
const Wizard := preload("res://actors/wizard.gd")
var errors := 0

func _initialize():
	call_deferred("run")

func verify(ok: bool, label: String):
	if not ok:
		push_error(label)
		errors+=1

func key(code: Key):
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()

func click(pos: Vector2):
	var m := InputEventMouseMotion.new()
	m.position = pos
	root.push_input(m,true)
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = pos
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		root.push_input(e,true)

func run():
	var original := Wizard.saved()
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	current_scene.title.play.emit()
	var room=current_scene.fitting
	var player=current_scene.player
	await process_frame
	verify(paused and room.visible and room.hero.look==original,"Initial state")
	for k in 3:
		for shoe in 3:
			for mood in 4:
				for dye in 3:
					room.refresh([k,shoe,mood,dye])
					var reference=Wizard.SUITS[shoe].instantiate()
					verify(room.hero.pieces.ShoeL.mesh==reference.get_node("ShoeL").mesh,"Footwear")
					reference.free()
					for j in 8:
						room.hero.animate(.05,5.65,j>3,3.,6.)
						verify(room.hero.offset.length()<=.129,"Tip bound")
						verify(room.hero.pieces.ShoeL.transform.is_finite(),"Motion")
	room.refresh([0,0,0,0])
	key(KEY_RIGHT)
	verify(room.hero.look==[1,1,0,0],"Change outfit")
	click(Vector2(1175,240))
	verify(room.hero.look[1]==2,"Mouse selects shoes")
	room.choose(2,1)
	room.choose(3,1)
	room.toggle_zoom()
	key(KEY_SPACE)
	verify(room.moving and room.zoom,"Run and zoom")
	click(Vector2(1000,611))
	await process_frame
	verify(not paused and not room.visible and player.avatar.look==[1,2,1,1],"Enter")
	verify(Wizard.saved()==[1,2,1,1],"Local save")
	key(KEY_V)
	for i in 12: await physics_frame
	verify(player.third and player.chase.current and not player.focus.visible and player.avatar.visible,"Third person camera")
	key(KEY_TAB)
	verify(paused and room.visible,"Open fitting")
	key(KEY_ESCAPE)
	verify(not paused and not room.visible and not current_scene.hud.menu.visible,"Escape closes only fitting")
	key(KEY_V)
	verify(not player.third and player.view.current and player.focus.visible and not player.avatar.visible,"First person camera")
	key(KEY_ESCAPE)
	verify(paused and current_scene.hud.menu.visible,"Pause")
	key(KEY_TAB)
	verify(not room.visible,"No fitting during pause")
	key(KEY_ESCAPE)
	player.avatar.dress(original)
	player.avatar.save()
	print("PASS WIZARDS 108 styles" if errors==0 else "ERRORS "+str(errors))
	current_scene.exit_walk(1 if errors else 0)
