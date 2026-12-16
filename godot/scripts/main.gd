# Gnomo no Campo — um campo de grama com morros suaves, o gnomo e o carrinho dele.
# Tudo é montado aqui: céu, sol, chão, grama (com vento e rastro), gnomo, carro e câmera em terceira pessoa.
extends Node3D

const VJ := 7.4          # impulso do pulo
const G := 20.0          # gravidade
const ANDA := 3.2
const CORRE := 5.2
const RAIO := 0.42       # raio do gnomo (colisão com o carro)

var cam: Camera3D
var sun: DirectionalLight3D
var hero: Node3D
var ap: AnimationPlayer
var skel: Skeleton3D
var bone_body := -1
var cur_anim := ""
var chao_mat: ShaderMaterial
var grama: Array = []   # [{mi, mat, passo}]
var ui_dica: Label
var ui_aviso: Label
var ui_hora: Label

# ---------- dia e noite (céus HDRI do Poly Haven, um para cada período) ----------
const HORA_SEG := 40.0   # segundos reais por hora do jogo (um dia = 16 min)
const CEUS := [
	{hora = 5.3, ceu = "qwantani_dawn_puresky", sol = Vector3(0.5668, 0.1498, -0.8101), az = 35.0, exp = 0.11725, luz = 0.12, cor = Color(1.000, 0.887, 0.689), amb = 0.80, nevoa = Color(0.2096, 0.1750, 0.1595), noite = false},
	{hora = 6.4, ceu = "kloppenheim_06_puresky", sol = Vector3(0.6165, 0.1376, -0.7752), az = 38.5, exp = 0.40953, luz = 0.65, cor = Color(1.000, 0.628, 0.285), amb = 1.00, nevoa = Color(0.3756, 0.3600, 0.3482), noite = false},
	{hora = 8.6, ceu = "kloofendal_38d_partly_cloudy_puresky", sol = Vector3(0.4649, 0.6128, -0.6390), az = 36.0, exp = 1.13404, luz = 1.05, cor = Color(1.000, 0.960, 0.874), amb = 1.00, nevoa = Color(0.4697, 0.5029, 0.5305), noite = false},
	{hora = 11.0, ceu = "kloofendal_48d_partly_cloudy_puresky", sol = Vector3(0.3769, 0.7430, -0.5530), az = 34.3, exp = 1.34179, luz = 1.15, cor = Color(0.992, 1.000, 0.910), amb = 1.00, nevoa = Color(0.5955, 0.6501, 0.8047), noite = false},
	{hora = 13.6, ceu = "kloppenheim_05_puresky", sol = Vector3(0.1586, 0.9630, -0.2181), az = 36.0, exp = 1.39949, luz = 1.20, cor = Color(1.000, 0.934, 0.858), amb = 1.00, nevoa = Color(0.6468, 0.6858, 0.8216), noite = false},
	{hora = 16.0, ceu = "qwantani_late_afternoon_puresky", sol = Vector3(0.5557, 0.3282, -0.7639), az = 36.0, exp = 0.66, luz = 0.95, cor = Color(1.000, 0.806, 0.571), amb = 1.00, nevoa = Color(0.7850, 0.7992, 0.7665), noite = false},
	{hora = 17.9, ceu = "qwantani_sunset_puresky", sol = Vector3(0.5849, 0.1072, -0.8040), az = 36.0, exp = 0.39809, luz = 0.60, cor = Color(1.000, 0.346, 0.024), amb = 1.00, nevoa = Color(0.7202, 0.6442, 0.5284), noite = false},
	{hora = 18.8, ceu = "qwantani_dusk_2_puresky", sol = Vector3(0.5959, 0.1981, -0.7782), az = 37.4, exp = 0.13913, luz = 0.12, cor = Color(1.000, 0.458, 0.361), amb = 0.80, nevoa = Color(0.1665, 0.1109, 0.1322), noite = false},
	{hora = 20.2, ceu = "rogland_clear_night", sol = Vector3(-0.1594, 0.5581, -0.8143), az = -11.1, exp = 0.15106, luz = 0.07, cor = Color(0.550, 0.660, 1.000), amb = 0.28, nevoa = Color(0.0228, 0.0183, 0.0154), noite = true},
]
var hora := 9.0
var ceu_mat: ShaderMaterial
var ceu_tex := {}
var env: Environment
var lua_dir := Vector3(-0.35, 0.8, 0.45).normalized()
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

# ---------- rastro na grama ----------
var rastro: Array = []        # {a: Vector4, b: Vector4}
var rastro_t := 0.0
var rastro_p := Vector2.ZERO  # onde o último pedaço do gnomo terminou
var carro_t := 0.0
var no_ar := false

