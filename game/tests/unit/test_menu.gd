extends "res://tests/test_case.gd"

const SAVE := "user://test_menu_career.json"

func abre() -> Control:
	Session.reset()
	Session.save_path = SAVE
	Session.settings_path = "user://test_menu_settings.json"
	DirAccess.remove_absolute(SAVE)
	var m: Control = load("res://src/ui/menu.gd").new()
	m.change_scene = func(_path): pass
	tree.root.add_child(m)
	return m

func aperta_botao(m: Control, texto: String) -> bool:
	for b: Button in m.find_children("*", "Button", true, false):
		if not b.is_queued_for_deletion() and b.text.begins_with(texto) and not b.disabled:
			b.pressed.emit()
			return true
	return false

func test_criar_carreira_marcar_luta_treinar_e_lutar() -> void:
	var m := abre()
	check(aperta_botao(m, "Carreira"), "sem botao de carreira")
	check(aperta_botao(m, "Comecar"), "sem botao de comecar")
	check(FileAccess.file_exists(SAVE), "nao salvou ao criar")
	check(aperta_botao(m, "vs "), "sem oferta")
	for i in 12:
		if not aperta_botao(m, "Descansar"):
			break
	eq(Session.career.weeks_left(), 0)
	check(aperta_botao(m, "Lutar"), "sem botao de lutar")
	check(Session.career_fight, "nao marcou luta de carreira")
	m.free()

func test_simular_grava_o_resultado() -> void:
	var m := abre()
	aperta_botao(m, "Carreira")
	aperta_botao(m, "Comecar")
	aperta_botao(m, "vs ")
	for i in 12:
		aperta_botao(m, "Descansar")
	check(aperta_botao(m, "Simular"), "sem botao de simular")
	eq(Career.load_from(SAVE).history.size(), 1)
	m.free()

func test_opcoes_sao_salvas() -> void:
	var m := abre()
	check(aperta_botao(m, "Opcoes"), "sem opcoes")
	check(aperta_botao(m, "Replay"), "sem opcao de replay")
	eq(Session.settings.replay, false)
	Session.settings.replay = true
	Session.load_settings()
	eq(Session.settings.replay, false)
	DirAccess.remove_absolute(Session.settings_path)
	m.free()

func test_luta_de_carreira_usa_atributos_e_grava_o_fim() -> void:
	var m := abre()
	aperta_botao(m, "Carreira")
	aperta_botao(m, "Comecar")
	aperta_botao(m, "vs ")
	for i in 12:
		aperta_botao(m, "Descansar")
	aperta_botao(m, "Lutar")
	m.free()
	var esperado: String = Session.career.opponent().style
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await physics_frames(10)
	eq(main.opponent_style, esperado)
	check(main.player.speed != 1.0, "atributos nao aplicados")
	main.fight._finish(main.player, "nocaute")
	eq(Session.career.record.w, 1)
	eq(Career.load_from(SAVE).record.w, 1)
	check(not Session.career_fight, "luta continua marcada")
	main.free()
	Session.reset()
	DirAccess.remove_absolute(SAVE)
