class_name PoseSalto
extends SkeletonModifier3D
# No ar (pulo em movimento) o gnomo usa a animação "NoAr" (a caminhada sem os pulinhos)
# e este modificador abre um pouco braços e pernas para os lados. `peso` vai de 0 a 1.

var peso := 0.0
const MAO := Vector3(0.035, 0.04, 0.0)   # para fora e para cima (x é espelhado do lado direito)
const PE := Vector3(0.0, 0.0, 0.0)     # pés não abrem: a pele deles é misturada com a do corpo e esticaria

func _process_modification() -> void:
	if peso <= 0.001: return
	var sk := get_skeleton()
	for e in [["hand.L", MAO, 1.0], ["hand.R", MAO, -1.0], ["foot.L", PE, 1.0], ["foot.R", PE, -1.0]]:
		var i := sk.find_bone(e[0])
		var d: Vector3 = e[1]; d.x *= e[2]
		sk.set_bone_pose_position(i, sk.get_bone_pose_position(i) + d * peso)
