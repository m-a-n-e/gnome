class_name PoseSalto
extends SkeletonModifier3D
# No ar (pulo em movimento) o gnomo balança braços e pernas, um contra o outro, por cima
# da animação parada. `peso` (0 a 1) liga e desliga; `fase` avança com o tempo (main.gd).

var peso := 0.0
var fase := 0.0
const VEL := 11.0          # rad/s do balanço
const MAO_FRENTE := 0.09   # quanto a mão vai para a frente e para trás
const MAO_SOBE := 0.07     # quanto a mão sobe (os braços abrem um pouco para cima no ar)
const PE_FRENTE := 0.08
const PE_SOBE := 0.05

func _process_modification() -> void:
	if peso <= 0.001: return
	var sk := get_skeleton()
	var s := sin(fase)
	var c := cos(fase)
	# braços: um vai para a frente enquanto o outro vai para trás, sempre um pouco erguidos
	var ml := Vector3(0.0, MAO_SOBE * (0.6 + 0.4 * c), MAO_FRENTE * s)
	var mr := Vector3(0.0, MAO_SOBE * (0.6 - 0.4 * c), -MAO_FRENTE * s)
	# pernas: o contrário dos braços do mesmo lado, como pedalando no ar
	var pl := Vector3(0.0, PE_SOBE * (0.5 + 0.5 * maxf(0.0, s)), -PE_FRENTE * s)
	var pr := Vector3(0.0, PE_SOBE * (0.5 + 0.5 * maxf(0.0, -s)), PE_FRENTE * s)
	for e in [["hand.L", ml], ["hand.R", mr], ["foot.L", pl], ["foot.R", pr]]:
		var i := sk.find_bone(e[0])
		sk.set_bone_pose_position(i, sk.get_bone_pose_position(i) + (e[1] as Vector3) * peso)
