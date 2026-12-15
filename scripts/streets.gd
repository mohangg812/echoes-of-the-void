extends RefCounted

const WIDTH := 362
const OFFSET := Vector2(-111, -105)
var foot := AStarGrid2D.new()
var roads := AStar3D.new()
var heights := PackedInt32Array()
var circuits: Array[PackedVector3Array] = []
var junctions: Array = []
var on_road: Dictionary = {}


func setup() -> void:
	var data: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://assets/streets.json")
	)
	for v in data.nodes:
		roads.add_point(roads.get_point_count(), Vector3(v[0], .055, v[1]))
	for e in data.edges:
		roads.connect_points(e[0], e[1])
	for circuit in data.loops:
		var path := PackedVector3Array()
		for v in circuit:
			path.append(Vector3(v[0], .055, v[1]))
		circuits.append(path)
	junctions = data.zones
	heights = PackedInt32Array(data.ground)
	foot.region = Rect2i(0, 0, WIDTH, 412)
	foot.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	foot.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	foot.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	foot.update()
	for i in heights.size():
		if heights[i] < 0:
			foot.set_point_solid(Vector2i(i % WIDTH, i / WIDTH))
	for k in data.road:
		var i := int(k)
		var cell := Vector2i(i % WIDTH, i / WIDTH)
		on_road[cell] = true
		foot.set_point_weight_scale(cell, 2.4)


func cell_at(v: Vector3) -> Vector2i:
	return Vector2i(((Vector2(v.x, v.z) - OFFSET) * 2.).round())


func clear(p: Vector2i) -> bool:
	return foot.is_in_boundsv(p) and not foot.is_point_solid(p)


func at(p: Vector2i) -> Vector3:
	return Vector3(
		OFFSET.x + p.x * .5, heights[p.y * WIDTH + p.x] * .01 + .014, OFFSET.y + p.y * .5
	)


func nearest(v: Vector3) -> Vector2i:
	var p := cell_at(v).clamp(Vector2i.ZERO, Vector2i(WIDTH - 1, 411))
	if clear(p):
		return p
	for radius in range(1, 48):
		var best := Vector2i(-1, -1)
		var dist := INF
		for x in range(-radius, radius + 1):
			for d in [
				Vector2i(radius, x), Vector2i(-radius, x), Vector2i(x, radius), Vector2i(x, -radius)
			]:
				if not clear(p + d):
					continue
				if d.length_squared() < dist:
					best = p + d
					dist = d.length_squared()
		if best.x >= 0:
			return best
	return Vector2i(222, 210)


func walk(start: Vector3, goal: Vector3) -> PackedVector3Array:
	var cells := foot.get_id_path(nearest(start), nearest(goal))
	var points := PackedVector3Array()
	for i in range(1, cells.size()):
		if i < cells.size() - 1 and cells[i + 1] - cells[i] == cells[i] - cells[i - 1]:
			if (
				(
					heights[cells[i].y * WIDTH + cells[i].x]
					== heights[cells[i + 1].y * WIDTH + cells[i + 1].x]
				)
				and (
					heights[cells[i].y * WIDTH + cells[i].x]
					== heights[cells[i - 1].y * WIDTH + cells[i - 1].x]
				)
			):
				continue
		points.append(at(cells[i]))
	if points.is_empty() and not cells.is_empty():
		points.append(at(cells[-1]))
	return points


func junction(v: Vector3) -> Vector3:
	return roads.get_point_position(roads.get_closest_point(v))


func drive(start: Vector3, goal: Vector3) -> PackedVector3Array:
	var path := roads.get_point_path(roads.get_closest_point(start), roads.get_closest_point(goal))
	if path.size() > 1 and start.distance_to(path[0]) < 1.38:
		path.remove_at(0)
	return path
