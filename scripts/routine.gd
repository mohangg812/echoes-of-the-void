extends Node
var g
var sitters: Array[Dictionary] = []
var clients: Array[Dictionary] = []
var gear: Dictionary = {}
var route_for_hour := -1
var timer := 0.
var dismounted: Array[Dictionary] = []
var arrival: Array = []
const ERRANDS := [
	[[-50.5, 26.5], [-49., 26.5], [-47., 27.], [-47., 25.], [-47.6, 23.5]],
	[[-35., 27.], [-34., 27.], [-34., 25.], [-34., 22.75]],
	[[-25., 27.], [-28., 27.], [-27., 27.], [-27., 25.], [-28., 23.45]],
	[[-42., 27.], [-40.5, 26.], [-40.5, 24.], [-41.5, 22.72]]
]


func setup(world) -> void:
	g = world
	var art = g.life.actors
	for i in 6:
		var pos := Vector3([-50., -33., -16., 1., 17., 35.][i], .04, 96.9)
		var a: Dictionary = art.actor([6, 0, 4, 13, 3, 14][i], pos)
		sitters.append(a)
		attach(a, i % 2 == 0)
	for i in ERRANDS.size():
		var row: Array = ERRANDS[i]
		var a: Dictionary = art.actor([12, 3, 5, 14][i], Vector3(row[0][0], .08, row[0][1]))
		a.speed = 1.3
		a.wait = .6 + 1.6 * i
		a.entering = true
		a.idx = i
		clients.append(a)
		attach(a, i == 0)
	for a in g.life.crowd.residents:
		if a.n % 4 == 0:
			attach(a, a.n % 8 == 0)
		a.original = a.points.duplicate()
	for i in 3:
		var a: Dictionary = art.actor(17 if i % 2 else 11, Vector3.ZERO)
		a.m.hide()
		dismounted.append(a)
		arrival.append(0.)


func attach(a: Dictionary, cup: bool) -> void:
	var model: Node3D = g.props.make("Cup" if cup else "Handset", a.j[8], Vector3(0, -.256, .079))
	model.hide()
	gear[a.m] = [model, cup]


func relax(a: Dictionary, sitting: bool) -> void:
	if not gear.has(a.m):
		return
	var obj: Node3D = gear[a.m][0]
	var drink: bool = gear[a.m][1]
	var active: bool = not a.moving and a.wave <= 0. and g.wanted.level == 0
	obj.visible = active
	if sitting:
		for i in [1, 5]:
			a.j[i].rotation.x = -1.52
			a.j[i + 1].rotation.x = 1.46
	if not active:
		return
	var t: float = timer * 1.72 + a.id
	var sip := clampf(1.7 * sin(t * .71) - .6, 0., 1.) if drink else .41
	a.j[7].rotation = Vector3(-.69 - sip * .33, 0., -.16)
	a.j[8].rotation = Vector3(-1.24 - .57 * sip, .15, .25)
	obj.rotation.x = 1.93 + .47 * sip
	a.j[0].rotation.x = -.19 + .23 * sip if drink else -.29
	if not drink:
		a.j[3].rotation.x = -.71 + .1 * sin(t * 4.)
		a.j[4].rotation.x = -1.05
		a.j[4].rotation.z = -.66


func routine(dt: float) -> void:
	var h: float = g.island.hour
	var period := (
		0 if h >= 6 and h < 10 else 1 if h >= 10 and h < 17 else 2 if h >= 17 and h < 22 else 3
	)
	if route_for_hour == period:
		return
	route_for_hour = period
	for a in g.life.crowd.residents:
		a.m.visible = period != 3 or a.n % 3 == 0
		if a.n % 5 == 1:
			var idx: int = (a.n / 5) % 5
			var point: Vector3 = a.original[-1]
			if period == 0:
				point = g.life.crowd.staff[[0, 1, 7, 5, 6][idx]].m.position + Vector3.BACK * 2.
			elif period == 1:
				point = Vector3([-46., -40., -34., -27., -18.][idx], 0, 27.)
			elif period == 2:
				point = Vector3([-47., -19., 2., 25., 43.][idx], 0, 98.)
			a.points[a.points.size() - 1] = g.life.streets.at(g.life.streets.nearest(point))
	for a in clients:
		a.m.visible = period != 3
	for a in sitters:
		a.m.visible = period != 3 and g.island.climate != 3


func step(dt: float) -> void:
	timer += dt
	routine(dt)
	var art = g.life.actors
	for a in sitters:
		a.m.visible = route_for_hour != 3 and g.island.climate != 3
		if not a.m.visible:
			continue
		art.animate(a, dt, timer, g.cam)
		relax(a, true)
	for a in clients:
		if not a.m.visible or a.get("down", false):
			continue
		if a.wait > 0.:
			a.wait -= dt
			a.moving = false
		elif a.next == a.route.size():
			var pts := PackedVector3Array()
			var list: Array = ERRANDS[a.idx].duplicate()
			if not a.entering:
				list.reverse()
			for row in list:
				pts.append(Vector3(row[0], .09, row[1]))
			art.route(a, pts)
			a.entering = not a.entering
			if a.entering:
				var s: Dictionary = g.life.crowd.staff[[0, 2, 7, 1][a.idx]]
				art.face(a, s.m.position, 1.)
				a.wait = 4.2
				if a.m.position.distance_to(g.person.position) > 3.:
					s.wave = 1.37
					a.wave = .92
			else:
				a.wait = 1.8
		else:
			art.advance(a, a.speed, dt)
		art.animate(a, dt, timer, g.cam)
		relax(a, false)
	for a in g.life.crowd.residents:
		if not a.m.visible:
			continue
		if g.wanted.level > 0 and a.m.position.distance_squared_to(g.person.position) < 52.:
			a.j[3].rotation.z = 1.83
			a.j[7].rotation.z = -1.83
			a.j[0].rotation.x = -.24
			if a.n % 5 == 1 and a.m.position.distance_to(g.person.position) < 4.:
				g.sound.voice(11, a.m.position)
		elif not a.moving and not a.neighbours.is_empty() and a.wave <= 0.:
			art.face(a, a.neighbours[0].position, dt)
			a.j[4].rotation.x = -.84 - .35 * sin(timer * 5. + a.n)
		relax(a, false)


func foot_reinforcements(dt: float) -> void:
	var art = g.life.actors
	for i in mini(3, g.life.chase.units.size()):
		var car: Dictionary = g.life.chase.units[i]
		var a := dismounted[i]
		if not g.life.chase.on or not car.m.visible:
			a.m.hide()
			arrival[i] = 0.
			continue
		if not a.m.visible:
			if car.speed < .56 and car.m.position.distance_to(g.life.chase.last_seen) < 13.:
				arrival[i] += dt
			else:
				arrival[i] = 0.
			if arrival[i] > .95:
				var door: Vector3 = car.m.to_global(Vector3(1.54, 0, .26))
				a.m.position = g.life.streets.at(g.life.streets.nearest(door))
				a.tick = 0.
				a.m.show()
		if a.m.visible:
			g.life.chase.runner(a, 4.48 + .18 * i, dt, g.person.position, 0)
			art.animate(a, dt, timer, g.cam)
