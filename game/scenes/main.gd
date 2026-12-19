## A luta na tela: voce (azul) contra a IA. Argumento "-- shot" salva uma captura e fecha.
extends Node3D

const HELP := "WASD anda | J jab | I direto | Shift+J gancho | K/L chutes (Ctrl corpo, Shift+Ctrl perna) | Espaco bloqueia | E clinch/avancar/defender | S+E queda/levantar | Shift+E finalizar
1 boxeador  2 chutador  3 pressao  4 contra-golpeador  5 wrestler  0 boneco parado | R recomeca"
const KEYS := {KEY_1: "boxeador", KEY_2: "chutador", KEY_3: "pressao", KEY_4: "contra-golpeador", KEY_5: "wrestler", KEY_0: ""}

static var style := "boxeador"   # adversario; "" = boneco parado. Sobrevive ao recomeco.
const NAMES := {&"jab": "jab", &"cross": "direto", &"hook": "gancho", &"low_kick": "chute baixo", &"mid_kick": "chute medio", &"high_kick": "chute alto"}

var fight: Match
var player: Fighter
var dummy: Fighter

var _brain: Brain
var _clock := SimClock.new()
var _mapper := InputMapper.new()
var _cam := Camera3D.new()
var _top := Label.new()
var _help := Label.new()
var _banner := Label.new()
var _bars: Array = []            # por lutador: {cabeca, corpo, pernas, explosao}
var _last := ""

func _ready() -> void:
	InputSetup.install()
	add_child(Arena.new())
	_cam.fov = 50
	add_child(_cam)
	_cam.look_at_from_position(Vector3(3.6, 2.1, 1.2), Vector3(0, 0.9, 0))
	_build_hud()
	await get_tree().physics_frame   # ver ActiveRagdoll.build
	fight = Match.new()
	add_child(fight)
	player = fight.a
	dummy = fight.b
	_tint(player, Color(0.25, 0.45, 0.9))
	_tint(dummy, Color(0.85, 0.3, 0.25))
	fight.combat.hit.connect(_on_hit)
	fight.combat.grappling.takedown.connect(func(f): _last = "queda de %s" % ("voce" if f == player else "adversario"))
	if "shot" in OS.get_cmdline_user_args():
		_shot()

func _tint(f: Fighter, color: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	for body in f.ragdoll.bodies.values():
		for child in body.get_children():
			if child is MeshInstance3D:
				child.material_override = mat

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	for side in 2:
		var box := VBoxContainer.new()
		box.custom_minimum_size = Vector2(240, 0)
		box.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT if side == 0 else Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
		root.add_child(box)
		var title := Label.new()
		title.text = "VOCE" if side == 0 else "ADVERSARIO"
		box.add_child(title)
		var bars := {}
		for n in ["cabeca", "corpo", "pernas", "explosao"]:
			var row := HBoxContainer.new()
			var label := Label.new()
			label.text = n
			label.custom_minimum_size = Vector2(70, 0)
			var bar := ProgressBar.new()
			bar.custom_minimum_size = Vector2(160, 14)
			bar.show_percentage = false
			row.add_child(label)
			row.add_child(bar)
			box.add_child(row)
			bars[n] = bar
		_bars.append(bars)
	for l in [_top, _help, _banner]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		root.add_child(l)
	_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 12)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	_banner.add_theme_font_size_override("font_size", 34)
	_help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 8)
	_help.text = HELP
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN   # a segunda linha cresce para cima
	_help.offset_top = _help.offset_bottom - 52.0

func _on_hit(info: Dictionary) -> void:
	_last = "%s em %s" % [NAMES[info.technique], {"head": "cabeca", "body": "corpo", "arm": "braco (bloqueado)"}.get(info.region, "perna")]

