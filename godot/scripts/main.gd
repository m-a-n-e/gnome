# Gnomo na Torre — jogabilidade (versão Godot do protótipo).
# Física própria em coordenadas polares (escada, andares, parede e porta), câmera de dentro com corte da parede,
# câmera de fora em terceira pessoa, transição suave entre as duas, carro com rig e o ciclo de dia e noite.
extends Node3D


@onready var world: Node3D = $World
@onready var grass: Node3D = $Grama
@onready var hero: Node3D = $Hero
@onready var cam: Camera3D = $Camera
@onready var sun: DirectionalLight3D = $Sol
@onready var env: Environment = $Ambiente.environment
@onready var ui: CanvasLayer = $UI

var sky_mat: ShaderMaterial
var ap: AnimationPlayer
var skel: Skeleton3D
var lean: GnomeLean
var bone_body := -1

# ---------- estado do gnomo ----------
var P := {x = 0.0, y = 0.0, z = 0.0, vy = 0.0, ground = true, face = 0.0}
var START := Vector3.ZERO
const VJ := 7.4
const G := 20.0

# ---------- superfícies: escadas e andares ----------
var surfaces: Array = []
var blocks: Array = []
var trees: Dictionary = {}   # grade de colisores
var tree_list: Array = []

# ---------- porta ----------
var door: Node3D
var door_w := 2.0
var door_base := 0.0
var OPEN := 1.75
var door_open := false
var door_ang := 0.0
var door_vel := 0.0

# ---------- câmera ----------
var paused := true
var cam_side := -1.0
var cam_yaw_ref := 0.0
var cut_amt := 1.0
var cut_yaw := 0.0
var enter_t := 0.0
var blend_d = null
var cam_ds := 6.0
var last_dt := 0.016
var k_out := 0.0
var out_yaw := 0.0
var out_yaw_vel := 0.0
var out_pitch := 0.3
var out_dist := 5.5
var last_look := -9.0
var view_yaw := 0.0
var ttime := 0.0
var was_out := false
var jump_q := false
var offset := 0.0
var pitch := 0.42
var zoom := 1.0
var yaw_vel := 0.0
var exit_t := 99.0
var was_inside := true
var ext_s := 0.0
var land_t := 0.0
var shown := 0.0
var cam_yaw := 0.0
var cam_y := 0.0
var cur_anim := ""
var wind := 0.0

# ---------- dia e noite ----------
var hour := 9.5
var night_k := 0.0
const SUN_AZ := 3.7
var SUN_DIR := Vector3.UP
var MOON_DIR := Vector3.DOWN
var LIGHT_DIR := Vector3.UP
var TOD: Array = []

# ---------- grama ----------
var chunks: Array = []

# ---------- carro ----------
var car: Node3D
var chassis: Node3D
var steer_spin: Node3D
var car_hands: Array = []
var wheels: Array = []
var car_glow: ShaderMaterial
var car_light: OmniLight3D
var S := {}
var drv := {mode = "walk", t = 0.0, from = Vector3.ZERO, to = Vector3.ZERO, fy = 0.0, blend = 0.0, zoom = 0.0}
var puffs: Array = []
var arms: Array = []
var path_lights: Array = []

func _ready() -> void:
	randomize()
	sky_mat = env.sky.sky_material
	# gnomo
	var gn := hero.get_node("Gnomo")
	ap = gn.find_child("AnimationPlayer", true, false)
	skel = gn.find_child("Skeleton3D", true, false)
	for n in ["Idle", "Walk"]:
		ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	var jump: Animation = ap.get_animation("Jump")
	for t in range(jump.get_track_count() - 1, -1, -1):
		if str(jump.track_get_path(t)).ends_with(":root") and jump.track_get_type(t) == Animation.TYPE_POSITION_3D:
			jump.remove_track(t)
	lean = GnomeLean.new()
	skel.add_child(lean)
	bone_body = skel.find_bone("body")
	for m in gn.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	play("Idle")
	# dados do mundo
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/colliders.json"))
	START = Vector3(data.start.x, 0, data.start.z)
	for t in data.trees:
		add_tree_collider(t[0], t[1], t[2], t[3], t[4])
	door = world.get_node("Casa/Porta")
	door_w = door.get_meta("doorW"); door_base = door.get_meta("doorBase"); OPEN = door.get_meta("OPEN")
	setup_surfaces()
	setup_grass()
	setup_car()
	setup_tod()
	path_lights = world.get_node("Luzes/PostesDoCaminho").get_children()
	reset_hero()
	cam_yaw = (Rules.DA - Rules.CAM_LIM) * Rules.D
	cut_yaw = cam_yaw; cam_yaw_ref = cam_yaw; view_yaw = cam_yaw
	k_out = 1.0; out_yaw = P.face + PI; view_yaw = out_yaw; cut_amt = 0.0  # câmera sempre a de fora (terceira pessoa)
	ui.play_pressed.connect(resume)
	ui.restart_pressed.connect(func(): reset_hero(); resume())
	ui.show_start()

