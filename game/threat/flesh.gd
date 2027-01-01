extends "res://world/facets.gd"
## Organic pieces for the creatures: bent tubes, torn rags, two-bone limbs.
const HIDE := preload("res://threat/flesh.gdshader")
static var skins := {}
var rng := RandomNumberGenerator.new()
## How much neighbouring facets differ in brightness.
var mottle := .16

func shade_of(tint: Color) -> Color:
	var d := rng.randf_range(-mottle,mottle)
	return tint.lightened(d*.55) if d>0. else tint.darkened(-d)

## A tube through the points. Radii give the half width across X and the depth.
func tube(points: Array, radii: Array, tint: Color, sides := 9, second := Color.TRANSPARENT) -> void:
	var rings := []
	for i in points.size():
		var dir: Vector3 = (points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		var x := Vector3.RIGHT if absf(dir.x)<.8 else Vector3.BACK
		x = (x-dir*x.dot(dir)).normalized()
		var z := x.cross(dir)
		var r: Vector2 = radii[i]
		var ring := []
		for k in sides:
			var a := TAU*(k+.5*(i%2))/sides
			ring.append(points[i]+x*cos(a)*r.x+z*sin(a)*r.y)
		rings.append(ring)
	for i in rings.size()-1:
		for k in sides:
			var n := (k+1)%sides
			var tone := tint if second.a==0. or (k+i)%3 else second
			# Odd rings are turned by half a side, so the facets interlock.
			if i%2==0:
				tri(rings[i][k],rings[i][n],rings[i+1][k],shade_of(tone))
				tri(rings[i][n],rings[i+1][n],rings[i+1][k],shade_of(tone))
			else:
				tri(rings[i][k],rings[i][n],rings[i+1][n],shade_of(tone))
				tri(rings[i][k],rings[i+1][n],rings[i+1][k],shade_of(tone))
	for cap in [0,rings.size()-1]:
		for k in sides: tri(points[cap],rings[cap][k],rings[cap][(k+1)%sides],shade_of(tint))

## A hooked claw: thick root, bent tip.
func claw(root: Vector3, tip: Vector3, bend: Vector3, width: float, tint: Color) -> void:
	var mid := root.lerp(tip,.55)+bend
	beam(root,mid,width,width*.68,shade_of(tint),6)
	beam(mid,tip,width*.68,.002,shade_of(tint),6)

## A strip of bark or cloth with a torn end. Both sides are visible.
func rag(root: Vector3, tip: Vector3, across: Vector3, bulge: Vector3, tint: Color, loose := 0.) -> void:
	var a := root-across
	var b := root+across
	var calm := wind
	for i in 3:
		var t := (i+1)/3.
		var w := 1.-.3*t
		var at := root.lerp(tip,t)+bulge*sin(t*PI)
		wind = calm+loose*t
		if i<2:
			var c := at+across*w
			var d := at-across*w
			quad(a,b,c,d,shade_of(tint))
			a = d
			b = c
		else:
			var split := (a+b)*.5
			tri(a,split,at-across*.55,shade_of(tint))
			tri(split,b,at+across*.35-(tip-root)*.09,shade_of(tint))
	wind = calm

static func skin(rim: Color, power: float) -> ShaderMaterial:
	var key := [rim,power]
	if not skins.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = HIDE
		mat.set_shader_parameter("rim",rim)
		mat.set_shader_parameter("rim_power",power)
		skins[key] = mat
	return skins[key]

func grow(parent: Node, title: String, mat: ShaderMaterial, shadows := true) -> MeshInstance3D:
	var item := bake(parent,title,shadows)
	item.material_override = mat
	return item

## Joint between two bones of fixed length. The pole says where it bends.
static func joint(a: Vector3, c: Vector3, upper: float, lower: float, pole: Vector3) -> Vector3:
	var to := c-a
	var d := clampf(to.length(),absf(upper-lower)+.01,upper+lower-.001)
	var dir := to.normalized()
	var along := (upper*upper-lower*lower+d*d)/(2.*d)
	var side := (pole-dir*pole.dot(dir)).normalized()
	return a+dir*along+side*sqrt(maxf(0.,upper*upper-along*along))

## Puts a bone built along -Y between two points. A short reach stretches it.
static func span(bone: Node3D, a: Vector3, b: Vector3, length: float, front: Vector3) -> void:
	var y := (a-b).normalized()
	var x := y.cross(front).normalized()
	bone.transform = Transform3D(Basis(x,y*maxf(.3,a.distance_to(b)/length),x.cross(y)),a)
