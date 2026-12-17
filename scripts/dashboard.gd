extends Control
const ART = preload("res://scripts/sprites.gd")
const F = preload("res://assets/GolosText.ttf")
const INK := Color("0b2132ee")
const GRAY := Color("94a8bc")
const MILK := Color("f9f4e8")
const MINT := Color("6ff5ce")
const SUN := Color("ffbb65")
const RED := Color("ff645d")
var g
var clock := 0.
var phone
var destination := Vector3.ZERO
var route := PackedVector3Array()
var refresh := 0.
var loops: Array = []
var stations: Array = []
var gps_label := ""
var faces: Texture2D = preload("res://assets/hero-face.png")
var fade := 0.
var old_tip := ""


func setup(game) -> void:
	g = game
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/street_path.json"))
	for row in data:
		var path := PackedVector2Array()
		for v in row:
			path.append(Vector2(v[0], -v[1]))
		loops.append(path)
	for job in g.heist.sites:
		stations.append([job.plinth.position, SUN])
	for place in g.motor.points:
		stations.append([place, MINT])
	for vendor in g.life.crowd.staff:
		stations.append([vendor.m.position, Color("d79fff")])
	stations.append([g.props.station.position, Color("65b4ff")])
	stations.append([g.props.counter, Color("ff8555")])
	for at in g.transit.DOCKS:
		stations.append([at, Color("86c7ff")])
	for k in [g.wanted, g.life.status, g.life.gauge, g.life.callout]:
		k.modulate.a = 0.


func panel(r: Rect2, radius := 14, color := INK, edge := Color("84c6ca5a")) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_border_width_all(1)
	s.border_color = edge
	draw_style_box(s, r)


func txt(
	s: String,
	x: float,
	y: float,
	sz := 18,
	col := MILK,
	w: float = -1.,
	align := HORIZONTAL_ALIGNMENT_LEFT
) -> void:
	draw_string(F, Vector2(x, y), s, align, w, sz, col)


func mid(s: String, x: float, y: float, sz := 18, col := MILK) -> void:
	txt(s, x - F.get_string_size(s, 0, -1, sz).x * .5, y, sz, col)


func bar(x: float, y: float, w: float, value: float, color: Color, h := 6.) -> void:
	draw_rect(Rect2(x, y, w, h), Color("304054"))
	draw_rect(Rect2(x, y, w * clampf(value, 0., 1.), h), color)


func _process(dt: float) -> void:
	clock += dt
	refresh -= dt
	if not g:
		return
	var next: String = g.current_tip() if g.mode == g.Mode.WALK else ""
	if next != old_tip:
		if old_tip.is_empty():
			fade = 0.
		old_tip = next
	fade = minf(1., fade + dt * 9.)
	if refresh <= 0. and g.mode == g.Mode.WALK:
		refresh = .7
		update_gps()
	queue_redraw()


func dial() -> void:
	var m = g.motor
	var kit = g.tuning
	var center := size - Vector2(144, 144)
	var speed := absf(m.speed)
	draw_circle(center, 108., INK, true, -1, true)
	var a := 2.34
	var b := 7.08
	draw_arc(center, 95, a, b, 90, Color("273b52"), 9, true)
	draw_arc(
		center,
		95,
		a,
		lerpf(a, b, minf(kit.rpm / 6700., 1.)),
		90,
		MINT if kit.rpm < 5360 else SUN,
		8,
		true
	)
	for i in 41:
		var v := Vector2.from_angle(lerpf(a, b, i / 40.))
		draw_line(
			center + v * 80.,
			center + v * (69. if i % 5 == 0 else 76.),
			MILK if i < 32 else RED,
			1.8,
			true
		)
	draw_circle(center + Vector2.from_angle(lerpf(a, b, speed / m.LIMIT[m.parked])) * 81., 4., SUN)
	mid(str(roundi(3.6 * speed)), center.x, center.y + 12., 57)
	mid("КМ/Ч", center.x, center.y + 34., 14, GRAY)
	mid(
		("R" if m.speed < -.1 else "D" + str(kit.gear)) + "    •    " + m.CARS[m.parked].to_upper(),
		center.x,
		center.y + 67.,
		15,
		MINT
	)
	bar(
		center.x - 63.,
		center.y + 80.,
		126.,
		kit.hp[m.parked] / 100.,
		SUN if kit.hp[m.parked] > 35 else RED,
		4.
	)
	mid("КУЗОВ    " + str(roundi(kit.hp[m.parked])) + "%", center.x, center.y + 104., 13, GRAY)