# ================= entrada =================
func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("pause"):
		if paused: resume()
		else: pause()
		get_viewport().set_input_as_handled()
		return
	if paused:
		return
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and k_out >= 0.5:
		out_yaw -= ev.relative.x * 0.0026
		out_pitch = clampf(out_pitch + ev.relative.y * 0.002, -0.1, 1.0)
		last_look = ttime
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var dy := -1.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
			if k_out > 0.5: out_dist = clampf(out_dist + dy * 0.4, 3.0, 11.0)
			else: zoom = clampf(zoom - dy * 0.1, 0.55, 1.8)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			elif k_out > 0.5:
				click_door()
	elif ev.is_action_pressed("jump"):
		jump_q = true
	elif ev.is_action_pressed("restart"):
		reset_hero()
	elif ev.is_action_pressed("interact"):
		if not car_key():
			toggle_door(false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not paused:
		pause()

func pause() -> void:
	if paused: return
	paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.show_pause()

func resume() -> void:
	paused = false
	ui.hide_pause()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func reset_hero() -> void:
	car_exit_now()
	P.x = START.x; P.y = 0.0; P.z = START.z; P.vy = 0.0; P.ground = true; P.face = 0.0
	offset = 0.0

func play(n: String, blend := 0.12, speed := 1.0, at := -1.0) -> void:
	if cur_anim != n:
		ap.play(n, blend, speed)
		cur_anim = n
	elif speed != ap.get_playing_speed():
		ap.play(n, -1, speed)
	if at >= 0.0:
		ap.seek(at, true)

# ================= mundo: escadas, andares e colisores =================
func setup_surfaces() -> void:
	var bnodes := {}
	for n in world.get_node("Casa/Interior/Blocos").get_children():
		bnodes[n.get_meta("block_name")] = n
	var i := 0
	# escadas coladas na parede e mezaninos do lado da porta (mesmo desenho do gerador)
	var hole_end := 18.0 + ST_SPAN - ST_SPAN / ST_N
	var layout := [
		{name = "escada 1", stair = true, a0 = Rules.DA + 18.0, sgn = 1.0, y0 = 0.0, y1 = Rules.LV},
		{name = "andar 1", stair = false, full = true, y0 = Rules.LV, hole = [16.0, hole_end]}]
	for spec in layout:
		if not bnodes.has(spec.name): continue
		var mi: MeshInstance3D = bnodes[spec.name]
		var opaque: ShaderMaterial = mi.material_override
		var fade := ShaderMaterial.new()
		fade.shader = load("res://shaders/block_fade.gdshader")
		for p in ["rough", "tint"]:
			fade.set_shader_parameter(p, opaque.get_shader_parameter(p))
		# corpo de colisão só para os raios que decidem o esmaecimento
		var body := StaticBody3D.new()
		body.collision_layer = 1 << (i + 1)
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var shape: ConcavePolygonShape3D = mi.mesh.create_trimesh_shape()
		shape.backface_collision = true
		cs.shape = shape
		body.add_child(cs)
		mi.add_child(body)
		var bl := {name = spec.name, mesh = mi, opaque = opaque, fade = fade, op = 1.0, hold = 0.0, layer = 1 << (i + 1)}
		blocks.append(bl)
		var sf: Dictionary = spec.duplicate()
		sf.block = bl
		if sf.stair:
			sf.n = ST_N; sf.da = ST_SPAN / ST_N; sf.rise = (sf.y1 - sf.y0) / ST_N
		surfaces.append(sf)
		i += 1

const SR0 := Rules.RW - 1.25
const SR1 := Rules.RW - 0.02
const MEZ_C := 0.4
const ST_N := 18
const ST_SPAN := 60.0

func surf_d(s: Dictionary, a: float) -> float:
	return fposmod(s.sgn * (a - s.a0), 360.0)

# o ponto está na superfície? m encolhe a área (para o gnomo não passar do corrimão)
func in_surf(s: Dictionary, x: float, z: float, m := 0.0) -> bool:
	var r := Vector2(x, z).length(); var a := fposmod(atan2(x, z) / Rules.D, 360.0)
	if s.stair:
		return surf_d(s, a) <= ST_SPAN - (0.5 if m > 0.0 else 0.0) and r >= SR0 + m and r <= SR1 + 0.4
	var dir := Vector2(sin(Rules.DA * Rules.D), cos(Rules.DA * Rules.D))
	if (not s.get("full", false) and Vector2(x, z).dot(dir) < MEZ_C + m) or r > Rules.RW + 0.4: return false
	var dd := Rules.ang_diff(a, Rules.DA)
	var h0: float = s.hole[0]; var h1: float = s.hole[1]
	if m > 0.0:   # a ponta perto da porta ganha folga; a outra é a saída da escada
		if absf(h0) < absf(h1): h0 -= 2.0
		else: h1 += 2.0
	return not (r >= SR0 - 0.05 - m and dd >= h0 and dd <= h1)

func surf_h_at(s: Dictionary, x: float, z: float) -> float:
	return surf_h(s, surf_d(s, fposmod(atan2(x, z) / Rules.D, 360.0)) if s.stair else 0.0)

func surf_h(s: Dictionary, d: float) -> float:
	if s.stair:
		return s.y0 + s.rise * mini(s.n, floori(d / s.da) + 1)
	return s.y0

func surf_under(s: Dictionary, h: float) -> float:
	if s.stair:
		return s.y0   # escada maciça contra a parede
	return h - 0.42

func add_tree_collider(x: float, z: float, r: float, c: float, top: float) -> void:
	var key := Vector2i(floori(x / Rules.TG), floori(z / Rules.TG))
	if not trees.has(key): trees[key] = []
	var t := {x = x, z = z, r = r, c = c, top = top}
	trees[key].append(t)
	tree_list.append(t)

func trees_near(x: float, z: float) -> Array:
	var out := []
	var gx := floori(x / Rules.TG); var gz := floori(z / Rules.TG)
	for i in range(-1, 2):
		for j in range(-1, 2):
			var k := Vector2i(gx + i, gz + j)
			if trees.has(k): out.append_array(trees[k])
	return out

func tree_push(x: float, z: float) -> Vector2:
	for t in trees_near(x, z):
		var dx: float = x - t.x; var dz: float = z - t.z; var d := sqrt(dx * dx + dz * dz)
		if d < t.r:
			var f: float = t.r / maxf(d, 1e-3)
			x = t.x + dx * f; z = t.z + dz * f
	return Vector2(x, z)

# ================= física =================
func heights(x: float, z: float) -> Array:
	var pa := Rules.polar(x, z); var r := pa.x; var a := pa.y
	var base := 0.0
	if r < Rules.rout(a) - 0.2: base = 0.0
	elif absf(Rules.ang_diff(a, Rules.DA)) < Rules.DHALF + 3 and r < Rules.rout(a) + 1.05: base = 0.04
	elif absf(Rules.ang_diff(a, Rules.DA)) < Rules.DHALF + 6 and r < Rules.rout(a) + 1.8: base = -0.12
	else: base = Rules.ground_y(x, z)
	var out := [{h = base, u = -1.0, s = null}]
	for s in surfaces:
		if in_surf(s, x, z):
			var h := surf_h_at(s, x, z)
			out.append({h = h, u = surf_under(s, h), s = s})
	return out

func support(x: float, z: float, y: float) -> Dictionary:
	var hs := heights(x, z)
	var best = null
	for f in hs:
		if f.h <= y + Rules.STEP and (best == null or f.h > best.h):
			best = f
	return best if best != null else hs[0]

func floor_at(x: float, z: float, y: float) -> float:
	return support(x, z, y).h

func blocked(x: float, z: float, y: float) -> bool:
	for f in heights(x, z):
		if f.s != null and f.h > y + Rules.STEP and f.u < y + Rules.TALL:
			return true
	return false

func in_door_ang(a: float, r: float) -> bool:
	return absf(Rules.ang_diff(a, Rules.DA)) * Rules.D * r < Rules.DHALF * Rules.D * Rules.RW - Rules.RAD - 0.05

func try_move(nx: float, nz: float) -> bool:
	var pa := Rules.polar(nx, nz); var r := pa.x; var a := pa.y
	var r0 := Vector2(P.x, P.z).length()
	var on = support(P.x, P.z, P.y).s if (P.ground and P.y > 0.3) else null
	r = maxf(0.001, minf(75.0, r))
	var wi := Rules.RW - 0.55; var wo := Rules.rout(a) + Rules.RAD
	if r > wi and r < wo:
		var pass_: bool = door_ang / OPEN > 0.8 and P.y < 1.0
		if pass_ and in_door_ang(a, r):
			pass
		elif pass_ and r0 > wi - 0.02 and r0 < wo + 0.02:
			var lim := (Rules.DHALF * Rules.D * Rules.RW - Rules.RAD - 0.05) / r / Rules.D
			a = Rules.DA + clampf(Rules.ang_diff(a, Rules.DA), -lim, lim)
		else:
			r = wi if r0 <= (wi + wo) / 2.0 else wo
	nx = r * sin(a * Rules.D); nz = r * cos(a * Rules.D)
	if r > Rules.RW + 0.3:
		var v := tree_push(nx, nz); nx = v.x; nz = v.y
	# no alto (escada/mezanino) só anda para onde ainda há piso na mesma altura: o corrimão segura
	if on != null:
		var ok := false
		for s in surfaces:
			if in_surf(s, nx, nz, 0.32) and absf(surf_h_at(s, nx, nz) - P.y) <= Rules.STEP + 0.05:
				ok = true; break
		if not ok: return false
	if drv.mode == "walk":
		var v := car_push(nx, nz); nx = v.x; nz = v.y
	var dx: float = nx - P.x; var dz: float = nz - P.z; var l := sqrt(dx * dx + dz * dz)
	if l == 0.0: l = 1.0
	if blocked(nx + dx / l * 0.25, nz + dz / l * 0.25, P.y): return false
	if on != null and floor_at(nx + dx / l * 0.3, nz + dz / l * 0.3, P.y) < P.y - 0.5: return false
	P.x = nx; P.z = nz
	return true

# ================= porta =================
func door_safe_amt() -> float:
	var d := maxf(0.0, absf(Rules.ang_diff(cam_yaw_ref / Rules.D, Rules.DA)) - Rules.DHALF - 2.0) * Rules.D
	var f := Rules.CUT_LOW + (Rules.CUT_HIGH - Rules.CUT_LOW) * Rules.sm(Rules.CUT_A, Rules.CUT_B, d)
	return 1.0 if f >= Rules.DOOR_TOP else (Rules.CUT_HIGH - Rules.DOOR_TOP) / (Rules.CUT_HIGH - f)

func near_door() -> bool:
	if P.y > 1.2 or drv.mode != "walk": return false
	var leaf := door.to_global(Vector3(door_w / 2.0, 1.0, 0.0))
	var pa := Rules.polar(P.x, P.z); var r := pa.x; var a := pa.y
	var lat := absf(r * sin(Rules.ang_diff(a, Rules.DA) * Rules.D))
	if lat < 1.45 and r > Rules.RW - 1.4 and r < Rules.rout(Rules.DA) + 2.1: return true
	return Vector2(P.x - leaf.x, P.z - leaf.z).length() < 1.1

func toggle_door(force: bool) -> bool:
	if not force and not near_door(): return false
	var pa := Rules.polar(P.x, P.z)
	if door_open and pa.x > Rules.RW - 0.9 and pa.x < Rules.rout(pa.y) + 0.15 and absf(Rules.ang_diff(pa.y, Rules.DA)) < Rules.DHALF + 2: return false
	door_open = not door_open
	return true

func click_door() -> void:
	# raio do centro da tela contra a caixa da porta
	var vp := get_viewport().get_visible_rect().size * 0.5
	var o := cam.project_ray_origin(vp); var d := cam.project_ray_normal(vp)
	var c := Rules.at(Rules.DA, (Rules.RW + Rules.rout(Rules.DA)) / 2.0 + 0.4, 1.35)
	var b := Basis(Vector3.UP, Rules.DA * Rules.D)
	var half := Vector3(1.4, 1.45, (Rules.rout(Rules.DA) - Rules.RW + 1.8) / 2.0)
	var lo := b.inverse() * (o - c); var ld := b.inverse() * d
	var tmin := -1e9; var tmax := 1e9
	for k in 3:
		if absf(ld[k]) < 1e-6:
			if absf(lo[k]) > half[k]: return
		else:
			var t1 := (-half[k] - lo[k]) / ld[k]; var t2 := (half[k] - lo[k]) / ld[k]
			tmin = maxf(tmin, minf(t1, t2)); tmax = minf(tmax, maxf(t1, t2))
	if tmax < maxf(tmin, 0.0): return
	if near_door(): toggle_door(true)

# ================= carro =================
func setup_car() -> void:
	car = world.get_node("Carro")
	chassis = car.get_node("Chassi")
	steer_spin = chassis.get_node("Volante/Giro")
	car_hands = [steer_spin.get_node("MaoE"), steer_spin.get_node("MaoD")]
	for k in 4:
		var w := car.get_node("Roda%d" % k)
		wheels.append({steer = w, spin = w.get_node("Giro"), front = w.position.z > 0})
	var lan: GeometryInstance3D = chassis.get_node("Lanternas")
	car_glow = (lan.material_override as ShaderMaterial).duplicate()
	lan.material_override = car_glow
	car_light = chassis.get_node("Farol")
	S = {x = car.position.x, z = car.position.z, yaw = car.rotation.y, speed = 0.0, steer = 0.0, dist = 0.0, pit = 0.0, rol = 0.0,
		p = 0.0, pv = 0.0, r = 0.0, rv = 0.0, h = 0.0, hv = 0.0, engine = 0.0, crank = 0.0, on = false, yaw_rate = 0.0, puff_t = 0.0, acc_f = 0.0}
	# fumacinha
	var sphere := SphereMesh.new(); sphere.radius = 1.0; sphere.height = 2.0; sphere.radial_segments = 8; sphere.rings = 4
	for i in 14:
		var m := MeshInstance3D.new(); m.mesh = sphere
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color("#d8d2c4"); mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 1.0
		m.material_override = mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visible = false
		add_child(m)
		puffs.append({m = m, mat = mat, t = 9.0, v = Vector3.ZERO})
	# braços (mangas) para dirigir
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

func car_circles(x: float, z: float, yaw: float) -> Array:
	return [Vector2(x - sin(yaw) * 1.05, z - cos(yaw) * 1.05), Vector2(x + sin(yaw) * 1.05, z + cos(yaw) * 1.05)]

func car_push(x: float, z: float) -> Vector2:
	for c in car_circles(S.x, S.z, S.yaw):
		var dx: float = x - c.x; var dz: float = z - c.y; var d := sqrt(dx * dx + dz * dz); var r := 1.05 + Rules.RAD
		if d < r:
			var f := r / maxf(d, 1e-3); x = c.x + dx * f; z = c.y + dz * f
	return Vector2(x, z)

func near_car() -> bool:
	var pa := Rules.polar(P.x, P.z)
	return Vector2(P.x - S.x, P.z - S.z).length() < 2.9 and P.ground and P.y < 1.0 and pa.x > Rules.rout(pa.y) + 0.3

func seat_w() -> Vector3:
	return chassis.to_global(Vector3(0, 0.5, -0.38))

func exit_spot() -> Vector3:
	var c := cos(S.yaw); var s := sin(S.yaw)
	for l in [Vector2(1.95, -0.3), Vector2(-1.95, -0.3), Vector2(0, -3.1), Vector2(0, 3.1), Vector2(2.2, 1.4), Vector2(-2.2, 1.4)]:
		var x: float = S.x + c * l.x + s * l.y; var z: float = S.z - s * l.x + c * l.y
		var p := tree_push(x, z)
		if Vector2(p.x - x, p.y - z).length() < 0.01 and Vector2(x, z).length() > Rules.rout(Rules.polar(x, z).y) + 0.8:
			return Vector3(x, Rules.ground_y(x, z), z)
	return Vector3(S.x + c * 1.95, Rules.ground_y(S.x, S.z), S.z - s * 1.95)

func car_key() -> bool:
	if drv.mode == "walk" and near_car():
		drv.mode = "enter"; drv.t = 0.0; drv.from = Vector3(P.x, P.y, P.z); drv.fy = P.face
		play("Jump", 0.05, 0.85, 0.2)
		return true
	if drv.mode == "drive" and absf(S.speed) < 4.0:
		drv.mode = "exit"; drv.t = 0.0; S.on = false; S.crank = -0.6; drv.to = exit_spot(); drv.fy = S.yaw
		play("Jump", 0.05, 0.85, 0.2)
		return true
	return drv.mode != "walk"

func car_exit_now() -> void:
	if drv.mode == "walk": return
	drv.mode = "walk"; S.on = false; S.speed = 0.0; hero.scale = Vector3.ONE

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
	var nx: float = S.x + sin(S.yaw) * S.speed * dt; var nz: float = S.z + cos(S.yaw) * S.speed * dt; var hit := 0.0
	for it in 2:
		for c in car_circles(nx, nz, S.yaw):
			var px: float = c.x; var pz: float = c.y
			var pa := Rules.polar(c.x, c.y); var ro := Rules.rout(pa.y) + 1.1
			if pa.x < ro: px = c.x / pa.x * ro; pz = c.y / pa.x * ro
			if pa.x > 118: px = c.x / pa.x * 118; pz = c.y / pa.x * 118
			for t in trees_near(px, pz):
				var rr: float = t.r - Rules.RAD + 1.05; var dx: float = px - t.x; var dz: float = pz - t.z; var d := sqrt(dx * dx + dz * dz)
				if d < rr:
					var f := rr / maxf(d, 1e-3); px = t.x + dx * f; pz = t.z + dz * f
			if Vector2(px - c.x, pz - c.y).length() > 1e-4:
				nx += px - c.x; nz += pz - c.y; hit = maxf(hit, absf(S.speed))
	if hit > 0.5:
		S.pv += signf(S.speed) * minf(hit, 10.0) * 0.05; S.hv += minf(hit, 10.0) * 0.03; S.speed *= -0.25
	S.p = clampf(S.p, -0.12, 0.12); S.r = clampf(S.r, -0.12, 0.12); S.h = clampf(S.h, -0.08, 0.08)
	S.pv = clampf(S.pv, -2.0, 2.0); S.rv = clampf(S.rv, -2.0, 2.0); S.hv = clampf(S.hv, -1.5, 1.5)
	S.dist += Vector2(nx - S.x, nz - S.z).length() * (signf(S.speed) if S.speed != 0.0 else 1.0)
	S.x = nx; S.z = nz
	var acc_raw := 0.0 if hit > 0.5 else clampf((S.speed - v0) / maxf(dt, 1e-3), -14.0, 14.0)
	S.acc_f += (acc_raw - S.acc_f) * minf(1.0, dt * 8.0)
	var acc: float = S.acc_f; var lat := clampf(S.speed * S.yaw_rate, -12.0, 12.0)
	# molas da suspensão: empina ao acelerar, mergulha ao frear, inclina para fora na curva
	var K := 70.0; var Cd := 5.5
	S.pv += (K * (clampf(-acc * 0.008, -0.07, 0.07) - S.p) - Cd * S.pv) * dt; S.p += S.pv * dt
	S.rv += (K * (clampf(lat * 0.012, -0.09, 0.09) - S.r) - Cd * S.rv) * dt; S.r += S.rv * dt
	var bump := 0.0
	if absf(S.speed) > 0.3:
		bump = (sin(S.dist * 6.3) * sin(S.dist * 2.7 + 1.0) * 0.5 + sin(S.dist * 11.7) * 0.25) * minf(1.0, absf(S.speed) / 6.0)
	S.hv += (90.0 * (bump * 0.025 - S.h) - 7.0 * S.hv) * dt; S.h += S.hv * dt
	# motor: partida forte, trepida em marcha lenta; ao desligar, uns soluços e para
	var target := (0.55 + 0.25 * minf(1.0, absf(iy))) if S.on else 0.0
	if S.crank > 0: S.crank -= dt; S.engine += (1.6 - S.engine) * minf(1.0, dt * 14.0)
	elif S.crank < 0: S.crank = minf(0.0, S.crank + dt); S.engine += (0.9 * (-S.crank / 0.6) - S.engine) * minf(1.0, dt * 10.0)
	else: S.engine += (target - S.engine) * minf(1.0, dt * 5.0)
	var e: float = S.engine; var tt := ttime
	# terreno: altura e inclinação pelas quatro rodas
	var c := cos(S.yaw); var s := sin(S.yaw)
	var fl := gy(1.05, 1.25, c, s); var fr := gy(-1.05, 1.25, c, s); var bl := gy(1.05, -1.25, c, s); var br := gy(-1.05, -1.25, c, s)
	S.pit += (atan2((bl + br) - (fl + fr), 5.0) - S.pit) * minf(1.0, dt * 8.0)
	S.rol += (atan2((fl + bl) - (fr + br), 4.2) - S.rol) * minf(1.0, dt * 8.0)
	car.position = Vector3(S.x, (fl + fr + bl + br) / 4.0, S.z)
	car.rotation = Vector3(S.pit, S.yaw, S.rol)
	chassis.position = Vector3(0, S.h + e * (0.011 * sin(tt * 63.0) + 0.006 * sin(tt * 97.0 + 1.0)), 0)
	chassis.rotation = Vector3(S.p + e * 0.004 * sin(tt * 71.0), 0, S.r + e * 0.006 * sin(tt * 53.0 + 2.0))
	for w in wheels:
		w.spin.rotation.x += S.speed * dt / 0.5
		w.steer.rotation.y = S.steer if w.front else 0.0
	steer_spin.rotation.z += (-S.steer * 2.6 - steer_spin.rotation.z) * minf(1.0, dt * 12.0)
	var lit: bool = S.on or S.crank != 0.0
	var ge: float = car_glow.get_shader_parameter("emission_energy")
	car_glow.set_shader_parameter("emission_energy", ge + ((1.6 if lit else 0.2) - ge) * minf(1.0, dt * 4.0))
	car_light.light_energy = 6.0 * (0.25 + night_k) / PI if lit else 0.0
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
		var k: float = p.t / 1.6
		p.m.scale = Vector3.ONE * (0.08 + 0.32 * sqrt(k))
		p.mat.albedo_color.a = 0.55 * (1.0 - k) * minf(1.0, p.t * 8.0)
	return {acc = acc, lat = lat}

func gy(lx: float, lz: float, c: float, s: float) -> float:
	return Rules.ground_y(S.x + c * lx + s * lz, S.z - s * lx + c * lz)

func arms_off() -> void:
	for A in arms:
		for m in A.values(): m.visible = false

func seg(m: MeshInstance3D, a: Vector3, b: Vector3, r: float) -> void:
	var d := b - a; var L := d.length()
	if L < 1e-5: return
	var y := d / L
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized(); var z := x.cross(y)
	m.global_transform = Transform3D(Basis(x * r, y * L, z * r), a + d * 0.5)

func car_gnome(dt: float, f: Dictionary) -> void:
	# o gnomo senta no banco, segura o volante e balança com o carro
	var q := chassis.global_basis.orthonormalized()
	hero.global_transform = Transform3D(q, seat_w())
	drv.blend += ((1.0 if drv.mode == "drive" else 0.0) - drv.blend) * minf(1.0, dt * 8.0)
	var k: float = drv.blend
	if k <= 0.01:
		return
	lean.body_extra = Vector3(k * clampf(S.p * 1.2, -0.15, 0.15), k * clampf(S.steer * 0.35, -0.22, 0.22), k * clampf(S.r * 1.6 + S.steer * 0.12, -0.22, 0.22))
	lean.hat_extra = Vector3(k * (S.pv * 0.05 + clampf(-f.acc * 0.012, -0.15, 0.15)), 0, k * (-f.lat * 0.012 - S.rv * 0.04))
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

# ================= quadro a quadro =================
func _process(delta: float) -> void:
	var dt := minf(0.05, delta)
	if not paused:
		step(dt)
	view()

func step(dt: float) -> void:
	last_dt = dt
	hour = fmod(hour + dt / 25.0 * (40.0 if Input.is_action_pressed("time_fast") else 1.0), 24.0)
	var ix := Input.get_axis("move_left", "move_right")
	var iy := Input.get_axis("move_back", "move_forward")
	ix = signf(ix); iy = signf(iy)
	var f := car_physics(dt, ix, iy)
	var in_car: bool = drv.mode != "walk"
	if in_car: ix = 0.0; iy = 0.0; jump_q = false
	var len_ := sqrt(ix * ix + iy * iy)
	var run := Input.is_action_pressed("run")
	if len_ > 0.0:
		ix /= len_; iy /= len_
		var s := sin(view_yaw); var c := cos(view_yaw)
		var vx := c * ix - s * iy; var vz := -s * ix - c * iy; var sp := (5.2 if run else 3.2) * dt
		if not try_move(P.x + vx * sp, P.z + vz * sp):
			try_move(P.x + vx * sp, P.z); try_move(P.x, P.z + vz * sp)
		P.face = Rules.turn(P.face, atan2(vx, vz), minf(1.0, dt * 14.0))
		offset *= 1.0 - minf(1.0, dt * 2.0)
	if jump_q and P.ground:
		P.vy = VJ; P.ground = false; play("Jump", 0.05, 0.9, 0.32); land_t = 0.0
	jump_q = false
	var g := floor_at(P.x, P.z, P.y)
	if P.ground and P.y - g <= Rules.STEP:
		P.y = g
	else:
		P.ground = false; P.vy -= G * dt
		var ny: float = P.y + P.vy * dt
		if P.vy > 0:
			for fh in heights(P.x, P.z):
				if fh.s != null and P.y + Rules.TALL <= fh.u and ny + Rules.TALL > fh.u:
					P.vy = 0.0; ny = P.y
		if P.vy <= 0 and ny <= g:
			P.y = g; P.vy = 0.0; P.ground = true; play("Jump", 0.03, 1.3, 1.0); land_t = 0.22
		else:
			P.y = ny
	land_t -= dt
	if not in_car and P.ground and (land_t <= 0 or len_ > 0):
		play("Walk" if len_ > 0 else "Idle", 0.12, (1.5 if run else 1.0) if len_ > 0 else 1.0)
	lean.body_extra = Vector3.ZERO; lean.hat_extra = Vector3.ZERO
	shown = shown + (P.y - shown) * minf(1.0, dt * 18.0) if P.ground else P.y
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
		var yaw := Rules.turn(ya, yb, e3)
		var sq := (1.0 - 0.5 * u) if u < 0.12 else ((1.0 - (u - 0.9) * 1.2) if u > 0.9 else 1.0 + 0.06 * sin(PI * u))
		hero.global_transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(1.0 / sqrt(sq), sq, 1.0 / sqrt(sq))), pos)
		P.x = pos.x; P.z = pos.z; P.face = yaw
		if u >= 1.0:
			if drv.mode == "enter":
				drv.mode = "drive"; S.hv -= 0.9; S.rv += 0.25; S.on = true; S.crank = 0.5; play("Idle", 0.15)
			else:
				drv.mode = "walk"; P.x = drv.to.x; P.z = drv.to.z; P.y = drv.to.y; P.vy = 0.0; P.ground = true; P.face = yaw
				shown = P.y; S.hv += 0.5; play("Jump", 0.03, 1.3, 1.0); land_t = 0.22
				hero.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(P.x, P.y, P.z))
	if drv.mode != "drive":
		arms_off(); drv.blend = 0.0
	else:
		car_gnome(dt, f)
		P.x = hero.global_position.x; P.z = hero.global_position.z; P.y = Rules.ground_y(P.x, P.z); P.ground = true; P.face = S.yaw; shown = hero.global_position.y
	var rr := Vector2(P.x, P.z).length(); var inside := rr < Rules.RW - 0.3
	if inside:
		offset *= 1.0 - minf(1.0, dt * 3.0); pitch += (0.42 - pitch) * minf(1.0, dt * 3.0)
	# dentro de casa a câmera fica a pelo menos CAM_LIM graus da porta, para o corte nunca atravessá-la
	var tgt := atan2(P.x, P.z) + offset
	if was_inside and not inside: exit_t = 0.0
	exit_t += dt; was_inside = inside
	if inside:
		var dd := Rules.ang_diff(tgt / Rules.D, Rules.DA)
		if absf(dd) < Rules.CAM_LIM:
			if absf(dd) > 14: cam_side = signf(dd)
			tgt = (Rules.DA + cam_side * Rules.CAM_LIM) * Rules.D
		else:
			cam_side = signf(dd)
	# mola criticamente amortecida: começa e termina devagar; na saída fica bem mais lenta
	var w := 1.15 if exit_t < 3.2 else (5.0 if inside and cut_amt < 0.9 else 3.2)
	var dy := atan2(sin(tgt - cam_yaw), cos(tgt - cam_yaw))
	yaw_vel += (w * w * dy - 2.0 * w * yaw_vel) * dt; cam_yaw += yaw_vel * dt
	cam_y += ((P.y if P.ground else minf(P.y, cam_y + 1.0)) - cam_y) * minf(1.0, dt * 3.0)
	cut_yaw = cam_yaw; cam_yaw_ref = cam_yaw
	# fora da árvore: câmera em terceira pessoa atrás do gnomo
	ttime += dt
	var outside := true  # dentro de casa a câmera continua a mesma de fora
	if outside and not was_out and k_out < 0.01:
		out_yaw = view_yaw; out_yaw_vel = 0.0; out_pitch = 0.3
	enter_t = 0.0 if outside else enter_t + dt
	var hold_out := not outside and k_out > 0 and rr > Rules.RW - 0.9 and enter_t < 1.2
	if not outside and not hold_out and k_out >= 0.999:
		cam_yaw = view_yaw; yaw_vel = 0.0
	was_out = outside
	if outside: k_out = minf(1.0, k_out + dt / 1.8)
	elif not hold_out: k_out = maxf(0.0, k_out - dt / 1.8)
	var follow: bool = len_ > 0 or (drv.mode == "drive" and absf(S.speed) > 0.6)
	if outside and (k_out < 1.0 or (follow and ttime - last_look > 1.2)):
		var wv := 1.4 if k_out < 1.0 else (2.2 if drv.mode == "drive" else 1.6)
		var dv := atan2(sin(P.face + PI - out_yaw), cos(P.face + PI - out_yaw))
		out_yaw_vel += (wv * wv * dv - 2.0 * wv * out_yaw_vel) * dt
	else:
		out_yaw_vel *= 1.0 - minf(1.0, dt * 6.0)
	out_yaw += out_yaw_vel * dt
	cut_amt = 0.0  # sem corte da parede
	ext_s += (Rules.sm(Rules.RW - 0.4, Rules.RW + 3.0, rr) - ext_s) * minf(1.0, dt * (0.9 if exit_t < 3.2 else 2.0))
	door_vel += ((OPEN if door_open else 0.0) - door_ang) * 60.0 * dt - door_vel * 9.0 * dt
	door_ang += door_vel * dt
	door.rotation.y = door_base + door_ang
	wind += dt
	var near := near_door()
	var msg := ""
	if near: msg = "E: fechar a porta" if door_open else "E: abrir a porta"
	elif drv.mode == "drive": msg = "E: sair do carro" if absf(S.speed) < 4.0 else ""
	elif drv.mode == "walk" and near_car(): msg = "E: entrar no carro"
	ui.set_prompt(msg)
	fades(dt)

