# Terreno: morros suaves (estilo papel de parede antigo do Windows).
# A mesma função está em shaders/terreno.gdshaderinc: as duas precisam ficar iguais.
class_name Terreno

const A := 1.7          # amplitude geral dos morros
const TAM := 1000.0      # lado do terreno (m)
# (o limite do mundo agora é o paredão: scripts/paredao.gd)

static func h(x: float, z: float) -> float:
	return A * (2.4 * sin(x * 0.021 + 0.6) * cos(z * 0.017 - 0.3)
		+ 1.3 * sin((x * 0.6 + z) * 0.033 + 1.7)
		+ 0.7 * cos((x - z * 0.8) * 0.051 + 0.4)
		+ 0.35 * sin(x * 0.083 + z * 0.061 + 2.1))

static func normal(x: float, z: float) -> Vector3:
	var e := 0.25
	return Vector3(h(x - e, z) - h(x + e, z), 2.0 * e, h(x, z - e) - h(x, z + e)).normalized()

# malha do chão: mais densa perto do centro do que nas bordas
static func malha() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xs: Array[float] = []
	var x := -TAM / 2.0
	while x < TAM / 2.0:
		xs.append(x)
		# o relevo é suave (ondas de 70 m ou mais): 2,5 m entre vértices já fica a menos de 1 cm do certo
		x += 2.5 if absf(x) < 120.0 else (5.0 if absf(x) < 290.0 else 20.0)
	xs.append(TAM / 2.0)
	var n := xs.size()
	for j in n:
		for i in n:
			var px: float = xs[i]; var pz: float = xs[j]
			st.set_normal(normal(px, pz))
			st.add_vertex(Vector3(px, h(px, pz), pz))
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i; var b := a + 1; var c := a + n; var d := c + 1
			st.add_index(a); st.add_index(b); st.add_index(c)
			st.add_index(b); st.add_index(d); st.add_index(c)
	return st.commit()
