extends SceneTree
## The dressed forest: same layout and solids as before, nothing in the way,
## watchers stay shy, the light mode really is lighter and is remembered.
const Woods := preload("res://world/woods.gd")
## Solids of 0.20.0. Change it only when the layout changes on purpose.
const MARK := 1080790924
var bad := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	print("OK   " if ok else "BAD  ",label)
	if not ok: bad += 1

func triangles(node: Node) -> int:
	var sum := 0
	if node is MultiMeshInstance3D and node.visible and node.multimesh.mesh is ArrayMesh:
		var many: MultiMesh = node.multimesh
		var shown := many.instance_count if many.visible_instance_count<0 else many.visible_instance_count
		sum += shown*many.mesh.surface_get_array_len(0)/3
	for child in node.get_children(): sum += triangles(child)
	return sum

func run() -> void:
	DirAccess.remove_absolute("user://forest.cfg")
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	var g = current_scene
	g.player.accepts_input = false
	g.hunt.process_mode = Node.PROCESS_MODE_DISABLED
	var woods = g.woods
	# The fingerprint of 0.20.0. Routes, hiding places and bots depend on it.
	var mark := 0
	for c in woods.obstacles.get_children():
		var size: Vector3 = Vector3(c.shape.radius,c.shape.height,0) if c.shape is CylinderShape3D else c.shape.size
		mark = hash([mark,(c.position*100.).round(),(size*100.).round(),roundi(c.rotation.y*100.)])
	check(woods.trunks.size()==242 and woods.obstacles.get_child_count()==352,"242 trees and 352 solids")
	check(mark==MARK,"solids stand where they stood (%d)" % mark)
	var bodies: Array = woods.find_children("*","CollisionObject3D",true,false)+g.site.find_children("*","CollisionObject3D",true,false)
	check(bodies.size()==3,"decorations bring no solids of their own")
	# Tall plants keep off the trail and out of the camp.
	var wrong := 0
	var flat := 0
	var small := 0
	for item in woods._small_things:
		for place in item.get_meta("places"):
			var at: Vector3 = place.origin
			var v := Vector2(at.x,at.z)
			small += 1
			if absf(at.y-Woods.ground(at.x,at.z))>.45 and item.get_meta("piece")!="web": flat += 1
			if item.get_meta("piece") in ["pebbles","litter"]: continue
			if Woods.trail_distance(v)<1.1 or Woods.clearing(v)<-2.: wrong += 1
	check(small>3000 and wrong==0,"%d small things, %d on the trail" % [small,wrong])
	check(flat==0,"everything lies on the ground, %d off" % flat)
	var shadows: int = woods._small_things.filter(func(n): return n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF).size()
	check(shadows==0,"small things cast no shadow")
	# The lighter layer begins where the full one ends, with the same outline.
	var seams: bool = woods._near_layer.size()==woods._far_layer.size()
	for i in woods._near_layer.size():
		var a = woods._near_layer[i]
		var b = woods._far_layer[i]
		seams = seams and a.visibility_range_end==b.visibility_range_begin and a.multimesh.instance_count==b.multimesh.instance_count and a.get_meta("piece")==b.get_meta("piece")
	check(seams,"%d pairs of layers meet" % woods._near_layer.size())
	var odd := 0
	var spare := 0
	var whole := 0
	for title in Woods.Flora.LAYERED:
		for v in 2:
			var a: ArrayMesh = Woods.Flora.piece(title,v)
			var b: ArrayMesh = Woods.Flora.piece(title,v,true)
			whole += a.surface_get_array_len(0)
			spare += b.surface_get_array_len(0)
			if (a.get_aabb().size-b.get_aabb().size).length()>.06: odd += 1
	check(odd==0 and spare<whole*.75,"light pieces keep their outline, %d%% of the facets" % (100*spare/whole))
	# Nothing that casts a shadow may sway, or lamps redraw theirs every frame.
	var restless := 0
	for item in g.woods.find_children("*","GeometryInstance3D",true,false)+g.site.find_children("*","GeometryInstance3D",true,false):
		if item.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
		var mat = item.material_override
		if mat is ShaderMaterial and mat.shader in [Woods.Flora.SHADER,Woods.Flora.SURFACE]:
			restless += 1
			print(item.get_path())
	check(restless==0,"shadows stand still, %d do not" % restless)
	# Trees are seen from any distance: the plain twin takes over at once.
	var near_end := 0.
	var far_begin := 0.
	for item in woods.get_children():
		if not item.has_meta("piece"): continue
		if item.get_meta("piece")=="trunk": near_end = item.visibility_range_end
		if item.get_meta("piece")=="fartrunk" and item.visibility_range_begin>0.: far_begin = item.visibility_range_begin
	check(near_end>0. and near_end==far_begin,"no gap between close and far trees")
	# Eyes in the dark.
	var watchers = woods.watchers
	check(watchers.pairs.size()==watchers.COUNT,"%d pairs of eyes" % watchers.pairs.size())
	var eyes: Node3D = watchers.pairs[0]
	for i in 120: watchers.watch(eyes.global_position+Vector3(3,0,0),.05)
	check(not eyes.visible,"eyes shut when a mage comes close")
	var seen := false
	for i in 900:
		watchers.watch(eyes.global_position+Vector3(0,0,12),.05)
		seen = seen or eyes.visible and absf(eyes.rotation.y)<.01
	check(seen,"eyes open again and look at the mage")
	# The light mode.
	var full := triangles(woods)
	g.hud.lush.button_pressed = false
	var light := triangles(woods)
	check(light<full*.75 and not woods._beams.visible,"light mode %d of %d triangles" % [light,full])
	var file := ConfigFile.new()
	check(file.load("user://forest.cfg")==OK and file.get_value("forest","lush",true)==false,"the choice is remembered")
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	g = current_scene
	check(not g.hud.lush.button_pressed and not g.woods._beams.visible,"and comes back with the next game")
	g.hud.lush.button_pressed = true
	check(triangles(g.woods)==full and g.woods._beams.visible,"full forest again")
	DirAccess.remove_absolute("user://forest.cfg")
	print("PASS forest" if bad==0 else "FAIL forest %d" % bad)
	g.exit_walk()
	if bad: quit(1)
