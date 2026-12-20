extends CanvasLayer
const FONT = preload("res://assets/GolosText.ttf")
const INK := Color("0c1e30fb")
const ART = preload("res://scripts/sprites.gd")
const KEYS := [
	"map",
	"cars",
	"home",
	"tasks",
	"music",
	"scores",
	"looks",
	"arsenal",
	"events",
	"mods",
	"help",
	"settings",
	"races",
	"market",
	"casino",
	"boats",
	"basekit",
	"crew"
]
const APPS := [
	"Карта",
	"Гараж",
	"Жильё",
	"Контракты",
	"Музыка",
	"Профиль",
	"Гардероб",
	"Арсенал",
	"Город",
	"Мастерская",
	"Управление",
	"Настройки",
	"Гонки",
	"Рынок",
	"Казино",
	"Марина",
	"Убежище",
	"Команды"
]
const HINTS := [
	"Выбрать маршрут",
	"Выбрать машину",
	"Цена и маршрут",
	"Цели и награды",
	"Плеер и пластинки",
	"Уровень и деньги",
	"Сменить образ",
	"Оружие и гаджеты",
	"События и награды",
	"Купить и улучшить авто",
	"Клавиши и действия",
	"Графика, звук, мышь",
	"Уличные заезды",
	"Машины и оружие",
	"Контракт казино",
	"Катер и гидроцикл",
	"Гараж и интерьер",
	"Репутация группировок"
]
var catalog := preload("res://scripts/catalog.gd").new()
var emblem: Control
var logo_y := 0.


func art(pic: Texture2D, x: float, y: float, w: float, h: float) -> TextureRect:
	var sprite := TextureRect.new()
	sprite.texture = pic
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.size = Vector2(w, h)
	sprite.pivot_offset = sprite.size * .5
	sprite.position = Vector2(x, y)
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	items.add_child(sprite)
	return sprite


func pop(node: Control, active: bool) -> void:
	var t := node.create_tween().set_parallel()
	t.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(node, "scale", Vector2.ONE * (1.12 if active else 1.), .19)
	t.tween_property(node, "rotation", -.08 if active else 0., .17)


func appear() -> void:
	items.modulate.a = 0.
	items.position.y = 19.
	var t := items.create_tween().set_parallel()
	t.tween_property(items, "position:y", 0., .25).set_trans(Tween.TRANS_CUBIC).set_ease(
		Tween.EASE_OUT
	)
	t.tween_property(items, "modulate:a", 1., .15)


const MILK := Color("fff6df")
const MINT := Color("76f4ce")
const SUN := Color("ffba6b")
var g
var pending := ""
var page := ""
var hud_was_visible := true
var from_start := false
var degree := 0.
var items: Control
var group := 0
var quality := 2
var volume := 78
var sensitivity := 100
var root_size: Vector2
var dim: ColorRect
var toast: Label
var scale_ui := 1.

var _pages: Dictionary = {}


func setup(world) -> void:
	_pages = {
		"pause": _show_pause,
		"settings": _show_settings,
		"help": _show_help,
		"cars": _show_cars,
		"music": _show_music,
		"tasks": _show_tasks,
		"scores": _show_scores
	}
	g = world
	layer = 8
	var cfg: ConfigFile = g.heist.profile
	quality = cfg.get_value("profile", "quality", 2)
	volume = cfg.get_value("profile", "volume", 78)
	sensitivity = cfg.get_value("profile", "mouse", 100)
	g.sound.voices = cfg.get_value("profile", "voices", false)
	apply_settings(false)
	get_viewport().size_changed.connect(resized)


