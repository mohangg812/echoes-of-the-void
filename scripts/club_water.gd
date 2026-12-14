extends Node3D
const PIER := Vector3(-8, .09, 99.32)
const NAMES := ["Solana", "Jet"]
const LABELS := ["Катер Solana", "Гидроцикл Jet"]
const PRICE := [5100, 2400]
const SPEED := [23., 17.]
const COURSE := [
	Vector3(-30, -.45, 119),
	Vector3(-57, -.45, 128),
	Vector3(-20, -.45, 132),
	Vector3(24, -.45, 127),
	Vector3(50, -.45, 118),
	Vector3(11, -.45, 115),
	Vector3(-8, -.45, 111)
]
var club
var g
var fleet: Array[Node3D] = []
var ring: Node3D
var riding := -1
var next := 0
var speed := 0.
var vel := Vector3.ZERO
var pan := 0.
var tilt := 0.
var time := 0.


func setup(c) -> void:
	club = c
	g = c.g
	var deck := PIER + Vector3(0, 0, 3.18)
	g.pit.part("Dock", self, deck)
	g.props.furniture(self, deck + Vector3.DOWN * .078, Vector3(3.47, .207, 6.17))
	g.props.caption("МАРИНА", deck + Vector3.UP * 2.08)
	for i in 2:
		var hull: Node3D = g.pit.part(NAMES[i], self, Vector3.ZERO)
		fleet.append(hull)
		park(i)
	ring = g.props.make("Ring", self, COURSE[0])
	ring.hide()


func park(i: int) -> void:
	fleet[i].position = Vector3(-11.4 + 6.6 * i, -1.03, 104.76)
	fleet[i].rotation = Vector3(0, PI, 0)


func near() -> bool:
	return (
		g.person.position.distance_to(PIER) < 3.7
		or g.person.position.distance_to(PIER + Vector3.BACK * 4.6) < 2.65
	)


func board(i: int) -> void:
	riding = i
	time = 0.
	next = 0
	var hull := fleet[i]
	hull.position = Vector3(-8, -1.02, 110.95)
	hull.rotation.y = 1.985
	g.person.hide()
	var rider: Node3D = g.tuning.driver
	rider.reparent(hull, false)
	rider.rotation.y = 0.
	rider.position = (
		Vector3(0, .82 if i == 0 else .9, .64 if i == 0 else .32)
		+ (g.tuning.sitting_pos - Vector3(-.385, .805, .23))
	)
	rider.show()
	ring.show()
	mark()
	sail(0., Vector2.ZERO)


func mark() -> void:
	ring.position = COURSE[next]
	var offset: Vector3 = COURSE[next] - fleet[riding].position
	ring.rotation.y = atan2(offset.x, offset.z)


func disembark() -> void:
	if riding < 0:
		return
	var rider: Node3D = g.tuning.driver
	rider.hide()
	rider.reparent(g.motor.car, false)
	rider.rotation = Vector3.ZERO
	rider.position = g.tuning.sitting_pos
	park(riding)
	riding = -1
	vel = Vector3.ZERO
	pan = 0.
	tilt = 0.
	speed = 0.
	ring.hide()
	g.dash.event_title = ""
	g.person.spawn(PIER + Vector3(0, .13, 1.3), 0.)
	g.person.show()
	g.cam.fov = 65.
	g.person.aim(g.cam)


func idle(t: float) -> void:
	for i in 2:
		if riding != i:
			fleet[i].position.y = -1.05 + sin(t * 1.72 + i) * .091
			fleet[i].rotation.z = .041 * sin(t * 1.54 + i)


func sail(dt: float, input: Vector2) -> void:
	var hull := fleet[riding]
	time += dt
	var top: float = SPEED[riding]
	speed = move_toward(
		speed,
		-input.y * top * (.31 if input.y > 0 else 1.),
		dt * (6.8 + 3 * riding if input.y != 0. else 4.1)
	)
	hull.rotation.y -= input.x * (1.71 + .75 * riding) * dt * (1. if speed >= 0. else -1.)
	var facing := -Vector3(sin(hull.rotation.y), 0, cos(hull.rotation.y))
	vel = vel.lerp(facing * speed, 1. - exp(-dt * (3.25 + 1.6 * riding)))
	hull.position += vel * dt
	var p := hull.position
	var q := Vector3(clampf(p.x, -68., 63.), p.y, clampf(p.z, 108.4, 135.))
	var docked := Vector3(33, p.y, 106.)
	if q.distance_to(docked) < 9.7:
		q = docked + q.direction_to(docked) * -9.7
	if q.distance_squared_to(p) > .00001:
		var n: Vector3 = p.direction_to(q)
		vel = vel.bounce(n) * .44
		speed = -speed * .34
		hull.position = q
	hull.position.y = -1.03 + .086 * sin(time * 2.21) + absf(speed) * .0042 * sin(time * 5.)
	hull.rotation.z = lerpf(
		hull.rotation.z, input.x * speed / top * .28 + .032 * sin(time * 2.8), dt * 4.
	)
	hull.rotation.x = .066 * speed / top + .027 * sin(time * 2.35)
	g.person.position = hull.position
	var look := facing.rotated(Vector3.UP, pan)
	g.cam.position = hull.position + Vector3.UP * (3.17 + tilt) - look * (6.13 + absf(speed) * .043)
	g.cam.look_at(hull.position + Vector3.UP * .94 + look * 2.2)
	g.cam.fov = 61. + absf(speed) * .46
	if hull.position.distance_to(COURSE[next]) < 3.12:
		next += 1
		g.heist.play(1)
		if next == COURSE.size():
			next = 0
			club.credit(2, 12)
			g.jobs.toast("Круг по бухте    •    %.1f с    •    +12 репутации" % time)
			time = 0.
			g.jobs.save()
		mark()
	g.dash.event_title = (
		"Бухта    /    Буй %d из %d    /    %d м"
		% [next + 1, COURSE.size(), roundi(hull.position.distance_to(COURSE[next]))]
	)