# ---------- esmaecer escada/andar que tapa o gnomo ----------
var last_mine = null
func fades(dt: float) -> void:
	var to_cam := (cam.global_position - hero.global_position).normalized()
	var side := Vector3(to_cam.z, 0, -to_cam.x).normalized()
	var mine = null
	if P.ground:
		var su = support(P.x, P.z, P.y).s
		mine = su.block if su != null else null
		last_mine = mine
	var own = mine if P.ground else last_mine
	var space := get_world_3d().direct_space_state
	for b in blocks:
		var hit := false
		if b != own:
			var n := 0; var core := 0
			for o in [[0.55, 0.0], [1.1, 0.0], [1.6, 0.0], [1.1, 0.3], [1.1, -0.3]]:
				var from: Vector3 = hero.global_position + Vector3(0, o[0], 0) + side * o[1] + to_cam * 0.45
				var q := PhysicsRayQueryParameters3D.create(from, from + to_cam * 60.0, b.layer)
				q.hit_back_faces = true
				if not space.intersect_ray(q).is_empty():
					n += 1
					if o[1] == 0.0 and o[0] < 1.5: core += 1
			hit = core >= 2 or n >= 4
		b.hold = 0.35 if hit else b.hold - dt
		b.op += ((0.2 if b.hold > 0 else 1.0) - b.op) * minf(1.0, dt * 9.0)
		var faded: bool = b.op < 0.97
		b.mesh.material_override = b.fade if faded else b.opaque
		if faded: b.fade.set_shader_parameter("alpha", b.op)