func apply_settings(save := true) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(volume * .01) if volume > 0 else -80.)
	g.light.env.ssao_enabled = quality == 2
	g.light.env.glow_enabled = quality > 0
	g.light.sun.shadow_enabled = quality > 0
	get_viewport().msaa_3d = Viewport.MSAA_2X if quality >= 2 else Viewport.MSAA_DISABLED
	if save:
		g.heist.profile.set_value("profile", "quality", quality)
		g.heist.profile.set_value("profile", "volume", volume)
		g.heist.profile.set_value("profile", "mouse", sensitivity)
		g.heist.profile.set_value("profile", "voices", g.sound.voices)
		g.jobs.save()


func resized() -> void:
	if page != "":
		open(page)


func style(col: Color, r := 14, border := Color("ffffff19")) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.set_corner_radius_all(r)
	s.bg_color = col
	s.border_color = border
	s.set_border_width_all(1)
	return s


func plate(rect: Rect2, col: Color, r := 18) -> Panel:
	var n := Panel.new()
	n.add_theme_stylebox_override("panel", style(col, r))
	n.position = rect.position
	n.size = rect.size
	items.add_child(n)
	return n


func label(s: String, x: float, y: float, fs := 18, col := MILK, w := 400.) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override(
		"font_shadow_color", Color("0209194a") if col != INK else Color.TRANSPARENT
	)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.position = Vector2(x, y)
	l.size.x = w
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	items.add_child(l)
	return l


func btn(
	s: String, x: float, y: float, w: float, h: float, code: String, theme_id := 0, sz := 17
) -> Button:
	var b := Button.new()
	items.add_child(b)
	b.text = s
	b.position = Vector2(x, y)
	b.size = Vector2(w, h)
	b.flat = false
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", sz)
	var k: int = [6, 1, 2, 7][theme_id]
	if page == "main" and theme_id == 0:
		k = 6
	for i in 3:
		b.add_theme_stylebox_override(["normal", "hover", "pressed"][i], ART.button(k, i, h < 41.))
	b.pivot_offset = b.size * .5
	b.button_down.connect(func(): b.scale = Vector2(.97, .945))
	b.button_up.connect(func(): b.scale = Vector2.ONE)
	for st in ["font_color", "font_pressed_color", "font_hover_color"]:
		b.add_theme_color_override(st, Color("0a1a2a") if theme_id in [1, 2] else MILK)
	b.pressed.connect(command.bind(code))
	return b


func close() -> void:
	g.pit.restore()
	if is_instance_valid(items):
		items.hide()
		items.queue_free()
	page = ""
	from_start = false
	g.hud.visible = hud_was_visible
	Input.mouse_mode = (
		Input.MOUSE_MODE_VISIBLE if g.mode == g.Mode.MENU else Input.MOUSE_MODE_CAPTURED
	)


