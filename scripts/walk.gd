extends CharacterBody3D

const Hero = preload("res://scripts/tripo_actor.gd")
var body: Node3D
var yaw := 0.0
var pitch := -.17
var distance := 3.58
var jumping := false
var gliding := false
var wave := 0.
var at_lift := -1
var gallery_lobby: Vector3
var floor_idx := -1
var lifts: Array[PackedVector3Array] = []
var old_ground := Vector3(3.3, .19, -30)
var grounded_time := .0
var first_person := false
var shell := CollisionShape3D.new()
var capsule := CapsuleShape3D.new()
var stamina := 100.
var exhausted := false
var rest_delay := 0.
var breath := AudioStreamPlayer.new()
const BODY_RADIUS := .43
const BODY_HEIGHT := 1.63
const SHELL_OFFSET := .007
var protected_fall := false
var health := 100.
var down := false
var slide := 0.
var glide_dir := Vector3.ZERO
var rolling := 0.
var crouched := false
var jump_buffer := 0.
var edge := 0.
var course := false
var mantle := 0.
var hold_from: Vector3
var hold_to: Vector3
var camera_y := 0.
var hit_ground := 0.
var cooldown := 0.
var camera_reach := 3.58
var shoulder := false
var offset_distance := 0.
var fallen := false


func _ready() -> void:
	floor_constant_speed = true
	floor_snap_length = .24
	floor_max_angle = deg_to_rad(53)
	safe_margin = .012
	collision_layer = 2
	collision_mask = 1 | 16
	capsule.radius = BODY_RADIUS
	breath.stream = preload("res://assets/audio/breath.wav")
	breath.volume_db = -11.
	add_child(breath)
	capsule.height = BODY_HEIGHT
	shell.shape = capsule
	shell.position.y = BODY_HEIGHT * .5 + SHELL_OFFSET
	add_child(shell)
	body = Hero.make_avatar(Color.WHITE, true)
	add_child(body)
	position = old_ground
	hide()


func add_elevators(city: Node3D) -> void:
	var sail := city.get_node("Aurora") as Node3D
	var levels := PackedVector3Array([sail.to_global(Vector3(0, .13, -3.04))])
	for i in 12:
		levels.append(sail.to_global(Vector3(i * 3.5 / 12, 5.75 + i * 1.94, -1.23)))
	lifts.append(levels)
	var twin := city.get_node("Puente") as Node3D
	gallery_lobby = twin.to_global(Vector3(0, .15, 1.34))
	for s in [-1, 1]:
		levels = PackedVector3Array([twin.to_global(Vector3(s * 10, .15, -.57))])
		for i in 7:
			levels.append(twin.to_global(Vector3(s * 10, 4.96 + i * 18.3 / 7, -.57)))
		lifts.append(levels)
	var tier := city.get_node("Terrazas") as Node3D
	levels = PackedVector3Array()
	for height in [.16, 2.46, 4.76, 7.05, 9.73, 11.93, 14.13, 16.72, 19.09]:
		levels.append(tier.to_global(Vector3(0, height, -.36)))
	lifts.append(levels)
	for tower_name in ["Sol", "Riva"]:
		var tower := city.get_node(tower_name) as Node3D
		levels = PackedVector3Array([tower.to_global(Vector3(0, .17, -4.35))])
		for i in 15 if tower_name == "Sol" else 12:
			levels.append(tower.to_global(Vector3(0, 5.59 + i * 2.7, -1.35)))
		lifts.append(levels)


func turn(motion: Vector2) -> void:
	yaw -= motion.x * .0031
	pitch = clampf(pitch - motion.y * .0027, -.85, .94)


func spawn(p: Vector3, a: float) -> void:
	position = p
	fallen = false
	body.rotation.x = 0.
	body.position = Vector3.ZERO
	camera_y = 1.36
	camera_reach = distance
	offset_distance = 0.
	down = false
	crouch(false)
	edge = 0.
	slide = 0.
	mantle = 0.
	rolling = 0.
	cooldown = 0.
	jump_buffer = 0.
	old_ground = p
	velocity = Vector3.ZERO
	jumping = false
	grounded_time = 0.
	yaw = a
	pitch = -.17
	body.rotation.y = yaw
	first_person = false
	show()
	find_lift()


func find_lift() -> void:
	at_lift = -1
	floor_idx = -1
	for j in lifts.size():
		for i in lifts[j].size():
			var d := position - lifts[j][i]
			if absf(d.y) < .8 and Vector2(d.x, d.z).length() < 1.84:
				at_lift = j
				floor_idx = i
				return


func near_gallery() -> bool:
	return position.distance_to(gallery_lobby) < 1.55


