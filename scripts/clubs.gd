extends Node3D
var g
var db: ConfigFile
var rooms := preload("res://scripts/club_rooms.gd").new()
var water := preload("res://scripts/club_water.gd").new()
var street := preload("res://scripts/club_street.gd").new()
const DECOR := ["Лаунж с креслами", "Витрина трофеев", "Верхний этаж"]
const COST := [1500, 2700, 7500]
const TEAMS := ["Клуб гонщиков", "Коллекционеры", "Портовая команда"]
var slots: Array
var rep: Array


func setup(world) -> void:
	g = world
	db = g.heist.profile
	slots = restore_slots(db.get_value("clubs", "slots", []))
	db.set_value("clubs", "slots", slots)
	rep = db.get_value("clubs", "rep", [0, 0, 0])
	for part in [rooms, water, street]:
		add_child(part)
		part.setup(self)


func restore_slots(raw: Variant) -> Array:
	var result := [-1, -1, -1, -1, -1, -1]
	if raw is Array:
		for i in mini(result.size(), raw.size()):
			var id = raw[i]
			if id is int and id >= 0 and id < g.motor.CARS.size() and not result.has(id):
				result[i] = id
	for i in result.size():
		if result[i] < 0:
			var id := 0
			while result.has(id):
				id += 1
			result[i] = id
	return result


func parking_blocked(index: int) -> bool:
	if index < 0 or index >= g.props.parking.size():
		return false
	var body: StaticBody3D = g.props.parking[index]
	var space: CollisionShape3D = body.get_child(0)
	# The vertical capsule intersects if its centre segment is within one radius.
	var capsule: CapsuleShape3D = g.person.capsule
	var half: Vector3 = space.shape.size * .5
	half.y += capsule.height * .5 - capsule.radius
	var center := space.to_local(g.person.shell.global_position)
	return center.distance_squared_to(center.clamp(-half, half)) <= capsule.radius ** 2


func cancel() -> void:
	if g == null:
		return
	rooms.leave(false)
	water.disembark()
	if street.tier > 0:
		g.events.reset()
	street.reset()


func available() -> bool:
	return (
		g.events.available()
		and not g.rivals.active
		and rooms.inside == 0
		and water.riding < 0
		and street.tier == 0
	)


func has_room(i: int) -> bool:
	return db.get_value("clubs", "decor" + str(i), false)


func credit(team: int, count: int) -> void:
	var level := int(rep[team]) / 50
	rep[team] += count
	db.set_value("clubs", "rep", rep)
	if int(rep[team]) / 50 > level:
		g.heist.total += 240
		g.jobs.xp += 40


func step(dt: float) -> void:
	rooms.step(dt)
	water.idle(g.life.time)
	street.step(dt)


func tip() -> String:
	if water.riding >= 0:
		return "C    Вернуться на пирс"
	if g.motor.driving or g.jobs.busy() or g.jobs.restricted():
		return ""
	if water.near():
		return "E    Марина   •   Катер и гидроцикл"
	return rooms.tip()


func key(k: Key) -> bool:
	if water.riding >= 0:
		if k == KEY_C or k == KEY_ESCAPE:
			water.disembark()
		return k not in [KEY_T, KEY_H, KEY_F11]
	if g.motor.driving or g.jobs.busy() or g.jobs.restricted():
		return false
	if k == KEY_E and water.near():
		g.phone.open("boats")
		return true
	return rooms.key(k)


func market_id() -> int:
	return g.phone.catalog.available_lots()[0]


