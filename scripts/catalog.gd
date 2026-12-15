extends RefCounted
var g
var ui
var picked := {"home": 0, "market": 0, "basekit": 0, "arsenal": 0}
var car_preview := false
var live: Node3D
var phase := 0.
var deadline: Label
var auction := -1
var case_id := -1
const BG := Color("0a1221fc")
const SKY := Color("172539")
const SILVER := Color("adbed1")
const WHITE := Color("f7f5ec")
const MINT := Color("64e2c6")
const GOLD := Color("ffc47a")
const CARS := [6, 7, 11]
const STORAGE := ["Лаунж", "Витрина", "Верхний этаж", "Медстанция", "Верстак", "Стол оценщика"]


func lot() -> int:
	return floori(Time.get_unix_time_from_system() / 300.) % 3


func available_lots() -> Array:
	return [CARS[lot()], CARS[(lot() + 1) % 3]]


func clock_label() -> String:
	var sec := 300 - floori(Time.get_unix_time_from_system()) % 300
	return "Поставка через    %02d:%02d" % [sec / 60, sec % 60]


func tick(dt: float) -> void:
	phase += dt
	if not ui or ui.page not in picked:
		return
	if is_instance_valid(live):
		live.rotation.y = (
			(-.23 if car_preview else .25) + sin(phase * .68) * (.29 if car_preview else .51)
		)
	if ui.page == "market" and is_instance_valid(deadline):
		if auction != lot():
			ui.open("market")
		else:
			deadline.text = clock_label()


func inventory(parent, x: float, y: float) -> void:
	ui = parent
	g = ui.g
	var r = g.rivals
	var index: int = picked.arsenal
	ui.plate(Rect2(x, y, 419, 158), SKY, 21).mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_model(x, y, "prop", r.MODELS[index], index)
	for i in 3:
		var status: String = (
			"Выбрано" if i == r.selected else "В наличии" if r.owned(i) else "%d ₽" % r.PRICE[i]
		)
		row(x, y + 168 + i * 76, 419, 69, r.NAMES[i], r.DESC[i], status, i, index)
	var action := "Чёрный рынок   ›"
	if r.owned(index):
		action = (
			"Выбрать"
			if r.selected != index
			else "Вернуться в игру" if r.safe() or g.motor.driving else "Экипировать"
		)
	ui.btn(action, x, y + 404, 267, 59, ":loadout", 2, 17)
	ui.btn("Гаджеты", x + 279, y + 404, 140, 59, "gear", 0, 16)
	ui.label(
		(
			"На улице    /    B   Достать     N   Сменить"
			if r.owned(index)
			else "Продажа на базе у стойки NOCTURNE"
		),
		x,
		y + 478,
		16,
		MINT
	)


