extends Node3D
const TITLES := [
	"Белый парус",
	"Ретро на бульваре",
	"Ночь в музее",
	"Сердце вулкана",
	"Фестиваль света",
	"Кубок Косты"
]
const DESCS := [
	"Найди три огня яхты на променаде",
	"Найди раритет на набережной",
	"Открой легендарный маршрут музея",
	"Собери три искры у тоннеля",
	"Собери три ноты у кофейни",
	"Пройди 10 ворот за 48 секунд"
]
const SPOTS := [
	Vector3(32, .1, 98),
	Vector3(8.3, .1, 98.43),
	Vector3(30.7, .1, -32),
	Vector3(-103, .1, 38),
	Vector3(-42, .1, 27),
	Vector3(-46, .1, 30)
]
const GEAR := ["Сканер", "Бустер", "Защита", "Магнит", "Планер"]
const SKINS := ["Зимний сумрак", "Лазурь", "Вишня", "Янтарь", "Лайм", "Индиго", "Сахар", "Ночь"]
const COST := [0, 750, 1280, 1450, 1900]
const COLOR := [
	Color.WHITE,
	Color("79f6fc"),
	Color("ff7fa9"),
	Color("ffd685"),
	Color("b1ff77"),
	Color("8887ff"),
	Color(1.42, 1.36, 1.51),
	Color("484a67")
]
const AWARDS := [
	"Первый трофей", "Коллекционер", "Побег на 5 звёздах", "Чемпион Косты", "Легенда", "Весь город"
]
var g
var db: ConfigFile
var active := -1
var remaining := 58.
var joined := false
var done := false
var stage := 0
var timer := 0.
var bonus := false
var age := 0.
var board: Node3D
var car: Node3D
var flag: Node3D
var gate: Node3D
var targets: Array[Node3D] = []
var clothes: Array[Node3D] = []
var items: Array[Node3D] = []
var worn_in_car: Array[Node3D] = []
var shield: MeshInstance3D
var pulse: Node3D
var wait := 0.
var equipped := 0
var outfit := 0
var hat := 0
var bubble := 0.
var magnet := 0.
var glide := 0.
var last_event := -1
var road: PackedVector3Array
var passenger: Dictionary
var red_car: Node3D


