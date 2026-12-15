extends RefCounted

var cars: Array[Dictionary] = []
var people: Array = []
var grid
var art
var world
var engines: Array = []
var train_x: float
var barrier := false
var sound: AudioStreamPlayer3D
var ticks := 0


func sample(loop: PackedVector3Array, s: float) -> Vector3:
	var k := fposmod(s, float(loop.size()))
	var i := floori(k)
	return loop[i].lerp(loop[(i + 1) % loop.size()], k - i)


func setup(game, actors, net) -> void:
	grid = net
	art = actors
	world = game
	world.motor.car.collision_mask |= 8
	world.person.collision_mask |= 8
	var spacing := [3, 3, 3, 3, 7, 2]
	for i in spacing.size():
		var path: PackedVector3Array = grid.circuits[i]
		for j in spacing[i]:
			var n := cars.size()
			var kind := int([2, 0, 1, 7, 3, 6, 0, 2, 5, 4, 1, 3, 0, 7, 5, 2, 1, 4, 2, 0, 3][n])
			var c: Dictionary = art.car(kind)
			c.lane = path
			c.zones = []
			c.index = i
			c.id = n
			c.fast = 4.5 + fmod(n * 1.63, 2.38)
			c.wait = 0.
			c.halt = 0.
			c.at = (j + .15 + fmod(i * .316, .75)) * path.size() / spacing[i]
			for k in 64:
				var spot := sample(path, c.at)
				var clear := true
				for other in cars:
					if other.m.position.distance_to(spot) < 6.2:
						clear = false
				if clear and not (absf(spot.x - 5.) < 4. and absf(spot.z - 61.7) < 5.):
					break
				c.at += 4.
			c.m.position = sample(path, c.at)
			c.dir = (sample(path, c.at + 2.) - sample(path, c.at - 2.)).normalized()
			c.m.rotation.y = atan2(c.dir.x, c.dir.z)
			add_body(c)
			cars.append(c)
	for zone in grid.junctions:
		var lock := {owner = -1}
		for j in [0, 3]:
			for c in cars:
				if c.index != zone[j]:
					continue
				var end: float = zone[j + 2]
				var span := fposmod(end - zone[j + 1], c.lane.size())
				c.zones.append({end = end, span = span, lock = lock})
				if fposmod(end - c.at, c.lane.size()) < span:
					lock.owner = c.id


func add_body(c: Dictionary) -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(1.68, 1.26, 3.79)
	var solid := StaticBody3D.new()
	solid.collision_layer = 8
	solid.collision_mask = 0
	c.m.add_child(solid)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = .72
	solid.add_child(shape)
	c.body = solid


# Separating axes of two oriented vehicle footprints in the road plane.
func collision(p: Vector3, f: Vector3, q: Vector3, g: Vector3) -> bool:
	var d := q - p
	if d.length_squared() > 18.3:
		return false
	var co := absf(f.dot(g))
	var si := absf(f.x * g.z - f.z * g.x)
	var l := 1.92 * (1. + co) + .88 * si
	var w := .88 * (1. + co) + 1.92 * si
	return (
		absf(d.dot(f)) < l
		and absf(d.dot(g)) < l
		and absf(d.x * f.z - d.z * f.x) < w
		and absf(d.x * g.z - d.z * g.x) < w
	)


# A reservation covers exactly the conflicting portion of two swept lanes.
# Cars already passing through a narrow bend keep priority until the tail clears.
func reserve(c: Dictionary) -> bool:
	var claim: Array[Dictionary] = []
	var free := true
	for zone in c.zones:
		var exit_dist := fposmod(zone.end - c.at, c.lane.size())
		var lock: Dictionary = zone.lock
		if exit_dist > zone.span + 8.:
			if lock.owner == c.id:
				lock.owner = -1
			continue
		if lock.owner < 0:
			claim.append(lock)
		elif lock.owner != c.id:
			free = false
	if not free:
		return false
	for lock in claim:
		lock.owner = c.id
	return true


func gives_way(c: Dictionary, o: Dictionary) -> bool:
	if c.index != o.index:
		return false
	return fposmod(o.at - c.at, c.lane.size()) < 16.5


