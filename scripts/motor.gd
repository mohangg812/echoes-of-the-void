extends Node

const CARS := [
	"Volt",
	"Lira",
	"Azur",
	"Brisa",
	"Rayo",
	"Mesa",
	"Vento",
	"Cobre",
	"Marea",
	"Kumo",
	"Dorado",
	"Vesper"
]
const HOMES := ["Квартира над кафе", "Вилла", "Пентхаус в башне"]
const PRICE := [2350, 7450, 15300, 4200, 13400, 18900]
var tuning
const LIMIT := [18., 23., 28., 21., 26., 20., 32., 21., 27., 25., 22., 36.]
const ACCEL := [11., 9.2, 9.8, 10.6, 12.4, 8.7, 13.2, 9.7, 14.4, 11.8, 8.85, 15.2]
const TURN := [2.47, 2.92, 2.37, 2.78, 2.58, 2.27, 2.71, 2.37, 3.54, 3.22, 2.38, 2.87]

var city: Node3D
var player: CharacterBody3D
var wallet
var camera: Camera3D
var driving := false
var points: Array[Vector3] = []
var garage: Array[Node3D] = []
var property_spawns: Array[Vector3] = []
var roads: Array[Transform3D] = []
var car := CharacterBody3D.new()
var hull := CollisionShape3D.new()
var bank := 0.
var slope := 0.
var bump := 0.
var previous_grade := 0.


func ground(at: Vector3) -> Dictionary:
	var hit := ray(at + Vector3.UP * 1.12, at - Vector3.UP * 1.21)
	if hit.is_empty() or absf(hit.normal.y) < .69:
		return {}
	return hit


func fit_road(dir: Vector3, pos: Vector3) -> Dictionary:
	var across: Vector3 = car.basis.x * .76
	var fl := ground(pos + dir * 1.36 - across)
	var fr := ground(pos + dir * 1.36 + across)
	var rl := ground(pos - dir * 1.36 - across)
	var rr := ground(pos - dir * 1.36 + across)
	var center := ground(pos)
	if center.is_empty():
		return {}
	var height: float = center.position.y
	if absf(height - pos.y) > .26:
		return {}
	if fl.is_empty() or fr.is_empty() or rl.is_empty() or rr.is_empty():
		return {}
	var f: float = (fl.position.y + fr.position.y) * .5
	var r: float = (rl.position.y + rr.position.y) * .5
	if absf(f - r) > 1.47:
		return {}
	var tilt: float = atan2(f - r, 2.72)
	var cross_grade: float = atan2(
		fr.position.y + rr.position.y - fl.position.y - rl.position.y, 3.04
	)
	return {
		y = maxf(height, (f + r) * .5) + .01, pitch = tilt, roll = clampf(cross_grade, -.32, .32)
	}


func seat_hull(pitch: float, camber: float) -> void:
	var tilt := Basis.from_euler(Vector3(pitch, 0, camber))
	hull.transform = Transform3D(tilt, tilt.y * .765)


var box := BoxShape3D.new()
var selected := -1
var residence := -1
var parked := -1
var speed := 0.
var steering := 0.
var roll := 0.
var camera_angle := 0.
var camera_pitch := .34
var manual := 0.
var note := ""
var note_time := 0.
var price_confirm := -1
var checkpoint: Transform3D
var homes_yaw := [0., deg_to_rad(13), deg_to_rad(172)]


