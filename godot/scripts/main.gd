# Gnomo no Campo — um campo de grama com morros suaves e o gnomo.
# Tudo é montado aqui: céu, sol, chão, grama (com vento e rastro), gnomo e câmera em terceira pessoa.
extends Node3D

const VJ := 7.4          # impulso do pulo
const G := 20.0          # gravidade
const ANDA := 3.2
const CORRE := 5.2

var cam: Camera3D
var pos_mat: ShaderMaterial
var sun: DirectionalLight3D
var hero: Node3D
var ap: AnimationPlayer
var cur_anim := ""
var chao_mat: ShaderMaterial
var paredao_mats: Array = []
var cam_sobe := 0.0   # quanto a câmera subiu para fugir de um obstáculo perto do gnomo
var cam_gira := 0.0   # quanto ela girou para o lado para contornar o obstáculo
var cam_teto := Vector3.ZERO   # posição da câmera presa no alto, dentro da casa
var controle_yaw := 0.0   # direção usada pelos controles (a da câmera de verdade)
var cogumelo_malhas: Array = []
var grama: Array = []   # [{mi, mat, passo}]
var barba: SpringBoneSimulator3D
var pulo_andando := false
var prep_t := 0.0
const PREP_T := 0.11            # antecipação do pulo (s): curta para o controle continuar rápido
const SALTO_PREP_DUR := 5.0 / 24.0
const SALTO_QUEDA_DUR := 12.0 / 24.0
var pose_salto: PoseSalto
var corpo_mole: CorpoMole
var mole_e := 0.0; var mole_ev := 0.0          # estica/achata e sua velocidade
var mole_i := Vector2.ZERO; var mole_iv := Vector2.ZERO   # inclinação e sua velocidade
var vel_ant := Vector3.ZERO
const PASSO_NO_AR := 0.8   # tamanho do passo das pernas no ar (1 = igual à caminhada)
var chapeu: SpringBoneSimulator3D
const CHAPEU_RIGIDEZ := 1.2
const CHAPEU_VENTO := 0.5   # força do vento no chapéu durante o pulo
var pos_ant := Vector3.ZERO
var vento_chapeu := Vector3.ZERO
const BARBA_RIGIDEZ := 4.5
const BARBA_ANIM := 0.45   # quanto do balanço da barba que vem das animações fica (0 a 1)
var copas: Array = []    # [centro da copa, meia-medida, altura do chão] de cada árvore (folhas caindo)
var folhas_caindo: Array = []
var folhas_t := 0.0
var troncos: Array = []  # [Vector2 posição, raio] para o gnomo não atravessar
var ui_dica: Label
var ui_hora: Label

# ---------- dia e noite (céu procedural) ----------
const HORA_SEG := 40.0   # segundos reais por hora do jogo (um dia = 16 min)
var hora := 9.0
var dia := 0          # conta os dias; uma noite em cada 7 tem aurora boreal
const NOITE_AURORA := 0   # qual noite da semana tem aurora (0 = a primeira)
var ceu_mat: ShaderMaterial
var env: Environment
var lua: DirectionalLight3D
var luz_aurora: DirectionalLight3D
var noite_k := 0.0

# ---------- gnomo ----------
var P := {x = 0.0, y = 0.0, z = 0.0, vy = 0.0, ground = true, face = 0.0}
var jump_q := false
var land_t := 0.0
var shown := 0.0

# ---------- câmera ----------
var out_yaw := PI
var out_yaw_vel := 0.0
var out_pitch := 0.32
var out_dist := 5.5
var last_look := -9.0
var cam_ds := 5.5
var ttime := 0.0
var pronto := false   # vira true quando terminar de montar (as fotos das árvores levam alguns quadros)

# ---------- rastro na grama ----------
var rastro: Array = []        # {a: Vector4, b: Vector4}
var rastro_t := 0.0
var rastro_p := Vector2.ZERO  # onde o último pedaço do gnomo terminou

func _ready() -> void:
	randomize()
	montar_ambiente()
	montar_chao()
	if not OS.has_environment("SEM_PAREDAO"): montar_paredao()
	montar_grama()
	await montar_arvores()
	montar_cogumelos()
	montar_casa()
	montar_folhas_caindo()
	montar_gnomo()
	montar_ui()
	ciclo()
	P.x = 0.0; P.z = 0.0; P.y = Terreno.h(0, 0); shown = P.y
	rastro_p = Vector2(P.x, P.z)
	view()
	pronto = true

# ================= montagem =================
func montar_ambiente() -> void:
	env = Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/ceu.gdshader")
	sky.sky_material = sm; ceu_mat = sm
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL; sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure = 1.05; env.tonemap_white = 5.0
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.62, 0.82, 0.70); env.fog_depth_begin = 25.0; env.fog_depth_end = 300.0; env.fog_depth_curve = 1.6
	env.fog_sky_affect = 0.0
	env.glow_enabled = true; env.glow_intensity = 0.25; env.glow_bloom = 0.0; env.glow_hdr_threshold = 1.6
	env.adjustment_enabled = true; env.adjustment_saturation = 1.08; env.adjustment_contrast = 1.0
	# sombra de contato (oclusão de ambiente em tela): pé das árvores, debaixo do gnomo, dobras da grama
	env.ssao_enabled = true; env.ssao_radius = 1.2; env.ssao_intensity = 1.6; env.ssao_power = 1.4
	env.ssao_detail = 0.5; env.ssao_light_affect = 0.15
	env.glow_bloom = 0.04; env.glow_strength = 1.1
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun = DirectionalLight3D.new(); sun.name = "Sol"
	sun.light_color = Color(1.0, 0.98, 0.92); sun.light_energy = 1.1
	sun.shadow_enabled = true; sun.directional_shadow_max_distance = 60.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.3   # faixa de perto com bastante detalhe (~18 m)
	sun.shadow_blur = 1.5
	add_child(sun)
	lua = DirectionalLight3D.new(); lua.name = "Lua"
	lua.light_color = Color(0.62, 0.72, 1.0); lua.shadow_enabled = true; lua.directional_shadow_max_distance = 50.0
	lua.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(lua)
	# luz colorida da aurora: vem do norte, alto, sem sombra
	luz_aurora = DirectionalLight3D.new(); luz_aurora.name = "LuzDaAurora"; luz_aurora.shadow_enabled = false
	add_child(luz_aurora)
	luz_aurora.look_at_from_position(Vector3.ZERO, -Vector3(0.0, 0.75, 0.66).normalized(), Vector3.UP)
	cam = Camera3D.new(); cam.fov = 60.0; cam.near = 0.05; cam.far = 900.0; add_child(cam); cam.current = true
	# pós-processamento (profundidade de campo nas árvores distantes, vinheta, granulado, tom, aberração)
	pos_mat = ShaderMaterial.new(); pos_mat.shader = load("res://shaders/pos.gdshader")
	var pq := MeshInstance3D.new(); pq.name = "PosProcessamento"
	var qm := QuadMesh.new(); qm.size = Vector2(2, 2); pq.mesh = qm
	pq.material_override = pos_mat; pq.extra_cull_margin = 16384.0
	pq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not OS.has_environment("SEM_POS"): cam.add_child(pq)

func montar_chao() -> void:
	var mi := MeshInstance3D.new(); mi.name = "Chao"
	mi.mesh = Terreno.malha()
	chao_mat = ShaderMaterial.new(); chao_mat.shader = load("res://shaders/chao.gdshader")
	mi.material_override = chao_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

const COG_CORES := [Color(0.44, 0.3, 0.86), Color(1.0, 0.36, 0.2), Color(0.08, 0.52, 0.46), Color(0.85, 0.12, 0.1),
	Color(0.9, 0.3, 0.55), Color(0.2, 0.4, 0.9), Color(0.98, 0.62, 0.12)]
const COG_R_CHAPEU := [0.71, 0.5, 0.38]   # raio do chapéu de cada formato (modelo de ~1 m)
const COG_R_PE := [0.24, 0.155, 0.12]
var cog_mats: Array = []

func montar_cogumelos() -> void:
	# três formatos (arte/cogumelos/gerar_cogumelos.py), cada um com chapéu e pé; a cor do chapéu vem
	# de cada cogumelo (custom data da MultiMesh). Grupinhos perto das árvores e soltos no campo.
	var cena: Node3D = (load("res://assets/cogumelos/cogumelos.glb") as PackedScene).instantiate()
	var malhas: Array[ArrayMesh] = []
	for k in 3:
		var am := ArrayMesh.new()
		for parte in ["Chapeu", "Pe"]:
			var mi: MeshInstance3D = cena.find_child("Cog%d_%s" % [k + 1, parte], true, false)
			var src: Mesh = mi.mesh
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(0))
			var m := ShaderMaterial.new(); m.shader = load("res://shaders/cogumelo.gdshader")
			var nome := "chapeu_%d" % (k + 1) if parte == "Chapeu" else "pe_%d" % (k + 1)
			m.set_shader_parameter("chapeu", parte == "Chapeu")
			m.set_shader_parameter("tex_cor", load("res://assets/cogumelos/%s.%s" % [nome, "png" if parte == "Chapeu" else "jpg"]))
			m.set_shader_parameter("tex_normal", load("res://assets/cogumelos/%s_normal.jpg" % nome))
			am.surface_set_material(am.get_surface_count() - 1, m); cog_mats.append(m)
		malhas.append(am)
	cena.free()
	cogumelo_malhas = malhas
	var rng := RandomNumberGenerator.new(); rng.seed = 99
	var grupos := {}   # (célula de 80 m, formato) -> [[transform, cor]]
	var postos: Array = []   # [pos, raio] já ocupados
	var n_grupos := 0
	var tentativas := 0
	while n_grupos < 160 and tentativas < 4000:
		tentativas += 1
		var c: Vector2
		if rng.randf() < 0.6 and not troncos.is_empty():
			var tr: Array = troncos[rng.randi() % troncos.size()]
			var ang := rng.randf() * TAU
			c = tr[0] + Vector2(cos(ang), sin(ang)) * (float(tr[1]) + rng.randf_range(1.2, 4.0))
		else:
			c = Vector2(rng.randf_range(-230, 230), rng.randf_range(-230, 230))
		if c.length() > Paredao.limite(Paredao.ang(c.x, c.y)) - 4.0 or c.length() < 6.0: continue
		if c.distance_to(CASA_POS) < 6.5: continue
		var livre := true
		for t in troncos:
			if c.distance_to(t[0]) < float(t[1]) + 1.0: livre = false; break
		if not livre: continue
		n_grupos += 1
		var n: int = [1, 1, 2, 2, 3, 3, 3, 4, 5][rng.randi() % 9]
		var esc_grande := rng.randf_range(1.0, 2.2) if rng.randf() > 0.18 else rng.randf_range(2.4, 3.6)
		var cor_grupo: Color = COG_CORES[rng.randi() % COG_CORES.size()]
		for i in n:
			var f := rng.randi() % 3
			var esc := esc_grande if i == 0 else esc_grande * rng.randf_range(0.35, 0.8)
			var p := c
			if i > 0:
				var ok := false
				for tt in 12:
					var ang := rng.randf() * TAU
					p = c + Vector2(cos(ang), sin(ang)) * esc_grande * rng.randf_range(0.5, 1.2)
					ok = true
					for q in postos:
						if p.distance_to(q[0]) < (float(q[1]) + COG_R_CHAPEU[f] * esc) * 0.85: ok = false; break
					if ok: break
				if not ok: continue
			postos.append([p, COG_R_CHAPEU[f] * esc])
			var cor: Color = cor_grupo if rng.randf() < 0.6 else COG_CORES[rng.randi() % COG_CORES.size()]
			var b := Basis(Vector3.UP, rng.randf() * TAU)
			b = Basis(Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized(), rng.randf() * 0.12) * b
			var y := Terreno.h(p.x, p.y) - 0.03 * esc
			var trf := Transform3D(b.scaled(Vector3.ONE * esc), Vector3(p.x, y, p.y))
			var chave := Vector3i(int(floor(p.x / 80.0)), int(floor(p.y / 80.0)), f)
			if not grupos.has(chave): grupos[chave] = []
			grupos[chave].append([trf, Color(cor.r, cor.g, cor.b, rng.randf_range(0.02, 1.0))])
			# os grandes seguram o gnomo (o pé, como um tronco)
			if COG_R_PE[f] * esc > 0.12: troncos.append([p, COG_R_PE[f] * esc])
	var no_pai := Node3D.new(); no_pai.name = "Cogumelos"; add_child(no_pai)
	for chave in grupos:
		var lista: Array = grupos[chave]
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
		mm.mesh = malhas[chave.z]; mm.instance_count = lista.size()
		for i in lista.size():
			mm.set_instance_transform(i, lista[i][0]); mm.set_instance_custom_data(i, lista[i][1])
		var no := MultiMeshInstance3D.new(); no.multimesh = mm
		no.visibility_range_end = 100.0; no.visibility_range_end_margin = 15.0
		no.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		no_pai.add_child(no)