# ---------- câmera ----------
func cam_hit(t: Vector3, dir: Vector3, max_d: float) -> float:
	var t_in := Vector2(t.x, t.z).length() < Rules.RW - 0.2
	var d := 0.35
	while d < max_d:
		var p := t + dir * d
		var r := Vector2(p.x, p.z).length()
		var pa := Rules.polar(p.x, p.z).y
		var vao := door_open and absf(Rules.ang_diff(pa, Rules.DA)) < Rules.DHALF - 2.5 and p.y > 0.05 and p.y < 2.2  # vão da porta aberta
		if r < Rules.RW - 0.3:  # oco do tronco: só o piso de cima bloqueia
			if t.y < Rules.LV - 0.2 and p.y > Rules.LV - 0.45 and p.y < Rules.HW + 0.3: return d
			if t.y >= Rules.LV - 0.2 and p.y < Rules.LV + 0.25: return d
		elif not vao and p.y < Rules.HW + (0.3 if t_in else 1.0) and r < Rules.rout(pa) + 0.35: return d
		for c in trees_near(p.x, p.z):
			if p.y < c.top and Vector2(p.x - c.x, p.z - c.z).length() < c.r - Rules.RAD + 0.3: return d
		d += 0.1
	return max_d

func view() -> void:
	var vs := get_viewport().get_visible_rect().size
	var w := vs.x; var h := vs.y
	var span := maxf(14.5, 18.5 * h / w) / zoom / 2.0
	var e := k_out * k_out * (3.0 - 2.0 * k_out); var kk := 0.4 + 0.6 * ext_s
	var hp := hero.global_position
	var hr := Vector2(hp.x, hp.z).length(); var ha := Rules.polar(hp.x, hp.z).y
	var wd := Rules.sm(Rules.DHALF + 10, Rules.DHALF, absf(Rules.ang_diff(ha, Rules.DA)))
	var tr := 1.0
	var t := Vector3(hp.x * kk, cam_y + 2.0, hp.z * kk).lerp(Vector3(hp.x * tr, shown + 1.25 + drv.zoom * 0.15, hp.z * tr), e)
	var bd := atan2(sin(out_yaw - cam_yaw), cos(out_yaw - cam_yaw))
	if e > 0 and e < 1 and blend_d != null:
		while bd - blend_d > PI: bd -= TAU
		while bd - blend_d < -PI: bd += TAU
	blend_d = bd
	view_yaw = cam_yaw + bd * e
	var pit := pitch + (out_pitch - pitch) * e
	var f_in := 5.0; var f_out := 58.0
	var fov := exp(log(f_in) + (log(f_out) - log(f_in)) * e)
	var h_in := span; var h_out: float = (out_dist + drv.zoom) * tan(f_out / 2.0 * Rules.D)
	var hh := exp(log(h_in) + (log(h_out) - log(h_in)) * e)
	var dist := hh / tan(fov / 2.0 * Rules.D)
	var dir := Vector3(sin(view_yaw) * cos(pit), sin(pit), cos(view_yaw) * cos(pit))
	if e > 0.8:
		var hit := maxf(0.7, cam_hit(t, dir, dist) - 0.3)
		cam_ds = hit if hit < cam_ds else cam_ds + (hit - cam_ds) * minf(1.0, last_dt * 2.2)
		dist = minf(dist, cam_ds)
	else:
		cam_ds = dist
	var dh := Vector2(dir.x, dir.z).length()
	if dh == 0.0: dh = 1.0
	RenderingServer.global_shader_parameter_set("tree_plane", Vector4(-dir.x / dh, 0, -dir.z / dh, 16.0 + maxf(0.0, (e - 0.93) / 0.07) * 3000.0))
	RenderingServer.global_shader_parameter_set("cut_yaw", cut_yaw)
	RenderingServer.global_shader_parameter_set("cut_amt", cut_amt)
	RenderingServer.global_shader_parameter_set("wind_time", wind)
	cam.fov = fov
	cam.global_position = t + dir * dist
	cam.look_at(t, Vector3.UP)
	var DH := 22.0
	var far_in := dist + DH * cos(pit) + (t.y + 0.3) * sin(pit)
	var far := far_in + (900.0 - far_in) * e
	cam.near = maxf(0.08, (dist - 40.0) * (1.0 - e) + 0.08 * e)
	cam.far = far
	env.fog_depth_begin = (far_in - 5.0) * (1.0 - e) + 70.0 * e
	env.fog_depth_end = far_in * (1.0 - e) + 320.0 * e
	sky_mat.set_shader_parameter("mode", e)
	sky_mat.set_shader_parameter("yaw", view_yaw)
	sky_mat.set_shader_parameter("aspect", w / h)
	sky_mat.set_shader_parameter("span", span)
	sky_mat.set_shader_parameter("hor", (DH * sin(pit) - (t.y + 0.3) * cos(pit)) / span)
	sky_mat.set_shader_parameter("tan_h", tan(fov / 2.0 * Rules.D))
	sky_mat.set_shader_parameter("pix", 2.0 / h)
	sky_mat.set_shader_parameter("time", ttime)
	# profundidade de campo: nítido na altura do gnomo
	var focus := (hp + Vector3(0, 0.8, 0) - cam.global_position).dot(-dir)
	var ca: CameraAttributesPractical = cam.attributes
	var s0 := 5.0 + 4.0 * e; var s1 := 13.0 + 25.0 * e
	ca.dof_blur_far_distance = focus + s0; ca.dof_blur_far_transition = s1
	ca.dof_blur_near_distance = maxf(0.1, focus - s0); ca.dof_blur_near_transition = minf(s1, maxf(0.1, focus - s0))
	update_grass(focus, 12.0 + 4.0 * e, e)
	day_night()
	sun.directional_shadow_max_distance = lerpf(dist + 30.0, 70.0, e)
	# raios de sol: névoa volumétrica bem fraca só lá fora, de dia (o sol atravessa as copas e forma feixes)
	var day := Rules.sm(-0.02, 0.14, SUN_DIR.y)
	env.volumetric_fog_density = 0.0035 * e * day
	env.volumetric_fog_enabled = env.volumetric_fog_density > 0.0001
	ui.set_night(night_k)