func setup(town: Node3D, person: CharacterBody3D, h, cam: Camera3D) -> void:
	city = town
	player = person
	wallet = h
	if not wallet.profile.has_section_key("economy", "version"):
		if (
			wallet.profile.get_value("career", "xp", 0) >= 160
			or wallet.profile.has_section_key("fest", "1")
		):
			wallet.profile.set_value("garage", "brisa", true)
		wallet.profile.set_value("economy", "version", 23)
	camera = cam
	add_child(car)
	box.size = Vector3(1.97, .985, 4.35)
	hull.shape = box
	seat_hull(0., 0.)
	car.add_child(hull)
	car.collision_mask = 1
	car.collision_layer = 0
	car.hide()
	for i in 3:
		var display: Node3D = city.get_node("MotorCar%d" % i)
		points.append(display.global_position)
		var model := Node3D.new()
		model.name = "Owned%d" % i
		car.add_child(model)
		garage.append(model)
		model.hide()
		var shell := display.duplicate() as Node3D
		model.add_child(shell)
		shell.transform = Transform3D.IDENTITY
		for wheel in 4:
			var template: Node3D = city.get_node("MotorTire%dW%d" % [i, wheel])
			var part := template.duplicate() as Node3D
			model.add_child(part)
			part.transform = display.global_transform.affine_inverse() * template.global_transform
	var twin := city.get_node("Puente") as Node3D
	points.append(Vector3(-47.11, .03, 26.67))
	points.append(Vector3(-50.5, 4.4, -7.03))
	points.append(twin.to_global(Vector3(0, .1, 5.57)))
	property_spawns.append(Vector3(-48.13, 4.2, 19.58))
	property_spawns.append(Vector3(-48.79, 8.48, -23.05))
	property_spawns.append(twin.to_global(Vector3(-10, 4.96 + 6 * 18.3 / 7., -.57)))
	selected = wallet.profile.get_value("garage", "current", -1)
	residence = wallet.profile.get_value("garage", "home", -1)
	if selected < 0 or selected >= CARS.size() or not owned_car(selected):
		selected = -1
	if residence < 0 or residence > 2 or not owned(residence + 3):
		residence = -1
	var paths: Array = JSON.parse_string(
		FileAccess.get_file_as_string("res://assets/street_path.json")
	)
	for path in paths:
		for i in range(1, path.size()):
			var a := Vector3(path[i - 1][0], .065, -path[i - 1][1])
			var b := Vector3(path[i][0], .065, -path[i][1])
			var d := b - a
			if d.length() < .05:
				continue
			var count := ceili(d.length() / 1.75)
			for k in count:
				var pos := a.lerp(b, (k + .5) / count)
				if (
					pos.distance_to(Vector3(5, 0, 61.7)) < 4.8
					or pos.distance_to(Vector3(-82.6, 0, 55)) < 5.4
				):
					continue
				roads.append(Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), pos))


func owned_car(i: int) -> bool:
	if i >= 4:
		return owned(i + 2)
	return (
		owned(i)
		if i < 3
		else (
			wallet.profile.get_value("career", "xp", 0) >= 640
			or wallet.profile.get_value("garage", "brisa", false)
		)
	)


func owned(i: int) -> bool:
	return wallet.profile.get_value("garage", "owned_" + str(i), false)


func save() -> void:
	wallet.repository.commit()


func write_profile(data: ConfigFile) -> void:
	data.set_value("score", "credits", wallet.total)
	data.set_value("garage", "current", selected)
	data.set_value("garage", "home", residence)


func nearby() -> int:
	for i in points.size():
		if player.position.distance_to(points[i]) < (3.55 if i < 3 else 1.94):
			return i
	return -1


func say(s: String, delay: float = 3.) -> void:
	note = s
	note_time = delay


func item(i: int) -> String:
	return CARS[i] if i < 3 else HOMES[i - 3]


func tip() -> String:
	if wallet.busy():
		return ""
	if driving:
		if note_time > 0.:
			return note
		return "%s     ·     %d км/ч" % [CARS[parked], roundi(absf(speed) * 3.6)]
	if note_time > 0:
		return note
	if wallet.message_time > 0:
		return ""
	var i := nearby()
	if i >= 0:
		if owned(i):
			if i < 3 and selected == i:
				return "%s    ·    C   Выехать из салона" % item(i)
			if i >= 3:
				return "%s    ·    P   Войти" % item(i)
			return "%s    ·    P   Выбрать" % item(i)
		return "%s    ·    %d ₽    ·    P   Купить" % [item(i), PRICE[i]]
	if parked != -1 and player.position.distance_to(car.position) < 3.54:
		return "C   Сесть в %s" % CARS[parked]
	if absf(player.position.x - 9) < 14.5 and absf(player.position.z - 89) < 9.7:
		return "MOTORI    ·    Подойди к машине и нажми P"
	return ""


