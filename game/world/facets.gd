extends RefCounted
## A batch of flat-shaded triangles. UV.x packs bloom strength, UV.y leaf movement.
## Every local batch shares a single material and costs one draw call per pass.
const SURFACE := preload("res://world/facets.gdshader")
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var effects := PackedVector2Array()
var glow := 0.0
var wind := 0.0
static var shared: ShaderMaterial
static var still: ShaderMaterial

## The same look without wind, for things that cast shadows.
static func still_surface() -> ShaderMaterial:
	if not still:
		still = ShaderMaterial.new()
		still.shader = preload("res://world/facets_still.gdshader")
	return still

func tri(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	var normal := (b - a).cross(c - a).normalized()
	# Godot uses clockwise front faces.
	vertices.append(a)
	vertices.append(c)
	vertices.append(b)
	for i in 3:
		normals.append(normal)
		colors.append(tint)
		effects.append(Vector2(glow, wind))

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	tri(a, b, c, tint)
	tri(c, d, a, tint)

func beam(a: Vector3, b: Vector3, r1: float, r2: float, tint: Color, sides := 6, capped := true) -> void:
	var axis := (b-a).normalized()
	var x := axis.cross(Vector3.RIGHT if absf(axis.x)<0.9 else Vector3.BACK).normalized()
	var z := axis.cross(x)
	var prev := x
	for i in range(1, sides+1):
		var angle := i*TAU/sides
		var edge := x*cos(angle)+z*sin(angle)
		var p := a + r1*prev
		var q := a + r1*edge
		var r := b + r2*edge
		var s := b + r2*prev
		if r1 > 0.0:
			tri(p,q,r,tint)
			if capped: tri(a,q,p,tint)
		if r2 > 0.0:
			tri(p,r,s,tint)
			if capped: tri(b,s,r,tint)
		prev = edge

func box(pos: Vector3, size: Vector3, tint: Color, rot := Basis.IDENTITY) -> void:
	var x := rot.x*size.x*0.5
	var y := rot.y*size.y*0.5
	var z := rot.z*size.z*0.5
	quad(pos-x-y+z,pos+x-y+z,pos+x+y+z,pos-x+y+z,tint)
	quad(pos+x-y-z,pos-x-y-z,pos-x+y-z,pos+x+y-z,tint)
	quad(pos-x+y+z,pos+x+y+z,pos+x+y-z,pos-x+y-z,tint)
	quad(pos+x-y+z,pos-x-y+z,pos-x-y-z,pos+x-y-z,tint)
	quad(pos+x-y+z,pos+x-y-z,pos+x+y-z,pos+x+y+z,tint)
	quad(pos-x-y-z,pos-x-y+z,pos-x+y+z,pos-x+y-z,tint)

func gem(center: Vector3, half_size: Vector3, tint: Color, sides := 6, spin := 0.0) -> void:
	var top := center+Vector3.UP*half_size.y
	var low := center-Vector3.UP*half_size.y
	var p := center+Vector3(cos(spin)*half_size.x,0,sin(spin)*half_size.z)
	for i in range(1,sides+1):
		var angle := spin+i*TAU/sides
		var q := center+Vector3(cos(angle)*half_size.x,0,sin(angle)*half_size.z)
		tri(p,top,q,tint)
		tri(p,q,low,tint)
		p = q

func hoop(center: Vector3, radius: float, width: float, tint: Color, begin := 0.0, end := TAU, steps := 36, xy := true) -> void:
	var axis := Vector3.UP if xy else Vector3.BACK
	var prev := Vector3.RIGHT*cos(begin)+axis*sin(begin)
	for i in range(1,steps+1):
		var angle := lerpf(begin,end,float(i)/steps)
		var d := Vector3.RIGHT*cos(angle)+axis*sin(angle)
		quad(center+prev*(radius-width),center+prev*radius,center+d*radius,center+d*(radius-width),tint)
		prev = d

func bake(parent: Node, title: String, shadows := true) -> MeshInstance3D:
	if not shared:
		shared = ShaderMaterial.new()
		shared.shader = SURFACE
	var buffers := []
	buffers.resize(Mesh.ARRAY_MAX)
	buffers[Mesh.ARRAY_VERTEX] = vertices
	buffers[Mesh.ARRAY_COLOR] = colors
	buffers[Mesh.ARRAY_NORMAL] = normals
	buffers[Mesh.ARRAY_TEX_UV] = effects
	var geo := ArrayMesh.new()
	geo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,buffers)
	var item := MeshInstance3D.new()
	item.mesh = geo
	item.name = title
	var sways := false
	for v in effects:
		if v.y>0.:
			sways = true
			break
	item.material_override = shared if sways else still_surface()
	if not shadows: item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item
