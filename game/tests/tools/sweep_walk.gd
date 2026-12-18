## Varredura de locomocao: godot --headless --fixed-fps 120 --path game -s res://tests/tools/sweep_walk.gd -- "walk_speed=0.3 step_time=0.25"
extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await physics_frame
	var args := OS.get_cmdline_user_args()
	var cfg := args[0] if args.size() > 0 else ""
	var line := "CFG [%s]" % cfg
	for dir in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:
		var a := Arena.new()
		root.add_child(a)
		var f := Fighter.new()
		a.add_child(f)
		for kv in cfg.split(" ", false):
			f.set(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
		f.spawn(Vector3.ZERO, 0.0, 2, 5)
		for i in 240:
			await physics_frame
		var from := f.ragdoll.com()
		var fell := false
		var vmax := 0.0
		f.intent.move = dir
		var d3 := 0.0
		for i in 960:
			if i == 360:
				d3 = (f.ragdoll.com() - from).dot(Vector3(dir.x, 0, -dir.y))
			if i == 720:
				f.intent.move = Vector2.ZERO
			await physics_frame
			vmax = maxf(vmax, Vector2(f.ragdoll.com_velocity().x, f.ragdoll.com_velocity().z).length())
			fell = fell or f.mode == Fighter.Mode.FALL
		var d := (f.ragdoll.com() - from).dot(Vector3(dir.x, 0, -dir.y))
		line += " | %s d3=%.2f d=%.2f vmax=%.2f %s" % [dir, d3, d, vmax, "CAIU" if fell else "ok"]
		a.free()
	for p in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
		var a := Arena.new()
		root.add_child(a)
		var f := Fighter.new()
		a.add_child(f)
		for kv in cfg.split(" ", false):
			f.set(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
		f.spawn(Vector3.ZERO, 0.0, 2, 5)
		for i in 240:
			await physics_frame
		f.ragdoll.reset_stats()
		f.push(p * 40.0)
		for i in 360:
			await physics_frame
		line += " | push%d,%d %s %.0f" % [p.x, p.z, "ok" if f.mode == Fighter.Mode.ACTIVE else "CAIU", f.ragdoll.max_tilt]
		a.free()
	print(line)
	quit()
