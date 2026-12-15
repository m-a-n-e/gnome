# Gera res://world/world.scn e res://world/grass.scn a partir do que foi exportado do protótipo (tools/data/world.json + world.bin).
# Rodar: godot --headless --path . --script res://tools/build_world.gd
extends SceneTree

var meta: Dictionary
var bin: FileAccess
var wroot: Node3D
var mats := {}

func _init() -> void:
	meta = JSON.parse_string(FileAccess.get_file_as_string("res://tools/data/world.json"))
	perfil = JSON.parse_string(FileAccess.get_file_as_string("res://world/casca_perfil.json"))
	raizes = (JSON.parse_string(FileAccess.get_file_as_string("res://tools/data/casca_info.json")) as Dictionary).colliders
	bin = FileAccess.open("res://tools/data/world.bin", FileAccess.READ)
	build_world()
	build_grass()
	print("PRONTO")
	quit()

func floats(i: int) -> PackedFloat32Array:
	var b: Array = meta.buffers[i]
	bin.seek(int(b[0]))
	return bin.get_buffer(int(b[1]) * 4).to_float32_array()

func hexc(h) -> Color:
	return Color.html(h) if h else Color(1, 1, 1)

# ---------- malhas ----------
var geo_cache := {}
func make_mesh(g: Dictionary) -> ArrayMesh:
	var key := str(g.pos)
	if geo_cache.has(key):
		return geo_cache[key]
	var n: int = int(g.count)
	var p := floats(int(g.pos)); var nr := floats(int(g.nor))
	var cs: int = int(g.get("colorSize", 0))
	var c := floats(int(g.col)) if g.has("col") else PackedFloat32Array()
	var cut := floats(int(g.cut)) if g.has("cut") else PackedFloat32Array()
	var V := PackedVector3Array(); V.resize(n)
	var N := PackedVector3Array(); N.resize(n)
	var C := PackedColorArray(); C.resize(n)
	var X := PackedFloat32Array()
	if cut.size() > 0: X.resize(n * 4)
	for t in range(0, n, 3):
		# Three.js usa sentido anti-horário para a frente; o Godot usa horário: troca o 2º e o 3º vértice
		for k in 3:
			var s: int = t + k
			var d: int = t + [0, 2, 1][k]
			V[d] = Vector3(p[s * 3], p[s * 3 + 1], p[s * 3 + 2])
			N[d] = Vector3(nr[s * 3], nr[s * 3 + 1], nr[s * 3 + 2])
			if cs == 3: C[d] = Color(c[s * 3], c[s * 3 + 1], c[s * 3 + 2], 1.0)
			elif cs == 4: C[d] = Color(c[s * 4], c[s * 4 + 1], c[s * 4 + 2], c[s * 4 + 3])
			else: C[d] = Color(1, 1, 1, 1)
			if cut.size() > 0:
				X[d * 4] = cut[s * 3]; X[d * 4 + 1] = cut[s * 3 + 1]; X[d * 4 + 2] = cut[s * 3 + 2]; X[d * 4 + 3] = 1.0
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_COLOR] = C
	var flags := 0
	if cut.size() > 0:
		arr[Mesh.ARRAY_CUSTOM0] = X
		flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
	geo_cache[key] = m
	return m

# ---------- materiais ----------
func shader_mat(path: String, params := {}) -> ShaderMaterial:
	var key := path + str(params)
	if mats.has(key):
		return mats[key]
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k in params:
		m.set_shader_parameter(k, params[k])
	mats[key] = m
	return m

