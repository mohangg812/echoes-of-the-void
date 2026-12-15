extends RefCounted

# Each neighbourhood has a local itinerary. Positions use Godot X/Z.
const WALKS := [
	[[-54, 27], [-47, 27], [-39, 27], [-29, 27], [-25, 27]],
	[[-54, 35], [-47, 35], [-36, 35], [-33, 39], [-34, 47]],
	[[-54, 21], [-54, 14], [-54, 8], [-56, 3], [-40, 3]],
	[[-31, 3], [-20, 2], [-13, 3], [-13, 16], [-13, 26]],
	[[-4, 9], [-4, 17], [-4, 27], [2, 27], [13, 27], [25, 27]],
	[[3, -7], [10, -6], [22, -6], [31, -6], [31, -15], [24, -22]],
	[[2, -24], [10, -24], [20, -24], [27, -24], [28, -15]],
	[[-3, -33], [3, -34], [12, -33], [21, -34], [34, -32], [45, -33]],
	[[51, -25], [61, -26], [64, -14], [63, -6], [56, 0]],
	[[-18, 50], [-29, 50], [-44, 50], [-53, 48]],
	[[-21, 59], [-15, 59], [-10, 59], [-5, 59], [0, 59]],
	[[-46, 81], [-33, 81], [-19, 81], [-6, 81], [6, 81]],
	[[10, 81], [18, 81], [27, 81], [40, 81], [49, 81]],
	[[-46, 98], [-27, 98], [-10, 98], [2, 98], [22, 98], [40, 98]],
	[[27, 39], [33, 41], [42, 40], [49, 44], [59, 45]],
	[[11, -82], [22, -82], [30, -82], [41, -82], [55, -82], [64, -85]],
	[[-28, -82], [-15, -82], [-7, -82], [0, -82], [9, -82]],
	[[-32, -60], [-23, -60], [-15, -60], [-8, -59], [-4, -61]],
	[[7, -73], [18, -74], [34, -74], [49, -73], [52, -64]],
	[[-54, -6], [-46, -7], [-42, -13], [-42, -23], [-51, -28]],
	[[-44, 27], [-42, 35], [-37, 36], [-41, 35]],
	[[-5, -24], [-4, -17], [-4, -8], [-6, 1], [-4, 6]]
]
const STAFF := [
	[8, -50.35, .105, 21.94, 0., "Мира", "Кофе с собой?", "Заказ ждут на станции!"],
	[7, -43.1, .105, 22.58, 0., "Лео", "Винил", "Сегодня играет фанк!"],
	[16, -35.77, .105, 22.23, 0., "Ника", "Аркада", "Следующий раунд за мной!"],
	[9, 17.92, .1, 93.94, 180., "Алекс", "MOTORI", "Подойди к авто и нажми P"],
	[7, -16.65, .081, 23.22, 90., "Рэй", "Арсенал", "Добро пожаловать!"],
	[9, 42, .083, 18.43, 0., "Софи", "Паром", "С палубы видно маяк!"],
	[5, -17.28, .157, 58.81, 180., "Кай", "Станция", "Экспресс идёт до порта"],
	[16, -28.76, .103, 22.56, 0., "Лина", "Киоск", "Загляни на рынок!"]
]
const POSTS := [
	[[-3, -34], [8, -34]],
	[[22, -32.8], [36, -32.8]],
	[[-26, 49], [-17, 49]],
	[[33, -5], [47, -5]],
	[[-4, -83], [8, -83]],
	[[27, -83], [39, -83]],
	[[49, -82], [61, -82]],
	[[-27, -60], [-16, -60]],
	[[8, 27], [23, 27]],
	[[36, 44], [48, 44]],
	[[-50, -6.8], [-44, -8.4]]
]
var art
var grid
var world
var traffic
var residents: Array[Dictionary] = []
var staff: Array[Dictionary] = []
var sentries: Array[Dictionary] = []
var delivery := false
var time_left := 0.
var rest := 0.
var boost := 0.
var msg := ""
var message_time := 0.
var best := -1
var clock := 0.
var destination: Label3D
var confirm := -1
var music := AudioStreamPlayer.new()
var record_owned := false
var preview := 0.