func blocks_player(p: Vector3, f: Vector3) -> bool:
	if world.motor.parked < 0:
		return false
	var g: Vector3 = world.motor.car.basis.z
	var d: Vector3 = world.motor.car.position - p
	if d.length_squared() > 22.:
		return false
	var co := absf(f.dot(g))
	var si := absf(f.x * g.z - f.z * g.x)
	return (
		absf(d.dot(f)) < 1.91 + 2.29 * co + 1.03 * si
		and absf(d.dot(g)) < 2.29 + 1.91 * co + .86 * si
		and absf(d.x * f.z - d.z * f.x) < .86 + 1.03 * co + 2.29 * si
		and absf(d.x * g.z - d.z * g.x) < 1.03 + .86 * co + 1.91 * si
	)


func near_track(p: Vector3) -> bool:
	for car in world.transit.rail.cars:
		var q: Vector3 = car.to_local(p)
		if absf(q.x) < 6.3 and absf(q.z) < 2.57:
			return true
	return false


func in_front(c: Dictionary, p: Vector3, wide: float, range_m: float) -> bool:
	var d: Vector3 = p - c.m.position
	if absf(d.y) > 2. or d.length_squared() > range_m * range_m:
		return false
	var along: float = c.dir.dot(d)
	return along > 0. and absf(d.x * c.dir.z - d.z * c.dir.x) < wide


func yield_required(c: Dictionary, walking: bool) -> bool:
	var pos: Vector3 = c.m.position
	if not reserve(c):
		return true
	if c.index == 4 and barrier and absf(pos.x - 5.) < 4.4:
		var dz := pos.z - 61.7
		if absf(dz) > 4.4 and absf(dz) < 8.7 and dz * c.dir.z < -.6:
			return true
	if (
		walking
		and in_front(
			c,
			world.person.position,
			2.13 if world.motor.driving else 1.53,
			7.85 if world.motor.driving else 5.84
		)
	):
		return true
	if world.motor.parked >= 0 and in_front(c, world.motor.car.position, 2.24, 6.43):
		return true
	for other in cars:
		if c.id == other.id:
			continue
		if gives_way(c, other):
			return true
	for a in people:
		if not a.m.visible:
			continue
		if in_front(c, a.m.position, 1.48, 5.25):
			return true
	for unit in engines:
		if unit.m.visible and in_front(c, unit.m.position, 2., 5.81):
			return true
	return false


func step(dt: float, t: float, walking: bool) -> void:
	ticks += 1
	train_x = world.transit.rail.cursor
	barrier = absf(train_x - world.transit.rail.station - 24.3) < 31.
	for c in cars:
		if c.get("stun", 0.) > 0.:
			c.stun -= dt
			continue
		if (ticks + c.id) % 4 == 0 or c.wait == 0.:
			c.halt = 1. if yield_required(c, walking) else 0.
			c.wait = .12
		c.wait = maxf(0., c.wait - dt)
		var goal: float = c.fast if c.halt < .5 else 0.
		var turn: float = c.dir.dot((sample(c.lane, c.at + 9.) - c.m.position).normalized())
		if turn < .91:
			goal = minf(goal, 2.97)
		c.speed = move_toward(c.speed, goal, dt * (3.25 if goal > c.speed else 14.6))
		if c.speed < .001:
			continue
		var prev: Vector3 = c.m.position
		var dist: float = dt * c.speed
		var at := fposmod(c.at + dist / .52, c.lane.size())
		var pos := sample(c.lane, at)
		var dir := (sample(c.lane, at + 1.6) - sample(c.lane, at - 1.6)).normalized()
		if blocks_player(pos, dir):
			c.speed = 0.
			continue
		for other in cars:
			if other.id != c.id and collision(pos, dir, other.m.position, other.dir):
				c.speed = 0.
				break
		if c.speed < .001:
			continue
		for other in engines:
			if other.m.visible and collision(pos, dir, other.m.position, other.m.basis.z):
				c.speed = 0.
				break
		if c.speed < .001:
			continue
		c.at = at
		c.m.position = pos
		c.dir = dir
		c.m.rotation.y = atan2(c.dir.x, c.dir.z)
		art.wheels(c, c.m.position.distance_to(prev), t, false)