func spec(i: int) -> void:
	var m = g.motor
	var x := size.x - 386.
	var y := size.y - 344.
	panel(Rect2(x, y, 350, 306), 19)
	txt("M O T O R I     /     0" + str(i + 1), x + 23, y + 36, 15, MINT)
	txt(m.CARS[i], x + 22, y + 82, 38)
	txt(
		"В ГАРАЖЕ" if m.owned(i) else str(m.PRICE[i]) + " ₽",
		x + 158,
		y + 77,
		21,
		SUN,
		164,
		HORIZONTAL_ALIGNMENT_RIGHT
	)
	txt(g.tuning.ADVANTAGE[i], x + 24, y + 112, 19, MINT)
	for j in 3:
		var row := y + 149 + j * 38
		txt(["Скорость", "Разгон", "Управление"][j], x + 24, row, 16)
		var v: float = [m.LIMIT[i] / 28., m.ACCEL[i] / 11., m.TURN[i] / 2.92][j]
		bar(x + 167, row - 9, 152, v, MINT, 6.)
	txt(
		"До %d км/ч   •   0–50 за %.1f с" % [roundi(m.LIMIT[i] * 3.6), 13.889 / m.ACCEL[i]],
		x + 24,
		y + 264,
		16,
		GRAY
	)
	txt(
		(
			"C    Выехать"
			if m.owned(i) and m.selected == i
			else "P    Выбрать" if m.owned(i) else "P    Купить"
		),
		x + 24,
		y + 289,
		16,
		SUN
	)


var pin := Vector3.ZERO
var pin_name := ""
var hour := 18.
var weather := "Ясно"
var event_title := ""
var equip := ""


func set_pin(at: Vector3, s: String) -> void:
	pin = at
	pin_name = s
	refresh = 0.


func update_gps() -> void:
	var p: Vector3 = g.person.position
	if pin != Vector3.ZERO and pin.distance_to(p) < 3.:
		pin = Vector3.ZERO
		pin_name = ""
	destination = pin
	gps_label = pin_name
	if g.life.crowd.delivery:
		destination = g.life.crowd.staff[6].m.position
		gps_label = "Кай   •   %d с" % ceili(g.life.crowd.time_left)
	if not g.jobs.bag.is_empty():
		destination = g.props.counter
		gps_label = "Кальдера"
	route.clear()
	if destination == Vector3.ZERO or g.heist.busy() or g.jobs.busy():
		return
	route = (
		g.life.streets.drive(p, destination)
		if g.motor.driving
		else g.life.streets.walk(p, destination)
	)
	route.insert(0, p)
	route.append(destination)


func line_on_map(a: Vector2, b: Vector2, c: Vector2, col: Color, width: float) -> void:
	var d := b - a
	var u := d.length_squared()
	if u < .001:
		return
	var t: float = -a.dot(d) / u
	var q: float = 89. * 89. - (a + t * d).length_squared()
	if q <= 0.:
		return
	var s := sqrt(q / u)
	var lo := maxf(0., t - s)
	var hi := minf(1., t + s)
	if lo < hi:
		draw_line(c + a + d * lo, c + a + d * hi, col, width, true)


