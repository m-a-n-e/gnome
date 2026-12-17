class_name PoseSalto
extends SkeletonModifier3D
# Pose do pulo em movimento: o corpo inclina para a frente e braços e pernas esticam
# um pouco para trás, como se o gnomo se jogasse para a frente. `peso` vai de 0 a 1.

var peso := 0.0
const INCLINA := deg_to_rad(16.0)
const MAO := Vector3(0.0, 0.07, -0.18)
const PE := Vector3(0.0, 0.08, -0.17)
const PE_GIRA := deg_to_rad(-25.0)

func _process_modification() -> void:
	if peso <= 0.001: return
	var sk := get_skeleton()
	var b := sk.find_bone("body")
	sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b) * Quaternion(Vector3.RIGHT, INCLINA * peso))
	for n in ["hand.L", "hand.R"]:
		var i := sk.find_bone(n)
		sk.set_bone_pose_position(i, sk.get_bone_pose_position(i) + MAO * peso)
	for n in ["foot.L", "foot.R"]:
		var i := sk.find_bone(n)
		sk.set_bone_pose_position(i, sk.get_bone_pose_position(i) + PE * peso)
		sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i) * Quaternion(Vector3.RIGHT, PE_GIRA * peso))