func lift(step: int) -> void:
	find_lift()
	if step == 1 and near_gallery():
		spawn(lifts[2][5], PI * .5 - deg_to_rad(8))
		return
	if at_lift < 0:
		return
	var dest := lifts[at_lift][posmod(floor_idx + step, lifts[at_lift].size())]
	spawn(dest, PI)
	first_person = true


func crouch(low: bool) -> void:
	if low == crouched:
		return
	if not low and is_inside_tree() and not course:
		if test_move(global_transform, Vector3.UP * .74):
			return
	crouched = low
	capsule.height = .89 if low else BODY_HEIGHT
	shell.position.y = capsule.height * .5 + SHELL_OFFSET


func spend(amount: float) -> void:
	stamina = maxf(0., stamina - amount)
	rest_delay = 1.5
	if stamina < .001:
		stamina = 0.
		exhausted = true
		if DisplayServer.get_name() != "headless":
			breath.play()


func begin_slide() -> void:
	if stamina < 15 or cooldown > 0. or not is_on_floor():
		return
	if Vector2(velocity.x, velocity.z).length() > 1.4:
		slide = .67
		glide_dir = Vector3(velocity.x, 0, velocity.z).normalized()
		spend(15.)
		cooldown = .88


func climb(dir: Vector3) -> bool:
	if course or stamina < 12. or dir.length() < .1:
		return false
	var space := get_world_3d().direct_space_state
	var top := position + dir * .61 + Vector3.UP * 1.63
	var hit := space.intersect_ray(
		PhysicsRayQueryParameters3D.create(top, top - Vector3.UP * 1.12, 1)
	)
	if hit.is_empty() or hit.normal.y < .8:
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = collision_mask
	query.transform = Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * .9)
	if not space.intersect_shape(query, 1).is_empty():
		return false
	if test_move(global_transform, Vector3.UP * (hit.position.y - position.y + .09)):
		return false
	var rise: float = hit.position.y - position.y + .09
	if test_move(global_transform.translated(Vector3.UP * rise), dir * .61):
		return false
	hold_from = position
	hold_to = hit.position + Vector3.UP * .04
	mantle = .43
	spend(12.)
	velocity = Vector3.ZERO
	jump_buffer = 0.
	return true


func move(delta: float, axis: Vector2, speed: float) -> void:
	if fallen:
		return
	cooldown = maxf(0., cooldown - delta)
	hit_ground = maxf(0., hit_ground - delta)
	if mantle > 0.:
		mantle = maxf(0., mantle - delta)
		var t := 1. - mantle / .43
		position = hold_from.lerp(hold_to, smoothstep(.35, 1., t))
		position.y = lerpf(hold_from.y, hold_to.y, smoothstep(0., .66, t)) + .1 * sin(t * PI)
		body.rotation.x = -.41 * sin(t * PI)
		Hero.pose_avatar(body, 1., false, 0., true, delta)
		return
	if jumping:
		jump_buffer = .135
	jumping = false
	var dir := Vector3(axis.x, 0, axis.y).rotated(Vector3.UP, yaw)
	var fast := speed > 4.5 and axis.length() > .1
	if stamina >= 25.:
		exhausted = false
	if exhausted or stamina <= 0.:
		speed = minf(speed, 3.48)
	var sprinting := fast and speed > 4.5 and not down and slide <= 0. and rolling <= 0.
	slide = maxf(0., slide - delta)
	rolling = maxf(0., rolling - delta)
	crouch(slide > 0. or down or rolling > 0.)
	if crouched:
		speed = 4.68 if slide > 0. else 2.4
	var wish := dir * speed
	var accel := 36. if is_on_floor() else 24.
	if slide > 0.:
		accel = 18.
		wish = (glide_dir + dir * .21).normalized() * lerpf(2.94, 5.92, slide / .67)
	velocity.x = move_toward(velocity.x, wish.x, delta * accel)
	velocity.z = move_toward(velocity.z, wish.z, delta * accel)
	if is_on_floor():
		edge = .107
		velocity.y = 0.
		grounded_time += delta
		if grounded_time > 1.3 and position.y > .0 and not course:
			old_ground = position + Vector3.UP * .13
			grounded_time = 0.
	else:
		velocity.y = maxf(-3.25 if gliding and not course else -23., velocity.y - 16.2 * delta)
		edge = maxf(0., edge - delta)
	if jump_buffer > 0. and not crouched and edge > 0. and stamina >= 8.:
		if climb(dir.normalized()):
			return
		spend(8.)
		velocity.y = 5.6
		edge = 0.
		jump_buffer = 0.
	jump_buffer = maxf(0., jump_buffer - delta)
	if shoulder:
		body.rotation.y = lerp_angle(body.rotation.y, yaw, minf(delta * 24., 1.))
	elif wish.length_squared() > .01:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(-wish.x, -wish.z), minf(delta * 15, 1.))
	var before := position
	var falling := velocity.y
	var walking := is_on_floor() and falling <= 0. and wish.length_squared() > .1
	move_and_slide()
	if is_on_floor() and falling < -7.6:
		rolling = .48
		hit_ground = .22
		if falling < -12. and not protected_fall:
			health = maxf(0., health - (-falling - 11.) * 6.)
	if walking and not course and (position - before).dot(wish.normalized()) < speed * delta * .24:
		step_up(wish.normalized(), delta * speed)
	if sprinting and not crouched and (position - before).dot(dir.normalized()) > delta * .1:
		spend(delta * 10.)
	elif rest_delay > 0.:
		rest_delay = maxf(0., rest_delay - delta)
	else:
		stamina = minf(100., stamina + delta * (12. if axis.length() > .1 else 20.))
	if position.y < -.78 and not course:
		position = old_ground
		velocity = Vector3.ZERO
	wave = maxf(wave - delta, 0)
	var angle: float = TAU * (1. - rolling / .48) if rolling > 0. else 0.
	body.rotation.x = -angle
	body.position = (
		Vector3(0, .63 * (1. - cos(angle)), 0)
		+ Vector3.BACK.rotated(Vector3.UP, body.rotation.y) * .63 * sin(angle)
	)
	Hero.pose_avatar(
		body,
		Vector2(velocity.x, velocity.z).length(),
		crouched,
		wave,
		not is_on_floor(),
		delta,
		slide
	)
	find_lift()