func hint() -> String:
	return "W / S   Газ и задний ход     A / D   Руль     Пробел   Тормоз     C   Выйти"


func key(code: Key) -> bool:
	if wallet.busy():
		return false
	if driving:
		if code in [KEY_T, KEY_Y, KEY_H, KEY_F11]:
			return false
		if code in [KEY_C, KEY_ESCAPE, KEY_TAB]:
			leave()
		return true
	match code:
		KEY_P:
			var i := nearby()
			if i < 0:
				say("Покупки   ·   Подойди к машине в салоне или ко входу в жильё")
			elif not owned(i) and wallet.total < PRICE[i]:
				say("Не хватает %d ₽   ·   Заработай на ограблениях" % (PRICE[i] - wallet.total))
			elif not owned(i) and (price_confirm != i or note_time <= 0.):
				price_confirm = i
				say(
					"%s   ·   Подтверди покупку за %d ₽ повторным нажатием P" % [item(i), PRICE[i]],
					4.
				)
			else:
				price_confirm = -1
				if not owned(i):
					wallet.total -= int(PRICE[i])
					wallet.profile.set_value("garage", "owned_" + str(i), true)
					wallet.play(3)
				if i < 3:
					selected = i
					say("%s    ·    C   За руль     X   Сменить авто" % item(i))
				else:
					residence = i - 3
					player.spawn(property_spawns[residence], homes_yaw[residence])
					say(HOMES[residence] + "    ·    P   Выйти")
				save()
		KEY_C:
			if selected == -1:
				say("Сначала купи машину в салоне MOTORI")
			else:
				enter()
		KEY_X:
			for n in range(1, CARS.size() + 1):
				var candidate := posmod(selected + n, CARS.size())
				if owned_car(candidate):
					selected = candidate
					save()
					say("Гараж    ·    %s    ·    C   За руль" % CARS[selected])
					break
			if selected < 0:
				say("В гараже пока пусто")
		_:
			return false
	return true


