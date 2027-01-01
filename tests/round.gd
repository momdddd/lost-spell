extends SceneTree
## Rules of one round: brew and bell in any order, gate, dawn and catch cost.
const Woods := preload("res://world/woods.gd")
const FRONT := Vector3(2.7,.05,-.3)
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
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	p.set_physics_process(false)
	await frames()
	check(g.remaining>g.limit-2. and g.hud.clock.visible and not g.site.portal_open,"round starts closed")
	for i in [1,2]:
		var home: Vector3 = g.kettle.items[i].home
		check(Woods.trail_distance(Vector2(home.x,home.z))<1.5 and home.z< -15.,"ingredient beside trail")
		p.reset_at(home+Vector3(0,0,.9))
		check(g.kettle.take(p,g.kettle.items[i]),"ingredient reachable")
		# Dropping it far from home must not teleport it back.
		p.reset_at(Vector3(0,.05,3.))
		g.kettle.toss(p,Vector3.BACK,false)
		for j in 260: await physics_frame
		check(g.kettle.items[i].tossed and g.kettle.items[i].position.z>0.,"dropped ingredient stays in camp")
	g.begin()
	p.reset_at(FRONT)
	g.kettle.done = 3
	await frames()
	check(g.state==g.Phase.SEEK and not g.site.portal_open,"brew alone is not enough")
	g.ring_bell()
	check(g.state==g.Phase.SEEK,"bell needs presence")
	p.reset_at(Woods.BELL+Vector3(0,.05,1.9))
	g.ring_bell()
	await frames()
	check(g.site.portal_open and g.site.veil.visible and not g.finished,"brew then bell opens portal")
	p.reset_at(FRONT)
	await frames()
	check(g.state==g.Phase.SAFE and paused and g.hud.title.text=="Портал пройден","escape wins")
	g._restart()
	p.reset_at(Woods.BELL+Vector3(0,.05,1.9))
	g.ring_bell()
	p.reset_at(FRONT)
	await frames()
	check(not g.finished and not g.portal_open,"bell alone is not enough")
	g.kettle.done = 3
	await frames()
	check(g.state==g.Phase.SAFE,"bell then brew works")
	g._restart()
	var before: float = g.remaining
	g.hunt.catches = 2
	check(absf(before-g.remaining-2.*g.rules.cost)<.01,"each catch costs time")
	g.toggle_pause()
	var held: float = g.remaining
	await frames(8)
	check(held==g.remaining,"solo pause stops the clock")
	g.toggle_pause()
	g.elapsed = g.limit-2.*g.rules.cost-.01
	await frames()
	check(g.state==g.Phase.LOST and paused and g.hud.title.text=="Рассвет настал","dawn loses")
	check(not g.hunt.hear(Woods.BELL,90.) and not g.spell_error(p,g.pair.friend,1,Vector3.FORWARD).is_empty(),"nothing acts after defeat")
	g._restart()
	# Alone, the third catch ends the round.
	p.reset_at(Woods.pos(0.,-9.)+Vector3.UP*.05)
	for n in 3:
		check(g.state==g.Phase.SEEK and p.falls==n,"alive after %d catches" % n)
		p.bound = 0.
		g.hunt.mode = g.hunt.Mode.FOLLOW
		g.hunt.spot = Vector2(p.position.x,p.position.z)
		g.hunt._trap(p)
	check(p.falls==3 and g.hunt.catches==3,"three catches counted")
	await frames()
	check(g.state==g.Phase.LOST and g.hud.title.text=="Слухач победил" and g.remaining>0.,"third catch loses alone")
	g._restart()
	check(p.falls==0 and not p.ghost and p.hand_art.visible and p.avatar.pieces.Coat.visible,"replay gives a body back")
	check(g.state==g.Phase.SEEK and g.remaining==g.limit and not g.site.portal_open,"clean replay")
	# Difficulty: chosen on the fitting screen, saved, applied with a new round.
	g.open_fitting()
	g.fitting.level = 1
	g.fitting.next_level()
	check(g.fitting.level_button.text.contains("Кошмар"),"level is shown")
	g.elapsed = 50.
	g.fitting.apply()
	await frames()
	check(g.level==2 and g.limit==300. and g.elapsed<1. and g.Difficulty.saved()==2,"new level starts a new round")
	g.open_fitting()
	g.elapsed = 50.
	g.fitting.apply()
	await frames()
	check(g.elapsed>=50.,"same level keeps the round")
	g.Difficulty.save(g.Difficulty.NORMAL)
	if not failed: print("PASS ROUND")
	g.exit_walk(1 if failed else 0)
