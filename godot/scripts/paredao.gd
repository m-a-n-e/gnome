# Paredão de terra e pedras em volta do mundo. A forma grande (raio, rampa de cascalho no pé, altura,
# borda de terra com grama e o platô lá em cima) é dada por estas funções; a malha detalhada vem de
# arte/paredao/gerar_paredao.py, que usa as MESMAS contas (as duas precisam ficar iguais).
# Ângulo t = atan2(z, x); ponto = (r·cos t, y, r·sin t).
class_name Paredao

const R0 := 262.0
const INCLINA := 0.10       # o paredão deita para trás 10 cm por metro de altura
const LIMITE_FOLGA := 0.6   # o gnomo para um pouco antes do pé da rampa

# raio do pé do paredão (sem a rampa)
static func rb(t: float) -> float:
	return R0 + 5.0 * sin(3.0 * t + 1.0) + 3.5 * sin(7.0 * t + 2.3) + 2.2 * sin(13.0 * t + 0.4) \
		+ 1.4 * sin(23.0 * t + 4.1) + 0.9 * sin(41.0 * t + 1.7) + 0.5 * sin(67.0 * t + 3.3) \
		+ 0.35 * sin(97.0 * t + 0.9) + 0.2 * sin(151.0 * t + 2.6)

# largura da rampa de terra e cascalho no pé
static func rampa(t: float) -> float:
	return 5.0 + 1.6 * sin(5.0 * t + 0.7) + 1.0 * sin(11.0 * t + 2.9) + 0.6 * sin(29.0 * t + 1.3)

static func altura_rampa(t: float) -> float:
	return 0.45 * rampa(t) + 1.0

# altura do paredão acima do pé (sempre bem mais que o pulo, ~1,4 m)
static func altura(t: float) -> float:
	return 19.0 + 4.0 * sin(4.0 * t + 0.3) + 2.5 * sin(9.0 * t + 1.9) + 1.2 * sin(19.0 * t + 0.8) \
		+ 0.8 * sin(37.0 * t + 1.1) + 0.45 * sin(71.0 * t + 2.4)

# altura do chão onde a rampa começa
static func pe(t: float) -> float:
	var r := rb(t) - rampa(t)
	return Terreno.h(r * cos(t), r * sin(t))

static func topo(t: float) -> float:
	return pe(t) + altura(t)

# raio da face na altura y (sem os detalhes pequenos de blocos e camadas, que variam ~±1 m)
static func r_face(t: float, y: float) -> float:
	var g := pe(t); var ht := altura_rampa(t)
	if y < g + ht:
		var s := clampf((y - g) / ht, 0.0, 1.0)
		return rb(t) - rampa(t) * pow(1.0 - s, 1.5)
	return rb(t) + INCLINA * (y - g)

# beirada de cima (onde a terra vira grama e a grama pende para fora)
static func r_borda(t: float) -> float:
	return rb(t) + INCLINA * (topo(t) - pe(t) - 1.8) - 0.85

# o platô gramado lá em cima, d = metros para trás da beirada
static func h_plato(t: float, d: float) -> float:
	var morro := (1.0 - exp(-d / 30.0)) * (2.0 + 1.5 * sin(6.0 * t + 0.5) + 1.0 * sin(13.0 * t + 2.0))
	return topo(t) + morro

# parede invisível: um pouco atrás do paredão (o gnomo nunca chega nela, o paredão segura antes)
const INVISIVEL_ATRAS := 8.0
static func parede_invisivel(t: float) -> float:
	return rb(t) + INVISIVEL_ATRAS

# até onde o gnomo anda nesta direção
static func limite(t: float) -> float:
	return rb(t) - rampa(t) - LIMITE_FOLGA

static func ang(x: float, z: float) -> float:
	return atan2(z, x)

# prende um ponto (x, z) antes do paredão, e (por garantia) dentro da parede invisível
static func prende(p: Vector2) -> Vector2:
	var t := atan2(p.y, p.x)
	var lim := minf(limite(t), parede_invisivel(t))
	return p.normalized() * lim if p.length() > lim else p

# a câmera não entra na rocha
static func bate(p: Vector3) -> bool:
	var t := atan2(p.z, p.x)
	var r := Vector2(p.x, p.z).length()
	if r < rb(t) - rampa(t) - 1.0: return false
	return r > r_face(t, p.y) - (1.2 if p.y < pe(t) + altura_rampa(t) else 3.6)   # a face tem contrafortes de até ~3 m
