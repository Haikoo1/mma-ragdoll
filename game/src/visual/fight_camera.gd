## Camera de transmissao: de lado em relacao aos dois, suave. C alterna os angulos.
class_name FightCamera
extends Camera3D

const MODES := ["transmissao", "de perto", "do alto"]

var mode := 0
var shake := 0.0

var _look := Vector3(0, 0.9, 0)
var _side := Vector3.RIGHT

func _ready() -> void:
	fov = 46
	position = Vector3(3.8, 2.0, 1.0)

func cycle() -> String:
	mode = (mode + 1) % MODES.size()
	return MODES[mode]

func follow(a: Vector3, b: Vector3, dt: float, low := false) -> void:
	var mid := (a + b) * 0.5
	var axis := Vector3(b.x - a.x, 0, b.z - a.z)
	if axis.length() > 0.3:
		var side := axis.normalized().cross(Vector3.UP)
		if side.dot(_side) < 0.0:   # nunca pula para o outro lado
			side = -side
		_side = _side.slerp(side, minf(dt * 1.2, 1.0)).normalized()
	var spread := clampf(axis.length(), 0.6, 4.0)
	var dist: float = [2.5 + spread * 0.8, 1.7 + spread * 0.6, 2.2 + spread * 0.5][mode]
	var height: float = [1.0, 0.45, 2.8][mode]
	if low:                          # luta no chao: chega perto e olha mais de cima
		dist *= 0.78
		height += 0.35
	var want := mid + _side * dist + Vector3(0, height, 0)
	# fica dentro da grade
	var flat := Vector2(want.x, want.z).limit_length(Arena.RADIUS - 0.35)
	want = Vector3(flat.x, want.y, flat.y)
	position = position.lerp(want, minf(dt * 3.0, 1.0))
	_look = _look.lerp(mid, minf(dt * 6.0, 1.0))
	shake = maxf(shake - dt * 3.0, 0.0)
	var jitter := Vector3(sin(Time.get_ticks_msec() * 0.09), cos(Time.get_ticks_msec() * 0.13), 0) * shake * 0.04
	if position.distance_to(_look) > 0.1:
		look_at(_look + jitter)
