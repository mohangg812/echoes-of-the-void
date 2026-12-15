extends Node3D
const BETS := [0, 300, 800, 1500]
const PACE := [0., 7.5, 10.2, 12.65]
var g
var club
var racers: Array[Dictionary] = []
var tier := 0
var live := false
var progress := [-10., -19.]
var rivals: Array[Dictionary] = []
var bursts: Array[Node3D] = []
var props: Array[Node3D] = []
var age := 0.
var bouts := [0., 9.3]
var lengths := [25., 26.]
var winners := [0, 1]


func setup(c) -> void:
	club = c
	g = c.g
	for i in 2:
		var car: Dictionary = g.life.actors.car(1 + i * 4)
		g.life.cars.add_body(car)
		car.body.collision_layer = 0
		car.m.hide()
		racers.append(car)
		var spot := Vector3(1.3 + i * 14.75, .09, 98.98)
		for side in [-1, 1]:
			var a: Dictionary = g.life.actors.actor(1 + i * 8 + side, spot)
			a.m.rotation.y = -PI * .5 * side
			a.origin = spot
			rivals.append(a)
		var fx: Node3D = g.pit.part("Burst", self, spot)
		bursts.append(fx)
		fx.hide()
		for actor in rivals.slice(i * 2):
			var prop: Node3D = g.pit.part("Riva", actor.m, Vector3(.32, 1.12, .51))
			prop.rotation.y = -PI * .5
			props.append(prop)
			prop.hide()


func match_start(n: int) -> void:
	g.events.launch(5)
	tier = n
	progress = [-10., -19.]
	g.events.join()


func reset() -> void:
	for car in racers:
		car.bias = 0.
		car.m.hide()
		car.body.collision_layer = 0
		car.stun = 0.
	tier = 0
	live = false


func prize() -> int:
	var amount: int = 335 if tier == 0 else BETS[tier] * 2
	club.credit(0, 7 + tier * 5)
	reset()
	return amount


func race(dt: float) -> void:
	if tier == 0:
		return
	var e = g.events
	if (
		e.active != 5
		or (live and e.timer <= 0.)
		or g.life.chase.on
		or (live and not g.motor.driving)
	):
		g.jobs.toast("Заезд прерван    •    Ставка потеряна")
		if e.active == 5:
			e.reset()
		reset()
		return
	if e.timer <= 0.:
		return
	live = true
	var loop: PackedVector3Array = g.life.streets.circuits[0]
	var furthest := 0.
	for i in 2:
		var c := racers[i]
		var s: float = progress[i] + 258.
		var pos: Vector3 = g.life.cars.sample(loop, s)
		var delta: Vector3 = g.life.cars.sample(loop, s + 1.) - pos
		var fwd := delta.normalized()
		var turn: float = fwd.dot(pos.direction_to(g.life.cars.sample(loop, s + 12.)))
		var speed: float = (
			PACE[tier]
			* (1. - .076 * i)
			* clampf(turn, .61, 1.)
			* minf(1., .44 + (48. - e.timer) * .75)
		)
		c.stun = maxf(0., float(c.get("stun", 0.)) - dt)
		var lateral := fwd.cross(Vector3.UP)
		var lane := 0.
		var bodies: Array = g.life.cars.cars.duplicate()
		bodies.append({m = g.motor.car})
		if i > 0:
			bodies.append(racers[0])
		for other in bodies:
			var to: Vector3 = other.m.position - pos
			if to.length_squared() > 82. or to.dot(fwd) < -4.1:
				continue
			if absf(to.dot(lateral)) < 1.87:
				lane = 2.68
			if (
				other.m == g.motor.car
				and to.dot(fwd) > 0.
				and to.dot(fwd) < 6.31
				and absf(to.dot(lateral) + float(c.get("bias", 0.))) < 2.55
			):
				speed = minf(speed, maxf(0., to.dot(fwd) - 5.46) * 4.)
			if (
				i > 0
				and other.m == racers[0].m
				and to.dot(fwd) < 5.
				and to.dot(fwd) > 0.
				and absf(to.dot(lateral) + float(c.get("bias", 0.))) < 2.28
			):
				speed = 0.
		c.bias = move_toward(float(c.get("bias", 0.)), lane, dt * 6.4)
		var at: Vector3 = pos - lateral * c.bias
		var forward: Vector3 = -g.motor.car.basis.z
		var stopped: bool = g.life.cars.collision(at, fwd, g.motor.car.position, forward)
		if stopped and (g.motor.car.position - at).dot(fwd) > 0.:
			speed = 0.
		var dist := speed * dt if c.stun <= 0. else 0.
		progress[i] += dist / maxf(.25, delta.length())
		c.m.visible = true
		c.m.position = at
		c.dir = fwd
		if stopped and c.body.collision_layer == 8:
			c.m.position -= fwd * minf(.41, dist)
		if at.distance_to(g.motor.car.position) > 5.6:
			c.body.collision_layer = 8
		c.m.rotation.y = atan2(fwd.x, fwd.z)
		g.life.actors.wheels(c, dist, age, false)
		furthest = maxf(furthest, progress[i])
	if furthest >= 252.:
		g.jobs.toast("Соперник пришёл первым    •    Ставка потеряна")
		e.reset()
		reset()
	else:
		g.dash.event_title = (
			"Ставка %d ₽    /    Ворота %d из 10    /    Соперник  %d%%"
			% [BETS[tier], e.stage, roundi(furthest / 2.52)]
		)


