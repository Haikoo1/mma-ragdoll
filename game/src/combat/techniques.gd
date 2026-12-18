## Os 6 golpes da primeira fatia. Frames a 60 Hz; mass = massa efetiva em kg (COMBAT_DESIGN).
## Guarda ortodoxa: esquerda na frente.
class_name Techniques
extends RefCounted

const DATA := {
	&"jab": {"startup": 9, "active": 3, "recovery": 12, "cost": 3.0, "mass": 2.5, "limb": "arm", "side": "l", "level": 0, "range": 0.85},
	&"cross": {"startup": 13, "active": 4, "recovery": 18, "cost": 6.0, "mass": 4.5, "limb": "arm", "side": "r", "level": 0, "range": 0.95},
	&"hook": {"startup": 15, "active": 4, "recovery": 20, "cost": 7.0, "mass": 4.5, "limb": "arm", "side": "l", "level": 0, "range": 0.95},
	&"low_kick": {"startup": 18, "active": 5, "recovery": 24, "cost": 8.0, "mass": 7.0, "limb": "leg", "side": "r", "level": 2, "range": 0.9},
	&"mid_kick": {"startup": 22, "active": 5, "recovery": 28, "cost": 11.0, "mass": 9.0, "limb": "leg", "side": "r", "level": 1, "range": 0.85},
	&"high_kick": {"startup": 26, "active": 5, "recovery": 34, "cost": 13.0, "mass": 9.0, "limb": "leg", "side": "r", "level": 0, "range": 0.9},
}

## Botao (InputMapper) + nivel -> golpe. Uppercut fica para depois: sai como gancho.
static func from_input(button: StringName, level: int) -> StringName:
	match button:
		&"jab", &"cross", &"hook":
			return button
		&"uppercut":
			return &"hook"
		&"lead_kick", &"rear_kick":
			return [&"high_kick", &"mid_kick", &"low_kick"][level]
	return &""
