extends SkeletonModifier3D

# This runs after the authored animation, so the walk and lower-body poses keep playing.
var combat


func _process_modification() -> void:
	if not combat or not combat.pivot.visible:
		return
	var rig := get_skeleton()
	var lift: float = clampf(combat.g.person.pitch, -.54, .56)
	var dip := sin(PI * combat.loading / combat.RELOAD[combat.selected])
	var recoil: float = combat.kick * .72
	turn(rig, 42, Vector3(-.57, lift - .24 - dip * .63, 1.))
	turn(rig, 43, Vector3(-.16, lift + .43 + recoil - dip * .6, 1.))
	if combat.selected != 0:
		turn(rig, 15, Vector3(-.62, lift - .45, 1.))
		turn(rig, 16, Vector3(-.96, lift + .16 - dip * .42, .82))
	if combat.g.person.body.visible:
		combat.pivot.global_position = rig.global_transform * rig.get_bone_global_pose(44).origin


func turn(rig: Skeleton3D, index: int, dir: Vector3) -> void:
	var pose := rig.get_bone_global_pose(index)
	var limb := pose.basis * rig.get_bone_rest(index + 1).origin
	pose.basis = Basis(Quaternion(limb.normalized(), dir.normalized())) * pose.basis
	rig.set_bone_global_pose(index, pose)
