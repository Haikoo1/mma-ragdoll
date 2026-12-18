## Arena com o jogador e um boneco parado.
## WASD/analogico anda. F1 empurra o jogador, F2 empurra o boneco, F3 nocauteia o boneco, R reinicia.
## Argumento "-- shot" salva uma captura em user://arena.png e fecha.
extends Node3D

var player: Fighter
var dummy: Fighter

var _clock := SimClock.new()
var _mapper := InputMapper.new()
var _cam := Camera3D.new()
var _label := Label.new()
var _last := ""

func _ready() -> void:
	InputSetup.install()
	add_child(Arena.new())
	_cam.fov = 50
	add_child(_cam)
	_cam.look_at_from_position(Vector3(3.6, 2.1, 1.2), Vector3(0, 0.9, 0))
	_label.position = Vector2(16, 12)
	add_child(_label)
	await get_tree().physics_frame   # ver ActiveRagdoll.build
	player = _spawn(Vector3(0, 0, 1.2), 0.0, 2, 5)
	dummy = _spawn(Vector3(0, 0, -1.2), PI, 4, 3)
	player.look_at_target = dummy.ragdoll.bodies["pelvis"]
	dummy.look_at_target = player.ragdoll.bodies["pelvis"]
	if "shot" in OS.get_cmdline_user_args():
		_shot()

func _spawn(pos: Vector3, yaw: float, layer: int, mask: int) -> Fighter:
	var f := Fighter.new()
	add_child(f)
	f.spawn(pos, yaw, layer, mask)
	return f

func _physics_process(_delta: float) -> void:
	if player == null:
		return
	_clock.advance()
	var i := _mapper.map(InputSetup.read(), _clock.tick)
	player.intent = i
	if i.technique != &"":
		_last = "%s (%s)" % [i.technique, ["cabeca", "corpo", "perna"][i.level]]
		_mapper.consume()
	var mid := (player.ragdoll.com() + dummy.ragdoll.com()) * 0.5
	_cam.look_at_from_position(mid + Vector3(3.6, 1.2, 1.2), mid)
	_label.text = "jogador: %s\nboneco: %s\nultimo golpe (ainda sem efeito): %s\n\nWASD anda | F1 empurra voce | F2 empurra o boneco | F3 nocaute | R reinicia" % [
		Fighter.Mode.keys()[player.mode], Fighter.Mode.keys()[dummy.mode], _last]

func _unhandled_key_input(event: InputEvent) -> void:
	if player == null or not event.pressed or event.echo:
		return
	match (event as InputEventKey).physical_keycode:
		KEY_F1:
			player.push((player.ragdoll.com() - dummy.ragdoll.com()).normalized() * 40.0)
		KEY_F2:
			dummy.push((dummy.ragdoll.com() - player.ragdoll.com()).normalized() * 200.0)
		KEY_F3:
			dummy.knock_out()
		KEY_R:
			get_tree().reload_current_scene()

func _shot() -> void:
	for n in 180:
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://arena.png")
	print("SHOT ", ProjectSettings.globalize_path("user://arena.png"))
	get_tree().quit()
