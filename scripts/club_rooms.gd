extends Node3D
const DOOR := Vector3(-33.44, .105, 26.83)
const MARK := Vector3(-103, .1, -2.)
const EXT := Vector3(-97.8, .1, -3.25)
const VEL := Vector3(0, 155, 0)
const SKY := Vector3(-103, 155, 0)
var g
var club
var inside := 0
var halls: Array[Node3D] = []
var podiums: Array[Node3D] = []
var ruby: Node3D
var award: Node3D
var anchor := Node3D.new()
var host: Dictionary
var door_label: Label3D
var dealer: Dictionary
var customers: Array[Dictionary] = []
var built := [false, false, false]
var last_layout := 0


func block(at: Vector3, size: Vector3) -> void:
	g.props.furniture(self, at, size)


func lamp(parent: Node3D, at: Vector3, tint: Color) -> void:
	var glow := OmniLight3D.new()
	parent.add_child(glow)
	glow.position = at
	glow.light_color = tint
	glow.light_energy = 2.15
	glow.omni_range = 7.6


func setup(c) -> void:
	club = c
	g = c.g
	add_child(anchor)
	anchor.position = DOOR
	g.pit.part("VelvetSign", self, DOOR + Vector3(0, 0, -.55))
	door_label = g.props.caption("КАЗИНО   •   VELVET", DOOR + Vector3.UP * 5.04)
	door_label.visibility_range_end = 52.
	door_label.modulate = Color("ff98c2")
	door_label.pixel_size = .0057
	for i in 2:
		var origin: Vector3 = VEL if i == 0 else SKY
		var hall: Node3D = g.pit.part("Velvet" if i == 0 else "Suite", self, origin)
		halls.append(hall)
		hall.hide()
		var d := 8.42 if i == 0 else 6.
		var w := 7.42 if i == 0 else 7.
		block(origin + Vector3.DOWN * .1, Vector3(w * 2, .2, d * 2))
		for s in [-1, 1]:
			block(origin + Vector3(w * s, 2.4, 0), Vector3(.34, 5.2, d * 2))
			block(origin + Vector3(0, 2.4, d * s), Vector3(w * 2, 5.2, .34))
			lamp(hall, Vector3(3.2 * s, 3., 0), Color("ff7887") if s < 0 else Color("4cddff"))
			lamp(hall, Vector3(0, 3.8, 4 * s), Color("ffe2b7"))
			if i == 0:
				for k in 4:
					block(origin + Vector3(s * 5.25, .57, 5.4 - 3.68 * k), Vector3(3.92, 1.14, 3.5))
					block(origin + Vector3(s * 2.67, 2.4, 5.3 - 3.76 * k), Vector3(.5, 4.8, .5))
				var a: Dictionary = g.life.actors.actor(6 + s, origin + Vector3(3.25 * s, 0., .03))
				a.m.rotation.y = -PI * .5 * s
				a.m.hide()
				customers.append(a)
			else:
				g.pit.part("Vitrine", hall, Vector3(4.4 * s, 0., -5.06))
				block(origin + Vector3(4.4 * s, 1.25, -5.), Vector3(3.72, 2.5, 1.18))
				var slot := Node3D.new()
				hall.add_child(slot)
				slot.position = Vector3(s * 3.97, .1, -.1)
				podiums.append(slot)
				block(origin + slot.position + Vector3.UP * .47, Vector3(2.07, 1.14, 4.55))
	g.pit.part("LoungePlus", halls[1], Vector3(0, 0, -4.32))
	block(SKY + Vector3(0, .49, -4.32), Vector3(4.53, .98, 1.23))
	ruby = g.pit.part("Ruby", halls[0], Vector3(0, 1.93, -5.8))
	block(VEL + Vector3(0, .67, -5.8), Vector3(2.16, 1.34, 2.16))
	g.pit.part("NoirStall", self, MARK + Vector3.FORWARD * 1.53)
	g.pit.part("NightCounter", self, MARK)
	for i in 3:
		var item: Node3D = g.pit.part(
			["Riva", "Corsa", "Sierra"][i],
			self,
			MARK + Vector3([-1.06, -.258, .757][i], 1.234, .018)
		)
		item.scale = Vector3.ONE * .84
		item.rotation.x = -.19
	block(MARK + Vector3.UP * .61, Vector3(2.96, 1.22, 1.))
	dealer = g.life.actors.actor(12, MARK + Vector3.FORWARD * .94)
	var sign: Label3D = g.props.caption("ЧЁРНЫЙ РЫНОК", MARK + Vector3(.0, 3.18, -1.4))
	sign.visibility_range_begin = 5.45
	sign.visibility_range_end = 10.
	sign.pixel_size = .0041
	g.pit.part("Lift22", self, EXT)
	block(EXT + Vector3.UP * 1.52, Vector3(2.58, 3.1, .71))
	g.props.caption("ЛИФТ", EXT + Vector3.UP * 3.4)
	award = g.pit.part("Ruby", self, Vector3(-103, 3.35, -6.32))
	award.scale = Vector3.ONE * .61
	refresh()


