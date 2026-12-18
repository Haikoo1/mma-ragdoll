extends "res://tests/test_case.gd"

var arena: Arena
var m: Match

func setup(rounds := 3, secs := 2.0) -> void:
	arena = Arena.new()
	tree.root.add_child(arena)
	m = Match.new()
	m.rounds = rounds
	m.round_time = secs
	m.rest_time = 0.5
	arena.add_child(m)
	await physics_frames(60)

func test_placar_10_9_por_dano_e_10_8_com_queda() -> void:
	eq(Scoring.round_score(40.0, 10.0, 0, 0), [10, 9])
	eq(Scoring.round_score(10.0, 40.0, 0, 0), [9, 10])
	eq(Scoring.round_score(20.0, 21.0, 0, 0), [10, 10])
	eq(Scoring.round_score(40.0, 10.0, 1, 0), [10, 8])
	eq(Scoring.round_score(10.0, 40.0, 2, 0), [10, 7])

func test_luta_vai_do_gongo_a_decisao() -> void:
	await setup()
	eq(m.state, Match.State.FIGHT)
	eq(m.round_number, 1)
	await physics_frames(int(3 * 2.0 * 120 + 2 * 0.5 * 120) + 60)
	eq(m.state, Match.State.OVER)
	eq(m.method, "decisao")
	eq(m.cards.size(), 3)
	arena.free()

func test_no_intervalo_ninguem_ataca_e_o_dano_agudo_passa() -> void:
	await setup()
	m.a.damage.trauma = 40.0
	await physics_frames(int(2.0 * 120) - 60 + 12)
	eq(m.state, Match.State.REST)
	check(not m.a.attack(&"jab"), "atacou no intervalo")
	await physics_frames(72)
	eq(m.round_number, 2)
	eq(m.a.damage.trauma, 0.0)
	arena.free()

func test_nocaute_e_tres_quedas_encerram() -> void:
	await setup(3, 60.0)
	m.b.knock_out()
	await physics_frames(6)
	eq(m.state, Match.State.OVER)
	eq(m.method, "nocaute")
	eq(m.winner, m.a)
	arena.free()
	await setup(3, 60.0)
	for i in 3:
		m.count_knockdown(m.b)
	await physics_frames(6)
	eq(m.method, "nocaute tecnico")
	eq(m.winner, m.a)
	arena.free()

func test_quem_foi_derrubado_nao_ganha_10_8() -> void:
	eq(Scoring.round_score(100.0, 10.0, 0, 1), [10, 9])

func test_cambaleio_termina_mesmo_com_a_perna_machucada() -> void:
	await setup(3, 60.0)
	m.b.damage.legs.r = 60.0
	m.b.stagger(0.5)
	await physics_frames(240)
	eq(m.b.mode, Fighter.Mode.ACTIVE)
	arena.free()

func test_golpe_no_ar_nao_vale_depois_do_gongo() -> void:
	await setup(3, 60.0)
	m.a.attack(&"jab")
	await physics_frames(18)
	m.a.locked = true
	check(not m.a.can_hit(), "golpe vale depois do gongo")
	arena.free()
