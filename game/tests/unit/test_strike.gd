extends "res://tests/test_case.gd"

var arena: Arena
var a: Fighter
var b: Fighter
var system: CombatSystem
var hits: Array = []

func setup(dist: float, aberto := false) -> void:
	arena = Arena.new()
	tree.root.add_child(arena)
	system = CombatSystem.new()
	arena.add_child(system)
	a = Fighter.new()
	b = Fighter.new()
	arena.add_child(a)
	arena.add_child(b)
	a.spawn(Vector3(0, 0, dist / 2.0), 0.0, 2, 5)
	b.spawn(Vector3(0, 0, -dist / 2.0), PI, 4, 3)
	system.add_pair(a, b)
	b.guard_down = aberto
	hits = []
	system.hit.connect(func(info): hits.append(info))
	await physics_frames(180)

func done() -> void:
	arena.free()

func throw_at(tech: StringName, dist: float) -> Dictionary:
	await setup(dist, true)
	check(a.attack(tech), "nao saiu " + tech)
	await physics_frames(150)
	return hits[0] if not hits.is_empty() else {}

func test_os_seis_golpes_acertam() -> void:
	for tech in Techniques.DATA:
		var h := await throw_at(tech, Techniques.DATA[tech].range)
		check(not h.is_empty(), "%s nao acertou" % tech)
		if not h.is_empty():
			check(h.impulse > 1.0, "%s impulso %f" % [tech, h.impulse])
			print("  %s: %s v=%.1f J=%.1f dano=%.1f" % [tech, h.body, h.speed, h.impulse, h.damage])
		done()

func test_golpe_no_vazio_nao_derruba_quem_bate() -> void:
	for tech in Techniques.DATA:
		await setup(3.0)
		a.attack(tech)
		await physics_frames(240)
		eq(a.mode, Fighter.Mode.ACTIVE, "%s derrubou quem bateu" % tech)
		check(hits.is_empty(), "%s acertou o ar" % tech)
		done()

func test_distancia_muda_o_impulso() -> void:
	var r: float = Techniques.DATA.cross.range
	var perto := await throw_at(&"cross", r - 0.2)
	done()
	var bom := await throw_at(&"cross", r)
	done()
	var p: float = perto.get("impulse", 0.0)
	var q: float = bom.get("impulse", 0.0)
	check(p > 0.0 and q > p * 1.15, "perto %f bom %f" % [p, q])

func test_bloqueio_alto_protege_a_cabeca() -> void:
	await setup(Techniques.DATA.cross.range)
	a.attack(&"cross")
	await physics_frames(150)
	var sem := b.damage.trauma + b.damage.wear * 10.0
	done()
	await setup(Techniques.DATA.cross.range)
	b.intent.defense = FighterIntent.Defense.BLOCK_HIGH
	await physics_frames(60)
	a.attack(&"cross")
	await physics_frames(150)
	var com_bloqueio := b.damage.trauma + b.damage.wear * 10.0
	check(sem > 0.0 and com_bloqueio < sem * 0.7, "sem %f com %f" % [sem, com_bloqueio])
	done()

func test_golpes_repetidos_nocauteiam() -> void:
	await setup(Techniques.DATA.cross.range)
	for i in 12:
		if b.mode == Fighter.Mode.KO:
			break
		a.attack(&"cross")
		await physics_frames(90)
	eq(b.mode, Fighter.Mode.KO, "trauma %f" % b.damage.trauma)
	done()

func test_golpe_gasta_explosao_e_nao_sai_dois_juntos() -> void:
	await setup(3.0)
	check(a.attack(&"jab"), "jab")
	check(not a.attack(&"cross"), "golpe por cima de golpe")
	check(a.stamina.burst < 100.0, "nao gastou")
	done()

func test_bater_no_nocauteado_nao_religa_os_musculos() -> void:
	await setup(2.0)
	b.knock_out()
	await physics_frames(60)
	b.receive_hit("head", "head", Vector3.ZERO, 10.0, 1.0)
	await physics_frames(2)
	check(b.ragdoll.strength_of("head") < 0.2, "forca %f" % b.ragdoll.strength_of("head"))
	done()

func test_golpe_de_quem_esta_caindo_nao_conta() -> void:
	await setup(2.0)
	a.attack(&"jab")
	await physics_frames(18)
	check(a.can_hit(), "fora da janela")
	a.knock_out()
	check(not a.can_hit(), "golpe fantasma")
	done()

func test_chute_da_frente_usa_a_perna_esquerda_e_soco_pode_ir_no_corpo() -> void:
	await setup(3.0)
	a.attack(&"mid_kick", FighterIntent.Level.BODY, "l")
	eq(String(a.striking_bodies()[0].name), "foot_l")
	await physics_frames(240)
	a.attack(&"jab", FighterIntent.Level.BODY)
	check(a._aim_point().y < 1.45, "jab no corpo mirou a %f" % a._aim_point().y)
	done()