# ================= casa do gnomo =================
const CASA_POS := Vector2(13.8, -2.4)
var casa: Node3D
var casa_porta: Node3D
var casa_porta_ang := 0.0
var casa_mats: Array = []
var casa_luzes: Array = []
var ui_porta: Label   # [OmniLight3D, energia base]
var caixas: Array = []       # obstáculos retangulares: [Transform3D do mundo para o local, meia largura (x, z), altura]

func montar_casa() -> void:
	# casa (arte/casa/gerar_casa.py): peças separadas, materiais trocados aqui pelo nome
	casa = (load("res://assets/casa/casa.glb") as PackedScene).instantiate()
	casa.name = "Casa"; add_child(casa)
	var rot := atan2(-CASA_POS.x, -CASA_POS.y) + 0.45   # de frente para o começo, um pouco de lado
	var b := Basis(Vector3.UP, rot)
	# o piso fica um pouco acima do ponto mais alto do chão embaixo da casa (as pedras descem até o chão)
	var hmax := -INF
	for ix in range(-4, 5):
		for iz in range(-4, 5):
			var q := b * Vector3(ix * 0.62, 0, iz * 0.68)
			hmax = maxf(hmax, Terreno.h(CASA_POS.x + q.x, CASA_POS.y + q.z))
	casa.transform = Transform3D(b, Vector3(CASA_POS.x, hmax - 0.15, CASA_POS.y))
	var T := func(nome: String) -> Texture2D: return load("res://assets/casa/%s.jpg" % nome)
	var casa_shader := load("res://shaders/casa.gdshader")
	var novo := func(modo: int, cor: String, esc: Vector2, tom: Color, musgo_: float, extra := {}) -> ShaderMaterial:
		var m := ShaderMaterial.new(); m.shader = casa_shader
		m.set_shader_parameter("modo", modo)
		if cor != "":
			var pasta := "res://assets/paredao/" if cor == "rocha" else "res://assets/casa/"
			m.set_shader_parameter("tex_cor", load(pasta + cor + "_cor.jpg")); m.set_shader_parameter("tex_normal", load(pasta + cor + "_normal.jpg"))
		m.set_shader_parameter("uv_esc", esc); m.set_shader_parameter("tom", Vector3(tom.r, tom.g, tom.b))
		m.set_shader_parameter("musgo", musgo_)
		for k in extra: m.set_shader_parameter(k, extra[k])
		casa_mats.append(m); return m
	# madeira com os tons da floresta: carvalho (casca sulcada) nas vigas e telhas, faia/nogueira nas tábuas
	var mats := {
		"Viga": novo.call(0, "viga", Vector2(0.5, 0.5), Color(0.92, 0.88, 0.85), 0.08),
		"Tabua": novo.call(0, "tabua", Vector2(0.5, 0.5), Color(1, 1, 1), 0.08),
		"Piso": novo.call(0, "tabua", Vector2(0.6, 0.6), Color(0.78, 0.74, 0.7), 0.0),
		"Telha": novo.call(0, "telha", Vector2(0.5, 1.0), Color(1.05, 1.0, 0.95), 0.3, {"normal_forca": 0.7}),
		"Telha_Arco": novo.call(0, "telha", Vector2(0.5, 1.0), Color(1.05, 1.0, 0.95), 0.25, {"normal_forca": 0.7}),
		"Reboco": novo.call(0, "reboco", Vector2(0.5, 0.5), Color(1.0, 0.94, 0.82), 0.0, {"normal_forca": 0.6}),
		"Pedra": novo.call(0, "rocha", Vector2(0.8, 0.8), Color(0.95, 0.95, 0.97), 0.15),
		"Porta": novo.call(0, "porta", Vector2(1, 1), Color(0.95, 1.05, 1.0), 0.0),
		"Aneis": novo.call(1, "aneis", Vector2(1, 1), Color(1, 1, 1), 0.0, {"tex_cor2": load("res://assets/arvores/tex/casca_sulcada.png"),
			"tex_normal2": load("res://assets/arvores/tex/casca_sulcada_n.png"), "uv_esc2": Vector2(1.6, 1.0), "tom2": Vector3(0.41, 0.33, 0.26)}),
		"Flor": novo.call(2, "", Vector2.ONE, Color(1, 1, 1), 0.0),
		"Ferro": novo.call(3, "", Vector2.ONE, Color(0.1, 0.1, 0.11), 0.0, {"metal": 0.7, "aspereza": 0.45}),
		"Calha": novo.call(3, "", Vector2.ONE, Color(0.33, 0.35, 0.34), 0.0, {"metal": 0.55, "aspereza": 0.6}),
		"Barro": novo.call(3, "", Vector2.ONE, Color(0.72, 0.4, 0.26), 0.0, {"aspereza": 0.7}),
		"Agua": novo.call(3, "", Vector2.ONE, Color(0.06, 0.09, 0.1), 0.0, {"aspereza": 0.05}),
		"Tecido_Vermelho": novo.call(3, "", Vector2.ONE, Color(0.62, 0.14, 0.11), 0.0, {"aspereza": 1.0}),
		"Tecido_Creme": novo.call(3, "", Vector2.ONE, Color(0.9, 0.85, 0.74), 0.0, {"aspereza": 1.0}),
		"Musgo": novo.call(4, "", Vector2.ONE, Color(1, 1, 1), 0.0),
		"Brasa": novo.call(6, "", Vector2.ONE, Color(1, 1, 1), 0.0),
		"Tapete": novo.call(0, "tapete", Vector2(1, 1), Color(1, 1, 1), 0.0, {"aspereza": 1.0, "normal_forca": 1.2}),
		"Colcha": novo.call(0, "colcha", Vector2(1, 1), Color(1, 1, 1), 0.0, {"aspereza": 1.0}),
		"Linho": novo.call(0, "linho", Vector2(1.5, 1.5), Color(1, 1, 1), 0.0, {"aspereza": 1.0, "normal_forca": 0.7}),
	}
	var fogo := ShaderMaterial.new(); fogo.shader = load("res://shaders/fogo.gdshader"); mats["Fogo"] = fogo
	# lenha: a madeira da variação (avermelhada) na lateral, veio ao longo da tora; anéis puxando para o mesmo tom
	var lenha_mat: ShaderMaterial = novo.call(1, "aneis", Vector2(1, 1), Color(0.88, 0.72, 0.64), 0.0, {"tex_cor2": T.call("madeira2_cor"),
		"tex_normal2": T.call("madeira2_normal"), "uv_esc2": Vector2(0.5, 0.5), "tom2": Vector3(1, 1, 1), "gira2": true})
	var lenha_queimada: ShaderMaterial = lenha_mat.duplicate(); lenha_queimada.set_shader_parameter("tom2", Vector3(0.35, 0.3, 0.28))
	var vidro := ShaderMaterial.new(); vidro.shader = load("res://shaders/vidro.gdshader")
	# móveis de dentro, que a câmera nunca alcança: shader sem o pontilhado (sem discard, mais leve)
	var solidos := ["Interior", "Tapete", "Cama", "Colchao", "Colcha", "Lareira", "Lareira_Enfeites", "Lenha_Lareira", "Brasas"]
	var casa_solido := load("res://shaders/casa_solido.gdshader")
	var cache_solido := {}
	var solido_mat := func(m: Material) -> Material:
		if not (m is ShaderMaterial) or (m as ShaderMaterial).shader != casa_shader: return m
		if not cache_solido.has(m):
			var c: ShaderMaterial = m.duplicate(); c.shader = casa_solido; cache_solido[m] = c
			if m in casa_mats: casa_mats.append(c)
		return cache_solido[m]
	for mi in casa.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		for i in mesh.get_surface_count():
			var nome := mesh.surface_get_material(i).resource_name if mesh.surface_get_material(i) else ""
			if nome == "Vidro": mi.set_surface_override_material(i, vidro)
			elif (mi.name == "Lenha" or mi.name == "Lenha_Solta") and nome == "Aneis": mi.set_surface_override_material(i, lenha_mat)
			elif mi.name == "Lenha_Lareira" and nome == "Aneis": mi.set_surface_override_material(i, lenha_queimada)
			elif mats.has(nome): mi.set_surface_override_material(i, mats[nome])
		if mi.name.begins_with("Vidro") or mi.name == "Fogo" or mi.name == "Vela_Chama" or mi.name == "Brasas":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # a luz passa pelo vidro
		else:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED   # paredes seguram a luz de dentro
		if String(mi.name) in solidos:
			for i in mesh.get_surface_count():
				var om: Material = mi.get_surface_override_material(i)
				if om: mi.set_surface_override_material(i, solido_mat.call(om))
	# o que faz sombra para as luzes de dentro (camada 2): paredes, telhado, porta e trapeira
	for mi in casa.find_children("*", "MeshInstance3D", true, false):
		var nome := String(mi.name)
		if nome.begins_with("Parede") or nome in ["Telhado", "Porta", "Trapeira", "Trapeira_Frente", "Trapeira_Fundo"]:
			if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: mi.layers = 1 | 2
	# oclusão: paredes, empenas, telhado e alicerce escondem o que está atrás deles. Lá de dentro, a grama,
	# as árvores e os cogumelos de fora só são desenhados onde dá para vê-los pelas janelas e pela porta.
	var occ_v := PackedVector3Array(); var occ_i := PackedInt32Array()
	var inv_casa := casa.global_transform.affine_inverse()
	for mi in casa.find_children("*", "MeshInstance3D", true, false):
		var nome := String(mi.name)
		if not (nome.begins_with("Parede") or nome in ["Empenas", "Telhado", "Trapeira", "Trapeira_Frente", "Trapeira_Fundo", "Alicerce", "Interior"]): continue
		var xf: Transform3D = inv_casa * mi.global_transform
		for si in mi.mesh.get_surface_count():
			# do interior, só o piso (esconde a grama que fica embaixo da casa)
			if nome == "Interior":
				var sm: Material = mi.mesh.surface_get_material(si)
				if sm == null or sm.resource_name != "Piso": continue
			var arr: Array = mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var base := occ_v.size()
			for v in vs: occ_v.append(xf * v)
			var ids = arr[Mesh.ARRAY_INDEX]
			if ids == null or (ids as PackedInt32Array).is_empty():
				for k in vs.size(): occ_i.append(base + k)
			else:
				for k in ids: occ_i.append(base + k)
	var oclusor := OccluderInstance3D.new(); oclusor.name = "Oclusor"
	var ao := ArrayOccluder3D.new(); ao.set_arrays(occ_v, occ_i); oclusor.occluder = ao
	casa.add_child(oclusor)
	casa_porta = casa.find_child("Porta", true, false)
	# barril e toras soltas: se o chão embaixo deles for mais baixo que a base da casa, descem até ele
	for nome in ["Barril", "Lenha_Solta"]:
		var no: Node3D = casa.find_child(nome, true, false)
		var w := no.global_position
		var hmin := INF
		for k in 7: hmin = minf(hmin, Terreno.h(w.x + cos(k * 0.9) * 0.3, w.z + sin(k * 0.9) * 0.3))
		if hmin < w.y: no.global_position.y = hmin - 0.03
	# faíscas subindo do fogo
	var fa: Node3D = casa.find_child("Faiscas", true, false)
	var sp := GPUParticles3D.new(); sp.amount = 18; sp.lifetime = 1.6
	var spm := ParticleProcessMaterial.new()
	spm.direction = Vector3(0, 1, 0); spm.spread = 25.0; spm.initial_velocity_min = 0.4; spm.initial_velocity_max = 1.1
	spm.gravity = Vector3(0, 0.5, 0); spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; spm.emission_box_extents = Vector3(0.18, 0.05, 0.25)
	spm.turbulence_enabled = true; spm.turbulence_noise_strength = 0.6; spm.scale_min = 0.5; spm.scale_max = 1.0
	var sg := Gradient.new(); sg.set_color(0, Color(1.0, 0.8, 0.4, 1)); sg.set_color(1, Color(1.0, 0.25, 0.05, 0))
	var sgt := GradientTexture1D.new(); sgt.gradient = sg; spm.color_ramp = sgt
	sp.process_material = spm
	var sq := QuadMesh.new(); sq.size = Vector2(0.025, 0.025)
	var smat := StandardMaterial3D.new(); smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; smat.vertex_color_use_as_albedo = true
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sq.material = smat; sp.draw_pass_1 = sq; sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fa.add_child(sp)
	# luz da lareira e da vela: com sombra, então só sai pelas janelas e pela porta
	# luzes de dentro: a da lareira faz sombra só das paredes, do telhado e da porta (camada 2), o que já
	# basta para a luz sair só pelas janelas; a da vela é pequena e não faz sombra. De longe, apagam.
	for item in [["Luz_Lareira", Color(1.0, 0.56, 0.26), 2.6, 8.0, true], ["Luz_Vela", Color(1.0, 0.75, 0.45), 0.6, 2.2, false]]:
		var marca: Node3D = casa.find_child(item[0], true, false)
		var luz := OmniLight3D.new(); luz.light_color = item[1]; luz.light_energy = item[2]; luz.omni_range = item[3]
		luz.shadow_enabled = item[4]; luz.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID; luz.shadow_bias = 0.05
		luz.shadow_caster_mask = 2
		luz.distance_fade_enabled = true; luz.distance_fade_begin = 40.0; luz.distance_fade_shadow = 22.0; luz.distance_fade_length = 10.0
		luz.light_specular = 0.3
		marca.add_child(luz); casa_luzes.append([luz, float(item[2])])
	# fumaça da chaminé
	var fum: Node3D = casa.find_child("Fumaca", true, false)
	var ps := GPUParticles3D.new(); ps.amount = 26; ps.lifetime = 6.0; ps.preprocess = 6.0
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0); pm.spread = 8.0; pm.initial_velocity_min = 0.45; pm.initial_velocity_max = 0.7
	pm.gravity = Vector3(0.18, 0.08, 0.1); pm.damping_min = 0.05; pm.damping_max = 0.1
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; pm.emission_sphere_radius = 0.15
	pm.scale_min = 0.6; pm.scale_max = 0.9
	var curva := Curve.new(); curva.add_point(Vector2(0, 0.35)); curva.add_point(Vector2(1, 2.6))
	var ct := CurveTexture.new(); ct.curve = curva; pm.scale_curve = ct
	var grad := Gradient.new(); grad.set_color(0, Color(0.85, 0.85, 0.85, 0.0)); grad.set_color(1, Color(0.9, 0.9, 0.92, 0.0))
	grad.add_point(0.12, Color(0.8, 0.8, 0.8, 0.42)); grad.add_point(0.55, Color(0.88, 0.88, 0.9, 0.22))
	var gt := GradientTexture1D.new(); gt.gradient = grad; pm.color_ramp = gt
	pm.angle_min = -180; pm.angle_max = 180; pm.angular_velocity_min = -12; pm.angular_velocity_max = 12
	ps.process_material = pm
	var quad := QuadMesh.new(); quad.size = Vector2(0.9, 0.9)
	var fm := StandardMaterial3D.new(); fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; fm.vertex_color_use_as_albedo = true
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; fm.billboard_keep_scale = true
	var rg := Gradient.new(); rg.set_color(0, Color(1, 1, 1, 1)); rg.set_color(1, Color(1, 1, 1, 0)); rg.add_point(0.5, Color(1, 1, 1, 0.55))
	var rt := GradientTexture2D.new(); rt.gradient = rg; rt.fill = GradientTexture2D.FILL_RADIAL
	rt.fill_from = Vector2(0.5, 0.5); rt.fill_to = Vector2(1.0, 0.5); rt.width = 64; rt.height = 64
	fm.albedo_texture = rt; fm.proximity_fade_enabled = true; fm.proximity_fade_distance = 0.5
	quad.material = fm; ps.draw_pass_1 = quad; ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ps.local_coords = false
	fum.add_child(ps)
	# a grama não nasce dentro da casa
	for gr in grama:
		(gr.mat as ShaderMaterial).set_shader_parameter("casa_ret", Vector4(CASA_POS.x, CASA_POS.y, 2.3, 2.5))
		(gr.mat as ShaderMaterial).set_shader_parameter("casa_ang", rot)
	# obstáculos (no espaço da casa, em metros; x para o lado, z para a frente): paredes com o vão da porta
	# (a pedra do alicerce engrossa as paredes por fora), móveis, lareira, chaminé, lenheiro, barril, toras
	casa_inv = casa.global_transform.affine_inverse()
	var C := func(cx: float, cz: float, hx: float, hz: float, alt: float, tipo := "") -> void:
		caixas.append([Transform3D(Basis.IDENTITY, Vector3(-cx, 0, -cz)) * casa_inv, Vector2(hx, hz), alt, casa.global_position.y, tipo])
	C.call(-2.07, 0.0, 0.24, 2.5, 9.0)                         # parede esquerda
	C.call(2.07, 0.0, 0.24, 2.5, 9.0)                          # parede direita
	C.call(0.0, -2.27, 2.3, 0.24, 9.0)                         # parede do fundo
	C.call(-1.71, 2.27, 0.56, 0.24, 9.0)                       # frente: à esquerda da porta
	C.call(1.12, 2.27, 1.07, 0.24, 9.0)                        # frente: à direita da porta
	C.call(-0.75, 0.6, 0.42, 0.42, 1.2)                        # mesa
	C.call(-1.27, -1.01, 0.5, 0.96, 1.0)                       # cama
	C.call(1.52, -1.1, 0.33, 0.92, 9.0)                        # lareira
	C.call(2.6, -1.15, 0.5, 0.72, 2.0)                         # lenheiro
	C.call(-2.86, -2.87, 0.42, 0.42, 1.2)                       # barril
	C.call(3.4, -0.25, 0.35, 0.35, 0.5)                        # toras soltas
	# a grama não nasce dentro da casa
	for gr in grama:
		(gr.mat as ShaderMaterial).set_shader_parameter("casa_ret", Vector4(CASA_POS.x, CASA_POS.y, 2.3, 2.5))
		(gr.mat as ShaderMaterial).set_shader_parameter("casa_ang", rot)

