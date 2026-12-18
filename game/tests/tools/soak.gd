## Soak: dois lutadores, ordens e empurroes aleatorios (semente fixa).
## godot --headless --fixed-fps 120 --path game -s res://tests/tools/soak.gd -- 30
extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await physics_frame
	var minutes := float(OS.get_cmdline_user_args()[0]) if not OS.get_cmdline_user_args().is_empty() else 30.0
	var rng := SimRng.new(int(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size() > 1 else 7)
	var failed_getups := 0
	var a := Arena.new()
	root.add_child(a)
	var fs: Array[Fighter] = []
	for k in 2:
		var f := Fighter.new()
		a.add_child(f)
		if OS.get_cmdline_user_args().size() > 2:
			for kv in OS.get_cmdline_user_args()[2].split(" ", false):
				f.set(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
		f.spawn(Vector3(0, 0, 1.2 - 2.4 * k), PI * k, 2 if k == 0 else 4, 5 if k == 0 else 3)
		fs.append(f)
	fs[0].look_at_target = fs[1].ragdoll.bodies["pelvis"]
	fs[1].look_at_target = fs[0].ragdoll.bodies["pelvis"]
	var falls := 0
	var recovered := 0
	var down := [0, 0]
	var worst_down := 0
	var mode := [0, 0]
	var prev := [{}, {}]
	var jump_cm := 0.0
	var jump_deg := 0.0
	var since_change := [99, 99]
	var cost: Array[float] = []
	var ticks := int(minutes * 60 * 120)
	var t0 := Time.get_ticks_msec()
	for i in ticks:
		if i % 480 == 0:
			for k in 2:
				var f := fs[k]
				var r := rng.next_float()
				f.intent.move = Vector2.ZERO
				if r < 0.45:
					f.intent.move = Vector2.from_angle(rng.next_float() * TAU)
				elif r < 0.65:
					f.push(Vector3(1, 0, 0).rotated(Vector3.UP, rng.next_float() * TAU) * (20.0 + rng.next_float() * 200.0))
				elif r < 0.8:
					f.apply_hit(["head", "chest", "thigh_l", "uarm_r"][int(rng.next_float() * 4) % 4], Vector3(0, 0, 8))
		await physics_frame
		if i % 2 == 0:
			cost.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		for k in 2:
			var f := fs[k]
			if f.mode != mode[k]:
				if f.mode == Fighter.Mode.FALL and mode[k] != Fighter.Mode.GETUP:
					falls += 1
				if mode[k] == Fighter.Mode.GETUP and f.mode == Fighter.Mode.FALL:
					failed_getups += 1
				if mode[k] == Fighter.Mode.GETUP and f.mode == Fighter.Mode.ACTIVE:
					recovered += 1
				mode[k] = f.mode
				since_change[k] = 0
			down[k] = down[k] + 1 if f.mode in [Fighter.Mode.FALL, Fighter.Mode.GETUP] else 0
			worst_down = maxi(worst_down, down[k])
			if i % 2 == 0:
				for n in f.ragdoll.bodies:
					var x: Transform3D = f.ragdoll.bodies[n].global_transform
					if since_change[k] < 6 and prev[k].has(n):
						jump_cm = maxf(jump_cm, x.origin.distance_to(prev[k][n].origin) * 100.0)
						jump_deg = maxf(jump_deg, rad_to_deg(x.basis.get_rotation_quaternion().angle_to(prev[k][n].basis.get_rotation_quaternion())))
					prev[k][n] = x
				since_change[k] += 1
	cost.sort()
	var faults := fs[0].ragdoll.faults + fs[1].ragdoll.faults
	print("levantadas falhas %d" % failed_getups)
	print("SOAK %.0f min em %.0f s reais | quedas %d levantadas %d | maior tempo no chao %.1f s | falhas %d %s | salto na transicao %.1f cm %.1f graus | custo p50 %.2f p95 %.2f ms | fora da arena %s" % [
		minutes, (Time.get_ticks_msec() - t0) / 1000.0, falls, recovered, worst_down / 120.0, faults.size(), faults.slice(0, 5),
		jump_cm, jump_deg, cost[cost.size() / 2], cost[int(cost.size() * 0.95)],
		fs.any(func(f): return Vector2(f.ragdoll.com().x, f.ragdoll.com().z).length() > 4.6 or f.ragdoll.com().y > 2.0)])
	quit()
