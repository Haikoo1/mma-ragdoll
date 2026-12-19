extends "res://tests/test_case.gd"

func monta() -> Array:
	var arena := Arena.new()
	tree.root.add_child(arena)
	var f := Fighter.new()
	arena.add_child(f)
	f.spawn(Vector3.ZERO, 0.0, 2, 5)
	return [arena, f]

func test_corpo_vestido_tem_malha_em_todo_segmento_sem_mexer_na_fisica() -> void:
	var r := monta()
	var f: Fighter = r[1]
	var antes := {}
	for n in f.ragdoll.bodies:
		var cs: CollisionShape3D = f.ragdoll.bodies[n].get_child(0)
		antes[n] = [(cs.shape as BoxShape3D).size, f.ragdoll.bodies[n].mass]
	FighterSkin.dress(f, FighterSkin.LOOKS[0])
	for n in f.ragdoll.bodies:
		var b: RigidBody3D = f.ragdoll.bodies[n]
		var malhas := b.find_children("*", "MeshInstance3D", true, false)
		check(not malhas.is_empty(), "%s sem malha" % n)
		check(not malhas.any(func(m): return m.mesh is BoxMesh and m.mesh.size == antes[n][0]), "%s ainda e uma caixa" % n)
		eq((b.get_child(0).shape as BoxShape3D).size, antes[n][0])
		eq(b.mass, antes[n][1])
	r[0].free()

func test_replay_grava_e_devolve_os_quadros_em_camera_lenta() -> void:
	var r := monta()
	var f: Fighter = r[1]
	FighterSkin.dress(f, FighterSkin.LOOKS[0])
	var rep := Replay.new()
	r[0].add_child(rep)
	rep.track([f])
	await physics_frames(60)
	var onde := f.ragdoll.bodies.head.global_position as Vector3
	f.push(Vector3(0, 0, 220))
	await physics_frames(120)
	check(rep.frames() >= 85, "gravou pouco: %d" % rep.frames())   # 180 ticks a 120 Hz = 90 quadros
	rep.play(1.5)
	check(rep.playing, "nao tocou")
	check(not f.visible, "o lutador de verdade continua na tela")
	await physics_frames(int(1.5 * 120 / Replay.SPEED) + 40)
	check(not rep.playing, "nao terminou")
	check(f.visible, "lutador nao voltou")
	r[0].free()

func test_sons_sao_gerados_com_amostras() -> void:
	var s := SoundBank.new()
	tree.root.add_child(s)
	for n in ["punch", "kick", "block", "bell", "crowd", "fall", "cheer"]:
		check(s.streams.has(n) and s.streams[n].data.size() > 2000, "som %s vazio" % n)
	s.hit("punch", 30.0)
	s.free()
