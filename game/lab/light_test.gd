extends Node3D
## Маленькая студия света. Вся геометрия собрана локально из простых форм.
## В этой сцене нет игрового состояния, сетевых соединений или записи данных.

const TAU_STEP := TAU / 16.0
const MINT := Color("85ffea")
const AMBER := Color("ff7c25")
const CENTER := Vector3(0, 1.76, 0)
var random := RandomNumberGenerator.new()
var materials := {}
var portal := Node3D.new()
var flame := Node3D.new()
var fire_light: OmniLight3D
var atmosphere := Environment.new()
var ui := CanvasLayer.new()
var footer: Label
var stats: Label
var swirls := []
var embers := []
var clock := 0.0
var thin_mist := false
var details := false

func mat(col: Color, strength := 0.0) -> StandardMaterial3D:
	var key := col.to_html() + str(strength)
	if not materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.92
		if strength > 0:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.emission_enabled = true
			m.emission = col
			m.emission_energy_multiplier = strength
		materials[key] = m
	return materials[key]

func mesh_at(parent: Node, geo: Mesh, pos: Vector3, m: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = geo
	item.material_override = m
	item.position = pos
	parent.add_child(item)
	return item

func cone(parent: Node, pos: Vector3, bottom: float, top: float, h: float, m: Material, sides := 7) -> MeshInstance3D:
	var geo := CylinderMesh.new()
	geo.top_radius = top
	geo.bottom_radius = bottom
	geo.height = h
	geo.radial_segments = sides
	geo.rings = 0
	return mesh_at(parent, geo, pos, m)

func block(parent: Node, pos: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var geo := BoxMesh.new()
	geo.size = size
	return mesh_at(parent, geo, pos, m)

func lamp(parent: Node, p: Vector3, col: Color, power: float, radius: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = col
	l.light_energy = power
	l.omni_range = radius
	parent.add_child(l)
	return l

func randf_between(a: float, b: float) -> float:
	return random.randf_range(a, b)

func _ready() -> void:
	random.seed = 1731
	var camera := Camera3D.new()
	camera.position = Vector3(0, 2.05, 8.55)
	camera.fov = 45
	add_child(camera)
	camera.look_at(Vector3(0, 1.58, 0))
	var world := WorldEnvironment.new()
	atmosphere.background_mode = Environment.BG_COLOR
	atmosphere.background_color = Color("426979")
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color = Color("8199bf")
	atmosphere.ambient_light_energy = 0.30
	atmosphere.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	atmosphere.fog_enabled = true
	atmosphere.fog_mode = Environment.FOG_MODE_DEPTH
	atmosphere.fog_depth_begin = 6.5
	atmosphere.fog_depth_end = 39.0
	atmosphere.fog_depth_curve = 1.45
	atmosphere.fog_light_color = Color("347c78")
	atmosphere.fog_light_energy = 0.88
	atmosphere.fog_height = 1.0
	atmosphere.fog_height_density = 0.0
	atmosphere.glow_enabled = true
	atmosphere.glow_intensity = 1.4
	atmosphere.glow_bloom = 0.03
	world.environment = atmosphere
	add_child(world)
	var moonlight := DirectionalLight3D.new()
	moonlight.light_color = Color("b3eaff")
	moonlight.light_energy = 0.85
	moonlight.rotation_degrees = Vector3(-38, 144, 0)
	moonlight.shadow_enabled = true
	moonlight.directional_shadow_max_distance = 24
	add_child(moonlight)
	build_woods()
	build_gate()
	build_camp()
	build_overlay()
	refresh()

func build_woods() -> void:
	block(self, Vector3(0,-0.18,-10), Vector3(100,0.32,70), mat(Color("233434")))
	var stone := [mat(Color("38424a")), mat(Color("222f34")), mat(Color("425058"))]
	var pine := [mat(Color("0b2323")), mat(Color("122d2b")), mat(Color("153533"))]
	var trunk := mat(Color("221e27"))
	for row in range(7):
		for j in range(-12,13):
			var x := j * 2.35 + randf_between(-1.12,1.12)
			var z := 2.8 - row * 4.1 + randf_between(-1.4,1.4)
			if abs(x) < 4.75 and z > -5: continue
			if abs(x) < 2.6 and z > -12: continue
			var h := randf_between(7.0,18.0)
			var base := Vector3(x, 0, z)
			var tree := Node3D.new()
			add_child(tree)
			tree.position = base
			tree.rotation.z = randf_between(-0.14,0.14)
			cone(tree, Vector3.UP*h*0.46, h*0.026, 0.04, h*0.94, trunk)
			for k in range(3):
				var b := cone(tree, Vector3.UP*(h*(0.54+0.15*k)), h*(0.118-0.022*k), 0.0, h*0.42, pine[k], 8)
				b.rotation.y = j + k * 0.4
			if z < -13: continue
			for k in range(5):
				var limb := cone(tree, Vector3(0,randf_between(1.8,6),0), 0.13, 0.02, 1.6, trunk,5)
				limb.rotation.z = 0.98 * (-1 if k%2 else 1)
				limb.position.x = -sin(limb.rotation.z)*0.73
	for i in range(310):
		var p := Vector3(randf_between(-9,9),0,randf_between(-8,6))
		var r := randf_between(0.06,0.66) * (0.35 if abs(p.x)<2.4 or p.distance_to(Vector3(-3,0,1))<1.4 else 1.0)
		var rock := cone(self,p,r,r*0.44,r*randf_between(0.4,1.5),stone[i%3],5)
		rock.rotation = Vector3(randf_between(-0.4,0.4),i,randf_between(-0.3,0.3))
	for i in range(8):
		var step := cone(self,Vector3(sin(i*1.4)*0.25,0.038,0.8+i*0.67),0.65,0.6,0.12,stone[2],7)
		step.scale.z = 0.52
		step.rotation.y = randf_between(-0.15,0.15)
	for i in range(185):
		var x := randf_between(-6,6)
		var z := randf_between(-4,5.5)
		if abs(x)<1.05 or Vector2(x+3,z-1).length()<1: continue
		for k in range(3):
			var leaf := cone(self,Vector3(x+0.07*(k-1),0.105,z),0.047,0,randf_between(0.23,0.53),pine[2],4)
			leaf.rotation.z = (1-k)*0.44
		if i%4==0:
			for k in range(3):
				var flower := cone(self,Vector3(x+0.07*(k-1),0.27+0.04*(k%2),z),0.049,0.0,0.13,mat(MINT,1.3),4)
				flower.rotation.z = (1-k)*0.88

func build_gate() -> void:
	add_child(portal)
	var veil := ShaderMaterial.new()
	veil.shader = load("res://lab/veil.gdshader")
	var doorway := QuadMesh.new()
	doorway.size = Vector2(2.7,2.7)
	mesh_at(portal,doorway,CENTER,veil)
	var stone := [mat(Color("465661")),mat(Color("36424b")),mat(Color("53636a"))]
	for i in range(16):
		var a := TAU_STEP*i
		var axis := Vector3(cos(a),sin(a),0)
		var p := CENTER + axis*1.77
		var piece := cone(self,p,0.41,0.31,randf_between(0.59,0.69),stone[i%3],6)
		piece.rotation = Vector3(randf_between(-0.16,0.16),randf_between(-0.15,0.15),a)
		if i%2==0:
			block(portal,p+Vector3(0,0,0.388),Vector3(0.116,0.116,0.026),mat(MINT,3.0)).rotation.z = a+PI/4
		else:
			block(portal,p+Vector3(0,0,0.39),Vector3(0.22,0.025,0.022),mat(MINT,1.9)).rotation.z = a
	for i in range(2):
		var ring := TorusMesh.new()
		ring.inner_radius = 1.327 - i*0.1
		ring.outer_radius = ring.inner_radius + (0.024 if i==0 else 0.008)
		ring.rings = 96
		ring.ring_segments = 6
		mesh_at(portal,ring,CENTER,mat(MINT,4.0)).rotation.x = PI/2
	for k in range(62):
		var shard := block(portal,CENTER,Vector3(0.02,randf_between(0.02,0.089),0.02),mat(MINT,3.8))
		swirls.append(shard)
	lamp(portal,CENTER+Vector3(0,0,0.4),MINT,3.0,4.0)
	lamp(portal,Vector3(0,0.58,-1),MINT,2.7,3)
	for i in range(3):
		cone(self,Vector3(0,0.05+0.105*i,0),2.27-0.19*i,2.23-0.19*i,0.11,stone[i],12).scale.z = 0.45

func build_camp() -> void:
	var site := Node3D.new()
	add_child(site)
	site.position = Vector3(-3.10,0,0.83)
	for i in range(11):
		var a := i*TAU/11
		cone(site,Vector3(cos(a),0.09,sin(a))*0.68,0.21,0.12,0.26,mat(Color("464049")),5).rotation.y = a
	for i in range(5):
		var wood := cone(site,Vector3(0,0.22,0),0.12,0.12,1.06,mat(Color("442129")))
		wood.rotation = Vector3(1.23,i*1.3,0)
	site.add_child(flame)
	for i in range(9):
		var a := i*TAU/9
		var h := randf_between(0.37,0.81)
		var f := cone(flame,Vector3(cos(a)*0.2,0.25+h*0.5,sin(a)*0.2),0.18,0,h,mat(Color("ff6517") if i%2 else Color("ffbb31"),3.5),5)
		f.rotation.z = cos(a)*0.29
	cone(flame,Vector3(0,0.8,0),0.28,0.0,1.16,mat(Color("ff9923"),5),6).rotation.z = -0.16
	fire_light = lamp(flame,Vector3(0,0.88,0.28),AMBER,7.0,5.8)
	for i in range(23):
		embers.append(block(flame,Vector3.ZERO,Vector3(0.019,0.047,0.019),mat(AMBER,3.5)))

func label_at(x: float, y: float, size_px: int, color: Color, value: String) -> Label:
	var l := Label.new()
	l.position = Vector2(x,y)
	l.add_theme_font_size_override("font_size",size_px)
	l.add_theme_color_override("font_color",color)
	l.add_theme_color_override("font_shadow_color",Color(0,0,0,0.86))
	l.add_theme_constant_override("shadow_outline_size",4)
	l.text = value
	ui.add_child(l)
	return l

func build_overlay() -> void:
	add_child(ui)
	var shade := ColorRect.new()
	shade.size = Vector2(1280,720)
	var shader_mat := ShaderMaterial.new()
	shader_mat.shader = load("res://lab/edge.gdshader")
	shade.material = shader_mat
	ui.add_child(shade)
	var base := Color("fff3d8")
	label_at(42,32,29,base,"L O S T   S P E L L")
	label_at(44,78,15,MINT,"01    /    ПРОБА СВЕТА")
	stats = label_at(470,39,16,base,"")
	stats.size.x = 766
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	footer = label_at(42,650,18,base,"")
	label_at(850,650,17,base,"F2   Система      H   Подсказки      Esc   Выход")

func refresh() -> void:
	var gpu := RenderingServer.get_video_adapter_name()
	var mode := RenderingServer.get_current_rendering_method()
	var disk := DirAccess.open("res://")
	var room := "—"
	if disk and disk.get_space_left() > 0:
		room = "%.1f ГиБ" % (float(disk.get_space_left())/1073741824.0)
	stats.text = "%s   /   %s\n%s %s   ·   Свободно на диске проекта  %s" % [
		gpu,mode,OS.get_name(),OS.get_version(),room]
	if details:
		stats.text += "\n%s   ·   %.1f ГиБ ОЗУ" % [OS.get_processor_name(), float(OS.get_memory_info().get("physical",0)) / 1073741824.0]
		stats.text += "\nGodot " + Engine.get_version_info().string
		if OS.get_name() == "Windows": stats.text += windows_tools()
	footer.text = "1   Костёр    %s          2   Портал    %s          3   Туман    %s" % [
		"горит" if flame.visible else "погас", "открыт" if portal.visible else "закрыт",
		"лёгкий" if thin_mist else "густой"]
	atmosphere.fog_depth_end = 85.0 if thin_mist else 39.0
	atmosphere.fog_density = 1.0

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.physical_keycode:
		KEY_1: flame.visible = not flame.visible
		KEY_2: portal.visible = not portal.visible
		KEY_3: thin_mist = not thin_mist
		KEY_F2: details = not details
		KEY_H: ui.visible = not ui.visible
		KEY_ESCAPE: get_tree().quit()
	refresh()

func _process(delta: float) -> void:
	clock += delta
	fire_light.light_energy = 10.0 + sin(clock*13.7)*0.55 + sin(clock*7.9)*0.69
	flame.scale.y = 1.0 + 0.09*sin(clock*9.0) + 0.05*cos(clock*6.0)
	for i in range(embers.size()):
		var t := fmod(i*0.313 + clock*0.45,1.0)
		embers[i].position = Vector3(0.31*sin(i*11+t*4)+0.35*t,0.52+t*1.65,0.29*cos(i+t))
		embers[i].scale = Vector3.ONE*(1.0-t)
		embers[i].rotation.z = i+t*6
	for i in range(swirls.size()):
		var a := i*2.4 + clock*(0.34+0.08*(i%7))
		var r := 1.27 + 0.16*sin(i+clock*1.34)
		swirls[i].position = CENTER+Vector3(r*cos(a),r*sin(a),0.43*sin(3*a+i))
		swirls[i].rotation.z = a

# Проверяем только типичные места установки. Содержимое файлов не читаем.
func windows_tools() -> String:
	var git := false
	var blender := false
	for base in [OS.get_environment("ProgramFiles"),OS.get_environment("LOCALAPPDATA").path_join("Programs")]:
		if not base.is_absolute_path(): continue
		git = git or FileAccess.file_exists(base.path_join("Git/cmd/git.exe"))
		var org: String = base.path_join("Blender Foundation")
		if DirAccess.dir_exists_absolute(org):
			for folder in DirAccess.get_directories_at(org):
				blender = blender or FileAccess.file_exists(org.path_join(folder).path_join("blender.exe"))
	return "\nВ стандартных папках    Git — %s    ·    Blender — %s" % [
		"есть" if git else "не найден", "есть" if blender else "не найден"]
