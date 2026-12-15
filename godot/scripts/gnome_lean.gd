# Depois da animação, inclina o corpo e o chapéu do gnomo (balanço ao dirigir). Sem acumular: a animação reescreve a pose a cada quadro.
class_name GnomeLean
extends SkeletonModifier3D

var body_extra := Vector3.ZERO
var hat_extra := Vector3.ZERO
var _body := -1
var _hat := -1

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if _body < 0:
		_body = sk.find_bone("body")
		_hat = sk.find_bone("hat1")
	if body_extra != Vector3.ZERO and _body >= 0:
		sk.set_bone_pose_rotation(_body, sk.get_bone_pose_rotation(_body) * Quaternion.from_euler(body_extra))
	if hat_extra != Vector3.ZERO and _hat >= 0:
		sk.set_bone_pose_rotation(_hat, sk.get_bone_pose_rotation(_hat) * Quaternion.from_euler(hat_extra))
