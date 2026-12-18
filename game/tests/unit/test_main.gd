extends "res://tests/test_case.gd"

func test_jogador_anda_ate_o_adversario_pelo_teclado() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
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