var casa_inv := Transform3D()
var casa_porta_aberta := false
var casa_corte := 0.0            # 0 fora, 1 dentro (vista em corte)
const PORTA_ABRE := -1.6         # quanto a porta gira (para fora, ao lado dos degraus), em radianos
var casa_entrando := false
const PORTA_LARG := 1.16
const CASA_DEGRAUS := [[-0.77, 3.23, 0.5, -0.04], [-0.31, 3.27, 0.5, -0.04], [-0.55, 2.97, 0.5, 0.2], [-0.55, 2.75, 0.42, 0.42]]

func chao(x: float, z: float) -> float:
	# altura do chão: o terreno, o piso de dentro da casa, a soleira da porta e os degraus
	var g := Terreno.h(x, z)
	if casa == null: return g
	var l := casa_inv * Vector3(x, 0, z)
	if absf(l.x) > 3.0 or absf(l.z) > 3.8: return g
	var base := casa.global_position.y
	if absf(l.x) < 1.84 and absf(l.z) < 2.04: return maxf(g, base + 0.55)
	if absf(l.x + 0.55) < 0.62 and l.z >= 2.0 and l.z < 2.45: return maxf(g, base + 0.55)   # soleira
	for d in CASA_DEGRAUS:
		if Vector2(l.x - d[0], l.z - d[1]).length() < d[2]: g = maxf(g, base + d[3])
	return g

func perto_da_porta() -> bool:
	if casa == null: return false
	var l := casa_inv * Vector3(P.x, 0, P.z)
	return absf(l.x + 0.55) < 1.3 and l.z > 0.8 and l.z < 4.2

func casa_atualiza(dt: float) -> void:
	if casa == null: return
	# a porta abre (para dentro) quando o gnomo chega perto dela, e fecha quando ele vai embora
	var alvo := 1.75 if casa_porta_aberta else 0.0
	casa_porta_ang = move_toward(casa_porta_ang, alvo, dt * 1.5)
	# entrou na casa? liga a vista em corte aos poucos
	var lp := casa_inv * Vector3(P.x, 0, P.z)
	var dentro := absf(lp.x) < 1.84 and absf(lp.z) < 2.04
	casa_entrando = dentro
	casa_corte = move_toward(casa_corte, 1.0 if dentro else 0.0, dt * 0.95)
	if ui_porta: ui_porta.visible = perto_da_porta(); ui_porta.text = "E  " + ("fechar a porta" if casa_porta_aberta else "abrir a porta")
	var e := casa_porta_ang / 1.75
	casa_porta.rotation.y = PORTA_ABRE * (e * e * (3.0 - 2.0 * e))   # abre para fora
	# lareira tremulando; à noite as luzes de dentro ficam mais fortes
	var t := Time.get_ticks_msec() / 1000.0
	for l in casa_luzes:
		var pisca := 0.88 + 0.08 * sin(t * 11.0) * sin(t * 6.3 + 1.0) + 0.04 * sin(t * 23.0)
		(l[0] as OmniLight3D).light_energy = float(l[1]) * pisca * lerpf(0.75, 1.6, noite_k)

func porta_empurra(p: Vector2, folga: float) -> Vector2:
	# a folha da porta (fechada, abrindo ou aberta) é um obstáculo onde ela estiver
	if casa_porta == null: return p
	var a := Vector2(casa_porta.global_position.x, casa_porta.global_position.z)
	var dx := casa_porta.global_basis.x
	var b := a + Vector2(dx.x, dx.z).normalized() * PORTA_LARG
	var ab := b - a
	var tq := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var q := a + ab * tq
	var d := p - q
	var r := folga + 0.05
	if d.length() < r:
		var n := d.normalized() if d.length() > 0.001 else Vector2(-ab.y, ab.x).normalized()
		p = q + n * r
	return p

func caixa_empurra(p: Vector2, folga: float) -> Vector2:
	p = porta_empurra(p, folga)
	for c in caixas:
		if c[4] == "porta" and casa_porta_ang > 0.9: continue   # porta aberta: dá para passar
		var tl: Transform3D = c[0]; var meia: Vector2 = c[1]
		var l := tl * Vector3(p.x, 0, p.y)
		var hx := meia.x + folga; var hz := meia.y + folga
		if absf(l.x) < hx and absf(l.z) < hz:
			if hx - absf(l.x) < hz - absf(l.z): l.x = signf(l.x) * hx
			else: l.z = signf(l.z) * hz
			var w := tl.affine_inverse() * l
			p = Vector2(w.x, w.z)
	return p

func bate_caixa(p: Vector3) -> bool:
	# telhado (por cima e por baixo) e chaminé
	if casa != null:
		var lc := casa_inv * p
		var yl := lc.y
		if absf(lc.x) < 2.75 and absf(lc.z) < 2.85:
			var zt := 6.75 - 1.634 * absf(lc.x)
			if yl > zt - 0.45 and yl < zt + 0.55: return true
			if absf(lc.x - 1.05) < 0.55 and absf(lc.z + 1.1) < 0.55 and yl > 3.5: return true
	for c in caixas:
		if c[4] == "porta" and casa_porta_ang > 0.9: continue
		var l: Vector3 = (c[0] as Transform3D) * Vector3(p.x, 0, p.z)
		var meia: Vector2 = c[1]
		if absf(l.x) < meia.x + 0.3 and absf(l.z) < meia.y + 0.3 and p.y < float(c[3]) + float(c[2]): return true
	return false

