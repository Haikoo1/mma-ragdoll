## Captura as cinco posicoes de chao numa imagem so (precisa de janela).
extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await physics_frame
	var sheet := Image.create(1200, 800, false, Image.FORMAT_RGB8)
	var cam := Camera3D.new()
	cam.fov = 42
	root.add_child(cam)
	for p in GroundPoses.Pos.values():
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
		m.combat.ground.begin(m.a, m.b, p)
		for i in 240:
			await physics_frame
		var mid := (m.a.ragdoll.com() + m.b.ragdoll.com()) * 0.5
		cam.look_at_from_position(mid + Vector3(2.4, 1.1, 0.6), mid)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(400, 400 * img.get_height() / img.get_width())
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((p % 3) * 400, (p / 3) * 400))
		arena.free()
	sheet.save_png("user://ground.png")
	print("SHOT ", ProjectSettings.globalize_path("user://ground.png"))
	quit()