func radar() -> void:
	var center := Vector2(133, size.y - 135)
	var pos: Vector3 = g.person.position
	var base := Vector2(pos.x, pos.z)
	var scale_m := 1.52 if g.motor.driving else 2.45
	var theta: float = g.cam.rotation.y
	draw_circle(center, 103., INK, true, -1, true)
	draw_circle(center, 92., Color("223648"), true, -1, true)
	for path: PackedVector2Array in loops:
		for i in range(1, path.size()):
			var a: Vector2 = (path[i - 1] - base).rotated(theta) * scale_m
			var b: Vector2 = (path[i] - base).rotated(theta) * scale_m
			line_on_map(a, b, center, Color("586573"), 4.7)
	if route.size() > 1:
		for i in range(1, route.size()):
			var a: Vector2 = (
				(Vector2(route[i - 1].x, route[i - 1].z) - base).rotated(theta) * scale_m
			)
			var b: Vector2 = (Vector2(route[i].x, route[i].z) - base).rotated(theta) * scale_m
			line_on_map(a, b, center, MINT, 3.)
	for loc in stations:
		var v := Vector2(loc[0].x - pos.x, loc[0].z - pos.z).rotated(theta) * scale_m
		if v.length() < 87:
			draw_circle(center + v, 5.6, INK, true, -1, true)
			draw_circle(center + v, 3.8, loc[1], true, -1, true)
	if g.life.chase.unseen > 0.:
		var delta: Vector3 = g.life.chase.last_seen - pos
		var offset := Vector2(delta.x, delta.z).rotated(theta) * scale_m
		var radius := minf(10. * scale_m, 88. - offset.length())
		if radius > 1.:
			draw_circle(center + offset, radius, Color("ffbf433d"))
			draw_circle(center + offset, radius, SUN, false, 1.5, true)
	for cop in g.life.chase.units + g.life.chase.cops + g.routine.dismounted + g.impact.watch:
		if not cop.m.visible:
			continue
		var v := (
			Vector2(cop.m.position.x - pos.x, cop.m.position.z - pos.z).rotated(theta) * scale_m
		)
		if cop in g.impact.watch:
			if v.length() < 87.:
				draw_circle(center + v, 5.1, RED if cop.get("following", false) else Color("79baff"), true, -1, true)
		else:
			draw_circle(center + v.limit_length(88), 4. + sin(clock * 7.), RED, true, -1, true)
	draw_arc(center, 92., 0, TAU, 92, Color("82929e"), 1.2, true)
	var n := center + Vector2.UP.rotated(theta) * 92
	draw_circle(n, 10, INK)
	mid("N", n.x, n.y + 4, 11)
	if destination != Vector3.ZERO:
		var d := Vector2(destination.x - pos.x, destination.z - pos.z).rotated(theta) * scale_m
		draw_circle(center + d.limit_length(88), 7., MINT)
		var s := gps_label + "   /   " + str(ceili(pos.distance_to(destination))) + " м"
		var width := maxf(210., F.get_string_size(s, 0, -1, 15).x + 30.)
		panel(Rect2(32, center.y - 145, width, 35), 10)
		mid(s, 32. + width / 2., center.y - 121, 15, MINT)
	var arrow := PackedVector2Array()
	for v in [Vector2(0, -12), Vector2(9, 10), Vector2(0, 6), Vector2(-9, 10)]:
		arrow.append(center + v)
	draw_colored_polygon(arrow, MILK)


func id_plate() -> void:
	panel(Rect2(32, 31, 292, 96), 22)
	draw_circle(Vector2(82, 79), 35, Color("225057"), true, -1, true)
	draw_texture_rect(faces, Rect2(55, 49, 54, 60), false)
	draw_arc(Vector2(82, 79), 36, -PI * .5, PI * 1.5, 50, MINT, 2., true)
	draw_circle(Vector2(108, 105), 14, Color("0f403b"))
	mid(str(g.jobs.level()), 108, 110, 14, MINT)
	draw_texture_rect(ART.icon(13), Rect2(129, 36, 48, 42), false)
	txt("%d ₽" % g.heist.total, 183, 66, 23)
	draw_texture_rect(ART.icon(14), Rect2(131, 78, 33, 32), false)
	bar(172, 84, 131, g.person.health / 100., RED, 7.)
	var stamina: float = g.person.stamina
	var tint := MINT if stamina >= 50. else SUN if stamina >= 20. else RED
	if g.person.exhausted:
		tint = RED.lerp(MILK, .35 + .3 * sin(clock * 10.))
		draw_rect(Rect2(171, 99, 133, 7), tint, false, 1.)
	bar(172, 100, 131, stamina / 100., tint, 5.)
	panel(Rect2(size.x - 309, 31, 277, 96), 22)
	txt("РОЗЫСК", size.x - 286, 62, 15, SUN)
	for i in 5:
		var lit: bool = i < g.wanted.level
		var y := 39. - (sin(clock * 6. + i) * 2. if lit and g.wanted.level > 0 else 0.)
		draw_texture_rect(
			ART.icon(12),
			Rect2(size.x - 211 + i * 32, y, 33, 33),
			false,
			Color.WHITE if lit else Color(.45, .58, .72, .44)
		)
	mid(
		(
			"%02d:%02d   •   %s   •   %s"
			% [floori(hour), floori(fmod(hour * 60., 60.)), g.island.phase_name(), weather]
		),
		size.x - 171,
		104,
		15,
		MILK
	)