func montar_paredao() -> void:
	# paredão de terra e pedras em volta do mundo (malha: arte/paredao/gerar_paredao.py; forma: paredao.gd)
	var cena: Node3D = (load("res://assets/paredao/paredao.glb") as PackedScene).instantiate()
	cena.name = "Paredao"; add_child(cena)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/paredao.gdshader")
	for n in ["rocha_cor", "rocha_normal", "terra_cor", "terra_normal"]:
		mat.set_shader_parameter(n, load("res://assets/paredao/%s.jpg" % n))
	var mat_pedra: ShaderMaterial = mat.duplicate()
	mat_pedra.set_shader_parameter("triplanar", true); mat_pedra.set_shader_parameter("usa_cor_vertice", false)
	var pedras: Array[Mesh] = []
	for mi in cena.find_children("*", "MeshInstance3D", true, false):
		if mi.name.begins_with("Pedra"):
			pedras.append((mi as MeshInstance3D).mesh); mi.queue_free()
		else:
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	paredao_mats = [mat, mat_pedra]
	# pedregulhos no pé: na rampa e logo na frente dela, meio enterrados; um grupo por pedaço do anel
	# e por modelo, que some de longe (a névoa já esconde)
	var rng := RandomNumberGenerator.new(); rng.seed = 77
	const NSEG := 36
	var grupos := {}
	for i in 2200:
		var t := rng.randf() * TAU
		var esc := 0.22 + pow(rng.randf(), 3.0) * 2.4
		var s := pow(rng.randf(), 1.3) * 0.8
		var rr := Paredao.rb(t) - Paredao.rampa(t) * pow(1.0 - s, 1.5)
		var y := Paredao.pe(t) + s * Paredao.altura_rampa(t)
		if rng.randf() < 0.25:   # algumas rolaram para a frente da rampa
			rr = Paredao.rb(t) - Paredao.rampa(t) - rng.randf() * 0.8; s = 0.0
			y = Terreno.h(rr * cos(t), rr * sin(t))
		# nenhuma pedra invade o caminho do gnomo
		rr = maxf(rr, Paredao.limite(t) + esc * 1.05)
		if s == 0.0: y = Terreno.h(rr * cos(t), rr * sin(t))
		else: y = Paredao.pe(t) + clampf(1.0 - pow((Paredao.rb(t) - rr) / Paredao.rampa(t), 1.0 / 1.5), 0.0, 1.0) * Paredao.altura_rampa(t)
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized(), rng.randf() * 0.35)
		b = b.scaled(Vector3.ONE * esc)
		var tr := Transform3D(b, Vector3(rr * cos(t), y - esc * rng.randf_range(0.2, 0.45), rr * sin(t)))
		var chave := Vector2i(int(posmod(t, TAU) / TAU * NSEG) % NSEG, rng.randi() % pedras.size())
		if not grupos.has(chave): grupos[chave] = []
		grupos[chave].append(tr)
	for chave in grupos:
		var lista: Array = grupos[chave]
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = pedras[chave.y]
		mm.instance_count = lista.size()
		for i in lista.size(): mm.set_instance_transform(i, lista[i])
		var no := MultiMeshInstance3D.new(); no.multimesh = mm; no.material_override = mat_pedra
		no.visibility_range_end = 150.0; no.visibility_range_end_margin = 20.0
		no.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		cena.add_child(no)
	# tufos de grama na beirada: uma fileira pendendo para fora e duas por cima
	var tufo := tufo_grama()
	var mat_g := ShaderMaterial.new(); mat_g.shader = load("res://shaders/grama_borda.gdshader")
	paredao_mats.append(mat_g)
	for sg in NSEG:
		var trs: Array = []
		var t0 := float(sg) / NSEG * TAU; var t1 := float(sg + 1) / NSEG * TAU
		var passo := 0.3 / Paredao.R0
		var t := t0
		while t < t1:
			for fila in 3:
				var tt := t + rng.randf_range(-0.4, 0.4) * passo
				var rad := Vector3(cos(tt), 0, sin(tt))
				var rbo := Paredao.r_borda(tt); var topo := Paredao.topo(tt)
				var pos: Vector3; var cima: Vector3
				match fila:
					0: pos = rad * (rbo + 0.02) + Vector3.UP * (topo - 0.06); cima = (-rad * 0.85 + Vector3.UP * 0.25).normalized()
					1: pos = rad * (rbo + 0.3) + Vector3.UP * (topo + 0.04); cima = (-rad * 0.45 + Vector3.UP).normalized()
					_: pos = rad * (rbo + 0.85 + rng.randf() * 1.2) + Vector3.UP * (topo + 0.1); cima = (-rad * 0.15 + Vector3.UP).normalized()
				var lado := cima.cross(rad).normalized()
				var fr := lado.cross(cima).normalized()
				var b := Basis(lado, cima, fr).rotated(cima, rng.randf() * TAU)
				var e := rng.randf_range(1.5, 2.6) if fila == 0 else rng.randf_range(1.1, 2.0)
				trs.append(Transform3D(b.scaled_local(Vector3(e, e * rng.randf_range(0.8, 1.3), e)), pos))
			t += passo
		# tufos na rampa de cascalho, em grupos (mais no pé, onde encontra o campo)
		var n_grupos := 22
		for gi in n_grupos:
			var tg := rng.randf_range(t0, t1)
			var sg0 := pow(rng.randf(), 1.6) * 0.75
			for k in rng.randi_range(10, 30):
				var tt := tg + rng.randfn(0.0, 1.6) / Paredao.R0
				var s := clampf(sg0 + rng.randfn(0.0, 0.08), 0.0, 0.85)
				var rr := Paredao.rb(tt) - Paredao.rampa(tt) * pow(1.0 - s, 1.5)
				var y := Paredao.pe(tt) + s * Paredao.altura_rampa(tt) - 0.04
				var b := Basis(Vector3.UP, rng.randf() * TAU)
				var e := rng.randf_range(1.3, 2.4)
				trs.append(Transform3D(b.scaled(Vector3(e, e * rng.randf_range(0.7, 1.2), e)), Vector3(rr * cos(tt), y, rr * sin(tt))))
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = tufo
		mm.instance_count = trs.size()
		for i in trs.size(): mm.set_instance_transform(i, trs[i])
		var no := MultiMeshInstance3D.new(); no.multimesh = mm; no.material_override = mat_g
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		no.visibility_range_end = 170.0; no.visibility_range_end_margin = 20.0
		no.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		cena.add_child(no)

func tufo_grama() -> ArrayMesh:
	# um tufo: 9 folhas curvas saindo do mesmo ponto; UV.y = altura na folha
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for f in 9:
		var yaw := rng.randf() * TAU; var incl := rng.randf_range(0.15, 0.9)
		var alt := rng.randf_range(0.22, 0.5); var larg := rng.randf_range(0.022, 0.036)
		var dir := Vector3(cos(yaw), 0, sin(yaw)); var lado := Vector3(-dir.z, 0, dir.x)
		var base := dir * rng.randf_range(0.0, 0.06)
		var pts: Array = []
		for k in 5:
			var t := k / 4.0
			var ang := incl * t * 1.6
			var p := base + dir * alt * (1.0 - cos(ang)) / maxf(incl * 1.6, 0.01) * 1.0 + Vector3.UP * alt * sin(ang) / maxf(incl * 1.6, 0.01)
			if incl * 1.6 < 0.01: p = base + Vector3.UP * alt * t
			var w := larg * pow(1.0 - t, 0.8)
			pts.append([p - lado * w, p + lado * w, t])
		for k in 4:
			var a0: Array = pts[k]; var a1: Array = pts[k + 1]
			for v in [[a0[0], a0[2], 0.0], [a1[0], a1[2], 0.0], [a0[1], a0[2], 1.0], [a0[1], a0[2], 1.0], [a1[0], a1[2], 0.0], [a1[1], a1[2], 1.0]]:
				st.set_uv(Vector2(v[2], v[1])); st.add_vertex(v[0])
	return st.commit()

func folha(ts: Array) -> ArrayMesh:
	# uma folha: tiras que afinam até a ponta; UV = (lado, altura relativa)
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
	for t in ts:
		for s in [-0.5, 0.5]:
			v.append(Vector3(s, t, 0)); uv.append(Vector2(s, t))
	v.append(Vector3(0, 1, 0)); uv.append(Vector2(0, 1))
	for k in ts.size() - 1:
		var a := k * 2
		idx.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
	var n := ts.size() * 2
	idx.append_array([n - 2, n, n - 1])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func montar_grama() -> void:
	# três anéis em volta do gnomo; a densidade cai aos poucos e as folhas de longe ficam mais largas.
	# Cada anel é dividido em blocos: o Godot só desenha os blocos que a câmera vê, e os blocos que ficam
	# inteiros fora da faixa do anel (o miolo e os cantos) nem existem. O visual é o mesmo.
	# Nível de detalhe por bloco: perto do gnomo a folha tem 5 segmentos (curva bonita); nos blocos mais
	# longe (lod_d), menos segmentos, que na tela dão o mesmo efeito.
	var blocos := []
	for cfg in [{anel = 0, grade = 400, passo = 0.065, niveis = [0.0, 0.22, 0.45, 0.66, 0.84], longe = [0.0, 0.4, 0.75], lod_d = 5.5, blocos = 8, faixa = Vector2(0.0, 13.0)},
				{anel = 1, grade = 420, passo = 0.16, niveis = [0.0, 0.35, 0.68], longe = [0.0, 0.5], lod_d = 18.0, blocos = 7, faixa = Vector2(8.0, 33.0)},
				{anel = 2, grade = 360, passo = 0.45, niveis = [0.0, 0.5], longe = [0.0, 0.5], lod_d = 999.0, blocos = 8, faixa = Vector2(28.0, 81.0)}]:
		var mesh := folha(cfg.niveis)
		var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/grama.gdshader")
		mat.set_shader_parameter("grade", cfg.grade); mat.set_shader_parameter("passo", cfg.passo)
		mat.set_shader_parameter("anel", cfg.anel)
		var nb: int = cfg.blocos; var tn: int = cfg.grade / nb
		mat.set_shader_parameter("tile_n", tn)
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh
		var n: int = tn * tn
		mm.instance_count = n
		var buf := PackedFloat32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0])
		while buf.size() < n * 12: buf.append_array(buf)
		buf.resize(n * 12); mm.buffer = buf
		var mm_longe := MultiMesh.new(); mm_longe.transform_format = MultiMesh.TRANSFORM_3D; mm_longe.mesh = folha(cfg.longe)
		mm_longe.instance_count = n; mm_longe.buffer = buf
		var anel_no := Node3D.new(); anel_no.name = "Grama_%d" % cfg.anel
		add_child(anel_no)
		var lado: float = tn * cfg.passo
		var meio: float = cfg.grade * 0.5 * cfg.passo
		var faixa: Vector2 = cfg.faixa
		for tj in nb:
			for ti in nb:
				var x0 := ti * lado - meio; var z0 := tj * lado - meio
				# distância mínima e máxima do bloco até o centro: fora da faixa do anel, o bloco não existe
				var dmin := Vector2(clampf(0.0, x0, x0 + lado) - 0.0, clampf(0.0, z0, z0 + lado)).length()
				var dmax := 0.0
				for c in [Vector2(x0, z0), Vector2(x0 + lado, z0), Vector2(x0, z0 + lado), Vector2(x0 + lado, z0 + lado)]: dmax = maxf(dmax, c.length())
				if dmax < faixa.x or dmin > faixa.y: continue
				var mi := MultiMeshInstance3D.new(); mi.multimesh = mm if dmin < cfg.lod_d else mm_longe; mi.material_override = mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.set_instance_shader_parameter("tile_off", Vector2(ti * tn, tj * tn))
				# caixa do bloco: na horizontal é fixa; a altura acompanha o relevo embaixo dele (grama_caixas)
				mi.custom_aabb = AABB(Vector3(x0 - 0.6, -40.0, z0 - 0.6), Vector3(lado + 1.2, 80.0, lado + 1.2))
				anel_no.add_child(mi)
				blocos.append({mi = mi, x0 = x0, z0 = z0, lado = lado})
		grama.append({mi = anel_no, mat = mat, passo = cfg.passo, blocos = blocos, ref = Vector2(INF, INF)})
		blocos = []

# alturas do chão numa grade de 2 m (para as caixas dos blocos de grama ficarem justas no relevo)
const ALT_PASSO := 2.0
const ALT_ORIG := -264.0
const ALT_N := 265
var alt_grade := PackedFloat32Array()

func alt_faixa(xa: float, za: float, xb: float, zb: float) -> Vector2:
	if alt_grade.is_empty():
		alt_grade.resize(ALT_N * ALT_N)
		for j in ALT_N:
			for i in ALT_N: alt_grade[j * ALT_N + i] = Terreno.h(ALT_ORIG + i * ALT_PASSO, ALT_ORIG + j * ALT_PASSO)
	var i0 := clampi(floori((xa - ALT_ORIG) / ALT_PASSO), 0, ALT_N - 1); var i1 := clampi(ceili((xb - ALT_ORIG) / ALT_PASSO), 0, ALT_N - 1)
	var j0 := clampi(floori((za - ALT_ORIG) / ALT_PASSO), 0, ALT_N - 1); var j1 := clampi(ceili((zb - ALT_ORIG) / ALT_PASSO), 0, ALT_N - 1)
	var lo := INF; var hi := -INF
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var v := alt_grade[j * ALT_N + i]
			lo = minf(lo, v); hi = maxf(hi, v)
	return Vector2(lo, hi)

# A altura da caixa de cada bloco vem do relevo embaixo dele (antes era 80 m de altura para caber qualquer
# morro). Com caixas justas, as paredes da casa escondem os blocos de grama lá fora e o Godot nem os desenha
# (oclusão). Refeito quando o anel anda mais de 1 m; a faixa já cobre esse 1 m para qualquer lado.
func grama_caixas(gr: Dictionary) -> void:
	var c: Vector3 = (gr.mi as Node3D).global_position
	gr.ref = Vector2(c.x, c.z)
	for b in gr.blocos:
		var x0: float = b.x0; var z0: float = b.z0; var lado: float = b.lado
		var f := alt_faixa(c.x + x0 - 1.8, c.z + z0 - 1.8, c.x + x0 + lado + 1.8, c.z + z0 + lado + 1.8)
		# folga de 0,5 m embaixo (o relevo entre os pontos da grade sobe e desce no máximo isso)
		# e 1,3 m em cima (essa folga + a folha mais alta curvada pelo vento)
		(b.mi as MultiMeshInstance3D).custom_aabb = AABB(Vector3(x0 - 0.6, f.x - 0.5, z0 - 0.6), Vector3(lado + 1.2, f.y - f.x + 1.8, lado + 1.2))

# árvores do pacote "Gravel Rally tree pack": folhosas que combinam entre si, com as folhas no verde da grama
const ARVORES := [
	{nome = "Oak", peso = 5, tronco = 0.55},
	{nome = "Beech", peso = 4, tronco = 0.45},
	{nome = "Hornbeam", peso = 4, tronco = 0.35},
	{nome = "Birch", peso = 3, tronco = 0.25},
	{nome = "Plane", peso = 2, tronco = 0.5},
	{nome = "Walnut", peso = 2, tronco = 0.5},
]
const LONGE := 75.0   # a partir daqui cada árvore vira um "cartão" (impostor) bem mais leve
const LONGE_FAIXA := 12.0   # a troca acontece aos poucos (pontilhado) entre LONGE-FAIXA e LONGE+FAIXA

func metros_por_uv(mesh: Mesh, sup: int) -> Vector2:
	# média de quantos metros a UV anda por unidade, em u (em volta do tronco) e em v (ao longo dele)
	var arr := mesh.surface_get_arrays(sup)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var du := 0.0; var dv := 0.0; var n := 0
	for t in range(0, mini(idx.size(), 9000), 3):
		var e1 := v[idx[t + 1]] - v[idx[t]]; var e2 := v[idx[t + 2]] - v[idx[t]]
		var d1 := uv[idx[t + 1]] - uv[idx[t]]; var d2 := uv[idx[t + 2]] - uv[idx[t]]
		var det := d1.x * d2.y - d2.x * d1.y
		if absf(det) < 1e-8: continue
		du += ((e1 * d2.y - e2 * d1.y) / det).length(); dv += ((e2 * d1.x - e1 * d2.x) / det).length(); n += 1
	return Vector2(du, dv) / maxf(n, 1)

