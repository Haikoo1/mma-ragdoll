## Dois lutadores trocando golpes ao acaso; luta nova a cada nocaute. -- minutos semente
extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await physics_frame
	var args := OS.get_cmdline_user_args()
	var ticks := int(float(args[0]) * 7200) if args.size() > 0 else 7200
	var rng := SimRng.new(int(args[1]) if args.size() > 1 else 3)
	var fights := 0
	var kos := 0
	var hits := {}
	var thrown := 0
	var faults: Array = []
	var cost: Array[float] = []
	var arena: Arena
	var fs: Array = []
	var down := 0
	var age := 0
	for i in ticks:
		if arena == null:
			arena = Arena.new()
			root.add_child(arena)
			var sys := CombatSystem.new()
			arena.add_child(sys)
			fs = [Fighter.new(), Fighter.new()]
			for k in 2:
				arena.add_child(fs[k])
				fs[k].spawn(Vector3(0, 0, 0.5 - k), PI * k, 2 if k == 0 else 4, 5 if k == 0 else 3)
			fs[0].look_at_target = fs[1].ragdoll.bodies["pelvis"]
			fs[1].look_at_target = fs[0].ragdoll.bodies["pelvis"]
			sys.add_pair(fs[0], fs[1])
			sys.hit.connect(func(h): hits[h.region] = hits.get(h.region, 0) + 1)
			fights += 1
			down = 0
			age = 0
		if age % 60 == 30:
			for f: Fighter in fs:
				var dist: float = f.ragdoll.com().distance_to(f.opponent.ragdoll.com())
				f.intent.move = Vector2(0, 1) if dist > 1.0 else (Vector2(0, -1) if dist < 0.7 else Vector2.ZERO)
				if rng.next_float() < 0.6 and dist < 1.2 and f.attack(Techniques.DATA.keys()[int(rng.next_float() * 6) % 6]):
					thrown += 1
		await physics_frame
		age += 1
		if i % 2 == 0:
			cost.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		if fs.any(func(f): return f.mode == Fighter.Mode.KO):
			down += 1
		if down > 360 or age > 7200 or i == ticks - 1:
			kos += 1 if down > 0 else 0
			for f: Fighter in fs:
				faults.append_array(f.ragdoll.faults)
			arena.free()
			arena = null
	cost.sort()
	print("LUTA %d min | lutas %d nocautes %d | golpes %d acertos %s | falhas %d %s | custo p50 %.1f p95 %.1f ms" % [ticks / 7200, fights, kos, thrown, hits, faults.size(), faults.slice(0, 4), cost[cost.size() / 2], cost[int(cost.size() * 0.95)]])
	quit()
