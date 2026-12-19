## Folha de capturas do chao: finalizacoes e o meio de duas transicoes.
## Precisa de janela: use --screen para escolher o monitor.
extends SceneTree
func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	_run()
func _run() -> void:
	await physics_frame
	var P := GroundPoses.Pos
	# [posicao, quem age (0 cima, 1 baixo), intencao, ticks ate a foto]
	var shots := [[P.MOUNT, 0, &"submit", 200], [P.BACK, 0, &"submit", 200], [P.GUARD, 1, &"submit", 200],
		[P.HALF, 1, &"submit", 200], [P.HALF, 0, &"clinch", 66], [P.GUARD, 1, &"clinch", 66]]
	var sheet := Image.create(1200, 450, false, Image.FORMAT_RGB8)
	var cam := Camera3D.new()
	cam.fov = 40
	root.add_child(cam)
	for k in shots.size():
		var s: Array = shots[k]
		var arena := Arena.new()
		root.add_child(arena)
		var m := Match.new()
		arena.add_child(m)
		for i in 30:
			await physics_frame
		for f in [[m.a, Color(0.25, 0.45, 0.9)], [m.b, Color(0.85, 0.3, 0.25)]]:
			var mat := StandardMaterial3D.new()
			mat.albedo_color = f[1]
			for body in f[0].ragdoll.bodies.values():
				for c in body.get_children():
					if c is MeshInstance3D:
						c.material_override = mat
		m.a.reset(Vector3(0, 0, 0.4), 0.0)
		m.b.reset(Vector3(0, 0, -0.4), PI)
		for i in 30:
			await physics_frame
		m.combat.ground.begin(m.a, m.b, s[0])
		for i in 200:
			await physics_frame
		var who: Fighter = m.a if s[1] == 0 else m.b
		who.intent.grapple = s[2]
		for i in 3:
			await physics_frame
		who.intent.grapple = &""
		for i in s[3]:
			await physics_frame
		var mid := (m.a.ragdoll.com() + m.b.ragdoll.com()) * 0.5
		cam.look_at_from_position(mid + Vector3(2.1, 1.0, 0.5), mid)
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(400, 225)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((k % 3) * 400, (k / 3) * 225))
		arena.free()
	sheet.save_png("user://ground.png")
	print("SHOT ", ProjectSettings.globalize_path("user://ground.png"))
	quit()