func setup(world) -> void:
	g = world
	db = g.heist.profile
	var kit = g.props
	var body: Node3D = g.person.body
	for i in 3:
		var accessory: Node3D = kit.make(
			["Badge", "Visor", "Circlet"][i],
			body,
			[Vector3(0, 1.05, -.27), Vector3(0, 1.452, -.267), Vector3(0, 1.86, 0)][i]
		)
		if i == 1:
			var mount: Node3D = body.find_child("PhotoHead", true, false).get_child(0)
			accessory.reparent(mount, false)
			accessory.rotation.y = 0.
			accessory.scale = Vector3.ONE * .455
			accessory.position = Vector3(0, .014, .019)
		clothes.append(accessory)
		var item: Node3D = kit.make("Orb" if i != 1 else "Badge", body, Vector3(.442, .85, -.16))
		item.scale = Vector3.ONE * [.53, .61, .89][i]
		items.append(item)
		var target: Node3D = kit.make("Orb", self, Vector3.ZERO)
		target.scale = Vector3.ONE * 1.52
		target.hide()
		targets.append(target)
	for i in 4:
		var add := ["Headphones", "Cap", "Scarf", "Wings"]
		var where: Vector3 = [
			Vector3(0, 1.55, 0), Vector3(0, 1.726, 0), Vector3(0, 1.17, 0), Vector3(0, 1.02, .16)
		][i]
		var extra: Node3D = g.pit.part(add[i], body, where)
		if i <= 1:
			var mount: Node3D = body.find_child("PhotoHead", true, false).get_child(0)
			extra.reparent(mount, false)
			extra.scale = Vector3.ONE * (.412 if i == 0 else .474)
			extra.rotation.y = PI
			extra.position = Vector3(0, .01, -.109) if i == 0 else Vector3(0, .094, -.126)
		if i == 2:
			extra.position = Vector3(0, 1.094, -.08)
			extra.scale = Vector3.ONE * 1.14
		clothes.append(extra)
	for i in 2:
		var effect: Node3D = g.pit.part(
			"Burst" if i == 0 else "Wings",
			body,
			Vector3(.442, .85, -.16) if i == 0 else Vector3(0, 1.04, .17)
		)
		effect.scale = Vector3.ONE * (.31 if i == 0 else 1.17)
		items.append(effect)
	var head: Node3D = body.find_child("PhotoHead", true, false).get_child(0)
	clothes[2].reparent(head, false)
	clothes[2].position = Vector3(0, .155, -.15)
	clothes[2].scale = Vector3.ONE * .47
	var riding_head: Node3D = g.tuning.driver.find_child("PhotoHead", true, false).get_child(0)
	for accessory in clothes:
		var clone: Node3D = accessory.duplicate()
		if accessory.get_parent() == head:
			riding_head.add_child(clone)
		else:
			g.tuning.driver.add_child(clone)
		worn_in_car.append(clone)
	equipped = saved_index("item", items.size())
	if equipped > 0 and not db.has_section_key("arsenal", str(equipped)):
		equipped = 0
	outfit = saved_index("color", COLOR.size())
	hat = saved_index("hat", clothes.size() + 1)
	dress()
	shield = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 1.22
	ball.height = 2.44
	var fx := Shader.new()
	fx.code = """shader_type spatial;
render_mode unshaded, cull_disabled;
void fragment(){
float line=pow(1.-abs(dot(NORMAL,VIEW)),3.);
ALBEDO=vec3(.11,.9,1.);
ALPHA=.025+.62*line;
}"""
	var mat := ShaderMaterial.new()
	mat.shader = fx
	ball.material = mat
	shield.mesh = ball
	body.add_child(shield)
	shield.position.y = .9
	shield.hide()
	pulse = kit.make("Orb", self, Vector3.ZERO)
	pulse.hide()
	board = kit.make("Skyboat", self, Vector3(33, -1.13, 109))
	board.rotation.y = 1.33
	car = g.motor.garage[3].duplicate()
	add_child(car)
	car.position = Vector3(8.3, .09, 98.43)
	car.rotation.y = PI * .5
	flag = kit.make("Festival", self, Vector3(-42, .075, 27.))
	gate = kit.make("Ring", self, Vector3.ZERO)
	for n in [board, car, flag, gate]:
		n.hide()
	# Race follows an existing street circuit, with a choice of lanes.
	var circuit: PackedVector3Array = g.life.streets.circuits[0]
	for i in 10:
		road.append(circuit[(258 + i * 28) % circuit.size()])
	red_car = g.city.get_node("MotorCar0")
	passenger = g.life.actors.actor(13, red_car.position + Vector3.FORWARD * 2.35)
	if db.has_section("museum"):
		for i in range(12, 14):
			if db.has_section_key("museum", str(i)):
				display_cargo(i)


func display_cargo(i: int) -> void:
	var node: Node3D = g.props.make(
		"Orb", self, Vector3(-103 + (-7.3 if i == 12 else 7.3), 1.69, -6.32)
	)
	node.scale = Vector3.ONE * 1.6
	g.props.caption("ЭКСПРЕСС" if i == 12 else "ПОРТ", node.position + Vector3.UP * .61)


func saved_index(key: String, count: int) -> int:
	var value = db.get_value("arcade", key, 0)
	return value if value is int and value >= 0 and value < count else 0