func open(what: String) -> void:
	g.rivals.trigger(false)
	g.rivals.series = 0
	pending = ""
	if what != "pit":
		g.pit.restore()
	if is_instance_valid(items):
		items.hide()
		items.queue_free()
	if page.is_empty():
		hud_was_visible = g.hud.visible
	var changed := page != what
	page = what
	if page == "arsenal" and changed:
		catalog.picked.arsenal = g.rivals.selected
	if page == "main":
		from_start = true
		menu_camera()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	root_size = get_viewport().get_visible_rect().size
	g.hud.hide()
	items = Control.new()
	add_child(items)
	items.size = root_size
	if changed:
		appear()
	var intro := page == "main"
	dim = ColorRect.new()
	items.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color("07152640" if intro else "08172970")
	if page == "looks":
		dim.color = Color("081329fa")
	if intro:
		_show_title()
		return
	var wide := page == "map"
	var w := 1060. if wide else 475.
	var x: float = (root_size.x - w) * .5 if wide or from_start else root_size.x - w - 73.
	var y: float = (root_size.y - 748.) * .5
	scale_ui = minf(1., root_size.y / 900.)
	items.pivot_offset = root_size * .5
	items.scale = Vector2.ONE * scale_ui
	if page in ["market", "home", "basekit"]:
		catalog.display(self)
		return
	var shell := art(ART.DEVICE, x - 20, y - 72, w + 40, 888)
	shell.stretch_mode = TextureRect.STRETCH_SCALE
	if wide:
		shell.size = Vector2(854, 1186)
		shell.pivot_offset = shell.size * .5
		shell.position = Vector2(x + w * .5, y + 374) - shell.pivot_offset
		shell.rotation = PI * .5
	var left := x + 28
	var yy := y + 117
	var idx := KEYS.find(page)
	if page != "phone":
		var dark := plate(Rect2(x + 8, y + 18, w - 16, 717), Color("071126db"), 28)
		dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art(ART.icon(7) if page == "gear" else ART.app(9 if idx < 0 else idx), left, y + 42, 62, 62)
		var title: String = (
			"MOTORI" if page == "pit" else "Карта острова" if wide else APPS[maxi(0, idx)]
		)
		if page == "gear":
			title = "Гаджеты"
		if page == "parking":
			title = "Места в гараже"
		if page == "pause":
			title = "Пауза"
		label(title, left + 78, y + 55, 29)
	label(
		"C O S T A    %02d:%02d" % [int(g.dash.hour), int(fmod(g.dash.hour * 60., 60.))],
		x + 34,
		y - 12,
		16,
		MILK
	)
	label("%d ₽" % g.heist.total, x + w - 210, y - 15, 19, MILK, 142).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	art(ART.icon(13), x + w - 64, y - 19, 32, 31)
	if page == "phone":
		plate(Rect2(x + 8, y + 18, w - 16, 717), Color("070f2150"), 28).mouse_filter = (
			Control.MOUSE_FILTER_IGNORE
		)
		plate(Rect2(left, y + 530, 419, 106), Color("111831c9"), 24).mouse_filter = (
			Control.MOUSE_FILTER_IGNORE
		)
		var top := y + 40.
		for i in KEYS.size():
			var u := left + (i % 3) * 141
			var v := top + (i / 3) * 99.
			var b := btn("", u, v, 136, 97, KEYS[i])
			b.tooltip_text = HINTS[i]
			var invis := StyleBoxEmpty.new()
			for st in ["normal", "pressed", "hover"]:
				b.add_theme_stylebox_override(st, invis)
			var pic := art(ART.app(i), u + 34, v, 68, 64)
			var word := label(APPS[i], u, v + 65, 18, Color.WHITE, 136)
			word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			word.add_theme_color_override("font_outline_color", Color("06122c"))
			word.add_theme_constant_override("outline_size", 4)
			b.mouse_entered.connect(pop.bind(pic, true))
			b.mouse_exited.connect(pop.bind(pic, false))
			pic.scale = Vector2.ONE * .62
			(
				pic
				. create_tween()
				. tween_property(pic, "scale", Vector2.ONE, .24)
				. set_delay(i * .012)
				. set_trans(Tween.TRANS_BACK)
				. set_ease(Tween.EASE_OUT)
			)
		btn("Меню", left, y + 670, 145, 55, "menu", 0, 17)
		btn("Закрыть     Tab", left + 154, y + 670, 265, 55, "back", 1, 18)
		toast = label("", left, y + 638, 14, SUN, w - 56)
		return
	btn("‹    Назад      Esc", left, y + 666, (w - 66) * .51, 55, "back", 0)
	btn(
		"Закрыть    Tab" if not from_start else "В меню",
		left + (w - 66) * .51 + 10,
		y + 666,
		(w - 66) * .49,
		55,
		"dismiss",
		1
	)
	if _pages.has(page):
		_pages[page].call(left, yy)
	elif page == "map":
		preload("res://scripts/ui/city_map.gd").render(self, x, y)
	elif page == "arsenal":
		catalog.inventory(self, left, yy)
	elif page == "parking":
		g.club.page(page, left, yy)
	elif page in KEYS.slice(12):
		g.club.page(page, left, yy)
	elif page == "pit":
		g.pit.page(left, yy)
	elif page == "mods":
		btn("Маршрут к мастерской", left, yy, 419, 62, "mods", 1)
	else:
		if page == "looks":
			portrait()
		g.events.page(page, left, yy)
	toast = label("", left, y + 640, 14, SUN, w - 56)


