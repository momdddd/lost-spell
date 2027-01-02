extends SceneTree
## Night voices: they stay around the player, fall silent near the listener
## and never reach its ears. Details of the mages follow the spells.
const Wild := preload("res://sound/wild.gd")
var failed := false
var g
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	if ok: print("OK ",label)
	else:
		failed = true
		push_error("FAIL "+label)
func frames(n := 3):
	for i in n: await process_frame
## Share of the energy under about 250 Hz, left channel. Needs the source file,
## the imported one is compressed.
func rumble(s: AudioStreamWAV) -> float:
	var step := 4 if s.stereo else 2
	var a := 1.-exp(-TAU*250./s.mix_rate)
	var one := 0.
	var two := 0.
	var low := 0.
	var all := 0.
	var data := s.data
	for i in range(0,data.size(),step):
		var v := data.decode_s16(i)/32768.
		one += a*(v-one)
		two += a*(one-two)
		low += two*two
		all += v*v
	return low/all
func run():
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	await frames()
	var w = g.wild
	var h = g.hunt
	h.set_physics_process(false)
	g.player.set_physics_process(false)
	w.dice.seed = 5
	h.spot = Vector2(0,-45)
	h.snap = true
	await frames(1500)
	check(w.hush==0. and w.heard>0 and w.crickets.playing and w.crickets.volume_db>-20.,"a calm forest sings")
	check(h.mode==h.Mode.WAIT,"the listener does not hear it")
	# Steady low noise sounds like a train, and there are no trains here.
	for title in ["wind","fire"]:
		var part := rumble(AudioStreamWAV.load_from_file("res://sound/%s.wav" % title,{"compress/mode":0}))
		check(part<.12,"%s does not rumble, %d%% is low" % [title,100*part])
	var kinds := {}
	for i in 200:
		var k: String = w.pick()
		if k==w.last: check(false,"no repeats")
		w.call_out(k)
		kinds[k] = true
		var c: Dictionary = Wild.CALLS[k]
		var d: float = Vector2(w.voice.position.x-g.player.position.x,w.voice.position.z-g.player.position.z).length()
		if d<c.near-.01 or d>c.far+.01: check(false,"distance of "+k)
	check(kinds.size()==5 and not kinds.has("moan"),"five voices early in the night")
	g.elapsed = 1e4
	var late := {}
	for i in 200: late[w.pick()] = true
	check(g.rage>.5 and late.has("moan"),"the hollow trunk sings late in the night")
	g.elapsed = 60.
	var heard: int = w.heard
	h.spot = Vector2(g.player.position.x,g.player.position.z-6.)
	h.snap = true
	await frames(1200)
	check(w.hush>.95 and w.heard==heard and w.crickets.volume_db<-55.,"silence when it is close")
	h.spot = Vector2(0,-45)
	h.snap = true
	await frames(60)
	check(w.hush>.5,"the silence lingers")
	await frames(2400)
	check(w.hush==0. and w.heard>heard,"and the night comes back")
	h.mode = h.Mode.FOLLOW
	await frames(90)
	check(w.hush>.9,"a hunt silences everything")
	h.mode = h.Mode.WAIT
	check(not w.pot.playing,"an empty pot is quiet")
	g.kettle.done = 1
	await frames()
	check(w.pot.playing,"the brew bubbles")
	g.begin()
	await frames()
	check(not w.pot.playing and w.hush==0.,"a new night starts calm")
	# The staff and the robe.
	var a = g.player.avatar
	var m = g.player.magic
	for k in 3:
		a.dress([k,k,0,0])
		for part in ["Coat","Hood","ArmL","ArmR","LegL","LegR"]:
			if a.pieces[part].get_child_count()==0: check(false,"details on "+part)
		check(a.staff.get_parent()==a.pieces.ArmL and a.crystal.visible,"staff of suit %d" % k)
	g.player.set_lamp(false)
	check(not a.crystal.visible,"crystal goes out with the light")
	a.dress([1,0,0,0])
	check(not a.crystal.visible,"and stays out after changing clothes")
	g.player.set_lamp(true)
	a.visible = true
	check(a.crystal.visible and a.staff.is_visible_in_tree(),"and comes back")
	m.apply(-6,5.)
	check(not a.pieces.ArmL.get_node("Sleeve").visible and a.staff.is_visible_in_tree(),"sleeves leave with the robe")
	m.apply(6,5.)
	check(not a.staff.is_visible_in_tree(),"an invisible mage holds nothing visible")
	m.apply(0,0.)
	check(a.pieces.ArmL.get_node("Sleeve").is_visible_in_tree(),"the robe is back")
	if not failed: print("PASS Night voices and mage details")
	g.exit_walk(1 if failed else 0)
