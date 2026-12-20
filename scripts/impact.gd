extends Node3D
var g
var kick := Vector3.ZERO
var yaw_impulse := 0.
var shake := 0.
var trees: Dictionary = {}
var wrecks: Array[Dictionary] = []
var splinters: Array[Dictionary] = []
var clock := 0.
var bumps: Array[Dictionary] = []
var dazed: Array[Dictionary] = []
var watch: Array[Dictionary] = []
var worry := 0.
var closest := 1000.
var calm := 6.
var marked := false
var last_hit := -1.
const BEATS := [
	[[-37., 26.5], [-27., 26.], [-18., 24.5]],
	[[-1., -35.5], [22.5, -33.5], [37., -33.5]],
	[[-34., 59.], [-20., 59.], [-7.5, 59.]],
	[[45., 81.5], [10.5, 82.5], [-18., 85.]],
	[[-54., -14.], [-52., -27.], [-36., -27.]],
	[[-29., -74.], [-11., -75.], [10., -74.]],
	[[-76., 58.], [-65., 58.], [-59., 49.]],
	[[32., 3.], [19., 3.], [4., 5.]],
	[[49., 44.], [39., 43.5], [27., 34.5]]
]


func setup(world) -> void:
	g = world
	for trunk in g.city.find_children("Tree*", "Node3D", true, false):
		var arr = trunk.find_children("*", "StaticBody3D", true, false)
		if not arr.is_empty():
			trees[arr[0]] = trunk
			var wood: Array = trunk.find_children("Stone*", "MeshInstance3D", true, false)
			if not wood.is_empty():
				var branches := CollisionShape3D.new()
				branches.shape = wood[0].mesh.create_trimesh_shape()
				arr[0].add_child(branches)
	for i in BEATS.size():
		var officer: Dictionary = g.life.crowd.walker(BEATS[i], 11 if i % 2 else 17, 0, i)
		officer.speed = 1.38
		officer.wait = .1
		watch.append(officer)
		g.life.cars.people.append(officer)
	print("COSTA · ", trees.size(), " street trees · ", watch.size(), " patrols")


func clear_motion() -> void:
	kick = Vector3.ZERO
	yaw_impulse = 0.
	shake = 0.


func topple(hit: StaticBody3D, dir: Vector3) -> void:
	var tree: Node3D = trees[hit]
	if hit.collision_layer == 0:
		return
	hit.collision_layer = 0
	var axis := Vector3.UP.cross(dir).normalized()
	wrecks.append({tree = tree, solid = hit, axis = axis, age = 0.})
	for i in 12:
		var piece: Node3D = g.pit.part(
			"Foliage" if i % 3 else "Shards",
			self,
			tree.position + Vector3.UP * randf_range(.8, 2.7)
		)
		var drift: Vector3 = (
			dir * randf_range(.7, 3.8)
			+ Vector3(randf_range(-2., 2.), randf_range(1., 4.), randf_range(-2., 2.))
		)
		splinters.append({m = piece, v = drift, floor = tree.position.y + .1, age = 0.})
	g.sound.fx("wood", -4.)


func bounce(hit: KinematicCollision3D, forward: Vector3) -> void:
	var car = g.motor
	var body = hit.get_collider()
	var normal := hit.get_normal()
	normal.y = 0.
	if normal.length_squared() < .04:
		car.speed *= .68
		return
	normal = normal.normalized()
	var velocity: Vector3 = forward * car.speed + car.car.basis.x * g.tuning.slip + kick
	var side := normal.dot(car.car.basis.x)
	var power := maxf(0., -velocity.dot(normal))
	var impact_speed := absf(car.speed)
	if trees.has(body) and impact_speed >= (5. if car.parked == 5 else 7.):
		topple(body, velocity.normalized())
		car.speed *= .62
		shake = .094
		g.tuning.hit(impact_speed * .58)
		kick = normal * .98
		return
	var restitution := .39 if body.collision_layer == 8 else .29
	var outgoing := velocity.slide(normal) * .68 + normal * power * restitution
	car.speed = outgoing.dot(forward)
	kick = (outgoing - forward * car.speed).limit_length(7.5)
	g.tuning.slip = 0.
	if power < 1.6 or clock - last_hit < .12:
		return
	last_hit = clock
	shake = minf(.25, power * .016)
	var local: Vector3 = car.car.to_local(hit.get_position())
	yaw_impulse = clampf(
		(local.x * normal.dot(forward) + side * local.z) * power * .088, -1.31, 1.31
	)
	g.tuning.hit(power)
	if body.collision_layer == 8:
		for unit in g.life.cars.cars + g.life.chase.units + g.club.street.racers:
			if unit.body != body:
				continue
			unit.speed = 0.
			unit.stun = .56 + power * .028
			bumps.append(
				{
					car = unit,
					age = 0.,
					power = minf(1., power * .092),
					dir = -side if absf(side) > .1 else 1.
				}
			)
			if g.life.chase.units.has(unit):
				g.wanted.alert(0)
			break
	g.sound.fx("crash" if power > 6. else "knock", -13. + minf(power * .43, 9.))


