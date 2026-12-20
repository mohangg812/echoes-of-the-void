extends Node3D
const HUB := Vector3(9, .09, 87.34)
const STAND := Vector3(9, .242, 90.69)
const MODELS := ["Rayo", "Mesa", "Vento", "Cobre", "Marea", "Kumo", "Dorado", "Vesper"]
const PRICES := [9400, 11800, 21400, 12750, 4400, 7900, 13900, 32300]
var g
var kit: Node3D
var bay: Node3D
var preview: Node3D
var shown := -1
var prior: Transform3D
var lens := 65.
var signpost: Label3D
var angle := 0.
var saved := []
var paused := false


func install(world) -> void:
	g = world
	var street: Node3D = preload("res://assets/avenue.glb").instantiate()
	g.city.add_child(street)
	for district in ["Costa", "Gardens", "Quays"]:
		var group: Node3D = g.city.get_node(district)
		var trim: Node3D = street.get_node("Trim" + district)
		for part in ["Hull", "Leaves", "Stone"]:
			var old := group.get_node_or_null(part + "_" + district)
			if old:
				old.free()
		for mesh in trim.get_children():
			mesh.reparent(group, false)
	kit = preload("res://assets/motori21.glb").instantiate()
	var builds: Node3D = preload("res://assets/festival22.glb").instantiate()
	for part_ in builds.get_children():
		kit.add_child(part_.duplicate())
	builds.free()
	var noir := preload("res://assets/noir23.glb").instantiate()
	for part_ in noir.get_children():
		kit.add_child(part_.duplicate())
	noir.free()
	add_child(kit)
	kit.hide()


func part(model: String, holder: Node, at: Vector3) -> Node3D:
	var n: Node3D = kit.get_node(model).duplicate()
	holder.add_child(n)
	n.position = at
	return n


func setup() -> void:
	for m in kit.find_children("*", "MeshInstance3D", true, false):
		var kind := String(m.name).get_slice("_", 0)
		if g.light.materials.has(kind):
			m.material_override = g.light.materials[kind]
	bay = part("Workshop", self, STAND)
	bay.hide()
	signpost = g.props.caption("E    МАСТЕРСКАЯ", HUB + Vector3.UP * 2.35)
	bay.rotation.y = PI
	for i in MODELS.size():
		var body := Node3D.new()
		body.name = MODELS[i] + "Car"
		g.motor.car.add_child(body)
		body.hide()
		part(MODELS[i], body, Vector3.ZERO)
		for k in 4:
			var radius: float = [.363, .44, .353, .401, .354, .353, .378, .367][i]
			if i == 4 and k % 2:
				body.add_child(Node3D.new())
			else:
				var axis: float = 1. if i == 4 else 1.35
				part(
					MODELS[i] + "Wheel",
					body,
					Vector3(
						0. if i == 4 else .888 if k % 2 == 0 else -.888,
						radius,
						-axis if k < 2 else axis
					)
				)
		g.motor.garage.append(body)
	for i in g.motor.CARS.size():
		var cfg: Array = g.heist.profile.get_value("pit", str(i), [0, 0, 0])
		saved.append(cfg)


func near() -> bool:
	return g.person.position.distance_to(HUB) < 3.15


func allowed() -> bool:
	return (
		not g.rivals.active
		and not g.jobs.busy()
		and not g.jobs.restricted()
		and not g.life.chase.on
		and not g.life.demo
	)


func key(k: Key) -> bool:
	if k != KEY_E or g.motor.driving or not near() or not allowed():
		return false
	show_car(maxi(0, g.motor.selected))
	return true


func show_car(i: int) -> void:
	var ui = g.phone
	if not near() and not paused:
		ui.gps(HUB, "Мастерская")
		return
	if not allowed() or g.motor.driving:
		ui.toast.text = "Закончи задание и зайди в MOTORI пешком"
		return
	if not paused:
		prior = g.cam.transform
		lens = g.cam.fov
		g.person.hide()
		paused = true
		angle = -.23
	if is_instance_valid(preview):
		preview.free()
	signpost.hide()
	bay.show()
	g.city.get_node("MotorCar1").hide()
	for j in 4:
		g.city.get_node("MotorTire1W%d" % j).hide()
	shown = posmod(i, g.motor.CARS.size())
	preview = g.motor.garage[shown].duplicate()
	add_child(preview)
	preview.transform = Transform3D(Basis.IDENTITY, STAND + Vector3.UP * .049)
	preview.show()
	preview.get_child(0).transform = Transform3D.IDENTITY
	for j in 4:
		preview.get_child(j + 1).rotation = Vector3.ZERO
	ui.open("pit")
	orbit(0.)


func orbit(dt: float) -> void:
	if not paused:
		return
	angle += dt * .24
	preview.rotation.y = angle
	g.cam.position = STAND + Vector3(-2.39, 2.08, -5.56)
	g.cam.look_at(STAND + Vector3(-1.36, 1.05, .51))
	g.cam.fov = 49.


