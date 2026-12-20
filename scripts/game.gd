extends Node3D
const Light = preload("res://scripts/lighting.gd")
const Walk = preload("res://scripts/walk.gd")
enum Mode { MENU, WALK }
var mode := Mode.MENU
var person := Walk.new()
var heist := preload("res://scripts/heist.gd").new()
const Locations = preload("res://scripts/world/locations.gd")
var actions := preload("res://scripts/input/action_chain.gd").new()
var motor := preload("res://scripts/motor.gd").new()
var transit := preload("res://scripts/transit.gd").new()
var wanted := preload("res://scripts/wanted.gd").new()
var life := preload("res://scripts/city_life.gd").new()
var phone := preload("res://scripts/phone.gd").new()
var events := preload("res://scripts/events.gd").new()
var rivals := preload("res://scripts/carmine.gd").new()
var estate := preload("res://scripts/property_manager.gd").new()
var club := preload("res://scripts/clubs.gd").new()
var impact := preload("res://scripts/impact.gd").new()
var pit := preload("res://scripts/pit.gd").new()
var island := preload("res://scripts/island.gd").new()
var sound := preload("res://scripts/soundscape.gd").new()
var routine := preload("res://scripts/routine.gd").new()
var dash := preload("res://scripts/dashboard.gd").new()
var tuning := preload("res://scripts/garage.gd").new()
var props := preload("res://scripts/props.gd").new()
var jobs := preload("res://scripts/contracts.gd").new()
var closing := false
var hud := CanvasLayer.new()
var save_warning := Label.new()

var boat: Node3D
var seconds := 0.

var active := false
var use_profile := not OS.get_cmdline_user_args().has("--no-save")
var light := Light.new()
var cam := Camera3D.new()
var city: Node3D


func _exit_tree() -> void:
	props.close()


func enter_menu() -> void:
	rivals.clear()
	club.cancel()
	life.end_practice()
	transit.abort()
	motor.cancel()
	heist.abort()
	mode = Mode.MENU
	person.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	light.sun.directional_shadow_max_distance = 360.


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
		shutdown()


func shutdown(code := 0) -> void:
	if closing:
		return
	closing = true
	active = false
	for audio in (
		find_children("*", "AudioStreamPlayer", true, false)
		+ find_children("*", "AudioStreamPlayer3D", true, false)
	):
		audio.stop()
	# Allow the audio server to discard buffered streams even with a fixed simulation clock.
	var until := Time.get_ticks_msec() + 120
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
	get_tree().quit(code)


func _ready() -> void:
	get_tree().auto_accept_quit = false
	_load_city()
	_setup_systems()
	_connect_services()
	_start_session()


func _load_city() -> void:
	city = (load("res://assets/bay.glb") as PackedScene).instantiate()
	add_child(city)
	add_child(pit)
	pit.install(self)
	add_child(light)
	light.configure(city)
	cam.far = 1240.
	cam.near = .08
	add_child(cam)
	cam.current = true
	boat = city.get_node("Marina")
	add_child(person)
	person.add_elevators(city)


func _setup_systems() -> void:
	add_child(heist)
	heist.setup(city, person, use_profile)
	transit.setup(city, person, heist)
	transit.looted.connect(wanted.alert)
	add_child(motor)
	motor.setup(city, person, heist, cam)
	enter_menu()
	print(
		"COSTA • ",
		city.get_child_count(),
		" groups / ",
		light.materials.keys(),
		" / ",
		light.lamps.size(),
		" lights"
	)
	add_child(hud)
	hud.add_child(wanted)
	add_child(life)
	life.setup(self)
	props.setup(self)
	pit.setup()
	add_child(jobs)
	jobs.setup(self)
	heist.jobs = jobs
	add_child(tuning)
	tuning.setup(self)
	motor.tuning = tuning
	hud.add_child(dash)
	dash.setup(self)
	add_child(phone)
	phone.setup(self)
	dash.phone = phone
	add_child(sound)
	sound.setup(self)
	add_child(island)
	island.setup(self)
	add_child(routine)
	routine.setup(self)
	island.set_clock(0)
	add_child(events)
	events.setup(self)
	add_child(impact)
	impact.setup(self)
	add_child(club)
	club.setup(self)
	add_child(estate)
	estate.setup(self)
	add_child(rivals)
	rivals.setup(self)