# ---------- carro ----------
var car: Node3D
var chassis: Node3D
var steer_spin: Node3D
var car_hands: Array = []
var wheels: Array = []
var car_glow: StandardMaterial3D
var car_light: OmniLight3D
var S := {}
var drv := {mode = "walk", t = 0.0, from = Vector3.ZERO, to = Vector3.ZERO, fy = 0.0, blend = 0.0, zoom = 0.0}
var puffs: Array = []
var arms: Array = []

func _ready() -> void:
	randomize()
	montar_ambiente()
	montar_chao()
	montar_grama()
	montar_gnomo()
	montar_carro()
	montar_ui()
	ciclo()
	P.x = 0.0; P.z = 0.0; P.y = Terreno.h(0, 0); shown = P.y
	rastro_p = Vector2(P.x, P.z)
	view()

# ================= montagem =================
func montar_ambiente() -> void:
	env = Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/ceu.gdshader")
	sky.sky_material = sm; ceu_mat = sm
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL; sky.radiance_size = Sky.RADIANCE_SIZE_128
	for k in CEUS: ceu_tex[k.ceu] = load("res://assets/ceus/%s.hdr" % k.ceu)
	env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure = 1.05; env.tonemap_white = 5.0
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.62, 0.82, 0.70); env.fog_depth_begin = 25.0; env.fog_depth_end = 300.0; env.fog_depth_curve = 1.6
	env.fog_sky_affect = 0.0
	env.glow_enabled = true; env.glow_intensity = 0.25; env.glow_bloom = 0.0; env.glow_hdr_threshold = 1.6
	env.adjustment_enabled = true; env.adjustment_saturation = 1.08; env.adjustment_contrast = 1.0
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun = DirectionalLight3D.new(); sun.name = "Sol"
	sun.light_color = Color(1.0, 0.98, 0.92); sun.light_energy = 1.1
	sun.shadow_enabled = true; sun.directional_shadow_max_distance = 60.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_blur = 1.5
	add_child(sun)
	cam = Camera3D.new(); cam.fov = 60.0; cam.near = 0.05; cam.far = 900.0; add_child(cam); cam.current = true

func montar_chao() -> void:
	var mi := MeshInstance3D.new(); mi.name = "Chao"
	mi.mesh = Terreno.malha()
	chao_mat = ShaderMaterial.new(); chao_mat.shader = load("res://shaders/chao.gdshader")
	mi.material_override = chao_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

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
	# três anéis em volta do gnomo; a densidade cai aos poucos e as folhas de longe ficam mais largas
	for cfg in [{anel = 0, grade = 400, passo = 0.065, niveis = [0.0, 0.22, 0.45, 0.66, 0.84]},
				{anel = 1, grade = 420, passo = 0.16, niveis = [0.0, 0.35, 0.68]},
				{anel = 2, grade = 360, passo = 0.45, niveis = [0.0, 0.5]}]:
		var mesh := folha(cfg.niveis)
		var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/grama.gdshader")
		mat.set_shader_parameter("grade", cfg.grade); mat.set_shader_parameter("passo", cfg.passo)
		mat.set_shader_parameter("anel", cfg.anel)
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh
		var n: int = cfg.grade * cfg.grade
		mm.instance_count = n
		var buf := PackedFloat32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0])
		while buf.size() < n * 12: buf.append_array(buf)
		buf.resize(n * 12); mm.buffer = buf
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-100, -40, -100), Vector3(200, 80, 200))
		add_child(mi)
		grama.append({mi = mi, mat = mat, passo = cfg.passo})

func montar_gnomo() -> void:
	hero = Node3D.new(); hero.name = "Gnomo"; add_child(hero)
	var gn: Node3D = (load("res://assets/gnome/gnomo.glb") as PackedScene).instantiate()
	hero.add_child(gn)
	ap = gn.find_child("AnimationPlayer", true, false)
	skel = gn.find_child("Skeleton3D", true, false)
	for n in ["Idle", "Walk"]:
		ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	var jump: Animation = ap.get_animation("Jump")
	for t in range(jump.get_track_count() - 1, -1, -1):
		if str(jump.track_get_path(t)).ends_with(":root") and jump.track_get_type(t) == Animation.TYPE_POSITION_3D:
			jump.remove_track(t)
	if skel: bone_body = skel.find_bone("body")
	for m in gn.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	play("Idle")

