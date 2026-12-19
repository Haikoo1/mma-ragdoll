extends "res://tests/test_case.gd"

var arena: Arena
var m: Match

func setup(dist := 0.8, centro := Vector3.ZERO) -> void:
	arena = Arena.new()
	tree.root.add_child(arena)
	m = Match.new()
	m.round_time = 600.0
	arena.add_child(m)
	await physics_frames(30)
	m.a.reset(centro + Vector3(0, 0, dist / 2.0), 0.0)
	m.b.reset(centro + Vector3(0, 0, -dist / 2.0), PI)
	await physics_frames(90)

func aperta(f: Fighter, golpe: StringName, move := Vector2.ZERO) -> void:
	f.intent.move = move
	f.intent.grapple = golpe
	await physics_frames(3)
	f.intent.grapple = &""
	f.intent.move = Vector2.ZERO

func clinch() -> void:
	await aperta(m.a, &"clinch")
	await physics_frames(60)

func dist() -> float:
	return m.a.ragdoll.com().distance_to(m.b.ragdoll.com())

func test_clinch_conecta_de_perto_e_fica_estavel() -> void:
	await setup()
	await clinch()
	eq(m.a.mode, Fighter.Mode.CLINCH)
	eq(m.b.mode, Fighter.Mode.GRABBED)
	await physics_frames(600)
	check(dist() > 0.25 and dist() < 1.0, "distancia %f" % dist())
	eq(m.a.ragdoll.faults.size() + m.b.ragdoll.faults.size(), 0)
	eq(m.a.mode, Fighter.Mode.CLINCH)
	arena.free()

func test_clinch_de_longe_nao_pega() -> void:
	await setup(2.2)
	await clinch()
	eq(m.a.mode, Fighter.Mode.ACTIVE)
	eq(m.b.mode, Fighter.Mode.ACTIVE)
	arena.free()

func test_quem_recua_evita_o_clinch() -> void:
	await setup()
	m.b.intent.move = Vector2(0, -1)
	await clinch()
	eq(m.b.mode, Fighter.Mode.ACTIVE)
	arena.free()

func test_agarrado_escapa_apertando() -> void:
	await setup()
	await clinch()
	for i in 8:
		await aperta(m.b, &"clinch")
		await physics_frames(10)
	eq(m.b.mode, Fighter.Mode.ACTIVE)
	eq(m.a.mode, Fighter.Mode.ACTIVE)
	arena.free()

func test_quem_segura_solta_recuando() -> void:
	await setup()
	await clinch()
	m.a.intent.move = Vector2(0, -1)
	await physics_frames(90)
	eq(m.b.mode, Fighter.Mode.ACTIVE)
	arena.free()

func test_queda_sem_defesa_derruba_e_nao_conta_como_knockdown() -> void:
	await setup()
	await aperta(m.a, &"takedown", Vector2(0, -1))
	await physics_frames(150)
	check(m.b.taken_down and m.b.mode in [Fighter.Mode.FALL, Fighter.Mode.GROUND], "modo %d" % m.b.mode)
	eq(m.knockdowns[m.a], 0)
	check(m.damage_done[m.a] > 0.0, "queda nao pontuou")
	check(m.a.mode != Fighter.Mode.FALL, "quem derrubou caiu")
	await physics_frames(300)
	eq(m.b.mode, Fighter.Mode.GROUND)
	m.a.intent.grapple = &"takedown"   # quem derrubou levanta
	await physics_frames(3)
	m.a.intent.grapple = &""
	await physics_frames(900)
	eq(m.b.mode, Fighter.Mode.ACTIVE)
	check(not m.b.taken_down, "marca de queda ficou")
	arena.free()

func test_sprawl_defende_a_queda() -> void:
	await setup()
	await aperta(m.a, &"takedown", Vector2(0, -1))
	await physics_frames(12)
	await aperta(m.b, &"clinch")
	await physics_frames(20)
	eq(m.a.mode, Fighter.Mode.STAGGER)
	await physics_frames(200)
	eq(m.b.mode, Fighter.Mode.ACTIVE)
	check(not m.b.taken_down, "foi derrubado")
	arena.free()

func test_queda_a_partir_do_clinch() -> void:
	await setup()
	await clinch()
	await aperta(m.a, &"takedown", Vector2(0, -1))
	await physics_frames(120)
	check(m.b.taken_down, "nao derrubou do clinch")
	arena.free()

func test_na_grade_a_parede_segura_e_escapar_custa_mais() -> void:
	await setup(0.8, Vector3(0, 0, -3.6))
	await clinch()
	check(m.combat.grappling.against_cage(), "nao esta na grade")
	for i in 3:
		await aperta(m.b, &"clinch")
		await physics_frames(10)
	eq(m.b.mode, Fighter.Mode.GRABBED)
	m.a.intent.move = Vector2(0, 1)
	await physics_frames(360)
	for f in [m.a, m.b]:
		var p: Vector3 = f.ragdoll.com()
		check(Vector2(p.x, p.z).length() < Arena.RADIUS + 0.1, "atravessou a grade %s" % p)
	eq(m.a.ragdoll.faults.size() + m.b.ragdoll.faults.size(), 0)
	arena.free()

func test_arbitro_separa_clinch_parado() -> void:
	await setup()
	await clinch()
	await physics_frames(int(9.0 * 120))
	eq(m.b.mode, Fighter.Mode.ACTIVE)
	arena.free()

func test_soco_no_clinch_sai_e_acerta() -> void:
	await setup()
	await clinch()
	var dano := [0.0]
	m.combat.hit.connect(func(h): dano[0] += h.damage)
	for i in 3:
		check(m.a.attack(&"cross"), "nao aceitou o soco")
		await physics_frames(4)
		eq(m.a.technique, &"cross")
		await physics_frames(100)
	check(dano[0] > 0.0, "soco no clinch nao acertou")
	arena.free()

func test_aperto_junto_nao_favorece_o_primeiro() -> void:
	await setup()
	m.a.intent.grapple = &"clinch"
	m.b.intent.grapple = &"takedown"
	await physics_frames(3)
	eq(m.b.mode, Fighter.Mode.SHOOT)
	arena.free()

func test_e_um_tique_antes_do_s_ainda_vira_queda() -> void:
	await setup()
	m.a.intent.grapple = &"clinch"
	await physics_frames(3)
	m.a.intent.move = Vector2(0, -1)
	m.a.intent.grapple = &"takedown"
	await physics_frames(3)
	eq(m.a.mode, Fighter.Mode.SHOOT)
	arena.free()

func test_soco_na_cabeca_interrompe_a_queda() -> void:
	await setup()
	await aperta(m.a, &"takedown", Vector2(0, -1))
	m.a.receive_hit("head", "head", Vector3(0, 0, 4), 5.0, 1.0)
	await physics_frames(3)
	eq(m.a.mode, Fighter.Mode.STAGGER)
	await physics_frames(100)
	check(not m.b.taken_down, "derrubou mesmo levando soco")
	arena.free()
