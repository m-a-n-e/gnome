# Árvore procedural no estilo do tutorial "Making trees" da documentação do Godot:
# tronco com raízes e galhos (tubos), copa feita de muitos cartões com textura de cacho de folhas,
# normais das folhas apontando para fora da copa (luz macia) e cor de vértice vermelha = quanto balança no vento.
class_name Arvore

const ANEL := 8   # lados de cada tubo

# Monta uma árvore e devolve {tronco: ArrayMesh, folhas: ArrayMesh, raio: float}
static func criar(semente: int) -> Dictionary:
	var rng := RandomNumberGenerator.new(); rng.seed = semente
	var tr := SurfaceTool.new(); tr.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pontas: Array = []   # [posição, balanço] onde nascem os cachos de folhas
	# tronco: curva suave até a forquilha
	var alt := rng.randf_range(4.2, 5.4)
	var inc := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
	var pts: Array = []; var rs: Array = []
	for i in 9:
		var t := i / 8.0
		var p := Vector3(0, t * alt, 0) + inc * sin(t * PI * 0.9) * 0.9 + Vector3(sin(t * 5.0 + semente), 0, cos(t * 4.0 + semente)) * 0.08 * t
		pts.append(p); rs.append(lerpf(0.42, 0.2, pow(t, 0.8)) * (1.0 + 0.5 * exp(-t * 10.0)))
	tubo(tr, pts, rs, 0.0)
	# raízes à mostra, abrindo para os lados e entrando no chão
	var nr := rng.randi_range(7, 10)
	for k in nr:
		var a := TAU * k / nr + rng.randf_range(-0.25, 0.25)
		var dir := Vector3(cos(a), 0, sin(a))
		var L := rng.randf_range(1.1, 1.9)
		var rp: Array = []; var rr: Array = []
		for i in 6:
			var t := i / 5.0
			var p := dir * (0.15 + t * L) + Vector3(0, lerpf(0.75, -0.12, pow(t, 0.7)) + 0.25 * sin(t * PI) * (1.0 - t), 0)
			rp.append(p); rr.append(lerpf(0.16, 0.035, t))
		tubo(tr, rp, rr, 0.0)
	# galhos principais saindo da forquilha, cada um com galhos menores
	var topo: Vector3 = pts[pts.size() - 1]
	var ng := rng.randi_range(4, 6)
	for k in ng:
		var a := TAU * k / ng + rng.randf_range(-0.3, 0.3)
		var sobe := rng.randf_range(0.55, 1.0)
		var dir := Vector3(cos(a), sobe, sin(a)).normalized()
		var L := rng.randf_range(2.0, 2.9)
		galho(tr, rng, topo - Vector3(0, rng.randf_range(0.0, 0.6), 0), dir, L, 0.17, 2, alt, pontas)
	tr.index(); tr.generate_normals()
	var tronco := tr.commit()
	# copa: cartões de folhas em volta das pontas dos galhos
	var centro := Vector3.ZERO
	for p in pontas: centro += p[0]
	centro /= maxf(1.0, pontas.size())
	centro.y -= 0.4
	var fl := SurfaceTool.new(); fl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var raio := 0.0
	for p in pontas:
		var base: Vector3 = p[0]
		for i in 16:
			var off := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.8), rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.2, 1.25)
			var c := base + off
			raio = maxf(raio, Vector2(c.x, c.z).length())
			cartao(fl, rng, c, centro, rng.randf_range(1.0, 1.5), p[1])
	var folhas := fl.commit()
	return {tronco = tronco, folhas = folhas, raio = raio}

static func galho(tr: SurfaceTool, rng: RandomNumberGenerator, ini: Vector3, dir: Vector3, L: float, r0: float, nivel: int, alt: float, pontas: Array) -> void:
	var pts: Array = []; var rs: Array = []
	var p := ini; var d := dir
	var n := 5
	for i in n + 1:
		var t := i / float(n)
		pts.append(p); rs.append(lerpf(r0, r0 * 0.25, t))
		# curva para cima e um pouco aleatória
		d = (d + Vector3(rng.randf_range(-0.25, 0.25), 0.12, rng.randf_range(-0.25, 0.25))).normalized()
		p += d * (L / n)
	tubo(tr, pts, rs, alt)
	pontas.append([pts[n], balanco(pts[n], alt)])
	if nivel > 0:
		for k in rng.randi_range(2, 3):
			var j := rng.randi_range(2, n - 1)
			var nd := (d + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(0.0, 0.5), rng.randf_range(-0.9, 0.9))).normalized()
			galho(tr, rng, pts[j], nd, L * rng.randf_range(0.45, 0.65), rs[j] * 0.8, nivel - 1, alt, pontas)

# quanto cada ponto balança: nada no tronco de baixo, mais nas pontas altas e afastadas
static func balanco(p: Vector3, alt: float) -> float:
	if alt <= 0.0: return 0.0
	return clampf(smoothstep(alt * 0.55, alt + 2.5, p.y) * 0.7 + Vector2(p.x, p.z).length() * 0.12, 0.0, 1.0)

static func tubo(tr: SurfaceTool, pts: Array, rs: Array, alt: float) -> void:
	var n := pts.size()
	var up := Vector3.UP
	var prev_side := Vector3.RIGHT
	var base := []
	for i in n:
		var p: Vector3 = pts[i]
		var t: Vector3 = ((pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var side := prev_side - t * prev_side.dot(t)
		if side.length() < 1e-3: side = t.cross(Vector3.FORWARD)
		side = side.normalized(); prev_side = side
		var bi := t.cross(side)
		var sw := balanco(p, alt)
		var ring := []
		for k in ANEL + 1:
			var a := TAU * k / ANEL
			var o: Vector3 = (side * cos(a) + bi * sin(a)) * float(rs[i])
			ring.append([p + o, Vector2(float(k) / ANEL, p.y * 0.5)])
		base.append([ring, sw])
	var idx0 := -1
	for i in n - 1:
		for k in ANEL:
			var q := [base[i][0][k], base[i][0][k + 1], base[i + 1][0][k + 1], base[i + 1][0][k]]
			var sws := [base[i][1], base[i][1], base[i + 1][1], base[i + 1][1]]
			for j in [0, 1, 2, 0, 2, 3]:
				tr.set_color(Color(sws[j], 0, 0))
				tr.set_uv(q[j][1])
				tr.add_vertex(q[j][0])

static func cartao(fl: SurfaceTool, rng: RandomNumberGenerator, c: Vector3, centro: Vector3, tam: float, sw: float) -> void:
	# um cartão virado para um lado qualquer; a normal aponta para fora da copa (luz macia, como no tutorial)
	var nrm := (c - centro).normalized()
	var a := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
	var b := a.cross(nrm).normalized()
	if b.length() < 0.1: b = Vector3.RIGHT
	a = nrm.cross(b).normalized()
	a = a.slerp(b, rng.randf()) if rng.randf() < 0.5 else a
	b = a.cross(nrm.lerp(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(), 0.6)).normalized()
	var h := tam * 0.5
	var v := [c - a * h - b * h, c + a * h - b * h, c + a * h + b * h, c - a * h + b * h]
	var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	var tom := rng.randf()
	var dentro := clampf((c - centro).length() / 2.6, 0.0, 1.0)
	for j in [0, 1, 2, 0, 2, 3]:
		# R = balanço (mais que o galho), G = tom da folha, B = quão para fora da copa (sombra no miolo)
		fl.set_color(Color(clampf(sw + 0.25, 0.0, 1.0), tom, dentro))
		fl.set_normal(nrm)
		fl.set_uv(uv[j])
		fl.add_vertex(v[j])
