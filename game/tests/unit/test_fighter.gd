extends "res://tests/test_case.gd"

var arena: Arena

func setup(pos := Vector3.ZERO) -> Fighter:
	arena = Arena.new()
	tree.root.add_child(arena)
	var f := Fighter.new()
	arena.add_child(f)
	f.spawn(pos, 0.0, 2, 5)
	await physics_frames(240)
	return f

func done(f: Fighter) -> void:
	eq(f.ragdoll.faults.size(), 0, "watchdog: %s" % [f.ragdoll.faults.slice(0, 3)])
	arena.free()

func test_fica_de_pe_em_guarda_dentro_do_orcamento() -> void:
	var f := await setup()
	f.ragdoll.reset_stats()
	await physics_frames(1200)
	eq(f.mode, Fighter.Mode.ACTIVE)
	check(f.ragdoll.assist_mean_force() < 0.25, "forca media %f" % f.ragdoll.assist_mean_force())
	check(f.ragdoll.assist_mean_torque() < 100.0, "torque medio %f" % f.ragdoll.assist_mean_torque())
	done(f)

func anda(dir: Vector2) -> void:
	var f := await setup()
	var de := f.ragdoll.com()
	f.intent.move = dir
	await physics_frames(360)
	f.intent.move = Vector2.ZERO
	await physics_frames(240)
	var d := f.ragdoll.com() - de
	# yaw 0: frente = -Z, direita = +X
	var andado := d.dot(Vector3(dir.x, 0, -dir.y))
	check(andado > 0.8, "andou %f m para %s" % [andado, dir])
	eq(f.mode, Fighter.Mode.ACTIVE, "modo apos andar %s" % dir)
	done(f)

func test_anda_para_frente() -> void:
	await anda(Vector2(0, 1))

func test_anda_para_tras() -> void:
	await anda(Vector2(0, -1))

func test_anda_para_a_direita() -> void:
	await anda(Vector2(1, 0))

func test_anda_para_a_esquerda() -> void:
	await anda(Vector2(-1, 0))

func test_empurrao_leve_recupera_e_forte_derruba() -> void:
	for dir in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
		var f := await setup()
		f.ragdoll.reset_stats()
		f.push(dir * 40.0)
		await physics_frames(360)
		eq(f.mode, Fighter.Mode.ACTIVE, "40 Ns %s" % dir)
		check(f.ragdoll.max_tilt < 30.0, "40 Ns %s inclinou %f" % [dir, f.ragdoll.max_tilt])
		f.push(dir * 250.0)
		await physics_frames(180)
		check(f.mode == Fighter.Mode.FALL or f.mode == Fighter.Mode.GETUP, "250 Ns %s nao caiu, modo %d" % [dir, f.mode])
		done(f)

