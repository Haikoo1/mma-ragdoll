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

## Pose de cada finalizacao. progress 0..1 aperta; t anima quem se debate.
static func submission(name: String, progress: float, t: float) -> Dictionary:
	var lay := layout(Pos.BACK if name == "mata-leao" else (Pos.MOUNT if name == "armlock" else (Pos.GUARD if name == "triangulo" else Pos.HALF)))
	var top: Array = lay.top
	var bot: Array = lay.bottom
	var kick := sin(t * 9.0) * 16.0 * progress      # quem esta preso se debate
	match name:
		"armlock":
			# atacante deita atravessado, pernas sobre o peito, puxa o braco esticado
			var p: Dictionary = top[1]
			_legs(p, 38.0, 9.0, 25.0 - 15.0 * progress)
			p["abdomen"] = PoseLibrary.q(8.0 * progress, 0, 0, "up")
			top = [_frame(Vector3(0.34, 0.17 + 0.06 * progress, 0.42), PI / 2.0, -72.0 - 14.0 * progress), p]
			var d: Dictionary = bot[1]
			d["uarm_r"] = PoseLibrary.q(95, 8)
			d["farm_r"] = PoseLibrary.q(8)
			_legs(d, 60.0 + kick, 8.0, 100.0 - kick)
		"mata-leao":
			var p: Dictionary = top[1]
			top = [_frame(Vector3(0, 0.22, -0.23), PI, 8.0 + 6.0 * progress), p]
			var d: Dictionary = bot[1]
			d["head"] = PoseLibrary.q(18.0 * progress, 0, 0, "up")
			d["uarm_r"] = PoseLibrary.q(70)
			d["uarm_l"] = PoseLibrary.q(70)
			d["farm_r"] = PoseLibrary.q(135)
			d["farm_l"] = PoseLibrary.q(135)
			_legs(d, 110.0 + kick, 16.0, 30.0 + kick)
		"triangulo":
			# quem esta embaixo sobe o quadril e fecha as pernas na cabeca e no braco
			var d: Dictionary = bot[1]
			d["thigh_r"] = PoseLibrary.q(128.0 + 8.0 * progress, 12.0)
			d["thigh_l"] = PoseLibrary.q(140.0 + 8.0 * progress, -6.0)
			d["shin_r"] = PoseLibrary.q(-95.0 - 20.0 * progress)
			d["shin_l"] = PoseLibrary.q(-60.0 - 30.0 * progress)
			bot = [Transform3D(Basis(Vector3.RIGHT, PI / 2.0 + 0.35), Vector3(0, 0.26 + 0.08 * progress, -0.02)), d]
			var p: Dictionary = top[1]
			p["head"] = PoseLibrary.q(-30, 0, 0, "up")
			top = [_frame(Vector3(0, 0.34, -0.34), PI, 55.0 + 10.0 * progress), p]
			_legs(p, 80.0 + kick * 0.5, 24.0, 125.0)
		"guilhotina":
			var p: Dictionary = top[1]
			p["head"] = PoseLibrary.q(-35, 0, 0, "up")
			p["abdomen"] = PoseLibrary.q(-15, 0, 0, "up")
			top = [_frame(Vector3(0.14, 0.36, -0.30), PI, 68.0 + 8.0 * progress), p]
			_legs(p, 75.0 + kick, 25.0, 110.0 - kick)
			var d: Dictionary = bot[1]
			d["abdomen"] = PoseLibrary.q(-20.0 * progress, 0, 0, "up")
	return {"top": top, "bottom": bot}

## Meio do caminho de uma transicao: o quadril sobe e as pernas abrem para passar por cima.
## u 0..1; devolve quanto levantar a pelve e abrir as pernas.
static func arc(u: float, sweep: bool, upper: bool) -> Vector2:
	var s := sin(u * PI)
	if sweep:                        # quem raspa rola por baixo, quem cai passa por cima
		return Vector2(s * (0.38 if upper else 0.12), s * 24.0)
	return Vector2(s * (0.22 if upper else 0.08), s * (20.0 if upper else 8.0))

static func apply_arc(root: Transform3D, pose: Dictionary, a: Vector2) -> Array:
	var p := pose.duplicate()
	var open := deg_to_rad(a.y)
	p["thigh_r"] = (p["thigh_r"] as Quaternion) * Quaternion(Vector3.BACK, open)
	p["thigh_l"] = (p["thigh_l"] as Quaternion) * Quaternion(Vector3.BACK, -open)
	return [Transform3D(root.basis, root.origin + Vector3(0, a.x, 0)), p]