func dress() -> void:
	for m in (
		g.person.body.get_meta("model").find_children("*", "MeshInstance3D", true, false)
		+ g.tuning.driver.get_meta("model").find_children("*", "MeshInstance3D", true, false)
	):
		var paint = m.get_active_material(0)
		if paint is ShaderMaterial:
			paint.set_shader_parameter("crew_color", COLOR[outfit])
	for i in clothes.size():
		clothes[i].visible = i + 1 == hat
		worn_in_car[i].visible = i + 1 == hat
	for i in items.size():
		items[i].visible = (
			i == equipped and (i != 4 or glide > 0.) and db.get_value("arcade", "used", false)
		)
	db.set_value("arcade", "item", equipped)
	db.set_value("arcade", "color", outfit)
	db.set_value("arcade", "hat", hat)


func award(i: int) -> void:
	if db.has_section_key("medals", str(i)):
		return
	db.set_value("medals", str(i), true)
	g.jobs.xp += 15
	g.jobs.save()


func vendor() -> Vector3:
	return g.life.crowd.staff[4].m.position


func available() -> bool:
	return (
		g.mode == g.Mode.WALK
		and not g.jobs.busy()
		and not g.jobs.restricted()
		and not g.life.chase.on
		and not g.life.demo
	)


func update_gate() -> void:
	gate.position = road[stage]
	var next: Vector3 = road[(stage + 1) % 10]
	gate.look_at(next)
	gate.show()
	g.dash.set_pin(gate.position, "Ворота %d / 10" % (stage + 1))


func reset() -> void:
	for m in [board, car, flag, gate] + targets:
		m.hide()
	g.dash.event_title = ""
	if g.dash.pin_name.begins_with("Ворота") or g.dash.pin_name in TITLES:
		g.dash.set_pin(Vector3.ZERO, "")
	active = -1
	joined = false
	done = false
	timer = 0.
	stage = 0
	remaining = randf_range(24., 39.)


func launch(id: int) -> void:
	reset()
	active = id
	last_event = id
	remaining = 174.
	board.visible = id == 0
	car.visible = id == 1
	flag.visible = id == 4
	if id == 3:
		g.island.eruption = 18.
	if id == 2 and g.island.hour < 20. and g.island.hour > 5.:
		g.island.set_clock(2)
	if id == 5:
		gate.position = road[0]
		gate.look_at(road[1])
		gate.show()
	if id in [0, 3, 4]:
		for i in 3:
			var obj := targets[i]
			var delta: Vector3 = (
				Vector3.RIGHT * (i - 1) * 6. if id != 3 else Vector3.FORWARD * (i - 1) * 6.
			)
			obj.position = SPOTS[id] + delta + Vector3.UP
			obj.show()


func target_pos() -> Vector3:
	if active < 0 or done:
		return Vector3.ZERO
	if active == 5:
		return road[stage]
	for obj in targets:
		if obj.visible:
			return obj.position
	return SPOTS[active]


func join() -> void:
	joined = true
	g.dash.set_pin(target_pos(), TITLES[active])
	g.jobs.toast(DESCS[active])


func finish() -> void:
	if done or active < 0:
		return
	var cash := 175 if active != 2 else 0
	if active == 5:
		cash = g.club.street.prize()
	g.jobs.xp += 28 if active == 5 else 18
	g.heist.total += cash
	db.set_value("fest", str(active), true)
	if db.get_section_keys("fest").size() == 6:
		award(5)
	if active == 5:
		award(3)
	if active == 2:
		bonus = true
	if active == 1:
		g.jobs.xp += 18
	g.jobs.save()
	g.sound.fx("cash", -9.)
	g.jobs.toast(
		(
			"Следующий маршрут в музее — легендарный"
			if active == 2
			else TITLES[active] + "    +%d ₽" % cash
		),
		4.
	)
	if active == 1:
		g.jobs.toast("Ретро на бульваре    +175 ₽    +36 XP")
	done = true
	remaining = 13.
	timer = 0.
	gate.hide()
	g.dash.set_pin(Vector3.ZERO, "")
	g.dash.event_title = ""


func collect(obj: Node3D) -> void:
	obj.hide()
	stage += 1
	g.heist.play(1)
	if stage >= 3:
		finish()
	elif joined:
		g.dash.set_pin(target_pos(), TITLES[active])


