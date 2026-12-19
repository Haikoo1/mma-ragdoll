extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await physics_frame
	var apart: bool = "apart" in OS.get_cmdline_user_args()
	for p in GroundPoses.Pos.values():
		var arena := Arena.new()
		root.add_child(arena)
		var f: Array = []
		for i in 2:
			var x := Fighter.new()
			arena.add_child(x)
			x.spawn(Vector3(0, 0, 0.5 - i), PI * i, 2 if i == 0 else 4, 5 if i == 0 else 3)
			f.append(x)
		if apart:
			f[0].ragdoll.bodies.values().map(func(b): b.collision_mask = 1)
			f[1].ragdoll.bodies.values().map(func(b): b.collision_mask = 1)
		for i in 30:
			await physics_frame
		var lay := GroundPoses.layout(p)
		for i in 2:
			var side: Array = lay["bottom" if i == 0 else "top"]
			f[i].ground_root = side[0]
			f[i].ground_pose = side[1]
			f[i].set_mode(Fighter.Mode.GROUND)
		for i in 480:
			await physics_frame
		var out := "%s" % GroundPoses.NAMES[p]
		for i in 2:
			var r: ActiveRagdoll = f[i].ragdoll
			var want: Vector3 = f[i].ground_root.origin
			var v := 0.0
			for b in r.bodies.values():
				v = maxf(v, b.linear_velocity.length())
			out += " | %s err=%.2f head=%.2f vmax=%.2f faults=%d" % ["baixo" if i == 0 else "cima", r.bodies.pelvis.global_position.distance_to(want), r.bodies.head.global_position.y, v, r.faults.size()]
		print("P ", out)
		arena.free()
	quit()