func notice(message: String, y: float, tone := MILK, opacity := 1.) -> void:
	if message.is_empty():
		return
	var fs := 18
	while fs > 12 and F.get_string_size(message, 0, -1, fs).x > size.x * .57:
		fs -= 1
	var prompt := message.strip_edges().get_slice(" ", 0)
	var interact: bool = prompt in ["E", "P", "C", "Q", "G", "J", "X", "Ctrl", "Пробел", "K", "R"]
	if interact:
		var tail := message.substr(prompt.length()).strip_edges().trim_prefix("·").strip_edges()
		var tw := F.get_string_size(tail, 0, -1, fs).x
		var kw := maxf(48., F.get_string_size(prompt, 0, -1, fs).x + 26.)
		var w := tw + kw + 48.
		var left := (size.x - w) * .5
		var alpha := Color(1., 1., 1., opacity)
		panel(Rect2(left, y - 6, w, 59), 16, Color("0b1122f4"), Color("ffffff36"))
		draw_style_box(ART.button(1, 0, true), Rect2(left + 9, y + 3, kw, 40))
		mid(prompt, left + 9 + kw * .5, y + 29, fs, Color("14142a"))
		txt(tail, left + kw + 24, y + 29, fs, MILK)
		return
	var w := F.get_string_size(message, 0, -1, fs).x + 63.
	var col := INK
	col.a *= opacity
	panel(Rect2((size.x - w) * .5, y, w, 47), 14, col)
	var ink: Color = tone
	ink.a *= opacity
	mid(message, size.x * .5, y + 30, fs, ink)


func _draw() -> void:
	if g == null or (phone and phone.page != ""):
		return
	var w := size.x
	var h := size.y
	if g.mode != g.Mode.WALK:
		return
	if g.jobs.busy():
		aftermath()
		return
	id_plate()
	if pin_name.contains("Velvet"):
		waypoint()
	var in_run: bool = g.heist.busy() or g.transit.busy()
	if in_run:
		var progress: float = (
			(float(g.heist.stage) / g.jobs.course.pieces.size())
			if g.heist.busy()
			else (g.transit.cargo + (.5 if g.transit.bag else 0.)) / float(g.transit.LOADS)
		)
		var text: String = g.current_title()
		notice(text, 32)
		bar(w * .5 - 130, 81, 260, progress, MINT, 5.)
		notice(old_tip, h - 118, MINT)
	else:
		radar()
		if not g.jobs.bag.is_empty():
			var b: Dictionary = g.jobs.bag
			var tier: int = g.jobs.rarity
			notice(
				(
					["", "Редкая   •   ", "Легендарная   •   "][tier]
					+ b.title
					+ "     /     "
					+ str(g.jobs.sale_price())
					+ " ₽"
				),
				31,
				[MILK, MINT, SUN][tier]
			)
		var chase = g.life.chase
		var banner: String = chase.info()
		if not banner.is_empty():
			var searching: bool = chase.unseen > 0.
			var color := SUN if searching or g.impact.closest < 7. else RED if chase.on else MINT
			var x := w - 309.
			panel(Rect2(x, 132, 277, 51), 15)
			mid(banner, x + 138., 161, 16, color)
			var progress: float = g.impact.worry
			if chase.on:
				progress = chase.unseen / chase.break_time() if searching else chase.close
			if progress > 0.:
				bar(x + 18., 170, 241., progress, color, 4.)
		if event_title != "":
			notice(event_title, 102, MINT)
		var msg := old_tip
		if g.motor.driving and "км/ч" in msg:
			msg = ""
		if (
			not g.pit.near()
			and g.motor.nearby() in [0, 1, 2]
			and g.motor.note_time <= 0.
			and g.life.crowd.best < 0
		):
			msg = ""
		notice(msg, h - 106. + (1. - fade) * 9., MINT if "E   " in msg else MILK, fade)
		if g.motor.driving:
			dial()
			if g.tuning.coast > 0.:
				panel(Rect2(w - 235, h - 303, 182, 56), 17)
				mid("ДРИФТ   %d м" % roundi(g.tuning.drift_length), w - 144, h - 272, 23, SUN)
				bar(w - 220, h - 259, 152, g.tuning.drift, MINT, 5.)
		elif g.club.water.riding >= 0:
			var sea = g.club.water
			var point := size - Vector2(141, 126)
			draw_circle(point, 94., INK, true, -1, true)
			draw_arc(
				point,
				83,
				2.4,
				2.4 + 4.63 * absf(sea.speed) / sea.SPEED[sea.riding],
				62,
				MINT,
				7.,
				true
			)
			mid(str(roundi(3.6 * absf(sea.speed))), point.x, point.y + 8, 47)
			mid("КМ/Ч", point.x, point.y + 35, 15, GRAY)
			mid(sea.NAMES[sea.riding].to_upper(), point.x, point.y + 70, 16, MINT)
		elif g.motor.nearby() in [0, 1, 2]:
			spec(g.motor.nearby())
		elif equip != "" and not g.rivals.armed:
			panel(Rect2(w - 254, h - 107, 222, 48), 15)
			mid(equip, w - 143, h - 77, 16, MINT)
		panel(Rect2(w * .5 - 170, h - 54, 340, 43), 13, Color("101729ef"))
		draw_texture_rect(ART.icon(0), Rect2(w * .5 + 7, h - 51, 34, 32), false)
		mid("TAB    Телефон", w * .5 - 77, h - 28, 15, MILK)
		mid("M    Карта", w * .5 + 87, h - 28, 15, MILK)
		g.rivals.draw(self)
		if not g.jobs.bag.is_empty():
			draw_texture_rect(ART.icon(15), Rect2(101, 121, 58, 56), false)


