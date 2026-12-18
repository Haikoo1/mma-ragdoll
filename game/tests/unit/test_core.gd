extends "res://tests/test_case.gd"

func test_clock_conta_um_frame_de_combate_a_cada_dois_ticks() -> void:
	var c := SimClock.new()
	eq(c.tick, 0)
	eq(c.combat_frame(), 0)
	var novos := 0
	for i in 120:
		c.advance()
		if c.is_new_combat_frame():
			novos += 1
	eq(c.tick, 120)
	eq(c.combat_frame(), 60)
	eq(novos, 60)

func test_rng_com_mesma_seed_repete_a_sequencia() -> void:
	var a := SimRng.new(1234)
	var b := SimRng.new(1234)
	var seq_a := [a.next_float(), a.next_float(), a.next_float()]
	var seq_b := [b.next_float(), b.next_float(), b.next_float()]
	eq(seq_a, seq_b)
	check(seq_a[0] != seq_a[1], "sequencia nao avanca")

func test_rng_restaura_estado_para_replay() -> void:
	var r := SimRng.new(7)
	r.next_float()
	var s := r.get_state()
	var x := r.next_float()
	r.set_state(s)
	eq(r.next_float(), x)
