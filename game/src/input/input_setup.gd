## Registra as acoes em codigo (teclado e controle) e le o estado atual.
class_name InputSetup
extends RefCounted

# acao -> [tecla, botao do controle | -1, eixo | -1, valor do eixo]
const ACTIONS := {
	"move_left": [KEY_A, -1, JOY_AXIS_LEFT_X, -1.0],
	"move_right": [KEY_D, -1, JOY_AXIS_LEFT_X, 1.0],
	"move_forward": [KEY_W, -1, JOY_AXIS_LEFT_Y, -1.0],
	"move_back": [KEY_S, -1, JOY_AXIS_LEFT_Y, 1.0],
	"evade_left": [KEY_LEFT, -1, JOY_AXIS_RIGHT_X, -1.0],
	"evade_right": [KEY_RIGHT, -1, JOY_AXIS_RIGHT_X, 1.0],
	"evade_forward": [KEY_UP, -1, JOY_AXIS_RIGHT_Y, -1.0],
	"evade_back": [KEY_DOWN, -1, JOY_AXIS_RIGHT_Y, 1.0],
	"jab": [KEY_J, JOY_BUTTON_X, -1, 0.0],
	"cross": [KEY_I, JOY_BUTTON_Y, -1, 0.0],
	"lead_kick": [KEY_K, JOY_BUTTON_A, -1, 0.0],
	"rear_kick": [KEY_L, JOY_BUTTON_B, -1, 0.0],
	"mod_a": [KEY_SHIFT, JOY_BUTTON_RIGHT_SHOULDER, -1, 0.0],
	"mod_b": [KEY_CTRL, JOY_BUTTON_LEFT_SHOULDER, -1, 0.0],
	"block": [KEY_SPACE, -1, JOY_AXIS_TRIGGER_LEFT, 1.0],
	"grapple": [KEY_E, -1, JOY_AXIS_TRIGGER_RIGHT, 1.0],
}

static func install() -> void:
	for a in ACTIONS:
		if InputMap.has_action(a):
			continue
		InputMap.add_action(a, 0.3)
		var d: Array = ACTIONS[a]
		var k := InputEventKey.new()
		k.physical_keycode = d[0]
		InputMap.action_add_event(a, k)
		if d[1] >= 0:
			var b := InputEventJoypadButton.new()
			b.button_index = d[1]
			b.device = -1
			InputMap.action_add_event(a, b)
		if d[2] >= 0:
			var m := InputEventJoypadMotion.new()
			m.axis = d[2]
			m.axis_value = d[3]
			m.device = -1
			InputMap.action_add_event(a, m)

static func read() -> InputState:
	var s := InputState.new()
	for a in ACTIONS:
		if Input.is_action_pressed(a):
			s.pressed[a] = true
		if Input.is_action_just_pressed(a):
			s.just_pressed[a] = true
	s.move = Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	s.evade = Input.get_vector("evade_left", "evade_right", "evade_back", "evade_forward")
	return s