func montar_carro() -> void:
	car = (load("res://assets/carro/carro.tscn") as PackedScene).instantiate()
	add_child(car)
	chassis = car.get_node("Chassi")
	steer_spin = chassis.get_node("Volante/Giro")
	car_hands = [steer_spin.get_node("MaoE"), steer_spin.get_node("MaoD")]
	for k in 4:
		var w := car.get_node("Roda%d" % k)
		wheels.append({steer = w, spin = w.get_node("Giro"), front = w.position.z > 0})
	var lan: GeometryInstance3D = chassis.get_node("Lanternas")
	car_glow = (lan.material_override as StandardMaterial3D).duplicate()
	lan.material_override = car_glow
	car_light = chassis.get_node("Farol")
	for m in car.find_children("*", "MeshInstance3D", true, false):
		if m.name != "Vidros": (m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	S = {x = 4.5, z = 5.5, yaw = -0.6, speed = 0.0, steer = 0.0, dist = 0.0, pit = 0.0, rol = 0.0,
		p = 0.0, pv = 0.0, r = 0.0, rv = 0.0, h = 0.0, hv = 0.0, engine = 0.0, crank = 0.0, on = false, yaw_rate = 0.0, puff_t = 0.0, acc_f = 0.0}
	var sphere := SphereMesh.new(); sphere.radius = 1.0; sphere.height = 2.0; sphere.radial_segments = 8; sphere.rings = 4
	for i in 14:
		var m := MeshInstance3D.new(); m.mesh = sphere
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color("#d8d2c4"); mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 1.0
		m.material_override = mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visible = false
		add_child(m)
		puffs.append({m = m, mat = mat, t = 9.0, v = Vector3.ZERO})
	# braços (mangas) para segurar o volante
	var sleeve := StandardMaterial3D.new(); sleeve.albedo_color = Color("#24452f"); sleeve.roughness = 0.85
	var cyl := CylinderMesh.new(); cyl.top_radius = 1.0; cyl.bottom_radius = 1.0; cyl.height = 1.0; cyl.radial_segments = 18; cyl.cap_top = false; cyl.cap_bottom = false
	var sph := SphereMesh.new(); sph.radius = 1.0; sph.height = 2.0; sph.radial_segments = 18; sph.rings = 10
	for i in 2:
		var A := {}
		for k in ["up", "fo"]:
			var m := MeshInstance3D.new(); m.mesh = cyl; m.material_override = sleeve; add_child(m); A[k] = m
		for k in ["sh", "el", "tip"]:
			var m := MeshInstance3D.new(); m.mesh = sph; m.material_override = sleeve; add_child(m); A[k] = m
		arms.append(A)
	arms_off()
	car_physics(0.0, 0.0, 0.0)

func montar_ui() -> void:
	var cl := CanvasLayer.new(); add_child(cl)
	ui_dica = Label.new()
	ui_dica.text = "WASD andar · Shift correr · Espaço pular · E carro · T acelera o tempo · mouse gira a câmera · roda zoom · Esc solta o mouse"
	ui_dica.add_theme_font_size_override("font_size", 17)
	ui_dica.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
	ui_dica.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	ui_dica.add_theme_constant_override("shadow_offset_y", 2)
	ui_dica.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT); ui_dica.position += Vector2(18, -40)
	cl.add_child(ui_dica)
	ui_aviso = Label.new()
	ui_aviso.add_theme_font_size_override("font_size", 22)
	ui_aviso.add_theme_color_override("font_color", Color(1, 1, 1))
	ui_aviso.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	ui_aviso.add_theme_constant_override("shadow_offset_y", 2)
	ui_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui_aviso.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); ui_aviso.position += Vector2(-200, -90); ui_aviso.size.x = 400
	cl.add_child(ui_aviso)
	ui_hora = Label.new()
	ui_hora.add_theme_font_size_override("font_size", 22)
	ui_hora.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	ui_hora.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	ui_hora.add_theme_constant_override("shadow_offset_y", 2)
	ui_hora.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui_hora.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); ui_hora.position += Vector2(-260, 16); ui_hora.size.x = 240
	cl.add_child(ui_hora)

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
	elif ev.is_action_pressed("interact"):
		car_key()

func play(n: String, blend := 0.12, speed := 1.0, at := -1.0) -> void:
	if cur_anim != n:
		ap.play(n, blend, speed)
		cur_anim = n
	elif speed != ap.get_playing_speed():
		ap.play(n, -1, speed)
	if at >= 0.0:
		ap.seek(at, true)

static func turn(a: float, b: float, k: float) -> float:
	return a + atan2(sin(b - a), cos(b - a)) * k

# ================= quadro a quadro =================
func _process(delta: float) -> void:
	step(minf(0.05, delta))
	view()

