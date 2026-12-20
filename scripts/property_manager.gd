extends Node3D
const ASSETS := ["Triage", "TuneBench", "Appraiser"]
const ITEMS := ["Медстанция", "Верстак", "Стол оценщика"]
const INFO := [
	"Восстанови здоровье и возьми аптечку",
	"Полный ремонт выбранного транспорта",
	"Оценка даёт +12% к следующей продаже"
]
const COST := [1250, 2650, 4900]
const PAUSE := [240, 300, 480]
const BASE := [
	Vector3(-106.28, .09, -2.36), Vector3(-99.86, .09, -2.43), Vector3(-108.06, .09, 4.14)
]
var g
var db: ConfigFile
var points: Dictionary = {}
var pending_home := -1
var last_use := 0.
var clinic_ready := false
var priced := false
var bed := -1


func setup(world) -> void:
	g = world
	db = g.heist.profile
	priced = db.get_value("estate", "priced", false)
	clinic_ready = db.get_value("estate", "aid", false)
	bed = db.get_value("estate", "bed", -1)
	if bed not in [0, 1, 2] or not g.motor.owned(bed + 3):
		bed = -1
	call_deferred("restore")


func restore() -> void:
	for i in 6:
		if installed(i):
			place(i)


func installed(i: int) -> bool:
	return db.get_value("estate", "installed" + str(i), false)


func place(i: int) -> bool:
	if points.has(i):
		return true
	var where: Vector3 = BASE[i % 3]
	var rot := PI * .5 if i == 5 else 0.
	if i < 3 and not g.motor.owned(i + 3):
		return false
	if i == 0:
		where = Vector3(-47.74, 4.048, 21.18)
		rot = -PI * .5
	elif i < 3:
		var center: Vector3 = g.motor.property_spawns[i]
		var chosen := false
		for radius in [1.92, 1.52, 1.2]:
			if chosen:
				break
			for n in 12:
				var dir := Vector3.FORWARD.rotated(Vector3.UP, n * TAU / 12. + g.motor.homes_yaw[i])
				var spot: Vector3 = center + dir * radius
				var floor_hit: Dictionary = g.motor.ray(
					spot + Vector3.UP * .43, spot - Vector3.UP * .58
				)
				if floor_hit.is_empty() or absf(floor_hit.position.y - center.y) > .4:
					continue
				if not g.motor.ray(center + Vector3.UP, spot + Vector3.UP).is_empty():
					continue
				var space := BoxShape3D.new()
				space.size = Vector3(1.47, 1.83, .77)
				var angle: float = atan2(-dir.x, -dir.z)
				var t := Transform3D(
					Basis(Vector3.UP, angle), floor_hit.position + Vector3.UP * .99
				)
				if not g.motor.free_at(t, space):
					continue
				where = floor_hit.position + Vector3.UP * .01
				rot = angle
				chosen = true
				break
		if not chosen:
			return false
	var obj: Node3D = g.pit.part(ASSETS[i % 3], self, where)
	obj.rotation.y = rot
	g.props.furniture(obj, Vector3.UP * .92, Vector3(1.386, 1.84, .668))
	var label: Label3D = g.props.caption(ITEMS[i % 3].to_upper(), where + Vector3.UP * 2.15)
	label.visibility_range_end = 5.
	points[i] = where
	return true


func buy(i: int) -> void:
	var ui = g.phone
	if not g.club.available() or i < 0 or i > 5 or installed(i):
		return
	if i < 3 and not g.motor.owned(i + 3):
		ui.toast.text = "Сначала купи жильё"
		return
	var cost: int = COST[i % 3]
	if g.heist.total < cost:
		ui.toast.text = "Не хватает %d ₽" % (cost - g.heist.total)
		return
	if ui.pending != "place" + str(i):
		ui.pending = "place" + str(i)
		ui.toast.text = "Повтори нажатие для покупки за %d ₽" % cost
		return
	if not place(i):
		ui.toast.text = "Свободное место не найдено. Деньги остались у тебя"
		return
	g.heist.total -= cost
	db.set_value("estate", "installed" + str(i), true)
	g.jobs.save()
	g.sound.fx("cash", -10.)
	ui.open(ui.page)
	ui.toast.text = ITEMS[i % 3] + " теперь в интерьере"


func home_here() -> int:
	for i in 3:
		if (
			g.motor.owned(i + 3)
			and g.motor.property_spawns[i].distance_to(g.person.position) < 3.15
		):
			return i
	return -1


func nearest() -> int:
	var best := -1
	var dist := 2.38
	for i in points:
		var d: float = g.person.position.distance_to(points[i])
		if d < dist:
			best = i
			dist = d
	return best