func gps(pos: Vector3, title: String) -> void:
	if g.club.water.riding >= 0 or g.club.rooms.inside > 0:
		toast.text = "Сначала вернись в город"
		return
	close()
	g.dash.set_pin(pos, title)
	g.jobs.toast("GPS    ·    " + title, 2.4)


func command(s: String) -> void:
	g.heist.play(1)
	if s == "abort_run" and page == "pause" and in_trial():
		close()
		g.jobs.fail("Выход из испытания")
	elif s == "dismiss":
		if from_start:
			open("main")
		else:
			close()
	elif s in ["spinL", "spinR"]:
		spin += .72 if s == "spinL" else -.72
	elif s == "back":
		if page == "pause" and in_trial():
			close()
		elif page == "gear":
			open("arsenal")
		elif page == "parking":
			open("basekit")
		elif page == "phone":
			close()
		else:
			open("main" if from_start else "phone")
	elif s.begins_with(":"):
		catalog.handler(s.substr(1))
	elif s.begins_with("!"):
		g.club.command(s.substr(1))
	elif s.begins_with("pit:"):
		g.pit.transaction(s.substr(4))
	elif s == "fleet":
		fleet_page = (fleet_page + 1) % 3
		open("cars")
	elif s == "weapons":
		open("arsenal")
	elif s == "mods":
		if g.pit.near() and not g.motor.driving and g.pit.allowed():
			g.pit.show_car(maxi(0, g.motor.selected))
		else:
			gps(g.pit.HUB, "Мастерская")
	elif s == "menu":
		open("pause")
	elif s == "start":
		close()
		g.home_base()
	elif s == "quit":
		g.shutdown()
	elif s == "voices":
		g.sound.voices = not g.sound.voices
		if not g.sound.voices:
			g.sound.phrase.stop()
		apply_settings()
		open("settings")
	elif s == "full":
		DisplayServer.window_set_mode(
			(
				DisplayServer.WINDOW_MODE_WINDOWED
				if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				else DisplayServer.WINDOW_MODE_FULLSCREEN
			)
		)
	elif s == "quality" or s.begins_with("inc") or s.begins_with("dec"):
		var delta := 10 if s.begins_with("inc") else -10
		if s == "quality":
			quality = (quality + 1) % 3
		elif s.ends_with("0"):
			volume = clampi(volume + delta, 0, 100)
		else:
			sensitivity = clampi(sensitivity + delta, 40, 180)
		apply_settings()
		open("settings")
	elif s == "more":
		group = 1 - group
		open("tasks")
	elif s.begins_with("task") and s != "tasks":
		var i := int(s.substr(4))
		if i < 11:
			gps(g.heist.sites[i].plinth.position, g.Locations.site(i + 1).name)
		elif i == 13:
			gps(g.club.rooms.DOOR, "Казино Velvet")
		else:
			gps(g.transit.DOCKS[i - 11], g.transit.LABELS[i - 11])
	elif s == "base":
		gps(g.props.counter, "Кальдера")
	elif s == "showroom":
		gps(g.pit.HUB, "Мастерская MOTORI")
	elif s == "cafe":
		gps(g.life.crowd.staff[0].m.position, "Кофейня")
	elif s.begins_with("auto"):
		var i := int(s.substr(4))
		if i == 3 and not g.motor.owned_car(i):
			toast.text = "Brisa доступна на третьем уровне"
		elif i in [6, 7, 11] and not g.motor.owned_car(i):
			catalog.picked.market = maxi(0, catalog.available_lots().find(i))
			open("market")
		elif not g.motor.owned_car(i):
			gps(
				g.motor.points[i] if i < 3 else g.pit.HUB,
				"Салон MOTORI" if i < 3 else "Мастерская MOTORI"
			)
		elif g.motor.driving:
			toast.text = "Сначала выйди из машины"
		else:
			g.motor.selected = i
			g.motor.save()
			close()
			g.jobs.toast("Выбрана " + g.motor.CARS[i] + "   ·   C   Выехать")
	elif s.begins_with("house"):
		var i := int(s.right(1))
		gps(g.motor.points[i + 3], g.motor.HOMES[i])
	elif s == "song":
		if g.life.crowd.record_owned:
			g.life.crowd.toggle_music()
			open("music")
		else:
			gps(g.life.crowd.staff[1].m.position, "VINYL")
	elif s.begins_with("@"):
		g.events.command(s)
	else:
		open(s)


