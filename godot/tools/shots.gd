extends SceneTree
# Testes com imagens: xvfb-run godot --path . --script res://tools/shots.gd -- <cena>
var main: Node3D
func sim(sec: float) -> void:
	for i in int(sec * 30.0):
		main.step(1.0 / 30.0)
func shot(nm: String) -> void:
	main.view()
	for i in 3: await process_frame
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	root.get_viewport().get_texture().get_image().save_png("/tmp/shots/%s.png" % nm)
	print("foto ", nm, " triângulos=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " objetos=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
func walk_to(x: float, z: float, max_t: float) -> void:
	var n := int(max_t * 30.0)
	for i in n:
		var d := Vector2(x - main.P.x, z - main.P.z)
		if d.length() < 0.15: break
		d = d.normalized() * 3.2 / 30.0
		var np := Paredao.prende(Vector2(main.P.x + d.x, main.P.z + d.y))   # o mesmo limite do jogo
		main.P.x = np.x; main.P.z = np.y; main.P.face = atan2(d.x, d.y)
		main.play("Walk")
		main.step(1.0 / 30.0)
func _init() -> void:
	var sc: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "basic"
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	while not main.pronto: await process_frame
	sim(0.5)
	if sc == "basic":
		main.out_yaw = 2.6; main.out_pitch = 0.28; main.out_dist = 5.5; main.cam_ds = 5.5
		await shot("inicio")
		main.out_pitch = 0.05; main.out_dist = 3.0; main.cam_ds = 3.0; await shot("rente")
		main.out_pitch = 0.55; main.out_dist = 11.0; main.cam_ds = 11.0; await shot("alto")
	elif sc == "paredao":
		# o gnomo vai até o pé do paredão em alguns ângulos; fotos de perto, de longe e do centro
		for i in [0, 1, 2]:
			var t: float = [0.4, 2.3, 4.4][i]
			var lim := Paredao.limite(t) - 0.2
			main.P.x = cos(t) * (lim - 14.0); main.P.z = sin(t) * (lim - 14.0)
			main.P.y = Terreno.h(main.P.x, main.P.z); main.shown = main.P.y
			walk_to(cos(t) * (lim + 3.0), sin(t) * (lim + 3.0), 8.0)   # tenta passar do limite
			print("ang %.1f limite %.2f gnomo em %.2f" % [t, Paredao.limite(t), Vector2(main.P.x, main.P.z).length()])
			var ol := -t + PI * 0.5   # câmera olhando para o paredão (de dentro para fora)
			main.out_yaw = atan2(-cos(t), -sin(t)) + 0.35; main.out_pitch = 0.18; main.out_dist = 7.0; main.cam_ds = 7.0
			sim(0.2); await shot("par_%d_perto" % i)
			main.out_pitch = 0.05; main.out_dist = 12.0; main.cam_ds = 12.0; main.out_yaw += 0.6
			await shot("par_%d_rente" % i)
		# distância média, com sol de tarde batendo na face (vários ângulos)
		main.hora = 15.5
		for i in [0, 1, 2]:
			var t: float = [1.2, 3.3, 5.6][i]
			var r := Paredao.limite(t) - 45.0
			main.P.x = cos(t) * r; main.P.z = sin(t) * r; main.P.y = Terreno.h(main.P.x, main.P.z); main.shown = main.P.y
			main.out_yaw = atan2(-cos(t), -sin(t)) + 0.25; main.out_pitch = 0.02; main.out_dist = 4.0; main.cam_ds = 4.0
			sim(0.1); await shot("par_medio_%d" % i)
		main.hora = 9.5
		# de longe: do meio do campo olhando para o paredão
		main.P.x = 150.0; main.P.z = 60.0; main.P.y = Terreno.h(150, 60); main.shown = main.P.y
		main.out_yaw = atan2(-1.0, -0.4); main.out_pitch = 0.1; main.out_dist = 6.0; main.cam_ds = 6.0
		sim(0.2); await shot("par_longe")
		main.P.x = 0.0; main.P.z = 0.0; main.P.y = Terreno.h(0, 0); main.shown = main.P.y
		main.out_yaw = 1.0; main.out_pitch = 0.08; sim(0.2); await shot("par_centro")
	elif sc == "rastro":
		walk_to(0.0, -6.0, 4.0)
		main.out_yaw = 0.35; main.out_pitch = 0.42; main.out_dist = 3.6; main.cam_ds = 3.6; await shot("rastro0")
		sim(1.0); await shot("rastro1")
		main.jump_q = true; sim(0.25); await shot("pulo_ar")
		sim(0.5); await shot("pulo_caiu")
		sim(3.5); await shot("voltou")
	elif sc == "arvore":
		walk_to(4.0, -6.0, 4.0)
		main.out_yaw = 2.6; main.out_pitch = 0.12; main.out_dist = 7.0; main.cam_ds = 7.0; await shot("arvore0")
		main.out_yaw = 0.6; main.out_pitch = 0.35; main.out_dist = 11.0; main.cam_ds = 11.0; await shot("arvore1")
		main.out_yaw = 3.6; main.out_pitch = 0.55; main.out_dist = 12.0; main.cam_ds = 12.0; await shot("arvore2")
		main.out_yaw = 5.0; main.out_pitch = 0.05; main.out_dist = 6.0; main.cam_ds = 6.0; await shot("arvore3")
		main.out_yaw = 2.6; main.out_pitch = 0.6; main.out_dist = 40.0; main.cam_ds = 40.0; await shot("arvore4")
	elif sc == "barba" or sc == "barba_sem":
		if sc == "barba_sem": main.hero.find_child("Barba", true, false).visible = false
		var sk: Skeleton3D = main.hero.find_child("Skeleton3D", true, false)
		var b1 := sk.find_bone("beard.1"); var b3 := sk.find_bone("beard.3")
		var r0: Vector3 = sk.get_bone_global_rest(b3).origin - sk.get_bone_global_rest(b1).origin
		DirAccess.make_dir_recursive_absolute("/tmp/shots")
		var fases := [["parado", "", 1.5], ["andando", "move_forward", 2.0], ["puloandando", "jump", 1.2], ["correndo", "run", 2.0], ["pulocorrendo", "jump", 1.2], ["freou", "", 1.2], ["pulo", "jump", 1.4]]
		var h1 := sk.find_bone("hat1"); var h2 := sk.find_bone("hat2"); var h3 := sk.find_bone("hat3")
		var c0: Vector3 = sk.get_bone_global_rest(h3).origin - sk.get_bone_global_rest(h2).origin
		var med := [0.0, 0.0]   # mola da barba, mola do chapéu (lidas depois dos modificadores)
		sk.skeleton_updated.connect(func():
			var r: Vector3 = sk.get_bone_global_pose(b3).origin - sk.get_bone_global_pose(b1).origin
			var bb: Basis = sk.get_bone_global_pose(sk.find_bone("beard")).basis
			med[0] = maxf(med[0], rad_to_deg(r.angle_to(bb * r0)))
			var rc: Vector3 = sk.get_bone_global_pose(h3).origin - sk.get_bone_global_pose(h2).origin
			var hb: Basis = sk.get_bone_global_pose(h1).basis
			med[1] = maxf(med[1], rad_to_deg(rc.angle_to(hb * c0)))
		)
		var log := ""
		var cam := Camera3D.new(); main.add_child(cam); cam.fov = 40
		for f in fases:
			if f[1] == "run": Input.action_press("move_forward"); Input.action_press("run")
			elif f[1] == "move_forward": Input.action_press("move_forward")
			elif f[1] == "jump": main.jump_q = true
			else: Input.action_release("move_forward"); Input.action_release("run")
			var t := 0.0; var mx := 0.0; var mxa := 0.0; var fotos := 0; var anims := {}
			med[0] = 0.0; med[1] = 0.0
			while t < f[2]:
				await process_frame
				var dt := get_root().get_process_delta_time() if false else 1.0 / 60.0
				t += main.get_process_delta_time()
				var ht: Transform3D = main.hero.global_transform
				cam.global_position = ht * Vector3(2.6 if fotos % 2 == 0 else 1.7, 0.75, 0.6 if fotos % 2 == 0 else 2.2)
				cam.look_at(ht * Vector3(0, 0.55, 0.2)); cam.current = true
				var r: Vector3 = sk.get_bone_global_pose(b3).origin - sk.get_bone_global_pose(b1).origin
				var bb: Basis = sk.get_bone_global_pose(sk.find_bone("beard")).basis
				var bo: Basis = sk.get_bone_global_pose(sk.find_bone("body")).basis
				anims[main.cur_anim] = true
				mxa = maxf(mxa, rad_to_deg((bo * r0).angle_to(bb * r0)))
				if t > f[2] * 0.3 * (fotos + 1) and fotos < 3:
					fotos += 1
					root.get_viewport().get_texture().get_image().save_png("/tmp/shots/barba_%s_%d.png" % [f[0], fotos])
			log += "%s: mola barba %.1f°, ponta do chapéu %.1f°, animação do osso da barba %.1f°, animações %s\n" % [f[0], med[0], med[1], mxa, anims.keys()]
		print(log)
		Input.action_release("move_forward"); Input.action_release("run")
		for i in 60: await process_frame
		var bm: Node3D = main.hero.find_child("Barba", true, false)
		var ht: Transform3D = main.hero.global_transform
		for k in 2:
			bm.visible = k == 1
			for v in [[0.0, 2.4], [2.0, 1.4], [-1.6, 0.9], [1.6, -0.2]]:
				cam.global_position = ht * Vector3(v[0], 0.6, v[1]); cam.look_at(ht * Vector3(0, 0.45, 0.2))
				for i in 3: await process_frame
				root.get_viewport().get_texture().get_image().save_png("/tmp/shots/peito_%d_%d.png" % [k, int(v[0])])
	elif sc == "peito":
		# o gnomo sem barba e sem grama, de vários lados, para conferir o peito
		for m in main.find_children("*", "MultiMeshInstance3D", true, false): m.visible = false
		var cam := Camera3D.new(); main.add_child(cam); cam.fov = 40
		DirAccess.make_dir_recursive_absolute("/tmp/shots")
		var bm: Node3D = main.hero.find_child("Barba", true, false)
		var ht: Transform3D = main.hero.global_transform
		for k in 2:
			bm.visible = k == 1
			for v in [[0.0, 2.4, 0.5], [2.0, 1.4, 0.5], [-1.6, 0.9, 0.3], [1.2, 1.6, 0.05], [0.0, 1.8, -0.2], [0.0, 1.0, 0.8], [0.6, 0.9, 0.8]]:
				cam.global_position = ht * Vector3(v[0], v[2], v[1]); cam.look_at(ht * (Vector3(0, 0.78, 0.25) if v[2] > 0.7 else Vector3(0, 0.4, 0.2))); cam.current = true
				for i in 3: await process_frame
				root.get_viewport().get_texture().get_image().save_png("/tmp/shots/peito_%d_%.1f_%.1f.png" % [k, v[0], v[2]])
	elif sc == "chapeu":
		# o chapéu visto de lado: anda, para, vira, pula
		DirAccess.make_dir_recursive_absolute("/tmp/shots")
		var cam := Camera3D.new(); main.add_child(cam); cam.fov = 45
		var sk: Skeleton3D = main.hero.find_child("Skeleton3D", true, false)
		var h3 := sk.find_bone("hat3")
		if OS.get_cmdline_user_args().size() > 1:
			# pulo correndo visto de lado
			for m in main.find_children("*", "MultiMeshInstance3D", true, false): m.visible = false
			Input.action_press("move_forward"); Input.action_press("move_right")
			for k in 40: await process_frame
			main.jump_q = true
			for j in 6:
				for k in 2: await process_frame
				print("salto ", j, " no chão ", main.P.ground, " peso ", main.pose_salto.peso)
				var ht2: Transform3D = main.hero.global_transform
				cam.global_position = ht2.origin + ht2.basis * Vector3(-2.4, 0.5, -1.2); cam.look_at(ht2.origin + Vector3(0, 0.8, 0)); cam.current = true
				await process_frame
				root.get_viewport().get_texture().get_image().save_png("/tmp/shots/salto_%d.png" % j)
			Input.action_release("move_forward"); Input.action_release("move_right")
			quit(); return
		var seq := [["move_forward", 0.6], ["move_forward", 0.6], ["", 0.25], ["", 0.25], ["", 0.6], ["move_left", 0.3], ["move_left", 0.3], ["", 0.4]]
		var i := 0
		for e in seq:
			Input.action_release("move_forward"); Input.action_release("move_left")
			if e[0] != "": Input.action_press(e[0])
			var t := 0.0
			while t < e[1]:
				await process_frame
				t += main.get_process_delta_time()
				var ht: Transform3D = main.hero.global_transform
				cam.global_position = ht.origin + Vector3(3.2, 1.2, 0.0); cam.look_at(ht.origin + Vector3(0, 0.9, 0)); cam.current = true
			var tip: Vector3 = main.hero.global_transform.affine_inverse() * (sk.global_transform * sk.get_bone_global_pose(h3).origin)
			print("chapéu ", i, " ", e[0], " ponta(local) ", tip)
			root.get_viewport().get_texture().get_image().save_png("/tmp/shots/chapeu_%d.png" % i)
			i += 1
	elif sc == "pes":
		# andando para o lado, visto de lado na altura dos pés, sem grama; depois um pulo
		for m in main.find_children("*", "MultiMeshInstance3D", true, false): m.visible = false
		DirAccess.make_dir_recursive_absolute("/tmp/shots")
		var cam := Camera3D.new(); main.add_child(cam); cam.fov = 40
		Input.action_press("move_right")
		for j in 10:
			if j == 6: main.jump_q = true
			for k in 4: await process_frame
			var ht: Transform3D = main.hero.global_transform
			cam.global_position = ht.origin + ht.basis * Vector3(2.2, 0.25, 0.3); cam.look_at(ht.origin + Vector3(0, 0.3, 0)); cam.current = true
			await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/shots/pes_%d.png" % j)
	elif sc == "tecla_s":
		# segurando S: a câmera não pode girar sozinha
		var y0: float = main.out_yaw
		Input.action_press("move_back")
		for j in 10:
			for k in 15: main.step(1.0 / 30.0); main.view()
			print("S %.1fs câmera %.1f° gnomo %.1f°" % [j * 0.5, rad_to_deg(main.out_yaw - y0), rad_to_deg(main.P.face)])
		Input.action_release("move_back")
	elif sc == "folhas":
		# perto de uma árvore, olhando a copa, sem grama: folhas caindo
		for m in main.find_children("*", "MultiMeshInstance3D", true, false): m.visible = false
		DirAccess.make_dir_recursive_absolute("/tmp/shots")
		var c: Array = main.copas[0]
		main.P.x = c[0].x + 4.0; main.P.z = c[0].z + 4.0
		for k in 30: await process_frame
		main.atualizar_folhas(true)
		for k in 60: await process_frame
		var cam := Camera3D.new(); main.add_child(cam); cam.fov = 55; cam.current = true
		cam.global_position = Vector3(c[0].x + 7.0, c[2] + 1.6, c[0].z + 7.0); cam.look_at(Vector3(c[0].x, c[2] + 2.5, c[0].z))
		var e := 0
		for gp in main.folhas_caindo:
			if gp.emitting: e += 1
		print("emissores ligados ", e, " primeiro em ", main.folhas_caindo[0].global_position, " copa ", c)
		for j in 2:
			for k in (150 if j == 0 else 20): await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/shots/folhas_%d.png" % j)
	elif sc == "mole":
		# números do corpo molinho: pulo parado, arrancada, pulo correndo, freada
		var log := []
		var reg := func(nm: String, n: int):
			var mx_e := 0.0; var mn_e := 0.0; var mx_i := 0.0
			for k in n:
				main.step(1.0 / 60.0)
				mx_e = maxf(mx_e, main.mole_e); mn_e = minf(mn_e, main.mole_e); mx_i = maxf(mx_i, rad_to_deg(main.mole_i.length()))
			log.append("%s: estica até %+.2f, achata até %+.2f, inclina até %.1f°" % [nm, mx_e, mn_e, mx_i])
		main.jump_q = true; reg.call("pulo parado", 120)
		Input.action_press("move_forward"); Input.action_press("run"); reg.call("arrancada", 60)
		main.jump_q = true; reg.call("pulo correndo", 90)
		Input.action_release("move_forward"); Input.action_release("run"); reg.call("freada", 60)
		for l in log: print(l)
	elif sc == "maos":
		for m in main.find_children("*", "MultiMeshInstance3D", true, false): m.visible = false
		DirAccess.make_dir_recursive_absolute("/tmp/shots")
		var cam := Camera3D.new(); main.add_child(cam); cam.fov = 40; cam.current = true
		var ht: Transform3D = main.hero.global_transform
		var j := 0
		for v in [Vector3(0, 0.7, 2.6), Vector3(2.4, 0.7, 1.0), Vector3(-1.5, 0.9, -2.0)]:
			cam.global_position = ht * v; cam.look_at(ht * Vector3(0, 0.6, 0))
			for k in 4: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/shots/maos_%d.png" % j); j += 1
		Input.action_press("move_forward")
		for k in 12: await process_frame
		ht = main.hero.global_transform
		cam.global_position = ht * Vector3(2.4, 0.7, 1.0); cam.look_at(ht * Vector3(0, 0.6, 0))
		for k in 2: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/shots/maos_%d.png" % j)
	elif sc == "qualidade":
		main.P.x = -20.0; main.P.z = 15.0; main.P.y = main.chao(-20, 15); main.shown = main.P.y
		main.out_yaw = 2.2; main.out_pitch = 0.3; main.out_dist = 6.0; main.cam_ds = 6.0
		main.mostra_info = true
		for q in [2, 1, 0]:
			main.aplicar_qualidade(q)
			sim(0.3)
			main.info_t = 0.0; main.info_atualiza(0.01)
			await shot("qual_%d" % q)
	elif sc == "grama_vista":
		main.P.x = -20.0; main.P.z = 15.0; main.P.y = main.chao(-20, 15); main.shown = main.P.y
		var j := 0
		for v in [[0.05, 3.5], [0.3, 6.0], [0.75, 9.0]]:
			main.out_yaw = 2.2; main.out_pitch = v[0]; main.out_dist = v[1]; main.cam_ds = v[1]
			sim(0.3)
			await shot("grama_%d" % j); j += 1
	elif sc == "perf":
		# triângulos e chamadas de desenho por lugar (tela + sombras), e quanto cada sistema pesa
		var vp := root.get_viewport()
		var info := func() -> String:
			for k in (30 if OS.has_environment("RAPIDO") else 3): await process_frame
			var tv := vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
			var ts := vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
			var dv := vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			var ds := vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			return "tela %5.2fM tri %4d chamadas | sombra %5.2fM tri %4d chamadas" % [tv / 1e6, dv, ts / 1e6, ds]
		var ct: Transform3D = main.casa.global_transform
		var lugares := [["inicio", Vector3(0, 0, 0), 0.6], ["casa_fora", ct * Vector3(-0.5, 0, 7.0), PI], ["floresta", Vector3(-60, 0, 40), 1.0],
			["paredao", Vector3(cos(0.4) * 240, 0, sin(0.4) * 240), 0.4 + PI], ["dentro_casa", ct * Vector3(0.2, 0, 0.3), 0.0]]
		var grupos := {
			"grama": main.grama.map(func(g): return g.mi),
			"arvores": [main.find_child("Floresta", true, false)],
			"cogumelos": [main.find_child("Cogumelos", true, false)],
			"paredao": [main.find_child("Paredao", true, false)],
			"casa": [main.casa],
			"chao": [main.find_child("Chao", true, false)],
			"gnomo": [main.hero],
		}
		for lg in lugares:
			var p: Vector3 = lg[1]
			main.P.x = p.x; main.P.z = p.z; main.P.y = main.chao(p.x, p.z); main.shown = main.P.y
			main.out_yaw = lg[2]; main.out_pitch = 0.3; main.out_dist = 6.0; main.cam_ds = 6.0
			main.casa_corte = 1.0 if lg[0] == "dentro_casa" else 0.0; main.casa_entrando = true
			sim(0.3)
			for k in 5: main.view()
			print("== ", lg[0], ": ", await info.call())
			if OS.has_environment("RAPIDO"):
				await shot("perf_" + lg[0]); continue
			for g in grupos:
				var nos: Array = grupos[g]
				for n in nos: if n: n.visible = false
				print("   sem ", g, ": ", await info.call())
				for n in nos: if n: n.visible = true
			main.sun.shadow_enabled = false
			print("   sem sombra do sol: ", await info.call())
			main.sun.shadow_enabled = true
	elif sc == "perf_casa":
		var vp := root.get_viewport()
		var info := func() -> String:
			for k in 8: await process_frame
			var tv := vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
			var ts := vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
			var dv := vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			var ds := vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			return "tela %5.2fM tri %4d chamadas | sombra %5.2fM tri %4d chamadas" % [tv / 1e6, dv, ts / 1e6, ds]
		var ct: Transform3D = main.casa.global_transform
		main.hora = 11.0; main.ciclo()
		main.casa_porta_aberta = true
		for k in 80: main.casa_atualiza(0.03)
		var p: Vector3 = ct * Vector3(0.2, 0, 0.3)
		main.P.x = p.x; main.P.z = p.z; main.P.y = main.chao(p.x, p.z); main.shown = main.P.y
		main.hero.global_transform = Transform3D(Basis(Vector3.UP, 0.0), Vector3(main.P.x, main.shown, main.P.z))
		for k in 200: main.casa_atualiza(0.03); main.view()
		for k in 30: await process_frame
		print("== dentro: ", await info.call(), " oc=", vp.use_occlusion_culling, " cam=", main.cam.global_position, " casa=", main.casa.global_position)
		await shot("perf_casa")
		if OS.has_environment("DBG"):
			vp.debug_draw = Viewport.DEBUG_DRAW_OCCLUDERS
			for k in 10: await process_frame
			await shot("perf_casa_occ")
			vp.debug_draw = Viewport.DEBUG_DRAW_WIREFRAME
			for k in 10: await process_frame
			await shot("perf_casa_wire")
			quit(); return
		var grupos := {}
		for gi in main.grama.size(): grupos["grama_%d" % gi] = [main.grama[gi].mi]
		for nn in ["Floresta", "Cogumelos"]: grupos[nn] = [main.find_child(nn, true, false)]
		grupos["gnomo"] = [main.hero]; grupos["casa"] = [main.casa]
		for g in grupos:
			for nn in grupos[g]: nn.visible = false
			print("   sem ", g, ": ", await info.call())
			for nn in grupos[g]: nn.visible = true
	elif sc == "tempo_casa":
		var vp := root.get_viewport()
		var rid := vp.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(rid, true)
		var mede := func() -> String:
			for k in 3: await process_frame
			var g := 0.0; var c := 0.0
			for k in 6:
				await process_frame
				g += RenderingServer.viewport_get_measured_render_time_gpu(rid); c += RenderingServer.viewport_get_measured_render_time_cpu(rid)
			return "gpu %6.1f ms  cpu %5.1f ms" % [g / 6.0, c / 6.0]
		var ct: Transform3D = main.casa.global_transform
		main.hora = float(OS.get_environment("HORA")) if OS.has_environment("HORA") else 11.0; main.ciclo()
		main.casa_porta_aberta = true
		for k in 80: main.casa_atualiza(0.03)
		var fora := OS.has_environment("FORA")
		var p: Vector3 = ct * (Vector3(0.0, 0, 6.0) if fora else Vector3(0.2, 0, 0.3))
		main.P.x = p.x; main.P.z = p.z; main.P.y = main.chao(p.x, p.z); main.shown = main.P.y
		main.hero.global_transform = Transform3D(Basis(Vector3.UP, 0.0), Vector3(main.P.x, main.shown, main.P.z))
		for k in 200: main.casa_atualiza(0.03); main.view()
		for k in 30: await process_frame
		print("base: ", await mede.call())
		var luzes: Array = main.casa.find_children("*", "Light3D", true, false)
		var testes := {
			"sem grama": func(on): for g in main.grama: g.mi.visible = on,
			"sem ssao": func(on): main.env.ssao_enabled = on,
			"sem glow": func(on): main.env.glow_enabled = on,
			"sem pos": func(on): main.cam.get_child(0).visible = on,
			"sem msaa": func(on): vp.msaa_3d = Viewport.MSAA_2X if on else Viewport.MSAA_DISABLED,
			"sem sombra luzes casa": func(on): for l in luzes: l.shadow_enabled = on and l.name != "Luz_Vela" and String(l.get_parent().name) != "Luz_Vela",
			"sem luzes casa": func(on): for l in luzes: l.visible = on,
			"sem sombra sol": func(on): main.sun.shadow_enabled = on,
			"sem casa": func(on): main.casa.visible = on,
			"sem nevoa": func(on): main.env.fog_enabled = on,
			"sem arvores": func(on): main.find_child("Floresta", true, false).visible = on,
		}
		var sombra_luz := {}
		for l in luzes: sombra_luz[l] = l.shadow_enabled
		for t in testes:
			testes[t].call(false)
			print(t, ": ", await mede.call())
			testes[t].call(true)
			for l in luzes: l.shadow_enabled = sombra_luz[l]
	elif sc == "occ_teste":
		var vp := root.get_viewport()
		var tri := func() -> float:
			for k in 40: await process_frame
			return vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME) / 1e6
		main.P.x = 0.0; main.P.z = 0.0; main.P.y = main.chao(0, 0); main.shown = main.P.y
		main.out_yaw = 0.6; main.out_pitch = 0.3; main.out_dist = 6.0; main.cam_ds = 6.0
		sim(0.3); for k in 5: main.view()
		print("sem caixa: ", await tri.call())
		var oi := OccluderInstance3D.new(); var bo := BoxOccluder3D.new(); bo.size = Vector3(20, 20, 0.5); oi.occluder = bo
		main.add_child(oi)
		oi.global_transform = main.cam.global_transform.translated_local(Vector3(0, 0, -1.0))
		print("com caixa na frente: ", await tri.call())
		await shot("occ")
	elif sc == "casa4":
		# entrada e saída filmadas: anda com passos de jogo (0,02 s), câmera do jogo
		var ct: Transform3D = main.casa.global_transform
		main.pronto = false
		main.hora = 11.0; main.ciclo()
		main.casa_porta_aberta = true
		for k in 80: main.casa_atualiza(0.03)
		var pt := ct * Vector3(-0.55, 0, 5.5)
		main.P.x = pt.x; main.P.z = pt.z; main.P.y = main.chao(pt.x, pt.z); main.shown = main.P.y
		main.out_yaw = atan2(ct.basis.z.x, ct.basis.z.z); main.out_pitch = 0.3; main.out_dist = 6.0; main.cam_ds = 6.0
		main.controle_yaw = main.out_yaw
		var rota := [ct * Vector3(-0.55, 0, 3.0), ct * Vector3(-0.55, 0, 1.45), ct * Vector3(0.4, 0, 0.9), ct * Vector3(0.5, 0, -0.35), ct * Vector3(-0.2, 0, -0.7), ct * Vector3(0.4, 0, 0.9), ct * Vector3(-0.55, 0, 1.5), ct * Vector3(-0.55, 0, 3.0), ct * Vector3(-0.55, 0, 6.0)]
		var n := 0; var it := 0
		for alvo in rota:
			for k in 400:
				var d := Vector2(alvo.x - main.P.x, alvo.z - main.P.z)
				if d.length() < 0.06: break
				var np: Vector2 = main.caixa_empurra(Vector2(main.P.x, main.P.z) + d.normalized() * 0.045, 0.35)
				main.P.x = np.x; main.P.z = np.y; main.P.face = atan2(d.x, d.y)
				main.P.y = main.chao(main.P.x, main.P.z); main.shown = main.P.y
				main.hero.global_transform = Transform3D(Basis(Vector3.UP, main.P.face), Vector3(main.P.x, main.shown, main.P.z))
				main.casa_atualiza(0.02)
				main.view()
				it += 1
				if it % 9 == 0:
					await process_frame
					root.get_viewport().get_texture().get_image().save_png("/tmp/shots/c4_%03d.png" % n); n += 1
		print("quadros ", n)
	elif sc == "casa3":
		var ct: Transform3D = main.casa.global_transform
		main.pronto = false
		main.hora = 11.0; main.ciclo()
		var pt := ct * Vector3(-0.55, 0, 4.0)
		main.P.x = pt.x; main.P.z = pt.z; main.P.y = main.chao(pt.x, pt.z); main.shown = main.P.y
		main.casa_porta_aberta = true
		for k in 80: main.casa_atualiza(0.03)
		# porta aberta: anda reto contra a folha (por dentro, perto da dobradiça) e vê se passa
		var folha_a: Vector3 = main.casa_porta.global_position
		var folha_dir: Vector3 = main.casa_porta.global_basis.x
		var meio := folha_a + folha_dir * 0.6
		var normal := Vector3(-folha_dir.z, 0, folha_dir.x)
		for lado in [1.0, -1.0]:
			var ini: Vector3 = meio + normal * 1.0 * lado
			var fim: Vector3 = meio - normal * 1.0 * lado
			main.P.x = ini.x; main.P.z = ini.z
			for k in 60:
				var d := Vector2(fim.x - main.P.x, fim.z - main.P.z)
				if d.length() < 0.05: break
				var np: Vector2 = main.caixa_empurra(Vector2(main.P.x, main.P.z) + d.normalized() * 0.05, 0.35)
				main.P.x = np.x; main.P.z = np.y
			var lado_final := signf((Vector3(main.P.x, 0, main.P.z) - meio).dot(normal))
			print("porta aberta, andando do lado ", lado, ": ", "ATRAVESSOU" if lado_final != lado else "bloqueado (ok)")
		# entra na casa
		main.P.x = pt.x; main.P.z = pt.z
		var alvo := ct * Vector3(0.2, 0, 0.3)
		for k in 200:
			var d := Vector2(alvo.x - main.P.x, alvo.z - main.P.z)
			if d.length() < 0.15: break
			var np: Vector2 = main.caixa_empurra(Vector2(main.P.x, main.P.z) + d.normalized() * 0.05, 0.35)
			main.P.x = np.x; main.P.z = np.y; main.P.face = atan2(d.x, d.y)
			main.P.y = main.chao(main.P.x, main.P.z); main.shown = main.P.y
		print("gnomo em ", main.casa_inv * Vector3(main.P.x, 0, main.P.z))
		for k in 60: main.casa_atualiza(0.03)
		print("corte ", main.casa_corte)
		for mi in main.casa.find_children("*", "MeshInstance3D", true, false):
			var tipos := []
			for i in mi.mesh.get_surface_count():
				var m = mi.get_surface_override_material(i)
				tipos.append(m.get_shader_parameter("cortavel") if m is ShaderMaterial else "-")
			print("  ", mi.name, " sombra=", mi.cast_shadow, " cortavel=", tipos)
		sim(0.2)
		var j := 0
		for yaw in [0.3, 1.9, 3.5, 5.0]:
			main.out_yaw = atan2(ct.basis.z.x, ct.basis.z.z) + yaw; main.out_pitch = 0.3; main.out_dist = 6.0; main.cam_ds = 6.0
			for k in 40: main.view()
			for k in 3: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/shots/c3_%d.png" % j); j += 1
		main.hora = 22.5; main.ciclo(); main.view()
		for k in 3: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/shots/c3_noite.png")
	elif sc == "casa2":
		var ct: Transform3D = main.casa.global_transform
		var cam := Camera3D.new(); main.add_child(cam); cam.fov = 55; cam.current = true
		main.pronto = false
		var gn := ct * Vector3(0.5, 0, 7.5)
		main.P.x = gn.x; main.P.z = gn.z; main.P.y = main.chao(gn.x, gn.z); main.shown = main.P.y
		main.hora = 11.0; main.ciclo(); sim(0.1)
		var vistas := [["calha", Vector3(-5.2, 2.4, -5.4), Vector3(-2.2, 1.6, -2.4)], ["pedras", Vector3(-3.6, 1.0, 3.2), Vector3(-1.8, 0.3, 2.3)],
			["lenheiro", Vector3(5.2, 1.4, 1.8), Vector3(2.9, 0.4, -0.8)], ["beiral", Vector3(-3.2, 1.6, 4.4), Vector3(-2.3, 3.0, 2.6)],
			["fundo", Vector3(-1.5, 2.2, -7.0), Vector3(-0.5, 1.6, -2.0)]]
		for v in vistas:
			cam.global_position = ct * v[1]; cam.look_at(ct * v[2])
			for k in 4: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/shots/c2_%s.png" % v[0])
		# gnomo na porta, abre com E e entra (câmera do jogo)
		main.cam.current = true
		var pt := ct * Vector3(-0.55, 0, 4.0)
		main.P.x = pt.x; main.P.z = pt.z; main.P.y = main.chao(pt.x, pt.z); main.shown = main.P.y
		main.out_yaw = atan2(-(ct.basis.z.x), -(ct.basis.z.z)) + PI; main.out_pitch = 0.25; main.out_dist = 5.0; main.cam_ds = 5.0
		main.casa_porta_aberta = true
		for k in 70: main.casa_atualiza(0.03)
		main.view(); for k in 3: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/shots/c2_porta.png")
		# anda até dentro pelo caminho de verdade (degraus, soleira) usando o passo do jogo
		var alvo := ct * Vector3(0.0, 0, 0.2)
		for k in 120:
			var d := Vector2(alvo.x - main.P.x, alvo.z - main.P.z)
			if d.length() < 0.2: break
			var np: Vector2 = main.caixa_empurra(Vector2(main.P.x, main.P.z) + d.normalized() * 0.05, 0.35)
			main.P.x = np.x; main.P.z = np.y; main.P.face = atan2(d.x, d.y)
			main.P.y = main.chao(main.P.x, main.P.z); main.shown = main.P.y
		print("gnomo dentro? ", (main.casa_inv * Vector3(main.P.x, 0, main.P.z)), " altura ", main.P.y - ct.origin.y)
		sim(0.2)
		for yaw in [0.0, 1.6, 3.2]:
			main.out_yaw = atan2(-(ct.basis.z.x), -(ct.basis.z.z)) + PI + yaw; main.cam_ds = 6.0
			for k in 30: main.view()
			for k in 3: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/shots/c2_dentro_%d.png" % int(yaw * 10))
		cam.current = true
		cam.global_position = ct * Vector3(-0.2, 1.8, 0.9); cam.look_at(ct * Vector3(1.6, 1.0, -1.1))
		for k in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/shots/c2_lareira.png")
		cam.global_position = ct * Vector3(0.9, 1.9, 1.3); cam.look_at(ct * Vector3(-1.1, 0.6, -0.6))
		for k in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/shots/c2_cama.png")
		main.hora = 22.5; main.ciclo()
		for k in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/shots/c2_cama_noite.png")
		cam.global_position = ct * Vector3(2.0, 3.0, 9.0); cam.look_at(ct * Vector3(0, 1.6, 0))
		for k in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/shots/c2_noite_fora.png")
	elif sc == "troncos":
		# troncos de perto (metade com cada madeira) e a lenha ao lado da casa
		var cam := Camera3D.new(); main.add_child(cam); cam.fov = 55; cam.current = true
		main.pronto = false
		main.P.x = 0; main.P.z = 0
		var j := 0
		for k in [2, 5, 9, 14, 20, 27]:
			var tr: Array = main.troncos[k]
			var c: Vector2 = tr[0]
			var y := Terreno.h(c.x, c.y)
			var d := (Vector2(0, 0) - c).normalized()
			cam.global_position = Vector3(c.x + d.x * 3.2 + d.y * 1.0, y + 1.6, c.y + d.y * 3.2 - d.x * 1.0)
			cam.look_at(Vector3(c.x, y + 2.2, c.y))
			for q in 4: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/shots/tronco_%d.png" % j); j += 1
		var ct: Transform3D = main.casa.global_transform
		cam.global_position = ct * Vector3(5.2, 1.6, 0.8); cam.look_at(ct * Vector3(2.6, 0.6, -1.15))
		for q in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/shots/lenha.png")
	elif sc == "casa":
		# a casa de vários lados (de dia), à noite, e o gnomo chegando na porta (ela abre)
		var ct: Transform3D = main.casa.global_transform
		var cam := Camera3D.new(); main.add_child(cam); cam.fov = 50; cam.current = true
		main.pronto = false
		var fotos := [["frente", Vector3(2.5, 2.8, 12.5)], ["lado", Vector3(11.0, 3.5, 6.5)], ["fundo", Vector3(-6.0, 3.0, -11.0)], ["esquerda", Vector3(-11.0, 2.5, 3.0)]]
		var gn := ct * Vector3(-0.3, 0, 7.0)
		main.P.x = gn.x; main.P.z = gn.z; main.P.y = Terreno.h(gn.x, gn.z); main.shown = main.P.y
		main.P.face = atan2(ct.origin.x - gn.x, ct.origin.z - gn.z)
		sim(0.2)
		for hora in [10.0, 22.5]:
			main.hora = hora; main.ciclo()
			for f in fotos:
				cam.global_position = ct * f[1]; cam.look_at(ct * Vector3(0, 3.0, 0))
				for k in 4: await process_frame
				root.get_viewport().get_texture().get_image().save_png("/tmp/shots/casa_%s_%d.png" % [f[0], int(hora)])
				print("foto casa ", f[0], hora)
		# o gnomo na porta: ela abre
		main.hora = 16.0; main.ciclo()
		var pt := ct * Vector3(-0.55, 0, 4.4)
		main.P.x = pt.x; main.P.z = pt.z; main.P.y = Terreno.h(pt.x, pt.z); main.shown = main.P.y
		main.P.face = atan2(ct.origin.x - pt.x, ct.origin.z - pt.z)
		for k in 80: main.casa_atualiza(0.03)
		sim(0.1)
		cam.global_position = ct * Vector3(1.6, 2.2, 7.5); cam.look_at(ct * Vector3(-0.5, 1.6, 2.0))
		for k in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/shots/casa_porta.png")
		# perto da janela, de dia: dá para ver dentro?
		cam.global_position = ct * Vector3(1.5, 2.0, 3.6); cam.look_at(ct * Vector3(1.2, 1.6, 0.0))
		for k in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/shots/casa_janela.png")
	elif sc == "camera_arvore":
		# gnomo encostado num tronco, câmera querendo ficar atrás do tronco
		var tr: Array = main.troncos[3]
		var c: Vector2 = tr[0]
		var j := 0
		for ang in [0.0, 1.6]:
			var lado := Vector2(cos(ang), sin(ang))
			var g := c + lado * (float(tr[1]) + 0.5)
			main.P.x = g.x; main.P.z = g.y; main.P.y = Terreno.h(g.x, g.y); main.shown = main.P.y
			# câmera do lado oposto: o tronco fica entre ela e o gnomo
			main.out_yaw = atan2(-lado.x, -lado.y); main.out_pitch = 0.2; main.out_dist = 6.0; main.cam_ds = 6.0
			main.cam_gira = 0.0; main.cam_sobe = 0.0
			for k in 90: main.view()   # ~1,5 s de jogo para o desvio assentar (sem desenhar)
			await shot("cam_arv_%d" % j); j += 1
			print("dist câmera %.2f  gira %.2f sobe %.2f" % [main.cam.global_position.distance_to(main.hero.global_position + Vector3(0, 1.25, 0)), main.cam_gira, main.cam_sobe])
	elif sc == "cog_jogo":
		# o gnomo perto de alguns grupos de cogumelos espalhados pelo mundo
		var achados: Array = []
		for mmi in main.find_child("Cogumelos", true, false).get_children():
			var mm: MultiMesh = mmi.multimesh
			for i in mm.instance_count:
				var t: Transform3D = mm.get_instance_transform(i)
				if t.basis.get_scale().x > 1.4: achados.append(t.origin)
		print("cogumelos grandes: ", achados.size())
		for i in 4:
			var o: Vector3 = achados[(i * 7) % achados.size()]
			var dirc := Vector2(o.x, o.z).normalized()
			main.P.x = o.x - dirc.x * 4.5; main.P.z = o.z - dirc.y * 4.5
			main.P.y = Terreno.h(main.P.x, main.P.z); main.shown = main.P.y
			main.out_yaw = atan2(-dirc.x, -dirc.y) + 0.5; main.out_pitch = 0.12; main.out_dist = 6.5; main.cam_ds = 6.5
			main.P.face = atan2(dirc.x, dirc.y)
			sim(0.3); await shot("cogj_%d" % i)
	elif sc == "cogumelos":
		# os três formatos como na referência (roxo, laranja, verde-água), fundo liso, câmera girando
		for m in main.find_children("*", "MultiMeshInstance3D", true, false): m.visible = false
		for nm in ["Floresta", "FolhasCaindo", "Paredao"]:
			var no = main.find_child(nm, true, false)
			if no: no.visible = false
		main.hero.visible = false
		main.pos_mat.set_shader_parameter("desfoque_max", 0.0)
		main.env.background_mode = Environment.BG_COLOR; main.env.background_color = Color(0.2, 0.2, 0.24)
		main.find_child("Chao", true, false).visible = false
		DirAccess.make_dir_recursive_absolute("/tmp/shots")
		main.pronto = false
		var base := Vector3(0, 50, 0)
		var itens := [[0, Vector3(0, 0, 0), 1.0, Color(0.44, 0.3, 0.86), 0.3], [1, Vector3(0.75, 0, 0.55), 0.85, Color(1.0, 0.36, 0.2), 2.0], [2, Vector3(1.05, 0, -0.4), 0.75, Color(0.08, 0.52, 0.46), 4.0]]
		for it in itens:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
			mm.mesh = main.cogumelo_malhas[it[0]]; mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, it[4]).scaled(Vector3.ONE * it[2]), base + it[1]))
			mm.set_instance_custom_data(0, Color(it[3].r, it[3].g, it[3].b, 0.5))
			var no := MultiMeshInstance3D.new(); no.multimesh = mm; main.add_child(no)
		var piso := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); piso.mesh = pm
		var mp := StandardMaterial3D.new(); mp.albedo_color = Color(0.22, 0.22, 0.26); piso.material_override = mp
		piso.position = base; main.add_child(piso)
		main.hora = 10.5; main.ciclo()
		var cam := Camera3D.new(); main.add_child(cam); cam.fov = 30; cam.current = true
		var alvo := base + Vector3(0.45, 0.55, 0.05)
		var j := 0
		for a in [20, 70, 130, 200, 260, 320]:
			for alt in [0.6, 2.2]:
				var r := deg_to_rad(float(a))
				cam.global_position = alvo + Vector3(sin(r) * 4.2, alt, cos(r) * 4.2)
				cam.look_at(alvo)
				for k in 3: await process_frame
				root.get_viewport().get_texture().get_image().save_png("/tmp/shots/cog_%02d.png" % j); j += 1
		main.hora = 23.0; main.ciclo()
		cam.global_position = alvo + Vector3(sin(0.35) * 4.2, 1.0, cos(0.35) * 4.2); cam.look_at(alvo)
		for k in 3: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/shots/cog_noite.png")
	elif sc == "boneco":
		# o gnomo sozinho (sem grama), girando a câmera em volta, em várias poses paradas
		for m in main.find_children("*", "MultiMeshInstance3D", true, false): m.visible = false
		var arv = main.find_child("Floresta", true, false)
		if arv: arv.visible = false
		var fol = main.find_child("FolhasCaindo", true, false)
		if fol: fol.visible = false
		main.pos_mat.set_shader_parameter("desfoque_max", 0.0)
		main.env.background_mode = Environment.BG_COLOR; main.env.background_color = Color(0.62, 0.72, 0.8)   # céu simples: bem mais rápido
		DirAccess.make_dir_recursive_absolute("/tmp/shots")
		main.pronto = false   # para o jogo: a pose é controlada aqui
		var cam := Camera3D.new(); main.add_child(cam); cam.fov = 32; cam.current = true
		var ap: AnimationPlayer = main.ap
		var poses := OS.get_cmdline_user_args().slice(1)
		if poses.is_empty(): poses = ["Idle:0.0", "Walk:0.0", "Walk:0.18", "Walk:0.37", "NoAr:0.18", "Jump:0.5"]
		var ht: Transform3D = main.hero.global_transform
		for ps in poses:
			var nm: String = ps.get_slice(":", 0); var t := float(ps.get_slice(":", 1))
			ap.play(nm, 0.0); ap.seek(t, true); ap.pause()
			if nm == "NoAr": main.pose_salto.peso = 1.0
			else: main.pose_salto.peso = 0.0
			var j := 0
			var perto := OS.has_environment("PERTO")
			for a in [0, 45, 90, 135, 180, 225, 270, 315]:
				for alt in ([0.08, 0.5] if perto else [0.35, 1.4]):
					var r := deg_to_rad(float(a))
					var dd := 1.7 if perto else 3.0
					cam.global_position = ht * Vector3(sin(r) * dd, alt, cos(r) * dd)
					cam.look_at(ht * Vector3(0, 0.25 if perto else 0.75, 0))
					for k in 3: await process_frame
					root.get_viewport().get_texture().get_image().save_png("/tmp/shots/b_%s_%s_%02d.png" % [nm, ps.get_slice(":", 1), j]); j += 1
	elif sc == "salto":
		# pulo filmado em passos fixos de 1/30 s (parado e depois correndo), visto de lado, sem grama
		for m in main.find_children("*", "MultiMeshInstance3D", true, false): m.visible = false
		DirAccess.make_dir_recursive_absolute("/tmp/shots")
		main.pronto = false
		var ap: AnimationPlayer = main.ap
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var cam := Camera3D.new(); main.add_child(cam); cam.fov = 38; cam.current = true
		var dt := 1.0 / 30.0
		for modo in ["parado", "correndo"]:
			if modo == "correndo":
				Input.action_press("move_forward"); Input.action_press("run")
				for k in 30: main.step(dt); ap.advance(dt)
			main.jump_q = true
			for k in 48:
				main.step(dt); ap.advance(dt)
				if k % 3 == 0:
					var ht: Transform3D = main.hero.global_transform
					cam.global_position = ht.origin + ht.basis * Vector3(3.4, 1.0, 0.6) + Vector3(0, 0, 0)
					cam.global_position.y = main.P.y + 1.0
					cam.look_at(Vector3(ht.origin.x, main.P.y + 0.75, ht.origin.z))
					await process_frame; await process_frame
					root.get_viewport().get_texture().get_image().save_png("/tmp/shots/salto_%s_%02d.png" % [modo, k / 3])
					print("salto %s t=%.2f anim=%s chão=%s y=%.2f" % [modo, k * dt, main.cur_anim, main.P.ground, main.P.y])
			Input.action_release("move_forward"); Input.action_release("run")
			for k in 30: main.step(dt); ap.advance(dt)
	elif sc == "balanco":
		# corre, vira, para e pula, filmado de lado em passos fixos, para ver a barba e a ponta do chapéu
		for m in main.find_children("*", "MultiMeshInstance3D", true, false): m.visible = false
		DirAccess.make_dir_recursive_absolute("/tmp/shots")
		main.pronto = false
		var ap: AnimationPlayer = main.ap
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var cam := Camera3D.new(); main.add_child(cam); cam.fov = 40; cam.current = true
		var dt := 1.0 / 30.0
		var n := 0
		for k in 96:
			Input.action_release("move_forward"); Input.action_release("move_left"); Input.action_release("run")
			if k < 54: Input.action_press("move_forward"); Input.action_press("run")
			if k >= 30 and k < 44: Input.action_press("move_left")
			if k == 66: main.jump_q = true
			main.step(dt); ap.advance(dt)
			var ht: Transform3D = main.hero.global_transform
			cam.global_position = ht.origin + Vector3(3.6, 1.1, 2.0)
			cam.look_at(ht.origin + Vector3(0, 0.85, 0))
			await process_frame
			if k % 4 == 0 and k >= 8:
				await process_frame
				root.get_viewport().get_texture().get_image().save_png("/tmp/shots/bal_%02d.png" % n); n += 1
	elif sc == "topo":
		walk_to(0.0, -5.0, 4.0)
		main.out_yaw = 0.0; main.out_pitch = 1.1; main.out_dist = 6.0; main.cam_ds = 6.0; await shot("topo")
	elif sc == "ciclo":
		for h in [5.7, 6.5, 9.0, 12.0, 15.5, 17.6, 18.3, 21.0, 0.5]:
			main.hora = h; main.step(0.001)
			main.out_yaw = PI if (h > 19.5 or h < 4.0 or absf(h - 12.0) < 1.0) else (4.71 if h < 12.0 else 1.57); main.out_pitch = 0.02; main.out_dist = 5.0; main.cam_ds = 5.0
			main.view()
			for i in 14: await process_frame
			await shot("hora_%04.1f" % h)
	elif sc == "ceu2":
		for v in [[23.5, 0.3, -0.35, 0], [23.5, 0.3, -0.35, 1]]:
			main.hora = v[0]; main.dia = v[3]; main.step(0.001)
			main.out_yaw = v[1]; main.out_pitch = v[2]; main.out_dist = 5.0; main.cam_ds = 5.0
			main.view()
			for i in 14: await process_frame
			await shot("ceu_%d_%04.1f" % [v[3], v[0]])
	quit()
