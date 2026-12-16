# Teste automático: abre a cena principal, coloca o gnomo em vários lugares/horários e salva capturas em /tmp/shots.
# Rodar: godot --path . --script res://tools/shots.gd -- <cenario>
extends SceneTree

var main: Node3D

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func sim(sec: float) -> void:
	var n := int(sec * 60)
	for i in n:
		main.step(1.0 / 60.0)
	main.view()

func shot(name: String) -> void:
	main.view()
	await frames(3)
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("/tmp/shots/%s.png" % name)
	print("shot ", name)

func place(a: float, r: float) -> void:
	var p := Rules.at(a, r, 0)
	main.P.x = p.x; main.P.z = p.z; main.P.y = Rules.ground_y(p.x, p.z) if r > 7 else 0.0

func run() -> void:
	await frames(2)
	main.paused = false
	main.ui.hide_pause()
	var sc: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "basic"
	if sc == "basic":
		sim(1.0); await shot("dentro")
		place(345, 16); sim(4.0)
		main.out_yaw = 345 * Rules.D; main.out_pitch = 0.4; main.out_dist = 9; main.last_look = main.ttime
		sim(2.0); await shot("fora")
		main.hour = 17.6; sim(0.5); await shot("tarde")
		main.hour = 22.0; sim(0.5); await shot("noite")
		print("night ", main.night_k, " sun ", main.sun.light_energy, " amb ", main.env.ambient_light_energy, " dir ", main.LIGHT_DIR)
		main.out_pitch = -0.1; main.out_dist = 4; main.P.y = 12.0; sim(0.2); main.P.y = 12.0; main.view(); await shot("ceu_noite")
		main.hour = 18.2; main.out_yaw = atan2(main.SUN_DIR.x, main.SUN_DIR.z) + PI; main.view(); await shot("ceu_por")
	elif sc == "car":
		main.hour = 10.0
		main.P.x = main.S.x + cos(main.S.yaw) * 2.3; main.P.z = main.S.z - sin(main.S.yaw) * 2.3
		sim(2.0)
		main.out_yaw = main.S.yaw + 140 * Rules.D; main.out_pitch = 0.3; main.out_dist = 6; main.last_look = main.ttime
		sim(0.5); await shot("carro")
		main.car_key(); sim(2.5)
		Input.action_press("move_forward"); Input.action_press("move_left"); sim(1.2)
		main.last_look = main.ttime
		await shot("dirigindo")
		Input.action_release("move_forward"); Input.action_release("move_left")
	elif sc == "door":
		place(334, 4.6); sim(1.5); await shot("porta_dentro")
		main.toggle_door(true); sim(1.0); await shot("porta_aberta")
		var k := 0
		for i in 200:
			var p := Rules.at(334, 13, 0)
			var d := Vector2(p.x - main.P.x, p.z - main.P.z)
			if d.length() < 0.3: break
			d = d.normalized() * 3.2 / 60.0
			main.try_move(main.P.x + d.x, main.P.z + d.y); main.P.face = atan2(d.x, d.y)
			main.step(1.0 / 60.0)
			if i in [40, 70, 110]:
				main.view(); await shot("saindo%d" % k); k += 1
		sim(3.0); await shot("fora_porta")
	elif sc == "porta2":
		main.hour = 10.0
		var walk := func(ang: float, r: float, n: int) -> void:
			var p := Rules.at(ang, r, 0)
			for i in n:
				var d := Vector2(p.x - main.P.x, p.z - main.P.z)
				if d.length() < 0.2: break
				d = d.normalized() * 3.2 / 60.0
				if not main.try_move(main.P.x + d.x, main.P.z + d.y):
					main.try_move(main.P.x + d.x, main.P.z); main.try_move(main.P.x, main.P.z + d.y)
				main.P.face = atan2(d.x, d.y); main.step(1.0 / 60.0)
		var rep := func(tag: String) -> void:
			var pa := Rules.polar(main.P.x, main.P.z)
			print("%s: ang %.1f r %.2f aberta %s alvo %.2f ang_porta %.2f" % [tag, Rules.ang_diff(pa.y, Rules.DA), pa.x, main.door_open, main.door_tgt, main.door_ang])
		# 1) de dentro: abre para fora e sai
		place(Rules.DA, 3.5); sim(0.5); main.toggle_door(true); sim(1.2); rep.call("abriu de dentro")
		main.out_yaw = (Rules.DA + 180.0) * Rules.D + 0.4; main.out_pitch = 0.25; main.out_dist = 6.0; main.last_look = main.ttime; sim(0.2); await shot("porta_fora_aberta")
		walk.call(Rules.DA, 9.0, 300); rep.call("saiu")
		main.out_yaw = Rules.DA * Rules.D + 0.35; main.out_pitch = 0.2; main.out_dist = 6.0; main.last_look = main.ttime; sim(0.3); await shot("porta_fora_vista")
		walk.call(Rules.DA, 7.2, 200); main.out_yaw = Rules.DA * Rules.D - 0.7; main.out_pitch = 0.12; main.out_dist = 4.0; main.last_look = main.ttime; sim(0.3); await shot("porta_fora_perto")
		# 2) fecha lá fora, abre de fora (para dentro) e entra
		main.toggle_door(true); sim(1.2); rep.call("fechou"); main.toggle_door(true); sim(1.2); rep.call("abriu de fora")
		main.out_yaw = (Rules.DA) * Rules.D + 0.3; main.out_pitch = 0.3; main.out_dist = 5.0; main.last_look = main.ttime; sim(0.2); await shot("porta_dentro_aberta")
		walk.call(Rules.DA, 2.5, 300); rep.call("entrou")
		main.out_yaw = (Rules.DA + 180.0) * Rules.D - 0.35; main.out_pitch = 0.25; main.out_dist = 5.0; main.last_look = main.ttime; sim(0.3); await shot("porta_dentro_vista")
		# 3) encostar na parede por dentro e por fora com a porta aberta: não pode ir parar na porta
		walk.call(Rules.DA + 70.0, 5.3, 400); rep.call("parede dentro")
		walk.call(Rules.DA + 110.0, 5.3, 200); rep.call("parede dentro 2")
		# 4) parar no arco e fechar/abrir
		walk.call(Rules.DA, 4.0, 300); walk.call(Rules.DA, 5.6, 200); rep.call("no arco"); main.toggle_door(true); sim(1.0); rep.call("fechou no arco")
		main.toggle_door(true); sim(1.0); rep.call("abriu no arco")
		walk.call(Rules.DA, 9.0, 300); walk.call(Rules.DA + 40.0, 9.0, 300); walk.call(Rules.DA + 40.0, 7.0, 200); rep.call("parede fora")
		main.toggle_door(true)
	elif sc == "stairs":
		place(60, 1.8); sim(1.0)
		for i in 160:
			var pa := Rules.polar(main.P.x, main.P.z)
			var p := Rules.at(pa.y + 2.0, 1.8, 0)
			main.try_move(p.x, p.z); main.P.face = atan2(p.x - main.P.x, p.z - main.P.z) + 0.0
			main.step(1.0 / 60.0)
		main.view(); await shot("escada")
	elif sc == "rays":
		main.hour = 8.0; place(20, 30); sim(2.0)
		main.view()
		main.out_yaw = atan2(main.SUN_DIR.x, main.SUN_DIR.z) + PI; main.out_pitch = 0.05; main.last_look = main.ttime; sim(1.0); await shot("raios")
	elif sc == "tree":
		main.hour = 11.0
		var views := [[350.0, 26.0, 350.0, 0.16, 11.0], [334.0, 11.0, 334.0, 0.25, 9.0], [150.0, 26.0, 150.0, 0.2, 11.0], [60.0, 11.0, 60.0, 0.45, 9.0]]
		var k := 0
		for v in views:
			place(v[0], v[1]); sim(1.5)
			main.out_yaw = v[2] * Rules.D; main.out_pitch = v[3]; main.out_dist = v[4]; main.last_look = main.ttime
			sim(1.5); await shot("arvore%d" % k); k += 1
		main.P.x = 0; main.P.z = 3; main.P.y = 0; sim(4.0); await shot("arvore_dentro")
	elif sc == "subir":
		main.hour = 10.0
		var route := []
		route.append([Rules.DA + 20.0, 3.0]); route.append([Rules.DA + 30.0, 4.6])
		for k in range(0, 21): route.append([Rules.DA + 32.0 + k * 3.0, 4.6])
		route.append([Rules.DA + 92.0, 3.0]); route.append([Rules.DA + 140.0, 2.0]); route.append([Rules.DA + 200.0, 4.5]); route.append([Rules.DA - 40.0, 3.0]); route.append([Rules.DA + 30.0, 3.0])
		place(Rules.DA + 180.0, 1.0); sim(0.5)
		var k := 0
		for w in route:
			var p := Rules.at(w[0], w[1], 0)
			for i in 240:
				var d := Vector2(p.x - main.P.x, p.z - main.P.z)
				if d.length() < 0.25: break
				d = d.normalized() * 3.0 / 60.0
				main.try_move(main.P.x + d.x, main.P.z + d.y); main.P.face = atan2(d.x, d.y)
				main.step(1.0 / 60.0)
			var pa := Rules.polar(main.P.x, main.P.z)
			print("alvo %.0f/%.1f -> ang %.1f r %.2f y %.2f" % [Rules.ang_diff(w[0], Rules.DA), w[1], Rules.ang_diff(pa.y, Rules.DA), pa.x, main.P.y])
			if k in [10, 23, 25, 27]:
				main.view(); await shot("subir%d" % k)
			k += 1
	elif sc == "moldura":
		main.hour = 10.5
		var vs := [[334.0, 10.5, 334.0, 0.18, 5.5], [320.0, 10.0, 318.0, 0.1, 6.0], [334.0, 4.6, 154.0, 0.2, 3.0]]
		var k := 0
		for v in vs:
			place(v[0], v[1]); sim(1.0)
			main.out_yaw = v[2] * Rules.D; main.out_pitch = v[3]; main.out_dist = v[4]; main.last_look = main.ttime
			sim(1.5); await shot("moldura%d" % k); k += 1
	elif sc == "interior":
		main.hour = 10.5
		var vs := [[Rules.DA + 60.0, 1.0, Rules.DA + 240.0, 0.25, 6.0], [Rules.DA + 140.0, 3.0, Rules.DA + 300.0, 0.15, 5.0]]
		var k := 0
		for v in vs:
			place(v[0], v[1]); sim(1.0)
			main.out_yaw = v[2] * Rules.D; main.out_pitch = v[3]; main.out_dist = v[4]; main.last_look = main.ttime
			sim(1.5); await shot("interior%d" % k); k += 1
		# andar por baixo da escada (onde ela já está alta)
		place(Rules.DA + 150.0, 2.0); sim(0.5)
		var p := Rules.at(Rules.DA + 82.0, 4.6, 0)
		for i in 400:
			var d := Vector2(p.x - main.P.x, p.z - main.P.z)
			if d.length() < 0.25: break
			d = d.normalized() * 3.0 / 60.0
			main.try_move(main.P.x + d.x, main.P.z + d.y); main.P.face = atan2(d.x, d.y)
			main.step(1.0 / 60.0)
		var pa := Rules.polar(main.P.x, main.P.z)
		print("debaixo: ang %.1f r %.2f y %.2f" % [Rules.ang_diff(pa.y, Rules.DA), pa.x, main.P.y])
		sim(1.0); await shot("interior2")
	elif sc == "pause":
		main.paused = true; main.ui.show_pause(); await shot("pausa")
	quit()
