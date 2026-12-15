extends RefCounted
const FOOT := [0, 0, 2, 2, 3, 4]
const UNITS := [0, 0, 1, 1, 2, 3]
const RUN := [0., 0., 4.18, 4.72, 5.49, 6.18]
const DRIVE := [0., 0., 11., 14., 17.2, 21.]
const SECONDS := [0., 0., 1.65, 1.41, 1.18, 1.01]
var world
var grid
var art
var town
var traffic
var cops: Array[Dictionary] = []
var units: Array[Dictionary] = []
var heli: Node3D
var search: SpotLight3D
var siren: AudioStreamPlayer3D
var on := false
var grace := 0.
var close := 0.
var pressure := 0.
var unseen := 0.
var distance := 1000.
var duration := 0.
var seen := false
var recovery := 0.
var last_star := 1
var tracked := Vector3.ZERO
var chase_id := 0
var resolved := 0
var arrests := 0
var fine_print := ""
var guard_called := false
var radio := 0.


func setup(game, actors, net, crowd, cars) -> void:
	world = game
	art = actors
	grid = net
	town = crowd
	traffic = cars
	for i in 4:
		var a: Dictionary = art.actor(11 if i % 2 == 0 else 17, Vector3.ZERO, 1.025)
		a.m.hide()
		cops.append(a)
	for i in 3:
		var c: Dictionary = art.car(6)
		c.m.hide()
		traffic.add_body(c)
		c.body.collision_layer = 0
		c.flash = OmniLight3D.new()
		c.flash.position.y = 1.87
		c.flash.omni_range = 5.1
		c.flash.light_energy = 2.3
		c.m.add_child(c.flash)
		units.append(c)
	traffic.engines = units
	heli = art.model("Falcon")
	heli.hide()
	search = SpotLight3D.new()
	search.position = Vector3(0, -1.23, 1.3)
	search.light_color = Color("f5f2d6")
	search.light_energy = 11.2
	search.spot_range = 36
	search.spot_angle = 17
	search.spot_attenuation = 1.29
	heli.add_child(search)
	siren = AudioStreamPlayer3D.new()
	var tone := AudioStreamWAV.new()
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate = 16000
	tone.loop_mode = AudioStreamWAV.LOOP_FORWARD
	tone.loop_end = 22400
	var buffer := PackedByteArray()
	buffer.resize(44800)
	for k in 22400:
		var u := float(k) / 22400.
		var ph := TAU * 953 * u - 188. * sin(u * TAU)
		buffer.encode_s16(
			k * 2, roundi(6900 * (sin(ph) + .12 * sin(2. * ph)) * (.64 + .26 * cos(TAU * u)))
		)
	tone.data = buffer
	siren.stream = tone
	siren.max_distance = 42.
	siren.unit_size = 8.
	siren.volume_db = -21.
	world.add_child(siren)


func reset() -> void:
	for a in world.routine.dismounted:
		a.m.hide()
	for c in cops + units:
		c.m.hide()
	for c in units:
		c.body.collision_layer = 0
	for g in town.sentries:
		if g.alert > 0.:
			art.route(g, grid.walk(g.m.position, g.origin))
			g.alert = 0.
			g.wait = 0.
	guard_called = false
	heli.hide()
	siren.stop()
	close = 0.
	unseen = 0.
	pressure = 0.
	duration = 0.
	grace = 0.
	on = false
	last_star = 1
	distance = 1000.


func start() -> void:
	on = true
	chase_id += 1
	grace = 2.6
	pressure = 0.
	unseen = 0.
	close = 0.
	tracked = world.person.position
	world.heist.play(2)


func notify_guard() -> void:
	if guard_called or world.heist.run.get("id", 0) == 14:
		return
	# Each site has its own street-level guard, including the rooftop jobs.
	var post: int = [10, 0, 1, 2, 3, 4, 5, 6, 7, 9, 8][int(world.heist.run.id) - 1]
	var pick: Dictionary = town.sentries[post]
	guard_called = true
	pick.alert = 13.
	world.sound.voice(8, pick.m.position)
	pick.tick = 0.
	art.talk(pick, "Вызываю патруль!", 2.3)


func find_spawn(target: Vector3, i: int, vehicle: bool) -> Vector3:
	var best := target
	var score := INF
	var radius := 18. + i * 4. if vehicle else 13. + i * 2.7
	for k in 14:
		var theta := i * 1.78 + k * 2.4 + chase_id * .815
		var trial := target + Vector3(sin(theta), 0, cos(theta)) * radius
		var p: Vector3 = grid.junction(trial) if vehicle else grid.at(grid.nearest(trial))
		var d := target.distance_to(p)
		if d < 9.:
			continue
		var loss := absf(d - radius) + absf(target.y - p.y) * 1.6
		if not vehicle and not grid.on_road.has(grid.cell_at(p)):
			loss += 2.
		if traffic.near_track(p):
			loss += 100.
		for other in units if vehicle else cops:
			if other.m.visible and other.m.position.distance_to(p) < 6.:
				loss += 18.
		if vehicle:
			for car in traffic.cars:
				if car.m.position.distance_to(p) < 5.4:
					loss += 12.
		if world.cam.is_position_in_frustum(p):
			loss += 2.
		if world.life.demo and (i == 0 or i == 1):
			# Leave a clear first stretch in front of the runner.
			if p.x > target.x:
				loss += 32.
		if loss < score:
			best = p
			score = loss
	return best


