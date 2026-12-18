## Unica fonte de aleatoriedade da luta. Mesma seed, mesma sequencia (replay).
class_name SimRng
extends RefCounted

var _rng := RandomNumberGenerator.new()

func _init(seed_value: int) -> void:
	_rng.seed = seed_value

func next_float() -> float:
	return _rng.randf()

func get_state() -> int:
	return _rng.state

func set_state(s: int) -> void:
	_rng.state = s