func setup(game, actors, net, streets) -> void:
	world = game
	art = actors
	grid = net
	traffic = streets
	music.stream = preload("res://assets/Coastline.wav")
	music.volume_db = -12.
	world.add_child(music)
	record_owned = world.heist.profile.get_value("collection", "coastline", false)
	music.finished.connect(replay)
	var names = [0, 3, 1, 6, 12, 14, 2, 4, 13, 5, 15]
	for i in WALKS.size():
		for k in 4 if i < 2 or i in [5, 7] else 2:
			var a = walker(
				WALKS[i], names[(i * 3 + k * 5) % names.size()], (i + k) % WALKS[i].size(), k
			)
			a.speed = 1.12 + fmod(.377 * (i + 3 * k), .61)
			a.n = residents.size()
			residents.append(a)
	for i in STAFF.size():
		var row: Array = STAFF[i]
		var a: Dictionary = art.actor(row[0], Vector3(row[1], row[2], row[3]))
		a.m.rotation.y = deg_to_rad(row[4])
		staff.append(a)
	for i in POSTS.size():
		var g = walker(POSTS[i], 10, 0, i)
		g.origin = g.m.position
		g.speed = 1.12
		g.alert = 0.
		sentries.append(g)
	traffic.people = residents + sentries
	destination = Label3D.new()
	destination.font = preload("res://assets/GolosText.ttf")
	destination.font_size = 42
	destination.outline_size = 11
	destination.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	destination.pixel_size = .007
	destination.modulate = Color("82ffdd")
	destination.text = "КАЙ   ▼"
	destination.position = staff[6].m.position + Vector3.UP * 2.7
	world.add_child(destination)
	destination.hide()


func walker(path: Array, model: int, slot: int, k: int) -> Dictionary:
	var points := PackedVector3Array()
	for pos in path:
		points.append(grid.at(grid.nearest(Vector3(pos[0], 0, pos[1]))))
	var nearby := residents + sentries
	var spot := points[slot]
	for j in 17:
		var open := true
		for other in nearby:
			if other.m.position.distance_squared_to(spot) < .79:
				open = false
		if open:
			break
		var angle := j * 2.4
		spot = grid.at(
			grid.nearest(points[slot] + Vector3(cos(angle), 0, sin(angle)) * (1.15 + j * .084))
		)
	var a: Dictionary = art.actor(
		model, spot, 1. if model == 10 else .91 + .023 * ((k + model) % 7)
	)
	a.points = points
	a.neighbours = []
	a.blocked = 0.
	a.slot = slot
	a.sign = 1 if slot == 0 else -1
	a.wait = .31 * (k % 5)
	a.m.rotation.y = atan2(
		points[slot + a.sign].x - points[slot].x, points[slot + a.sign].z - points[slot].z
	)
	return a


func next(a: Dictionary) -> void:
	if a.slot + a.sign >= a.points.size() or a.slot + a.sign < 0:
		a.sign *= -1
	a.slot += a.sign
	art.route(a, grid.walk(a.m.position, a.points[a.slot]))


func say(s: String) -> void:
	msg = s
	message_time = 3.25


func tip() -> String:
	if best == 6 and delivery:
		return "E    Отдать кофе Каю     +360 ₽"
	if message_time > 0.:
		return msg
	if best < 0:
		return ""
	if best == 1:
		if record_owned:
			return "E    Лео    ·    Включить или выключить Coastline"
		return "E    Лео    ·    Послушать Coastline    /    Пластинка 180 ₽"
	if best == 7:
		return "E    Лина    ·    Лимонад   60 ₽    /    Бег +20 % на минуту"
	if best == 0 and not delivery and rest <= 0.:
		return "E    Мира   ·   Доставить кофе на вокзал    +360 ₽"
	return "E    Поговорить   ·   %s    /    %s" % [STAFF[best][5], STAFF[best][6]]


func replay() -> void:
	if record_owned:
		music.play()