func can_travel() -> bool:
	return (
		not g.jobs.restricted()
		and not g.jobs.busy()
		and not g.motor.driving
		and g.club.rooms.inside == 0
		and g.club.water.riding < 0
	)


func use_item() -> void:
	if wait > 0. or g.jobs.busy() or g.heist.busy() or g.transit.busy() or g.motor.driving:
		return
	if (equipped == 2 and g.jobs.restricted()) or (equipped in [3, 4] and not can_travel()):
		g.jobs.toast("Сейчас недоступно • " + GEAR[equipped])
		return
	db.set_value("arcade", "used", true)
	items[equipped].show()
	var p: Vector3 = g.person.position + Vector3.UP
	if equipped == 0:
		var goal: Vector3 = p - g.cam.basis.z * 4.
		var best := 9.
		var found: Node3D
		for obj in targets:
			if not obj.visible:
				continue
			if obj.position.distance_to(p) < best and g.motor.ray(p, obj.position).is_empty():
				best = obj.position.distance_to(p)
				found = obj
		if found and available():
			goal = found.position
			collect(found)
		pulse.position = p
		pulse.show()
		var tw := create_tween()
		tw.tween_property(pulse, "position", goal, .19)
		tw.tween_callback(pulse.hide)
		wait = .46
	elif equipped == 1:
		g.person.stamina = 100.
		g.life.crowd.boost = maxf(g.life.crowd.boost, 6.)
		wait = 22.
	elif equipped == 2:
		bubble = 7.5
		wait = 32.
	elif equipped == 3:
		magnet = 8.
		wait = 29.
	else:
		glide = 9.
		wait = 31.
	g.heist.play(0)


func key(k: Key) -> bool:
	if g.jobs.busy() or g.heist.busy() or g.transit.busy():
		return false
	if k == KEY_J:
		if g.rivals.armed:
			g.jobs.toast("Сначала убери оружие по B")
			return true
		use_item()
		return true
	if k != KEY_E or g.motor.driving:
		return false
	if g.life.crowd.best == 4:
		g.sound.voice(4, vendor())
		g.phone.open("gear")
		return true
	if (
		active in [1, 2]
		and not done
		and available()
		and g.person.position.distance_to(target_pos()) < 3.51
	):
		finish()
		return true
	return false