func aim(camera: Camera3D) -> void:
	camera.rotation = Vector3(pitch, yaw, 0)
	var target_y := .78 if crouched else 1.51 if first_person else 1.36
	camera_y = lerpf(camera_y, target_y, .24)
	var pivot := position + Vector3.UP * camera_y
	var axis := camera.global_basis.z
	var reach := distance
	offset_distance = lerpf(offset_distance, 1.31 if shoulder and not first_person else 0., .26)
	if not first_person and offset_distance > .01:
		var side := camera.global_basis.x
		var check := PhysicsRayQueryParameters3D.create(
			pivot, pivot + side * offset_distance, 1 | 4 | 8 | 16 | 32
		)
		var edge_hit := get_world_3d().direct_space_state.intersect_ray(check)
		if edge_hit:
			offset_distance = maxf(0., pivot.distance_to(edge_hit.position) - .22)
		pivot += side * offset_distance + Vector3.UP * .21 * offset_distance
		reach = minf(reach, 2.95)
	if not first_person:
		for i in [-1, 0, 1]:
			var begin: Vector3 = pivot + camera.global_basis.x * i * .13
			var request := PhysicsRayQueryParameters3D.create(
				begin, begin + axis * reach, 1 | 4 | 8 | 16 | 32
			)
			request.hit_back_faces = true
			request.hit_from_inside = true
			var hit := get_world_3d().direct_space_state.intersect_ray(request)
			if not hit.is_empty():
				reach = minf(reach, maxf(0., begin.distance_to(hit.position) - .19))
		# A low roof may cover the player below the normal camera ray.
		if not course and not crouched and reach > 0.:
			var at_ := pivot - Vector3.UP * .49
			var ray := PhysicsRayQueryParameters3D.create(at_, at_ + axis * reach, 1 | 4 | 8 | 32)
			ray.hit_from_inside = true
			var obstruction := get_world_3d().direct_space_state.intersect_ray(ray)
			if obstruction:
				reach = minf(reach, maxf(0., at_.distance_to(obstruction.position) - .27))
	camera_reach = minf(reach, lerpf(camera_reach, reach, .15))
	reach = camera_reach
	# Hide the backpack when a wall forces the camera against the player.
	var tight := 1.62 if body.visible else 1.78
	var close := first_person or reach < 1.1 or (reach < tight and distance > 1.8 and not shoulder)
	camera.position = pivot if close else pivot + axis * reach
	body.visible = not close


# A capsule can catch the outer edge where a ramp meets a level floor.
# Move only onto a walkable surface within the height of a single step.
func step_up(direction: Vector3, stride: float) -> void:
	var up := Vector3.UP * .234
	var forward := direction * maxf(stride, .058)
	if test_move(global_transform, up):
		return
	var raised := global_transform.translated(up)
	if test_move(raised, forward):
		return
	var hit := KinematicCollision3D.new()
	if not test_move(raised.translated(forward), -up * 1.1, hit):
		return
	var rise := up.y + hit.get_travel().y
	if rise <= .006 or hit.get_normal().dot(Vector3.UP) < cos(floor_max_angle):
		return
	position += forward + Vector3.UP * (rise + .002)
	velocity.y = 0.0
	apply_floor_snap()