# ---------- grama: perto do foco usa tufos densos; longe, tufos leves e menos tufos ----------
func setup_grass() -> void:
	var by_key := {}
	for n in grass.get_children():
		var key := String(n.name).trim_suffix("_P").trim_suffix("_L")
		if not by_key.has(key): by_key[key] = {near_n = false, c = n.get_meta("center"), n = n.get_meta("count"), cnt = -1}
		if String(n.name).ends_with("_P"): by_key[key].p = n
		else: by_key[key].l = n
	chunks = by_key.values()

func update_grass(focus: float, near_range: float, e: float) -> void:
	var fwd := -cam.global_basis.z
	var cp := cam.global_position
	for c in chunks:
		var z: float = (c.c - cp).dot(fwd)
		var dd := absf(z - focus)
		c.near_n = dd < near_range + 1.5 if c.near_n else dd < near_range
		var cnt: int = c.n
		if e > 0.5: cnt = ceili(c.n * clampf(45.0 / maxf(z, 1.0), 0.25, 1.0))
		if c.p.visible != c.near_n:
			c.p.visible = c.near_n; c.l.visible = not c.near_n
		if cnt != c.cnt:
			c.cnt = cnt
			c.p.multimesh.visible_instance_count = cnt; c.l.multimesh.visible_instance_count = cnt