func modelo_arvore(nome: String, mats: Dictionary) -> Dictionary:
	# malhas tiradas do pacote por tools/extrair_arvores.gd (texturas comprimidas, casca virada do lado certo)
	var mesh: Mesh = load("res://assets/arvores/%s.res" % nome)
	var alt := mesh.get_aabb().end.y
	var lista: Array = []
	for i in mesh.get_surface_count():
		var orig: BaseMaterial3D = mesh.surface_get_material(i)
		var chave := "%s|%.1f" % [orig.resource_name, alt]
		if not mats.has(chave):
			var folha := orig.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/arvore_folhas.gdshader" if folha else "res://shaders/arvore_casca.gdshader")
			m.set_shader_parameter("tex", orig.albedo_texture)
			if orig.normal_enabled and orig.normal_texture:
				m.set_shader_parameter("tex_normal", orig.normal_texture); m.set_shader_parameter("tem_normal", true)
			m.set_shader_parameter("altura", alt)
			m.set_shader_parameter("corte", orig.alpha_scissor_threshold)
			m.set_shader_parameter("lod_min", LONGE - LONGE_FAIXA); m.set_shader_parameter("lod_max", LONGE + LONGE_FAIXA)
			if not folha:
				# tronco de madeira (texturas da casa, 1 ladrilho = 2 m): mede quantos metros vale cada unidade de UV
				var mpu := metros_por_uv(mesh, i)
				m.set_shader_parameter("usa_madeira", true)
				m.set_shader_parameter("mad_a_cor", load("res://assets/casa/viga_cor.jpg")); m.set_shader_parameter("mad_a_normal", load("res://assets/casa/viga_normal.jpg"))
				m.set_shader_parameter("mad_b_cor", load("res://assets/casa/madeira2_cor.jpg")); m.set_shader_parameter("mad_b_normal", load("res://assets/casa/madeira2_normal.jpg"))
				m.set_shader_parameter("mad_esc", Vector2(mpu.y / 2.0, mpu.x / 2.0))
			mats[chave] = m
		lista.append(mats[chave])
	return {mesh = mesh, mats = lista, alt = alt}

func montar_arvores() -> void:
	var mats := {}
	var arv: Array = []; var pesos: Array = []
	for a in ARVORES:
		var md := modelo_arvore(a.nome, mats); md.tronco = a.tronco
		arv.append(md); pesos.append(a.peso)
	# cartão de longe de cada modelo: fotografa a árvore uma vez e usa a foto num quadrado virado para a câmera
	for md in arv: md.foto = await fotografar(md)
	var rng := RandomNumberGenerator.new(); rng.seed = 2026
	var raiz := Node3D.new(); raiz.name = "Floresta"; add_child(raiz)
	var postas: Array = [[CASA_POS, 7.5]]   # [Vector2, raio] já ocupados (começa com a casa)
	var livre := func(p: Vector2, r: float) -> bool:
		if p.length() < 12.0: return false   # o começo fica aberto
		for q in postas:
			if (q[0] as Vector2).distance_to(p) < r + float(q[1]): return false
		return true
	var por := func(md: Dictionary, p: Vector2, esc: float, tronco: float, y_fixo := -INF) -> void:
		var hmin := Terreno.h(p.x, p.y)
		for k in 6: hmin = minf(hmin, Terreno.h(p.x + cos(k * 1.05) * 0.6, p.y + sin(k * 1.05) * 0.6))
		if y_fixo > -INF: hmin = y_fixo
		var base := Node3D.new()
		base.position = Vector3(p.x, hmin - 0.08, p.y); base.scale = Vector3.ONE * esc
		raiz.add_child(base)
		# perto: o modelo completo, com vento e sombra
		var n := MeshInstance3D.new(); n.mesh = md.mesh
		for i in md.mats.size(): n.set_surface_override_material(i, md.mats[i])
		n.rotation.y = rng.randf() * TAU
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		n.visibility_range_end = LONGE + LONGE_FAIXA + 3.0   # o sumiço suave é feito no shader
		base.add_child(n)
		# longe: um quadrado só, com a foto da árvore
		var c := MeshInstance3D.new(); c.mesh = md.foto.mesh; c.material_override = md.foto.mat
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.visibility_range_begin = LONGE - LONGE_FAIXA - 3.0   # o aparecimento suave é feito no material
		c.visibility_range_end = 420.0; c.visibility_range_end_margin = 40.0
		c.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		base.add_child(c)
		if tronco > 0.0: troncos.append([p, tronco * esc])
		var bb: AABB = (md.mesh as Mesh).get_aabb()
		copas.append([base.position + Vector3(0.0, (bb.position.y + bb.size.y * 0.62) * esc, 0.0),
			Vector3(bb.size.x * 0.32, bb.size.y * 0.16, bb.size.z * 0.32) * esc, base.position.y])
	var sorteia := func() -> Dictionary:
		var tot := 0
		for w in pesos: tot += w
		var x := rng.randi_range(1, tot)
		for i in pesos.size():
			x -= pesos[i]
			if x <= 0: return arv[i]
		return arv[0]
	# bosques: grupos de árvores em volta de alguns centros, mais uma árvore perto do começo
	por.call(arv[0], Vector2(9.0, -13.0), 1.0, arv[0].tronco); postas.append([Vector2(9.0, -13.0), 5.0])
	var centros: Array = []
	for i in 7:
		var a := rng.randf() * TAU; var r := rng.randf_range(40.0, 170.0)
		centros.append([Vector2(cos(a), sin(a)) * r, rng.randf_range(16.0, 34.0)])
	for c in centros:
		var cen: Vector2 = c[0]; var raio: float = c[1]
		var n := int(raio * raio * 0.045)
		for k in n * 3:
			if n <= 0: break
			var a := rng.randf() * TAU; var r := sqrt(rng.randf()) * raio
			var p := cen + Vector2(cos(a), sin(a)) * r
			var md: Dictionary = sorteia.call()
			var esc := rng.randf_range(0.8, 1.25)
			if livre.call(p, 3.2 * esc):
				por.call(md, p, esc, md.tronco); postas.append([p, 3.2 * esc]); n -= 1
	# árvores soltas pelo campo
	for k in 260:
		var a := rng.randf() * TAU; var r := rng.randf_range(18.0, 220.0)
		var p := Vector2(cos(a), sin(a)) * r
		if rng.randf() < 0.75 and livre.call(p, 9.0):
			var md: Dictionary = sorteia.call(); var esc := rng.randf_range(0.85, 1.2)
			por.call(md, p, esc, md.tronco); postas.append([p, 4.0 * esc])
	# árvores no platô, lá em cima do paredão (vistas de baixo, por trás da beirada)
	for k in 150:
		var t := rng.randf() * TAU; var d := rng.randf_range(7.0, 60.0)
		var r := Paredao.r_borda(t) + 0.85 + d
		var p := Vector2(cos(t), sin(t)) * r
		if livre.call(p, 7.0):
			var md: Dictionary = sorteia.call(); var esc := rng.randf_range(0.9, 1.3)
			por.call(md, p, esc, 0.0, Paredao.h_plato(t, d) + 0.02); postas.append([p, 4.0 * esc])


const FOLHAS_EMISSORES := 18   # só as árvores mais perto do gnomo soltam folhas
const FOLHAS_POR_ARVORE := 9
const FOLHAS_VIDA := 11.0

func montar_folhas_caindo() -> void:
	# folhinhas (um losango dobrado) nos verdes da grama, que caem girando e balançando com o vento
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := [Vector3(0, 0, -0.14), Vector3(0.07, 0.018, 0), Vector3(0, 0, 0.14), Vector3(-0.07, 0.018, 0)]
	for t in [[0, 1, 2], [0, 2, 3]]:
		for i in t:
			st.set_color(Color(1, 1, 1)); st.set_normal(Vector3.UP); st.add_vertex(pts[i])
	var folha_mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true; mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP; mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = 1.0
	folha_mesh.surface_set_material(0, mat)
	var cores := Gradient.new()
	cores.set_color(0, Color("#2f7d47")); cores.set_color(1, Color("#a6e184"))
	cores.add_point(0.55, Color("#58b85c"))
	var cor_tex := GradientTexture1D.new(); cor_tex.gradient = cores
	var encolhe := Curve.new(); encolhe.add_point(Vector2(0, 0.6)); encolhe.add_point(Vector2(0.08, 1.0))
	encolhe.add_point(Vector2(0.85, 1.0)); encolhe.add_point(Vector2(1.0, 0.0))
	var enc_tex := CurveTexture.new(); enc_tex.curve = encolhe
	var raiz := Node3D.new(); raiz.name = "FolhasCaindo"; add_child(raiz)
	for i in FOLHAS_EMISSORES:
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.direction = Vector3(0, -1, 0); pm.spread = 25.0
		pm.initial_velocity_min = 0.5; pm.initial_velocity_max = 0.8
		pm.gravity = Vector3.ZERO
		pm.turbulence_enabled = true; pm.turbulence_noise_strength = 1.6; pm.turbulence_noise_scale = 2.2
		pm.turbulence_noise_speed_random = 0.4; pm.turbulence_influence_min = 0.08; pm.turbulence_influence_max = 0.2
		pm.particle_flag_rotate_y = true
		pm.angle_min = 0.0; pm.angle_max = 360.0
		pm.angular_velocity_min = -160.0; pm.angular_velocity_max = 160.0
		pm.scale_min = 0.8; pm.scale_max = 1.5
		pm.scale_curve = enc_tex
		pm.color_initial_ramp = cor_tex
		var gp := GPUParticles3D.new()
		gp.amount = FOLHAS_POR_ARVORE; gp.lifetime = FOLHAS_VIDA; gp.preprocess = FOLHAS_VIDA
		gp.randomness = 1.0; gp.local_coords = false
		gp.process_material = pm; gp.draw_pass_1 = folha_mesh
		gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gp.visibility_aabb = AABB(Vector3(-12, -14, -12), Vector3(24, 20, 24))
		gp.emitting = false
		raiz.add_child(gp)
		folhas_caindo.append(gp)
	atualizar_folhas(true)

func atualizar_folhas(ja := false) -> void:
	# a cada segundo, os emissores vão para as árvores mais perto do gnomo
	var perto: Array = []
	for c in copas:
		var d := Vector2(c[0].x - P.x, c[0].z - P.z).length()
		if d < 60.0: perto.append([d, c])
	perto.sort_custom(func(a, b): return a[0] < b[0])
	for i in folhas_caindo.size():
		var gp: GPUParticles3D = folhas_caindo[i]
		if i >= perto.size(): gp.emitting = false; continue
		var c: Array = perto[i][1]
		gp.global_position = c[0]
		var pm: ParticleProcessMaterial = gp.process_material
		pm.emission_box_extents = c[1]
		# velocidade para a folha chegar ao chão perto do fim da vida
		var v: float = clampf((c[0].y - float(c[2])) / (FOLHAS_VIDA * 0.85), 0.3, 1.2)
		pm.initial_velocity_min = v * 0.8; pm.initial_velocity_max = v * 1.2
		if not gp.emitting: gp.emitting = true
		if ja: gp.restart()

func fotografar(md: Dictionary) -> Dictionary:
	# renderiza o modelo de lado, num mundo separado, só com luz ambiente branca (fica a cor "pura")
	var aabb: AABB = (md.mesh as Mesh).get_aabb()
	var tam := maxf(aabb.size.y, maxf(aabb.size.x, aabb.size.z)) * 1.04
	var vp := SubViewport.new(); vp.size = Vector2i(512, 512); vp.transparent_bg = true
	vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var e := Environment.new(); e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1, 1, 1); e.ambient_light_energy = 1.0
	var we := WorldEnvironment.new(); we.environment = e; vp.add_child(we)
	var mi := MeshInstance3D.new(); mi.mesh = md.mesh
	for i in md.mats.size(): mi.set_surface_override_material(i, md.mats[i])
	vp.add_child(mi)
	var cy := aabb.position.y + aabb.size.y * 0.5
	var cm := Camera3D.new(); cm.projection = Camera3D.PROJECTION_ORTHOGONAL; cm.size = tam
	cm.position = Vector3(aabb.get_center().x, cy, 60.0); cm.near = 1.0; cm.far = 200.0
	vp.add_child(cm); cm.current = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex; mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; mat.alpha_scissor_threshold = 0.5
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; mat.billboard_keep_scale = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED; mat.roughness = 1.0; mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# aparece pontilhado entre LONGE-FAIXA e LONGE+FAIXA, no padrão complementar ao do modelo completo
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_OBJECT_DITHER
	mat.distance_fade_min_distance = LONGE - LONGE_FAIXA; mat.distance_fade_max_distance = LONGE + LONGE_FAIXA
	var q := QuadMesh.new(); q.size = Vector2(tam, tam); q.center_offset = Vector3(-aabb.get_center().x, cy, 0)
	return {mesh = q, mat = mat}

