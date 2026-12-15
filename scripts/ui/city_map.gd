extends RefCounted


static func point_on_map(pos: Vector3, x: float, y: float) -> Vector2:
	return Vector2(x + 752 + 2.28 * pos.x, y + 377 + 2.28 * pos.z)


static func render(ui, x: float, y: float) -> void:
	var g = ui.g
	ui.plate(Rect2(x + 425, y + 117, 607, 529), Color("133545"))
	ui.label("Выбери место, чтобы проложить маршрут", x + 527, y + 67, 18, ui.MINT)
	for road in g.dash.loops:
		var l := Line2D.new()
		for v in road:
			l.add_point(point_on_map(Vector3(v.x, 0, v.y), x, y))
		l.width = 8
		l.default_color = Color("49657a")
		l.antialiased = true
		ui.items.add_child(l)
	var occupied: Array[Vector2] = []
	var pp := point_on_map(g.person.position, x, y)
	occupied.append(pp)
	for i in 19:
		var side := i >= 13
		var pos: Vector3 = (
			[
				g.props.counter,
				g.pit.HUB,
				g.life.crowd.staff[0].m.position,
				g.club.rooms.DOOR,
				g.club.water.PIER,
				g.club.rooms.MARK
			][i - 13]
			if side
			else g.heist.sites[i].plinth.position if i < 11 else g.transit.DOCKS[i - 11]
		)
		var raw := point_on_map(pos, x, y)
		var point := raw
		var off := 0
		while off < 100:
			var ok := true
			for other in occupied:
				if point.distance_to(other) < 33.:
					ok = false
			if ok:
				break
			point = raw + Vector2.from_angle(off * 2.4) * (21. + off * 1.35)
			off += 1
		if off > 0:
			var link := Line2D.new()
			link.points = PackedVector2Array([raw, point])
			link.default_color = ui.MILK
			link.width = 2.
			ui.items.add_child(link)
		occupied.append(point)
		var code: String = (
			["base", "showroom", "cafe", "!velvet", "!pier", "!mark"][i - 13]
			if side
			else "task" + str(i)
		)
		var text: String = (
			["Кальдера", "MOTORI", "Кофейня", "Казино Velvet", "Марина", "Чёрный рынок"][i - 13]
			if side
			else g.heist.sites[i].title if i < 11 else g.transit.LABELS[i - 11]
		)
		var tag: String = ["Б", "М", "К", "14", "П", "Р"][i - 13] if side else str(i + 1)
		var pin: Button = ui.btn(
			tag, point.x - 15, point.y - 15, 30, 30, code, 1 if side else 2, 14
		)
		pin.pivot_offset = pin.size * .5
		pin.tooltip_text = text
		var row := y + 106 + i * 28.5
		var line: Button = ui.btn("", x + 27, row, 380, 27, code)
		ui.label(tag, x + 37, row + 2, 15, ui.MINT if side else ui.SUN, 31).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ui.label(text, x + 77, row + 2, 15)
		var cost_: String = (
			"GPS"
			if side
			else str(g.heist.sites[i].reward if i < 11 else g.transit.AMOUNT[i - 11]) + " ₽"
		)
		ui.label(cost_, x + 297, row + 2, 15, ui.MINT if side else ui.SUN, 93).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.mouse_entered.connect(ui.pop.bind(pin, true))
		line.mouse_exited.connect(ui.pop.bind(pin, false))
	ui.plate(Rect2(pp.x - 9, pp.y - 9, 18, 18), Color("ff7592"), 9)
	ui.label("Ты здесь", x + 450, y + 138, 16, Color("ff99af"))
	ui.plate(Rect2(x + 434, y + 146, 11, 11), Color("ff7592"), 6)