func display(parent) -> void:
	ui = parent
	g = ui.g
	var c = g.club
	var e = g.estate
	var m = g.motor
	var r = g.rivals
	var page: String = ui.page
	var market := page == "market"
	var estate := page == "home"
	var index: int = picked[page]
	var x: float = (ui.root_size.x - 1160.) * .5
	var y: float = (ui.root_size.y - 728.) * .5
	ui.items.scale = Vector2.ONE * minf(1., minf(ui.root_size.x / 1216., ui.root_size.y / 775.))
	ui.plate(Rect2(x, y, 1160, 728), BG, 30)
	var bar: Panel = ui.plate(Rect2(x + 19, y + 18, 1122, 136), Color("14253b"), 20)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if market:
		var art: TextureRect = ui.art(ui.ART.cover(2), x + 708, y + 19, 431, 134)
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://scripts/veil.gdshader")
		art.material = mat
		auction = lot()
		deadline = ui.label(clock_label(), x + 47, y + 111, 16, GOLD, 370)
	else:
		ui.art(ui.ART.app(2 if estate else 16), x + 941, y + 22, 158, 124)
		ui.label(
			"Три адреса в Косте" if estate else "Мебель, оборудование и гараж",
			x + 47,
			y + 111,
			17,
			SILVER
		)
	ui.label(
		(
			"N O C T U R N E    /    К А Л Ь Д Е Р А"
			if market
			else "C O S T A    /    П Л А Н И Р О В К А"
		),
		x + 48,
		y + 32,
		15,
		MINT
	)
	ui.label(
		"Чёрный рынок" if market else "Моя недвижимость" if estate else "Убежище",
		x + 45,
		y + 51,
		38,
		WHITE,
		657
	)
	ui.label("На руках", x + 518, y + 56, 16, SILVER, 181)
	ui.label("%d ₽" % g.heist.total, x + 517, y + 80, 26, GOLD, 222)
	var offset := y + 187
	var count := 5 if market else 3 if estate else 6
	var left := x + 32
	var right := x + 464
	var mode := "car"
	var asset := ""
	var model_id := -1
	var summary := ""
	var action := ""
	var buy := ""
	var title := ""
	var subtitle := ""
	var small := ""
	if market:
		var offer := available_lots()
		for k in count:
			var id: int = offer[k] if k < 2 else k - 2
			var owned: bool = m.owned_car(id) if k < 2 else r.owned(id)
			var price: int = g.pit.cost(id) if k < 2 else r.PRICE[id]
			var name_: String = m.CARS[id] if k < 2 else r.NAMES[id]
			var tag: String = g.tuning.ADVANTAGE[id] if k < 2 else r.DESC[id]
			row(
				left,
				offset + k * 83,
				398,
				73,
				name_,
				tag,
				"Куплено" if owned else "%d ₽" % price,
				k,
				index
			)
			if k != index:
				continue
			title = name_
			subtitle = tag
			summary = (
				"Лимитированная серия     /     %d км/ч" % roundi(m.LIMIT[id] * 3.6)
				if k < 2
				else "Оружие    /    " + ["Riva", "Corsa", "Sierra"][id]
			)
			if k < 2:
				model_id = id
				action = "auto%d" % id if owned else "!buy%d" % id
				buy = "Выбрать в гараже" if owned else "Купить    /    %d ₽" % price
			else:
				mode = "prop"
				asset = r.MODELS[id]
				buy = "Экипировать" if owned else "Купить    /    %d ₽" % price
				action = ":equip%d" % id
		small = "Забери покупку у стойки NOCTURNE за голограммой на базе."
		ui.btn("Проложить маршрут", left, y + 611, 398, 52, "!mark", 1)
	if estate:
		for i in count:
			var owned: bool = m.owned(i + 3)
			row(
				left,
				offset + i * 99,
				398,
				87,
				m.HOMES[i],
				e.ITEMS[i] if owned else "Объект продаётся",
				"Моё" if owned else "%d ₽" % m.PRICE[i + 3],
				i,
				index
			)
		title = e.ITEMS[index]
		subtitle = e.INFO[index]
		summary = "Улучшение    /    " + m.HOMES[index]
		mode = "furniture"
		asset = e.ASSETS[index]
		var owned: bool = m.owned(index + 3)
		var installed: bool = e.installed(index)
		ui.label("Дома можно отдохнуть и убрать деньги", left, y + 496, 17, SILVER)
		ui.label("в сейф. После отдыха здесь можно", left, y + 523, 17, SILVER)
		ui.label("возродиться.", left, y + 550, 17, SILVER)
		ui.btn(
			"Маршрут к дому" if owned and not installed else "Улучшения убежища",
			left,
			y + 602,
			398,
			57,
			"house%d" % index if owned and not installed else "basekit",
			1
		)
		small = (
			"Для покупки подойди к дому и дважды нажми P."
			if not owned
			else "Дома     E   Станция    Q   Сейф    R   Отдых    P   Выход"
		)
		action = "house%d" % index if not owned or installed else ":place%d" % index
		buy = (
			"Установлено    /    GPS"
			if installed
			else "Установить    /    %d ₽" % e.COST[index] if owned else "Показать на карте"
		)
	if page == "basekit":
		for i in count:
			var ok: bool = c.has_room(i) if i < 3 else e.installed(i)
			var price: int = c.COST[i] if i < 3 else e.COST[i - 3]
			row(
				left,
				offset + i * 66,
				398,
				59,
				STORAGE[i],
				"",
				"Есть" if ok else "%d ₽" % price,
				i,
				index
			)
			if index != i:
				continue
			title = STORAGE[i]
			summary = "Кальдера    /    Интерьер" if i < 3 else "Кальдера    /    Оборудование"
			subtitle = (
				[
					"Кресла и игровой стол",
					"Подсветка и полки с кристаллами",
					"Личный зал и два дополнительных места"
				][i]
				if i < 3
				else e.INFO[i - 3]
			)
			mode = "furniture"
			asset = ["LoungePlus", "Vitrine", "Suite"][i] if i < 3 else e.ASSETS[i - 3]
			buy = "Установлено    /    К базе" if ok else "Установить    /    %d ₽" % price
			action = "base" if ok else "!kit%d" % i if i < 3 else ":place%d" % i
		ui.btn("Расставить машины    ›", left, y + 602, 398, 57, ":parking", 1)
		small = "Установленные станции работают по E. Подойди к ним на базе."
	ui.plate(Rect2(right, y + 181, 662, 271), SKY, 22).mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_model(right, y + 179, mode, asset, model_id)
	ui.label(summary, right, y + 465, 16, MINT, 650)
	ui.label(title, right, y + 490, 36, WHITE, 649)
	ui.label(subtitle, right, y + 543, 19, WHITE, 653)
	ui.label(small, right, y + 574, 16, SILVER, 658)
	ui.btn(buy, right, y + 611, 396, 52, action, 2, 18)
	ui.btn("Назад    Esc", right + 408, y + 611, 119, 52, "back", 0, 15)
	ui.btn("Закрыть    Tab", right + 539, y + 611, 122, 52, "dismiss", 0, 14)
	ui.toast = ui.label("", left, y + 679, 17, GOLD, 1070)


