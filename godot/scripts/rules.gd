# Regras de construção do mundo (as mesmas medidas e fórmulas do protótipo).
class_name Rules

const D := PI / 180.0
const RW := 5.6        # raio interno do tronco
const RC := 0.32       # raio do poste central
const RS := 3.2        # raio externo da escada
const RP := 3.2        # raio dos andares
const HW := 10.6       # altura da parede
const LV := 3.6        # altura de cada andar
const RAD := 0.42      # raio do gnomo
const TALL := 1.9      # altura do gnomo
const STEP := 0.45     # degrau máximo
const DA := 333.75     # ângulo da porta
const DHALF := 11.25   # meia largura da porta (graus)
const CUT_LOW := 0.75
const CUT_A := 0.8
const CUT_B := 1.85
const CUT_HIGH := HW + 2.0
const DOOR_TOP := 2.9
const CAM_LIM := 121.0
const TG := 10.0       # tamanho da grade de colisores das árvores

static func sm(a: float, b: float, v: float) -> float:
	var t := clampf((v - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func ang_diff(a: float, b: float) -> float:
	return fposmod(a - b + 540.0, 360.0) - 180.0

static func lobe(a: float) -> float:
	return pow(maxf(0.0, cos(7.0 * a * D)), 2.0)

static func rout(a: float) -> float:
	return RW + 0.72 + (0.7 + 0.95 * lobe(a)) * 0.72 + 0.2

static func at(a: float, r: float, y: float) -> Vector3:
	return Vector3(r * sin(a * D), y, r * cos(a * D))

static func polar(x: float, z: float) -> Vector2:
	# (raio, ângulo em graus 0..360)
	return Vector2(Vector2(x, z).length(), fposmod(atan2(x, z) / D, 360.0))

static func ground_y(x: float, z: float) -> float:
	var d := Vector2(x, z).length()
	return -0.3 + sm(16, 42, d) * (1.0 - sm(95, 125, d)) * (0.9 * sin(x * 0.085 + 1.0) + 0.8 * cos(z * 0.1) + 0.55 * sin((x - z) * 0.05))

static func turn(a: float, b: float, t: float) -> float:
	return a + atan2(sin(b - a), cos(b - a)) * t