func _input(e: InputEvent) -> void:
	if not g or not g.active or not e is InputEventKey or not e.pressed or e.echo:
		return
	var k: Key = e.physical_keycode
	if page != "":
		get_viewport().set_input_as_handled()
		if k == KEY_TAB or k == KEY_ESCAPE or k == KEY_M:
			if page == "pause" and in_trial() and k == KEY_M:
				return
			if not from_start and (k == KEY_TAB or (k == KEY_M and page == "map")):
				close()
			elif k == KEY_M and not from_start and not in_trial():
				open("map")
			elif page != "main":
				command("back")
		elif k == KEY_ENTER and page == "main":
			command("start")
		elif k == KEY_F11:
			command("full")
	elif g.mode == g.Mode.WALK and not g.jobs.busy() and k in [KEY_TAB, KEY_M]:
		get_viewport().set_input_as_handled()
		if in_trial():
			g.jobs.key(k)
		else:
			open("phone" if k == KEY_TAB else "map")
	elif g.mode == g.Mode.MENU and k == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		open("main")


func _process(dt: float) -> void:
	degree += dt
	catalog.tick(dt)
	if page == "pit":
		g.pit.orbit(dt)
	if page == "looks" and is_instance_valid(fitting):
		fitting.rotation.y = lerp_angle(
			fitting.rotation.y, spin + .13 * sin(degree * 1.6), minf(1., 9. * dt)
		)
	if page == "main":
		if is_instance_valid(emblem):
			emblem.position.y = logo_y + sin(degree * 1.9) * 5.
		menu_camera()


func menu_camera() -> void:
	g.cam.position = Vector3(-39.6 + sin(degree * .21) * .72, 2.08, 32.62)
	g.cam.look_at(Vector3(-35.25, 2.38, 26.43))
	g.cam.fov = 52.


var fitting: Node3D
var spin := 0.
var fleet_page := 0


func portrait() -> void:
	var bg := plate(Rect2(137, 90, 640, 717), Color("08112afa"), 47)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var studio := SubViewport.new()
	studio.own_world_3d = true
	studio.size = Vector2i(712, 760)
	studio.transparent_bg = true
	studio.msaa_3d = Viewport.MSAA_4X
	items.add_child(studio)
	var camera := Camera3D.new()
	studio.add_child(camera)
	camera.position = Vector3(0, 1.19, -3.85)
	camera.look_at(Vector3(0, .98, 0))
	camera.fov = 35.
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f6e8ff")
	env.ambient_light_energy = 1.17
	camera.environment = env
	for i in 2:
		var lamp := DirectionalLight3D.new()
		studio.add_child(lamp)
		lamp.rotation_degrees = Vector3(-36, 139 if i == 0 else -35, 0)
		lamp.light_color = Color("fff3db") if i == 0 else Color("58faff")
		lamp.light_energy = 1.12 if i == 0 else 2.4
	fitting = g.person.body.duplicate(0)
	studio.add_child(fitting)
	fitting.transform = Transform3D.IDENTITY
	fitting.show()
	art(studio.get_texture(), 158, 101, 598, 641)
	btn("‹", 187, 710, 70, 58, "spinL", 0, 29)
	btn("›", 657, 710, 70, 58, "spinR", 0, 29)
	label("Примерочная", 266, 725, 23, MILK, 380).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fitting.rotation.y = spin