func row(
	x: float,
	y: float,
	w: float,
	h: float,
	title: String,
	caption: String,
	price: String,
	i: int,
	current: int
) -> void:
	ui.btn("", x, y, w, h, ":row%d" % i, 1 if i == current else 0)
	var text_color: Color = ui.INK if i == current else WHITE
	ui.label(title, x + 18, y + (h - 26) * .5 if caption == "" else y + 11, 19, text_color, 267)
	if caption != "":
		ui.label(caption, x + 18, y + 40, 15, ui.INK if i == current else SILVER, 275)
	ui.label(price, x + w - 139, y + (h - 21) * .5, 16, ui.INK if i == current else GOLD, 119).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func show_model(x: float, y: float, mode: String, asset: String, i: int) -> void:
	var studio := SubViewport.new()
	studio.own_world_3d = true
	studio.size = Vector2i(992, 406)
	studio.transparent_bg = true
	studio.msaa_3d = Viewport.MSAA_4X
	ui.items.add_child(studio)
	var camera := Camera3D.new()
	studio.add_child(camera)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f4edff")
	env.ambient_light_energy = 1.2
	camera.environment = env
	for j in 2:
		var sun := DirectionalLight3D.new()
		studio.add_child(sun)
		sun.rotation_degrees = Vector3(-39, -42. if j == 0 else 158., 0)
		sun.light_energy = 1.48 if j == 0 else 1.05
		sun.light_color = Color("ffe7d9") if j == 0 else Color("8bebff")
	live = Node3D.new()
	studio.add_child(live)
	car_preview = mode == "car"
	live.rotation.y = -.23 if car_preview else .25
	var radius := 2.05
	var y_ := .96
	if mode == "car":
		var model: Node3D = g.motor.garage[i].duplicate()
		live.add_child(model)
		model.transform = Transform3D.IDENTITY
		model.get_child(0).transform = Transform3D.IDENTITY
		model.show()
		radius = 3.2
		y_ = .51
	else:
		g.pit.part(asset, live, Vector3.ZERO)
		if mode == "prop":
			radius = .42 if asset == "Riva" else .50 if asset == "Corsa" else .65
			live.get_child(0).position.x = -.105
			y_ = 0.
		elif asset == "Suite":
			g.pit.part("LoungePlus", live, Vector3(0, 0, -4.32))
			for s in [-1, 1]:
				g.pit.part("Vitrine", live, Vector3(4.4 * s, 0., -5.06))
		elif asset == "LoungePlus":
			radius = 3.62
			y_ = .57
		elif asset == "Vitrine":
			radius = 3.49
			y_ = 1.21
		else:
			radius = 2.62
	camera.fov = 33.
	if asset == "Suite":
		camera.position = Vector3(0, 2.4, 5.1)
		camera.look_at(Vector3(0, 2., -3.1))
		camera.fov = 54.
		live.rotation.y = 0.
		live = null
	else:
		var direction := (
			Vector3(
				-1.08 if mode == "car" else .11,
				.325 if mode == "car" else .37,
				-1. if mode == "car" else 1.
			)
			. normalized()
		)
		camera.position = Vector3.UP * y_ + direction * radius * 1.93
		camera.look_at(Vector3.UP * y_)
	if ui.page == "arsenal":
		ui.art(studio.get_texture(), x, y, 419, 158)
	else:
		ui.art(studio.get_texture(), x, y, 662, 271)


func handler(s: String) -> void:
	var i := int(s.right(1))
	if s == "loadout":
		var slot: int = picked.arsenal
		if g.rivals.owned(slot):
			g.rivals.equip(slot)
			ui.close()
			g.jobs.toast(
				(
					g.rivals.NAMES[slot]
					+ ("    •    Выбрано" if g.rivals.armed else "    •    B на улице")
				)
			)
		else:
			picked.market = slot + 2
			ui.open("market")
	elif s == "parking":
		ui.open("parking")
	elif s.begins_with("row"):
		picked[ui.page] = i
		ui.open(ui.page)
	elif s.begins_with("place"):
		g.estate.buy(i)
	elif s.begins_with("equip"):
		var r = g.rivals
		if not r.owned(i):
			if (
				not g.club.available()
				or g.motor.driving
				or g.person.position.distance_to(g.club.rooms.MARK) > 2.7
			):
				ui.toast.text = "Подойди к торговцу на чёрном рынке"
				return
			if not g.club.pay(s, r.PRICE[i]):
				return
			g.heist.profile.set_value("street", "slot" + str(i), true)
			r.provoke = 1.
		r.equip(i)
		ui.open("market")
		ui.toast.text = "Выбрано    •    " + r.NAMES[i] + "     /     B   Достать на улице"
