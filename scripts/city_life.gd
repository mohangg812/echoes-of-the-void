extends Node3D
var streets := preload("res://scripts/streets.gd").new()
var actors := preload("res://scripts/performers.gd").new()
var crowd := preload("res://scripts/citizens.gd").new()
var cars := preload("res://scripts/traffic.gd").new()
var chase := preload("res://scripts/pursuit.gd").new()
var game
var time := 0.
var status := Label.new()
var gauge := ProgressBar.new()
var callout := Label.new()
var demo := false


func setup(world) -> void:
	game = world
	streets.setup()
	actors.setup(self, game.light)
	cars.setup(game, actors, streets)
	crowd.setup(game, actors, streets, cars)
	chase.setup(game, actors, streets, crowd, cars)
	for item in [status, callout]:
		game.hud.add_child(item)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_theme_font_override("font", preload("res://assets/GolosText.ttf"))
		item.add_theme_font_size_override("font_size", 19)
		item.add_theme_color_override("font_color", Color("fff1d2" if item == status else "7effd3"))
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color("0c1428e6")
		plate.set_corner_radius_all(7)
		plate.content_margin_left = 15
		plate.content_margin_right = 15
		plate.content_margin_top = 8
		plate.content_margin_bottom = 10
		item.add_theme_stylebox_override("normal", plate)
		item.hide()
	game.hud.add_child(gauge)
	gauge.min_value = 0.
	gauge.max_value = 1.
	gauge.step = .002
	gauge.show_percentage = false
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in ["background", "fill"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("343645" if part == "background" else "ef6759")
		box.set_corner_radius_all(3)
		gauge.add_theme_stylebox_override(part, box)
	gauge.hide()
	print(
		"COSTA • ",
		crowd.residents.size(),
		" residents, ",
		crowd.staff.size(),
		" shop staff, ",
		crowd.sentries.size(),
		" guards, ",
		cars.cars.size(),
		" street vehicles"
	)


func _exit_tree() -> void:
	actors.close()


func step(dt: float, walking: bool) -> void:
	time += dt
	var occupied: bool = game.heist.busy() or game.transit.busy()
	crowd.step(dt, time, walking, game.wanted.level > 0)
	cars.step(dt, time, walking)
	chase.step(dt, time, walking, occupied)
	refresh(walking)


func refresh(walking: bool) -> void:
	var msg := chase.info()
	status.visible = (
		walking and not msg.is_empty() and not game.heist.busy() and not game.transit.busy()
	)
	gauge.visible = status.visible and chase.on
	callout.visible = walking and crowd.delivery
	if status.visible:
		status.text = msg
		status.reset_size()
		status.position = Vector2(32, 100)
		if gauge.visible:
			var escaping := chase.unseen > .26 and chase.close < .001
			var box := gauge.get_theme_stylebox("fill") as StyleBoxFlat
			box.bg_color = Color(
				"77f1cf" if escaping else "ff6957" if chase.close > .0 else "ffbc59"
			)
			gauge.value = (
				chase.unseen / chase.break_time()
				if escaping
				else chase.close if chase.close > 0 else chase.grace / 3.45
			)
			gauge.size = Vector2(status.size.x, 5)
			gauge.position = Vector2(32, 100 + status.size.y - 4)
	if callout.visible:
		var d: Vector3 = crowd.staff[6].m.position - game.person.position
		var k: Vector3 = game.cam.global_basis.inverse() * d
		var side := roundi(atan2(k.x, -k.z) * 4. / PI)
		var arrow: String = ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"][posmod(side, 8)]
		callout.text = (
			"Кофе на вокзал   %s   %d м   ·   %d с"
			% [arrow, ceili(d.length()), ceili(crowd.time_left)]
		)
		callout.position = Vector2(32, get_viewport().get_visible_rect().size.y - 135)


func sprint() -> float:
	return 7.37 if crowd.boost > 0. and not game.heist.busy() and not game.transit.busy() else 6.14


func end_practice() -> void:
	if demo:
		demo = false
		chase.reset()
		game.wanted.reset()
	status.hide()
	gauge.hide()
	callout.hide()
