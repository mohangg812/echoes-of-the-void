extends Node

const MAP_HINT := "Карта недоступна во время испытания"
var g
var bag: Dictionary = {}
var dead := 0.
var jail := 0.
var reason := ""
var lost_cash := 0
var lost_item := ""
var death_duration := 3.6


func result(why: String, cash: int) -> void:
	g.rivals.clear()
	reason = why
	lost_cash = cash
	lost_item = bag.get("title", "")
	if lost_item == "" and g.heist.busy():
		lost_item = g.heist.run.title
	if lost_item == "" and g.transit.busy():
		lost_item = g.transit.LABELS[g.transit.active]
	if g.motor.driving:
		g.motor.leave()
	if g.club.water.riding >= 0:
		g.club.water.disembark()
	g.club.rooms.leave(false)
	g.club.street.reset()
	if g.events.active == 5:
		g.events.reset()
	g.dash.set_pin(Vector3.ZERO, "")


var fall
var xp := 0
var savings := 0
var note := ""
var left := 0.
var time := 0.
var last_place: Vector3
var course := preload("res://scripts/skycourse.gd").new()
var blocked: Dictionary = {}
var atlas := false
var safe_mode := false
var streak := 0
var rarity := 0
var briefing := ""
var record: Dictionary = {}
var exit_at: Vector3
var exit_yaw := 0.


func setup(game) -> void:
	g = game
	add_child(course)
	var db: ConfigFile = g.heist.profile
	xp = db.get_value("career", "xp", 0)
	savings = db.get_value("career", "safe", 0)
	streak = maxi(0, db.get_value("career", "streak", 0))
	g.life.chase.arrests = maxi(0, db.get_value("career", "arrests", 0))
	g.life.chase.resolved = maxi(0, db.get_value("career", "escapes", 0))
	for i in range(1, 15):
		var v: float = db.get_value("career", "lock" + str(i), 0.)
		if v > Time.get_unix_time_from_system():
			blocked[i] = v


func level() -> int:
	return 1 + floori(sqrt(float(xp) / 160.))


func save() -> Error:
	return g.heist.repository.commit()


func write_profile(db: ConfigFile) -> void:
	db.set_value("career", "safe", savings)
	db.set_value("career", "xp", xp)
	db.set_value("career", "streak", streak)
	db.set_value("career", "arrests", g.life.chase.arrests)
	db.set_value("career", "escapes", g.life.chase.resolved)


func toast(s: String, t := 3.4) -> void:
	note = s
	left = t


func start(job: Dictionary) -> void:
	if job.id == g.Locations.CASINO_ID:
		exit_at = g.club.rooms.DOOR + Vector3.BACK * 1.52
		exit_yaw = PI
	else:
		var site: Dictionary = g.Locations.site(int(job.id))
		exit_at = site.position
		exit_yaw = deg_to_rad(site.yaw) + PI
	var roll := randf()
	rarity = 2 if roll < .075 or job.id == 3 and g.events.bonus else 1 if roll < .32 else 0
	if job.id == 3:
		g.events.bonus = false
	course.start(g, job)
	g.person.aim(g.cam)


func remaining(id: int) -> int:
	return maxi(0, ceili(float(blocked.get(id, 0.)) - Time.get_unix_time_from_system()))


func available(id: int) -> bool:
	if not bag.is_empty():
		toast("Сначала доставь добычу на базу")
		return false
	if remaining(id) > 0:
		toast("Закрыто ещё на %d с" % remaining(id))
		return false
	return true


func finish_roof(job: Dictionary, t: float) -> void:
	course.clear()
	g.person.spawn(g.clear_spawn(exit_at, exit_yaw), exit_yaw)
	carry(int(job.id), job.title, int(job.reward), t)


func carry(id: int, title: String, reward: int, t: float) -> void:
	if id in [12, 13]:
		var roll := randf()
		rarity = 2 if roll < .075 else 1 if roll < .32 else 0
	if rarity == 2:
		title = "Призма · " + title
	elif rarity == 1:
		title = "Золотая серия · " + title
	bag = {id = id, title = title, price = roundi(reward * [1., 1.2, 1.55][rarity]), elapsed = t}
	if rarity == 2:
		g.wanted.alert(0)
	toast("Добыча у тебя    ·    Доставь её скупщику в Кальдеру", 4.)


func sale_price() -> int:
	return g.estate.quote(int(bag.price))


func hand_in(keep := false) -> void:
	if bag.is_empty():
		return
	var i: int = bag.id
	var db: ConfigFile = g.heist.profile
	var key := str(i) if i <= 11 else "freight" if i == 12 else "ship" if i == 13 else "velvet"
	var section := "best" if i <= 11 else "waterfront"
	db.set_value(section, key, minf(float(db.get_value(section, key, 1.e6)), bag.elapsed))
	var prize: int = 0 if keep else g.estate.sale(int(bag.price))
	g.events.award(0)
	if rarity == 2:
		g.events.award(4)
	if keep:
		g.events.award(1)
		if i in [12, 13] and not db.has_section_key("museum", str(i)):
			g.events.display_cargo(i)
		db.set_value("museum", str(i), true)
		if i <= 11:
			g.heist.sites[i - 1].trophy.show()
	if i == 14 and keep:
		g.club.rooms.award.show()
	g.club.credit(2 if i in [12, 13] else 1, 13 + rarity * 4)
	xp += 65 + 18 * rarity + 8 * mini(streak, 4)
	streak += 1
	g.heist.total += prize
	blocked[i] = Time.get_unix_time_from_system() + 300. + i * 19.
	db.set_value("career", "lock" + str(i), blocked[i])
	bag = {}
	g.life.chase.reset()
	g.wanted.reset()
	save()
	g.heist.play(3)
	g.sound.voice(9, g.props.counter)
	g.sound.fx("cash", -9.)
	g.life.actors.talk(g.props.broker, "Отличная работа!")
	toast(
		(
			("В коллекции" if keep else "+%d ₽" % prize)
			+ "    ·    Репутация %d   /   уровень %d" % [xp, level()]
		),
		5.
	)


