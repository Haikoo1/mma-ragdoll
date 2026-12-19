extends "res://tests/test_case.gd"

func luta(estilo_a: String, estilo_b: String, dist: float, ticks: int) -> Dictionary:
	var arena := Arena.new()
	tree.root.add_child(arena)
	var m := Match.new()
	m.round_time = 600.0
	arena.add_child(m)
	await physics_frames(30)
	m.a.reset(Vector3(0, 0, dist / 2.0), 0.0)
	m.b.reset(Vector3(0, 0, -dist / 2.0), PI)
	var ia := Brain.new(estilo_a, 1)
	var info := {"golpes": 0, "bloqueios": 0, "acertos": 0}
	var ib: Brain = Brain.new(estilo_b, 2) if estilo_b != "" else null
	m.combat.hit.connect(func(h): info.acertos += 1 if h.attacker == m.a else 0)
	var antes := &""
	for i in ticks:
		ia.think(m.a, m.b, 1.0 / 120.0)
		m.b.damage.trauma = 0.0
		if ib:
			ib.think(m.b, m.a, 1.0 / 120.0)
		if m.a.technique != &"" and antes == &"":
			info.golpes += 1
		antes = m.a.technique
		if m.a.intent.defense != FighterIntent.Defense.NONE:
			info.bloqueios += 1
		await tree.physics_frame
	info["dist"] = m.a.ragdoll.com().distance_to(m.b.ragdoll.com())
	arena.free()
	return info

func test_ia_se_aproxima_ataca_e_acerta() -> void:
	var r := await luta("boxeador", "", 2.6, 2400)
	check(r.dist < 1.4, "nao chegou: %f" % r.dist)
	check(r.golpes >= 4, "golpes %d" % r.golpes)
	check(r.acertos >= 1, "acertos %d" % r.acertos)

func test_ia_bloqueia_quando_o_outro_ataca() -> void:
	var r := await luta("contra-golpeador", "boxeador", 1.0, 2400)
	check(r.bloqueios > 0, "nunca bloqueou")

func test_wrestler_tenta_agarrar_e_derrubar() -> void:
	var arena := Arena.new()
	tree.root.add_child(arena)
	var m := Match.new()
	m.round_time = 600.0
	arena.add_child(m)
	await physics_frames(30)
	var ia := Brain.new("wrestler", 3)
	var quedas := [0]
	m.combat.grappling.takedown.connect(func(_f): quedas[0] += 1)
	for i in 3600:
		ia.think(m.a, m.b, 1.0 / 120.0)
		await tree.physics_frame
	check(quedas[0] >= 1, "nenhuma queda em 30 s")
	arena.free()

func test_ia_trabalha_no_chao() -> void:
	var arena := Arena.new()
	tree.root.add_child(arena)
	var m := Match.new()
	m.round_time = 600.0
	arena.add_child(m)
	await physics_frames(30)
	m.a.reset(Vector3(0, 0, 0.4), 0.0)
	m.b.reset(Vector3(0, 0, -0.4), PI)
	await physics_frames(60)
	var ia := Brain.new("wrestler", 5)
	var ib := Brain.new("pressao", 6)
	m.combat.ground.begin(m.a, m.b, GroundPoses.Pos.GUARD)
	var vistas := {}
	var socos := [0]
	m.combat.hit.connect(func(_h): socos[0] += 1)
	for i in 3600:
		ia.think(m.a, m.b, 1.0 / 120.0)
		ib.think(m.b, m.a, 1.0 / 120.0)
		await tree.physics_frame
		if m.combat.ground.state != Ground.State.NONE:
			vistas["%d %d" % [m.combat.ground.pos, m.combat.ground.state]] = true
	check(vistas.size() >= 3, "so viu %s" % [vistas.keys()])
	check(socos[0] > 0, "nenhum soco no chao")
	eq(m.a.ragdoll.faults.size() + m.b.ragdoll.faults.size(), 0)
	arena.free()
