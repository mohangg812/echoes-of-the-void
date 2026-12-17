extends Node3D
var phase := 0
var env := Environment.new()
var sun := DirectionalLight3D.new()
var sky_mat := ShaderMaterial.new()
var glass := ShaderMaterial.new()
var towers := ShaderMaterial.new()
var sea := ShaderMaterial.new()
var materials := {}
var lamps: Array[OmniLight3D] = []
const NAMES := ["Закат", "День", "Ночь"]
const EMISSION := {"Neon": [2.86, 2.15, 3.35], "Glow": [1.9, 1.14, 2.46], "Window": [1.1, .3, 1.64]}


func configure(city: Node3D) -> void:
	var atmosphere := WorldEnvironment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	sky_mat.shader = preload("res://assets/sky.gdshader")
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.03
	env.tonemap_white = 4.5
	env.fog_enabled = true
	env.fog_density = .001
	env.fog_sky_affect = .0
	env.fog_aerial_perspective = .46
	env.fog_light_energy = .72
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_intensity = .83
	env.glow_strength = 1.08
	env.glow_bloom = .038
	env.glow_hdr_threshold = 1.16
	env.ssao_enabled = true
	env.ssao_radius = 1.43
	env.ssao_intensity = 2.62
	env.ssao_power = 1.38
	env.ssao_detail = .68
	env.ssao_light_affect = .61
	env.ssao_sharpness = .9
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.09
	atmosphere.environment = env
	add_child(atmosphere)
	add_child(sun)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 350.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	# Keep the tall Caldera roof in the near cascades so sunlight cannot leak indoors.
	sun.directional_shadow_pancake_size = 64.
	sun.directional_shadow_split_1 = .07
	sun.directional_shadow_split_2 = .35
	sun.directional_shadow_split_3 = .77
	sun.shadow_bias = .046
	sun.shadow_normal_bias = .86
	sun.light_angular_distance = .42
	glass.shader = preload("res://assets/glass.gdshader")
	towers.shader = glass.shader
	towers.set_shader_parameter("tower", true)
	sea.shader = preload("res://assets/sea.gdshader")
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/lights.json"))
	for row in rows:
		var l := OmniLight3D.new()
		l.position = Vector3(row[0], row[1], row[2])
		l.light_color = Color.from_string(row[3], Color.WHITE)
		l.omni_range = row[4]
		l.distance_fade_enabled = true
		l.distance_fade_begin = 88.
		l.distance_fade_length = 38.
		l.omni_attenuation = 1.07
		l.light_specular = .36
		l.set_meta("power", row[5])
		l.set_meta("indoor", row[6])
		add_child(l)
		lamps.append(l)
	for m: MeshInstance3D in city.find_children("*", "MeshInstance3D", true, false):
		var kind := String(m.name).get_slice("_", 0)
		# The simplified city hulls omit protruding faces along the cliffs.
		if kind in ["Hull", "Rock"]:
			var body := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var trimesh := m.mesh.create_trimesh_shape() as ConcavePolygonShape3D
			trimesh.backface_collision = true
			shape.shape = trimesh
			body.add_child(shape)
			m.add_child(body)
		if kind == "Hull":
			m.hide()
		elif kind in ["Glass", "TowerGlass"]:
			m.material_override = glass if kind == "Glass" else towers
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif kind == "Sea":
			m.material_override = sea
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			if not materials.has(kind):
				if kind in ["Tile", "Street", "Neon", "Glow", "Window"]:
					var shader := ShaderMaterial.new()
					if kind in ["Tile", "Street"]:
						shader.shader = preload("res://assets/ground.gdshader")
						shader.set_shader_parameter("street", kind == "Street")
					else:
						shader.shader = preload("res://assets/neon.gdshader")
						m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					materials[kind] = shader
					m.material_override = shader
					continue
				var mat := StandardMaterial3D.new()
				mat.vertex_color_use_as_albedo = true
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat.roughness = .86
				if kind == "Crystal":
					mat.metallic = .21
					mat.roughness = .27
				elif kind == "Street" or kind == "Wet":
					mat.roughness = .38
					mat.metallic = .24
				elif kind == "Tile":
					mat.roughness = .65
				elif kind == "Cloud":
					mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				elif kind in EMISSION:
					mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					mat.emission_enabled = true
					mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
					mat.emission = Color.WHITE
				materials[kind] = mat
			m.material_override = materials[kind]
			if kind in ["Cloud", "Neon", "Glow"]:
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_phase(0)


func set_phase(i: int) -> void:
	phase = posmod(i, 3)
	var daylight: float = [.7, 1., .04][phase]
	var dusk := 1.0 if phase == 0 else .0
	var horiz: Color = [Color("ffba88"), Color("c5dcf4"), Color("9b78aa")][phase]
	sky_mat.set_shader_parameter("top", [Color("49538e"), Color("3e6dcc"), Color("101333")][phase])
	sky_mat.set_shader_parameter(
		"middle", [Color("a280ab"), Color("82adf9"), Color("293370")][phase]
	)
	sky_mat.set_shader_parameter("horizon", horiz)
	sky_mat.set_shader_parameter("sunpos", Vector3(.79, .12 if phase == 0 else .61, -.62))
	sky_mat.set_shader_parameter("daylight", daylight)
	sky_mat.set_shader_parameter("gold", dusk)
	glass.set_shader_parameter("daylight", daylight)
	glass.set_shader_parameter("horizon", horiz)
	towers.set_shader_parameter("daylight", daylight)
	towers.set_shader_parameter("horizon", horiz)
	sea.set_shader_parameter("sky", horiz)
	sea.set_shader_parameter("day", daylight)
	sea.set_shader_parameter("gold", dusk)
	sun.rotation_degrees = [Vector3(-27, -36, 0), Vector3(-48, -35, 0), Vector3(-38, 42, 0)][phase]
	sun.light_color = [Color("ffc488"), Color("ffe7c2"), Color("9caef8")][phase]
	sun.light_energy = [1.61, 1.45, .31][phase]
	env.ambient_light_energy = [.57, .82, .38][phase]
	env.ambient_light_color = [Color("a7b6e2"), Color("c0cff2"), Color("818ce4")][phase]
	env.fog_light_color = [Color("af99c2"), Color("9bb9e7"), Color("525186")][phase]
	env.fog_density = [.00051, .00064, .00103][phase]
	env.glow_intensity = [.73, .54, .88][phase]
	if materials.has("Cloud"):
		materials.Cloud.albedo_color = [Color("ffd4ad"), Color("fff3ef"), Color("696896")][phase]
	for k in EMISSION:
		if materials.has(k):
			materials[k].set_shader_parameter("gain", EMISSION[k][phase])
	for l in lamps:
		l.light_energy = (
			l.get_meta("power")
			* ([1.85, 1.22, 1.92][phase] if l.get_meta("indoor") else [1.53, .08, 1.81][phase])
		)
		l.visible = l.light_energy > .14