func _show_title() -> void:
	var gradient := GradientTexture2D.new()
	gradient.gradient = Gradient.new()
	gradient.gradient.colors = PackedColorArray([Color("051426fb"), Color("08183100")])
	gradient.fill_from = Vector2.ZERO
	gradient.fill_to = Vector2(.67, 0)
	var shade := TextureRect.new()
	shade.texture = gradient
	items.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var px: float = root_size.x * .073
	var py: float = root_size.y * .5 - 335
	logo_y = py
	emblem = preload("res://scripts/ui/title_mark.gd").new()
	items.add_child(emblem)
	emblem.position = Vector2(px, py)
	label("К О С Т А    •    2.5", px + 4, py + 319, 17, MINT)
	label("Уровень %d   /   %s" % [g.jobs.level(), g.heist.score()], px + 4, py + 350, 21)
	btn("Войти в Кальдеру      ›", px, py + 409, 406, 72, "start", 2, 23)
	btn("Настройки", px, py + 499, 196, 55, "settings")
	btn("Выйти", px + 210, py + 499, 196, 55, "quit")
	label("ENTER    Играть", px + 4, py + 582, 16, Color("bdd9dc"))


func in_trial() -> bool:
	return g.heist.busy() or g.transit.busy()


func _show_pause(left: float, yy: float) -> void:
	if in_trial():
		label("Испытание приостановлено", left, yy + 22, 21, MINT)
		btn("Продолжить", left, yy + 91, 419, 66, "dismiss", 1)
		label("При выходе попытка будет потеряна.", left, yy + 204, 16, MILK)
		btn("Завершить попытку", left, yy + 245, 419, 60, "abort_run")
		return
	label("К О С Т А     /     2.5", left, yy + 22, 21, MINT)
	btn("Вернуться в игру", left, yy + 91, 419, 66, "dismiss", 1)
	btn("Настройки", left, yy + 177, 419, 60, "settings")
	btn("Управление", left, yy + 255, 419, 60, "help")
	label("При выходе текущая вылазка прервётся.", left, yy + 369, 16, MILK)
	btn("Выйти из игры", left, yy + 410, 419, 57, "quit", 0)


func _show_settings(left: float, yy: float) -> void:
	btn(
		"Графика     /     " + ["Низкая", "Средняя", "Высокая"][quality],
		left,
		yy,
		419,
		62,
		"quality"
	)
	for i in 2:
		label(["Звук", "Чувствительность"][i], left, yy + 87 + 113 * i, 18)
		btn("−", left, yy + 123 + 113 * i, 75, 47, "dec%d" % i)
		label(str([volume, sensitivity][i]) + " %", left + 126, yy + 134 + 113 * i, 19, MINT, 164).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn("+", left + 344, yy + 123 + 113 * i, 75, 47, "inc%d" % i)
	btn(
		"Реплики NPC    /    " + ("Вкл" if g.sound.voices else "Выкл"),
		left,
		yy + 306,
		419,
		52,
		"voices"
	)
	btn("Полный экран   /   F11", left, yy + 368, 419, 58, "full")
	btn("Управление", left, yy + 439, 419, 54, "help")


func _show_help(left: float, yy: float) -> void:
	for i in 13:
		label(
			[
				"WASD    /    Shift",
				"Мышь   /   V",
				"Пробел",
				"Ctrl",
				"E   /   Q",
				"C   /   X",
				"P",
				"G   /   Z",
				"Tab   /   M",
				"Esc",
				"F11   /   H",
				"B   /   N",
				"ЛКМ   /   R"
			][i],
			left,
			yy + 38 * i,
			16,
			MINT
		)
		label(
			[
				"Движение и бег",
				"Камера и вид",
				"Прыжок или дрифт",
				"Присесть, на бегу — подкат",
				"Действие, лифт",
				"Сесть или сменить авто",
				"Купить или войти",
				"Жест или музыка",
				"Телефон и карта",
				"Телефон, назад",
				"Экран и интерфейс",
				"Оружие, смена",
				"Огонь, перезарядка"
			][i],
			left + 161,
			yy + 38 * i,
			16
		)