func lineup(lvl: int, target: Vector3) -> void:
	for i in cops.size():
		var a = cops[i]
		if i >= FOOT[lvl]:
			a.m.hide()
		elif not a.m.visible:
			a.m.position = find_spawn(target, i, false)
			art.face(a, target, 1.)
			a.tick = 0.
			a.m.show()
	for i in units.size():
		var c = units[i]
		if i >= UNITS[lvl]:
			c.m.hide()
			c.body.collision_layer = 0
		elif not c.m.visible:
			c.m.position = find_spawn(target, i, true)
			art.face(c, target, 1.)
			c.tick = 0.
			c.speed = 0.
			c.body.collision_layer = 8
			c.m.show()
	if lvl >= 5 and not heli.visible:
		heli.position = target + Vector3(17, 21, 9)
		heli.show()
	elif lvl < 5:
		heli.hide()
	if lvl >= 3 and not siren.playing:
		siren.play()
	if lvl < 3:
		siren.stop()
	last_star = lvl


func visible_path(a: Vector3, b: Vector3) -> bool:
	return world.motor.ray(a + Vector3.UP * 1.08, b + Vector3.UP * 1.08).is_empty()


func runner(a: Dictionary, speed: float, dt: float, target: Vector3, slot: int) -> void:
	if a.get("down", false) or a.get("out", false):
		return
	var p: Vector3 = a.m.position
	var d := target.distance_to(p)
	var sight := false
	if d < 28. and absf(p.y - target.y) < 3.2:
		sight = visible_path(p, target)
	if sight:
		seen = true
		distance = minf(distance, maxf(.5, d - 1.19) if world.motor.driving else d)
	a.tick -= dt
	if a.tick <= 0.:
		var aim := target
		if slot > 0 and d > 6.:
			aim += world.person.velocity.limit_length(5.) * (.25 * slot)
		a.tick = .33 + .062 * slot if d < 30. else .87 + .09 * slot
		art.route(a, grid.walk(p, aim))
	var stalled: bool = traffic.near_track(p + a.m.basis.z * .98) and p.z > 53.
	for b in cops:
		if a.m == b.m:
			break
		if not b.m.visible:
			continue
		var v: Vector3 = b.m.position - p
		if v.length_squared() < .56 and v.dot(a.m.basis.z) > 0.:
			stalled = true
	a.moving = false
	var limit := 2.56 if world.motor.driving else .88
	if sight and d <= limit:
		art.face(a, target, dt)
	elif not stalled:
		art.advance(a, speed, dt)


func cruiser(c: Dictionary, speed: float, dt: float, t: float, target: Vector3, i: int) -> void:
	if c.get("stun", 0.) > 0.:
		c.stun -= dt
		return
	var at: Vector3 = c.m.position
	c.tick -= dt
	if c.tick <= 0.:
		c.tick = .47 + i * .144
		var desired := target
		if world.motor.driving and i > 0:
			desired -= world.motor.car.basis.z * world.motor.speed * .42 * i
		art.route(c, grid.drive(at, desired))
	var d := at.distance_to(target)
	var goal := speed
	if d < 24. and visible_path(at, target):
		seen = true
		if world.motor.driving:
			distance = minf(distance, maxf(.5, d - 2.8))
	var limit := 4.37 if world.motor.driving else 3.17
	if d < limit or c.next >= c.route.size():
		goal = 0.
	if c.next < c.route.size():
		var dir: Vector3 = (c.route[c.next] - at).normalized()
		for other in traffic.cars + units:
			if other.m == c.m or not other.m.visible:
				continue
			var delta: Vector3 = other.m.position - at
			if delta.length_squared() < 20.25 and delta.dot(dir) > .33:
				goal = 0.
				break
		if traffic.near_track(at + dir * 2.74):
			goal = 0.
		if dir.dot(c.m.basis.z) < .77:
			goal = minf(goal, 4.7)
	c.speed = move_toward(c.speed, goal, dt * (12. if goal > 0 else 37.))
	if goal == 0. and d < limit:
		c.speed = 0.
	var before: Transform3D = c.m.transform
	var prev: int = c.next
	art.advance(c, c.speed, dt)
	if c.moving and traffic.blocks_player(c.m.position, c.m.basis.z):
		c.speed = 0.
		c.m.transform = before
		c.next = prev
	elif c.moving:
		for other in traffic.cars + units:
			if other.m == c.m or not other.m.visible:
				continue
			if traffic.collision(c.m.position, c.m.basis.z, other.m.position, other.m.basis.z):
				c.speed = 0.
				c.m.transform = before
				c.next = prev
				break
	c.flash.light_color = Color("ff1937") if c.red.visible else Color("236eff")
	art.wheels(c, c.m.position.distance_to(at), t, true)