func step(dt: float) -> void:
	ttime += dt
	hora = fmod(hora + dt / HORA_SEG * (40.0 if Input.is_key_pressed(KEY_T) else 1.0), 24.0)
	ciclo()
	var ix := signf(Input.get_axis("move_left", "move_right"))
	var iy := signf(Input.get_axis("move_back", "move_forward"))
	var f := car_physics(dt, ix, iy)
	var in_car: bool = drv.mode != "walk"
	if in_car: ix = 0.0; iy = 0.0; jump_q = false
	var len_ := sqrt(ix * ix + iy * iy)
	var run := Input.is_action_pressed("run")
	if len_ > 0.0:
		ix /= len_; iy /= len_
		var s := sin(out_yaw); var c := cos(out_yaw)
		var vx := c * ix - s * iy; var vz := -s * ix - c * iy; var sp := (CORRE if run else ANDA) * dt
		var np := car_push(P.x + vx * sp, P.z + vz * sp)
		np = np.limit_length(Terreno.LIMITE)
		P.x = np.x; P.z = np.y
		P.face = turn(P.face, atan2(vx, vz), minf(1.0, dt * 14.0))
	if jump_q and P.ground:
		P.vy = VJ; P.ground = false; play("Jump", 0.05, 0.9, 0.32); land_t = 0.0
	jump_q = false
	var g := Terreno.h(P.x, P.z)
	if not in_car:
		if P.ground and P.y - g <= 0.35:
			P.y = g
		else:
			P.ground = false; P.vy -= G * dt
			var ny: float = P.y + P.vy * dt
			if P.vy <= 0 and ny <= g:
				P.y = g; P.vy = 0.0; P.ground = true; play("Jump", 0.03, 1.3, 1.0); land_t = 0.22
				pisada(0.9, 7.0)   # ao cair, a grama em volta abaixa de uma vez
			else:
				P.y = ny
	land_t -= dt
	if not in_car and P.ground and (land_t <= 0 or len_ > 0):
		play("Walk" if len_ > 0 else "Idle", 0.12, (1.5 if run else 1.0) if len_ > 0 else 1.0)
	shown = shown + (P.y - shown) * minf(1.0, dt * 18.0) if P.ground else P.y
	if not in_car:
		hero.global_transform = Transform3D(Basis(Vector3.UP, P.face), Vector3(P.x, shown, P.z))
	drv.zoom += ((2.6 if in_car else 0.0) - drv.zoom) * minf(1.0, dt * 1.5)
	if drv.mode == "enter" or drv.mode == "exit":
		drv.t += dt
		var T := 0.72 if drv.mode == "enter" else 0.66
		var u := minf(1.0, drv.t / T); var e3 := u * u * (3.0 - 2.0 * u)
		var a: Vector3 = drv.from if drv.mode == "enter" else seat_w()
		var b: Vector3 = seat_w() if drv.mode == "enter" else drv.to
		var pos := a.lerp(b, e3); pos.y += sin(PI * u) * 1.25
		var ya: float = drv.fy if drv.mode == "enter" else S.yaw
		var yb: float = S.yaw
		if drv.mode == "exit":
			var side: float = (drv.to - Vector3(S.x, 0, S.z)).dot(Vector3(cos(S.yaw), 0, -sin(S.yaw)))
			yb = S.yaw + PI / 2.0 * (1.0 if side > 0 else -1.0)
		var yaw := turn(ya, yb, e3)
		var sq := (1.0 - 0.5 * u) if u < 0.12 else ((1.0 - (u - 0.9) * 1.2) if u > 0.9 else 1.0 + 0.06 * sin(PI * u))
		hero.global_transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(1.0 / sqrt(sq), sq, 1.0 / sqrt(sq))), pos)
		P.x = pos.x; P.z = pos.z; P.y = pos.y; P.face = yaw
		if u >= 1.0:
			if drv.mode == "enter":
				drv.mode = "drive"; S.hv -= 0.9; S.rv += 0.25; S.on = true; S.crank = 0.5; play("Idle", 0.15)
			else:
				drv.mode = "walk"; P.x = drv.to.x; P.z = drv.to.z; P.y = drv.to.y; P.vy = 0.0; P.ground = true; P.face = yaw
				shown = P.y; S.hv += 0.5; play("Jump", 0.03, 1.3, 1.0); land_t = 0.22
				hero.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(P.x, P.y, P.z))
				rastro_p = Vector2(P.x, P.z); pisada(0.85, 7.0)
	if drv.mode != "drive":
		arms_off(); drv.blend = 0.0
	else:
		car_gnome(dt, f)
		P.x = hero.global_position.x; P.z = hero.global_position.z; P.face = S.yaw; shown = hero.global_position.y
	# a câmera volta sozinha para trás do gnomo quando ele anda
	var follow: bool = len_ > 0 or (drv.mode == "drive" and absf(S.speed) > 0.6)
	if follow and ttime - last_look > 1.2:
		var wv := 2.2 if drv.mode == "drive" else 1.6
		var dv := atan2(sin(P.face + PI - out_yaw), cos(P.face + PI - out_yaw))
		out_yaw_vel += (wv * wv * dv - 2.0 * wv * out_yaw_vel) * dt
	else:
		out_yaw_vel *= 1.0 - minf(1.0, dt * 6.0)
	out_yaw += out_yaw_vel * dt
	atualizar_rastro(dt)
	var msg := ""
	if drv.mode == "drive": msg = "E: sair do carro" if absf(S.speed) < 4.0 else ""
	elif drv.mode == "walk" and near_car(): msg = "E: entrar no carro"
	ui_aviso.text = msg