func refresh() -> void:
	award.visible = club.db.has_section_key("museum", "14")
	if club.has_room(0) and not built[0]:
		var v := Vector3(-99.77, .112, 13.43)
		g.pit.part("LoungePlus", self, v)
		block(v + Vector3.UP * .43, Vector3(4.56, .86, 1.22))
		built[0] = true
	if club.has_room(1) and not built[1]:
		var v := Vector3(-110.2, .1, -4.9)
		g.pit.part("Vitrine", self, v)
		block(v + Vector3.UP * 1.2, Vector3(3.74, 2.45, 1.14))
		built[1] = true
	for j in 6:
		var index: int = club.slots[j]
		var node: Node3D = g.motor.garage[index].duplicate()
		if j < 4:
			var prev: Node3D = g.props.display_cars[j]
			g.add_child(node)
			node.transform = prev.transform
			prev.hide()
			prev.queue_free()
			g.props.display_cars[j] = node
			g.props.parking[j].collision_layer = 1 if g.motor.owned_car(index) else 0
		else:
			var holder := podiums[j - 4]
			for obj in holder.get_children():
				obj.hide()
				obj.queue_free()
			holder.add_child(node)
			node.transform = Transform3D.IDENTITY
		node.get_child(0).transform = Transform3D.IDENTITY
		for w in 4:
			node.get_child(w + 1).rotation = Vector3.ZERO
		node.visible = g.motor.owned_car(index)


func enter(i: int) -> void:
	inside = i
	halls[i - 1].show()
	for a in customers:
		a.m.visible = i == 1
	if i == 2:
		refresh()
	g.dash.set_pin(Vector3.ZERO, "")
	g.person.spawn(VEL + Vector3(0, .11, 6.45) if i == 1 else SKY + Vector3(0, .11, 4.15), 0.)
	g.person.aim(g.cam)


func leave(respawn := true) -> void:
	if inside == 0:
		return
	var exit_here: Vector3 = DOOR if inside == 1 else EXT
	halls[inside - 1].hide()
	for a in customers:
		a.m.hide()
	inside = 0
	if respawn:
		g.person.spawn(exit_here + Vector3(0, .12, 1.56), PI)
		g.person.aim(g.cam)


func tip() -> String:
	var p: Vector3 = g.person.position
	if inside == 1:
		if p.z > 5.1:
			return "E    Выйти из Velvet"
		if p.distance_to(VEL + Vector3(0, 0, -5.8)) < 2.82:
			if g.jobs.remaining(14) > 0:
				return "Рубин вернётся через %d с" % g.jobs.remaining(14)
			return "E    Взять рубин   •   5 900 ₽"
		return "Рубин у вывески Velvet    •    Выход с другой стороны зала"
	if inside == 2:
		return "E    Спуститься в Кальдеру" if p.z > 3. else "Вернись к лифту у входа"
	if p.distance_to(DOOR) < 2.79:
		return "E    Войти в казино Velvet"
	if p.distance_to(MARK) < 2.67:
		return "E    Чёрный рынок"
	if p.distance_to(EXT) < 2.55:
		return "E    Подняться в лаунж" if club.has_room(2) else "E    Обустроить базу"
	return ""


func key(k: Key) -> bool:
	if inside > 0:
		if k == KEY_E:
			if (
				(inside == 1 and g.person.position.z > 5.1)
				or (inside == 2 and g.person.position.z > 3.)
			):
				leave()
			elif (
				inside == 1
				and g.person.position.distance_to(VEL + Vector3(0, 0, -5.8)) < 2.82
				and g.jobs.available(14)
			):
				last_layout = posmod(last_layout + randi_range(0, 1), 3) + 1
				var layout := last_layout
				leave(false)
				g.heist.run = {
					id = 14,
					title = "Рубин Velvet",
					reward = 5900,
					theme = 7,
					layout = layout,
					prize = ruby,
					plinth = anchor
				}
				g.heist.mistakes = 0
				g.heist.restart()
				g.heist.play(0)
				g.wanted.alert(5900)
			return true
		if k == KEY_ESCAPE:
			leave()
			return true
		return k not in [KEY_SPACE, KEY_V, KEY_G, KEY_CTRL, KEY_SHIFT, KEY_T, KEY_H, KEY_F11]
	if k != KEY_E or tip() == "":
		return false
	var p: Vector3 = g.person.position
	if not club.available():
		g.jobs.toast("Заверши задание или погоню")
	elif p.distance_to(MARK) < 2.67:
		g.phone.open("market")
	elif p.distance_to(DOOR) < 2.79:
		enter(1)
	elif club.has_room(2):
		enter(2)
	else:
		g.phone.open("basekit")
	return true


func step(dt: float) -> void:
	var t: float = g.life.time
	if g.cam.position.distance_to(MARK) < 36.:
		g.life.actors.animate(dealer, dt, t, g.cam)
	if inside == 1:
		ruby.rotation.y = t * 1.21
		ruby.position.y = 1.99 + sin(t * 2.78) * .078
		ruby.visible = g.jobs.remaining(14) == 0
		for a in customers:
			g.life.actors.animate(a, dt, t, g.cam)
	elif inside == 2:
		for holder in podiums:
			holder.rotation.y = .27 * sin(t * .4)