func step(dt: float) -> void:
	age += dt
	wait = maxf(0., wait - dt)
	bubble = maxf(0., bubble - dt) if not g.jobs.restricted() and not g.jobs.busy() else 0.
	var allowed := can_travel()
	magnet = maxf(0., magnet - dt) if allowed else 0.
	glide = maxf(0., glide - dt) if allowed else 0.
	g.person.gliding = glide > 0.
	items[4].visible = g.person.gliding
	if g.person.gliding:
		items[4].rotation.z = .086 * sin(age * 7.)
	if hat == 7:
		clothes[6].visible = not g.person.gliding
	shield.visible = bubble > 0.
	g.person.protected_fall = shield.visible
	g.dash.equip = (
		("J    " + GEAR[equipped] + ("    %d с" % ceili(wait) if wait > 0. else ""))
		if db.get_value("arcade", "used", false)
		else ""
	)
	var cycle := fmod(age, 29.)
	var t := smoothstep(4., 6., cycle) * (1. - smoothstep(18., 20., cycle))
	passenger.m.position = red_car.to_global(Vector3(2.36 - 1.97 * t, .02 - .23 * t, .12))
	passenger.m.visible = t < .97
	if passenger.m.visible:
		passenger.m.rotation.y = red_car.rotation.y + (PI * .5 if cycle > 15. else -PI * .5)
		passenger.moving = t > .01
		passenger.pace = 1.16
		g.life.actors.animate(passenger, dt, age, g.cam)
		passenger.m.rotation.x = -.73 * sin(PI * t)
		for i in [1, 5]:
			passenger.j[i].rotation.x = -1.1 * t
	if (
		g.mode != g.Mode.WALK
		or g.jobs.busy()
		or g.club.water.riding >= 0
		or g.club.rooms.inside > 0
	):
		return
	if timer > 0. and not available():
		timer = 0.
		stage = 0
		update_gate()
	remaining -= dt
	if remaining <= 0.:
		if active < 0:
			var id := randi_range(0, 5)
			if id == last_event:
				id = (id + 1) % 6
			if id == 5 and g.motor.selected < 0:
				id = 1
			if id == 2 and (g.island.hour < 18. and g.island.hour >= 5. or g.jobs.remaining(3) > 0):
				id = 4
			launch(id)
		else:
			reset()
	if active < 0:
		return
	var p: Vector3 = g.person.position
	if board.visible:
		board.position.y = -1.13 + .14 * sin(age * 1.24)
		board.rotation.z = .049 * sin(age * 1.22)
	if done or not available():
		g.dash.event_title = ""
		return
	var d := target_pos().distance_to(p)
	g.dash.event_title = ""
	if active == 5 and g.motor.driving:
		if stage == 0 and remaining < 48. and d < 3.36:
			remaining = 49.
		if timer > 0.:
			timer -= dt
			g.dash.event_title = "Кубок Косты    /    %d из 10    /    %.1f с" % [stage, timer]
			if timer <= 0.:
				g.jobs.toast("Время вышло   ·   Повтори заезд")
				stage = 0
				update_gate()
				return
		if d < 3.36 and absf(p.y - road[stage].y) < 1.15:
			if stage == 0:
				timer = 48.
			joined = true
			stage += 1
			if stage == 10:
				finish()
			else:
				update_gate()
				g.heist.play(1)
			return
	if timer > 0. and not g.motor.driving:
		timer = 0.
		stage = 0
		update_gate()
	if timer > 0.:
		return
	if remaining > 166. or joined or d < 12.:
		g.dash.event_title = TITLES[active] + "    /    %d с    ·    Tab   Город" % ceili(remaining)
	if active in [1, 2] and d < 3.51:
		g.dash.event_title = "E     " + DESCS[active]
	elif active == 5 and d < 12. and not g.motor.driving:
		g.dash.event_title = "Кубок Косты    ·    Старт на машине"
	elif active in [0, 3, 4]:
		for obj in targets:
			if not obj.visible:
				continue
			obj.rotation.y = age * 2.7
			obj.position.y = 1.19 + .23 * sin(2.4 * age + obj.position.x)
			if (
				magnet > 0.
				and obj.position.distance_to(p) < 7.2
				and g.motor.ray(p + Vector3.UP, obj.position).is_empty()
			):
				obj.position = obj.position.move_toward(p + Vector3.UP, dt * 8.)
			if obj.position.distance_to(p) < 2.05:
				collect(obj)
		if not done and d < 14.:
			g.dash.event_title = "Метки    %d / 3    ·    Подойди или нажми J" % stage


