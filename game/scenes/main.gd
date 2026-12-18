## Cena inicial do P1: arena, camera e leitura do input na tela.
## Argumento "-- shot" salva uma captura em user://arena.png e fecha.
extends Node3D

var _clock := SimClock.new()
var _mapper := InputMapper.new()
var _label := Label.new()
var _last := ""

func _ready() -> void:
	InputSetup.install()
	add_child(Arena.new())
	var cam := Camera3D.new()
	cam.fov = 50
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 4.2, 9.0), Vector3(0, 0.6, 0))
	_label.position = Vector2(16, 12)
	add_child(_label)
	if "shot" in OS.get_cmdline_user_args():
		_shot()

func _physics_process(_delta: float) -> void:
	_clock.advance()
	var i := _mapper.map(InputSetup.read(), _clock.tick)
	if i.technique != &"":
		_last = "%s (%s)" % [i.technique, ["cabeca", "corpo", "perna"][i.level]]
		_mapper.consume()
	_label.text = "frame %d\nmover %.1f %.1f\ndefesa %s\ngrappling %s\nultimo golpe %s" % [
		_clock.combat_frame(), i.move.x, i.move.y,
		["nenhuma", "bloqueio alto", "bloqueio baixo"][i.defense], i.grapple, _last]

func _shot() -> void:
	for n in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://arena.png")
	print("SHOT ", ProjectSettings.globalize_path("user://arena.png"))
	get_tree().quit()
