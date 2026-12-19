## Posicoes de chao. Referencial G: origem no chao sob o quadril de quem esta embaixo,
## +Z para o lado da cabeca dele. Cada lado: pelve (em G) e pose das juntas.
class_name GroundPoses
extends RefCounted

enum Pos { GUARD, HALF, SIDE, MOUNT, BACK }

const NAMES := {Pos.GUARD: "guarda", Pos.HALF: "meia-guarda", Pos.SIDE: "lateral", Pos.MOUNT: "montada", Pos.BACK: "costas"}

## [pelve, yaw, inclinacao para frente em graus]; -90 = deitado de costas, cabeca em +Z
static func _frame(at: Vector3, yaw: float, lean: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(-lean)), at)

static func _legs(p: Dictionary, hip: float, spread: float, knee: float) -> void:
	p["thigh_r"] = PoseLibrary.q(hip, spread)
	p["thigh_l"] = PoseLibrary.q(hip, -spread)
	p["shin_r"] = PoseLibrary.q(-knee)
	p["shin_l"] = PoseLibrary.q(-knee)

static func layout(pos: Pos) -> Dictionary:
	var top := PoseLibrary.guard()
	var bot := PoseLibrary.guard()
	bot["head"] = PoseLibrary.q(-20, 0, 0, "up")
	var back_down := Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.13, 0))
	match pos:
		Pos.GUARD:
			_legs(bot, 95.0, 30.0, 80.0)
			_legs(top, 70.0, 22.0, 125.0)
			return {"bottom": [back_down, bot], "top": [_frame(Vector3(0, 0.38, -0.42), PI, 25.0), top]}
		Pos.HALF:
			_legs(bot, 60.0, 14.0, 90.0)
			_legs(top, 60.0, 25.0, 115.0)
			return {"bottom": [back_down, bot], "top": [_frame(Vector3(0.18, 0.40, -0.25), PI, 45.0), top]}
		Pos.SIDE:
			_legs(bot, 40.0, 6.0, 70.0)
			_legs(top, 55.0, 20.0, 100.0)
			return {"bottom": [back_down, bot], "top": [_frame(Vector3(0.62, 0.42, 0.30), PI / 2.0, 62.0), top]}
		Pos.MOUNT:
			_legs(bot, 45.0, 4.0, 90.0)
			_legs(top, 45.0, 34.0, 130.0)
			return {"bottom": [back_down, bot], "top": [_frame(Vector3(0, 0.45, 0.08), PI, 12.0), top]}
		_:
			_legs(bot, 110.0, 16.0, 30.0)
			_legs(top, 112.0, 36.0, 35.0)
			return {"bottom": [_frame(Vector3(0, 0.16, 0), PI, -15.0), bot], "top": [_frame(Vector3(0, 0.20, -0.30), PI, -5.0), top]}