func material_for(o: Dictionary) -> ShaderMaterial:
	var md: Dictionary = o.mat
	var kind: String = md.kind
	var p := {"rough": float(md.roughness)}
	if not md.vcol:
		p["tint"] = hexc(md.color)
	if md.emissive and md.emissive != "#000000" and float(md.emissiveIntensity) > 0.0:
		p["emission_color"] = hexc(md.emissive)
		p["emission_energy"] = float(md.emissiveIntensity)
		if md.glowV: p["glow_from_vcol"] = true
	match kind:
		"trunk": return shader_mat("res://shaders/trunk.gdshader")
		"cutclip": return shader_mat("res://shaders/cut_clip.gdshader", p)
		"tree": return shader_mat("res://shaders/tree.gdshader")
		"treeclip": return shader_mat("res://shaders/tree_clip.gdshader", p)
	if md.transparent and int(o.geo.get("colorSize", 3)) == 4:
		return shader_mat("res://shaders/ribbon.gdshader")
	if o.cls == "block":
		return shader_mat("res://shaders/block.gdshader", p)
	return shader_mat("res://shaders/vcol_front.gdshader" if int(md.side) == 0 else "res://shaders/vcol.gdshader", p)

func xf(a: Array) -> Transform3D:
	# matriz 4x4 do Three.js (por colunas) para Transform3D
	return Transform3D(Basis(Vector3(a[0], a[1], a[2]), Vector3(a[4], a[5], a[6]), Vector3(a[8], a[9], a[10])), Vector3(a[12], a[13], a[14]))

