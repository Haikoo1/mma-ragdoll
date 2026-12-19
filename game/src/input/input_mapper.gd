## InputState -> FighterIntent, com buffer de golpe.
class_name InputMapper
extends RefCounted

const BUFFER_TICKS := 12   # 0,1 s

const STRIKES: Array[StringName] = [&"jab", &"cross", &"lead_kick", &"rear_kick"]
const WITH_MOD_A := {&"jab": &"hook", &"cross": &"uppercut"}

var _buffered: StringName = &""
var _level := FighterIntent.Level.HEAD
var _expires := -1

func map(s: InputState, tick: int) -> FighterIntent:
	var mod_a: bool = s.pressed.get("mod_a", false)
	var mod_b: bool = s.pressed.get("mod_b", false)
	var level := FighterIntent.Level.HEAD
	if mod_b:
		level = FighterIntent.Level.LEG if mod_a else FighterIntent.Level.BODY

	for a in STRIKES:
		if s.just_pressed.get(String(a), false):
			# com os dois modificadores, A so participa da escolha de nivel
			_buffered = WITH_MOD_A.get(a, a) if mod_a and not mod_b else a
			_level = level
			_expires = tick + BUFFER_TICKS
			break
	if tick > _expires:
		_buffered = &""

	var i := FighterIntent.new()
	i.move = s.move.limit_length(1.0)
	i.evade = s.evade.limit_length(1.0)
	i.technique = _buffered
	i.level = _level if _buffered != &"" else level
	var low := s.move.y < -0.5
	if s.pressed.get("block", false):
		i.defense = FighterIntent.Defense.BLOCK_LOW if low else FighterIntent.Defense.BLOCK_HIGH
	if s.pressed.get("grapple", false):
		i.grapple = &"submit" if mod_a else (&"takedown" if low else &"clinch")
	return i

## Chamar quando o golpe do buffer for aceito.
func consume() -> void:
	_buffered = &""
	_expires = -1