func page(id: String, x: float, y: float) -> void:
	var ui = g.phone
	var m = g.motor
	match id:
		"races":
			ui.label("Уличный кубок", x, y, 25)
			ui.label("10 ворот  •  Два соперника в заезде на ставку", x, y + 42, 16)
			ui.label("Приди первым и забери двойную ставку.", x, y + 70, 16)
			for i in 4:
				ui.btn(
					[
						"Без ставки    •    На время",
						"Спринт    /    300 ₽",
						"Профи    /    800 ₽",
						"Элита    /    1 500 ₽"
					][i],
					x,
					y + 119 + i * 70,
					419,
					58,
					"!race%d" % i,
					i
				)
			ui.label("На старт даётся 174 с. Опоздание,", x, y + 410, 16)
			ui.label("выход из машины или погоня сжигают ставку.", x, y + 437, 16)
		"casino":
			ui.art(ui.ART.cover(3), x, y, 419, 231)
			ui.label("Рубин Velvet     /     5 900 ₽", x, y + 242, 24)
			ui.label("Центр    •    На одной улице с VINYL и CAFE", x, y + 287, 17)
			ui.label("Ищи алмаз между ARCADE и KIOSK.", x, y + 319, 18)
			var remaining: int = g.jobs.remaining(14)
			ui.label(
				"Открыто    •    Вход по E" if remaining == 0 else "Перерыв ещё %d с" % remaining,
				x,
				y + 365,
				18,
				Color("72ffcf")
			)
			ui.btn("Показать вход в казино", x, y + 413, 419, 63, "!velvet", 1)
		"boats":
			ui.label("Южная марина", x, y + 2, 25)
			ui.label("Семь буёв по кругу    /    +12 репутации", x, y + 44, 17)
			for i in 2:
				var pos := y + 90 + i * 134
				ui.art(ui.ART.extra(3 if i == 0 else 7), x, pos, 107, 107)
				ui.label(water.LABELS[i], x + 119, pos + 6, 21)
				var action: String = (
					"Отчалить"
					if db.get_value("clubs", "boat" + str(i), false)
					else "Купить   /   %d ₽" % water.PRICE[i]
				)
				ui.btn(action, x + 117, pos + 48, 302, 56, "!boat%d" % i, 2 - i)
			ui.btn("GPS    •    Пирс", x, y + 369, 419, 56, "!pier", 0)
			ui.label("WASD    Ход и поворот     C    На берег", x, y + 440, 16)
		"parking":
			ui.art(ui.ART.extra(14), x + 118, y + 8, 177, 177)
			var selected: int = m.selected
			ui.label(
				(
					"Поставить " + m.CARS[selected] + " на место"
					if selected >= 0
					else "Сначала выбери авто в гараже"
				),
				x,
				y + 228,
				18
			)
			for j in 6 if has_room(2) else 4:
				var name_: String = m.CARS[slots[j]] if m.owned_car(slots[j]) else "Свободно"
				ui.btn(
					("Зал " if j >= 4 else "") + str(j + 1) + "  •  " + name_,
					x + (j % 2) * 213,
					y + 269 + (j / 2) * 61,
					205,
					54,
					"!slot%d" % j,
					2 if slots[j] == selected else 0,
					15
				)
		"crew":
			for i in 3:
				var pos := y + 121 * i
				ui.art(ui.ART.extra([0, 11, 3][i]), x, pos, 94, 94)
				ui.label(TEAMS[i], x + 110, pos + 4, 21)
				ui.label(
					"Ранг %d    /    %d из 50" % [1 + int(rep[i]) / 50, int(rep[i]) % 50],
					x + 110,
					pos + 40,
					17,
					Color("71f9ef")
				)
				ui.label(
					["Заезды и тюнинг", "Доставка ценностей", "Буи и грузы"][i],
					x + 110,
					pos + 69,
					16
				)
			ui.label("Каждый новый ранг    +240 ₽ и 40 XP", x, y + 372, 18)
			ui.btn("Перейти к гонкам", x, y + 409, 419, 54, "races", 2)


func pay(code: String, price: int) -> bool:
	var ui = g.phone
	if g.heist.total < price:
		ui.toast.text = "Не хватает %d ₽" % (price - g.heist.total)
		return false
	if price and ui.pending != code:
		ui.pending = code
		ui.toast.text = "Нажми ещё раз для оплаты  %d ₽" % price
		return false
	ui.pending = ""
	g.heist.total -= price
	if price:
		g.sound.fx("cash", -9.)
	return true


func command(s: String) -> void:
	var ui = g.phone
	var m = g.motor
	var i := int(s.substr(3)) if s.begins_with("buy") else int(s.right(1))
	if s in ["velvet", "pier", "mark"]:
		if rooms.inside or water.riding >= 0:
			ui.toast.text = "Сначала вернись в город"
			return
		if s == "velvet":
			ui.gps(rooms.DOOR, "Казино Velvet")
		if s == "pier":
			ui.gps(water.PIER, "Марина")
		if s == "mark":
			ui.gps(rooms.MARK + Vector3.BACK * 1.52, "Чёрный рынок")
		return
	if not available():
		ui.toast.text = "Вернись в город и заверши текущее дело"
		return
	if s.begins_with("race"):
		if g.events.joined and not g.events.done and g.events.active >= 0:
			ui.toast.text = "Сначала заверши текущее событие"
			return
		if m.selected < 0:
			ui.toast.text = "Выбери машину в гараже"
			return
		if not pay(s, street.BETS[i]):
			return
		ui.close()
		street.match_start(i)
		g.jobs.save()
		return
	if s.begins_with("slot"):
		if m.selected < 0 or not m.owned_car(m.selected):
			return
		var prev := slots.find(m.selected)
		if prev != i and (parking_blocked(i) or (m.owned_car(slots[i]) and parking_blocked(prev))):
			ui.toast.text = "Освободи парковочное место"
			return
		if prev >= 0:
			slots[prev] = slots[i]
		slots[i] = m.selected
		db.set_value("clubs", "slots", slots)
	elif s.begins_with("kit"):
		if has_room(i) or not pay(s, COST[i]):
			return
		db.set_value("clubs", "decor" + str(i), true)
	elif s.begins_with("boat"):
		if not water.near() or m.driving:
			ui.toast.text = "Подойди к пирсу пешком"
			return
		if db.get_value("clubs", s, false):
			ui.close()
			g.dash.set_pin(Vector3.ZERO, "")
			water.board(i)
			return
		if not pay(s, water.PRICE[i]):
			return
		db.set_value("clubs", s, true)
	elif s.begins_with("buy"):
		if not g.phone.catalog.available_lots().has(i) or m.owned_car(i):
			return
		if g.person.position.distance_to(rooms.MARK) > 2.7 or m.driving:
			ui.toast.text = "Зайди на рынок в Кальдере"
			return
		if not pay(s, g.pit.cost(i)):
			return
		db.set_value("garage", "owned_" + str(i + 2), true)
		m.selected = i
		g.rivals.provoke = 1.
	else:
		return
	var result: Error = g.jobs.save()
	rooms.refresh()
	ui.open(ui.page)
	ui.toast.text = (
		"Сохранено    •    Осталось %d ₽" % g.heist.total
		if result == OK else "Изменения не сохранены"
	)
