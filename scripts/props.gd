extends RefCounted
var kit: Node3D
var world
var pack: Node3D
var broker: Dictionary
var clock := 0.
var counter := Vector3(-108.25, .1, 7.44)
var vault := Vector3(-98.2, .1, 7.27)
var parking: Array[StaticBody3D] = []
var display_cars: Array[Node3D] = []
var room: Node3D
var decor: Array[Node3D] = []
var tv: Node3D
var cell: Node3D
var station: Node3D


func setup(g) -> void:
	world = g
	kit = (load("res://assets/caldera.glb") as PackedScene).instantiate()
	var decks: Node3D = (load("res://assets/roofline.glb") as PackedScene).instantiate()
	for part in decks.get_children():
		kit.add_child(part.duplicate())
	decks.free()
	for node: MeshInstance3D in kit.find_children("*", "MeshInstance3D", true, false):
		var kind := String(node.name).get_slice("_", 0)
		if g.light.materials.has(kind):
			node.material_override = g.light.materials[kind]
	var bonus := Node3D.new()
	g.motor.car.add_child(bonus)
	bonus.hide()
	var chassis := make("Brisa", bonus, Vector3.ZERO)
	for wheel in 4:
		make(
			"BrisaRim",
			bonus,
			Vector3(.885 if wheel % 2 == 0 else -.885, .355, -1.31 if wheel < 2 else 1.31)
		)
	make("BrisaSeats", chassis, Vector3.ZERO)
	g.motor.garage.append(bonus)
	cell = make("StationCell", g, Vector3(-35, 110, 69.3))
	cell.hide()
	station = make("Station", g, Vector3(-35, 0, 69.3))
	for node: MeshInstance3D in station.find_children("Hull*", "MeshInstance3D", true, false):
		node.hide()
		node.create_trimesh_collision()
	for x in range(-80, -59):
		for z in range(131, 146):
			g.life.streets.foot.set_point_solid(g.life.streets.cell_at(Vector3(x * .5, 0, z * .5)))
	pack = make("RunnerPack", g.person.body, Vector3(0, 1.02, .37))
	pack.hide()
	make("Counter", g, counter)
	make("SafeV", g, vault)
	room = make("Room", g, Vector3(-106.43, .09, 13.43))
	room.rotation.y = PI
	tv = make("TVset", g, Vector3(-90.74, .095, -1.7))
	tv.rotation.y = -PI * .5
	furniture(g, tv.position + Vector3.UP * 1.1, Vector3(.6, 2.2, 3.06))
	for side in [-1, 1]:
		for offset in [6.24, 9.76]:
			furniture(g, Vector3(-103. + side * offset, 1.81, 5.08), Vector3(.4, 3.4, .42))
	furniture(g, room.position + Vector3.UP * .38, Vector3(3.21, .76, 2.1))
	furniture(g, counter + Vector3.UP * .59, Vector3(3.76, 1.18, .98))
	furniture(g, vault + Vector3.UP * .92, Vector3(1.44, 1.84, .93))
	broker = g.life.actors.actor(7, counter + Vector3.FORWARD * .94)
	var marker = caption("СКУПЩИК", counter + Vector3(0, 2.4, -.92))
	caption("СЕЙФ", vault + Vector3.UP * 2.35)
	caption("КАРТА  •  M", Vector3(-103, 2.87, 4))
	# The miniature skyline above the round table only blocks the camera.
	var console := StaticBody3D.new()
	var guard := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.height = 1.77
	cylinder.radius = 2.27
	guard.shape = cylinder
	console.collision_layer = 32
	console.collision_mask = 0
	console.position = Vector3(-103, 1.9, 4)
	console.add_child(guard)
	g.add_child(console)
	for j in 4:
		var clone: Node3D = g.motor.garage[j].duplicate()
		g.add_child(clone)
		clone.position = Vector3([-111., -95., -94.2, -111.45][j], .1, [7., 7., 12.23, 12.12][j])
		clone.rotation.y = PI
		clone.visible = g.motor.owned_car(j)
		var parked := furniture(g, clone.position + Vector3.UP * .6, Vector3(1.86, 1.2, 4.12))
		parked.collision_layer = 1 if clone.visible else 0
		parking.append(parked)
		display_cars.append(clone)
	for k in 6:
		var node := make("Orb", g, Vector3(-105.75 + k * 1.1, 2.25, -6.32))
		node.hide()
		decor.append(node)


func furniture(g, center: Vector3, dimensions: Vector3) -> StaticBody3D:
	var support := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = dimensions
	shape.shape = block
	support.add_child(shape)
	g.add_child(support)
	support.position = center
	return support


func make(id: String, holder: Node, at: Vector3) -> Node3D:
	var node: Node3D = kit.get_node(id).duplicate()
	holder.add_child(node)
	node.position = at
	return node


func caption(msg: String, at: Vector3) -> Label3D:
	var l := Label3D.new()
	l.font = preload("res://assets/GolosText.ttf")
	l.font_size = 42
	l.outline_size = 13
	l.pixel_size = .0047
	l.text = msg
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Color("82ffdf")
	l.visibility_range_end = 12.
	world.add_child(l)
	l.position = at
	return l


func arrow(parent: Node3D, pos: Vector3, yaw: float) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = pos
	node.rotation.y = yaw
	for side in [-1, 1]:
		var strip := MeshInstance3D.new()
		var box := BoxMesh.new()
		# Separate both faces where the arms of the chevron overlap.
		box.size = Vector3(.93, .04 if side < 0 else .032, .16)
		strip.mesh = box
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("76ffd1")
		strip.material_override = mat
		strip.rotation.y = -.63 * side
		strip.position.x = side * .355
		node.add_child(strip)
	return node


func step(dt: float) -> void:
	clock += dt
	pack.visible = not world.jobs.bag.is_empty() or world.heist.busy() or world.transit.bag
	if world.person.position.x > -77.:
		return
	for j in 4:
		display_cars[j].visible = world.motor.owned_car(world.club.slots[j])
		parking[j].collision_layer = 1 if display_cars[j].visible else 0
	for j in 6:
		decor[j].visible = world.jobs.level() > j + 1
		decor[j].position.y = 2.24 + .14 * sin(clock * 1.7 + j)
	world.life.actors.face(broker, world.person.position, dt)
	world.life.actors.animate(broker, dt, clock, world.cam)


func close() -> void:
	if is_instance_valid(kit):
		kit.free()