func ray(a: Vector3, b: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(a, b, 1)
	query.hit_back_faces = true
	return player.get_world_3d().direct_space_state.intersect_ray(query)


func free_at(t: Transform3D, shape: Shape3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = 1 | 8
	query.shape = shape
	query.transform = t
	return player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func road_ahead(space: Transform3D) -> bool:
	var ahead := space.origin - space.basis.z * 7.5
	for lane in roads:
		if lane.origin.distance_squared_to(ahead) < 3.24:
			return true
	return false


func enter() -> void:
	var prior_size := box.size
	box.size = Vector3(.69, 1.21, 2.55) if selected == 8 else Vector3(1.97, .985, 4.35)
	if parked != selected or player.position.distance_to(car.position) > 3.54:
		var dist := INF
		var best: Transform3D
		for space in roads:
			var d := player.position.distance_squared_to(space.origin)
			if d >= dist:
				continue
			if not road_ahead(space):
				d += 144.
			if d >= dist:
				continue
			if not free_at(space.translated(Vector3.UP * .71), box):
				continue
			# Prefer a clear stretch for pulling away, even if a closer point fits.
			for forward in [2.4, 5.25]:
				var probe: Vector3 = Vector3.UP * .71 - space.basis.z * forward
				if not free_at(space.translated(probe), box):
					d += 81.
					break
			if d >= dist:
				continue
			var hit := ray(space.origin + Vector3.UP * .14, space.origin - Vector3.UP * .2)
			if hit.is_empty():
				continue
			space.origin.y = hit.position.y + .012
			best = space
			dist = d
		if is_inf(dist):
			box.size = prior_size
			say("Нет свободного места на дороге")
			return
		checkpoint = best
		car.transform = best
	parked = selected
	box.size = Vector3(.69, 1.21, 2.55) if parked == 8 else Vector3(1.97, .985, 4.35)
	tuning.driver.position = (
		tuning.sitting_pos + (Vector3(.385, .22, -.045) if parked == 8 else Vector3.ZERO)
	)
	for i in garage.size():
		garage[i].visible = i == parked
	bank = 0.
	slope = 0.
	bump = 0.
	previous_grade = 0.
	seat_hull(0., 0.)
	steering = 0.
	speed = 0.
	car.collision_layer = 0
	car.show()
	driving = true
	tuning.reset_drive()
	wallet.jobs.g.impact.clear_motion()
	manual = 0.
	camera_pitch = .34
	car.force_update_transform()
	player.position = car.position
	camera_angle = car.rotation.y
	player.hide()
	player.jumping = false
	note_time = 0.
	aim(0.)


func leave() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = player.BODY_RADIUS
	capsule.height = player.BODY_HEIGHT
	var center: Vector3 = Vector3.UP * (capsule.height * .5 + player.SHELL_OFFSET)
	var dest := checkpoint.origin + Vector3.UP * .04
	var success := false
	for site: Transform3D in [car.transform, checkpoint]:
		for offset in [
			Vector3(-1.65, 0, 0),
			Vector3(1.65, 0, 0),
			Vector3(0, 0, 2.95),
			Vector3(0, 0, -2.95),
			Vector3(2.3, 0, 1.5),
			Vector3(-2.3, 0, 1.5)
		]:
			var spot: Vector3 = site * offset
			var hit := ray(spot + Vector3.UP * .68, spot - Vector3.UP * .85)
			if hit.is_empty():
				continue
			var pos: Vector3 = hit.position + Vector3.UP * .09
			if free_at(Transform3D(Basis.IDENTITY, pos + center), capsule):
				dest = pos
				success = true
				break
		if success:
			break
	if success:
		garage[parked].show()
		car.collision_layer = 4
		player.collision_mask |= 4
	else:
		parked = -1
		car.hide()
	speed = 0.
	for smoke in tuning.smokes:
		smoke.emitting = false
	driving = false
	tuning.driver.hide()
	tuning.driver.rotation = Vector3.ZERO
	player.spawn(dest, car.rotation.y)
	player.aim(camera)
	note_time = 0.


func cancel() -> void:
	if driving:
		leave()
	note_time = 0.
	price_confirm = -1


func orbit(relative: Vector2) -> void:
	camera_angle -= relative.x * .004
	camera_pitch = clampf(camera_pitch + relative.y * .003, -.05, .78)
	manual = 2.3


func aim(dt: float) -> void:
	manual = maxf(0., manual - dt)
	if manual <= 0. and absf(speed) > .2:
		camera_angle = lerp_angle(
			camera_angle, car.rotation.y - clampf(tuning.slip * .032, -.41, .41), minf(1., dt * 4.)
		)
		camera_pitch = lerpf(camera_pitch, .34, minf(dt * 3., 1.))
	var origin := car.position + Vector3.UP * 1.21
	var tilt := clampf(camera_pitch - slope * .74 * cos(car.rotation.y - camera_angle), .04, 1.27)
	var behind := Vector3(0, 6.32 * sin(tilt), 6.32 * cos(tilt)).rotated(Vector3.UP, camera_angle)
	var hit := ray(origin, origin + behind)
	camera.position = origin + behind
	garage[parked].visible = true
	if not hit.is_empty():
		camera.position = hit.position - behind.normalized() * .19
		if camera.position.distance_to(origin) < 2.53:
			camera.position = origin
			garage[parked].visible = false
	tuning.driver.visible = driving and parked in [3, 8] and garage[parked].visible
	camera.look_at(origin - Vector3.BACK.rotated(Vector3.UP, camera_angle) * 2.65)


func step(dt: float, axis: Vector2, handbrake := false) -> bool:
	note_time = maxf(note_time - dt, 0.)
	if not driving:
		return false
	var brake := handbrake or Input.is_physical_key_pressed(KEY_SPACE)
	var throttle: float = -axis.y
	var goal: float = throttle * float(LIMIT[parked]) if throttle > 0. else throttle * 5.9
	goal *= .53 + .47 * tuning.hp[parked] * .01
	var acceleration: float = (
		ACCEL[parked] * wallet.jobs.g.pit.factor(parked, 0)
		if speed * goal >= 0.
		else 17. * wallet.jobs.g.pit.factor(parked, 2)
	)
	if absf(goal) < .03:
		acceleration = 4.7
	var drift_mode: bool = brake and absf(axis.x) > .12 and speed > 6. and parked != 8
	if drift_mode:
		speed = move_toward(speed, goal * .72, dt * (4.7 if goal > speed else 6.3))
	else:
		speed = move_toward(
			speed,
			0. if brake else goal,
			dt * (20. * wallet.jobs.g.pit.factor(parked, 2) if brake else acceleration)
		)
	steering = move_toward(steering, -axis.x, dt * 6.8)
	var impact = wallet.jobs.g.impact
	impact.motion(dt)
	tuning.swing(dt, brake)
	var alpha: float = (
		steering
		* TURN[parked]
		* wallet.jobs.g.pit.factor(parked, 1)
		* dt
		* clampf(speed * .28, -1., 1.)
		* (1.15 if brake else 1. - minf(.5, absf(speed) * .019))
	)
	alpha *= 1. - .33 * tuning.drift
	alpha += impact.yaw_impulse * dt
	var candidate := car.global_transform.rotated_local(Vector3.UP, alpha)
	if absf(alpha) > .0001 and free_at(candidate * hull.transform, box):
		car.transform = candidate
	var dir: Vector3 = -car.basis.z
	var previous_height := car.position.y
	if absf(speed) > .22:
		speed -= sin(slope) * dt * 6.2
	var travel: Vector3 = (dir * speed + car.basis.x * tuning.slip).limit_length(
		absf(speed) * 1.055
	)
	var next: Vector3 = car.position + (travel + impact.kick) * dt
	var road := fit_road(dir, next)
	var visual := garage[parked]
	if road.is_empty():
		speed = move_toward(-speed * .18, 0., .31)
		impact.kick = Vector3.ZERO
	else:
		next.y = road.y
		seat_hull(road.pitch, road.roll)
		var previous := car.position
		var actual := next - previous
		var collision := car.move_and_collide(actual)
		# Collision recovery between moving bodies must not dislodge the car
		# through the road, especially on the first frame after a garage spawn.
		if (
			absf(car.position.y - next.y) > .16
			or car.position.distance_squared_to(previous) > pow(actual.length() + .18, 2)
		):
			car.position = previous
			speed = 0.
		elif collision != null:
			impact.bounce(collision, dir)
		slope = road.pitch
		bank = lerpf(bank, road.roll, minf(1., dt * 14.))
		visual.rotation.x = slope
		visual.rotation.z = bank - steering * speed * .002
		if parked == 8:
			visual.rotation.z += steering * clampf(speed * .025, -.56, .56)
		if parked in [3, 8]:
			tuning.driver.rotation.x = slope
			tuning.driver.rotation.z = visual.rotation.z
	roll = fposmod(roll - speed * dt / .363, TAU)
	for i in 4:
		visual.get_child(i + 1).rotation = Vector3(roll, steering * .49 if i < 2 else 0., 0.)
	tuning.present(dt, car.position.y - previous_height, brake or throttle * speed < -.4)
	player.position = car.position
	impact.people()
	aim(dt)
	if impact.shake > .001:
		camera.position += (
			camera.basis
			* Vector3(sin(impact.clock * 96.), cos(impact.clock * 71.), 0)
			* impact.shake
		)
	return true
