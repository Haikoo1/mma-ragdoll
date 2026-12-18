extends "res://tests/test_case.gd"

func test_seis_tecnicas_com_frames_do_projeto() -> void:
	eq(Techniques.DATA.size(), 6)
	eq(Techniques.DATA.jab.startup, 9)
	eq(Techniques.DATA.high_kick.recovery, 34)
	eq(Techniques.from_input(&"jab", FighterIntent.Level.HEAD), &"jab")
	eq(Techniques.from_input(&"rear_kick", FighterIntent.Level.LEG), &"low_kick")
	eq(Techniques.from_input(&"lead_kick", FighterIntent.Level.BODY), &"mid_kick")
	eq(Techniques.from_input(&"rear_kick", FighterIntent.Level.HEAD), &"high_kick")

func test_mesmo_impulso_da_dano_diferente_por_regiao() -> void:
	var h := DamageModel.new().apply("head", 12.0, 1.0)
	var b := DamageModel.new().apply("body", 12.0, 1.0)
	var l := DamageModel.new().apply("leg_l", 12.0, 1.0)
	check(absf(h - b) / b > 0.15 and absf(b - l) / l > 0.15, "%f %f %f" % [h, b, l])

func test_nocaute_por_um_golpe_forte() -> void:
	var d := DamageModel.new()
	d.apply("head", 28.0, 1.0)
	check(d.knocked_out, "nao apagou")

func test_nocaute_por_acumulo_e_trauma_passa_com_o_tempo() -> void:
	var d := DamageModel.new()
	for i in 3:
		d.apply("head", 7.0, 1.0)
	check(not d.knocked_out, "apagou cedo")
	d.tick(20.0)
	eq(d.trauma, 0.0)
	var golpes := 0
	while not d.knocked_out and golpes < 20:
		d.apply("head", 7.0, 1.0)
		golpes += 1
	check(golpes >= 2 and golpes < 8, "apagou com %d golpes" % golpes)

func test_bloqueio_reduz_dano_e_perna_acumulada_enfraquece() -> void:
	var d := DamageModel.new()
	check(d.apply("arm", 20.0, 1.0) < DamageModel.new().apply("head", 20.0, 1.0) * 0.3, "bloqueio caro")
	check(not d.knocked_out, "apagou bloqueando")
	for i in 4:
		d.apply("leg_l", 14.0, 1.0)
	check(d.leg_strength("l") < 0.8, "perna inteira")
	eq(d.leg_strength("r"), 1.0)

func test_stamina_gasta_volta_e_baixa_enfraquece() -> void:
	var s := Stamina.new()
	eq(s.factor(), 1.0)
	for i in 14:
		s.spend(8.0)
	check(s.burst < 5.0 and s.factor() < 0.8, "burst %f fator %f" % [s.burst, s.factor()])
	check(s.gas < 100.0, "folego nao caiu com volume")
	s.tick(30.0)
	eq(s.burst, s.gas)