func toggle_music() -> void:
	if not record_owned:
		say("Пластинка продаётся у Лео в VINYL")
		return
	if music.playing:
		music.stop()
		say("Проигрыватель выключен")
	else:
		music.play()
		say("Coastline    ·    Z   Выключить музыку")


func purchase() -> void:
	var vinyl := best == 1
	if vinyl and record_owned:
		toggle_music()
		return
	var price := 180 if vinyl else 60
	if confirm != best or message_time <= 0.:
		if vinyl:
			preview = 6.
			music.play()
		art.talk(staff[best], "Послушай припев!" if vinyl else "Лайм и мята!")
		confirm = best
		say("%s    ·    E   Купить за %d ₽" % ["Coastline" if vinyl else "Лимонад", price])
		message_time = 4.5
		return
	confirm = -1
	if world.heist.total < price:
		say("Не хватает %d ₽" % (price - world.heist.total))
		return
	world.heist.total -= price
	if vinyl:
		record_owned = true
		preview = 0.
		world.heist.profile.set_value("collection", "coastline", true)
		music.play()
		say("Пластинка куплена    ·    Z   Музыка в городе и за рулём")
	else:
		boost = maxf(boost, 60.)
		say("Лимонад    ·    +20 % к бегу на 60 с")
	world.motor.save()
	world.heist.play(3)


func interact() -> bool:
	if best < 0:
		return false
	world.sound.voice(best, staff[best].m.position)
	if best == 1 or best == 7:
		if world.life.chase.on:
			say("Вернись после погони")
			return true
		purchase()
		return true
	var row: Array = STAFF[best]
	var line: String = row[7]
	if best == 0:
		boost = maxf(boost, 22.)
		if rest <= 0. and not delivery:
			time_left = 85.
			delivery = true
			destination.show()
			say("Заказ для Кая    ·    +20% к бегу на 22 с")
		else:
			line = "Твой кофе готов!"
	if best == 6 and delivery:
		delivery = false
		destination.hide()
		rest = 75.
		world.heist.total += 360
		world.motor.save()
		world.heist.play(3)
		line = "Спасибо, ещё горячий!"
		say("Кофе доставлен    +360 ₽")
	art.talk(staff[best], line)
	return true


func stroll(a: Dictionary, dt: float, t: float, quick: bool) -> void:
	a.moving = false
	if a.get("down", false):
		return
	if a.wait > 0.:
		a.wait -= dt
		return
	if a.next >= a.route.size():
		next(a)
		if not quick:
			a.wait = .62 + fposmod(t + a.id * 2.283, 2.52)
			if a.id == 10:
				a.wait = 1.24
			if a.id in [1, 6, 12, 13]:
				a.wave = .93
		return
	var p: Vector3 = a.m.position
	if traffic.world.motor.driving and not grid.on_road.has(grid.cell_at(p)):
		var wheel = traffic.world.motor
		var here: Vector3 = wheel.car.to_local(p)
		if (
			absf(here.x) < 4.8
			and absf(here.y) < 1.5
			and here.z * signf(wheel.speed) < 0.
			and absf(here.z) < 2.9 + absf(wheel.speed) * 1.95
		):
			var goal: Vector3 = wheel.car.to_local(a.route[a.next])
			if absf(goal.x) < absf(here.x) - .36 or here.x * goal.x < 0.:
				return
	if grid.on_road.has(grid.cell_at(p)) or grid.on_road.has(grid.cell_at(p + a.m.basis.z * .75)):
		for car in traffic.cars:
			if car.speed > 1. and traffic.in_front(car, p, 1.9, 5.75):
				return
	if p.z > 53. and traffic.near_track(p + a.m.basis.z * .93):
		return
	var before: Vector3 = a.m.position
	var waypoint: Vector3 = a.route[a.next]
	if not a.neighbours.is_empty() and before.distance_squared_to(waypoint) < .66:
		a.next += 1
		if a.next >= a.route.size():
			return
		waypoint = a.route[a.next]
		a.blocked = 0.
	art.advance(a, a.speed * (1.9 if quick else 1.), dt)
	# Briefly shift an approaching pair towards opposite sides of the pavement.
	for b in a.neighbours:
		var v: Vector3 = b.position - a.m.position
		var dist := v.length_squared()
		if dist > .98:
			continue
		var dir: Vector3 = (a.m.position - before).normalized()
		var along := v.dot(dir)
		if along < 0.:
			continue
		var side := Vector3(-dir.z, 0., dir.x)
		var lateral := v.dot(side)
		if lateral > 0.:
			side = -side
		var spot: Vector3 = (
			a.m.position + side * dt * minf(1.7, maxf(0., (.61 - absf(lateral)) * 6.))
		)
		if grid.clear(grid.cell_at(spot + side * .17)):
			a.m.position = spot
		if dist < .345 and along > .03:
			var delta: Vector3 = (a.m.position - b.position).normalized()
			var safe: Vector3 = b.position + delta * .59
			if grid.clear(grid.cell_at(safe)):
				a.m.position = safe

	if a.m.position.distance_to(waypoint) >= before.distance_to(waypoint) - dt * .1:
		a.blocked += dt
		if a.blocked > 1.3:
			a.blocked = 0.
			art.route(a, grid.walk(a.m.position, a.points[a.slot]))
	else:
		a.blocked = maxf(0., a.blocked - dt * .3)


