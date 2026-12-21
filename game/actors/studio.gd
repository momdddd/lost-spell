extends Node3D
## Separate World3D for the fitting room, also used for the contact sheet.
var cam := Camera3D.new()

func light_at(p: Vector3, color: String, power: float, shadows := false) -> void:
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.light_color = Color(color)
	sun.light_energy = power
	sun.shadow_enabled = shadows
	sun.directional_shadow_max_distance = 10.0
	sun.shadow_normal_bias = 0.36
	sun.shadow_bias = 0.03
	sun.shadow_blur = 2
	sun.look_at(-p)

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1b3437")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("efdcee")
	env.ambient_light_energy = 0.31
	env.ssao_enabled = true
	env.ssao_radius = 0.174
	env.ssao_intensity = 3.0
	env.ssao_power = 1.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	cam.environment = env
	add_child(cam)
	cam.current = true
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.30
	cam.far = 29.0
	cam.position = Vector3(0,1.78,6)
	cam.look_at(Vector3(0,.91,0))
	light_at(Vector3(-3,5,4),"ffddaf",1.25,true)
	light_at(Vector3(3,1.5,3),"a0d5fa",0.39)
	light_at(Vector3(1,3,-4),"74f8eb",1.35,true)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(80,80)
	var felt := ShaderMaterial.new()
	felt.shader = preload("res://actors/slate.gdshader")
	floor_mesh.material = felt
	var floor_node := MeshInstance3D.new()
	floor_node.mesh = floor_mesh
	floor_node.position.y = -.009
	add_child(floor_node)

func pedestal(at: float) -> void:
	var g := preload("res://world/facets.gd").new()
	var center := Vector3(at,-.005,0)
	g.glow = .18
	var gold := Color("c79255")
	for r in [.589,.644]:
		g.hoop(center,r,.011,gold,0,TAU,96,false)
	for i in 24:
		var a := TAU*i/24
		var vec := Vector3(sin(a),0,cos(a))
		var side := Vector3(vec.z,0,-vec.x)
		var p := center+vec*.614
		var w := .035 if i%6==0 else .01
		g.quad(p-vec*w*1.9,p-side*w,p+vec*w*1.9,p+side*w,gold)
	g.bake(self,"Inlay",false)
