extends RefCounted
## Rasterize only the permanent solids, after both the forest and the camp exist.
const AREA := Rect2i(-88,-180,177,170)
const STEP := .5
const MARGIN := .52
## Nobody wades unless it saves a long way round.
const WATER_COST := 1.9
const Woods := preload("res://world/woods.gd")
var grid := AStarGrid2D.new()

func build(solids: StaticBody3D) -> void:
	grid.region = AREA
	grid.cell_size = Vector2.ONE*STEP
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for obj in solids.get_children():
		var center := Vector2(obj.position.x,obj.position.z)
		var extents := Vector2.ZERO
		var radius := 0.
		if obj.shape is CylinderShape3D:
			radius = obj.shape.radius
		elif obj.shape is BoxShape3D:
			extents = Vector2(obj.shape.size.x,obj.shape.size.z)*.5
		else: continue
		var span := ceili((radius+extents.length()+MARGIN)/STEP)
		var origin := Vector2i((center/STEP).round())
		var bounds := AREA.intersection(Rect2i(origin-Vector2i.ONE*span,Vector2i.ONE*(2*span+1)))
		for x in range(bounds.position.x,bounds.end.x):
			for y in range(bounds.position.y,bounds.end.y):
				var delta := (Vector2(x,y)*STEP-center).rotated(obj.rotation.y)
				if (delta.abs()-extents).max(Vector2.ZERO).length()<radius+MARGIN:
					grid.set_point_solid(Vector2i(x,y))

	if Woods.here.lakes:
		for x in range(AREA.position.x,AREA.end.x):
			for y in range(AREA.position.y,AREA.end.y):
				if Woods.wet(Vector2(x,y)*STEP): grid.set_point_weight_scale(Vector2i(x,y),WATER_COST)

func nearest(p: Vector2) -> Vector2i:
	var cell := Vector2i((p/STEP).round()).clamp(AREA.position,AREA.end-Vector2i.ONE)
	if not grid.is_point_solid(cell): return cell
	var best := INF
	var result := cell
	for i in range(-6,7):
		for j in range(-6,7):
			var candidate := cell+Vector2i(i,j)
			if not AREA.has_point(candidate) or grid.is_point_solid(candidate): continue
			var score := p.distance_squared_to(Vector2(candidate)*STEP)
			if score<best:
				best = score
				result = candidate
	return result

func path(at: Vector2, target: Vector2) -> PackedVector2Array:
	var points := grid.get_point_path(nearest(at),nearest(target),true)
	if points.size()>1: points.remove_at(0)
	return points