# ================= dia e noite =================
func az_sol(h: float) -> float:
	# o sol nasce a leste (90°), passa pelo sul ao meio-dia e se põe a oeste; o céu gira junto
	return deg_to_rad(90.0 + (h - 6.0) * 15.0)

func ciclo() -> void:
	var n := CEUS.size()
	var i := n - 1
	for k in n:
		if hora >= CEUS[k].hora: i = k
	if hora < CEUS[0].hora: i = n - 1
	var A: Dictionary = CEUS[i]; var B: Dictionary = CEUS[(i + 1) % n]
	var h0: float = A.hora; var h1: float = B.hora
	var hh := hora
	if h1 <= h0: h1 += 24.0
	if hh < h0: hh += 24.0
	var u := clampf((hh - h0) / (h1 - h0), 0.0, 1.0)
	# fica um tempo em cada céu e faz a transição no fim do período (a noite dura mais)
	var ini := 0.86 if A.noite else (0.3 if B.noite else 0.55)
	var f := smoothstep(ini, 1.0, u)
	var gA := deg_to_rad(A.az) - az_sol(hora); var gB := deg_to_rad(B.az) - az_sol(hora)
	ceu_mat.set_shader_parameter("ceu_a", ceu_tex[A.ceu]); ceu_mat.set_shader_parameter("ceu_b", ceu_tex[B.ceu])
	ceu_mat.set_shader_parameter("mistura", f)
	ceu_mat.set_shader_parameter("giro_a", gA); ceu_mat.set_shader_parameter("giro_b", gB)
	ceu_mat.set_shader_parameter("exp_a", A.exp); ceu_mat.set_shader_parameter("exp_b", B.exp)
	ceu_mat.set_shader_parameter("amb_a", A.exp * A.amb); ceu_mat.set_shader_parameter("amb_b", B.exp * B.amb)
	noite_k = lerpf(1.0 if A.noite else 0.0, 1.0 if B.noite else 0.0, f)
	ceu_mat.set_shader_parameter("estrelas", noite_k)
	var nev: Color = (A.nevoa as Color).lerp(B.nevoa, f)
	ceu_mat.set_shader_parameter("nevoa", Vector3(nev.r, nev.g, nev.b))
	env.fog_light_color = nev.linear_to_srgb()
	# luz: sol da foto (girado) ou a lua à noite
	var dA: Vector3 = lua_dir if A.noite else (A.sol as Vector3).rotated(Vector3.UP, gA)
	var dB: Vector3 = lua_dir if B.noite else (B.sol as Vector3).rotated(Vector3.UP, gB)
	var d := dA.lerp(dB, f).normalized()
	d.y = maxf(d.y, 0.08)
	sun.look_at(sun.global_position - d, Vector3.UP if absf(d.y) < 0.99 else Vector3.FORWARD)
	var cA: Color = Color.WHITE.lerp(A.cor, 0.75); var cB: Color = Color.WHITE.lerp(B.cor, 0.75)
	sun.light_color = cA.lerp(cB, f)
	sun.light_energy = lerpf(A.luz, B.luz, f)
	var hh24 := int(hora); var mm := int((hora - hh24) * 60.0)
	if ui_hora: ui_hora.text = "%02d:%02d  %s" % [hh24, mm, "noite" if noite_k > 0.5 else ("amanhecer" if hora < 7.5 else ("entardecer" if hora > 17.0 else "dia"))]

# ================= rastro na grama =================
func seg_add(p0: Vector2, p1: Vector2, raio: float, pes: float, volta: float) -> void:
	rastro.append({a = Vector4(p0.x, p0.y, p1.x, p1.y), b = Vector4(raio, ttime, pes, volta)})
	if rastro.size() > 160: rastro.pop_front()

func pisada(raio: float, volta: float) -> void:
	var p := Vector2(P.x, P.z)
	seg_add(p, p, raio, 0.0, volta)