func test_levanta_sozinho_depois_de_cair() -> void:
	for dir in [Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var f := await setup()
		f.ragdoll.reset_stats()
		f.push(dir * 200.0)
		var caiu := false
		for i in 1200:
			await tree.physics_frame
			caiu = caiu or f.mode == Fighter.Mode.FALL
		check(caiu, "nem caiu, empurrao %s" % dir)
		var erro_pe := 0.0
		for s in ["l", "r"]:
			var t: Vector3 = f.ragdoll.bodies["foot_" + s].global_transform * Vector3(0, 0.05, 0.05)
			erro_pe = maxf(erro_pe, Vector2(t.x - f._plant[s].x, t.z - f._plant[s].z).length())
		check(erro_pe < 0.08, "pes a %f m do plano depois de levantar %s" % [erro_pe, dir])
		eq(f.mode, Fighter.Mode.ACTIVE, "nao levantou, empurrao %s" % dir)
		check(f.ragdoll.bodies["head"].global_position.y > 1.3, "cabeca a %f" % f.ragdoll.bodies["head"].global_position.y)
		check(f.ragdoll.peak_force <= 0.701, "forca externa %f do peso" % f.ragdoll.peak_force)
		check(f.ragdoll.peak_torque <= 300.1, "torque externo %f" % f.ragdoll.peak_torque)
		print("  levantada %s: pico forca %.2f do peso, torque %.0f Nm" % [dir, f.ragdoll.peak_force, f.ragdoll.peak_torque])
		done(f)

func test_golpe_enfraquece_so_a_cadeia_e_volta() -> void:
	var f := await setup()
	f.apply_hit("head", Vector3(0, 0, 8))
	await physics_frames(2)
	eq(f.mode, Fighter.Mode.REACT)
	check(f.ragdoll.strength_of("head") < 0.7, "pescoco nao enfraqueceu")
	eq(f.ragdoll.strength_of("thigh_r"), 1.0, "perna")
	await physics_frames(180)
	eq(f.mode, Fighter.Mode.ACTIVE)
	eq(f.ragdoll.strength_of("head"), 1.0, "pescoco recuperado")
	done(f)

func test_nocaute_apaga_e_sem_salto_visivel() -> void:
	var f := await setup()
	var antes := {}
	var pior_m := 0.0
	f.knock_out()
	for i in 240:
		if i % 2 == 0:   # um frame a 60 fps
			for n in f.ragdoll.bodies:
				var p: Vector3 = f.ragdoll.bodies[n].global_position
				if antes.has(n):
					pior_m = maxf(pior_m, p.distance_to(antes[n]))
				antes[n] = p
		await tree.physics_frame
	eq(f.mode, Fighter.Mode.KO)
	check(f.ragdoll.bodies["head"].global_position.y < 0.6, "nao caiu")
	check(pior_m < 0.12, "salto de %f m num frame" % pior_m)
	await physics_frames(600)
	eq(f.mode, Fighter.Mode.KO, "nocauteado nao levanta")
	done(f)

func test_pes_ficam_onde_o_plano_diz() -> void:
	var f := await setup()
	for s in ["l", "r"]:
		var tornozelo: Vector3 = f.ragdoll.bodies["foot_" + s].global_transform * Vector3(0, 0.05, 0.05)
		var erro := Vector2(tornozelo.x - f._plant[s].x, tornozelo.z - f._plant[s].z).length()
		check(erro < 0.05, "pe %s a %f m do plano" % [s, erro])
	done(f)

func test_watchdog_pega_giro_sustentado() -> void:
	var f := await setup()
	for i in 12:
		f.ragdoll.bodies["hand_r"].angular_velocity = Vector3(47, 0, 0)
		await tree.physics_frame
	check(not f.ragdoll.faults.is_empty(), "giro sustentado passou sem falha")
	arena.free()

func test_apoio_so_conta_o_chao() -> void:
	var outro := StaticBody3D.new()   # no lugar do chao, um corpo na camada do adversario
	outro.collision_layer = 4
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 1, 4)
	cs.shape = box
	outro.add_child(cs)
	outro.position = Vector3(0, -0.5, 0)
	tree.root.add_child(outro)
	var f := Fighter.new()
	tree.root.add_child(f)
	f.spawn(Vector3.ZERO, 0.0, 2, 5)
	await physics_frames(12)
	check(f.ragdoll.bodies["foot_l"].get_contact_count() > 0, "pe nem encostou")
	check(f._support().is_empty(), "contou o adversario como chao")
	f.free()
	outro.free()

func test_empurrao_medio_cambaleia_e_se_recupera() -> void:
	var f := await setup()
	f.stagger(1.0)
	eq(f.mode, Fighter.Mode.STAGGER)
	await physics_frames(12)
	check(f.ragdoll.strength_of("thigh_r") < 0.9, "musculos nao enfraqueceram")
	await physics_frames(360)
	eq(f.mode, Fighter.Mode.ACTIVE, "nao saiu do cambaleio")
	eq(f.ragdoll.strength_of("thigh_r"), 1.0)
	done(f)

func test_agarrado_nao_anda_e_solta() -> void:
	var f := await setup()
	f.grab()
	var de := f.ragdoll.com()
	f.intent.move = Vector2(0, 1)
	await physics_frames(240)
	eq(f.mode, Fighter.Mode.GRABBED)
	check(f.ragdoll.com().distance_to(de) < 0.25, "andou agarrado %f" % f.ragdoll.com().distance_to(de))
	f.intent.move = Vector2.ZERO
	f.release()
	await physics_frames(60)
	eq(f.mode, Fighter.Mode.ACTIVE)
	done(f)