func restore() -> void:
	if not paused:
		return
	if is_instance_valid(preview):
		preview.free()
	bay.hide()
	signpost.show()
	g.city.get_node("MotorCar1").show()
	for j in 4:
		g.city.get_node("MotorTire1W%d" % j).show()
	g.cam.transform = prior
	g.cam.fov = lens
	g.person.show()
	paused = false
	shown = -1


func cost(i: int) -> int:
	return g.motor.PRICE[i] if i < 3 else 0 if i == 3 else PRICES[i - 4]


func transaction(action: String) -> void:
	var ui = g.phone
	var m = g.motor
	var i := shown
	if not paused or not allowed() or i < 0:
		return
	if action == "<" or action == ">":
		show_car(i + (1 if action == ">" else -1))
		return
	var price := 0
	var op := -1
	if action == "pick":
		if not m.owned_car(i):
			if i == 3:
				ui.toast.text = "Brisa откроется на третьем уровне"
				return
			if i in [6, 7, 11]:
				ui.toast.text = "Только на чёрном рынке"
				return
			price = cost(i)
	elif m.owned_car(i):
		op = int(action)
		if op == 4:
			price = ceili((100. - g.tuning.hp[i]) * 6.)
		if op >= 6:
			var rank: int = saved[i][op - 6]
			if rank >= 3:
				ui.toast.text = "Уже максимальный уровень"
				return
			price = 450 * (rank + 1)
	else:
		return
	if price > g.heist.total:
		ui.toast.text = "Не хватает %d ₽" % (price - g.heist.total)
		return
	if price > 0 and ui.pending != str(i) + action:
		ui.pending = str(i) + action
		ui.toast.text = "Повтори нажатие для покупки за %d ₽" % price
		return
	ui.pending = ""
	if price > 0:
		g.heist.total -= price
		g.sound.fx("cash", -9.)
	if action == "pick":
		if i != 3:
			g.heist.profile.set_value("garage", "owned_" + str(i if i < 3 else i + 2), true)
		m.selected = i
	elif op >= 6:
		saved[i][op - 6] += 1
		g.heist.profile.set_value("pit", str(i), saved[i])
	else:
		g.tuning.customize(op, i)
	if op >= 6:
		g.club.credit(0, 4)
	g.club.rooms.refresh()
	var result: Error = g.jobs.save()
	show_car(i)
	ui.toast.text = "Сохранено    •    " + m.CARS[i] if result == OK else "Изменения не сохранены"


func factor(i: int, part_id: int) -> float:
	return 1. + float(saved[i][part_id]) * [.08, .055, .12][part_id]


func page(x: float, y: float) -> void:
	var u = g.phone
	var i := shown
	var m = g.motor
	u.btn("‹", x, y, 58, 50, "pit:<", 0, 28)
	u.label(m.CARS[i], x + 60, y + 5, 28, u.MILK, 300).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	u.btn("›", x + 361, y, 58, 50, "pit:>", 0, 28)
	u.label(
		"%d км/ч   •   %s" % [roundi(m.LIMIT[i] * 3.6), g.tuning.ADVANTAGE[i]], x, y + 62, 16, u.SUN
	)
	if not m.owned_car(i):
		if i in [6, 7, 11]:
			u.btn("Чёрный рынок    •    %d ₽" % cost(i), x, y + 125, 419, 60, "market", 2)
			return
		u.btn(
			"Купить    %d ₽" % cost(i) if i != 3 else "Откроется на уровне 3",
			x,
			y + 125,
			419,
			60,
			"pit:pick",
			1
		)
		u.label("После покупки доступен тюнинг", x, y + 210, 17, u.MILK)
		return
	u.btn("Выбрано" if m.selected == i else "Выбрать машину", x, y + 94, 419, 45, "pit:pick", 1)
	for k in 6:
		var text: String = ["Кузов", "Спойлер", "Подсветка", "Диски", "Ремонт", "Салон"][k]
		if i == 8 and k in [1, 5]:
			continue
		var cfg: Array = g.tuning.opts[i]
		if k == 4:
			text += "  %d ₽" % ceili((100. - g.tuning.hp[i]) * 6.)
		if k == 0:
			text += "   %d/6" % (int(cfg[0]) + 2)
		u.btn(
			text,
			x + 213 * (k % 2),
			y + 154 + 50 * (k / 2),
			205,
			43,
			"pit:" + str(k),
			2 if k in [1, 2, 3, 5] and cfg[4 if k == 5 else k] else 0,
			16
		)
	for k in 3:
		var rank: int = saved[i][k]
		var tag: String = ["Разгон", "Управление", "Тормоза"][k]
		var money := "MAX" if rank == 3 else "%d ₽" % (450 * (rank + 1))
		u.btn(
			(
				tag
				+ "     "
				+ str(rank)
				+ "/3     +"
				+ str(roundi((factor(i, k) - 1.) * 100.))
				+ "%    •    "
				+ money
			),
			x,
			y + 319 + 58 * k,
			419,
			50,
			"pit:" + str(k + 6),
			0,
			16
		)