# ---------- dia e noite: 1 hora do jogo = 25 s ----------
func setup_tod() -> void:
	var rows := [
		[-1.0, "#040816", "#121c3c", "#000000", "#121a2a", "#000000", 0.0, "#5a6c9a", "#24242c", 0.5, [0.2, 0.24, 0.38], "#232c48", "#0e1322"],
		[-0.3, "#050a1e", "#17234a", "#000000", "#16202e", "#000000", 0.0, "#5b6f9e", "#2a2a30", 0.55, [0.22, 0.26, 0.4], "#2a3350", "#121829"],
		[-0.1, "#1a2350", "#4a4070", "#6a3050", "#363a4e", "#000000", 0.0, "#8a87b0", "#3a3434", 0.7, [0.45, 0.42, 0.6], "#6a5a80", "#2e2a48"],
		[-0.02, "#3a4a8a", "#f08a5a", "#ff7a40", "#7e6c52", "#ff8a4a", 0.9, "#ffb08a", "#4a3a2a", 0.9, [0.8, 0.62, 0.62], "#ffa070", "#6a4a6a"],
		[0.1, "#5a8ad0", "#ffc890", "#ffb060", "#a8a46c", "#ffc07a", 2.4, "#ffd8b0", "#6a5838", 1.1, [1.0, 0.86, 0.76], "#fff0d0", "#b09090"],
		[0.32, "#4a96e2", "#cee8f8", "#ffecaa", "#9fb874", "#fff1d6", 3.3, "#dcecff", "#6f6038", 1.35, [1.0, 1.0, 1.0], "#ffffff", "#c4d0e2"],
		[1.0, "#3f8ee0", "#c8e6fa", "#ffecaa", "#9fb874", "#fff4e0", 3.4, "#dcecff", "#6f6038", 1.4, [1.0, 1.0, 1.0], "#ffffff", "#c8d4e6"]]
	for r in rows:
		var o := []
		for v in r:
			if v is String: o.append(Color.html(v).srgb_to_linear())
			elif v is Array: o.append(Vector3(v[0], v[1], v[2]))
			else: o.append(v)
		TOD.append(o)