func remaining(k: int) -> int:
	return maxi(
		0,
		ceili(float(db.get_value("estate", "used" + str(k), 0.)) - Time.get_unix_time_from_system())
	)


func activate(i: int) -> void:
	var k := i % 3
	if remaining(k) > 0:
		g.jobs.toast("Доступно через %d с" % remaining(k))
		return
	if k == 0:
		if clinic_ready and g.person.health >= 100.:
			g.jobs.toast("Аптечка уже с собой")
			return
		g.person.health = 100.
		clinic_ready = true
		db.set_value("estate", "aid", true)
		g.jobs.toast("Здоровье восстановлено    •    Аптечка взята")
	if k == 1:
		var car: int = g.motor.selected
		if car < 0 or g.tuning.hp[car] >= 99.99:
			g.jobs.toast("В гараже выбери повреждённый транспорт")
			return
		g.tuning.customize(4, car)
		g.jobs.toast(g.motor.CARS[car] + "    •    Кузов восстановлен")
	if k == 2:
		if priced:
			g.jobs.toast("Надбавка к продаже уже активна")
			return
		priced = true
		db.set_value("estate", "priced", true)
		g.jobs.toast("Следующая продажа скупщику    +12%")
	db.set_value("estate", "used" + str(k), Time.get_unix_time_from_system() + PAUSE[k])
	g.jobs.save()
	g.heist.play(1)


func quote(amount: int) -> int:
	return roundi(amount * 1.12) if priced and amount > 0 else amount


func sale(amount: int) -> int:
	var payout := quote(amount)
	if priced and amount > 0:
		priced = false
		db.set_value("estate", "priced", false)
	return payout


func tip() -> String:
	if (
		g.motor.driving
		or g.jobs.busy()
		or g.jobs.restricted()
		or g.club.water.riding >= 0
		or g.club.rooms.inside > 0
	):
		return ""
	var i := nearest()
	var home := home_here()
	if g.jobs.left > 0. and (home >= 0 or i >= 0):
		return g.jobs.note
	var suffix := "    /    Q   Сейф    R   Отдых    P   Выход" if home >= 0 else ""
	if i >= 0:
		var wait := remaining(i % 3)
		return "E    " + ITEMS[i % 3] + ("   •   %d с" % wait if wait else "") + suffix
	return "E    Обустроить жильё" + suffix if home >= 0 else ""


func key(k: Key) -> bool:
	if k == KEY_C and not g.motor.driving and home_here() >= 0:
		g.jobs.toast("Сначала выйди из дома по P")
		return true
	if k == KEY_P and not g.motor.driving:
		var inside := home_here()
		var at_door: bool = g.motor.nearby() >= 3
		if inside < 0 and not at_door:
			return false
		if not g.club.available():
			g.jobs.toast("Дом недоступен во время задания или погони")
			return true
		if inside >= 0:
			var door: Vector3 = g.motor.points[inside + 3]
			g.person.spawn(g.clear_spawn(door + Vector3.UP * .1, PI), PI)
			g.person.aim(g.cam)
			g.motor.note_time = 0.
			return true
		return false
	if k not in [KEY_E, KEY_Q, KEY_R] or tip() == "":
		return false
	var home := home_here()
	var i := nearest()
	if home < 0 and k != KEY_E:
		return false
	if not g.club.available():
		g.jobs.toast("Сначала заверши погоню или задание")
		return true
	if k == KEY_E:
		if i >= 0:
			activate(i)
		else:
			g.phone.open("home")
	elif k == KEY_R:
		bed = home
		db.set_value("estate", "bed", bed)
		g.person.health = 100.
		g.person.stamina = 100.
		g.jobs.toast("Здоровье восстановлено    •    Здесь ты очнёшься после гибели")
		g.jobs.save()
	elif k == KEY_Q:
		if g.heist.total > 0:
			g.jobs.savings += g.heist.total
			g.heist.total = 0
			g.jobs.toast("В сейфе   %d ₽" % g.jobs.savings)
		else:
			g.heist.total = g.jobs.savings
			g.jobs.savings = 0
			g.jobs.toast("На руках   %d ₽" % g.heist.total)
		g.jobs.save()
	return true


func respawn() -> void:
	g.home_base()
	if bed >= 0:
		g.person.spawn(g.motor.property_spawns[bed], g.motor.homes_yaw[bed])
		g.person.aim(g.cam)


func recover() -> void:
	if (
		clinic_ready
		and g.person.health > 0.
		and g.person.health <= 35.
		and not g.jobs.busy()
		and not g.heist.busy()
	):
		clinic_ready = false
		db.set_value("estate", "aid", false)
		g.person.health = minf(100., g.person.health + 42.)
		g.jobs.toast("Аптечка    +42 здоровья")
		g.jobs.save()
