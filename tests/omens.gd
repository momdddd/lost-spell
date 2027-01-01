extends SceneTree
## Every odd night changes exactly what its card promises.
const Woods := preload("res://world/woods.gd")
var g
var p
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func frames(n := 3):
	for i in n: await process_frame
func start(n: int):
	g.fate = n
	g._restart()
	await frames()
func jump() -> float:
	p.reset_at(Woods.SPAWN)
	for i in 10:
		p.walk(Vector2.ZERO,false,1./60.)
		await physics_frame
	var low: float = p.position.y
	var top := low
	p.request_jump()
	for i in 110:
		p.walk(Vector2.ZERO,false,1./60.)
		await physics_frame
		top = maxf(top,p.position.y)
	return top-low
func hears(from: float) -> bool:
	g.hunt.mode = g.hunt.Mode.WAIT
	g.hunt.focus = 0.
	g.hunt.spot = Vector2(0.,-12.-from)
	p.position = Woods.pos(0.,-12.)
	p.velocity = Vector3(5.6,0,0)
	g.hunt.steps[0] = 1.4
	g.hunt.airtime[0] = 0.
	g.hunt._listen(0,1./60.)
	return g.hunt.mode==g.hunt.Mode.FOLLOW
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	p.set_physics_process(false)
	g.hunt.set_physics_process(false)
	await frames()
	check(g.omen==0 and g.hud.omen.text=="" and g.hud.card_left==0.,"ordinary night has no card")
	var usual: float = await jump()
	var far: float = g._env.fog_depth_end
	check(hears(15.),"ordinary night: a run is heard at 15 m")
	# 1 fog
	await start(1)
	check(g.hud.omen.text=="Густой туман" and g.hud.card_left>5.,"card is shown")
	check(g._env.fog_depth_end<far*.6,"fog closes in")
	check(not hears(15.) and hears(10.),"fog muffles steps")
	# 2 wild magic
	await start(2)
	p.magic.bag.clear()
	var bad := 0
	for i in 30:
		if not p.magic.cast(p.magic,1): bad += 1
		p.magic.apply(0,0.)
	check(bad==20 and absf(p.magic.cooldown[1]-3.)<.2,"two mishaps of three, half the wait")
	# 3 light moon
	await start(3)
	var high: float = await jump()
	print("Jump ",usual," m, light ",high," m")
	check(high>usual*2. and high<usual*3.,"jumps are higher")
	check(is_equal_approx(g.kettle.items[1].gravity_scale,.4),"ingredients are lighter")
	# 4 sleepless
	await start(4)
	check(g.fury_stage==1 and g.rage<.4,"listener starts awake")
	p.reset_at(Woods.pos(0.,-8.)+Vector3.UP*.05)
	check(g.hunt.pebble(p,Vector3.FORWARD) and g.hunt.recharge<2.,"pebbles come back fast")
	# 5 dark crystals
	await start(5)
	check(not p.lit and not p.light.visible,"crystal is dark")
	g.toggle_light()
	check(not p.lit,"cannot be lit")
	await start(0)
	check(p.lit and p.weight==1. and not p.magic.wild and g.rage<.01 and is_equal_approx(g.kettle.items[1].gravity_scale,1.),"next ordinary night is clean")
	# Rolling: all nights appear, odd ones never repeat in a row.
	g.fate = -1
	g.journal.rounds = 0
	g.begin()
	check(g.omen==0,"the very first round is ordinary")
	g.journal.rounds = 1
	var seen := {}
	var last := 0
	var twice := false
	for i in 150:
		g.begin()
		if g.omen!=0 and g.omen==last: twice = true
		last = g.omen
		seen[last] = seen.get(last,0)+1
	print("Nights ",seen)
	check(seen.size()==g.Omens.NIGHTS.size() and not twice,"every night is possible, none twice in a row")
	if not failed: print("PASS OMENS")
	g.exit_walk(1 if failed else 0)
