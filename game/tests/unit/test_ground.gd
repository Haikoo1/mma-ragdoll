extends "res://tests/test_case.gd"

const P := GroundPoses.Pos
var arena: Arena
var m: Match
var g: Ground

func setup(pos := -1) -> void:
	arena = Arena.new()
	tree.root.add_child(arena)
	m = Match.new()
	m.round_time = 600.0
	arena.add_child(m)
	g = m.combat.ground
	await physics_frames(30)
	m.a.reset(Vector3(0, 0, 0.4), 0.0)
	m.b.reset(Vector3(0, 0, -0.4), PI)
	await physics_frames(60)
	if pos >= 0:
		g.begin(m.a, m.b, pos)
		await physics_frames(180)

func aperta(f: Fighter, que := &"clinch") -> void:
	f.intent.grapple = que
	await physics_frames(3)
	f.intent.grapple = &""
	await physics_frames(3)

func faltas() -> int:
	return m.a.ragdoll.faults.size() + m.b.ragdoll.faults.size()

func em_pe() -> void:
	await physics_frames(900)
	eq(m.a.mode, Fighter.Mode.ACTIVE)
	eq(m.b.mode, Fighter.Mode.ACTIVE)
	eq(m.a.ragdoll.bodies.chest.collision_mask, 5)
	eq(m.b.ragdoll.bodies.chest.collision_mask, 3)

func test_queda_leva_para_a_guarda() -> void:
	await setup()
	m.a.intent.move = Vector2(0, -1)
	await aperta(m.a, &"takedown")
	m.a.intent.move = Vector2.ZERO
	await physics_frames(300)
	eq(g.top, m.a)
	eq(g.pos, P.GUARD)
	eq(m.a.mode, Fighter.Mode.GROUND)
	eq(m.b.mode, Fighter.Mode.GROUND)
	eq(m.knockdowns[m.a], 0)
	check(m.b.ragdoll.bodies.head.global_position.y < 0.5, "defensor nao esta no chao")
	eq(faltas(), 0)
	arena.free()

func test_passagens_ate_as_costas() -> void:
	await setup(P.GUARD)
	for alvo in [P.HALF, P.SIDE, P.MOUNT, P.BACK]:
		await aperta(m.a)
		await physics_frames(240)
		eq(g.pos, alvo)
	eq(faltas(), 0)
	arena.free()

func test_quem_esta_embaixo_defende_a_passagem() -> void:
	await setup(P.GUARD)
	await aperta(m.a)
	await physics_frames(20)
	await aperta(m.b)
	await physics_frames(200)
	eq(g.pos, P.GUARD)
	arena.free()

func test_escapes() -> void:
	for par in [[P.BACK, P.GUARD], [P.MOUNT, P.HALF], [P.SIDE, P.GUARD], [P.HALF, P.GUARD]]:
		await setup(par[0])
		await aperta(m.b)
		await physics_frames(240)
		eq(g.pos, par[1])
		eq(g.top, m.a)
		eq(faltas(), 0)
		arena.free()

func test_raspagem_inverte_quem_esta_por_cima() -> void:
	await setup(P.GUARD)
	await aperta(m.b)
	await physics_frames(300)
	eq(g.top, m.b)
	eq(g.pos, P.MOUNT)
	eq(faltas(), 0)
	arena.free()

func test_quem_esta_em_cima_levanta_quando_quer() -> void:
	await setup(P.MOUNT)
	await aperta(m.a, &"takedown")
	await em_pe()
	eq(faltas(), 0)
	arena.free()

func test_quem_esta_embaixo_levanta_da_guarda() -> void:
	await setup(P.GUARD)
	await aperta(m.b, &"takedown")
	await em_pe()
	arena.free()

func test_levantada_de_baixo_pode_ser_segurada() -> void:
	await setup(P.GUARD)
	await aperta(m.b, &"takedown")
	await aperta(m.a)
	await physics_frames(200)
	eq(m.b.mode, Fighter.Mode.GROUND)
	arena.free()

func test_soco_de_cima_machuca() -> void:
	for p in [P.GUARD, P.MOUNT]:
		await setup(p)
		var dano := [0.0]
		m.combat.hit.connect(func(h): dano[0] += h.damage)
		for i in 4:
			if m.state != Match.State.FIGHT:
				break
			check(m.a.attack(&"cross"), "nao aceitou o soco")
			await physics_frames(100)
		check(dano[0] > 0.0, "%s: soco nao acertou" % GroundPoses.NAMES[p])
		check(not m.b.attack(&"cross"), "quem esta embaixo socou")
		eq(faltas(), 0)
		arena.free()

func test_finalizacoes_sem_defesa_encerram() -> void:
	for caso in [[P.MOUNT, true, "armlock"], [P.BACK, true, "mata-leao"], [P.GUARD, false, "triangulo"], [P.HALF, false, "guilhotina"]]:
		await setup(caso[0])
		var quem: Fighter = m.a if caso[1] else m.b
		await aperta(quem, &"submit")
		eq(g.submission, caso[2])
		await physics_frames(600)
		eq(m.state, Match.State.OVER)
		eq(m.method, "finalizacao")
		eq(m.winner, quem)
		arena.free()

func test_finalizacao_defendida_solta() -> void:
	await setup(P.MOUNT)
	await aperta(m.a, &"submit")
	for i in 20:
		await aperta(m.b)
		await physics_frames(30)
	eq(m.state, Match.State.FIGHT)
	eq(g.submission, "")
	arena.free()

func test_arbitro_levanta_luta_parada() -> void:
	await setup(P.GUARD)
	await physics_frames(int(13.0 * 120))
	await em_pe()
	arena.free()