func step(dt: float) -> void:
	age += dt
	race(dt)
	for i in 2:
		bouts[i] += dt
		if bouts[i] >= lengths[i]:
			bouts[i] = 0.
			lengths[i] = randf_range(22., 38.)
			winners[i] = randi_range(0, 1)
		var phase: float = bouts[i]
		var act := phase < 14.4
		var p := fmod(phase, 1.8) / 1.8
		var side: int = (floori(phase / 1.8) + winners[i]) % 2
		var motion := smoothstep(.15, .43, p) * (1. - smoothstep(.45, .69, p))
		var knock := (
			smoothstep(.43, .58, p) * (1. - smoothstep(.59, .87, p))
			if i == 0
			else smoothstep(.7, .82, p) * (1. - smoothstep(.84, 1., p))
		)
		var length_ := .79 if i == 0 else 2.45
		var hit := .48 if i == 0 else .45
		for j in 2:
			var a := rivals[i * 2 + j]
			props[i * 2 + j].visible = i == 1 and act
			var wind: float = motion if j == side and act else 0.
			var recoil: float = knock if j != side and act else 0.
			var off := length_ - .28 * wind + .32 * recoil if act else length_ + .36
			a.m.position = a.origin + Vector3((2 * j - 1) * off, 0, .1 * sin(phase * 3. + j))
			a.moving = act
			a.pace = .47 + wind
			g.life.actors.animate(a, dt, age, g.cam)
			var dazed: float = (
				smoothstep(14.1, 14.58, phase) * (1. - smoothstep(15.75, 16.53, phase))
				if j == winners[i]
				else 0.
			)
			a.m.rotation.x = -.48 * recoil + .23 * wind + .74 * dazed
			a.m.position.y -= .24 * dazed
			if dazed > 0.:
				for k in [1, 5]:
					a.j[k].rotation.x = -1.38 * dazed
					a.j[k + 1].rotation.x = 1.43 * dazed
			a.m.rotation.y = (1. - 2 * j) * PI * .5
			if act:
				for k in [3, 7]:
					a.j[k].rotation.x = -.69 - .98 * wind if k == 3 else -.59 - .53 * recoil
					a.j[k + 1].rotation.x = -.82 + .74 * wind
		var from: Vector3 = rivals[i * 2 + side].m.position + Vector3.UP * 1.28
		var to: Vector3 = rivals[i * 2 + 1 - side].m.position + Vector3.UP * 1.23
		var fx := bursts[i]
		fx.visible = act and p >= hit and p < hit + .16
		fx.position = to.lerp(from, .1)
		fx.scale = Vector3.ONE * (.31 + maxf(0., p - hit) * 3.)
		fx.rotation.z = phase * 5.
