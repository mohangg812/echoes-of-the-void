extends Node3D
const FINISH := [
	Color("f23f49"), Color("45e8d0"), Color("fed478"), Color("8057ef"), Color("22273a")
]
const ADVANTAGE := [
	"Резкий старт",
	"Точное руление",
	"Разгон после поворота",
	"Лёгкий родстер",
	"Разгон на прямой",
	"Устойчивость при ударе",
	"Рекордная скорость",
	"Крепкая рама",
	"Лёгкий мотоцикл",
	"Держит занос",
	"Прочный кузов",
	"Самый быстрый"
]
var g
var m
var hp := [100., 100., 100., 100., 100., 100., 100., 100., 100., 100., 100., 100.]
var interiors := []
var driver: Node3D
var sitting_pos: Vector3
var lights: Array = []
var stop: Array = []
var smokes: Array = []
var suspension := 0.
var bounce := 0.
var slip := 0.
var drift := 0.
var drift_length := 0.
var drift_record := 0.
var coast := 0.
var scars: Array = []
var meter := 0.
var handbrake := false
var cooldown := 0.
var opts := []
var materials := []
var wings := []
var neon := []
var brake_power := 0.
var shock := 0.
var rpm := 900.
var gear := 1
var sound_pitch := 1.
var trace_wait := 0.
var last_marks: Array = []
var rain := 0.
var marks: Node3D
var mat := StandardMaterial3D.new()


func aim_bone(rig: Skeleton3D, id: int, end: int, dir: Vector3) -> void:
	var t := rig.get_bone_global_pose(id)
	var between: Vector3 = rig.get_bone_global_pose(end).origin - t.origin
	t.basis = Basis(Quaternion(between.normalized(), dir.normalized())) * t.basis
	rig.set_bone_global_pose(id, t)


func setup(game) -> void:
	g = game
	m = g.motor
	driver = preload("res://scripts/tripo_actor.gd").make_avatar(Color.WHITE, true)
	m.car.add_child(driver)
	driver.hide()
	var sitting: AnimationPlayer = driver.get_meta("motion")
	sitting.stop()
	var rig: Skeleton3D = driver.find_children("*", "Skeleton3D", true, false)[0]
	rig.reset_bone_poses()
	driver.scale = Vector3.ONE * .715
	var pelvis: Vector3 = driver.get_meta("model").transform * rig.get_bone_global_rest(0).origin
	driver.position = Vector3(-.385, .805, .23) - pelvis * .715
	sitting_pos = driver.position
	for id in [1, 6]:
		aim_bone(rig, id, id + 1, Vector3(.1 if id == 1 else -.1, -.31, 1.))
		aim_bone(rig, id + 1, id + 2, Vector3(0, -1., .22))
	for id in [15, 42]:
		var sign_: float = 1. if id == 15 else -1.
		aim_bone(rig, id, id + 1, Vector3(.17 * sign_, -.96, .28))
		aim_bone(rig, id + 1, id + 2, Vector3(-.26 * sign_, -.16, 1.))

	marks = Node3D.new()
	g.add_child(marks)
	mat.albedo_color = Color("212331")
	var code := Shader.new()
	code.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec3 paint:source_color;