func _connect_services() -> void:
	actions.register([estate.key, club.key, rivals.key, jobs.key, pit.key, events.key])
	heist.repository.before_save.connect(jobs.write_profile)
	heist.repository.before_save.connect(motor.write_profile)
	var alerts := CanvasLayer.new()
	alerts.layer = 100
	add_child(alerts)
	alerts.add_child(save_warning)
	save_warning.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	save_warning.grow_horizontal = Control.GROW_DIRECTION_BOTH
	save_warning.position.y = 92.
	save_warning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	save_warning.add_theme_color_override("font_color", Color("ffbf75"))
	save_warning.add_theme_constant_override("outline_size", 6)
	save_warning.hide()
	heist.repository.failed.connect(_on_save_error)
	heist.repository.saved.connect(save_warning.hide)
	if heist.repository.read_error() != OK:
		_on_save_error(heist.repository.read_error())


func _start_session() -> void:
	# The first journey starts at the tunnel, then stops at Costa and runs to the cargo quay.
	transit.rail.cycle = 41.
	transit.rail.place(18.81)
	active = true
	if not use_profile:
		home_base()
	else:
		phone.open("main")


func _on_save_error(error: Error) -> void:
	if heist.repository.read_error() != OK:
		save_warning.text = "Не удалось загрузить профиль. Запись отключена, исходный файл не изменён."
	else:
		save_warning.text = "Прогресс не сохранён • " + error_string(error)
	save_warning.show()


func home_base() -> void:
	enter_menu()
	mode = Mode.WALK
	cam.fov = 65.
	light.sun.directional_shadow_max_distance = 93.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	person.spawn(Locations.BASE, 0.)
	person.health = 100.
	impact.calm = 7.
	person.stamina = 100.
	person.aim(cam)


func clear_spawn(at: Vector3, yaw: float) -> Vector3:
	var capsule := CapsuleShape3D.new()
	capsule.radius = Walk.BODY_RADIUS
	capsule.height = 1.64
	var check := PhysicsShapeQueryParameters3D.new()
	check.collision_mask = 4 | 8
	check.shape = capsule
	check.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * .85)
	if not get_world_3d().direct_space_state.intersect_shape(check, 1).is_empty():
		for heading in [0., PI, PI * .5, -PI * .5]:
			var dir := Vector3.FORWARD.rotated(Vector3.UP, yaw + heading)
			for k in range(1, 9):
				var probe := at + dir * .52 * k
				var ground: Dictionary = motor.ray(
					probe + Vector3.UP * .39, probe - Vector3.UP * .66
				)
				if ground.is_empty() or absf(ground.position.y - at.y) > .39:
					continue
				var spot: Vector3 = ground.position + Vector3.UP * .08
				if not motor.free_at(Transform3D(Basis.IDENTITY, spot + Vector3.UP * .82), capsule):
					continue
				check.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * .82)
				if not get_world_3d().direct_space_state.intersect_shape(check, 1).is_empty():
					continue
				return spot
	return at


func _unhandled_input(e: InputEvent) -> void:
	if not active or phone.page != "" or mode != Mode.WALK:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		_handle_key(e.physical_keycode)
	if e is InputEventMouseButton:
		_handle_mouse_button(e)
	if e is InputEventMouseMotion:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		if mode == Mode.WALK:
			if club.water.riding >= 0:
				club.water.pan -= e.relative.x * .004
				club.water.tilt = clampf(club.water.tilt + e.relative.y * .012, -1.7, 4.2)
			elif motor.driving:
				motor.orbit(e.relative * phone.sensitivity * .01)
			else:
				person.turn(e.relative * phone.sensitivity * .01)


func pressed(k: Key) -> float:
	return float(Input.is_physical_key_pressed(k))


func _physics_process(delta: float) -> void:
	if not active:
		return
	if phone.page in ["", "main"]:
		island.step(delta)
		events.step(delta)
		sound.step(delta)
	if phone.page != "":
		if phone.page == "main":
			routine.step(delta)
			transit.advance(delta, false)
			life.step(delta, false)
		return
	if jobs.step(delta):
		return
	var axis := (
		Vector2(pressed(KEY_D) - pressed(KEY_A), pressed(KEY_S) - pressed(KEY_W)).limit_length(1.)
	)
	var fast := Input.is_key_pressed(KEY_SHIFT)
	transit.advance(delta, mode == Mode.WALK and not motor.driving and not jobs.busy())
	if person.health <= 0. and not jobs.busy():
		jobs.fail("Столкновение с поездом")
		return
	life.step(delta, mode == Mode.WALK)
	if jobs.busy():
		return
	routine.step(delta)
	impact.step(delta)
	club.step(delta)
	estate.recover()
	rivals.step(delta)
	if jobs.busy():
		return
	if mode == Mode.WALK:
		if club.water.riding >= 0:
			club.water.sail(delta, axis)
			return
		if motor.step(delta, axis):
			return
		if transit.paused:
			axis = Vector2.ZERO
		if heist.busy() and heist.held:
			axis = Vector2.ZERO
			person.jumping = false
		person.down = pressed(KEY_CTRL) > 0. or Input.is_key_pressed(KEY_CTRL)
		person.move(delta, axis, 3.55 if heist.busy() else (life.sprint() if fast else 3.48))
		transit.finish_step()
		heist.advance(delta)
		person.aim(cam)
		rivals.present()