func atualizar_rastro(dt: float) -> void:
	var vivos: Array = []   # pedaços "agora" (não guardados): gnomo e carro onde estão
	var pes: float = P.y - Terreno.h(P.x, P.z)
	var aqui := Vector2(P.x, P.z)
	if drv.mode == "walk":
		rastro_t += dt
		if rastro_t >= 0.12:
			seg_add(rastro_p, aqui, 0.6, pes, 7.0)
			rastro_p = aqui; rastro_t = 0.0
		vivos.append({a = Vector4(rastro_p.x, rastro_p.y, aqui.x, aqui.y), b = Vector4(0.6, ttime, pes, 7.0)})
	else:
		rastro_p = aqui; rastro_t = 0.0
	# carro: as duas trilhas das rodas (traseira até a dianteira de cada lado) e a barriga do carro
	var c := cos(S.yaw); var s := sin(S.yaw)
	var lado := func(lx: float, lz: float) -> Vector2: return Vector2(S.x + c * lx + s * lz, S.z - s * lx + c * lz)
	var trilhas := [[lado.call(1.05, -1.25), lado.call(1.05, 1.25)], [lado.call(-1.05, -1.25), lado.call(-1.05, 1.25)]]
	carro_t += dt
	if absf(S.speed) > 0.3 and carro_t >= 0.16:
		carro_t = 0.0
		for tr in trilhas: seg_add(tr[0], tr[1], 0.4, 0.0, 6.0)
	for tr in trilhas: vivos.append({a = Vector4(tr[0].x, tr[0].y, tr[1].x, tr[1].y), b = Vector4(0.4, ttime, 0.0, 6.0)})
	var mid0: Vector2 = lado.call(0.0, -1.4); var mid1: Vector2 = lado.call(0.0, 1.6)
	vivos.append({a = Vector4(mid0.x, mid0.y, mid1.x, mid1.y), b = Vector4(1.1, ttime, 0.12, 2.0)})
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
	var t := Vector3(hero.global_position.x, shown + 1.25 + drv.zoom * 0.15, hero.global_position.z)
	var dist: float = out_dist + drv.zoom
	var dir := Vector3(sin(out_yaw) * cos(out_pitch), sin(out_pitch), cos(out_yaw) * cos(out_pitch))
	# não deixa a câmera entrar no morro
	var hit := dist
	var d := 0.4
	while d < dist:
		var p := t + dir * d
		if p.y < Terreno.h(p.x, p.z) + 0.35:
			hit = d; break
		d += 0.15
	cam_ds = hit if hit < cam_ds else cam_ds + (hit - cam_ds) * minf(1.0, get_process_delta_time() * 2.2)
	var pos := t + dir * minf(dist, cam_ds)
	pos.y = maxf(pos.y, Terreno.h(pos.x, pos.z) + 0.35)
	cam.global_position = pos
	cam.look_at(t, Vector3.UP)
	# a grama e o chão acompanham o gnomo
	for gr in grama:
		var s: float = gr.passo
		(gr.mi as Node3D).global_position = Vector3(roundf(P.x / s) * s, 0.0, roundf(P.z / s) * s)
	chao_mat.set_shader_parameter("centro", Vector3(P.x, 0, P.z))
	for gr in grama: (gr.mat as ShaderMaterial).set_shader_parameter("centro", Vector3(P.x, 0, P.z))

# ================= carro =================
func car_circles(x: float, z: float, yaw: float) -> Array:
	return [Vector2(x - sin(yaw) * 1.05, z - cos(yaw) * 1.05), Vector2(x + sin(yaw) * 1.05, z + cos(yaw) * 1.05)]

func car_push(x: float, z: float) -> Vector2:
	for c in car_circles(S.x, S.z, S.yaw):
		var dx: float = x - c.x; var dz: float = z - c.y; var d := sqrt(dx * dx + dz * dz); var r := 1.05 + RAIO
		if d < r:
			var f := r / maxf(d, 1e-3); x = c.x + dx * f; z = c.y + dz * f
	return Vector2(x, z)

func near_car() -> bool:
	return Vector2(P.x - S.x, P.z - S.z).length() < 2.9 and P.ground

func seat_w() -> Vector3:
	return chassis.to_global(Vector3(0, 0.5, -0.38))

func exit_spot() -> Vector3:
	var c := cos(S.yaw); var s := sin(S.yaw)
	var l := Vector2(1.95, -0.3)
	var x: float = S.x + c * l.x + s * l.y; var z: float = S.z - s * l.x + c * l.y
	return Vector3(x, Terreno.h(x, z), z)

