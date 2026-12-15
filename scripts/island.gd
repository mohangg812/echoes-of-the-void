extends Node3D
var g
var t := 0.
var clouds: Node3D
var leaves: ShaderMaterial
var fire: Node3D
var storm: CPUParticles3D
var cinders: CPUParticles3D
var hot := OmniLight3D.new()
var birds: Array[Node3D] = []
var yachts: Node3D
var hour := 18.
var climate := 0
var next_change := 173.
var rainfall := 0.
var eruption := 0.
var sunny := 0.
var last_phase := 0
var flash := 0.
var flash_time := 0.
var outside := true
var check := 0.
var foam: ShaderMaterial
var previous_hour := -1.
const TYPES := ["Ясно", "Дождь", "Туман", "Гроза"]


func animate_mesh(mesh: MeshInstance3D, mode: int) -> ShaderMaterial:
	var fx := ShaderMaterial.new()
	fx.shader = preload("res://assets/breeze.gdshader")
	fx.set_shader_parameter("mode", mode)
	mesh.material_override = fx
	return fx


func setup(world) -> void:
	g = world
	clouds = g.city.get_node("Horizonte").find_children("Cloud*", "MeshInstance3D", true, false)[0]
	yachts = g.city.get_node("Horizonte").find_children("Stone*", "MeshInstance3D", true, false)[0]
	leaves = ShaderMaterial.new()
	leaves.shader = preload("res://assets/breeze.gdshader")
	for item: MeshInstance3D in g.city.find_children("Leaves*", "MeshInstance3D", true, false):
		item.material_override = leaves
	for item: MeshInstance3D in g.city.get_node("Caldera").find_children(
		"Stone*", "MeshInstance3D", true, false
	):
		animate_mesh(item, 1)
	for item: MeshInstance3D in g.city.find_children("Sea*", "MeshInstance3D", true, false):
		item.hide()
	var ocean: Node3D = g.props.make("CalderaSea", self, Vector3(0, -1., 0))
	ocean.get_child(0).material_override = g.light.sea
	ocean.get_child(0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var foamy: Node3D = g.props.make("CalderaFoam", self, Vector3(0, -1., 0))
	foam = g.light.sea.duplicate()
	foam.set_shader_parameter("foam", true)
	foamy.get_child(0).material_override = foam
	foamy.get_child(0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire = g.props.make("CalderaFire", self, Vector3(-103, 28.16, 4))
	animate_mesh(fire.get_child(0), 2)
	add_child(hot)
	hot.position = fire.position + Vector3.UP * 2.
	hot.light_color = Color("ff4a19")
	hot.omni_range = 17.
	hot.light_energy = 7.
	cinders = CPUParticles3D.new()
	add_child(cinders)
	cinders.position = hot.position
	cinders.amount = 115
	cinders.lifetime = 2.44
	cinders.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cinders.emission_sphere_radius = 2.45
	cinders.initial_velocity_min = 3.1
	cinders.initial_velocity_max = 9.
	cinders.gravity = Vector3(0, -8., 0)
	cinders.direction = Vector3.UP
	cinders.spread = 31.
	var chip := BoxMesh.new()
	chip.size = Vector3(.1, .15, .1)
	var lava := StandardMaterial3D.new()
	lava.albedo_color = Color("ff960c")
	lava.emission_enabled = true
	lava.emission = Color("ff4d00")
	lava.emission_energy_multiplier = 4.2
	chip.material = lava
	cinders.mesh = chip
	storm = CPUParticles3D.new()
	add_child(storm)
	storm.emitting = false
	storm.amount = 2200
	storm.lifetime = .91
	storm.direction = Vector3.DOWN
	storm.gravity = Vector3(1, -11, 0)
	storm.initial_velocity_min = 18.
	storm.initial_velocity_max = 24.
	storm.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	storm.emission_box_extents = Vector3(14, 3, 14)
	storm.local_coords = false
	storm.spread = 4.
	var drop := BoxMesh.new()
	drop.size = Vector3(.012, .33, .012)
	var water := StandardMaterial3D.new()
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(.69, .85, .98, .44)
	water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = water
	storm.mesh = drop
	storm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 12:
		var bird: Node3D = g.props.make("Wing", self, Vector3.ZERO)
		bird.scale = Vector3.ONE * (.51 + i * .015)
		birds.append(bird)


func phase_name() -> String:
	if hour < 5. or hour >= 20.:
		return "Ночь"
	if hour < 8.:
		return "Рассвет"
	if hour < 16.55:
		return "День"
	return "Закат"


func cycle_clock() -> void:
	set_clock({"Ночь": 3, "Рассвет": 1, "День": 0, "Закат": 2}[phase_name()])


func set_clock(phase: int) -> void:
	hour = [18., 12., 22., 6.][phase]
	last_phase = -1
	g.dash.hour = hour
	change_sky()


func set_weather(kind: int) -> void:
	climate = posmod(kind, 4)
	next_change = t + 151.
	g.dash.weather = TYPES[climate]
	flash_time = t + 4.4
	change_sky()


func change_sky() -> void:
	var l = g.light
	var d := smoothstep(4.5, 8., hour) * (1. - smoothstep(17., 21., hour))
	var dusk := (
		smoothstep(4.6, 6., hour) * (1. - smoothstep(6., 8.7, hour))
		+ smoothstep(16.1, 18., hour) * (1. - smoothstep(18., 20.7, hour))
	)
	var dark := .32 if climate in [1, 3] else .12 if climate == 2 else 0.
	var phase := 1 if hour >= 8. and hour < 16.55 else 2 if hour >= 20. or hour < 5. else 0
	if phase != last_phase:
		last_phase = phase
		l.set_phase(phase)
	var dawn: float = dusk if hour < 12. else 0.
	var eve: float = dusk - dawn
	var sky := (
		Color("594e85")
		. lerp(Color("c5dcf4"), d)
		. lerp(Color("ffcdb2"), dawn)
		. lerp(Color("ff9163"), eve)
		. lerp(Color("8298b0"), dark * 2.6)
	)
	var upper := (
		Color("101333")
		. lerp(Color("3e6dcc"), d)
		. lerp(Color("586eba"), dawn)
		. lerp(Color("473d89"), eve)
		. lerp(Color("505972"), dark * 1.9)
	)
	var mid := (
		Color("293370")
		. lerp(Color("82adf9"), d)
		. lerp(Color("d28ec2"), dawn)
		. lerp(Color("cc6590"), eve)
		. lerp(Color("687998"), dark * 2.1)
	)
	l.sky_mat.set_shader_parameter("horizon", sky)
	l.sky_mat.set_shader_parameter("top", upper)
	l.sky_mat.set_shader_parameter("middle", mid)
	l.sky_mat.set_shader_parameter("daylight", d)
	l.sky_mat.set_shader_parameter("gold", dusk * (1. - dark * 2.1))
	# Godot looks down -Z. Keep shadows and the bright spot on the sea aligned.
	var angle: float = (hour - 6.) * TAU / 24.
	var disk := Vector3(cos(angle), sin(angle) * .89 + .098, -.48).normalized()
	l.sky_mat.set_shader_parameter("sunpos", disk)
	var moon := Vector3(.59, .31, -.72).normalized()
	var lit := smoothstep(-.25, .04, disk.y)
	var source := moon.slerp(Vector3(disk.x, maxf(.145, disk.y), disk.z).normalized(), lit)
	l.sun.global_basis = Basis.looking_at(-source, Vector3.UP)
	l.sun.light_color = Color("9caef8").lerp(Color("ffe7c2"), d).lerp(Color("ffd1b4"), dawn).lerp(
		Color("ffac73"), eve
	)
	l.env.ambient_light_color = Color("818ce4").lerp(Color("c0cff2"), d).lerp(Color("d2c2f3"), dusk)
	l.env.fog_light_color = sky.lerp(upper, .43)
	l.env.glow_intensity = .85 - .31 * d + .09 * dusk
	if l.materials.has("Cloud"):
		l.materials.Cloud.albedo_color = (
			Color("696896")
			. lerp(Color("fff3ef"), d)
			. lerp(Color("ffd7d0"), dawn)
			. lerp(Color("ffa476"), eve)
		)
	sunny = (.28 + d * 1.23 + dusk * .38) * (1. - dark)
	l.env.fog_density = [.00061, .0032, .009, .005][climate]
	l.env.ambient_light_energy = .39 + d * .45 - .09 * dark
	for mat in [l.sea, foam]:
		mat.set_shader_parameter("sky", sky)
		mat.set_shader_parameter("day", d)
		mat.set_shader_parameter("gold", dusk)
		mat.set_shader_parameter("solar", Vector2(-disk.x, -disk.z))
		mat.set_shader_parameter("wind", rainfall + .16)
	for mat in [l.towers, l.glass]:
		mat.set_shader_parameter("daylight", d)
		mat.set_shader_parameter("horizon", sky)
	leaves.set_shader_parameter("wind", .31 + rainfall)
	l.materials.Street.set_shader_parameter("wet", rainfall)
	g.tuning.rain = rainfall


func step(dt: float) -> void:
	t += dt
	hour = fmod(hour + dt / 60., 24.)
	g.dash.hour = hour
	if t >= next_change:
		set_weather((climate + 1) % 4)
	if t > flash_time and climate == 3:
		flash = .36
		flash_time = t + randf_range(8., 22.)
		g.sound.fx("storm", -11.)
	flash = maxf(0., flash - dt)
	rainfall = move_toward(rainfall, 1. if climate in [1, 3] else 0., dt * .35)
	check -= dt
	if check <= 0.:
		check = .26
		change_sky()
		var at: Vector3 = g.cam.position
		var base := (
			at.y < 6.45
			and (
				Vector2(at.x + 103., at.z - 4.).length() < 16.8
				or (absf(at.x + 103.) < 4.88 and at.z >= 14. and at.z <= 34.5)
			)
		)
		var showroom := absf(at.x - 9.) < 14.51 and absf(at.z - 89.) < 6.56 and at.y < 5.4
		outside = (
			not base
			and not showroom
			and g.jobs.jail <= 0.
			and g.motor.ray(at, at + Vector3.UP * 52.).is_empty()
		)
		storm.visible = outside
	g.light.sun.light_energy = sunny + flash * 6.2
	storm.emitting = rainfall > .17 and outside
	storm.position = g.cam.position + Vector3.UP * 11. - g.cam.basis.z * 5.
	clouds.rotation.y = t * .0023
	clouds.position.y = sin(.125 * t) * 2.1
	yachts.position.y = .12 * sin(1.27 * t)
	yachts.position.x = sin(.11 * t) * 1.3
	eruption = maxf(0., eruption - dt)
	if fmod(t, 83.) < dt:
		eruption = 8.
	fire.position.y = 28.21 + .19 * sin(1.8 * t) + minf(1., eruption) * .69
	hot.light_energy = 6. + 3. * sin(4.4 * t) + minf(1., eruption) * 14.
	cinders.initial_velocity_max = 18. if eruption > 0 else 8.
	for i in birds.size():
		var node := birds[i]
		var phase := t * .145 + i * .16
		var mid := Vector3(37, 13, 70) if i < 6 else Vector3(-30, 18, -23)
		node.position = (
			mid
			+ Vector3(
				sin(phase) * (36. - i * .5), 2.2 * sin(phase * 2.) + i * .63, cos(phase) * 25.
			)
		)
		node.rotation.y = PI * .5 + phase
		node.rotation.z = .24 * sin(phase)
		node.scale.y = .61 + absf(sin(t * 4.4 + i)) * .32
