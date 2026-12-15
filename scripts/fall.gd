extends Node3D
# A short-lived articulated proxy drives the Tripo skeleton on a failed run.
var rig: Skeleton3D
var joints: Dictionary = {}
var bind: Dictionary = {}
var avatar: Node3D
var parent_bone := {0: -1, 11: 0, 39: 11, 1: 0, 2: 1, 6: 0, 7: 6, 15: 11, 16: 15, 42: 11, 43: 42}
var end_bone := {0: 11, 11: 38, 39: 40, 1: 2, 2: 3, 6: 7, 7: 8, 15: 16, 16: 17, 42: 43, 43: 44}


func begin(body: Node3D, v: Vector3) -> void:
	avatar = body
	avatar.show()
	rig = body.find_children("*", "Skeleton3D", true, false)[0]
	var anim: AnimationPlayer = body.get_meta("motion")
	anim.pause()
	for i in parent_bone:
		var pose := rig.global_transform * rig.get_bone_global_pose(i)
		var end: Vector3 = rig.global_transform * rig.get_bone_global_pose(end_bone[i]).origin
		var mid: Vector3 = (end + pose.origin) * .5
		var rb := RigidBody3D.new()
		rb.collision_layer = 0
		rb.collision_mask = 1 | 8 | 16
		rb.mass = 5. if i in [0, 11] else 1.2
		rb.angular_damp = 3.
		rb.linear_damp = .4
		var hit := CollisionShape3D.new()
		var ball := SphereShape3D.new()
		ball.radius = .235 if i in [11, 39] else .18 if i == 0 else .109
		hit.shape = ball
		rb.add_child(hit)
		add_child(rb)
		rb.global_position = mid
		rb.linear_velocity = v.limit_length(4.) + Vector3(.4, 1.3, -1.)
		rb.angular_velocity = Vector3(-3., .5, .4)
		joints[i] = rb
		bind[i] = rb.global_transform.affine_inverse() * pose
		if i != 0:
			var hinge := PinJoint3D.new()
			add_child(hinge)
			hinge.global_position = pose.origin
			hinge.node_a = hinge.get_path_to(joints[parent_bone[i]])
			hinge.node_b = hinge.get_path_to(rb)
			hinge.set_param(PinJoint3D.PARAM_DAMPING, 1.25)


func _physics_process(_dt: float) -> void:
	for i in joints:
		var pose: Transform3D = (
			rig.global_transform.affine_inverse() * joints[i].global_transform * bind[i]
		)
		rig.set_bone_global_pose(i, pose)


func release() -> void:
	rig.reset_bone_poses()
	var anim: AnimationPlayer = avatar.get_meta("motion")
	anim.play("idle")
	queue_free()