func _show_cars(left: float, yy: float) -> void:
	for i in range(fleet_page * 5, mini(fleet_page * 5 + 5, g.motor.CARS.size())):
		var z: float = yy + (i % 5) * 73
		var owned: bool = g.motor.owned_car(i)
		var picked: bool = g.motor.selected == i
		var action := (
			"Выбрано"
			if picked
			else "Выбрать" if owned else "Ур. 3" if i == 3 else "%d ₽" % g.pit.cost(i)
		)
		btn("", left, z, 419, 65, "auto" + str(i), 1 if picked else 0)
		label(g.motor.CARS[i], left + 16, z + 5, 21, INK if picked else MILK)
		label(g.tuning.ADVANTAGE[i], left + 16, z + 34, 15, INK if picked else MINT)
		label(action, left + 260, z + 20, 17, INK if picked else SUN, 141).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	btn("Следующая страница     %d / 3    ›" % (fleet_page + 1), left, yy + 371, 419, 54, "fleet")
	btn("Мастерская    •    Купить и улучшить", left, yy + 446, 419, 54, "mods", 2)


func _show_music(left: float, yy: float) -> void:
	plate(Rect2(left, yy, 419, 257), Color("1b3852"))
	art(ART.icon(4), left + 125, yy + 8, 170, 170)
	label("Coastline", left + 30, yy + 180, 34)
	label("Vinyl     /     01", left + 32, yy + 225, 15, SUN)
	btn(
		(
			("Пауза" if g.life.crowd.music.playing else "Слушать")
			if g.life.crowd.record_owned
			else "Маршрут к Лео    /    180 ₽"
		),
		left,
		yy + 292,
		419,
		64,
		"song",
		1
	)


func _show_tasks(left: float, yy: float) -> void:
	for j in 7:
		var i := group * 7 + j
		if i >= 14:
			break
		var name_: String = (
			g.heist.sites[i].title
			if i < 11
			else g.transit.LABELS[i - 11] if i < 13 else "Рубин Velvet"
		)
		var money: int = (
			g.heist.sites[i].reward if i < 11 else g.transit.AMOUNT[i - 11] if i < 13 else 5900
		)
		var wait: int = g.jobs.remaining(i + 1)
		btn(
			name_ + "     /     " + ("%d с" % wait if wait else "%d ₽" % money),
			left,
			yy + 63 * j,
			419,
			53,
			"task" + str(i),
			0,
			16
		)
	btn("Далее    ›" if not group else "‹    Назад к первым", left, yy + 454, 419, 56, "more", 1)


func _show_scores(left: float, yy: float) -> void:
	label("Уровень %d" % g.jobs.level(), left, yy, 33, MINT)
	var rows := [
		"Репутация    /    %d XP" % g.jobs.xp,
		"Наличные    /    %d ₽" % g.heist.total,
		"Сейф    /    %d ₽" % g.jobs.savings,
		"Серия    /    %d" % g.jobs.streak,
		"Побеги    /    %d" % g.life.chase.resolved,
		"Аресты    /    %d" % g.life.chase.arrests,
		(
			"Коллекция    /    %d" % g.heist.profile.get_section_keys("museum").size()
			if g.heist.profile.has_section("museum")
			else "Коллекция    /    0"
		)
	]
	for i in rows.size():
		label(rows[i], left, yy + 73 + 46 * i, 19)
	btn("Достижения", left, yy + 438, 419, 57, "events", 1)