func step(dt: float, t: float, walking: bool, danger: bool) -> void:
	clock = t
	best = -1
	if preview > 0.:
		preview -= dt
		if preview <= 0. and not record_owned:
			music.stop()
	rest = maxf(0., rest - dt)
	message_time = maxf(0., message_time - dt)
	var at: Vector3 = world.person.position
	var free: bool = (
		walking and not world.motor.driving and not world.heist.busy() and not world.transit.busy()
	)
	if walking:
		boost = maxf(0., boost - dt)
		if delivery:
			time_left -= dt
			destination.position.y = 2.84 + .12 * sin(4 * t)
			if time_left <= 0.:
				delivery = false
				destination.hide()
				say("Кофе остыл   ·   Возьми новый заказ в кафе")
	if int(t * 6.) != int((t - dt) * 6.):
		for a in traffic.people:
			a.neighbours.clear()
			for b in traffic.people:
				if (
					a.m != b.m
					and b.m.visible
					and a.m.position.distance_squared_to(b.m.position) < 5.
				):
					a.neighbours.append(b.m)
	for a in residents:
		if not a.m.visible:
			continue
		var d: float = a.m.position.distance_squared_to(at)
		var flee: bool = walking and danger and d < 68.
		if free and not danger and d < 2.1 and world.person.wave > 1.28:
			if a.wave <= 0.:
				world.sound.voice(10, a.m.position)
			a.wait = 1.57
			a.wave = 1.66
			art.face(a, at, dt)
		stroll(a, dt, t, flee)
		# A stopped pedestrian can also be caught up by someone turning a corner.
		for other in a.neighbours:
			var delta: Vector3 = a.m.position - other.position
			if delta.length_squared() >= .28:
				continue
			if delta.length_squared() < .0001:
				delta = a.m.basis.x
			var safe: Vector3 = other.position + delta.normalized() * .53
			if grid.clear(grid.cell_at(safe)):
				a.m.position = Vector3(safe.x, a.m.position.y, safe.z)
		art.animate(a, dt, t, world.cam)
	var nearest := 2.46
	for i in staff.size():
		var a = staff[i]
		var dist: float = a.m.position.distance_to(at)
		if (
			free
			and dist < nearest
			and world.motor.ray(at + Vector3.UP * 1.41, a.m.position + Vector3.UP * 1.43).is_empty()
		):
			nearest = dist
			best = i
		if free and dist < 3.96:
			art.face(a, at, dt)
		else:
			a.m.rotation.y = lerp_angle(a.m.rotation.y, deg_to_rad(STAFF[i][4]), minf(1., dt * 2.4))
		art.animate(a, dt, t, world.cam)
	if confirm >= 0 and best != confirm:
		message_time = 0.
		confirm = -1
	for g in sentries:
		if g.alert <= 0.:
			stroll(g, dt, t, false)
		art.animate(g, dt, t, world.cam)
