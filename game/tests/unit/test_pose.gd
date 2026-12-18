extends "res://tests/test_case.gd"

func test_massas_somam_77_kg() -> void:
	var total := 0.0
	for n in RigSpec.BODIES:
		total += RigSpec.BODIES[n][0]
	check(absf(total - 77.0) < 0.2, "massa total %f" % total)
	eq(RigSpec.BODIES.size(), 16)
	eq(RigSpec.JOINTS.size(), 15)

func test_guarda_respeita_os_limites() -> void:
	var p := PoseLibrary.guard()
	for n in p:
		var flex := rad_to_deg(2.0 * atan2(p[n].x, p[n].w))
		var lim: Array = RigSpec.JOINTS[n][4]
		check(flex >= lim[0] - 12 and flex <= lim[1] + 12, "%s fora do limite: %f" % [n, flex])

func test_ik_da_perna_coloca_o_tornozelo_no_alvo() -> void:
	var root := Transform3D(Basis(Vector3.UP, 0.7), Vector3(1.0, 0.93, -2.0))
	for side in ["r", "l"]:
		var x := 0.11 if side == "r" else -0.11
		for off in [Vector3(0, -0.84, 0), Vector3(0.1, -0.80, -0.25), Vector3(-0.15, -0.70, 0.3), Vector3(0.05, -0.45, -0.3)]:
			var alvo: Vector3 = root * (Vector3(x, -0.08, 0) + off)
			var pose := PoseLibrary.guard()
			PoseLibrary.leg_ik(pose, side, root, alvo, 0.7)
			var t := PoseLibrary.fk(pose, root)
			var tornozelo: Vector3 = t["shin_" + side] * Vector3(0, -0.2, 0)
			var alcance: float = (alvo - root * Vector3(x, -0.08, 0)).length()
			if alcance <= 0.815:
				check(tornozelo.distance_to(alvo) < 0.02, "%s erro %f no alvo %s" % [side, tornozelo.distance_to(alvo), off])

func test_classificacao_de_equilibrio() -> void:
	eq(Balance.classify(0.0, 0.4, 5.0), Balance.State.STABLE)
	eq(Balance.classify(0.1, 0.4, 5.0), Balance.State.UNSTABLE)
	eq(Balance.classify(0.3, 0.4, 5.0), Balance.State.STEP)
	eq(Balance.classify(0.7, 0.4, 5.0), Balance.State.FALL)
	eq(Balance.classify(0.0, 0.4, 70.0), Balance.State.FALL)

func test_distancia_ao_poligono_de_apoio() -> void:
	var quad := Geometry2D.convex_hull(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))
	eq(Balance.dist_to_poly(Vector2(0.5, 0.5), quad), 0.0)
	check(absf(Balance.dist_to_poly(Vector2(1.3, 0.5), quad) - 0.3) < 0.001, "distancia errada")

func test_ik_do_braco_coloca_o_punho_no_alvo() -> void:
	var root := Transform3D(Basis(Vector3.UP, 0.4), Vector3(0, 0.93, 0))
	for side in ["r", "l"]:
		var x := 0.22 if side == "r" else -0.22
		for off in [Vector3(0, 0, -0.55), Vector3(0.05, 0.15, -0.45), Vector3(-0.1, -0.3, -0.4), Vector3(0.15, -0.1, -0.3)]:
			var pose := PoseLibrary.guard()
			var t := PoseLibrary.fk(pose, root)
			var chest: Transform3D = t["chest"]
			var ombro: Vector3 = chest * (Vector3(x, 1.45, 0) - Vector3(0, 1.37, 0))
			var alvo: Vector3 = ombro + root.basis * off
			PoseLibrary.arm_ik(pose, side, chest, alvo)
			t = PoseLibrary.fk(pose, root)
			var punho: Vector3 = t["farm_" + side] * Vector3(0, -0.13, 0)
			check(punho.distance_to(alvo) < 0.03, "%s erro %f em %s" % [side, punho.distance_to(alvo), off])
