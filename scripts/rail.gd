extends RefCounted

const OFFSETS := [-12., -3., 6., 15.15]
var line := PackedVector3Array()
var station: float
var length: float
var cursor: float
var cars: Array[Node3D] = []
var cycle := 0.
var recall := -1.
var origin := 0.
var rider_heading := 0.


func setup(city: Node3D) -> void:
	var source: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://assets/rail.json")
	)
	for v in source.track:
		line.append(Vector3(v[0], 0, -v[1]))
	station = source.station
	length = source.length
	for i in 4:
		cars.append(city.get_node("Freight%d" % i))
	place(station)


func point(s: float) -> Vector3:
	var t := clampf(s, 0., length)
	var i := mini(floori(t / .32), line.size() - 2)
	return line[i].lerp(line[i + 1], (t - i * .32) / minf(.32, length - .32 * i))


func pose(s: float, span := .56) -> Transform3D:
	var a := point(s - span)
	var b := point(s + span)
	return Transform3D(Basis(Vector3.UP, atan2(a.z - b.z, b.x - a.x)), (a + b) * .5)


func place(s: float) -> void:
	cursor = s
	for i in 4:
		cars[i].global_transform = pose(s + OFFSETS[i], 2.65)


func rel(world: Vector3) -> Vector3:
	var guess := 0.
	var distance := INF
	for i in 4:
		var w := cars[i].to_local(world)
		if w.length_squared() < distance:
			guess = w.x + OFFSETS[i]
			distance = w.length_squared()
	# Invert the centreline transform to avoid drift between coaches.
	var delta: Vector3
	for i in 4:
		delta = pose(cursor + guess).affine_inverse() * world
		guess += delta.x
		if absf(delta.x) < .00001:
			break
	return Vector3(guess, world.y, delta.z)


func world_pos(at: Vector3) -> Vector3:
	return pose(cursor + at.x) * Vector3(0, at.y, at.z)


func heading(at: float) -> float:
	return pose(cursor + at).basis.get_euler().y


func depart() -> void:
	recall = -1.
	cycle = 10.6
	place(station)


func summon() -> void:
	origin = cursor
	recall = clampf(absf(station - cursor) / 12., 1.4, 8.)


func docked() -> bool:
	return recall < 0. and cycle < 11.


func update(dt: float, rider: CharacterBody3D, onboard: bool, walking: bool) -> void:
	var limit := length - 21.
	var low := 18.81
	var next_time := fposmod(cycle + dt, 53.)
	var next := station
	var wait := recall
	if recall >= 0.:
		next_time = 0.
		wait = maxf(0., recall - dt)
		next = lerpf(
			station, origin, smoothstep(0., clampf(absf(station - origin) / 12., 1.4, 8.), wait)
		)
		if wait <= 0.:
			wait = -1.
	elif next_time < 11.:
		next = station
	elif next_time < 19.:
		next = lerpf(station, limit, smoothstep(11., 19., next_time))
	elif next_time < 22.:
		next = limit
	elif next_time < 39.:
		next = lerpf(limit, low, smoothstep(22., 39., next_time))
	elif next_time < 41.:
		next = low
	else:
		next = lerpf(low, station, smoothstep(41., 53., next_time))
	var at := rel(rider.position)
	if walking and not onboard and rider.position.y < 4.64:
		var near := point(cursor + clampf(at.x, -21., 24.))
		if Vector2(near.x - rider.position.x, near.z - rider.position.z).length() < 2.26:
			if at.x * signf(next - cursor) > 0.:
				return
	var angle := heading(at.x)
	cycle = next_time
	recall = wait
	place(next)
	if onboard:
		rider_heading = heading(at.x)
		var yaw_delta := wrapf(rider_heading - angle, -PI, PI)
		rider.position = world_pos(at)
		rider.yaw += yaw_delta
		rider.velocity = rider.velocity.rotated(Vector3.UP, yaw_delta)
		rider.old_ground = rider.position