func waypoint() -> void:
	var world: Vector3 = g.club.rooms.DOOR + Vector3.UP * 2.2
	var d := roundi(world.distance_to(g.person.position))
	if d < 3:
		return
	var pt: Vector2 = g.cam.unproject_position(world)
	if g.cam.is_position_behind(world):
		pt = Vector2(117 if g.cam.to_local(world).x < 0 else size.x - 117, size.y * .51)
	pt = pt.clamp(Vector2(116, 213), size - Vector2(116, 211))
	var diamond := PackedVector2Array(
		[pt + Vector2(-12, 0), pt + Vector2(0, -16), pt + Vector2(12, 0), pt + Vector2(0, 16)]
	)
	draw_colored_polygon(diamond, Color("ff4776"))
	panel(Rect2(pt - Vector2(96, 65), Vector2(192, 39)), 11, Color("280f26ec"))
	mid("VELVET    /    %d м" % d, pt.x, pt.y - 39, 16, Color("ff9ebb"))


func aftermath() -> void:
	var j = g.jobs
	var arrested: bool = j.jail > 0.
	var duration: float = 6. if arrested else j.death_duration
	var left: float = j.jail if arrested else j.dead
	var elapsed: float = duration - left
	var reveal: float = smoothstep(.04, .44, elapsed)
	var k := minf(size.x / 1500., size.y / 843.)
	var img := ART.cover(0 if arrested else 1)
	var factor: float = (
		maxf(size.x / img.get_width(), size.y / img.get_height())
		* (1.025 + .055 * elapsed / duration)
	)
	var bounds := img.get_size() * factor
	draw_texture_rect(img, Rect2((size - bounds) * .5, bounds), false, Color(1, 1, 1, reveal))
	draw_rect(Rect2(Vector2.ZERO, size), Color(.014, .019, .045, .29 * reveal))
	if reveal <= .05:
		return
	var y := size.y * .5 - k * 198. + (1. - reveal) * 27.
	draw_set_transform(Vector2(size.x * .078, y), 0., Vector2.ONE * k)
	var tint := Color("6dd5fa") if arrested else Color("ff6074")
	var stamp := "УЧАСТОК   /   КОСТА" if arrested else "ВЫЛАЗКА   /   ПРОВАЛ"
	draw_rect(Rect2(0, 0, 45, 5), tint)
	txt(stamp, 0, 44, 21, tint)
	txt("ПОД АРЕСТОМ" if arrested else "ТЫ ПОГИБ", 0, 147, 82, MILK)
	txt("Все наличные конфискованы" if arrested else j.reason, 2, 196, 26, Color("d4d8e6"))
	draw_line(Vector2(0, 228), Vector2(570, 228), Color("ffffff44"), 1.3)
	var rows: Array = [
		["Наличные", "−%d ₽" % j.lost_cash if arrested else "%d ₽" % g.heist.total],
		["Потеряно", j.lost_item if j.lost_item != "" else "Нет добычи"],
		["Осталось в сейфе", "%d ₽" % j.savings]
	]
	for i in rows.size():
		txt(rows[i][0], 0, 272 + i * 42, 20, Color("a7b3c9"))
		txt(
			rows[i][1],
			143,
			272 + i * 42,
			19 if rows[i][1].length() < 29 else 16,
			RED if (i == 0 and arrested or i == 1 and j.lost_item != "") else MINT,
			427,
			HORIZONTAL_ALIGNMENT_RIGHT
		)
	var home_: String = "Кальдера" if arrested or g.estate.bed < 0 else g.motor.HOMES[g.estate.bed]
	txt("Возвращение    /    " + home_, 0, 425, 20, MILK)
	txt("%d с" % ceili(left), 430, 425, 21, tint, 140, HORIZONTAL_ALIGNMENT_RIGHT)
	bar(0, 446, 570, 1. - left / duration, tint, 5.)
	draw_set_transform(Vector2.ZERO)