func car_key() -> bool:
	if drv.mode == "walk" and near_car():
		drv.mode = "enter"; drv.t = 0.0; drv.from = Vector3(P.x, P.y, P.z); drv.fy = P.face
		play("Jump", 0.05, 0.85, 0.2)
		return true
	if drv.mode == "drive" and absf(S.speed) < 4.0:
		drv.mode = "exit"; drv.t = 0.0; S.on = false; S.crank = -0.6; drv.to = exit_spot(); drv.fy = S.yaw
		play("Jump", 0.05, 0.85, 0.2)
		return true
	return false

func car_physics(dt: float, ix: float, iy: float) -> Dictionary:
	var drive: bool = drv.mode == "drive"
	var run := Input.is_action_pressed("run")
	if not drive: ix = 0.0; iy = 0.0
	var max_st := 0.62 / (1.0 + absf(S.speed) * 0.07)
	S.steer += (-ix * max_st - S.steer) * minf(1.0, dt * (4.0 if ix != 0.0 else 6.0))
	var v0: float = S.speed
	if iy > 0: S.speed += (16.0 if S.speed < 0 else 7.0) * dt
	elif iy < 0: S.speed -= (14.0 if S.speed > 0 else 5.0) * dt
	else: S.speed -= signf(S.speed) * minf(absf(S.speed), 3.2 * dt)
	if drive and Input.is_action_pressed("jump"): S.speed -= signf(S.speed) * minf(absf(S.speed), 14.0 * dt)
	S.speed = clampf(S.speed, -5.0, 14.0 if run else 10.0)
	S.yaw_rate = S.speed * tan(S.steer) / 2.5
	S.yaw += S.yaw_rate * dt
	var nx: float = S.x + sin(S.yaw) * S.speed * dt; var nz: float = S.z + cos(S.yaw) * S.speed * dt
	var lim := Vector2(nx, nz).limit_length(Terreno.LIMITE)
	if lim.distance_to(Vector2(nx, nz)) > 1e-4: S.speed *= -0.25
	nx = lim.x; nz = lim.y
	S.p = clampf(S.p, -0.12, 0.12); S.r = clampf(S.r, -0.12, 0.12); S.h = clampf(S.h, -0.08, 0.08)
	S.pv = clampf(S.pv, -2.0, 2.0); S.rv = clampf(S.rv, -2.0, 2.0); S.hv = clampf(S.hv, -1.5, 1.5)
	S.dist += Vector2(nx - S.x, nz - S.z).length() * (signf(S.speed) if S.speed != 0.0 else 1.0)
	S.x = nx; S.z = nz
	var acc_raw := clampf((S.speed - v0) / maxf(dt, 1e-3), -14.0, 14.0)
	S.acc_f += (acc_raw - S.acc_f) * minf(1.0, dt * 8.0)
	var acc: float = S.acc_f; var lat := clampf(S.speed * S.yaw_rate, -12.0, 12.0)
	# molas: empina ao acelerar, mergulha ao frear, inclina para fora na curva
	var K := 70.0; var Cd := 5.5
	S.pv += (K * (clampf(-acc * 0.008, -0.07, 0.07) - S.p) - Cd * S.pv) * dt; S.p += S.pv * dt
	S.rv += (K * (clampf(lat * 0.012, -0.09, 0.09) - S.r) - Cd * S.rv) * dt; S.r += S.rv * dt
	var bump := 0.0
	if absf(S.speed) > 0.3:
		bump = (sin(S.dist * 6.3) * sin(S.dist * 2.7 + 1.0) * 0.5 + sin(S.dist * 11.7) * 0.25) * minf(1.0, absf(S.speed) / 6.0)
	S.hv += (90.0 * (bump * 0.025 - S.h) - 7.0 * S.hv) * dt; S.h += S.hv * dt
	# motor: partida forte, trepida parado; ao desligar, uns soluços
	var target := (0.55 + 0.25 * minf(1.0, absf(iy))) if S.on else 0.0
	if S.crank > 0: S.crank -= dt; S.engine += (1.6 - S.engine) * minf(1.0, dt * 14.0)
	elif S.crank < 0: S.crank = minf(0.0, S.crank + dt); S.engine += (0.9 * (-S.crank / 0.6) - S.engine) * minf(1.0, dt * 10.0)
	else: S.engine += (target - S.engine) * minf(1.0, dt * 5.0)
	var e: float = S.engine; var tt := ttime
	# terreno: altura e inclinação pelas quatro rodas
	var c := cos(S.yaw); var s := sin(S.yaw)
	var fl := gy(1.05, 1.25, c, s); var fr := gy(-1.05, 1.25, c, s); var bl := gy(1.05, -1.25, c, s); var br := gy(-1.05, -1.25, c, s)
	var k := minf(1.0, dt * 8.0) if dt > 0 else 1.0
	S.pit += (atan2((bl + br) - (fl + fr), 5.0) - S.pit) * k
	S.rol += (atan2((fl + bl) - (fr + br), 4.2) - S.rol) * k
	car.position = Vector3(S.x, (fl + fr + bl + br) / 4.0, S.z)
	car.rotation = Vector3(S.pit, S.yaw, S.rol)
	chassis.position = Vector3(0, S.h + e * (0.011 * sin(tt * 63.0) + 0.006 * sin(tt * 97.0 + 1.0)), 0)
	chassis.rotation = Vector3(S.p + e * 0.004 * sin(tt * 71.0), 0, S.r + e * 0.006 * sin(tt * 53.0 + 2.0))
	for w in wheels:
		w.spin.rotation.x += S.speed * dt / 0.5
		w.steer.rotation.y = S.steer if w.front else 0.0
	steer_spin.rotation.z += (-S.steer * 2.6 - steer_spin.rotation.z) * minf(1.0, dt * 12.0)
	var lit: bool = S.on or S.crank != 0.0
	car_glow.emission_energy_multiplier += ((4.0 if lit else 0.2) - car_glow.emission_energy_multiplier) * minf(1.0, dt * 4.0)
	car_light.light_energy = (0.6 + 3.5 * noite_k) if lit else 0.0
	# fumaça do escapamento
	S.puff_t -= dt
	if e > 0.05 and S.puff_t <= 0:
		S.puff_t = 0.32 - 0.18 * minf(1.0, absf(iy)) - (0.2 if S.crank > 0 else 0.0)
		for p in puffs:
			if p.t >= 1.6:
				p.t = 0.0; p.m.visible = true; p.m.global_position = chassis.to_global(Vector3(-0.48, 0.55, -2.08))
				p.v = Vector3(-s * 0.6 + randf_range(-0.2, 0.2), 0.5, -c * 0.6 + randf_range(-0.2, 0.2))
				break
	for p in puffs:
		if p.t >= 1.6:
			p.m.visible = false
			continue
		p.t += dt; p.m.global_position += p.v * dt; p.v *= 1.0 - dt * 1.2; p.v.y += dt * 0.3
		var kk: float = p.t / 1.6
		p.m.scale = Vector3.ONE * (0.08 + 0.32 * sqrt(kk))
		p.mat.albedo_color.a = 0.55 * (1.0 - kk) * minf(1.0, p.t * 8.0)
	return {acc = acc, lat = lat}