func montar_gnomo() -> void:
	hero = Node3D.new(); hero.name = "Gnomo"; add_child(hero)
	# gnomo de feltro modelado no Blender (arte/gnomo): cada peça de roupa é uma malha separada
	var gn: Node3D = (load("res://assets/gnome/gnomo_feltro.glb") as PackedScene).instantiate()
	hero.add_child(gn)
	ap = gn.find_child("AnimationPlayer", true, false)
	for n in ["Idle", "Walk", "SaltoAr"]:
		ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	# "NoAr": a caminhada sem os pulinhos (sem subir o corpo e sem esticar/achatar), para o pulo em movimento
	var noar: Animation = ap.get_animation("Walk").duplicate(true)
	var sk0: Skeleton3D = gn.find_child("Skeleton3D", true, false)
	for t in range(noar.get_track_count() - 1, -1, -1):
		var pth := str(noar.track_get_path(t)); var tp := noar.track_get_type(t)
		# (as trilhas ficam, mas paradas no valor de repouso: sem trilha, o osso ficaria onde a
		# animação anterior o deixou)
		if (pth.ends_with(":root") or pth.ends_with(":nose")) and tp == Animation.TYPE_POSITION_3D:
			var rp0: Vector3 = sk0.get_bone_rest(sk0.find_bone(pth.get_slice(":", 1))).origin
			for k in noar.track_get_key_count(t): noar.track_set_key_value(t, k, rp0)
		elif pth.ends_with(":body") and tp == Animation.TYPE_SCALE_3D:
			for k in noar.track_get_key_count(t): noar.track_set_key_value(t, k, Vector3.ONE)
		elif pth.contains(":foot.") and tp == Animation.TYPE_ROTATION_3D:
			var rr: Quaternion = sk0.get_bone_rest(sk0.find_bone(pth.get_slice(":", 1))).basis.get_rotation_quaternion()
			for k in noar.track_get_key_count(t):
				noar.track_set_key_value(t, k, rr.slerp(noar.track_get_key_value(t, k), PASSO_NO_AR))
		elif pth.contains(":foot.") and tp == Animation.TYPE_POSITION_3D:
			# no ar os passos ficam mais curtos: os pés têm a pele misturada com a do corpo
			# e, esticados até o fim do passo, viravam uma lâmina fina
			var rp: Vector3 = sk0.get_bone_rest(sk0.find_bone(pth.get_slice(":", 1))).origin
			for k in noar.track_get_key_count(t):
				noar.track_set_key_value(t, k, rp.lerp(noar.track_get_key_value(t, k), PASSO_NO_AR))
	ap.get_animation_library("").add_animation("NoAr", noar)
	var jump: Animation = ap.get_animation("Jump")
	for t in range(jump.get_track_count() - 1, -1, -1):
		if str(jump.track_get_path(t)).ends_with(":root") and jump.track_get_type(t) == Animation.TYPE_POSITION_3D:
			jump.remove_track(t)
	# materiais de feltro, lã, pele, couro e lona (no lugar dos materiais de nós do Blender)
	var mats := materiais_gnomo()
	for m in gn.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for i in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(i)
			if orig and mats.has(orig.resource_name): mi.set_surface_override_material(i, mats[orig.resource_name])
		if mi.name.begins_with("Corpo"): mi.visible = false   # corpo-base fica embaixo das roupas
	corpo_mole = CorpoMole.new(); corpo_mole.name = "CorpoMole"
	gn.find_child("Skeleton3D", true, false).add_child(corpo_mole)
	pose_salto = PoseSalto.new(); pose_salto.name = "PoseSalto"
	gn.find_child("Skeleton3D", true, false).add_child(pose_salto)   # antes das molas, que reagem a ela
	montar_barba(gn.find_child("Skeleton3D", true, false))
	# as animações do modelo balançam bastante o osso da barba: fica só uma parte desse movimento
	var sk: Skeleton3D = gn.find_child("Skeleton3D", true, false)
	var rest: Transform3D = sk.get_bone_rest(sk.find_bone("beard"))
	for n in ap.get_animation_list():
		var an: Animation = ap.get_animation(n)
		for t in an.get_track_count():
			if not str(an.track_get_path(t)).ends_with(":beard"): continue
			for k in an.track_get_key_count(t):
				var v = an.track_get_key_value(t, k)
				if an.track_get_type(t) == Animation.TYPE_ROTATION_3D:
					an.track_set_key_value(t, k, rest.basis.get_rotation_quaternion().slerp(v, BARBA_ANIM))
				elif an.track_get_type(t) == Animation.TYPE_POSITION_3D:
					an.track_set_key_value(t, k, rest.origin.lerp(v, BARBA_ANIM))
	play("Idle")

const GNOMO_CORES := {
	"Feltro_Vermelho": ["feltro", Color8(196, 28, 30)], "Feltro_Marrom": ["feltro", Color8(104, 70, 46)],
	"Feltro_Creme": ["feltro", Color8(200, 184, 152)], "La_Barba": ["la", Color8(222, 218, 212)],
	"Pele": ["pele", Color8(238, 176, 146)], "Pele_Nariz": ["pele", Color8(236, 150, 138)], "Olho": ["olho", Color8(6, 6, 8)], "Brilho": ["brilho", Color8(255, 255, 255)],
	"Couro_Bota": ["couro", Color8(98, 58, 36)], "Couro_Escuro": ["couro", Color8(70, 44, 30)], "Sola": ["couro", Color8(48, 34, 26)],
	"Lona": ["lona", Color8(178, 160, 122)], "Couro_Alca": ["couro", Color8(112, 74, 46)],
}

func materiais_gnomo() -> Dictionary:
	# relevo de fibras (ruído virado em mapa normal). As malhas têm UVs fixas (projeção de caixa em metros,
	# feita na pose de repouso por arte/gnomo/exportar.py), então as texturas acompanham a deformação;
	# uv1_scale = repetições por metro
	var fibra := func(freq: float, forca: float) -> NoiseTexture2D:
		var nz := FastNoiseLite.new(); nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		nz.frequency = freq; nz.fractal_octaves = 4
		var tx := NoiseTexture2D.new(); tx.noise = nz; tx.seamless = true; tx.as_normal_map = true
		tx.bump_strength = forca; tx.width = 256; tx.height = 256
		return tx
	var t_feltro: NoiseTexture2D = fibra.call(0.09, 6.0)
	# tecidos (arte/tecidos/gerar_tecidos.py): cor em cinza que multiplica a cor da peça + relevo dos fios.
	# [textura, repetições por metro do modelo, força do relevo]
	var tecidos := {
		"Feltro_Vermelho": ["la_batida", 2.2, 1.0],   # chapéu: lã batida com fiapos
		"Feltro_Marrom": ["sarja", 2.6, 1.0],         # casaco e mangas: sarja de lã
		"Feltro_Creme": ["malha", 3.2, 1.0],          # punhos e barra: malha canelada
		"Lona": ["lona", 3.0, 0.9],                    # mochila
	}
	var t_fino: NoiseTexture2D = fibra.call(0.05, 3.0)
	var out := {}
	for nome in GNOMO_CORES:
		var tipo: String = GNOMO_CORES[nome][0]; var cor: Color = GNOMO_CORES[nome][1]
		var m := StandardMaterial3D.new(); m.resource_name = nome
		# se a câmera chegar muito perto (encostada numa árvore, por exemplo), o gnomo some em pontilhado
		# em vez de a câmera aparecer dentro do chapéu
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		m.distance_fade_min_distance = 0.7; m.distance_fade_max_distance = 1.5
		m.albedo_color = cor
		match tipo:
			"feltro":
				m.roughness = 1.0; m.rim_enabled = true; m.rim = 0.22; m.rim_tint = 0.6
				m.normal_enabled = true; m.normal_texture = t_feltro; m.normal_scale = 0.55
				m.uv1_scale = Vector3(5, 5, 1)
			"la":
				m.roughness = 0.9; m.rim_enabled = true; m.rim = 0.3; m.rim_tint = 0.4
				m.normal_enabled = true; m.normal_texture = t_fino; m.normal_scale = 0.9
				m.uv1_scale = Vector3(26, 3, 1)
			"pele":
				m.roughness = 0.5
				m.clearcoat_enabled = true; m.clearcoat = 0.12; m.clearcoat_roughness = 0.3
			"brilho":
				# brilho estilizado do olho: branco puro, sem sombra nem luz
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			"olho":
				m.roughness = 0.05; m.clearcoat_enabled = true; m.clearcoat = 1.0; m.clearcoat_roughness = 0.02
				m.metallic_specular = 0.9
			"couro":
				m.roughness = 0.5; m.clearcoat_enabled = true; m.clearcoat = 0.15
				m.normal_enabled = true; m.normal_texture = t_fino; m.normal_scale = 0.25
				m.uv1_scale = Vector3(9, 9, 1)
			"lona":
				m.roughness = 0.92
				m.normal_enabled = true; m.normal_texture = t_fino; m.normal_scale = 0.35
				m.uv1_scale = Vector3(14, 14, 1)
		if tecidos.has(nome):
			# o tecido substitui o ruído genérico de fibras
			var tc: Array = tecidos[nome]
			m.albedo_texture = load("res://assets/tecidos/%s_cor.png" % tc[0])
			m.normal_texture = load("res://assets/tecidos/%s_normal.png" % tc[0])
			m.normal_enabled = true; m.normal_scale = tc[2]
			m.albedo_color = Color(cor.r / 0.88, cor.g / 0.88, cor.b / 0.88)   # compensa a média da textura
			m.uv1_scale = Vector3(tc[1], tc[1], 1)
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		out[nome] = m
	return out

func montar_barba(sk: Skeleton3D) -> void:
	# a barba é uma malha separada presa a uma corrente de 3 ossos (beard.1 → beard.3);
	# um simulador de mola faz ela balançar com o passo, a corrida, o pulo e as viradas
	barba = SpringBoneSimulator3D.new(); barba.name = "BalancoBarba"
	sk.add_child(barba)
	barba.setting_count = 1
	barba.set_root_bone_name(0, "beard.1")
	barba.set_end_bone_name(0, "beard.3")
	barba.set_extend_end_bone(0, true)
	barba.set_end_bone_direction(0, SpringBoneSimulator3D.BONE_DIRECTION_FROM_PARENT)
	barba.set_end_bone_length(0, 0.15)
	barba.set_radius(0, 0.045)
	barba.set_stiffness(0, BARBA_RIGIDEZ)
	barba.set_drag(0, 0.55)
	barba.set_gravity(0, 0.3)
	barba.set_gravity_direction(0, Vector3.DOWN)
	# a barba não entra na barriga
	var bar := SpringBoneCollisionSphere3D.new(); bar.name = "Barriga"
	barba.add_child(bar)
	bar.set_bone_name("body"); bar.radius = 0.3
	bar.set_position_offset(Vector3(0, 0.24, 0.03))
	barba.set_enable_all_child_collisions(0, true)
	# o chapéu: a ponta (hat2 → hat3) também é uma corrente de mola, sem gravidade (fica de pé),
	# que tomba para o lado oposto quando o gnomo anda, vira ou pula
	chapeu = SpringBoneSimulator3D.new(); chapeu.name = "BalancoChapeu"
	sk.add_child(chapeu)
	chapeu.setting_count = 1
	chapeu.set_root_bone_name(0, "hat2")
	chapeu.set_end_bone_name(0, "hat3")
	chapeu.set_extend_end_bone(0, true)
	chapeu.set_end_bone_direction(0, SpringBoneSimulator3D.BONE_DIRECTION_FROM_PARENT)
	chapeu.set_end_bone_length(0, 0.32)
	chapeu.set_radius(0, 0.05)
	chapeu.set_stiffness(0, CHAPEU_RIGIDEZ)
	chapeu.set_drag(0, 0.28)
	chapeu.set_gravity(0, 0.0)

func montar_ui() -> void:
	var cl := CanvasLayer.new(); add_child(cl)
	ui_dica = Label.new()
	ui_dica.text = "WASD andar · Shift correr · Espaço pular · E porta · T acelera o tempo · mouse gira a câmera · roda zoom · F2 qualidade · F3 FPS · Esc solta o mouse"
	ui_dica.add_theme_font_size_override("font_size", 17)
	ui_dica.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
	ui_dica.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	ui_dica.add_theme_constant_override("shadow_offset_y", 2)
	ui_dica.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT); ui_dica.position += Vector2(18, -40)
	cl.add_child(ui_dica)
	ui_porta = Label.new()
	ui_porta.add_theme_font_size_override("font_size", 24)
	ui_porta.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	ui_porta.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	ui_porta.add_theme_constant_override("shadow_offset_y", 2)
	ui_porta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui_porta.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); ui_porta.position += Vector2(-150, -110); ui_porta.size.x = 300
	ui_porta.visible = false
	cl.add_child(ui_porta)
	ui_hora = Label.new()
	ui_hora.add_theme_font_size_override("font_size", 22)
	ui_hora.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	ui_hora.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	ui_hora.add_theme_constant_override("shadow_offset_y", 2)
	ui_hora.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui_hora.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); ui_hora.position += Vector2(-260, 16); ui_hora.size.x = 240
	cl.add_child(ui_hora)
	ui_info = Label.new()
	ui_info.add_theme_font_size_override("font_size", 18)
	ui_info.add_theme_color_override("font_color", Color(1, 1, 0.85, 0.95))
	ui_info.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	ui_info.add_theme_constant_override("shadow_offset_y", 2)
	ui_info.position = Vector2(16, 14); ui_info.visible = false
	cl.add_child(ui_info)
	aplicar_qualidade(qualidade, false)

