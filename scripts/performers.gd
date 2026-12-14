extends RefCounted
var kit: Node3D
var holder: Node3D


func setup(parent: Node3D, light) -> void:
	holder = parent
	kit = (load("res://assets/company.glb") as PackedScene).instantiate()
	for node: MeshInstance3D in kit.find_children("*", "MeshInstance3D", true, false):
		var kind := String(node.name).get_slice("_", 0)
		if light.materials.has(kind):
			node.material_override = light.materials[kind]
		if "_Local" in node.name or node.get_parent().name.begins_with("Local"):
			node.visibility_range_end = 76.
			node.visibility_range_end_margin = 6.
		if kind in ["Neon", "Glow"]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func model(id: String) -> Node3D:
	var m = kit.get_node(id).duplicate()
	holder.add_child(m)
	m.position = Vector3.ZERO
	return m


func actor(index: int, spot: Vector3, sz := 1.) -> Dictionary:
	var id := "Local%d" % index
	var m := model(id)
	var joints: Array[Node3D] = [m.get_node(id + "Face")]
	for side in ["L", "R"]:
		for part in ["Thigh", "Arm"]:
			var pivot: String = id + part + side
			var limb: Node3D = m.get_node(pivot)
			joints.append(limb)
			joints.append(limb.get_node(pivot + ("Shin" if part == "Thigh" else "Elbow")))
	m.scale = Vector3.ONE * sz
	m.position = spot
	return {
		m = m,
		j = joints,
		beat = spot.x + index,
		pace = 0.,
		wave = 0.,
		speak = 0.,
		bubble = null,
		route = PackedVector3Array(),
		next = 0,
		tick = 0.,
		moving = false,
		step = 0.,
		wait = 0.,
		id = index
	}


func talk(a: Dictionary, msg: String, hold := 2.3) -> void:
	if a.bubble == null:
		var label := Label3D.new()
		label.font = preload("res://assets/GolosText.ttf")
		label.font_size = 40
		label.outline_size = 13
		label.outline_modulate = Color("111b2b")
		label.modulate = Color("fff1bf")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.pixel_size = .004
		label.no_depth_test = true
		label.position.y = 2.19
		label.visibility_range_end = 16
		a.m.add_child(label)
		a.bubble = label
	a.bubble.text = msg
	a.bubble.show()
	a.wave = 1.45
	a.speak = hold


func animate(a: Dictionary, dt: float, t: float, cam: Camera3D) -> void:
	var m: Node3D = a.m
	if a.speak > 0.:
		a.speak -= dt
		if a.speak <= 0.:
			a.bubble.hide()
	a.wave = maxf(0., a.wave - dt)
	a.step += dt
	var d := cam.position.distance_squared_to(m.position)
	if a.step < (.17 if d > 4500 else .058 if d > 450 else 0.):
		return
	dt = a.step
	a.step = 0.
	var speed: float = a.pace if a.moving else 0.
	var w := minf(speed, 1.)
	var running := clampf((speed - 1.6) * .44, 0., 1.)
	a.beat += dt * (5. + speed * 2.35) * w
	var k: float = a.beat
	var sway := sin(k) * (.54 + running * .32) * w
	m.rotation.x = running * .165
	m.rotation.z = .024 * sin(k) * w
	a.j[0].rotation = Vector3(
		.048 * sin(t * 2.3 + k * .11),
		.19 * sin(t * 1.1 + a.id) * (1. - running),
		-.032 * sin(k) * w
	)
	for i in 2:
		var j := 1 + i * 4
		var f := sway if i == 0 else -sway
		var lift := maxf(0., cos(k) * (1. if i == 0 else -1.)) * w
		a.j[j].rotation.x = -f
		a.j[j + 1].rotation.x = lift * (.54 + running * .76)
		a.j[j + 2].rotation.x = f * .82 - .08
		a.j[j + 2].rotation.z = .085 if i == 0 else -.085
		a.j[j + 3].rotation.x = -.19 - running * .98 - .05 * sin(t * 2. + k)
	if a.wave > 0.:
		a.j[7].rotation = Vector3(-.72, 0., 1.62)
		a.j[8].rotation = Vector3(-.21, 0., 1.11 + .42 * sin(t * 13.))


func face(a: Dictionary, target: Vector3, dt: float) -> void:
	var dir: Vector3 = target - a.m.position
	if dir.x * dir.x + dir.z * dir.z > .0001:
		a.m.rotation.y = lerp_angle(a.m.rotation.y, atan2(dir.x, dir.z), minf(1., dt * 11.))


func route(a: Dictionary, path: PackedVector3Array) -> void:
	a.route = path
	a.next = 0


func advance(a: Dictionary, speed: float, dt: float) -> void:
	a.moving = false
	a.pace = speed
	var travel := speed * dt
	while a.next < a.route.size() and travel > .0001:
		var target: Vector3 = a.route[a.next]
		var d: float = a.m.position.distance_to(target)
		if d > .001:
			face(a, target, dt)
			a.m.position = a.m.position.move_toward(target, travel)
			a.moving = true
		travel -= d
		if travel >= 0.:
			a.next += 1


func car(i: int) -> Dictionary:
	var id := "Car%d" % i
	var m := model(id)
	var wheels: Array[Node3D] = []
	for k in 4:
		wheels.append(m.get_node(id + "Rim%d" % k))
	return {
		m = m,
		tires = wheels,
		red = m.get_node_or_null(id + "Red"),
		blue = m.get_node_or_null(id + "Blue"),
		speed = 0.,
		dir = Vector3.BACK,
		route = PackedVector3Array(),
		next = 0,
		tick = 0.,
		pace = 0.,
		moving = false
	}


func wheels(c: Dictionary, dist: float, time: float, alarm: bool) -> void:
	for tire in c.tires:
		tire.rotation.x = fposmod(tire.rotation.x + dist / .327, TAU)
	if c.red != null:
		c.red.visible = not alarm or fmod(time, .41) < .2
		c.blue.visible = not alarm or not c.red.visible


func close() -> void:
	if is_instance_valid(kit):
		kit.free()