func _physics_process(delta: float) -> void:
	if fight == null:
		return
	_clock.advance()
	var i := _mapper.map(InputSetup.read(), _clock.tick)
	player.intent = i
	# o golpe fica no buffer do mapper ate o lutador aceitar ou o prazo vencer
	if i.technique != &"" and player.attack(Techniques.from_input(i.technique, i.level), i.level, "l" if i.technique == &"lead_kick" else ""):
		_mapper.consume()
	if style != "":
		if _brain == null:
			_brain = Brain.new(style, Time.get_ticks_usec())
		_brain.think(dummy, player, delta)
	var mid := (player.ragdoll.com() + dummy.ragdoll.com()) * 0.5
	_cam.look_at_from_position(mid + Vector3(3.6, 1.2, 1.2), mid)
	_update_hud()

func _update_hud() -> void:
	var fighters := [player, dummy]
	for k in 2:
		var f: Fighter = fighters[k]
		_bars[k].cabeca.value = 100.0 - f.damage.trauma
		_bars[k].corpo.value = 100.0 - f.damage.body
		_bars[k].pernas.value = 100.0 - maxf(f.damage.legs.l, f.damage.legs.r) / 3.0
		_bars[k].explosao.value = f.stamina.burst
	var resting := fight.state == Match.State.REST
	var left := maxf((fight.rest_time if resting else fight.round_time) - fight.clock, 0.0)
	_top.text = "%s %d/%d   %d:%02d\n%s\n%s" % ["proximo round" if resting else "round", fight.round_number + (1 if resting else 0), fight.rounds, int(left) / 60, int(left) % 60,
		style if style != "" else "boneco parado", _grapple_text() if _grapple_text() != "" else _last]
	match fight.state:
		Match.State.FIGHT:
			_banner.text = ""
		Match.State.REST:
			_banner.text = "intervalo"
		Match.State.OVER:
			var who := "empate" if fight.winner == null else ("voce venceu" if fight.winner == player else "voce perdeu")
			var cards := ", ".join(fight.cards.map(func(c): return "%d-%d" % [c[0], c[1]]))
			_banner.text = "%s por %s\n%s\nR recomeca" % [who, fight.method, cards]

func _grapple_text() -> String:
	var g := fight.combat.grappling
	var chao := fight.combat.ground
	if chao.state != Ground.State.NONE:
		var lugar := "%s %s" % [GroundPoses.NAMES[chao.pos], "por cima" if chao.top == player else "por baixo"]
		if chao.state == Ground.State.SUB:
			return "%s: %s %d%%  %s" % [lugar, chao.submission, int(chao.progress * 100.0), "" if chao.actor == player else "aperte E!"]
		if chao.state != Ground.State.HOLD and chao.actor != player:
			return "%s: aperte E para defender" % lugar
		var sobe := ", S+E levanta" if chao.top == player or chao.pos in [GroundPoses.Pos.GUARD, GroundPoses.Pos.HALF] else ""
		return "%s: E %s%s%s%s" % [lugar, "avanca" if chao.top == player else "escapa", ", J/I soco" if chao.top == player else ", Espaco defende", sobe, ", Shift+E finaliza" if (Ground.SUBS_TOP if chao.top == player else Ground.SUBS_BOTTOM).has(chao.pos) else ""]
	if g.state != Grappling.State.CLINCH:
		return ""
	var onde := " na grade" if g.against_cage() else ""
	if g.holder == player:
		return "clinch%s: I soco, S solta, S+E queda" % onde
	return "agarrado%s: aperte E  %d%%" % [onde, int(g.escape * 100.0)]

func _unhandled_key_input(event: InputEvent) -> void:
	if fight == null or not event.pressed or event.echo:
		return
	var key := (event as InputEventKey).physical_keycode
	if KEYS.has(key):
		style = KEYS[key]
		get_tree().reload_current_scene()
	elif key == KEY_R:
		get_tree().reload_current_scene()

func _shot() -> void:
	for n in 360:
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://arena.png")
	print("SHOT ", ProjectSettings.globalize_path("user://arena.png"), " fps ", Engine.get_frames_per_second())
	get_tree().quit()
