extends RefCounted

const HERO_SCENE := "res://assets/tripo/hero-motion.glb"
const FACE := "res://assets/hero-face.png"
const WAVE_SECONDS := 1.65
const COLOR_SHADER := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D skin_map : source_color, filter_linear_mipmap;
uniform vec3 crew_color : source_color = vec3(1.0, 1.0, 1.0);

void fragment() {
	vec3 pixel = texture(skin_map, UV).rgb;
	float lightness = clamp(dot(pixel, vec3(0.30, 0.55, 0.15)), 0.0, 1.0);
	vec3 result = pixel;
	if (pixel.g > pixel.r * 1.15 && pixel.g > pixel.b * 1.6) {
		result = vec3(0.50, 0.24, 0.10) * (0.50 + lightness);
	} else if (pixel.b > pixel.g * 1.6 && pixel.r > pixel.g * 1.4) {
		float brightness = smoothstep(0.30, 0.85, pixel.r);
		vec3 dark_color = vec3(0.17, 0.11, 0.23);
		vec3 light_color = vec3(0.58, 0.40, 0.59);
		result = mix(dark_color, light_color, brightness) * (0.85 + lightness * 0.35);
	}
	ALBEDO = result * crew_color;
	ROUGHNESS = 0.86;
	METALLIC = 0.0;
}
"""

static var _shader: Shader


static func make_avatar(tint: Color, featured: bool) -> Node3D:
	var root := _make_character(HERO_SCENE, "TripoHero", 1.76)
	var model: Node3D = root.get_meta("model")
	var mesh_list := model.find_children("*", "MeshInstance3D", true, false)
	for mesh: MeshInstance3D in mesh_list:
		if mesh.mesh == null:
			continue
		var material := mesh.get_active_material(0) as BaseMaterial3D
		if material == null or material.albedo_texture == null:
			continue
		if _shader == null:
			_shader = Shader.new()
			_shader.code = COLOR_SHADER
		var paint := ShaderMaterial.new()
		paint.shader = _shader
		paint.set_shader_parameter("skin_map", material.albedo_texture)
		paint.set_shader_parameter("crew_color", Color.WHITE if featured else tint.lightened(0.67))
		mesh.material_override = paint
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	if featured and not rigs.is_empty():
		_attach_photo(rigs[0])
	return root


static func _make_character(path: String, label: String, height: float) -> Node3D:
	var root := Node3D.new()
	root.name = label
	var packed := load(path) as PackedScene
	if packed == null:
		root.set_meta("model", root)
		return root
	var model := packed.instantiate() as Node3D
	root.add_child(model)
	model.name = "Model"
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	var bound := (meshes[0] as MeshInstance3D).get_aabb()
	var scale_factor := height / maxf(bound.size.y, 0.01)
	model.scale = Vector3.ONE * scale_factor
	model.rotation.y = PI
	root.set_meta("scale_factor", scale_factor)
	root.set_meta("model", model)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		var anim := players[0] as AnimationPlayer
		_add_crouch_hold(anim)
		_add_sneak(anim, model.find_children("*", "Skeleton3D", true, false)[0])
		_add_slide(anim, model.find_children("*", "Skeleton3D", true, false)[0])
		for clip in ["walk", "run", "idle", "crouch"]:
			if anim.has_animation(clip):
				anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		if anim.has_animation("jump"):
			anim.get_animation("jump").length = 0.62
		if anim.has_animation("idle"):
			anim.play("idle")
		elif anim.has_animation("walk"):
			anim.play("walk")
			anim.seek(0.33, true)
			anim.pause()
		root.set_meta("motion", anim)
	return root


static func _add_crouch_hold(player: AnimationPlayer) -> void:
	if not player.has_animation("crouch") or player.has_animation("crouch_hold"):
		return
	var source := player.get_animation("crouch")
	var hold := Animation.new()
	hold.length = 1.0
	hold.loop_mode = Animation.LOOP_LINEAR
	var pose_time := 0.44
	for i in source.get_track_count():
		var kind := source.track_get_type(i)
		var pose: Variant
		match kind:
			Animation.TYPE_POSITION_3D:
				pose = source.position_track_interpolate(i, pose_time)
			Animation.TYPE_ROTATION_3D:
				pose = source.rotation_track_interpolate(i, pose_time)
			Animation.TYPE_SCALE_3D:
				pose = source.scale_track_interpolate(i, pose_time)
			_:
				continue
		var track := hold.add_track(kind)
		hold.track_set_path(track, source.track_get_path(i))
		hold.track_insert_key(track, 0.0, pose)
	player.get_animation_library("").add_animation("crouch_hold", hold)


static func _attach_photo(skeleton: Skeleton3D) -> void:
	var bone := skeleton.find_bone("mixamorig_Head")
	if bone < 0:
		return
	var mount := BoneAttachment3D.new()
	mount.name = "PhotoHead"
	skeleton.add_child(mount)
	mount.bone_idx = bone
	var face := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(0.205, 0.227)
	face.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(FACE) as Texture2D
	material.albedo_color = Color(0.83, 0.82, 0.82)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.95
	face.material_override = material
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mount.add_child(face)
	var desired := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.635, 0.245))
	face.transform = skeleton.get_bone_global_rest(bone).affine_inverse() * desired


static func pose_avatar(
	visual: Node3D,
	speed: float,
	crouched: bool,
	emote: float,
	airborne := false,
	delta := 0.067,
	slide := 0.
) -> void:
	if not visual.has_meta("motion"):
		return
	var player: AnimationPlayer = visual.get_meta("motion")
	var moving := speed > 0.18
	var wanted := "idle" if player.has_animation("idle") else "walk"
	var playback := 1.0
	if slide > 0. and player.has_animation("knee_slide"):
		wanted = "knee_slide"
	elif airborne and player.has_animation("jump"):
		wanted = "jump"
	elif crouched and player.has_animation("crouch"):
		wanted = "sneak" if moving else "crouch_hold"
		if moving:
			playback = clampf(speed / 1.55, 0.55, 1.65)
	elif emote > 0.0 and player.has_animation("wave"):
		wanted = "wave"
		playback = player.get_animation("wave").length / WAVE_SECONDS
	elif moving and speed > 4.25 and player.has_animation("run"):
		wanted = "run"
		playback = clampf(speed / 4.3, 0.8, 1.55)
	elif moving and player.has_animation("walk"):
		wanted = "walk"
		playback = clampf(speed / 2.2, 0.55, 1.95)
	if player.assigned_animation != wanted:
		player.speed_scale = playback
		player.play(
			wanted, 0.075 if wanted in ["jump", "knee_slide", "sneak", "crouch_hold"] else 0.16
		)
	else:
		player.speed_scale = lerpf(player.speed_scale, playback, 1.0 - exp(-delta * 11.0))


static func _add_slide(player: AnimationPlayer, rig: Skeleton3D) -> void:
	if player.has_animation("knee_slide") or not player.has_animation("crouch_hold"):
		return
	var clip: Animation = player.get_animation("crouch_hold").duplicate(true)
	clip.length = .67
	clip.loop_mode = Animation.LOOP_NONE
	var poses: Dictionary = {}
	for i in clip.get_track_count():
		var path := clip.track_get_path(i)
		var bone := rig.find_bone(path.get_subname(0))
		var local := rig.get_bone_rest(bone)
		if poses.has(bone):
			local = poses[bone]
		if clip.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			local.basis = Basis(clip.track_get_key_value(i, 0))
		if clip.track_get_type(i) == Animation.TYPE_POSITION_3D:
			local.origin = clip.track_get_key_value(i, 0)
		poses[bone] = local
	var targets := {
		1: Vector3(.32, -.22, 1),
		2: Vector3(.15, -.6, 1),
		6: Vector3(-.69, .2, .9),
		7: Vector3(-.16, -.95, -.57),
		11: Vector3(0, 1, -.53),
		15: Vector3(.8, -.72, -.3),
		16: Vector3(.1, -.75, -.53),
		42: Vector3(-.76, -.81, .42),
		43: Vector3(-.17, .23, 1.)
	}
	var chain: Dictionary = {}
	var modified: Dictionary = {}
	for b in rig.get_bone_count():
		var parent: Transform3D = chain.get(rig.get_bone_parent(b), Transform3D.IDENTITY)
		var joint: Transform3D = parent * poses.get(b, rig.get_bone_rest(b))
		if targets.has(b):
			var delta: Vector3 = joint.basis * rig.get_bone_rest(b + 1).origin
			var swing := Quaternion(delta.normalized(), targets[b].normalized())
			joint.basis = Basis(swing) * joint.basis
			modified[b] = (parent.basis.inverse() * joint.basis).get_rotation_quaternion()
		chain[b] = joint
	for i in clip.get_track_count():
		var b := rig.find_bone(clip.track_get_path(i).get_subname(0))
		var pose = clip.track_get_key_value(i, 0)
		for t in [.14, .44, .58, .67]:
			var amount: float = smoothstep(.0, .14, t) * (1. - smoothstep(.49, .67, t))
			if clip.track_get_type(i) == Animation.TYPE_ROTATION_3D and modified.has(b):
				clip.track_insert_key(i, t, pose.slerp(modified[b], amount))
			elif clip.track_get_type(i) == Animation.TYPE_POSITION_3D and b == 0:
				clip.track_insert_key(i, t, pose - Vector3.UP * .096 * amount)
	player.get_animation_library("").add_animation("knee_slide", clip)


# Build one continuous low stride from the hero's crouched rest pose.
static func _add_sneak(anim: AnimationPlayer, rig: Skeleton3D) -> void:
	if anim.has_animation("sneak") or not anim.has_animation("crouch_hold"):
		return
	var rest := anim.get_animation("crouch_hold")
	var clip := rest.duplicate(true) as Animation
	clip.length = .76
	clip.loop_mode = Animation.LOOP_LINEAR
	var tracks: Dictionary = {}
	var bind: Dictionary = {}
	for i in rest.get_track_count():
		var path := rest.track_get_path(i)
		var bone := rig.find_bone(path.get_subname(0))
		var local: Transform3D = bind.get(bone, rig.get_bone_rest(bone))
		if rest.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			tracks[bone] = i
			local.basis = Basis(rest.track_get_key_value(i, 0))
		elif rest.track_get_type(i) == Animation.TYPE_POSITION_3D:
			local.origin = rest.track_get_key_value(i, 0)
		bind[bone] = local
	for frame in 25:
		var t := clip.length * frame / 24.
		var phase := TAU * frame / 24.
		var sway := sin(phase)
		var height := .012 * cos(2. * phase)
		var hips: Vector3 = bind[0].origin + Vector3(.013 * sway, height - .012, 0.)
		clip.track_insert_key(0, t, hips)
		var global: Dictionary = {}
		for k in rig.get_bone_count():
			var parent: Transform3D = global.get(rig.get_bone_parent(k), Transform3D.IDENTITY)
			var joint: Transform3D = parent * bind.get(k, rig.get_bone_rest(k))
			if k == 0:
				joint.origin = hips
			if k in [1, 2, 6, 7]:
				var left := k < 6
				var thigh := 1 if left else 6
				var sign_ := 1. if left else -1.
				var swing := maxf(0., -sway * sign_)
				var hip: Vector3 = global[0] * rig.get_bone_rest(thigh).origin
				var foot := Vector3(
					hip.x + sign_ * .012, .082 + .049 * swing, .11 + .099 * sign_ * cos(phase)
				)
				var up := rig.get_bone_rest(thigh + 1).origin.length()
				var low := rig.get_bone_rest(thigh + 2).origin.length()
				var line := hip.direction_to(foot)
				var span := clampf(foot.distance_to(hip), absf(up - low) + .001, up + low - .001)
				var ratio := (up * up - low * low + span * span) / (2. * span)
				var bend := Vector3(sign_ * .34, 0, 1).slide(line).normalized()
				var knee := hip + line * ratio + bend * sqrt(maxf(0., up * up - ratio * ratio))
				var goal := knee if k == thigh else foot
				var current: Vector3 = joint.basis * rig.get_bone_rest(k + 1).origin
				joint.basis = (
					Basis(Quaternion(current.normalized(), joint.origin.direction_to(goal)))
					* joint.basis
				)
			elif k in [3, 8]:
				var rest_foot: Basis = (
					bind[0].basis * bind[k - 2].basis * bind[k - 1].basis * bind[k].basis
				)
				joint.basis = (
					Basis(Vector3.RIGHT, .32 * maxf(0., -sway if k == 3 else sway)) * rest_foot
				)
			elif k in [11, 15, 16, 42, 43]:
				var amount: float = cos(phase) * (1. if k in [15, 16] else -1.)
				if k == 11:
					joint.basis = Basis(Vector3.UP, .115 * cos(phase)) * joint.basis
				else:
					joint.basis = (
						Basis(Vector3.RIGHT, amount * (.315 if k in [15, 42] else .11))
						* joint.basis
					)
			if tracks.has(k):
				clip.track_insert_key(
					tracks[k],
					t,
					(
						(parent.basis.inverse() * joint.basis)
						. orthonormalized()
						. get_rotation_quaternion()
					)
				)
			global[k] = joint
	anim.get_animation_library("").add_animation("sneak", clip)
