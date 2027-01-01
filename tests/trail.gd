extends SceneTree
## Simulates the controller at 60 Hz and walks the actual physics shapes without shortcuts.
const Woods := preload("res://world/woods.gd")
const Trail := preload("res://world/trail.gd")
const Walker := preload("res://actors/walker.gd")
var game: Trail
var hero: Walker
var failed := false
var steps := 0
var landings := 0

func _initialize() -> void:
	call_deferred("run")

func verify(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error("FAIL: "+reason)

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	game.hud._input(event)

func advance(axis: Vector2, sprint := false) -> void:
	hero.walk(axis,sprint,1.0/60)
	steps += 1
	await physics_frame

func jump_checks() -> void:
	verify(InputMap.action_get_events("jump")[0].physical_keycode==KEY_SPACE,"Space mapping")
	hero.landed.connect(func(_speed: float): landings += 1)
	var start := hero.position
	var peak := 0.0
	var air_ticks := 0
	var sounds_before := game.audio.step_index
	hero.request_jump()
	for i in 65:
		if i==10: hero.request_jump() # Early in the air, must expire without a second jump.
		await advance(Vector2.ZERO)
		peak = maxf(peak,hero.position.y-start.y)
		if not hero.is_on_floor(): air_ticks+=1
	print("Jump: %.2f m, %d ticks in air, %d landing" % [peak,air_ticks,landings])
	verify(peak>0.65 and peak<0.85 and air_ticks>=32 and air_ticks<=39,"Jump arc")
	verify(landings==1 and hero.is_on_floor() and hero.position.distance_to(start)<0.03,"Single landing")
	verify(game.audio.step_index==sounds_before,"Spurious footsteps")
	hero.request_jump()
	await advance(Vector2.ZERO)
	for i in 54:
		if not hero.is_on_floor() and hero.velocity.y< -3.0 and hero.position.y<0.18:
			hero.request_jump()
			break
		await advance(Vector2.ZERO)
	for i in 52: await advance(Vector2.ZERO)
	verify(landings==3 and hero.is_on_floor(),"Buffered landing jump")
	for i in 21: await advance(Vector2.UP,true)
	start = hero.position
	hero.request_jump()
	sounds_before = game.audio.step_index
	for i in 42:
		await advance(Vector2.UP,true)
		if not hero.is_on_floor():
			verify(game.audio.step_index==sounds_before,"Ran in mid-air")
	verify(landings==4 and start.z-hero.position.z>3.5,"Running jump")
	hero.reset_at(Woods.SPAWN)
	for i in 12: await advance(Vector2.ZERO)

func sound_checks() -> void:
	verify(game.audio.steps.bus==&"Footsteps" and game.audio.landing.bus==&"Footsteps","Movement routing")
	verify(game.audio.bell.bus==&"Magic" and game.audio.crack.bus==&"Forest","Positional routing")
	var saved := game.audio.levels.duplicate()
	var enabled := game.audio.enabled
	for group in saved:
		var index := AudioServer.get_bus_index(group)
		verify(index>0,"Missing bus "+group)
		game.hud.volume_sliders[group].value = 0
		verify(AudioServer.is_bus_mute(index),"Mute "+group)
		game.hud.volume_sliders[group].value = 50
		verify(not AudioServer.is_bus_mute(index) and absf(AudioServer.get_bus_volume_db(index)+6.02)<0.1,"Gain "+group)
		game.hud.volume_sliders[group].value = saved[group]
	game.hud.sound.button_pressed = not enabled
	verify(AudioServer.is_bus_mute(0)==enabled,"Master mute")
	game.hud.sound.button_pressed = enabled
	verify(game.audio.levels==saved and AudioServer.is_bus_mute(0)==(not enabled),"Restore volume")

func stride_to(target: Vector2,sprint: bool) -> void:
	# This bot runs past the listener in the open. It checks the route, so the
	# third catch must not end its round. tests/round.gd covers that rule.
	hero.falls = 0
	for tick in 360:
		if hero.bound>0.:
			# Dragged off the trail: wait, then walk back by the listener's map.
			while hero.bound>0. and not paused: await advance(Vector2.ZERO,false)
			var way: PackedVector2Array = game.hunt.routes.path(Vector2(hero.position.x,hero.position.z),target)
			for i in range(1,way.size()-2,2): await stride_to(way[i],false)
		var diff := target-Vector2(hero.position.x,hero.position.z)
		if diff.length() < 0.37 or paused: return
		hero.rotation.y = atan2(-diff.x,-diff.y)
		await advance(Vector2.UP,sprint and diff.length()>0.74)
		if hero.position.y < -1.6:
			verify(false,"Fell through ground")
			return
	verify(false,"Blocked at %s heading to %s" % [hero.position,target])

func routes(backwards: bool) -> void:
	game.begin()
	verify(not game.site.portal_open and not game.site.veil.visible,"Portal open at start")
	for i in range(1,5): await stride_to(Woods.TRACK[i],false)
	var path := range(5,16)
	if backwards: path.reverse()
	for i in path:
		await stride_to(Woods.TRACK[i],true)
		if i==10:
			verify(game.hud.context.visible, "No interaction prompt at bell")
			key(KEY_E)
			verify(game.state==Trail.Phase.RETURN and game.site.awakened,"Bell not activated")
			key(KEY_E)
			verify(game.state==Trail.Phase.RETURN,"Double input")
	await stride_to(Woods.TRACK[4],true)
	for i in [3,2]: await stride_to(Woods.TRACK[i],false)
	await stride_to(Vector2(2.7,-.3),false)
	await process_frame
	verify(not paused and not game.portal_open,"Left without the brew")
	game.kettle.done = 3
	await process_frame
	await process_frame
	verify(paused and game.state==Trail.Phase.SAFE and game.hud.menu.visible,"Missing finish screen")
	verify(game.site.portal_open and game.site.veil.visible,"Portal not shown")
	print("Walk: ",game._stamp,"  Return to camp: ",hero.position)
	if not OS.get_cmdline_user_args().has("end-screen"):
		game.hud.primary_button.pressed.emit()
		verify(not paused and game.state==Trail.Phase.SEEK and not game.site.awakened,"Replay failed")
		verify(hero.position.is_equal_approx(Woods.SPAWN),"Wrong restart point")

func run() -> void:
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	game = current_scene
	hero = game.player
	hero.set_physics_process(false)
	for i in 15: await advance(Vector2.ZERO)
	verify(hero.is_on_floor(),"Camp has no floor")
	await jump_checks()
	verify(InputMap.action_get_events("run")[0].physical_keycode==KEY_SHIFT,"Shift mapping")
	verify(InputMap.action_get_events("north")[0].physical_keycode==KEY_W,"W mapping")
	key(KEY_E)
	verify(game.state==Trail.Phase.SEEK,"Rang the bell from camp")
	key(KEY_F)
	verify(not hero.light.visible and not hero.jewel.visible,"Wand switch")
	key(KEY_H)
	verify(not game.hud.hud.visible,"Hide HUD")
	key(KEY_H)
	key(KEY_ESCAPE)
	verify(paused and not hero.accepts_input and game.hud.menu.visible,"Pause")
	sound_checks()
	key(KEY_F)
	verify(not hero.lit,"Interaction while paused")
	game.hud.sensitivity.value = 1.5
	game.hud.sway.button_pressed = false
	verify(hero.sensitivity==1.5 and not hero.sway_enabled,"Settings")
	key(KEY_ESCAPE)
	verify(not paused and hero.accepts_input,"Resume")
	hero.look(Vector2(231,30000))
	verify(hero.rotation.y<0 and is_equal_approx(hero.view.rotation.x,-hero.PITCH_LIMIT),"Mouse limits")
	hero.reset_at(Woods.SPAWN)
	for i in 60: await advance(Vector2.UP)
	var walked := hero.distance_walked
	verify(walked>2.85 and walked<=3.27,"Walking speed")
	for i in 60: await advance(Vector2.UP,true)
	verify(hero.distance_walked-walked>5.25,"Running speed")
	hero.reset_at(Vector3(0,0.05,1.05))
	hero.rotation.y = PI/2
	hero.request_jump()
	for i in 60: await advance(Vector2.UP,true)
	verify(hero.position.distance_to(Woods.FIRE)>1.18 and hero.position.x< -0.5,"Walked through cauldron")
	var closest := game.woods.trunks[0]
	var anchor := Vector2(-1.4,-8)
	for trunk in game.woods.trunks:
		if Vector2(trunk.x,trunk.z).distance_to(anchor)<Vector2(closest.x,closest.z).distance_to(anchor):
			closest = trunk
	hero.reset_at(Woods.from_point(anchor)+Vector3.UP*0.123)
	var delta := Vector2(closest.x,closest.z)-anchor
	hero.rotation.y = atan2(-delta.x,-delta.y)
	var nearest := INF
	for i in 100:
		await advance(Vector2.UP,true)
		nearest = minf(nearest,Vector2(hero.position.x-closest.x,hero.position.z-closest.z).length())
	print("Tree at ",closest,"  Minimum distance ", nearest)
	verify(nearest > 0.5 and nearest<1.0,"Tree did not stop player")
	await routes(false)
	await routes(true)
	print("Ticks ",steps,"  Tree count ",game.woods.trunks.size())
	if not failed: print("PASS TRAIL, both directions")
	game.exit_walk(1 if failed else 0)
