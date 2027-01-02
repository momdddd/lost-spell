extends SceneTree
## Screaming mushrooms: fair places, woken only by noise, bait for the listener.
const Woods := preload("res://world/woods.gd")
var g
var p
var m
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func pass_by(i: int, run_by: bool, quiet: bool, aside := .5):
	m.plant(1<<i)
	g.hunt.reset()
	g.hunt.spot = m.SPOTS[i]+Vector2(0,-16)
	p.bound = 0.
	var at: Vector2 = m.SPOTS[i]
	p.reset_at(Woods.pos(at.x+aside,at.y+2.4)+Vector3.UP*.05)
	p.quiet = quiet
	for k in 200:
		p.walk(Vector2.UP,run_by,1./60.)
		await physics_frame
		if p.position.z<at.y-1.6: break
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	p = g.player
	m = g.shriekers
	p.set_physics_process(false)
	for i in 3: await physics_frame
	check(m.grown==0,"none in a forest opened directly")
	var fair := true
	for i in m.SPOTS.size():
		var at: Vector2 = m.SPOTS[i]
		var d := Woods.trail_distance(at)
		if d<.4 or d>1. or at.y>-6.5 or at.distance_to(Vector2(0,-36.5))<5.: fair = false
		for side in g.kettle.PLACES:
			for place in side:
				if place.distance_to(at)<2.: fair = false
		for j in i:
			if at.distance_to(m.SPOTS[j])<2.8: fair = false
	check(fair,"beside the trail, away from loot and from each other")
	# Level decides how many, the night decides where.
	var seen := {}
	g.crowd = -1
	for n in 60:
		g.night = n
		g.chosen = n%3
		g.begin()
		var count := 0
		for i in m.SPOTS.size():
			if m.has(m.grown,i): count += 1
			if m.caps[i].visible!=m.has(m.grown,i) or m.caps[i].get_parent().visible!=m.caps[i].visible: fair = false
		if count!=m.COUNT[n%3]: fair = false
		seen[m.grown] = true
	check(fair and seen.size()>50,"four, six or eight, every night elsewhere")
	g.night = 17
	g.crowd = 0
	g.chosen = 1
	g.begin()
	# Steps.
	await pass_by(0,false,true)
	check(m.spent==0,"soft steps let it sleep")
	await pass_by(0,false,false,1.7)
	check(m.spent==0,"a wide berth lets it sleep")
	await pass_by(0,false,false)
	check(m.spent==1 and g.hunt.mode==g.hunt.Mode.FOLLOW and g.hunt.target.distance_to(m.SPOTS[0])<1. and g.hunt.focus>0.,"a walk wakes it, listener runs to the mushroom")
	check(g.deeds.shrieks==1,"counted for the report")
	check(m.age[0]<2. and m.voices[0].playing,"it screams")
	await pass_by(0,true,false)
	check(m.spent==1,"a run wakes it")
	p.reset_at(Vector3(0,.05,3.))
	for i in roundi(m.NAP*60.)+30: await physics_frame
	check(m.spent==0,"falls asleep again")
	# Stone as a bait.
	g.hunt.reset()
	g.hunt._echo(Woods.from_point(m.SPOTS[0]+Vector2(1.,0)))
	check(m.spent==1,"a stone wakes it")
	g.hunt.reset()
	m.plant(1)
	p.falls = 3
	p.reset_at(Woods.from_point(m.SPOTS[0]))
	p.velocity = Vector3(4,0,0)
	await physics_frame
	check(m.spent==0,"ghosts make no noise")
	g._restart()
	# Titles.
	var d = g.Deeds.new()
	check(d.title(true,0,200)=="Тень среди деревьев" and d.title(false,3,100)=="Любимец Слухача" and d.title(true,1,10)=="Успел в последний миг","titles by result")
	d.mishaps = 3
	check(d.title(true,0,200)=="Ходячая осечка","title by mishaps")
	g.finish_round(true)
	check(g.hud.report.visible and g.hud.report.text.begins_with("Ты сегодня") and not g.hud.keys[0].visible,"report after the night")
	g._restart()
	g.toggle_pause()
	check(not g.hud.report.visible and g.hud.keys[0].visible,"keys in a pause")
	g._continue()
	if not failed: print("PASS SHRIEKERS")
	g.exit_walk(1 if failed else 0)
