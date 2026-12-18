extends "res://tests/test_case.gd"

func body_in(arena: Node3D, at: Vector3, v: Vector3) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = 77.0
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.3
	cs.shape = s
	b.add_child(cs)
	b.position = at
	b.linear_velocity = v
	b.collision_mask = Arena.LAYER_WORLD
	arena.add_child(b)
	return b

func test_corpo_cai_e_para_no_chao() -> void:
	var a := Arena.new()
	tree.root.add_child(a)
	var b := body_in(a, Vector3(0, 2, 0), Vector3.ZERO)
	await physics_frames(360)
	check(absf(b.global_position.y - 0.3) < 0.02, "altura final %f" % b.global_position.y)
	a.free()

func test_cage_segura_corpo_nas_oito_direcoes() -> void:
	var a := Arena.new()
	tree.root.add_child(a)
	var bodies: Array[RigidBody3D] = []
	for k in 16:   # meio de parede e quinas
		var dir := Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0))
		bodies.append(body_in(a, Vector3(0, 0.31, 0) + dir * 2.0, dir * 8.0))
	await physics_frames(360)
	for b in bodies:
		var r := Vector2(b.global_position.x, b.global_position.z).length()
		check(r < Arena.RADIUS / cos(PI / 8.0) and b.global_position.y > 0.2, "saiu da cage: %s" % b.global_position)
	a.free()
