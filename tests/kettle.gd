extends SceneTree
const Woods := preload("res://world/woods.gd")
const Item := preload("res://items/ingredient.gd")
var errors := 0
var game
var k
var player

func _initialize(): call_deferred("run")
func check(ok: bool, why: String) -> void:
	if not ok:
		errors += 1
		push_error("FAIL "+why)
func press(code: Key):
	for flag in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = flag
		Input.parse_input_event(e)
		Input.flush_buffered_events()
func frames(n: int):
	for i in n: await physics_frame

func run():
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	current_scene.title.play.emit()
	game = current_scene
	game.errands = 0
	game.cook = 0
	game.errand.reset()
	k = game.kettle
	player = game.player
	press(KEY_ENTER)
	await frames(8)
	var mushroom = k.items[0]
	var crystal = k.items[1]
	var other := CharacterBody3D.new()
	game.add_child(other)
	other.position = player.position+Vector3.RIGHT
	check(game.hud.key_hint.text.contains(mushroom.title),"Spawn prompt")
	check(not k.take(player,crystal),"Out of reach")
	press(KEY_E)
	check(k.owned(player)==mushroom and player.hand_spell.visible,"First pickup")
	check(not k.take(other,mushroom) and not k.take(player,crystal),"No duplication")
	check(not k.add_to_pot(player),"No remote deposit")
	other.position.z -= 4.
	check(not k.hand_over(player,other),"Too far to transfer")
	other.position.z += 4.
	check(k.hand_over(player,other) and k.owned(other)==mushroom and k.owned(player)==null and not player.carried,"Hand-off")
	check(k.hand_over(other,player) and player.carried==mushroom.art.mesh,"Return")
	press(KEY_V)
	await frames(8)
	check(player.third and player.hand_spell.visible and player.hand_spell.position.x<-.5,"Third person")
	press(KEY_ESCAPE)
	press(KEY_E)
	check(k.owned(player)==mushroom,"Pause guard")
	press(KEY_ESCAPE)
	press(KEY_V)
	press(KEY_E)
	await frames(45)
	check(not player.carried and mushroom.state==Item.State.FREE and not mushroom.freeze,"Release")
	check(mushroom.position.y>.10 and mushroom.position.y<.4,"Floor")
	press(KEY_R)
	await frames(3)
	check(mushroom.position.is_equal_approx(mushroom.home),"Recall")
	press(KEY_E)
	var click := InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	if DisplayServer.get_name()=="headless":
		game.drop(true)
	else:
		Input.parse_input_event(click)
		Input.flush_buffered_events()
	await frames(18)
	print("Throw ",mushroom.position," velocity ",mushroom.linear_velocity)
	check(mushroom.tossed and mushroom.position.z<4.0 and mushroom.position.y>.56,"Throw")
	var before: Vector3 = mushroom.position
	press(KEY_TAB)
	await frames(8)
	check(mushroom.position.is_equal_approx(before),"No physics in fitting")
	press(KEY_TAB)
	mushroom.age=45.
	await frames(4)
	check(not mushroom.tossed and mushroom.freeze and mushroom.position.distance_to(mushroom.home)<.01,"Timeout")
	# A thin wall between two nearby players prevents pickup and transfer.
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape=BoxShape3D.new()
	col.shape.size=Vector3(3,3,.1)
	wall.add_child(col)
	game.add_child(wall)
	wall.position=Vector3(0,1,5.7)
	other.position=Vector3(0,0,5.)
	await frames(3)
	check(not k.take(player,mushroom),"Pickup through wall")
	check(k.take(other,mushroom) and not k.hand_over(other,player),"Transfer through wall")
	other.position=Vector3(.1,0,5.37)
	check(k.toss(other,Vector3.BACK,true),"Release in front of wall")
	await frames(6)
	check(mushroom.position.z<5.66,"Throw through wall")
	wall.queue_free()
	game.begin()
	await frames(4)
	for i in 3:
		var item=k.items[i]
		player.position=item.home+Vector3(0,-.2,.8)
		await frames(4)
		press(KEY_E)
		check(k.owned(player)==item,"Picked "+item.title)
		player.position=Vector3(-1.4,.02,3.1)
		await frames(4)
		press(KEY_E)
		check(k.done==i+1 and not player.carried and not item.visible,"Deposited "+item.title)
		check(not k.add_to_pot(player) and not k.take(other,item),"No double counting")
	await frames(4)
	check(k.completed and k.shine.visible and game.hud.objective.text.contains("колокол"),"Recipe complete")
	game.begin()
	await frames(3)
	check(k.done==0 and not k.shine.visible and not k.completed and k.items.all(func(it):return it.visible==k.wanted(it)),"Replay")
	print("PASS KETTLE" if not errors else "%d failed"%errors)
	game.exit_walk(1 if errors else 0)
