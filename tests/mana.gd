extends SceneTree
## One cup for all seven spells: prices, an empty cup, the fire, the dark, the
## chest, a wild night, and a forest opened directly where nothing costs.
const Woods := preload("res://world/woods.gd")
const Magic := preload("res://magic/enchantment.gd")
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
func ticks(n: int): for i in n: await physics_frame
func cast(number: int) -> String:
	var why: String = g.spell_error(p,null,number,Vector3.ZERO)
	if why.is_empty(): g.perform_cast(p,null,number)
	return why
func rested():
	m.clear() if m.has_method("clear") else m.apply(0,0.)
	m.cooldown.fill(0.)
	p.velocity = Vector3.ZERO
func run():
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	g = current_scene
	g.title.play.emit()
	for key in ["crowd","clingy","eventful","errands","polite","fate","cook","brood","greasy"]: g.set(key,0)
	g.journal.rounds = 5
	g.fitting.apply()
	g.begin()
	g._warned_of = true
	p = g.player
	m = p.magic
	g.hunt.set_physics_process(false)
	g.hunt.spot = Vector2(40,-60)
	g.thief.set_physics_process(false)
	p.set_physics_process(false)
	p.reset_at(Woods.pos(0,-14.)+Vector3.UP*.05)
	await ticks(2)
	check(m.thirsty and m.mana==Magic.MANA,"a full cup")
	check(g.hud.mana.visible and g.hud.slots[3][2].text=="45","prices on the cards")
	for n in range(1,8): check(Magic.COST[n]>=20 and Magic.COST[n]<=50,"%s costs %d" % [Magic.NAMES[n],Magic.COST[n]])
	# Three spells and the cup is empty. Then only time helps.
	m.bag.assign([false,false,false,false])
	check(cast(1).is_empty() and absf(m.mana-70.)<2.,"one cast, %.1f left" % m.mana)
	rested()
	check(cast(6).is_empty() and absf(m.mana-25.)<2.,"two casts, %.1f left" % m.mana)
	rested()
	var why := cast(1)
	check(why.contains("маны") and why.contains("30") and m.mana>20. and m.code==0,"refused: "+why)
	check(g.spell_error(p,null,3,Vector3.ZERO).is_empty(),"a cheap one still works")
	g.cast_spell(1,false)
	await ticks(3)
	check(g.hud._thirst>.5 and g.hud.notice.text.contains("маны"),"the bar blushes")
	# How fast it comes back.
	var flow := {}
	for way in ["light","dark","fire"]:
		p.reset_at(Woods.pos(0,-14.)+Vector3.UP*.05 if way!="fire" else Woods.SPAWN)
		p.set_lamp(way!="dark")
		await ticks(3)
		m.mana = 10.
		await ticks(120)
		flow[way] = (m.mana-10.)/2.
	check(absf(flow.light-Magic.TRICKLE)<.2 and absf(flow.dark-2.*Magic.TRICKLE)<.3 and absf(flow.fire-Magic.BY_FIRE)<.6,"per second %s" % [flow])
	m.mana = 99.
	await ticks(40)
	check(m.mana==Magic.MANA,"never more than full")
	m.mana = 0.
	m.wild = true
	check(m.price(4)==Magic.COST[4]*.5,"a wild night asks for half")
	m.wild = false
	# The snapshot for the others.
	var d := PackedFloat32Array()
	m.mana = 33.
	m.append_to(d)
	check(d.size()==Magic.WIDTH,"%d numbers" % d.size())
	m.mana = 80.
	m.sync(d,0)
	check(m.mana==33.,"the host keeps the count")
	g.begin()
	check(m.mana==Magic.MANA,"a new night, a full cup")
	g.thirst = 0
	g.begin()
	m.mana = 0.
	check(m.price(6)==0. and m.affords(6),"free when a test asks")
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	check(not current_scene.player.magic.thirsty,"free in a forest opened directly")
	if not failed: print("PASS MANA")
	current_scene.exit_walk(1 if failed else 0)
