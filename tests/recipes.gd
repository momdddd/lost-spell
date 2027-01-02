extends SceneTree
## Wide maps, the recipes of the night and the book that knows them: every
## place can be reached on foot, every part lies where the book says, the
## cauldron spits out what is wrong, every gift works, keys and pad turn pages.
const Woods := preload("res://world/woods.gd")
const Wilds := preload("res://world/wilds.gd")
const Recipes := preload("res://items/recipes.gd")
const Item := preload("res://items/ingredient.gd")
const Magic := preload("res://magic/enchantment.gd")
var g
var p
var k
var t
var failed := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func ticks(n: int): for i in n: await physics_frame
func flat(v: Vector3) -> Vector2: return Vector2(v.x,v.z)
func press(code: Key):
	for down in [true,false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	await process_frame
func still():
	g.hunt.set_physics_process(false)
	g.hunt.spot = Vector2(40,-80)
	g.thief.set_physics_process(false)
	p.set_physics_process(false)
func night(n: int):
	g.cook = n
	g.begin()
	still()
	await ticks(2)
func brew():
	k.done = k.need
	for i in k.need: k.items[i].state = Item.State.IN_POT
func run():
	change_scene_to_file("res://world/edition.tscn")
	await scene_changed
	g = current_scene
	g.title.play.emit()
	for key in ["crowd","clingy","eventful","errands","polite","fate","brood","greasy"]: g.set(key,0)
	p = g.player
	k = g.kettle
	t = g.tome
	# The book itself.
	var used := {}
	var fair := true
	for r in Recipes.LIST:
		for s in r.parts:
			used[s] = true
			if s<1 or s>=Item.NAMES.size() or r.parts.count(s)>1: fair = false
		if r!=Recipes.LIST[0] and r.parts.size()!=3: fair = false
	check(fair and used.size()==Item.NAMES.size()-1 and Recipes.TALES.size()==Item.NAMES.size(),"every part is in some recipe")
	# The first night is the easy one.
	g.journal.rounds = 0
	g.fitting.apply()
	check(k.recipe==0 and k.need==3 and k.items[3].state==Item.State.ABSENT and t.known,"the very first night asks for the moon brew")
	g.journal.rounds = 5
	var seen := {}
	var last := 0
	var twice := false
	for n in 24:
		g.night = 200+n
		g.begin()
		if k.recipe==last: twice = true
		last = k.recipe
		seen[last] = true
	check(not twice and not seen.has(0) and seen.size()>=6,"then another one every night, %d of 7 in 24 nights" % seen.size())
	# All three lands.
	for map in 3:
		g.chosen_map = map
		for n in range(1,Recipes.LIST.size()):
			g.night = 40+n
			g.cook = n
			g.begin()
			var far := INF
			var lost := 0
			for i in range(1,k.SLOTS):
				var at := flat(k.items[i].position)
				var s: Dictionary = Wilds.site_of(Woods.here,Recipes.site(k.items[i].sort))
				if absf(at.distance_to(s.at)-Wilds.RING)>.1: lost += 1
				var way: PackedVector2Array = g.hunt.routes.path(Vector2(0,-8),at)
				if way.is_empty() or way[-1].distance_to(at)>1.: lost += 1
				far = minf(far,at.length())
			var sorts := {}
			for it in k.items: sorts[it.sort] = true
			if lost or sorts.size()!=6 or far<15.: check(false,"map %d recipe %d: %d lost, %.0f m" % [map,n,lost,far])
		check(Woods.here.sites.size()==8 and Woods.here.shrooms.size()==24,"map %d: eight places, room for screamers" % map)
		var stops := 0
		for s in g.hunt.patrol: if s>=Woods.TRACK.size(): stops += 1
		check(stops==8,"the monster visits all places")
	g.chosen_map = 0
	g.night = 60
	await night(1)
	# A part that is not in the recipe.
	p.reset_at(k.POT+Vector3(0,0,1.3))
	var wrong = k.items[4]
	wrong.position = p.position+Vector3(0,.6,.3)
	k.held_changed.emit(p,null)
	check(k.take(p,wrong) and not k.wanted(wrong),"anything can be picked up")
	check(k.add_to_pot(p) and wrong.state==Item.State.FREE and k.done==0 and wrong.linear_velocity.y>4. and p.carried==null,"the cauldron spits it out")
	await ticks(70)
	check(wrong.state==Item.State.FREE and flat(wrong.position).distance_to(flat(k.POT))>.8,"and it lands aside")
	# The last part gives a life back.
	p.falls = 2
	k.done = 3
	p.reset_at(k.POT+Vector3(0,0,1.3))
	k.items[1].claim(p)
	check(k.add_to_pot(p) and k.completed and p.falls==1,"a finished brew heals")
	await night(1)
	# The goal needs the book.
	k.done = 1
	k.items[0].state = Item.State.IN_POT
	check(not t.known and k.next_item(p).kind in [1,2,3],"wrong parts are never the goal")
	g._process(.02)
	check(g.hud.tip.text=="Открой книгу рецептов   ·   Z","the corner sends to the book")
	# The book.
	await press(KEY_Z)
	check(t.on and t.visible and not p.accepts_input and t.page==0 and t.lines[t.line].page==2,"Z opens the index on tonight's line")
	check(not t.known,"the index alone is not the recipe")
	await press(KEY_E)
	check(t.page==2 and t.known and t.lines.size()==4,"E opens the recipe of the night")
	await press(KEY_S)
	await press(KEY_E)
	check(t.page==9+k.items[1].sort and t.stage.render_target_update_mode==SubViewport.UPDATE_ALWAYS,"a line leads to the part")
	await press(KEY_D)
	check(t.page==10+k.items[1].sort,"D turns a page")
	await press(KEY_Q)
	check(t.page==0,"Q is the index")
	var code: int = p.magic.code
	await press(KEY_1)
	check(p.magic.code==code and t.on,"no magic while reading")
	for n in 19:
		t._show(n)
		for l in t.words:
			if l.get_combined_minimum_size().x>440. or l.position.y+l.get_minimum_size().y>668.: check(false,"page %d is too small for %s" % [n,l.text])
	await press(KEY_Z)
	check(not t.on and p.accepts_input,"Z closes it")
	g._process(.02)
	check(g.hud.tip.text.begins_with("Осталось"),"the corner knows what is missing")
	t.open()
	p.bound = 3.
	t._process(.02)
	check(not t.on and not t.allowed(),"teeth shut the book")
	p.bound = 0.
	t.open()
	g.toggle_pause()
	check(not t.on and g.hud.menu.visible and not p.accepts_input,"the menu takes its place")
	g.toggle_pause()
	check(p.accepts_input,"and gives the hands back")
	t.open()
	t._show(3)
	for i in 30: await process_frame
	g.pad._press(JOY_BUTTON_DPAD_RIGHT,true)
	Input.flush_buffered_events()
	await process_frame
	check(t.page==4,"the pad turns pages, %d" % t.page)
	g.pad._press(JOY_BUTTON_B,true)
	Input.flush_buffered_events()
	await process_frame
	check(not t.on,"B closes the book")
	t.close()
	check(t.left_over()!="" and t.left_over().length()<70,"the list fits")
	# The monster leaves a mage who waits in a place of its own.
	var h = g.hunt
	var camped := 0
	for n in 12:
		g.night = 700+n
		g.begin()
		still()
		for place in Woods.here.sites:
			p.position = Woods.from_point(place.at+(place.gate-place.at).normalized()*3.)
			h.spot = place.gate
			h._patrol()
			for c in 8:
				h.spot = h.target
				h._patrol()
				if h.target.distance_to(h.spot)<2.: camped += 1
	check(camped==0,"the monster never waits for ever, %d" % camped)
	await night(1)
	t.known = true
	# Q leads to the place from the book, or to the thing itself after a theft.
	p.reset_at(Vector3(0,.05,3))
	for stolen in [false,true]:
		k.done = 1
		k.items[0].state = Item.State.IN_POT
		var next = k.next_item(p)
		if stolen: next.position = Woods.pos(0,-20)
		var e := InputEventKey.new()
		e.physical_keycode = KEY_Q
		e.pressed = true
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		g._process(.02)
		next = k.next_item(p)
		var place: String = Wilds.NAMES[Recipes.site(next.sort)]
		check(g.hud.guide.text.contains(tr(next.title) if stolen else place),"Q says: "+g.hud.guide.text)
		e.pressed = false
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	# The name of a place, once a night.
	var s: Dictionary = Woods.here.sites[0]
	p.position = Woods.from_point(s.at+Vector2(2.5,0))+Vector3.UP*.1
	g.hud.card_left = 0.
	g._recognise()
	check(g.hud.card_title.text==Wilds.NAMES[s.kind],"a place says its name")
	g.hud.card_left = 0.
	g._recognise()
	check(g.hud.card_left==0.,"only once")
	# Gifts.
	p.reset_at(Vector3(0,.05,3))
	await night(Recipes.Brew.SWIFT)
	g._process(.02)
	check(p.pace==1.,"nothing before the brew")
	brew()
	g._process(.02)
	check(k.completed and p.pace==Recipes.PACE,"soup for the feet")
	await night(Recipes.Brew.LATE)
	var end: float = g.limit
	var before: float = g.remaining
	brew()
	check(absf(g.remaining-before-Recipes.LATE)<.5,"dawn is late")
	await night(Recipes.Brew.SLICK)
	var taps: int = g.hunt.need
	brew()
	check(g.hunt.need==ceili(taps*.5),"half of the taps")
	await night(Recipes.Brew.HUSH)
	var loud: float = g.hunt.carries(10.)
	brew()
	check(absf(g.hunt.carries(10.)-loud*Recipes.QUIET)<.01,"steps carry less far")
	check(k.gift(Recipes.Brew.HUSH) and not k.gift(Recipes.Brew.OWL),"only the own gift")
	await night(Recipes.Brew.AIM)
	brew()
	check(k.gift(Recipes.Brew.AIM),"stones for the hand")
	await night(Recipes.Brew.DEEP)
	g._pour_mana()
	var slow: float = p.magic.flow
	brew()
	g._pour_mana()
	check(slow>0. and absf(p.magic.flow-2.*slow)<.001,"the cup fills twice as fast")
	g.begin()
	check(not k.completed and not k.gift(Recipes.Brew.DEEP),"a new night starts hungry")
	print("RECIPES FAILED" if failed else "PASS RECIPES")
	quit(1 if failed else 0)
