## Captura o menu e a tela da carreira. Use --screen para escolher o monitor.
extends SceneTree
func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	_run()
func _run() -> void:
	await process_frame
	Session.save_path = "user://shot_career.json"
	DirAccess.remove_absolute(Session.save_path)
	var sheet := Image.create(1152, 324, false, Image.FORMAT_RGB8)
	var m: Control = load("res://src/ui/menu.gd").new()
	root.add_child(m)
	for k in 2:
		if k == 1:
			Session.career = Career.create("Zeca", "boxeador", 3)
			m._hub()
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(576, 324)
		sheet.blit_rect(img, Rect2i(0, 0, 576, 324), Vector2i(576 * k, 0))
	sheet.save_png("user://menu.png")
	DirAccess.remove_absolute(Session.save_path)
	print("SHOT")
	quit()