func test_arbitro_para_quem_apanha_sem_defender() -> void:
	await setup(P.MOUNT)
	m.b.damage.trauma = DamageModel.STUN + 5.0
	for i in 4:
		g.note_hit(m.a)
	await physics_frames(3)
	eq(m.method, "nocaute tecnico")
	eq(m.winner, m.a)
	arena.free()

func test_fim_de_round_no_chao_volta_em_pe() -> void:
	await setup(P.MOUNT)
	m.round_time = 0.1
	m.rest_time = 0.2
	await physics_frames(int(0.35 * 120))
	m.round_time = 600.0
	eq(m.round_number, 2)
	eq(g.top, null)
	await physics_frames(60)
	eq(m.a.mode, Fighter.Mode.ACTIVE)
	eq(m.b.ragdoll.bodies.chest.collision_mask, 3)
	eq(faltas(), 0)
	arena.free()

func test_defesa_por_baixo_cansa_e_nao_dura_para_sempre() -> void:
	await setup(P.MOUNT)
	var regioes := {}
	m.combat.hit.connect(func(h): regioes[h.region] = true)
	m.b.intent.defense = FighterIntent.Defense.BLOCK_HIGH
	m.b.stamina.burst = 8.0
	m.b.stamina.gas = 8.0
	m.a.attack(&"cross")
	await physics_frames(100)
	check(regioes.has("head"), "exausto ainda bloqueia tudo %s" % [regioes.keys()])
	arena.free()

func test_atordoamento_que_passou_zera_a_contagem_do_arbitro() -> void:
	await setup(P.MOUNT)
	m.b.damage.trauma = DamageModel.STUN + 5.0
	for i in 3:
		g.note_hit(m.a)
	m.b.damage.trauma = 0.0
	await physics_frames(3)
	m.b.damage.trauma = DamageModel.STUN + 5.0
	g.note_hit(m.a)
	await physics_frames(3)
	eq(m.state, Match.State.FIGHT)
	arena.free()

func test_apertar_sem_parar_nao_escapa_na_hora() -> void:
	await setup(P.MOUNT)
	await aperta(m.a, &"submit")
	for i in 8:
		await aperta(m.b)
	eq(g.submission, "armlock")
	arena.free()

func test_s_e_sem_poder_levantar_vira_escape() -> void:
	await setup(P.MOUNT)
	await aperta(m.b, &"takedown")
	await physics_frames(240)
	eq(g.pos, P.HALF)
	arena.free()

func test_fim_por_finalizacao_nao_deixa_resto() -> void:
	await setup(P.MOUNT)
	await aperta(m.a, &"submit")
	await physics_frames(600)
	eq(m.method, "finalizacao")
	eq(m.a.reach, {})
	eq(m.a.on_top, false)
	eq(m.b.threat, "")
	arena.free()

func corpo(f: Fighter, n: String) -> Vector3:
	return f.ragdoll.bodies[n].global_position

func finaliza(p: int, quem_de_cima: bool) -> Array:
	await setup(p)
	var x: Fighter = m.a if quem_de_cima else m.b
	await aperta(x, &"submit")
	await physics_frames(170)
	return [x, m.b if x == m.a else m.a]

func test_armlock_deita_de_lado_com_as_pernas_por_cima() -> void:
	var r := await finaliza(P.MOUNT, true)
	var x: Fighter = r[0]
	var y: Fighter = r[1]
	check(corpo(x, "head").y < 0.6, "atacante nao deitou: %f" % corpo(x, "head").y)
	var eixo := corpo(y, "head") - corpo(y, "pelvis")
	var meu := corpo(x, "head") - corpo(x, "pelvis")
	check(absf(eixo.normalized().dot(meu.normalized())) < 0.5, "nao ficou atravessado")
	var maos := minf(corpo(x, "hand_r").distance_to(corpo(y, "hand_r")), corpo(x, "hand_l").distance_to(corpo(y, "hand_r")))
	check(maos < 0.3, "nao segura o braco: %f" % maos)
	eq(faltas(), 0)
	arena.free()

func test_mata_leao_passa_o_braco_no_pescoco() -> void:
	var r := await finaliza(P.BACK, true)
	var d := corpo(r[0], "hand_r").distance_to(corpo(r[1], "head"))
	check(d < 0.3, "braco longe do pescoco: %f" % d)
	eq(faltas(), 0)
	arena.free()

func test_triangulo_fecha_as_pernas_na_cabeca() -> void:
	var r := await finaliza(P.GUARD, false)
	var head := corpo(r[1], "head")
	var d := maxf(corpo(r[0], "shin_r").distance_to(head), corpo(r[0], "shin_l").distance_to(head))
	check(d < 0.55, "pernas longe da cabeca: %f" % d)
	eq(faltas(), 0)
	arena.free()

func test_guilhotina_abraca_o_pescoco_de_baixo() -> void:
	var r := await finaliza(P.HALF, false)
	var head := corpo(r[1], "head")
	var d := minf(corpo(r[0], "hand_r").distance_to(head), corpo(r[0], "hand_l").distance_to(head))
	check(d < 0.3, "braco longe: %f" % d)
	check(head.y < 0.75, "cabeca de quem esta em cima nao abaixou: %f" % head.y)
	eq(faltas(), 0)
	arena.free()

func test_passagem_levanta_o_quadril_em_vez_de_atravessar() -> void:
	await setup(P.HALF)
	var de := corpo(m.a, "pelvis").y
	await aperta(m.a)
	var topo := 0.0
	for i in 200:
		await physics_frames(1)
		topo = maxf(topo, corpo(m.a, "pelvis").y)
	eq(g.pos, P.SIDE)
	check(topo > maxf(de, corpo(m.a, "pelvis").y) + 0.07, "quadril nao subiu: %f de %f" % [topo, de])
	arena.free()
