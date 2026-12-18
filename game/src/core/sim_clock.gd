## Relogio da simulacao: 120 ticks de fisica por segundo, 60 frames de combate.
class_name SimClock
extends RefCounted

const TICKS_PER_COMBAT_FRAME := 2

var tick := 0

func advance() -> void:
	tick += 1

func combat_frame() -> int:
	return tick / TICKS_PER_COMBAT_FRAME

func is_new_combat_frame() -> bool:
	return tick % TICKS_PER_COMBAT_FRAME == 0