uniform bool recolor;
uniform float health=1.;
varying vec3 surface;
void vertex(){
 surface=VERTEX;
 float dent=(1.-health)*smoothstep(1.63,2.22,abs(VERTEX.z));
 VERTEX.z*=1.-dent*.074*(.68+.32*cos(VERTEX.x*6.));
}
void fragment(){
 vec3 col=COLOR.rgb;
 float peak=max(col.r,max(col.g,col.b));
 ALBEDO=recolor&&peak>.115?paint*(.48+.65*peak):col;
 if (health < .96 && abs(surface.z) > 1.68) {
    vec2 patch=vec2(surface.x+.27*surface.z,surface.y-.52);
    float wear=1.-health;
    float scuff=1.-smoothstep(.05,.13+.48*wear,length(patch*vec2(.78,2.6)));
    float grain=fract(sin(dot(floor(patch*vec2(54.,128.)),vec2(12.99,76.21)))*1152.63);
    ALBEDO=mix(ALBEDO,vec3(.09,.085,.10),scuff*wear*(.55+.45*grain));
 }
 ROUGHNESS=.29; METALLIC=.28;
}"""
	for i in m.garage.size():
		var visual: Node3D = m.garage[i]
		var config: Array = g.heist.profile.get_value("custom", str(i), [-1, false, false, false])
		if config.size() == 4:
			config.append(false)
		opts.append(config)
		hp[i] = clampf(g.heist.profile.get_value("condition", str(i), 100.), 0., 100.)
		var cloth := ShaderMaterial.new()
		cloth.shader = code
		cloth.set_shader_parameter("health", hp[i] * .01)
		materials.append(cloth)
		for node in visual.get_child(0).find_children("Crystal*", "MeshInstance3D", true, false):
			node.material_override = cloth
		var seats: Node3D = visual.get_child(0).get_node_or_null("BrisaSeats")
		if i == 8:
			seats = Node3D.new()
			visual.add_child(seats)
		if not seats:
			seats = g.props.make("BrisaSeats", visual.get_child(0), Vector3(0, .06, 0))
		interiors.append(seats)
		wings.append(g.props.make("Attachment", visual, Vector3(0, .84, 1.82)))
		var glow := OmniLight3D.new()
		glow.position.y = .23
		glow.omni_range = 3.
		glow.light_energy = 3.1
		visual.add_child(glow)
		neon.append(glow)
		refit(i)
	for s in [-1, 1]:
		var l := SpotLight3D.new()
		m.car.add_child(l)
		l.position = Vector3(s * .61, .66, -2.14)
		l.spot_angle = 28.
		l.spot_range = 22
		l.light_color = Color("ffecca")
		l.light_energy = 5.1
		l.rotation.x = -.14
		lights.append(l)
		var red := OmniLight3D.new()
		red.omni_range = 2.7
		red.light_color = Color("ff2c21")
		m.car.add_child(red)
		red.position = Vector3(s * .64, .6, 2.42)
		stop.append(red)
		var dust := CPUParticles3D.new()
		dust.amount = 22
		dust.local_coords = false
		dust.lifetime = .62
		dust.direction = Vector3(0, 1, .28)
		dust.spread = 42.
		dust.initial_velocity_min = .6
		dust.initial_velocity_max = 1.44
		dust.gravity = Vector3(0, .5, 0)
		dust.scale_amount_min = .09
		dust.scale_amount_max = .29
		dust.emitting = false
		dust.position = Vector3(s * .9, .18, 1.32)
		var ball := SphereMesh.new()
		ball.radial_segments = 6
		ball.rings = 3
		var fade := StandardMaterial3D.new()
		fade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fade.albedo_color = Color(.7, .74, .85, .18)
		ball.material = fade
		dust.mesh = ball
		m.car.add_child(dust)
		smokes.append(dust)
		last_marks.append(Vector3.ZERO)


func refit(i: int) -> void:
	var config: Array = opts[i]
	var tone: Color = FINISH[posmod(int(config[0]), FINISH.size())]
	materials[i].set_shader_parameter("recolor", config[0] >= 0)
	materials[i].set_shader_parameter("paint", tone)
	var upholstery := StandardMaterial3D.new()
	upholstery.albedo_color = Color("f7c37a" if config[4] else "3a2531")
	for section in interiors[i].find_children("Crystal*", "MeshInstance3D", true, false):
		section.material_override = upholstery
	wings[i].visible = config[1] and i != 8
	neon[i].light_color = tone if config[0] >= 0 else Color("35eeff")
	neon[i].visible = config[2]
	for k in 4:
		var wheel: Node3D = m.garage[i].get_child(k + 1)
		for mesh: MeshInstance3D in wheel.find_children("Crystal*", "MeshInstance3D", true, false):
			if config[3]:
				var alloy := StandardMaterial3D.new()
				alloy.metallic = .67
				alloy.roughness = .29
				alloy.albedo_color = Color("ffbc61")
				mesh.material_override = alloy
			else:
				mesh.material_override = null


func customize(action: int, index := -1) -> void:
	var i: int = m.selected if index < 0 else index
	if i < 0:
		return
	var cfg: Array = opts[i]
	if action == 0:
		cfg[0] = posmod(cfg[0] + 2, 6) - 1
	elif action == 4:
		hp[i] = 100.
		g.heist.profile.set_value("condition", str(i), hp[i])
		materials[i].set_shader_parameter("health", 1.)
	elif action == 5:
		cfg[4] = not cfg[4]
	else:
		cfg[action] = not cfg[action]
	refit(i)
	g.heist.profile.set_value("custom", str(i), cfg)
	m.save()


func reset_drive() -> void:
	cooldown = 0.
	slip = 0.
	drift = 0.
	drift_length = 0.
	coast = 0.
	bounce = 0.
	suspension = 0.
	shock = 0.
	for j in 2:
		last_marks[j] = Vector3.ZERO


func swing(dt: float, brake: bool) -> void:
	var i: int = m.parked
	handbrake = brake
	var slide: bool = brake and m.parked != 8 and m.speed > 6. and absf(m.steering) > .12
	drift = move_toward(
		drift, 1. if slide else 0., dt * (4.4 if slide else 1.64 if i == 9 else 2.45)
	)
	var wanted: float = m.steering * m.speed * (.076 + rain * .09 + .63 * drift)
	slip = lerpf(slip, wanted, 1. - exp(-dt * (9. - 5.45 * drift)))
	if absf(slip) > 2.05 and drift > .19:
		drift_length += dt * sqrt(m.speed * m.speed + slip * slip)
		coast = .83
		drift_record = maxf(drift_length, drift_record)
	else:
		coast = maxf(0., coast - dt)
		if coast <= 0.:
			drift_length = 0.
	brake_power = move_toward(brake_power, 1. if brake else 0., dt * 9.)
	cooldown = maxf(0., cooldown - dt)
	gear = clampi(1 + floori(absf(m.speed) / float(m.LIMIT[i]) * 5.), 1, 5)
	rpm = (
		1100.
		+ clampf(absf(m.speed) / float(m.LIMIT[i]) * 5. - gear + 1., 0., 1.) * 4210.
		+ gear * 247.
	)
	sound_pitch = lerpf(sound_pitch, rpm / 2700., minf(1., dt * 7.))


func hit(power: float) -> void:
	if cooldown > 0. or power < 3.6:
		return
	var i: int = m.parked
	coast = 0.
	drift_length = 0.
	drift = 0.
	hp[i] = maxf(0., hp[i] - power * (1.14 if i in [5, 7, 10] else 2.45 if i == 8 else 1.91))
	g.heist.profile.set_value("condition", str(i), hp[i])
	materials[i].set_shader_parameter("health", hp[i] * .01)
	m.save()
	cooldown = .56
	bounce = -minf(1.14, power * .071)
	shock = 1.


func present(dt: float, delta_h: float, braking: bool) -> void:
	var car: Node3D = m.car
	delta_h -= sin(m.slope) * m.speed * dt
	var shell: Node3D = m.garage[m.parked].get_child(0)
	bounce += (-suspension * 164. - bounce * 13.) * dt - clampf(delta_h * 7., -.58, .58)
	suspension = clampf(suspension + bounce * dt, -.09, .088)
	shell.position.y = suspension
	shell.rotation.x = -.038 * brake_power + .025 * shock
	shell.rotation.z = -slip * .012
	shock = maxf(0., shock - dt * 3.)
	var skid := absf(slip) > 1.6 or braking and absf(m.speed) > 6.
	trace_wait -= dt
	for j in 2:
		lights[j].position = Vector3(
			(.61 if j else -.61) if m.parked != 8 else 0.,
			.66 if m.parked != 8 else 1.04,
			-2.14 if m.parked != 8 else -.91
		)
		stop[j].position = Vector3(
			(.64 if j else -.64) if m.parked != 8 else 0.,
			.6 if m.parked != 8 else .94,
			2.42 if m.parked != 8 else .98
		)
		lights[j].visible = g.light.phase != 1
		stop[j].light_energy = 3.2 if braking else .16
		smokes[j].position = (
			Vector3(0, .19, 1.04) if m.parked == 8 else Vector3(-.9 + 1.8 * j, .18, 1.32)
		)
		smokes[j].emitting = skid and (j == 0 or m.parked != 8)
		if m.parked == 8 and j == 1:
			continue
		if not skid:
			last_marks[j] = Vector3.ZERO
			continue
		if trace_wait > 0.:
			continue
		var at: Vector3 = car.to_global(
			Vector3(0, .016, 1.03) if m.parked == 8 else Vector3(-.84 + j * 1.68, .016, 1.32)
		)
		var previous: Vector3 = last_marks[j]
		if previous != Vector3.ZERO and previous.distance_to(at) > .042:
			var stamp := MeshInstance3D.new()
			var shape := BoxMesh.new()
			shape.size = Vector3(.158, .008, at.distance_to(previous) + .06)
			stamp.mesh = shape
			stamp.material_override = mat
			marks.add_child(stamp)
			stamp.position = at.lerp(previous, .5)
			stamp.look_at(at)
			scars.append(stamp)
			if scars.size() > 114:
				scars.pop_front().queue_free()
		last_marks[j] = at
	if trace_wait <= 0.:
		trace_wait = .043
