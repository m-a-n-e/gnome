class_name CorpoMole
extends SkeletonModifier3D
# Deixa o corpo do gnomo "molinho": estica/achata (mantendo o volume) e balança para a frente,
# para trás e para os lados por cima da animação. Os valores vêm de molas em main.gd.

var estica := 0.0          # > 0 estica para cima, < 0 achata
var inclina := Vector2.ZERO   # x: para o lado (rad), y: para a frente (rad)

func _process_modification() -> void:
	if absf(estica) < 0.0005 and inclina.length() < 0.0005: return
	var sk := get_skeleton()
	var b := sk.find_bone("body")
	var e := clampf(estica, -0.35, 0.35)
	var lado := 1.0 / sqrt(1.0 + e)
	sk.set_bone_pose_scale(b, sk.get_bone_pose_scale(b) * Vector3(lado, 1.0 + e, lado))
	var q := Quaternion(Vector3.RIGHT, inclina.y) * Quaternion(Vector3.BACK, inclina.x)
	sk.set_bone_pose_rotation(b, q * sk.get_bone_pose_rotation(b))
