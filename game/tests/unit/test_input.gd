extends "res://tests/test_case.gd"

func state(pressed: Array, move := Vector2.ZERO) -> InputState:
	var s := InputState.new()
	for a in pressed:
		s.pressed[a] = true
		s.just_pressed[a] = true
	s.move = move
	return s

func test_sem_nada_nao_ha_tecnica() -> void:
	var i := InputMapper.new().map(state([]), 0)
	eq(i.technique, &"")
	eq(i.defense, FighterIntent.Defense.NONE)
	eq(i.level, FighterIntent.Level.HEAD)

func test_botoes_de_face() -> void:
	var casos := {"jab": &"jab", "cross": &"cross", "lead_kick": &"lead_kick", "rear_kick": &"rear_kick"}
	for a in casos:
		eq(InputMapper.new().map(state([a]), 0).technique, casos[a], a)

func test_modificador_a_vira_gancho_e_uppercut() -> void:
	eq(InputMapper.new().map(state(["mod_a", "jab"]), 0).technique, &"hook")
	eq(InputMapper.new().map(state(["mod_a", "cross"]), 0).technique, &"uppercut")

func test_modificador_b_escolhe_corpo_e_os_dois_escolhem_perna() -> void:
	var corpo := InputMapper.new().map(state(["mod_b", "cross"]), 0)
	eq(corpo.level, FighterIntent.Level.BODY)
	eq(corpo.technique, &"cross")
	var perna := InputMapper.new().map(state(["mod_a", "mod_b", "rear_kick"]), 0)
	eq(perna.level, FighterIntent.Level.LEG)
	eq(perna.technique, &"rear_kick")

func test_bloqueio_alto_e_baixo_pela_direcao() -> void:
	eq(InputMapper.new().map(state(["block"]), 0).defense, FighterIntent.Defense.BLOCK_HIGH)
	eq(InputMapper.new().map(state(["block"], Vector2(0, -1)), 0).defense, FighterIntent.Defense.BLOCK_LOW)

func test_gatilho_de_grappling() -> void:
	eq(InputMapper.new().map(state(["grapple"]), 0).grapple, &"clinch")
	eq(InputMapper.new().map(state(["grapple"], Vector2(0, -1)), 0).grapple, &"takedown")

func test_golpe_fica_no_buffer_por_12_ticks_e_sai_uma_vez_quando_consumido() -> void:
	var m := InputMapper.new()
	m.map(state(["jab"]), 100)
	eq(m.map(state([]), 112).technique, &"jab")
	eq(m.map(state([]), 113).technique, &"")
	m.map(state(["cross"]), 200)
	m.consume()
	eq(m.map(state([]), 201).technique, &"")

func test_movimento_limitado_a_comprimento_um() -> void:
	var i := InputMapper.new().map(state([], Vector2(1, 1)), 0)
	check(i.move.length() <= 1.0001, "move maior que 1: %s" % i.move)

func test_leitura_do_dispositivo_real() -> void:
	InputSetup.install()
	await physics_frames(1)
	var e := InputEventKey.new()
	e.physical_keycode = KEY_J
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	var s := InputSetup.read()
	check(s.pressed.get("jab", false), "tecla J nao virou jab")
	var u := e.duplicate()
	u.pressed = false
	Input.parse_input_event(u)
	Input.flush_buffered_events()

func test_acoes_registradas_no_input_map() -> void:
	InputSetup.install()
	for a in InputSetup.ACTIONS:
		check(InputMap.has_action(a), "falta " + a)
		var teclas := 0
		var controle := 0
		for e in InputMap.action_get_events(a):
			if e is InputEventKey:
				teclas += 1
			else:
				controle += 1
		check(teclas > 0 and controle > 0, a + " sem teclado ou controle")
