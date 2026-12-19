## A luta na tela: voce (azul) contra a IA. Argumento "-- shot" salva uma captura e fecha.
extends Node3D

const HELP := "WASD anda | J jab | I direto | Shift+J gancho | K/L chutes (Ctrl corpo, Shift+Ctrl perna) | Espaco bloqueia\nE clinch/avancar/defender | S+E queda/levantar | Shift+E finalizar
1 boxeador  2 chutador  3 pressao  4 contra-golpeador  5 wrestler  0 boneco parado | R recomeca | C camera | Esc menu"
const KEYS := {KEY_1: "boxeador", KEY_2: "chutador", KEY_3: "pressao", KEY_4: "contra-golpeador", KEY_5: "wrestler", KEY_0: ""}

static var style := "boxeador"   # adversario; "" = boneco parado. Sobrevive ao recomeco.
const NAMES := {&"jab": "jab", &"cross": "direto", &"hook": "gancho", &"low_kick": "chute baixo", &"mid_kick": "chute medio", &"high_kick": "chute alto"}

var fight: Match
var player: Fighter
var dummy: Fighter

var opponent_style := ""
var _brain: Brain
var _clock := SimClock.new()
var _mapper := InputMapper.new()
var _cam := FightCamera.new()
var _top := Label.new()
var _help := Label.new()
var _banner := Label.new()
var _bars: Array = []            # por lutador: {cabeca, corpo, pernas, explosao}
var _last := ""
var _in_career := false
var _sound := SoundBank.new()
var _replay := Replay.new()
var _replay_tag := Label.new()
var _round_heard := 1
var _was_state := Match.State.FIGHT

func _ready() -> void:
	InputSetup.install()
	add_child(Arena.new())
	add_child(_sound)
	add_child(_replay)
	add_child(_cam)
	_build_hud()
	await get_tree().physics_frame   # ver ActiveRagdoll.build
	fight = Match.new()
	fight.round_time = Session.settings.round_time
	add_child(fight)
	opponent_style = style
	player = fight.a
	dummy = fight.b
	FighterSkin.dress(player, FighterSkin.LOOKS[0])
	FighterSkin.dress(dummy, FighterSkin.LOOKS[1])
	if Session.career_fight and Session.career:
		_in_career = true
		opponent_style = Session.career.opponent().style
		player.set_attributes(Session.career.fight_attrs())
		dummy.set_attributes(Session.career.opponent().attrs)
	_replay.track([player, dummy])
	fight.finished.connect(_on_finished)
	_sound.play("bell")
	fight.combat.hit.connect(_on_hit)
	fight.combat.grappling.takedown.connect(func(f):
		_last = "queda de %s" % ("voce" if f == player else "adversario")
		_sound.play("fall")
		_sound.hit("cheer", 12.0))
	if "shot" in OS.get_cmdline_user_args():
		_shot()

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
	_replay_tag.text = "REPLAY  (Enter pula)"
	_replay_tag.visible = false
	for l in [_top, _help, _banner, _replay_tag]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		root.add_child(l)
	_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 12)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	_banner.add_theme_font_size_override("font_size", 34)
	_help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 8)
	_help.text = HELP
	_replay_tag.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 90)
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN   # a segunda linha cresce para cima
	_help.offset_top = _help.offset_bottom - 52.0

## Luta de carreira: grava o resultado na hora em que acaba.
func _record(winner: Fighter, method: String) -> void:
	if not (Session.career_fight and Session.career):
		return
	Session.career_fight = false
	Session.career.apply_result(0 if winner == null else (1 if winner == player else -1), method)
	Session.career.save(Session.save_path)

func _leave() -> void:
	Session.career_fight = false   # sair no meio deixa a luta marcada na carreira
	if not _in_career:
		Session.career = null
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

## Nocaute e finalizacao ganham replay em camera lenta.
func _on_finished(winner: Fighter, method: String) -> void:
	_sound.play("bell")
	_sound.hit("cheer", 60.0)
	_record(winner, method)
	if method == "decisao" or winner == null or not Session.settings.replay:
		return
	await get_tree().create_timer(1.8, true, true).timeout
	if is_inside_tree():
		_replay.play(4.0)

func _on_hit(info: Dictionary) -> void:
	_last = "%s em %s" % [NAMES[info.technique], {"head": "cabeca", "body": "corpo", "arm": "braco (bloqueado)"}.get(info.region, "perna")]
	var leg: bool = Techniques.DATA[info.technique].limb == "leg"
	_sound.hit("block" if info.region == "arm" else ("kick" if leg else "punch"), info.damage)
	_cam.shake = minf(info.damage / 40.0, 1.0)

func _physics_process(delta: float) -> void:
	if fight == null:
		return
	_clock.advance()
	var i := _mapper.map(InputSetup.read(), _clock.tick)
	player.intent = i
	# o golpe fica no buffer do mapper ate o lutador aceitar ou o prazo vencer
	if i.technique != &"" and player.attack(Techniques.from_input(i.technique, i.level), i.level, "l" if i.technique == &"lead_kick" else ""):
		_mapper.consume()
	if opponent_style != "":
		if _brain == null:
			_brain = Brain.new(opponent_style, Time.get_ticks_usec())
		_brain.think(dummy, player, delta)
	if fight.state == Match.State.FIGHT and (fight.round_number != _round_heard or _was_state == Match.State.REST):
		_round_heard = fight.round_number
		_sound.play("bell")
	elif fight.state == Match.State.REST and _was_state == Match.State.FIGHT:
		_sound.play("bell", -3.0)
	_was_state = fight.state
	if _replay.playing:
		var at := _replay.focus()
		_cam.follow(at + Vector3(0, 0, 0.5), at - Vector3(0, 0, 0.5), delta, true)
	else:
		_cam.follow(player.ragdoll.com(), dummy.ragdoll.com(), delta, fight.combat.ground.state != Ground.State.NONE)
	_replay_tag.visible = _replay.playing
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
		opponent_style if opponent_style != "" else "boneco parado", _grapple_text() if _grapple_text() != "" else _last]
	match fight.state:
		Match.State.FIGHT:
			_banner.text = ""
		Match.State.REST:
			_banner.text = "intervalo"
		Match.State.OVER:
			var who := "empate" if fight.winner == null else ("voce venceu" if fight.winner == player else "voce perdeu")
			var cards := ", ".join(fight.cards.map(func(c): return "%d-%d" % [c[0], c[1]]))
			_banner.text = "%s por %s\n%s\n%s" % [who, fight.method, cards, "Esc volta para a carreira" if _in_career else "R recomeca | Esc menu"]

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
	if key == KEY_C:
		_last = "camera: %s" % _cam.cycle()
	elif key == KEY_ENTER and _replay.playing:
		_replay.stop()
	elif key == KEY_ESCAPE:
		_leave()
	elif _in_career:
		return   # luta de carreira nao recomeca nem troca de adversario
	elif KEYS.has(key):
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