func _lerp_v(a, b, f: float):
	if a is Color: return (a as Color).lerp(b, f)
	if a is Vector3: return (a as Vector3).lerp(b, f)
	return lerpf(a, b, f)

func day_night() -> void:
	var th := (hour - 6.0) / 12.0 * PI
	var H := Vector3(sin(SUN_AZ), 0, cos(SUN_AZ))
	var E := Vector3.UP.cross(H).normalized()
	var Up := Vector3.UP * sin(62 * Rules.D) + H * cos(62 * Rules.D)
	SUN_DIR = (E * cos(th) + Up * sin(th)).normalized()
	MOON_DIR = -SUN_DIR; MOON_DIR.y += 0.08; MOON_DIR = MOON_DIR.normalized()
	var sY := SUN_DIR.y
	var k := 0
	while k < TOD.size() - 2 and TOD[k + 1][0] < sY: k += 1
	var A: Array = TOD[k]; var B: Array = TOD[k + 1]
	var f := clampf((sY - A[0]) / (B[0] - A[0]), 0.0, 1.0); var f2 := f * f * (3.0 - 2.0 * f)
	var L := func(i): return _lerp_v(A[i], B[i], f2)
	var col := func(i) -> Vector3: var c: Color = L.call(i); return Vector3(c.r, c.g, c.b)
	sky_mat.set_shader_parameter("zen", col.call(1)); sky_mat.set_shader_parameter("hor_c", col.call(2))
	sky_mat.set_shader_parameter("glow", col.call(3)); sky_mat.set_shader_parameter("fogc", col.call(4))
	sky_mat.set_shader_parameter("mtn", L.call(10)); sky_mat.set_shader_parameter("c_lit", col.call(11)); sky_mat.set_shader_parameter("c_dark", col.call(12))
	env.fog_light_color = (L.call(4) as Color).linear_to_srgb()
	night_k = 1.0 - clampf((sY + 0.12) / 0.14, 0.0, 1.0)
	sky_mat.set_shader_parameter("night", night_k)
	sky_mat.set_shader_parameter("sun_d", SUN_DIR); sky_mat.set_shader_parameter("moon_d", MOON_DIR)
	sky_mat.set_shader_parameter("hemi_sky", col.call(7)); sky_mat.set_shader_parameter("hemi_ground", col.call(8))
	env.ambient_light_energy = L.call(9) / PI
	if sY > -0.04:
		LIGHT_DIR = SUN_DIR; sun.light_color = (L.call(5) as Color).linear_to_srgb(); sun.light_energy = L.call(6) * Rules.sm(-0.04, 0.03, sY) / PI
	else:
		LIGHT_DIR = MOON_DIR; sun.light_color = Color("#a9bdff"); sun.light_energy = 0.85 * Rules.sm(-0.04, -0.16, sY) / PI
	if LIGHT_DIR.y < 0.12:
		LIGHT_DIR.y = 0.12; LIGHT_DIR = LIGHT_DIR.normalized()
	sun.global_basis = Basis.looking_at(-LIGHT_DIR, Vector3.UP if absf(LIGHT_DIR.y) < 0.99 else Vector3.FORWARD)
	var en := (14.0 + 10.0 * night_k) / PI
	for l in path_lights: l.light_energy = en
	var hh := floori(hour); var mm := floori((hour - hh) * 6.0) * 10
	var ic := "☀" if sY > 0.12 else ("🌅" if sY > -0.06 else "🌙")
	ui.set_clock("%s %02d:%02d  ·  Esc pausa" % [ic, hh, mm])