func motion(dt: float) -> void:
	kick = kick.move_toward(Vector3.ZERO, dt * 11.)
	yaw_impulse = move_toward(yaw_impulse, 0., dt * 5.2)
	shake = move_toward(shake, 0., dt * .64)


func people() -> void:
	var m = g.motor
	if not m.driving or absf(m.speed) < 3.05:
		return
	var car: Node3D = m.car
	var direction: Vector3 = -car.basis.z * signf(m.speed)
	for a in (
		g.life.crowd.residents
		+ g.life.crowd.sentries
		+ g.routine.clients
		+ g.life.chase.cops
		+ g.routine.dismounted
		+ watch
	):
		if not a.m.visible or a.get("down", false):
			continue
		var loc: Vector3 = car.to_local(a.m.position)
		if (
			absf(loc.x) > 1.24
			or absf(loc.y) > 1.05
			or absf(loc.z) > 2.47
			or loc.z * signf(m.speed) > .3
		):
			continue
		var power := absf(m.speed)
		var side := 1. if loc.x >= 0 else -1.
		var out: Vector3 = (car.basis.x * side + direction * .58).normalized()
		var dest: Vector3 = a.m.position + out * clampf(power * .27, 2.4, 4.4)
		var net = g.life.streets
		var finish: Vector3 = net.at(net.nearest(dest))
		if not g.motor.ray(a.m.position + Vector3.UP * .94, finish + Vector3.UP * .94).is_empty():
			finish = a.m.position
		a.down = true
		a.moving = false
		dazed.append({actor = a, home = a.m.position, dest = finish, age = 0., roll = -side})
		m.speed *= .72
		shake = .112
		kick = -car.basis.x * side * 1.6
		g.sound.fx("thud", -7.)
		g.wanted.alert(9100 if a in watch or a in g.life.chase.cops else 2500)
		g.life.chase.grace = minf(1.2, g.life.chase.grace)
		m.say("Наезд   •   Объявлена погоня", 2.4)
		worry = 0.
		calm = 13.
		return