# ================= qualidade (F2) e contador (F3) =================
# Alta: MSAA 4x, oclusão de ambiente cheia, desfoque de profundidade. Média (padrão): MSAA 2x e oclusão em
# meia resolução (a grama é cheia de bordas finas, e o MSAA multiplica o custo de cada pixel dela). Baixa:
# sem MSAA (FXAA no lugar), sem oclusão, sem desfoque nem brilho, 3D em 80% da tela com FSR e sombra mais curta.
var qualidade := 1
var ui_info: Label
var info_t := 0.0
const QUALIDADES := ["Baixa", "Média", "Alta"]

func aplicar_qualidade(q: int, avisa := true) -> void:
	qualidade = q
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if q == 0 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = 0.8 if q == 0 else 1.0
	env.ssao_enabled = q > 0
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM if q == 2 else RenderingServer.ENV_SSAO_QUALITY_LOW,
		q < 2, 0.5, 2, 50.0, 300.0)
	env.glow_enabled = q > 0
	if pos_mat: pos_mat.set_shader_parameter("desfoque_max", 0.0 if q == 0 else 5.5)
	sombra_sol_dist = 40.0 if q == 0 else 60.0
	sun.directional_shadow_max_distance = sombra_sol_dist
	RenderingServer.directional_shadow_atlas_set_size(2048 if q == 0 else 4096, true)
	if avisa:
		ui_info_aviso = "Qualidade: %s" % QUALIDADES[q]; ui_info_aviso_t = 2.0

var sombra_sol_dist := 60.0
var ui_info_aviso := ""
var ui_info_aviso_t := 0.0

