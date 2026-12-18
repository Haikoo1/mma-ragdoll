## Arena com o jogador e um boneco de treino.
## Argumento "-- shot" salva uma captura em user://arena.png e fecha.
extends Node3D

const HELP := "WASD anda | J jab | I direto | Shift+J gancho | K/L chutes (Ctrl: corpo, Shift+Ctrl: perna)
Espaco bloqueia (para tras: baixo) | F1 empurra voce | F2 empurra o boneco | F3 nocaute | F4 boneco ataca | R reinicia"

var player: Fighter
var dummy: Fighter
var dummy_attacks := false

var _clock := SimClock.new()
var _mapper := InputMapper.new()
var _rng := SimRng.new(1)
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
	player = _spawn(Vector3(0, 0, 0.45), 0.0, 2, 5)
	dummy = _spawn(Vector3(0, 0, -0.45), PI, 4, 3)
	player.look_at_target = dummy.ragdoll.bodies["pelvis"]
	dummy.look_at_target = player.ragdoll.bodies["pelvis"]
	var combat := CombatSystem.new()
	add_child(combat)
	combat.add_pair(player, dummy)
	combat.hit.connect(_on_hit)
	if "shot" in OS.get_cmdline_user_args():
		_shot()

func _spawn(pos: Vector3, yaw: float, layer: int, mask: int) -> Fighter:
	var f := Fighter.new()
	add_child(f)
	f.spawn(pos, yaw, layer, mask)
	return f

func _on_hit(info: Dictionary) -> void:
	_last = "%s em %s: %.1f Ns, dano %.0f" % [info.technique, info.body, info.impulse, info.damage]
	print(_last)

func _physics_process(_delta: float) -> void:
	if player == null:
		return
	_clock.advance()
	var i := _mapper.map(InputSetup.read(), _clock.tick)
	player.intent = i
	# o golpe fica no buffer do mapper ate o lutador aceitar ou o prazo vencer
	if i.technique != &"" and player.attack(Techniques.from_input(i.technique, i.level), i.level, "l" if i.technique == &"lead_kick" else ""):
		_mapper.consume()
	if dummy_attacks and _clock.tick % 150 == 0 and player.mode == Fighter.Mode.ACTIVE:
		var names := Techniques.DATA.keys()
		dummy.attack(names[int(_rng.next_float() * names.size()) % names.size()])
	var mid := (player.ragdoll.com() + dummy.ragdoll.com()) * 0.5
	_cam.look_at_from_position(mid + Vector3(3.6, 1.2, 1.2), mid)
	_label.text = "%s\n%s\nultimo acerto: %s\n\n%s" % [_status("voce", player), _status("boneco", dummy), _last, HELP]

func _status(who: String, f: Fighter) -> String:
	return "%s: %s | explosao %.0f folego %.0f | trauma %.0f corpo %.0f pernas %.0f/%.0f" % [who, Fighter.Mode.keys()[f.mode],
		f.stamina.burst, f.stamina.gas, f.damage.trauma, f.damage.body, f.damage.legs.l, f.damage.legs.r]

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
		KEY_F4:
			dummy_attacks = not dummy_attacks
		KEY_R:
			get_tree().reload_current_scene()

func _shot() -> void:
	for n in 180:
		await get_tree().physics_frame
	player.attack(&"cross")
	for n in 14:
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://arena.png")
	print("SHOT ", ProjectSettings.globalize_path("user://arena.png"), " fps ", Engine.get_frames_per_second())
	get_tree().quit()