func _process(delta: float) -> void:
	if not active:
		return
	seconds += delta
	boat.position.y = -.47 + .086 * sin(seconds * 1.35)
	boat.rotation.z = .022 * sin(seconds * .97)


func current_tip() -> String:
	var room_tip := estate.tip()
	if room_tip != "":
		return room_tip
	var local_tip := club.tip()
	if local_tip != "":
		return local_tip
	var work_tip := jobs.tip()
	if not work_tip.is_empty():
		return work_tip
	if not jobs.bag.is_empty():
		return (
			"Кальдера    ·    %d м до скупщика" % ceili(person.position.distance_to(props.counter))
		)
	if not motor.driving and pit.near() and pit.allowed():
		return "E    Мастерская MOTORI    •    Машины и тюнинг"
	if motor.driving:
		if life.crowd.message_time > 0.:
			return life.crowd.tip()
		return motor.tip()
	if not transit.busy() and not heist.busy() and heist.nearby().is_empty():
		if life.crowd.delivery and life.crowd.best == 6:
			return life.crowd.tip()
		if life.crowd.message_time > 0.:
			return life.crowd.tip()
		if life.crowd.best >= 0 and transit._near() < 0:
			return life.crowd.tip()
	var t := transit.tip()
	if not t.is_empty():
		return t
	if (life.chase.on or life.crowd.delivery) and motor.note_time <= 0. and not heist.busy():
		if (
			heist.message_time > 0.
			or not heist.nearby().is_empty()
			or person.at_lift >= 0
			or person.near_gallery()
		):
			return heist.tip()
		return ""
	t = motor.tip()
	if not t.is_empty():
		return t
	if person.position.distance_to(Vector3(-103, 1, 4)) < 14.:
		return "Кальдера    •    E   Карта у макета    /    Tab   Телефон"
	return heist.tip()


func current_title() -> String:
	return transit.title() if transit.busy() else heist.title()


func _handle_key(key: Key) -> void:
	if jobs.busy():
		return
	if key == KEY_F11:
		phone.command("full")
		return
	if key == KEY_H:
		hud.visible = not hud.visible
		return
	if (
		key == KEY_ESCAPE
		and not heist.busy()
		and not transit.busy()
		and club.rooms.inside == 0
		and club.water.riding < 0
	):
		phone.open("phone")
		return
	if key == KEY_R and rivals.active and motor.driving:
		return
	if actions.handle(key):
		return
	if key == KEY_CTRL and not motor.driving:
		if person.course or Input.is_key_pressed(KEY_SHIFT) or pressed(KEY_SHIFT) > 0.:
			person.begin_slide()
		return
	if key == KEY_Z:
		life.crowd.toggle_music()
		return
	if not transit.busy() and motor.key(key):
		return
	if transit.busy() and key not in [KEY_SPACE, KEY_E, KEY_V]:
		return
	if heist.busy() and key not in [KEY_SPACE, KEY_V]:
		return
	if key == KEY_SPACE:
		person.jumping = true
	elif key == KEY_V:
		person.first_person = not person.first_person
	elif key == KEY_G:
		person.wave = 1.6
	elif key == KEY_E:
		if life.crowd.best == 6 and life.crowd.delivery:
			life.crowd.interact()
		elif transit.interact():
			return
		elif heist.interact():
			wanted.alert(int(heist.run.reward))
			hud.show()
		elif not life.crowd.interact():
			person.lift(1)
	elif key == KEY_Q:
		person.lift(-1)
		if person.at_lift == 0 and person.floor_idx == 12:
			person.yaw = -PI * .5 + deg_to_rad(1)


func _handle_mouse_button(e: InputEventMouseButton) -> void:
	if e.button_index == MOUSE_BUTTON_LEFT:
		rivals.trigger(e.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
		if e.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var amount: float = -1. if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.
		person.distance = clampf(person.distance + .37 * amount, .89, 4.35)
