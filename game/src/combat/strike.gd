## Pose alvo de um golpe por cima da guarda. `s` vai de 0 (guarda) a 1 (estendido).
class_name Strike
extends RefCounted

static var reach_past := 0.15        # mira alem do alvo, para bater "atraves"
static var ramp_from := 0.1          # fracao do startup em que o membro sai
static var ramp_to := 0.6              # e em que o alvo ja esta estendido

static func extension(d: Dictionary, frame: float) -> float:
	if frame < d.startup:
		return smoothstep(d.startup * ramp_from, d.startup * ramp_to, frame)
	if frame < d.startup + d.active:
		return 1.0
	return 1.0 - smoothstep(0.0, d.recovery, frame - d.startup - d.active)

static func arm(pose: Dictionary, tech: StringName, d: Dictionary, frame: float, root: Transform3D, aim: Vector3) -> void:
	var s := extension(d, frame)
	var side: String = d.side
	var sign := 1.0 if side == "r" else -1.0
	# gira o tronco para levar o ombro que bate para frente
	var twist: float = sign * s * (1.0 if tech != &"jab" else 0.4)
	pose["abdomen"] = PoseLibrary.q(-5, 0, 14.0 * twist, "up")
	pose["chest"] = PoseLibrary.q(-8, 0, 28.0 * twist, "up")
	var chest: Transform3D = PoseLibrary.fk(pose, root)["chest"]
	var wrist_guard: Vector3 = PoseLibrary.fk(PoseLibrary.guard(), root)["farm_" + side] * Vector3(0, -0.13, 0)
	var dir := (aim - chest.origin).normalized()
	var target := wrist_guard.lerp(aim + dir * reach_past, s)
	if tech == &"hook":
		target += root.basis.x * sign * 0.15 * sin(s * PI * 0.85)
	PoseLibrary.arm_ik(pose, side, chest, target)

static func leg(pose: Dictionary, d: Dictionary, frame: float, root: Transform3D, aim: Vector3, yaw: float) -> void:
	var side: String = d.side
	var sign := 1.0 if side == "r" else -1.0
	var hip: Vector3 = root * (RigSpec.JOINTS["thigh_" + side][1] - RigSpec.BODIES["pelvis"][2])
	var rest := Vector3(hip.x, 0.09, hip.z)
	var chamber: Vector3 = hip + root.basis * Vector3(sign * 0.3, -0.35, -0.3)
	var dir := (aim - hip).normalized()
	var end := aim + dir * reach_past
	var s := extension(d, frame)
	var target := rest.lerp(chamber, s * 2.0) if s < 0.5 else chamber.lerp(end, s * 2.0 - 1.0)
	PoseLibrary.leg_ik(pose, side, root, target, yaw)

static func block(pose: Dictionary, high: bool) -> void:
	if high:
		pose["uarm_r"] = PoseLibrary.q(75, -4)
		pose["uarm_l"] = PoseLibrary.q(75, 4)
		pose["farm_r"] = PoseLibrary.q(135)
		pose["farm_l"] = PoseLibrary.q(135)
		pose["head"] = PoseLibrary.q(-20, 0, 0, "up")
	else:
		pose["uarm_r"] = PoseLibrary.q(20, -6)
		pose["uarm_l"] = PoseLibrary.q(20, 6)
		pose["farm_r"] = PoseLibrary.q(95)
		pose["farm_l"] = PoseLibrary.q(95)
