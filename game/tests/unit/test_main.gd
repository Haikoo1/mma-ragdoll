extends "res://tests/test_case.gd"

func test_jogador_anda_ate_o_adversario_pelo_teclado() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.style = ""
	tree.root.add_child(main)
	await physics_frames(240)
	var p: Fighter = main.player
	var de := p.ragdoll.com()
	Input.action_press("move_forward")
	await physics_frames(360)
	Input.action_release("move_forward")
	check(de.z - p.ragdoll.com().z > 0.5, "andou %f m" % (de.z - p.ragdoll.com().z))
	eq(p.mode, Fighter.Mode.ACTIVE)
	eq(main.dummy.mode, Fighter.Mode.ACTIVE)
	main.free()

func test_botao_de_golpe_bate_no_boneco() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.style = ""
	tree.root.add_child(main)
	await physics_frames(60)
	main.player.reset(Vector3(0, 0, 0.45), 0.0)
	main.dummy.reset(Vector3(0, 0, -0.45), PI)
	await physics_frames(140)
	Input.action_press("jab")
	await physics_frames(3)
	Input.action_release("jab")
	eq(main.player.technique, &"jab")
	await physics_frames(60)
	check(main.dummy.damage.trauma + main.dummy.damage.body + main.dummy.damage.wear > 0.0 or main._last != "", "o jab nao chegou no boneco")
	main.free()
