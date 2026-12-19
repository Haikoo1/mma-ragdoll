## Grava a posicao de cada segmento e reproduz em camera lenta com bonecos so visuais.
class_name Replay
extends Node3D

signal done

const HZ := 60
const KEEP := 6 * HZ              # guarda os ultimos 6 s
const SPEED := 0.4

var playing := false

var _fighters: Array = []
var _bodies: Array = []
var _log: Array = []              # um Array de Transform3D por quadro
var _ghosts: Array = []
var _at := 0.0
var _tick := 0

func track(fighters: Array) -> void:
	_fighters = fighters
	_bodies.clear()
	_log.clear()
	for f in fighters:
		_bodies.append_array(f.ragdoll.bodies.values())

func frames() -> int:
	return _log.size()

## Onde esta a cena no quadro atual do replay (para a camera).
func focus() -> Vector3:
	if not playing or _log.is_empty():
		return Vector3.ZERO
	var s := Vector3.ZERO
	for t in _log[int(_at)]:
		s += (t as Transform3D).origin
	return s / _log[int(_at)].size()

func play(seconds: float) -> void:
	if playing or _log.size() < 2:
		return
	playing = true
	_at = maxf(_log.size() - seconds * HZ, 0.0)
	for body: Node3D in _bodies:
		var ghost := Node3D.new()
		add_child(ghost)
		for c in body.get_children():
			if c is MeshInstance3D:
				ghost.add_child(c.duplicate())
		_ghosts.append(ghost)
	for f in _fighters:
		f.visible = false
	_apply()

func stop() -> void:
	if not playing:
		return
	playing = false
	for g in _ghosts:
		g.queue_free()
	_ghosts.clear()
	for f in _fighters:
		f.visible = true
	done.emit()

func _apply() -> void:
	var frame: Array = _log[int(_at)]
	for i in _ghosts.size():
		_ghosts[i].global_transform = frame[i]

func _physics_process(dt: float) -> void:
	if _bodies.is_empty():
		return
	if playing:
		_at += dt * HZ * SPEED
		if _at >= _log.size() - 1:
			stop()
		else:
			_apply()
		return
	_tick += 1
	if _tick % 2 == 0:            # fisica a 120, gravacao a 60
		_log.append(_bodies.map(func(b): return b.global_transform))
		if _log.size() > KEEP:
			_log.pop_front()
