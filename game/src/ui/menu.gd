## Menu inicial, carreira e opcoes, montados em codigo.
extends Control

const FIGHT := "res://scenes/main.tscn"
const ATTR_NAMES := {"striking": "Trocacao", "power": "Potencia", "wrestling": "Wrestling", "bjj": "Chao", "cardio": "Gas", "chin": "Queixo"}

## Trocavel nos testes.
var change_scene := func(path: String): get_tree().change_scene_to_file(path)

var _box: VBoxContainer
var _news := ""
var _camp := "cardio"

func _ready() -> void:
	Session.load_settings()
	Session.apply_settings()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.08)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_box = VBoxContainer.new()
	_box.custom_minimum_size = Vector2(520, 0)
	_box.add_theme_constant_override("separation", 6)
	center.add_child(_box)
	if Session.career:        # voltando de uma luta de carreira
		_hub()
	else:
		_home()

func _clear(title: String) -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_label(title, 30)

func _label(text: String, size := 16) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	_box.add_child(l)
	return l

func _button(text: String, action: Callable, parent: Control = null) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	(parent if parent else _box).add_child(b)
	return b

func _row() -> HBoxContainer:
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_child(r)
	return r

func _home() -> void:
	_clear("MMA RAGDOLL")
	_button("Luta rapida", func():
		Session.career = null
		Session.career_fight = false
		change_scene.call(FIGHT))
	_button("Carreira", _career)
	_button("Opcoes", _options)
	_button("Sair", func(): get_tree().quit()).grab_focus.call_deferred()
	(_box.get_child(1) as Button).grab_focus.call_deferred()

func _career() -> void:
	Session.career = Career.load_from(Session.save_path)
	if Session.career:
		_hub()
	else:
		_create()

func _create() -> void:
	_clear("Nova carreira")
	var nome := LineEdit.new()
	nome.text = "Lutador"
	nome.max_length = 24
	_box.add_child(nome)
	var estilo := OptionButton.new()
	for s in Career.STYLE_ATTRS:
		estilo.add_item(s)
	_box.add_child(estilo)
	_button("Comecar", func():
		var n := nome.text.strip_edges()
		Session.career = Career.create(n if n != "" else "Lutador", estilo.get_item_text(estilo.selected), int(Time.get_unix_time_from_system()))
		_news = ""
		_save()
		_hub())
	_button("Voltar", _home)

func _save() -> void:
	if not Session.career.save(Session.save_path):
		_news = "nao consegui salvar a carreira"

func _hub() -> void:
	var c := Session.career
	_clear(c.name)
	_label("%s | %d anos | %dº do ranking | %s\n%d-%d-%d | fama %d | bolsa acumulada %d%s" % [c.style, c.age(), c.rank(), c.org(),
		c.record.w, c.record.l, c.record.d, int(c.fame), int(c.money), "\nlesionado: %d semanas" % c.injury if c.injury > 0 else ""])
	_label("  ".join(Career.ATTRS.map(func(a): return "%s %d" % [ATTR_NAMES[a], int(c.attrs[a])])), 14)
	if not c.history.is_empty():
		var h: Dictionary = c.history[-1]
		_label("ultima: %s contra %s (%s)" % [["derrota", "empate", "vitoria"][h.result + 1], h.opponent, h.method], 14)
	if _news != "":
		_label(_news, 14)
	if c.retired:
		_label("Aposentado.", 22)
		_button("Nova carreira", _create)
	elif c.fight.is_empty():
		_offers()
	else:
		_camp_week()
	_button("Menu", _home)

func _offers() -> void:
	var c := Session.career
	_label("Camp (+8 na noite da luta):", 14)
	var camps := OptionButton.new()
	for k in Career.CAMPS:
		camps.add_item(Career.CAMPS[k])
	camps.selected = Career.CAMPS.keys().find(_camp)
	camps.item_selected.connect(func(i): _camp = Career.CAMPS.keys()[i])
	_box.add_child(camps)
	for o in c.offers():
		var him: Dictionary = c.roster[int(o.opponent)]
		_button("vs %s (%s), nota %d, em %d semanas, bolsa %d" % [him.name, him.style, int(him.rating), o.weeks, int(o.purse)], func():
			c.accept(o, _camp)
			_news = ""
			_save()
			_hub())
	_week_buttons()

func _camp_week() -> void:
	var c := Session.career
	var him := c.opponent()
	_label("Proxima: %s (%s), faltam %d semanas" % [him.name, him.style, c.weeks_left()])
	_label("adversario: " + "  ".join(Career.ATTRS.map(func(a): return "%s %d" % [ATTR_NAMES[a], int(him.attrs[a])])), 14)
	if c.weeks_left() > 0:
		_week_buttons()
		return
	_button("Lutar", func():
		Session.career_fight = true
		change_scene.call(FIGHT)).grab_focus.call_deferred()
	_button("Simular", func():
		var r := c.simulate_fight()
		_news = "%s por %s" % [["derrota", "empate", "vitoria"][r.result + 1], r.method]
		_save()
		_hub())

func _week_buttons() -> void:
	var train := _row()
	for a in ["striking", "power", "wrestling"]:
		_button("Treinar " + ATTR_NAMES[a], _week.bind("treinar:" + a), train)
	train = _row()
	for a in ["bjj", "cardio", "chin"]:
		_button("Treinar " + ATTR_NAMES[a], _week.bind("treinar:" + a), train)
	var other := _row()
	_button("Sparring", _week.bind("sparring"), other)
	_button("Descansar", _week.bind("descansar"), other)
	_button("Midia", _week.bind("midia"), other)

func _week(action: String) -> void:
	_news = "semana: " + Session.career.week(action)
	_save()
	_hub()

func _options() -> void:
	_clear("Opcoes")
	var s := Session.settings
	_label("Volume", 14)
	var vol := HSlider.new()
	vol.max_value = 100.0
	vol.value = s.volume
	vol.value_changed.connect(func(v):
		s.volume = v
		_apply())
	_box.add_child(vol)
	for item in [["fullscreen", "Tela cheia"], ["replay", "Replay"]]:
		_button("%s: %s" % [item[1], "sim" if s[item[0]] else "nao"], func():
			s[item[0]] = not s[item[0]]
			_apply()
			_options())
	_button("Duracao do round: %d s" % int(s.round_time), func():
		s.round_time = {60.0: 120.0, 120.0: 180.0, 180.0: 300.0, 300.0: 60.0}.get(s.round_time, 60.0)
		_apply()
		_options())
	_button("Voltar", _home)

func _apply() -> void:
	Session.apply_settings()
	Session.save_settings()
