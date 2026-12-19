extends "res://tests/test_case.gd"

const PATH := "user://test_career.json"

## Uma semana util: treina, descansa se machucado, aceita luta quando houver oferta.
func joga(c: Career, lutas: int) -> void:
	var giro := 0
	while c.history.size() < lutas and not c.retired:
		if c.fight.is_empty():
			c.accept(c.offers()[0], "cardio")
		while c.weeks_left() > 0:
			giro += 1
			if c.injury > 0:
				c.week("descansar")
			else:
				c.week(["treinar:striking", "treinar:wrestling", "sparring", "descansar", "midia"][giro % 5])
		c.simulate_fight()

func test_vinte_lutas_salvas_e_recarregadas_sem_perda() -> void:
	var c := Career.create("Teste", "boxeador", 42)
	joga(c, 20)
	eq(c.history.size(), 20)
	eq(c.record.w + c.record.l + c.record.d, 20)
	check(c.save(PATH), "nao salvou")
	var d := Career.load_from(PATH)
	check(d != null, "nao carregou")
	eq(JSON.stringify(d.to_dict()), JSON.stringify(c.to_dict()))
	# e continua igual dos dois lados: o sorteio tambem foi salvo
	joga(c, 24)
	joga(d, 24)
	eq(JSON.stringify(d.to_dict()), JSON.stringify(c.to_dict()))
	DirAccess.remove_absolute(PATH)

func test_treino_sobe_atributo_descanso_cura_e_idade_passa() -> void:
	var c := Career.create("Teste", "wrestler", 1)
	var antes: float = c.attrs.striking
	var idade := c.age()
	c.week("treinar:striking")
	check(c.attrs.striking > antes, "treino nao subiu")
	c.injury = 3
	c.week("descansar")
	eq(c.injury, 1)
	for i in 60:
		c.week("descansar")
	check(c.age() > idade, "nao envelheceu")

func test_vencer_sobe_no_ranking_e_na_organizacao() -> void:
	var c := Career.create("Teste", "boxeador", 5)
	eq(c.org(), "Circuito Regional")
	for i in 14:
		c.accept(c.offers()[0], "cardio")
		c.apply_result(1, "nocaute")
	check(c.rank() <= 10, "continuou em %d" % c.rank())
	eq(c.org(), "Liga Principal")

func test_save_estragado_nao_quebra() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{quebrado")
	f.close()
	check(Career.load_from(PATH) == null, "aceitou lixo")
	DirAccess.remove_absolute(PATH)

func test_atributos_entram_na_luta() -> void:
	var arena := Arena.new()
	tree.root.add_child(arena)
	var fracos := Fighter.new()
	var fortes := Fighter.new()
	for f in [fracos, fortes]:
		arena.add_child(f)
		f.spawn(Vector3(0, 0, 1.5 if f == fortes else -1.5), 0.0, 2, 5)
	fracos.set_attributes({"striking": 20, "power": 20, "wrestling": 20, "bjj": 20, "cardio": 20, "chin": 20})
	fortes.set_attributes({"striking": 90, "power": 90, "wrestling": 90, "bjj": 90, "cardio": 90, "chin": 90})
	check(fortes.damage.apply("head", 5.0, 1.0) < fracos.damage.apply("head", 5.0, 1.0), "queixo nao conta")
	check(fortes.power > fracos.power and fortes.grapple_skill() > fracos.grapple_skill(), "forca/wrestling nao contam")
	for f in [fracos, fortes]:
		f.stamina.spend(80.0)
		f.stamina.tick(2.0)
	check(fortes.stamina.burst > fracos.stamina.burst, "gas nao conta")
	arena.free()
