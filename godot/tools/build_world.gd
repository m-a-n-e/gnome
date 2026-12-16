# Gera res://world/world.scn e res://world/grass.scn a partir do que foi exportado do protótipo (tools/data/world.json + world.bin).
# Rodar: godot --headless --path . --script res://tools/build_world.gd
extends SceneTree

var meta: Dictionary
var bin: FileAccess
var wroot: Node3D
var mats := {}

func _init() -> void:
	meta = JSON.parse_string(FileAccess.get_file_as_string("res://tools/data/world.json"))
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
	if float(md.get("bump", 0.0)) > 0.0: p["bump"] = float(md.bump)
	if not md.vcol:
		p["tint"] = hexc(md.color)
	if md.emissive and md.emissive != "#000000" and float(md.emissiveIntensity) > 0.0:
		p["emission_color"] = hexc(md.emissive)
		p["emission_energy"] = float(md.emissiveIntensity)
		if md.glowV: p["glow_from_vcol"] = true
	# vidro antes de tudo (os vidros dos postes também têm plano de recorte)
	if md.transparent and int(o.geo.get("colorSize", 3)) != 4 and float(md.opacity) < 1.0:
		var gp := {"tint": hexc(md.color), "alpha": float(md.opacity), "rough": float(md.roughness)}
		if p.has("emission_color"): gp["emission_color"] = p.emission_color; gp["emission_energy"] = p.emission_energy
		return shader_mat("res://shaders/glass.gdshader", gp)
	match kind:
		"trunk": return shader_mat("res://shaders/vcol.gdshader", p)
		"cutclip": return shader_mat("res://shaders/vcol.gdshader", p)  # parede, porta e janelas: sem corte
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
const UNNAMED := ["Chao", "ChaoDistante", "Tronco", "MusgoDoTopo", "ArcoDaPorta", "PlacasDeCasca", "PostePortaLuz", "RaizesEPostePorta", "PedrasDaEntrada",
	"Cogumelos0", "Cogumelos1", "Cogumelos2", "Cogumelos3", "Cogumelos4", "Cogumelos5", "Cogumelos6", "Cogumelos7", "Cogumelos8", "Cogumelos9", "Cogumelos10", "Cogumelos11", "Cogumelos12",
	"PedrasDoCaminho0", "PedrasDoCaminho1", "PedrasDoCaminho2", "PedrasDoCaminho3", "PedrasDoCaminho4", "PedrasDoCaminho5", "PedrasDoCaminho6", "PedrasDoCaminho7",
	"Pedrinhas", "FloresHastes", "FloresPetalas",
	"ArvoreGigante0", "ArvoreGigante1", "ArvoreGigante2", "ArvoreGigante3", "ArvoreGigante4", "ArvoreGigante5",
	"CarvalhoPerto", "CarvalhoLonge", "BetulaPerto", "BetulaLonge", "ChoupoPerto", "ChoupoLonge", "CerejeiraPerto", "CerejeiraLonge", "BordoPerto", "BordoLonge",
	"TerraDoCaminho", "PostesDoCaminho", "PostesDoCaminhoLuz", "PisoInterno", "PosteCentralELanternas", "LanternasInternasLuz"]
const GROUPS := {"Chao": "Terreno", "PedrinhasDo": "Caminho", "Pedrinhas": "Terreno", "Flores": "Terreno", "Cogumelos": "Cogumelos", "PedrasDo": "Caminho", "TerraDo": "Caminho",
	"PostesDo": "Caminho", "Arvore": "Arvores", "Carvalho": "Arvores", "Betula": "Arvores", "Choupo": "Arvores", "Cerejeira": "Arvores", "Bordo": "Arvores",
	"Piso": "Casa/Interior", "PosteCentral": "Casa/Interior", "LanternasInternas": "Casa/Interior"}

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
				var n := node(o, str(o.block).replace(" ", "_").capitalize().replace(" ", ""))
				n.set_meta("block_name", o.block)
				put(g_blocks, n)
				continue
			"wall":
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
		var parent: Node = g_house
		for k in GROUPS:
			if name.begins_with(k): parent = nodes[GROUPS[k]]
		put(parent, node(o, name))
	assert(unnamed_i == UNNAMED.size(), "objetos sem nome: %d (esperado %d)" % [unnamed_i, UNNAMED.size()])
	# porta: dobradiça + folha
	var D: Dictionary = meta.door
	var door := Node3D.new(); door.name = "Porta"
	door.position = Vector3(D.hingeL[0], D.hingeL[1], D.hingeL[2])
	door.rotation.y = float(D.doorBase)
	door.set_meta("doorW", D.doorW); door.set_meta("doorBase", D.doorBase); door.set_meta("OPEN", D.OPEN)
	for o in objs:
		if o.cls == "door":
			var n := node(o, "Folha"); n.transform = xf(o.local); door.add_child(n)
	put(g_house, door)
	# luzes fixas (a da porta e as lanternas de dentro); os postes do caminho ganham uma luz cada
	var lamps: Array = meta.lamps
	var li := 0
	for L in meta.lights:
		var pos := Vector3(L.pos[0], L.pos[1], L.pos[2])
		var is_pool := false
		for v in lamps:
			if pos.distance_to(Vector3(v[0], v[1], v[2])) < 0.01: is_pool = true
		if is_pool: continue
		var l := OmniLight3D.new(); l.name = ("Janela%d" if str(L.get("name", "")) == "LuzJanela" else "Luz%d") % li; li += 1
		l.shadow_enabled = true  # a luz não atravessa a parede do tronco
		if str(L.get("name", "")) == "LuzJanela": l.set_meta("base", float(L.intensity) / PI)
		l.position = pos; l.light_color = Color.html(L.color); l.light_energy = float(L.intensity) / PI
		l.omni_range = float(L.distance); l.omni_attenuation = float(L.decay)
		put(g_lights, l)
	var g_pl := group(g_lights, "PostesDoCaminho")
	for k in lamps.size():
		var v: Array = lamps[k]
		var l := OmniLight3D.new(); l.name = "Poste%d" % k
		l.position = Vector3(v[0], v[1], v[2]); l.light_color = Color.html("#ffa552"); l.light_energy = 14.0 / PI
		l.omni_range = 20.0; l.omni_attenuation = 1.5
		l.distance_fade_enabled = true; l.distance_fade_begin = 40.0; l.distance_fade_length = 8.0
		l.shadow_enabled = Vector2(v[0], v[2]).length() < 32.0  # os perto da casa não iluminam através da parede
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
		elif role == "glass": chassis.add_child(node(o, "Vidros"))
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
	var lt := OmniLight3D.new(); lt.name = "Farol"; lt.position = Vector3(0, 1.1, 2.6); lt.light_color = Color.html("#ffb766"); lt.light_energy = 0.0; lt.shadow_enabled = true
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
		var trs := []
		for i in n:
			var a := []
			for k in 16: a.append(M[i * 16 + k])
			trs.append(xf(a))
		for lod in ["P", "L"]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
			mm.mesh = near if lod == "P" else far
			mm.instance_count = n
			for i in n:
				mm.set_instance_transform(i, trs[i])
				mm.set_instance_color(i, Color(K[i * 3], K[i * 3 + 1], K[i * 3 + 2]))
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