func node(o: Dictionary, name: String) -> GeometryInstance3D:
	var mesh := make_mesh(o.geo)
	var gi: GeometryInstance3D
	if o.has("instances"):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = o.has("icol")
		mm.mesh = mesh
		var n: int = int(o.instances)
		mm.instance_count = n
		var M := floats(int(o.mats))
		var K := floats(int(o.icol)) if o.has("icol") else PackedFloat32Array()
		for i in n:
			var a := []
			for k in 16: a.append(M[i * 16 + k])
			mm.set_instance_transform(i, xf(a))
			if mm.use_colors:
				mm.set_instance_color(i, Color(K[i * 3], K[i * 3 + 1], K[i * 3 + 2]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		gi = mi
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		gi = mi
	gi.name = name
	gi.material_override = material_for(o)
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if o.castShadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return gi

func group(parent: Node, name: String) -> Node3D:
	var g := Node3D.new()
	g.name = name
	parent.add_child(g)
	g.owner = wroot
	return g

func put(parent: Node, n: Node) -> void:
	parent.add_child(n)
	n.owner = wroot
	for c in n.get_children():
		_own(c)

func _own(n: Node) -> void:
	n.owner = wroot
	for c in n.get_children():
		_own(c)

# objetos sem nome, na ordem em que o gerador cria (os novos da casca já vêm com nome)
const UNNAMED := ["Chao", "ChaoDistante", "TroncoInterior", "ArcoDaPorta", "PostePortaLuz", "PostePorta", "PedrasDaEntrada",
	"Cogumelos0", "Cogumelos1", "Cogumelos2", "Cogumelos3", "Cogumelos4", "Cogumelos5", "Cogumelos6", "Cogumelos7", "Cogumelos8", "Cogumelos9", "Cogumelos10", "Cogumelos11", "Cogumelos12",
	"PedrasDoCaminho0", "PedrasDoCaminho1", "PedrasDoCaminho2", "PedrasDoCaminho3", "PedrasDoCaminho4", "PedrasDoCaminho5", "PedrasDoCaminho6", "PedrasDoCaminho7",
	"Pedrinhas", "FloresHastes", "FloresPetalas",
	"ArvoreGigante0", "ArvoreGigante1", "ArvoreGigante2", "ArvoreGigante3", "ArvoreGigante4", "ArvoreGigante5",
	"CarvalhoPerto", "CarvalhoLonge", "BetulaPerto", "BetulaLonge", "ChoupoPerto", "ChoupoLonge", "CerejeiraPerto", "CerejeiraLonge", "BordoPerto", "BordoLonge",
	"TerraDoCaminho", "PostesDoCaminho", "PostesDoCaminhoLuz", "PisoInterno", "PosteCentralELanternas", "LanternasInternasLuz"]
const GROUPS := {"Chao": "Terreno", "Pedrinhas": "Terreno", "Flores": "Terreno", "Cogumelos": "Cogumelos", "PedrasDo": "Caminho", "TerraDo": "Caminho",
	"PostesDo": "Caminho", "Arvore": "Arvores", "Carvalho": "Arvores", "Betula": "Arvores", "Choupo": "Arvores", "Cerejeira": "Arvores", "Bordo": "Arvores",
	"Piso": "Casa/Interior", "PosteCentral": "Casa/Interior", "LanternasInternas": "Casa/Interior"}

# ---------- casca do Tripo ----------
const FORA := ["TroncoInterior", "ArcoDaPorta", "PisoInterno", "PosteCentralELanternas", "LanternasInternasLuz", "PostePorta", "PostePortaLuz", "PostesDoCaminho", "PostesDoCaminhoLuz", "PedrasDaEntrada"]
const CASCA_ANTIGA := ["TroncoCasca", "TroncoTopo", "MusgoDoTopo", "GalhosECipos", "Folhinhas", "MusgoDaCasca", "Raizes", "MusgoDasRaizes", "PedraChave"]
var perfil: Dictionary
var raizes: Array

func casca_tripo() -> MeshInstance3D:
	var sc: Node = (load("res://assets/tronco/casca.glb") as PackedScene).instantiate()
	var src: MeshInstance3D = sc.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh: ArrayMesh = src.mesh
	var mi := MeshInstance3D.new()
	mi.name = "CascaTripo"
	mi.mesh = mesh
	mi.transform = src.global_transform if src.is_inside_tree() else _xf_chain(src)
	for s in mesh.get_surface_count():
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/trunk_tex.gdshader")
		var sm := mesh.surface_get_material(s)
		if sm is BaseMaterial3D and (sm as BaseMaterial3D).albedo_texture != null:
			var b := sm as BaseMaterial3D
			m.set_shader_parameter("albedo_tex", b.albedo_texture)
			m.set_shader_parameter("normal_tex", b.normal_texture)
			m.set_shader_parameter("rm_tex", b.roughness_texture)
			m.set_shader_parameter("use_tex", true)
			m.set_shader_parameter("use_wall_tex", true)
			m.set_shader_parameter("wall_tex", load("res://assets/interior/parede.png"))
		else:
			m.set_shader_parameter("use_tex", false)
		mi.set_surface_override_material(s, m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sc.free()
	return mi

func _xf_chain(n: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != null:
		if n is Node3D: t = (n as Node3D).transform * t
		n = n.get_parent()
	return t

func rim_mat(tex: bool) -> ShaderMaterial:
	var key := "rim%s" % tex
	if mats.has(key): return mats[key]
	var img := Image.create(360, 1, false, Image.FORMAT_RF)
	for k in 360: img.set_pixel(k, 0, Color(float(perfil.rim[k]), 0, 0))
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/trunk.gdshader")
	m.set_shader_parameter("use_rim", true)
	m.set_shader_parameter("rim_tex", ImageTexture.create_from_image(img))
	if tex:
		m.set_shader_parameter("use_wall_tex", true)
		m.set_shader_parameter("wall_tex", load("res://assets/interior/parede.png"))
	mats[key] = m
	return m

func dentro_da_casca(x: float, z: float, folga := 0.15) -> bool:
	var pa := Rules.polar(x, z)
	if pa.x < Rules.rout(pa.y) + folga: return true
	for t in raizes:
		if Vector2(x - t[0], z - t[1]).length() < float(t[2]) + folga: return true
	return false

# cogumelos que ficariam dentro do tronco/raízes novos (ou boiando onde eram as raízes antigas) saem
func fora_da_casca(gi: GeometryInstance3D) -> GeometryInstance3D:
	if not gi is MultiMeshInstance3D: return gi
	var mm := (gi as MultiMeshInstance3D).multimesh
	var keep := []
	for i in mm.instance_count:
		var t := mm.get_instance_transform(i)
		var o := t.origin
		if dentro_da_casca(o.x, o.z, 0.25): continue
		if Vector2(o.x, o.z).length() < 16.0 and o.y > Rules.ground_y(o.x, o.z) + 0.12:
			t.origin.y = Rules.ground_y(o.x, o.z) - 0.02
		keep.append([t, mm.get_instance_color(i) if mm.use_colors else Color.WHITE])
	if keep.size() == mm.instance_count: return gi
	var n := MultiMesh.new()
	n.transform_format = MultiMesh.TRANSFORM_3D; n.use_colors = mm.use_colors; n.mesh = mm.mesh
	n.instance_count = keep.size()
	for i in keep.size():
		n.set_instance_transform(i, keep[i][0])
		if n.use_colors: n.set_instance_color(i, keep[i][1])
	(gi as MultiMeshInstance3D).multimesh = n
	return gi

# ---------- objetos do Tripo ----------
func prop(path: String, cut := false, glow := 0.0) -> MeshInstance3D:
	var sc: Node = (load(path) as PackedScene).instantiate()
	var src: MeshInstance3D = sc.find_children("*", "MeshInstance3D", true, false)[0]
	var mi := MeshInstance3D.new()
	mi.mesh = src.mesh
	mi.set_meta("base", Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO) * _xf_chain(src))
	for s in src.mesh.get_surface_count():
		var sm := src.mesh.surface_get_material(s)
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/prop.gdshader")
		if sm is BaseMaterial3D:
			var b := sm as BaseMaterial3D
			m.set_shader_parameter("albedo_tex", b.albedo_texture)
			if b.normal_texture: m.set_shader_parameter("normal_tex", b.normal_texture); m.set_shader_parameter("has_normal", true)
			if b.roughness_texture: m.set_shader_parameter("rm_tex", b.roughness_texture)
		m.set_shader_parameter("cut", cut); m.set_shader_parameter("glow", glow)
		mi.set_surface_override_material(s, m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sc.free()
	return mi

func prop_aabb(mi: MeshInstance3D) -> AABB:
	return (mi.get_meta("base") as Transform3D) * mi.mesh.get_aabb()

# transformação que leva o objeto (já com a base do glTF) para dentro da caixa [lo, hi]
func fit(mi: MeshInstance3D, lo: Vector3, hi: Vector3, uniform := true) -> Transform3D:
	var bb := prop_aabb(mi)
	var s := (hi - lo) / bb.size
	if uniform:
		var u := minf(s.x, minf(s.y, s.z)); s = Vector3(u, u, u)
	var c_box := (lo + hi) / 2.0
	var c_bb := bb.position + bb.size / 2.0
	var t := Transform3D(Basis.from_scale(s), Vector3.ZERO)
	t.origin = Vector3(c_box.x - c_bb.x * s.x, lo.y - bb.position.y * s.y, c_box.z - c_bb.z * s.z)
	return t * (mi.get_meta("base") as Transform3D)

func scaled_to_height(mi: MeshInstance3D, h: float) -> Transform3D:
	var bb := prop_aabb(mi)
	var u := h / bb.size.y
	var t := Transform3D(Basis.from_scale(Vector3(u, u, u)), Vector3(0, -bb.position.y * u, 0))
	return t * (mi.get_meta("base") as Transform3D)

# moldura, degraus e poste da porta, no referencial da porta fechada (x ao longo da porta, z para fora)
func montar_casa(g: Node3D, door_xf: Transform3D) -> void:
	var cp: Dictionary = perfil.get("casa", {})
	var mol := prop("res://assets/casa/moldura.glb", true)
	mol.name = "MolduraDaPorta"
	var a: Array = cp.get("moldura", [-0.62, -0.03, -0.12, 3.15, 3.32, 0.42])
	mol.transform = door_xf * fit(mol, Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), false)
	put(g, mol)
	var deg := prop("res://assets/casa/degraus.glb")
	deg.name = "Degraus"
	var b: Array = cp.get("degraus", [0.0, -0.45, 0.25, 2.53, 0.12, 1.75, 0.0])
	var rot := Transform3D(Basis(Vector3.UP, deg_to_rad(float(b[6]))), Vector3.ZERO)
	var dt := fit(deg, Vector3(-1, -1, -1), Vector3(1, 1, 1))   # normaliza e gira antes de encaixar
	deg.set_meta("base", rot * dt)
	deg.transform = door_xf * fit(deg, Vector3(b[0], b[1], b[2]), Vector3(b[3], b[4], b[5]), false)
	put(g, deg)
	var pp := prop("res://assets/casa/poste.glb", false, 2.2)
	pp.name = "PosteDaPorta"
	var c: Array = cp.get("poste", [-1.55, -0.3, 1.25, 4.4])
	pp.transform = door_xf * Transform3D(Basis(Vector3.UP, PI), Vector3(c[0], c[1], c[2])) * scaled_to_height(pp, float(c[3]))
	put(g, pp)
	var lz := OmniLight3D.new(); lz.name = "LuzDoPoste"
	lz.position = lantern_point(pp, scaled_to_height(pp, float(c[3])), "lant_frac_poste", [0.2, 0.62, 0.5])
	lz.light_color = Color.html("#ffa552"); lz.light_energy = 14.0 / PI; lz.omni_range = 18.0; lz.omni_attenuation = 1.5
	put(g, lz)
	# janelas e lanternas na parede de dentro
	var gi := group(g, "ItensDaParede")
	var k := 0
	for w in cp.get("janelas", [[60.0, 2.1], [150.0, 2.1], [215.0, 2.1], [270.0, 2.1], [105.0, 6.2], [240.0, 6.2], [20.0, 6.2]]):
		var jn := prop("res://assets/casa/janela.glb", true, 1.6)
		jn.name = "Janela%d" % k; k += 1
		var ang: float = w[0]; var d := -Rules.at(ang, 1.0, 0.0)
		var f := fit(jn, Vector3(-0.75, 0.0, -0.12), Vector3(0.75, 1.4, 0.12))
		var bbj := f * jn.mesh.get_aabb()
		var rj := Basis(Vector3.UP, atan2(d.x, d.z))
		var wallp := Rules.at(ang, rin_at(ang, float(w[1])) - 0.02, float(w[1]) - 0.7)
		jn.transform = Transform3D(rj, wallp - rj * Vector3(0, 0, bbj.position.z)) * f
		put(gi, jn)
	k = 0
	for w in cp.get("lanternas", [[25.0, 1.9], [125.0, 1.9], [195.0, 1.9], [295.0, 1.9]]):
		var ln := prop("res://assets/casa/lanterna.glb", true, 2.2)
		ln.name = "Lanterna%d" % k; k += 1
		var ang: float = w[0]
		ln.transform = lanterna_xf(ln, ang, float(w[1]))
		put(gi, ln)
		lanternas_pos.append(lantern_point(ln, scaled_to_height(ln, 1.15), "lant_frac_parede", [0.22, 0.4, 0.5]))

var lanternas_pos: Array = []

# lanterna de parede: placa atrás (-z do modelo) encostada na parede, lanterna virada para o centro
func lanterna_xf(ln: MeshInstance3D, ang: float, y: float) -> Transform3D:
	var f := scaled_to_height(ln, 1.15)
	var bb := f * ln.mesh.get_aabb()
	var d := -Rules.at(ang, 1.0, 0.0)
	var rot := Basis(Vector3.UP, atan2(d.x, d.z))
	var wall := Rules.at(ang, rin_at(ang, y + 0.6) - 0.02, y)
	return Transform3D(rot, wall - rot * Vector3((bb.position.x + bb.end.x) / 2.0, 0, bb.position.z)) * f

# raio da parede de dentro num ângulo e altura (tabela medida no Blender)
func rin_at(ang: float, y: float) -> float:
	var hs: Array = perfil.rin_h
	var k := 0
	while k < hs.size() - 2 and float(hs[k + 1]) < y: k += 1
	var t := clampf((y - float(hs[k])) / (float(hs[k + 1]) - float(hs[k])), 0.0, 1.0)
	var i := posmod(roundi(ang), 360)
	var a0: float = perfil.rin["%.2f" % float(hs[k])][i]
	var a1: float = perfil.rin["%.2f" % float(hs[k + 1])][i]
	return lerpf(a0, a1, t)

# piso: polígono seguindo a parede de dentro no chão (um pouco para dentro da parede)
func piso_interno() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rr: Array = perfil.rin["0.05"]; var rm: Array = perfil.rin["0.80"]
	var fr := func(k: int) -> float: return minf(minf(float(rr[k % 360]), float(rm[k % 360])), minf(Rules.rout(float(k)) - 0.2, Rules.RW + 0.75)) + 0.12
	for k in 360:
		var r0: float = fr.call(k)
		var r1: float = fr.call(k + 1)
		for p in [Vector3.ZERO, Rules.at(float(k + 1), r1, 0.0), Rules.at(float(k), r0, 0.0)]:
			st.set_normal(Vector3.UP); st.add_vertex(p)
	var mi := MeshInstance3D.new(); mi.name = "PisoInterno"
	mi.mesh = st.commit()
	var fm := ShaderMaterial.new(); fm.shader = load("res://shaders/floor_tex.gdshader")
	fm.set_shader_parameter("floor_tex", load("res://assets/interior/piso.png"))
	mi.material_override = fm
	return mi

# ponto do vidro da lanterna, no espaço do nó (transform = lugar * f); frações da caixa medidas no modelo
func lantern_point(mi: MeshInstance3D, f: Transform3D, key: String, dflt: Array) -> Vector3:
	var bb := f * mi.mesh.get_aabb()
	var q: Array = perfil.get("casa", {}).get(key, dflt)
	var p := bb.position + bb.size * Vector3(q[0], q[1], q[2])
	return mi.transform * (f.affine_inverse() * p)

func postes_do_caminho(g: Node3D, lamps: Array) -> Array:
	var bases := []
	for t in meta.treeGrid:
		if absf(float(t.r) - 0.70) < 0.01 and absf(float(t.c) - 0.3) < 0.01 and Vector2(t.x, t.z).length() > 12.0:
			bases.append(Vector2(t.x, t.z))
	var luz := []
	var gp := group(g, "PostesDoCaminho")
	for k in bases.size():
		var bp: Vector2 = bases[k]
		var lv: Array = lamps[mini(k, lamps.size() - 1)]
		var d := (Vector2(lv[0], lv[2]) - bp).normalized()
		var pm := prop("res://assets/casa/poste.glb", false, 2.2)
		pm.name = "Poste%d" % k
		var f := scaled_to_height(pm, 6.0)
		var rot := Basis(Vector3.UP, atan2(d.y, -d.x))   # braço (-x do modelo) para o lado do caminho
		pm.transform = Transform3D(rot, Vector3(bp.x, Rules.ground_y(bp.x, bp.y) - 0.1, bp.y)) * f
		put(gp, pm)
		luz.append(lantern_point(pm, f, "lant_frac_poste", [0.2, 0.62, 0.5]))
	return luz

func luzes_internas(g: Node3D) -> void:
	var k := 0
	for p in lanternas_pos:
		var l := OmniLight3D.new(); l.name = "LanternaDentro%d" % k; k += 1
		l.position = p; l.light_color = Color.html("#ffa552"); l.light_energy = 7.0 / PI
		l.omni_range = 10.0; l.omni_attenuation = 1.5
		put(g, l)

func build_world() -> void:
	wroot = Node3D.new()
	wroot.name = "World"
	var g_ground := group(wroot, "Terreno")
	var g_house := group(wroot, "Casa")
	var g_inside := group(g_house, "Interior")
	var g_blocks := group(g_inside, "Blocos")
	var g_wall := group(g_house, "ItensDaParede")
	var g_mush := group(wroot, "Cogumelos")
	var g_path := group(wroot, "Caminho")
	var g_trees := group(wroot, "Arvores")
	var g_lights := group(wroot, "Luzes")
	var objs: Array = meta.objects
	var wall_i := 0; var unnamed_i := 0
	var nodes := {"Terreno": g_ground, "Casa": g_house, "Casa/Interior": g_inside, "Cogumelos": g_mush, "Caminho": g_path, "Arvores": g_trees}
	for i in objs.size():
		var o: Dictionary = objs[i]
		match o.cls:
			"car", "door":
				continue
			"block":
				continue   # interior vazio: sem escada e andares
				var n := node(o, str(o.block).replace(" ", "_").capitalize().replace(" ", ""))
				n.set_meta("block_name", o.block)
				put(g_blocks, n)
				continue
			"wall":
				continue   # itens antigos da parede: trocados pelas janelas/lanternas do Tripo
				var g := Node3D.new(); g.name = "Item%d" % wall_i; wall_i += 1
				g.transform = xf(o.group)
				var n := node(o, "Malha")
				n.transform = xf(o.local)
				g.add_child(n)
				put(g_wall, g)
				continue
		var name: String = o.name
		if name == "":
			name = UNNAMED[unnamed_i]; unnamed_i += 1
		if name in CASCA_ANTIGA or name in FORA:
			continue
		if name.begins_with("Cogumelos"):
			put(nodes[GROUPS["Cogumelos"]], fora_da_casca(node(o, name)))
			continue
		var parent: Node = g_house
		for k in GROUPS:
			if name.begins_with(k): parent = nodes[GROUPS[k]]
		var nd := node(o, name)
		if name == "TroncoInterior":
			nd.material_override = rim_mat(true)
		elif name == "ArcoDaPorta":
			nd.material_override = rim_mat(false)
		elif name == "PisoInterno":
			var fm := ShaderMaterial.new(); fm.shader = load("res://shaders/floor_tex.gdshader")
			fm.set_shader_parameter("floor_tex", load("res://assets/interior/piso.png"))
			nd.material_override = fm
		put(parent, nd)
	put(g_house, casca_tripo())
	put(g_inside, piso_interno())
	assert(unnamed_i == UNNAMED.size(), "objetos sem nome: %d (esperado %d)" % [unnamed_i, UNNAMED.size()])
	# porta: dobradiça + folha
	var D: Dictionary = meta.door
	var door := Node3D.new(); door.name = "Porta"
	door.position = Vector3(D.hingeL[0], D.hingeL[1], D.hingeL[2]) + Rules.at(Rules.DA, float(perfil.door_shift), 0.0)
	door.rotation.y = float(D.doorBase)
	door.set_meta("doorW", D.doorW); door.set_meta("doorBase", D.doorBase); door.set_meta("OPEN", D.OPEN)
	var folha := prop("res://assets/casa/folha.glb", true)
	folha.name = "Folha"
	folha.transform = fit(folha, Vector3(0.03, 0.0, -0.12), Vector3(2.50, 2.47, 0.12), false)
	door.add_child(folha)
	put(g_house, door)
	montar_casa(g_house, door.transform)
	# luzes fixas (a da porta e as lanternas de dentro); os postes do caminho ganham uma luz cada
	var lamps: Array = meta.lamps
	var li := 0
	for L in meta.lights:
		var pos := Vector3(L.pos[0], L.pos[1], L.pos[2])
		var is_pool := false
		for v in lamps:
			if pos.distance_to(Vector3(v[0], v[1], v[2])) < 0.01: is_pool = true
		if is_pool: continue
		if Vector2(pos.x, pos.z).length() < 12.0: continue   # luzes antigas de dentro e do poste da porta
		var l := OmniLight3D.new(); l.name = "Luz%d" % li; li += 1
		l.position = pos; l.light_color = Color.html(L.color); l.light_energy = float(L.intensity) / PI
		l.omni_range = float(L.distance); l.omni_attenuation = float(L.decay)
		put(g_lights, l)
	var poste_luz := postes_do_caminho(g_path, lamps)
	luzes_internas(g_lights)
	var g_pl := group(g_lights, "PostesDoCaminho")
	for k in lamps.size():
		var v: Array = lamps[k]
		var l := OmniLight3D.new(); l.name = "Poste%d" % k
		l.position = poste_luz[k] if k < poste_luz.size() else Vector3(v[0], v[1], v[2])
		l.light_color = Color.html("#ffa552"); l.light_energy = 14.0 / PI
		l.omni_range = 20.0; l.omni_attenuation = 1.5
		l.distance_fade_enabled = true; l.distance_fade_begin = 40.0; l.distance_fade_length = 8.0
		put(g_pl, l)
	# carro com rig
	put(wroot, build_car())
	var ps := PackedScene.new()
	ps.pack(wroot)
	var err := ResourceSaver.save(ps, "res://world/world.scn", ResourceSaver.FLAG_COMPRESS)
	print("world.scn ", err)

func build_car() -> Node3D:
	var C: Dictionary = meta.car
	var car := Node3D.new(); car.name = "Carro"
	car.position = Vector3(C.x, 0, C.z); car.rotation.y = float(C.yaw)
	var chassis := Node3D.new(); chassis.name = "Chassi"; car.add_child(chassis)
	var steer_g := Node3D.new(); steer_g.name = "Volante"; steer_g.position = Vector3(0, 1.2, 0.22); steer_g.rotation.x = -0.6; chassis.add_child(steer_g)
	for o in meta.objects:
		if o.cls != "car": continue
		var role: String = o.role
		if role == "body": chassis.add_child(node(o, "Carroceria"))
		elif role == "glow": chassis.add_child(node(o, "Lanternas"))
		elif role == "column": chassis.add_child(node(o, "Coluna"))
		elif role == "steer":
			var s := node(o, "Giro"); steer_g.add_child(s)
			for h in [["MaoE", 0.23], ["MaoD", -0.23]]:
				var m := Marker3D.new(); m.name = h[0]; m.position = Vector3(h[1], 0, 0.02); s.add_child(m)
		elif role.begins_with("wheel"):
			var k := int(role.substr(5))
			var pos: Vector3 = [Vector3(1.05, 0.5, 1.25), Vector3(-1.05, 0.5, 1.25), Vector3(1.05, 0.5, -1.25), Vector3(-1.05, 0.5, -1.25)][k]
			var w := Node3D.new(); w.name = "Roda%d" % k; w.position = pos; car.add_child(w)
			w.add_child(node(o, "Giro"))
	var lt := OmniLight3D.new(); lt.name = "Farol"; lt.position = Vector3(0, 1.1, 2.6); lt.light_color = Color.html("#ffb766"); lt.light_energy = 0.0
	lt.omni_range = 14.0; lt.omni_attenuation = 1.4; chassis.add_child(lt)
	return car

# ---------- grama: pedaços de 6 m, cada um com versão perto (tufos densos) e longe (tufos leves) ----------
func build_grass() -> void:
	wroot = Node3D.new(); wroot.name = "Grama"
	var G: Dictionary = meta.grass
	var near := make_mesh(G.near); var far := make_mesh(G.far)
	var mat := shader_mat("res://shaders/grass.gdshader")
	for ch in G.chunks:
		var M := floats(int(ch.m)); var K := floats(int(ch.k)); var n: int = int(ch.n)
		var trs := []; var cols := []
		for i in n:
			var a := []
			for k in 16: a.append(M[i * 16 + k])
			var t := xf(a)
			if dentro_da_casca(t.origin.x, t.origin.z, 0.1): continue
			trs.append(t); cols.append(Color(K[i * 3], K[i * 3 + 1], K[i * 3 + 2]))
		n = trs.size()
		if n == 0: continue
		for lod in ["P", "L"]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
			mm.mesh = near if lod == "P" else far
			mm.instance_count = n
			for i in n:
				mm.set_instance_transform(i, trs[i])
				mm.set_instance_color(i, cols[i])
			var mi := MultiMeshInstance3D.new()
			mi.name = "%s_%s" % [str(ch.key).replace(",", "_").replace("-", "m"), lod]
			mi.multimesh = mm; mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visible = lod == "L"
			mi.set_meta("center", Vector3(ch.c[0], ch.c[1], ch.c[2]))
			mi.set_meta("count", n)
			wroot.add_child(mi); mi.owner = wroot
	var ps := PackedScene.new(); ps.pack(wroot)
	print("grass.scn ", ResourceSaver.save(ps, "res://world/grass.scn", ResourceSaver.FLAG_COMPRESS))