func patrol(dt: float) -> void:
	closest = 1000.
	var p: Vector3 = g.person.position
	var quiet: bool = (
		g.mode == g.Mode.WALK
		and not g.jobs.busy()
		and not g.heist.busy()
		and not g.transit.busy()
		and g.wanted.level == 0
		and (not g.jobs.bag.is_empty() or (g.motor.driving and absf(g.motor.speed) > 14.))
		and calm <= 0.
		and g.events.timer <= 0.
		and g.life.chase.recovery <= 0.
	)
	calm = maxf(0., calm - dt)
	var bystanders: Array = g.life.crowd.residents + g.routine.clients + g.life.crowd.sentries
	for a in watch:
		if a.get("down", false) or a.get("out", false):
			continue
		var d: float = p.distance_to(a.m.position)
		var near: bool = quiet and d < 7. and g.life.chase.visible_path(a.m.position, p)
		if near:
			closest = minf(closest, d)
			g.life.actors.face(a, p, dt)
			if d > 1.7 and not g.motor.driving:
				a.tick -= dt
				if a.tick <= 0.:
					g.life.actors.route(a, g.life.streets.walk(a.m.position, p))
					a.tick = .45
				g.life.actors.advance(a, 2.73, dt)
			else:
				a.moving = false
			a.following = true
		else:
			if a.get("following", false):
				g.life.actors.route(a, g.life.streets.walk(a.m.position, a.points[a.slot]))
				a.following = false
			g.life.crowd.stroll(a, dt, clock, false)
		# A guard looking at the player can still be approached from behind.
		for b in bystanders:
			if not b.m.visible or a.m.position.distance_squared_to(b.m.position) > .59:
				continue
			var away: Vector3 = a.m.position - b.m.position
			away.y = 0.
			if away.length_squared() < .0001:
				away = a.m.basis.x
			var net = g.life.streets
			for turn in [0., PI * .5, -PI * .5]:
				var candidate: Vector3 = (
					b.m.position + away.normalized().rotated(Vector3.UP, turn) * .79
				)
				var cell: Vector2i = net.cell_at(candidate)
				if (
					net.clear(cell)
					and not net.on_road.has(cell)
					and absf(net.at(cell).y - a.m.position.y) < .22
				):
					var eye: Vector3 = a.m.position + Vector3.UP * .94
					var limit: Vector3 = (
						candidate
						+ Vector3.UP * .94
						+ away.normalized().rotated(Vector3.UP, turn) * .34
					)
					if not g.motor.ray(eye, limit).is_empty():
						continue
					candidate.y = net.at(cell).y
					a.m.position = a.m.position.move_toward(candidate, dt * 2.7)
					break
		g.life.actors.animate(a, dt, clock, g.cam)
	if not quiet:
		worry = 0.
		return
	if calm > 0.:
		worry = 0.
		return
	if closest <= 2.:
		worry += dt / 3.
		if worry >= 1.:
			g.wanted.alert(0)
			marked = true
			worry = 0.
			calm = 18.
	else:
		worry = 0.


func step(dt: float) -> void:
	clock += dt
	patrol(dt)
	for b in bumps.duplicate():
		b.age += dt
		var n: Node3D = b.car.m
		var k: float = sin(b.age * 17.) * exp(-b.age * 6.) * b.power
		n.rotation.z = .24 * b.dir * k
		n.rotation.x = .15 * k
		if b.age > .81:
			n.rotation.x = 0.
			n.rotation.z = 0.
			bumps.erase(b)
	for d in dazed.duplicate():
		var a: Dictionary = d.actor
		d.age += dt
		var f := clampf(d.age / .58, 0., 1.)
		var recover := 1. - smoothstep(1.38, 2.18, d.age)
		a.m.position = d.home.lerp(d.dest, 1. - pow(1. - f, 2.))
		a.m.position.y += sin(f * PI) * .88 + recover * f * .29
		a.m.rotation.z = d.roll * 1.47 * smoothstep(0., .43, d.age) * recover
		a.m.rotation.x = -.19 * recover
		if d.age >= 2.18:
			a.down = false
			a.tick = 0.
			if a.has("points"):
				g.life.actors.route(a, g.life.streets.walk(a.m.position, a.points[a.slot]))
			dazed.erase(d)
	for item in wrecks.duplicate():
		item.age += dt
		var node: Node3D = item.tree
		node.basis = Basis(item.axis, pow(minf(1., item.age / .54), 2.) * 1.49).scaled(
			Vector3.ONE * maxf(.001, 1. - smoothstep(.34, .8, item.age))
		)
		if item.age > .81:
			node.hide()
		if item.age > 112. and node.position.distance_to(g.person.position) > 35.:
			node.basis = Basis.IDENTITY
			node.show()
			item.solid.collision_layer = 1
			wrecks.erase(item)
	for s in splinters.duplicate():
		s.age += dt
		s.v.y -= dt * 12.7
		s.m.position += s.v * dt
		if s.m.position.y < s.floor:
			s.m.position.y = s.floor
			s.v.y = absf(s.v.y) * .28
			s.v.x *= .8
			s.v.z *= .8
		s.m.rotate_z(dt * s.v.x)
		if s.age > 1.75:
			s.m.scale = Vector3.ONE * maxf(.001, 2.75 - s.age)
		if s.age > 2.75:
			s.m.queue_free()
			splinters.erase(s)