func gy(lx: float, lz: float, c: float, s: float) -> float:
	return Terreno.h(S.x + c * lx + s * lz, S.z - s * lx + c * lz)

func arms_off() -> void:
	for A in arms:
		for m in A.values(): m.visible = false

func seg(m: MeshInstance3D, a: Vector3, b: Vector3, r: float) -> void:
	var d := b - a; var L := d.length()
	if L < 1e-5: return
	var y := d / L
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized(); var z := x.cross(y)
	m.global_transform = Transform3D(Basis(x * r, y * L, z * r), a + d * 0.5)

func car_gnome(dt: float, _f: Dictionary) -> void:
	# o gnomo senta no banco, segura o volante e balança com o carro
	var q := chassis.global_basis.orthonormalized()
	hero.global_transform = Transform3D(q, seat_w())
	drv.blend += ((1.0 if drv.mode == "drive" else 0.0) - drv.blend) * minf(1.0, dt * 8.0)
	var k: float = drv.blend
	if k <= 0.01 or skel == null or bone_body < 0:
		return
	var body_g := skel.global_transform * skel.get_bone_global_pose(bone_body)
	var side_v := q * Vector3(1, 0, 0); var dn := q * Vector3(0, -1, 0)
	for i in 2:
		var A: Dictionary = arms[i]
		var sx := -1.0 if i == 1 else 1.0
		var sh := body_g * Vector3(sx * 0.34, 0.5, 0.02)
		var gr: Vector3 = car_hands[i].global_position
		var el := sh.lerp(gr, 0.5) + side_v * sx * 0.09 + dn * 0.08
		var r := 0.115 * k
		for m in A.values(): m.visible = true
		A.sh.global_transform = Transform3D(Basis().scaled(Vector3.ONE * r), sh)
		seg(A.up, sh, el, r)
		A.el.global_transform = Transform3D(Basis().scaled(Vector3.ONE * r), el)
		seg(A.fo, el, gr, r)
		A.tip.global_transform = Transform3D(Basis().scaled(Vector3.ONE * r), gr)
