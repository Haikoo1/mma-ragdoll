## Para cada golpe e distancia: o que acerta e com quanta forca. -- jab cross
extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await physics_frame
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		Strike.reach_past = float(args[1])
		Strike.ramp_from = float(args[2])
		Strike.ramp_to = float(args[3])
	for tech in [args[0]]:
		var line := "PROBE %s %s:" % [tech, args.slice(1)]
		for dist in [0.55, 0.65, 0.75, 0.85, 0.95, 1.1]:
			var arena := Arena.new()
			root.add_child(arena)
			var sys := CombatSystem.new()
			arena.add_child(sys)
			var a := Fighter.new()
			var b := Fighter.new()
			arena.add_child(a)
			arena.add_child(b)
			a.spawn(Vector3(0, 0, dist / 2.0), 0.0, 2, 5)
			b.spawn(Vector3(0, 0, -dist / 2.0), PI, 4, 3)
			sys.add_pair(a, b)
			b.guard_down = true
			var got := []
			sys.hit.connect(func(i): got.append(i))
			for i in 180:
				await physics_frame
			a.attack(StringName(tech))
			for i in 200:
				await physics_frame
			line += "  [%.2f %s%s]" % [dist, "-" if got.is_empty() else "%s v%.1f J%.0f" % [got[0].body, got[0].speed, got[0].impulse], " CAIU" if a.mode != Fighter.Mode.ACTIVE else ""]
			arena.free()
		print(line)
	quit()