func page(id: String, x: float, y: float) -> void:
	var ui = g.phone
	var lvl: int = g.jobs.level()
	if id == "gear":
		ui.label("Гаджеты    /    J на улице", x, y, 18, ui.MINT)
		for i in 5:
			var owned: bool = i == 0 or db.has_section_key("arsenal", str(i))
			var yy := y + 37 + 78 * i
			var details: String = [
				"Собирает метки событий рядом",
				"Восстанавливает силы и даёт 6 с бега",
				"Смягчает падения в городе на 7 с",
				"Притягивает метки событий 8 с",
				"Замедляет падение в городе на 9 с"
			][i]
			ui.label(details, x, yy, 16)
			var word: String = (
				("Выбрано" if i == equipped else "Выбрать") if owned else str(COST[i]) + " ₽"
			)
			ui.btn(
				GEAR[i] + "     /     " + word,
				x,
				yy + 24,
				419,
				46,
				"@item%d" % i,
				1 if i == equipped else 0
			)
		ui.btn("К Рэю", x, y + 432, 121, 56, "@vendor", 0)
		ui.btn("Открыть арсенал", x + 132, y + 432, 287, 56, "weapons", 2, 16)
	elif id == "looks":
		ui.label("Цвет одежды     /     уровень %d" % lvl, x, y, 17, ui.MINT)
		for i in 8:
			var rank: int = [1, 2, 3, 4, 1, 1, 2, 2][i]
			var tag: String = "" if lvl >= rank else "  •  %d" % rank
			ui.btn(
				SKINS[i] + tag,
				x + (i % 2) * 213,
				y + 33 + (i / 2) * 50,
				205,
				45,
				"@color%d" % i,
				1 if i == outfit else 0,
				16
			)
		ui.label("Аксессуары", x, y + 240, 17, ui.MINT)
		for i in 8:
			var rank: int = [1, 1, 2, 3, 1, 1, 2, 3][i]
			var name_: String = [
				"Снять", "Значок", "Визор", "Корона", "Наушники", "Кепка", "Шарф", "Крылья"
			][i]
			ui.btn(
				name_ + ("  •  %d" % rank if lvl < rank else ""),
				x + (i % 2) * 213,
				y + 273 + (i / 2) * 50,
				205,
				45,
				"@hat%d" % i,
				2 if i == hat else 0
			)
		ui.label("Число рядом с вещью — нужный уровень", x, y + 479, 15, ui.SUN)
	elif id == "events":
		ui.label("Сейчас в городе", x, y, 17, ui.MINT)
		if active < 0 or done:
			ui.label("Тихий час", x, y + 35, 27)
			ui.label("Следующее событие через %d с" % ceili(remaining), x, y + 88, 16)
		else:
			ui.label(TITLES[active] + "    /    %d с" % ceili(remaining), x, y + 35, 24)
			ui.label(DESCS[active], x, y + 78, 16)
			ui.btn("Проложить маршрут", x, y + 114, 419, 47, "@join", 1)
		ui.label("Достижения", x, y + 180, 19, ui.SUN)
		for i in 6:
			var ok := db.has_section_key("medals", str(i))
			ui.label(
				("★    " if ok else "◇    ") + AWARDS[i],
				x,
				y + 219 + 37 * i,
				17,
				ui.MINT if ok else ui.MILK
			)
		ui.btn("Кубок Косты     /     уровень 2", x, y + 450, 419, 54, "@race", 2)


func command(code: String) -> void:
	var ui = g.phone
	var lvl: int = g.jobs.level()
	var i := int(code.right(1))
	if code == "@vendor":
		ui.gps(vendor(), "Арсенал")
		return
	if code == "@join" and active >= 0 and not done:
		ui.close()
		join()
		return
	if code == "@race":
		if lvl < 2:
			ui.toast.text = "Нужен уровень 2"
		elif not available() or g.motor.selected < 0:
			ui.toast.text = "Выбери машину и закончи другие задания"
		elif active >= 0 and not done:
			ui.toast.text = "Дождись завершения текущего события"
		else:
			ui.close()
			launch(5)
			join()
		return
	if code.begins_with("@item"):
		if i > 0 and not db.has_section_key("arsenal", str(i)):
			if not available() or g.life.crowd.best != 4:
				ui.toast.text = "Покупка у Рэя. Нажми кнопку маршрута"
				return
			if g.heist.total < COST[i]:
				ui.toast.text = "Не хватает %d ₽" % (COST[i] - g.heist.total)
				return
			g.heist.total -= COST[i]
			db.set_value("arsenal", str(i), true)
			g.sound.fx("cash", -11.)
		equipped = i
		db.set_value("arcade", "used", true)
	else:
		var needed: int = (
			[1, 2, 3, 4, 1, 1, 2, 2][i]
			if code.begins_with("@color")
			else [1, 1, 2, 3, 1, 1, 2, 3][i]
		)
		if lvl < needed:
			ui.toast.text = "Нужен уровень %d" % needed
			return
		if code.begins_with("@color"):
			outfit = i
		else:
			hat = i
	dress()
	g.jobs.save()
	ui.open(ui.page)