func finish(caught: bool) -> void:
	var tier: int = world.wanted.level
	reset()
	world.wanted.reset()
	if caught:
		arrests += 1
		if world.motor.driving:
			world.motor.leave()
		if world.life.demo:
			world.home_base()
		else:
			world.jobs.arrested()
		fine_print = ""
		world.heist.play(2)
	else:
		if tier == 5 and not world.life.demo:
			world.events.award(2)
		resolved += 1
		var bonus := 0
		world.heist.total += bonus
		world.motor.save()
		world.heist.play(3)
		fine_print = (
			"Испытание пройдено!"
			if world.life.demo
			else ("Погоня окончена    +%d ₽" % bonus if bonus else "Погоня окончена")
		)
	world.life.demo = false
	world.impact.marked = false
	world.impact.calm = 10.
	recovery = 4.5


func step(dt: float, t: float, walking: bool, occupied: bool) -> void:
	recovery = maxf(0., recovery - dt)
	if not walking:
		siren.stream_paused = true
		return
	if world.wanted.level <= 1:
		if on:
			reset()
		return
	if occupied:
		siren.stream_paused = true
		if world.heist.busy():
			notify_guard()
			for g in town.sentries:
				if g.alert <= 0.:
					continue
				g.tick -= dt
				if g.tick <= 0.:
					g.tick = .7
					art.route(g, grid.walk(g.m.position, world.jobs.exit_at))
				if g.m.position.distance_to(world.jobs.exit_at) > 2.1:
					art.advance(g, 2.38, dt)
				else:
					g.moving = false
		grace = 2.6
		close = 0.
		unseen = 0.
		return
	siren.stream_paused = false
	if not on:
		start()
	var p: Vector3 = world.person.position
	var level: int = world.wanted.level
	if p.distance_to(tracked) > 30.:
		reset()
		start()
	tracked = p
	if last_star != level:
		lineup(level, p)
	duration += dt
	grace = maxf(0., grace - dt)
	seen = false
	distance = 1000.
	for g in town.sentries:
		if g.alert <= 0.:
			continue
		g.alert -= dt
		if g.m.position.distance_to(g.origin) > 24.:
			g.alert = 0.
		if g.alert <= 0.:
			art.route(g, grid.walk(g.m.position, g.origin))
		else:
			runner(g, 3.8, dt, p, 0)
	for i in FOOT[level]:
		if not cops[i].m.visible:
			continue
		runner(cops[i], RUN[level] - .09 * i, dt, p, i)
		art.animate(cops[i], dt, t, world.cam)
	var nearest := INF
	for i in UNITS[level]:
		var c := units[i]
		cruiser(c, DRIVE[level], dt, t, p, i)
		var range_: float = c.m.position.distance_to(p)
		if range_ < nearest:
			nearest = range_
			siren.position = c.m.position
	if heli.visible:
		var dest := p + Vector3(8. * cos(t * .53), 14., 9. * sin(t * .53))
		var ceiling: Dictionary = world.motor.ray(dest + Vector3.UP * 55, dest - Vector3.UP * 6)
		if not ceiling.is_empty():
			dest.y = maxf(dest.y, ceiling.position.y + 7.)
		heli.position = heli.position.move_toward(dest, dt * 22.)
		heli.rotation.y = atan2(p.x - heli.position.x, p.z - heli.position.z)
		heli.get_node("FalconRotor").rotate_y(dt * 27.)
		heli.get_node("FalconTail").rotate_x(dt * 37.)
		search.look_at(p + Vector3.UP, Vector3.FORWARD)
	world.routine.foot_reinforcements(dt)
	var refuge := p.distance_to(Vector3(-103, 1, 4)) < 14.
	var can_catch: bool = (
		distance < (1.69 if world.motor.driving else 1.53) and grace <= 0. and not refuge
	)
	close = clampf(close + dt * (1. if can_catch else -1.7) / SECONDS[level], 0., 1.)
	if close >= 1.:
		finish(true)
		return
	if refuge or not seen:
		unseen += dt * (5. if refuge else 1.)
		if unseen >= break_time():
			finish(false)
	else:
		unseen = 0.
		if grace <= 0.:
			pressure += dt
			if pressure >= 10. and level < 5:
				pressure = 0.
				world.wanted.alert(0)
				world.heist.play(1)


func break_time() -> float:
	return 13. + world.wanted.level * 2.5


func info() -> String:
	if not on:
		if world.impact.worry > .01:
			return "Патруль проверяет тебя    •    %d %%" % roundi(world.impact.worry * 100.)
		return fine_print if recovery > 0 else ""
	if grace > 0.:
		return "Патруль рядом    ·    Фора %.1f с" % grace
	if close > .005:
		return "Задержание    %d %%" % roundi(100. * close)
	if unseen > .26:
		return "Уход от погони    %.1f с" % maxf(0., break_time() - unseen)
	var star: int = world.wanted.level
	return [
		"",
		"",
		"Погоня   ·   2 полицейских и машина",
		"Погоня   ·   2 полицейских и машина",
		"Погоня   ·   3 полицейских и 2 машины",
		"Погоня   ·   4 полицейских, 3 машины и вертолёт"
	][star]