func info_atualiza(dt: float) -> void:
	if ui_info == null: return
	ui_info_aviso_t -= dt
	info_t -= dt
	if info_t > 0.0: return
	info_t = 0.4
	var linhas := []
	if ui_info_aviso_t > 0.0: linhas.append(ui_info_aviso)
	if mostra_info:
		var vp := get_viewport()
		var tv := vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		var ts := vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		var dc := vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME) + vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		linhas.append("%d FPS  (%.1f ms)   qualidade %s (F2)" % [Engine.get_frames_per_second(), 1000.0 / maxf(Engine.get_frames_per_second(), 1.0), QUALIDADES[qualidade]])
		linhas.append("triângulos: %.2f M na tela + %.2f M nas sombras" % [tv / 1e6, ts / 1e6])
		linhas.append("chamadas de desenho: %d" % dc)
		# quem segura o quadro: a placa de vídeo (GPU) ou o processador (CPU: preparar o desenho + scripts)
		var rid := vp.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(rid, true)
		linhas.append("GPU %.1f ms · CPU desenho %.1f ms · scripts %.1f ms" % [RenderingServer.viewport_get_measured_render_time_gpu(rid),
			RenderingServer.viewport_get_measured_render_time_cpu(rid), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	ui_info.text = "\n".join(linhas)
	ui_info.visible = not linhas.is_empty()

var mostra_info := false

# ================= entrada =================
func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		out_yaw -= ev.relative.x * 0.0026
		out_pitch = clampf(out_pitch + ev.relative.y * 0.002, -0.05, 1.1)
		last_look = ttime
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			out_dist = clampf(out_dist + (-0.4 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 0.4), 2.5, 12.0)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif ev.is_action_pressed("jump"):
		jump_q = true
	elif ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode == KEY_F2:
		aplicar_qualidade((qualidade + 1) % 3)
	elif ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode == KEY_F3:
		mostra_info = not mostra_info; info_t = 0.0
	elif ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode == KEY_E:
		if perto_da_porta(): casa_porta_aberta = not casa_porta_aberta

func play(n: String, blend := 0.12, speed := 1.0, at := -1.0) -> void:
	if cur_anim != n:
		ap.play(n, blend, speed)
		cur_anim = n
	elif speed != ap.get_playing_speed():
		ap.play(n, -1, speed)
	if at >= 0.0:
		ap.seek(at, true)

func bate_tronco(p: Vector3) -> bool:
	# a câmera não atravessa troncos (até a altura da forquilha)
	for t in troncos:
		var c: Vector2 = t[0]
		if Vector2(p.x, p.z).distance_to(c) < float(t[1]) + 0.3 and p.y < Terreno.h(c.x, c.y) + 7.0:
			return true
	return false

func tronco_empurra(p: Vector2) -> Vector2:
	# o gnomo contorna os troncos
	for t in troncos:
		var c: Vector2 = t[0]; var r: float = t[1] + 0.35
		var d := p - c
		if d.length() < r: p = c + d.normalized() * r
	return p

static func turn(a: float, b: float, k: float) -> float:
	return a + atan2(sin(b - a), cos(b - a)) * k

# ================= quadro a quadro =================
func _process(delta: float) -> void:
	if not pronto: return
	step(minf(0.05, delta))
	casa_atualiza(minf(0.05, delta))
	info_atualiza(delta)
	view()

func step(dt: float) -> void:
	ttime += dt
	hora += dt / HORA_SEG * (40.0 if Input.is_key_pressed(KEY_T) else 1.0)
	if hora >= 24.0: hora -= 24.0; dia += 1
	ciclo()
	var ix := signf(Input.get_axis("move_left", "move_right"))
	var iy := signf(Input.get_axis("move_back", "move_forward"))
	var len_ := sqrt(ix * ix + iy * iy)
	var run := Input.is_action_pressed("run")
	if len_ > 0.0:
		ix /= len_; iy /= len_
		var s := sin(controle_yaw); var c := cos(controle_yaw)
		var vx := c * ix - s * iy; var vz := -s * ix - c * iy; var sp := (CORRE if run else ANDA) * dt
		var np := Paredao.prende(caixa_empurra(tronco_empurra(Vector2(P.x + vx * sp, P.z + vz * sp)), 0.35))
		P.x = np.x; P.z = np.y
		P.face = turn(P.face, atan2(vx, vz), minf(1.0, dt * 14.0))
	# pulo em 3 tempos: antecipação (agacha, braços para trás) -> no ar (pernas dobradas, braços
	# abertos balançando) -> aterrissagem (impacto e recuperação). As animações vêm do Blender.
	if jump_q and P.ground and prep_t <= 0.0:
		prep_t = PREP_T; land_t = 0.0
		play("SaltoPrep", 0.05, SALTO_PREP_DUR / PREP_T, 0.0)
	jump_q = false
	if prep_t > 0.0:
		prep_t -= dt
		if prep_t <= 0.0:
			pulo_andando = len_ > 0
			P.vy = VJ; P.ground = false
			mole_ev += 1.2   # estica um pouco ao sair do chão
			play("SaltoAr", 0.07, 1.25 if run else 1.0, 0.0)
	var g := chao(P.x, P.z)
	if P.ground and P.y - g <= 0.35:
		P.y = g
	else:
		P.ground = false; P.vy -= G * dt
		var ny: float = P.y + P.vy * dt
		if P.vy <= 0 and ny <= g:
			mole_ev -= 1.0 + absf(P.vy) * 0.08   # achata um pouco ao cair (o resto é a animação)
			P.y = g; P.vy = 0.0; P.ground = true; pulo_andando = false
			# aterrissagem: parado, ela toda (agacha, repica e volta); andando, só o impacto e segue andando
			if len_ > 0: play("SaltoQueda", 0.03, 1.9, 0.0); land_t = 0.17
			else: play("SaltoQueda", 0.03, 1.0, 0.0); land_t = SALTO_QUEDA_DUR - 0.08
			pisada(0.9, 7.0)   # ao cair, a grama em volta abaixa de uma vez
		else:
			P.y = ny
	land_t -= dt
	# caindo de um barranco (sem pular) também usa a pose de no ar
	if not P.ground and prep_t <= 0.0 and cur_anim != "SaltoAr" and P.vy < -2.0:
		play("SaltoAr", 0.15)
	pose_salto.peso = 0.0
	# no ar, o vento puxa a ponta do chapéu para trás do movimento o tempo todo; no chão, solta
	var vel := Vector3(P.x - pos_ant.x, P.y - pos_ant.y, P.z - pos_ant.z) / maxf(dt, 0.001)
	pos_ant = Vector3(P.x, P.y, P.z)
	# corpo molinho: molas para esticar/achatar e balançar o tronco
	var ac := (vel - vel_ant) / maxf(dt, 0.001)
	vel_ant = vel
	var loc := hero.global_transform.basis.inverse() * Vector3(ac.x, 0.0, ac.z)
	var alvo_e := 0.0 if P.ground else clampf(absf(P.vy) * 0.022, 0.0, 0.16)
	mole_ev += (170.0 * (alvo_e - mole_e) - 9.0 * mole_ev) * dt
	mole_e += mole_ev * dt
	var alvo_i := Vector2.ZERO
	# a inércia deixa o topo para trás: acelerando para a frente inclina para trás, freando vai para a frente,
	# virando tomba para fora da curva
	var empurra := Vector2(loc.x, -loc.z).limit_length(60.0) * 0.9
	mole_iv += (110.0 * (alvo_i - mole_i) - 8.0 * mole_iv + empurra) * dt
	mole_i += mole_iv * dt
	mole_i = mole_i.limit_length(0.45)
	corpo_mole.estica = mole_e; corpo_mole.inclina = mole_i
	# no ar o vento empurra forte a ponta do chapéu; correndo no chão, um pouco (ela vai para trás)
	# (a subida/descida do pulo empurra bem menos que o movimento para os lados, senão a ponta dobra inteira)
	var vento := -Vector3(vel.x, vel.y * 0.3, vel.z) * CHAPEU_VENTO * (1.0 if not P.ground else 0.3)
	vento = vento.limit_length(2.6)
	vento_chapeu = vento_chapeu.lerp(vento, minf(1.0, dt * 10.0))
	chapeu.external_force = vento_chapeu
	if P.ground and prep_t <= 0.0 and land_t <= 0:
		play("Walk" if len_ > 0 else "Idle", 0.12, (1.5 if run else 1.0) if len_ > 0 else 1.0)
	shown = shown + (P.y - shown) * minf(1.0, dt * 18.0) if P.ground else P.y
	hero.global_transform = Transform3D(Basis(Vector3.UP, P.face), Vector3(P.x, shown, P.z))
	# a câmera volta sozinha para trás do gnomo quando ele anda
	# (andando em direção à câmera, com S, ela não tenta dar a volta para trás dele: girava sozinha)
	var de_frente: bool = absf(atan2(sin(P.face + PI - out_yaw), cos(P.face + PI - out_yaw))) > 1.9
	if len_ > 0 and not de_frente and iy >= 0.0 and ttime - last_look > 1.2:
		var wv := 1.6
		var dv := atan2(sin(P.face + PI - out_yaw), cos(P.face + PI - out_yaw))
		out_yaw_vel += (wv * wv * dv - 2.0 * wv * out_yaw_vel) * dt
	else:
		out_yaw_vel *= 1.0 - minf(1.0, dt * 6.0)
	out_yaw += out_yaw_vel * dt
	atualizar_rastro(dt)
	folhas_t -= dt
	if folhas_t <= 0.0 and folhas_caindo.size() > 0:
		folhas_t = 1.0; atualizar_folhas()
	if pos_mat: pos_mat.set_shader_parameter("tempo", fmod(ttime, 100.0))

# ================= dia e noite =================
func az_sol(h: float) -> float:
	# o sol nasce a leste (90°), passa pelo sul ao meio-dia e se põe a oeste; o céu gira junto
	return deg_to_rad(90.0 + (h - 6.0) * 15.0)

static func dir_az_el(az: float, el: float) -> Vector3:
	return Vector3(cos(el) * sin(az), sin(el), -cos(el) * cos(az))

func ciclo() -> void:
	# sol: nasce às 6h a leste, ao meio-dia fica a ~62° de altura, se põe às 18h a oeste
	var a_sol := (hora - 6.0) / 12.0 * PI
	var el_sol := deg_to_rad(62.0) * sin(a_sol)
	var sol := dir_az_el(az_sol(hora), el_sol)
	# lua: do outro lado, mais alta perto da meia-noite
	var a_lua := (hora - 18.0) / 12.0 * PI
	var el_lua := deg_to_rad(55.0) * sin(a_lua)
	var lu := dir_az_el(az_sol(hora) + PI + 0.35, el_lua)
	var alt := sol.y
	noite_k = 1.0 - smoothstep(-0.2, 0.02, alt)
	var poe := (1.0 - smoothstep(0.05, 0.32, alt)) * smoothstep(-0.22, -0.02, alt)
	# cor do sol: branco ao meio-dia, dourado à tarde, laranja forte no nascer/pôr
	var cor_sol := Color(1.0, 0.98, 0.94).lerp(Color(1.0, 0.78, 0.48), smoothstep(0.75, 0.3, alt)).lerp(Color(1.0, 0.45, 0.16), smoothstep(0.3, 0.02, alt))
	ceu_mat.set_shader_parameter("sol_dir", sol)
	ceu_mat.set_shader_parameter("lua_dir", lu)
	ceu_mat.set_shader_parameter("cor_sol", Vector3(cor_sol.r, cor_sol.g, cor_sol.b))
	ceu_mat.set_shader_parameter("noite", noite_k)
	for m in cog_mats: m.set_shader_parameter("noite", noite_k)
	ceu_mat.set_shader_parameter("poente", poe)
	ceu_mat.set_shader_parameter("giro_estrelas", hora / 24.0 * TAU)
	ceu_mat.set_shader_parameter("tempo", ttime)
	# a noite pertence ao dia em que começou (antes do meio-dia ainda é a noite de ontem)
	var noite_n := dia if hora >= 12.0 else dia - 1
	var tem_aurora := posmod(noite_n, 7) == NOITE_AURORA
	ceu_mat.set_shader_parameter("aurora", 1.0 if tem_aurora else 0.0)
	ceu_mat.set_shader_parameter("cobertura_noite", 0.27 if tem_aurora else 0.36)   # noite de aurora: menos nuvens, atrás dela
	# sol
	var e_sol := smoothstep(-0.03, 0.12, alt)
	sun.visible = e_sol > 0.001
	if sun.visible:
		sun.look_at(sun.global_position - sol, Vector3.UP)
		sun.light_color = cor_sol; sun.light_energy = lerpf(0.85, 1.35, smoothstep(0.1, 0.8, alt)) * e_sol
	# lua (quando o sol some)
	var e_lua := smoothstep(0.02, 0.15, lu.y) * noite_k
	lua.visible = e_lua > 0.001
	if lua.visible:
		lua.look_at(lua.global_position - lu, Vector3.UP)
		lua.light_energy = 0.12 * e_lua
	# aurora: luz verde-água/violeta que pulsa devagar
	var an := smoothstep(0.75, 1.0, noite_k) * (1.0 if tem_aurora else 0.0)
	luz_aurora.visible = an > 0.001
	if luz_aurora.visible:
		var tt := ttime * 0.12
		var cor_au := Color(0.1, 0.95, 0.75).lerp(Color(0.6, 0.35, 1.0), 0.5 + 0.5 * sin(tt * 1.3 + 0.7 * sin(tt * 0.37)))
		luz_aurora.light_color = cor_au
		luz_aurora.light_energy = 0.16 * an * (0.7 + 0.3 * sin(tt * 2.1) * sin(tt * 0.9 + 1.0))
	# luz ambiente, névoa e exposição mudam bastante com o período
	env.ambient_light_energy = lerpf(1.0, 0.6, noite_k)
	var hor_dia := Color(0.55, 0.74, 0.95).lerp(Color(1.0, 0.55, 0.32), poe * 0.75)
	var nev := hor_dia.lerp(Color(0.03, 0.03, 0.095).lerp(Color(0.04, 0.16, 0.14), an * 0.5), noite_k)
	env.fog_light_color = nev.linear_to_srgb()
	env.adjustment_saturation = lerpf(1.08, 1.25, poe) * lerpf(1.0, 1.1, noite_k)
	env.tonemap_exposure = lerpf(1.05, 1.15, poe) * lerpf(1.0, 1.12, noite_k)
	var hh24 := int(hora); var mm := int((hora - hh24) * 60.0)
	if ui_hora: ui_hora.text = "dia %d  %02d:%02d  %s" % [dia + 1, hh24, mm, ("noite de aurora" if tem_aurora else "noite") if noite_k > 0.5 else ("amanhecer" if hora < 9.0 and poe > 0.05 else ("entardecer" if hora > 15.0 and poe > 0.05 else "dia"))]

# ================= rastro na grama =================
func seg_add(p0: Vector2, p1: Vector2, raio: float, pes: float, volta: float) -> void:
	rastro.append({a = Vector4(p0.x, p0.y, p1.x, p1.y), b = Vector4(raio, ttime, pes, volta)})
	if rastro.size() > 160: rastro.pop_front()

func pisada(raio: float, volta: float) -> void:
	var p := Vector2(P.x, P.z)
	seg_add(p, p, raio, 0.0, volta)

func atualizar_rastro(dt: float) -> void:
	var vivos: Array = []   # o pedaço "agora" (não guardado): onde o gnomo está
	var pes: float = P.y - chao(P.x, P.z)
	var aqui := Vector2(P.x, P.z)
	rastro_t += dt
	if rastro_t >= 0.12:
		seg_add(rastro_p, aqui, 0.6, pes, 7.0)
		rastro_p = aqui; rastro_t = 0.0
	vivos.append({a = Vector4(rastro_p.x, rastro_p.y, aqui.x, aqui.y), b = Vector4(0.6, ttime, pes, 7.0)})
	# junta: os mais novos primeiro, descarta os que já voltaram
	var lista: Array = vivos.duplicate()
	for i in range(rastro.size() - 1, -1, -1):
		var r: Dictionary = rastro[i]
		if ttime - r.b.y < r.b.w: lista.append(r)
		if lista.size() >= 128: break
	var A := PackedVector4Array(); var B := PackedVector4Array()
	A.resize(128); B.resize(128)
	var box := Vector4(1e9, 1e9, -1e9, -1e9)
	for i in lista.size():
		var r: Dictionary = lista[i]
		A[i] = r.a; B[i] = r.b
		var rr: float = r.b.x
		box = Vector4(minf(box.x, minf(r.a.x, r.a.z) - rr), minf(box.y, minf(r.a.y, r.a.w) - rr), maxf(box.z, maxf(r.a.x, r.a.z) + rr), maxf(box.w, maxf(r.a.y, r.a.w) + rr))
	for gr in grama:
		var m: ShaderMaterial = gr.mat
		m.set_shader_parameter("seg_a", A); m.set_shader_parameter("seg_b", B)
		m.set_shader_parameter("seg_n", lista.size()); m.set_shader_parameter("seg_caixa", box)
		m.set_shader_parameter("agora", ttime)

# ================= câmera =================
func view() -> void:
	var t := Vector3(hero.global_position.x, shown + 1.25, hero.global_position.z)
	var dist: float = out_dist
	var pit_base := out_pitch
	var dir := Vector3(sin(out_yaw) * cos(pit_base), sin(pit_base), cos(out_yaw) * cos(pit_base))
	# não deixa a câmera entrar no morro
	# não deixa a câmera entrar no morro, nos troncos, nos cogumelos grandes nem no paredão; para um pouco
	# antes do obstáculo. Se ficar muito perto, sobe para olhar por cima do gnomo.
	var livre := func(dd: Vector3, ate: float) -> float:
		var dl := 0.3
		while dl < ate:
			var p := t + dd * dl
			if p.y < chao(p.x, p.z) + 0.35 or bate_tronco(p) or Paredao.bate(p) or bate_caixa(p):
				return maxf(dl - 0.3, 0.3)
			dl += 0.1
		return ate
	# se algo tapar a câmera perto do gnomo (tronco, cogumelo, morro), ela contorna: procura o desvio
	# mais pequeno para o lado (e, se precisar, para cima) que deixe a câmera a pelo menos 2,5 m dele.
	# O desvio entra e sai suave; o mouse continua girando a câmera normalmente por cima dele.
	var quer := minf(2.5, dist)
	var dirf := func(yaw: float, pit: float) -> Vector3:
		return Vector3(sin(yaw) * cos(pit), sin(pit), cos(yaw) * cos(pit))
	var gira_alvo := 0.0; var sobe_alvo := 0.0
	if livre.call(dirf.call(out_yaw + cam_gira, pit_base + cam_sobe), dist) < quer:
		var melhor := -1.0
		var achou := false
		for k in range(1, 9):
			for sinal in [1.0, -1.0]:
				# prefere continuar para o lado em que já estava desviando
				var sg: float = sinal * (1.0 if cam_gira >= 0.0 else -1.0)
				for sp in [0.0, 0.35]:
					var g := sg * 0.18 * k
					var h2: float = livre.call(dirf.call(out_yaw + g, minf(pit_base + sp, 1.2)), dist)
					if h2 > melhor + 0.2: melhor = h2; gira_alvo = g; sobe_alvo = sp
					if h2 >= quer: achou = true; break
				if achou: break
			if achou: break
	elif absf(cam_gira) > 0.01:
		# o caminho está livre: só volta ao normal se a posição sem desvio também estiver livre
		if livre.call(dirf.call(out_yaw, pit_base), dist) < quer:
			gira_alvo = cam_gira; sobe_alvo = cam_sobe
	var kf := minf(1.0, get_process_delta_time() * 4.0)
	cam_gira += (gira_alvo - cam_gira) * kf
	cam_sobe += (sobe_alvo - cam_sobe) * kf
	dir = dirf.call(out_yaw + cam_gira, pit_base + cam_sobe)
	var hit: float = livre.call(dir, dist)
	cam_ds = hit if hit < cam_ds else cam_ds + (hit - cam_ds) * minf(1.0, get_process_delta_time() * 2.2)
	var pos := t + dir * minf(dist, cam_ds)
	pos.y = maxf(pos.y, chao(pos.x, pos.z) + 0.35)
	# dentro da casa: câmera presa no alto, no canto da frente do lado oposto à dobradiça (longe da folha da
	# porta), olhando para o gnomo com a lente mais aberta; desliza devagar conforme ele anda. Na troca, a
	# câmera vai até a frente da porta, entra pela abertura e sobe até o canto (e faz o inverso ao sair).
	var ke := casa_corte
	if casa != null and casa_corte > 0.0:
		var lp := casa_inv * Vector3(P.x, 0, P.z)
		var ct := casa.global_transform
		var alvo_teto: Vector3 = ct * Vector3(clampf(0.95 - lp.x * 0.3, 0.55, 1.35), 3.55, clampf(1.6 - maxf(lp.z, 0.0) * 0.1, 1.35, 1.6))
		var dtv := get_process_delta_time()
		cam_teto = alvo_teto if cam_teto == Vector3.ZERO else cam_teto.lerp(alvo_teto, minf(1.0, dtv * 2.0))
		var na_porta: Vector3 = ct * Vector3(-0.5, 2.8, 2.08)   # no alto do arco da porta
		var ez := func(x: float) -> float: return x * x * (3.0 - 2.0 * x)
		if casa_entrando:
			# entrando: de trás do gnomo (lá fora) passa pelo alto da porta e sobe até o canto
			if ke < 0.5: pos = pos.lerp(na_porta, ez.call(ke / 0.5))
			else: pos = na_porta.lerp(cam_teto, ez.call((ke - 0.5) / 0.5))
		else:
			# saindo: do canto direto para trás dele (ainda dentro, olhando para a porta), e o segue para fora
			pos = pos.lerp(cam_teto, ez.call(ke))
		var mira_dentro := Vector3(hero.global_position.x, shown + 0.8, hero.global_position.z)
		t = t.lerp(mira_dentro, ez.call(ke))
	else:
		cam_teto = Vector3.ZERO
	ke = ke * ke * (3.0 - 2.0 * ke)
	cam.fov = lerpf(60.0, 74.0, ke)
	# dentro de casa a sombra do sol só precisa cobrir a casa e o quintal (a luz que entra pelas janelas):
	# as árvores e cogumelos lá longe nem aparecem, então não entram mais no mapa de sombra
	var dsol := lerpf(sombra_sol_dist, 16.0, ke)
	if absf(sun.directional_shadow_max_distance - dsol) > 0.05:
		sun.directional_shadow_max_distance = dsol
		lua.directional_shadow_max_distance = lerpf(50.0, 16.0, ke)
	cam.global_position = pos
	cam.look_at(t, Vector3.UP)
	# os controles seguem a direção de verdade da câmera; dentro de casa, a câmera de fora acompanha a de dentro
	# (ao sair, ela continua do mesmo lado)
	var fw := t - pos
	var yaw_cam := atan2(-fw.x, -fw.z)
	controle_yaw = yaw_cam if ke > 0.0 else out_yaw
	if ke > 0.98 and casa != null:
		# a câmera de fora fica pronta atrás do gnomo olhando para a porta: ao sair, ela o segue para fora
		var bz := casa.global_basis.z
		out_yaw = atan2(-bz.x, -bz.z); out_pitch = 0.3; cam_ds = 2.0
	# a grama e o chão acompanham o gnomo
	for gr in grama:
		var s: float = gr.passo
		(gr.mi as Node3D).global_position = Vector3(roundf(P.x / s) * s, 0.0, roundf(P.z / s) * s)
		if Vector2(P.x, P.z).distance_to(gr.ref) > 1.0: grama_caixas(gr)
	chao_mat.set_shader_parameter("centro", Vector3(P.x, 0, P.z))
	for gr in grama: (gr.mat as ShaderMaterial).set_shader_parameter("centro", Vector3(P.x, 0, P.z))