func fail(why: String) -> void:
	if dead > 0. or jail > 0.:
		return
	result(why, 0)
	dead = death_duration
	if streak > 0:
		streak = 0
		save()
	bag = {}
	g.person.health = 0.
	g.person.fallen = true
	g.life.chase.reset()
	g.wanted.reset()
	if g.transit.busy():
		g.transit.clear_gate()
		g.transit.prizes[g.transit.active].show()
		g.transit.active = -1
		g.transit.bag = false
		g.transit.paused = false
	g.heist.play(2)
	fall = preload("res://scripts/fall.gd").new()
	add_child(fall)
	fall.begin(g.person.body, g.person.velocity)
	toast("Попытка окончена    ·    " + why, 2.35)


func arrested() -> void:
	var loss: int = g.heist.total
	result("Задержан патрулём", loss)
	bag = {}
	streak = 0
	g.heist.total = 0
	save()
	jail = 6.
	g.props.cell.show()
	g.person.spawn(g.props.cell.position + Vector3(0, .01, 0), PI)
	g.cam.position = g.props.cell.position + Vector3(1.1, 1.77, 3.8)
	g.cam.look_at(g.person.position + Vector3.UP * 1.14)
	g.cam.fov = 52.
	g.person.body.show()
	toast("Задержание    ·    Списано %d ₽" % loss, 6.)


func busy() -> bool:
	return dead > 0. or jail > 0.


func restricted() -> bool:
	return not bag.is_empty() or g.heist.busy() or g.transit.busy()


func tip() -> String:
	if busy():
		return note + ("    ·    %d с" % ceili(jail) if jail > 0 else "")
	if g.heist.busy() or g.transit.busy():
		return note if left > 0. and note == MAP_HINT else ""
	if g.motor.driving:
		return ""
	var p: Vector3 = g.person.position
	if p.distance_to(g.props.counter) < 2.53:
		if not bag.is_empty():
			return "E   Сдать за %d ₽    ·    K   Оставить в коллекции" % sale_price()
		if left <= 0.:
			return "Скупщик   ·   Принеси предмет из ограбления"
	if p.distance_to(g.props.vault) < 2.36:
		return "Сейф    %d ₽    ·    E   Внести наличные    Q   Снять" % savings
	if left > 0.:
		return note
	if p.distance_to(Vector3(-103, 1, 4)) < 3.86:
		return "E   Открыть карту контрактов"
	return ""


func key(k: Key) -> bool:
	if busy():
		return true
	if g.motor.driving:
		return false
	if g.life.chase.on and k in [KEY_P, KEY_HOME]:
		toast("Дождись завершения погони")
		return true
	if (
		(
			restricted()
			and (
				k
				in [
					KEY_R,
					KEY_HOME,
					KEY_F,
					KEY_F2,
					KEY_F3,
					KEY_F4,
					KEY_F5,
					KEY_F6,
					KEY_LEFT,
					KEY_RIGHT,
					KEY_ENTER,
					KEY_B,
					KEY_M,
					KEY_ESCAPE,
					KEY_TAB
				]
			)
		)
		or restricted() and k >= KEY_0 and k <= KEY_9
	):
		if k == KEY_TAB or k == KEY_ESCAPE:
			if g.heist.busy() or g.transit.busy():
				g.phone.open("pause")
			else:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif k == KEY_M:
			toast(MAP_HINT if g.heist.busy() or g.transit.busy() else "Доставь добычу в вулкан   ·   Следуй за меткой")
		return true
	if g.heist.busy() or g.transit.busy():
		return false
	var p: Vector3 = g.person.position
	if k in [KEY_E, KEY_K] and p.distance_to(g.props.counter) < 2.53 and not bag.is_empty():
		hand_in(k == KEY_K)
		return true
	if k in [KEY_E, KEY_Q] and p.distance_to(g.props.vault) < 2.36:
		if k == KEY_E:
			savings += g.heist.total
			g.heist.total = 0
		else:
			g.heist.total += savings
			savings = 0
		save()
		g.heist.play(1)
		return true
	if k == KEY_E and p.distance_to(Vector3(-103, 1, 4)) < 3.86 and bag.is_empty():
		g.phone.open("map")
		return true
	return false


func step(dt: float) -> bool:
	left = maxf(0., left - dt)
	time += dt
	if busy():
		if dead > 0.:
			dead = maxf(0., dead - dt)
			if dead <= 0.:
				fall.release()
				g.heist.abort()
				g.estate.respawn()
		elif jail > 0.:
			jail = maxf(0., jail - dt)
			if jail <= 0.:
				g.props.cell.hide()
				g.home_base()
		return true
	if g.mode == g.Mode.WALK and g.person.health <= 0.:
		fail("Падение")
	course.update_objects(dt)
	g.props.step(dt)
	return false
