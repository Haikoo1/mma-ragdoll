## Poses alvo (junta -> Quaternion relativo ao pai), cinematica direta e IK de perna.
class_name PoseLibrary
extends RefCounted

const THIGH := 0.41
const SHIN := 0.41
const UPPER := 0.31
const FORE := 0.26

static func q(flex: float, lateral := 0.0, twist := 0.0, axis := "down") -> Quaternion:
	var t: Vector3 = {"up": Vector3.UP, "down": Vector3.DOWN, "fwd": Vector3.FORWARD}[axis]
	return Quaternion(Vector3.RIGHT, deg_to_rad(flex)) * Quaternion(Vector3.BACK, deg_to_rad(lateral)) * Quaternion(t, deg_to_rad(twist))

static func rest() -> Dictionary:
	var p := {}
	for n in RigSpec.JOINTS:
		p[n] = Quaternion.IDENTITY
	return p

static func guard() -> Dictionary:
	var p := rest()
	p["abdomen"] = q(-5, 0, 0, "up")
	p["chest"] = q(-5, 0, 0, "up")
	p["head"] = q(-5, 0, 0, "up")
	p["uarm_r"] = q(35, 12)
	p["uarm_l"] = q(45, -12)
	p["farm_r"] = q(125)
	p["farm_l"] = q(115)
	p["thigh_r"] = q(12, 6)
	p["thigh_l"] = q(20, -6)
	p["shin_r"] = q(-25)
	p["shin_l"] = q(-28)
	p["foot_r"] = q(13, -6, 0, "fwd")
	p["foot_l"] = q(8, 6, 0, "fwd")
	return p

## No chao: encolhe o queixo e traz os bracos para proteger.
static func falling() -> Dictionary:
	var p := guard()
	p["head"] = q(-30, 0, 0, "up")
	p["abdomen"] = q(-20, 0, 0, "up")
	p["thigh_r"] = q(40, 8)
	p["thigh_l"] = q(50, -8)
	p["shin_r"] = q(-70)
	p["shin_l"] = q(-70)
	return p

## Encolhido com os pes por baixo: meio do caminho para levantar.
static func crouch() -> Dictionary:
	var p := guard()
	p["abdomen"] = q(-30, 0, 0, "up")
	p["chest"] = q(-20, 0, 0, "up")
	p["uarm_r"] = q(50, 20)
	p["uarm_l"] = q(50, -20)
	p["farm_r"] = q(40)
	p["farm_l"] = q(40)
	p["thigh_r"] = q(100, 14)
	p["thigh_l"] = q(100, -14)
	p["shin_r"] = q(-125)
	p["shin_l"] = q(-125)
	p["foot_r"] = q(25, 0, 0, "fwd")
	p["foot_l"] = q(25, 0, 0, "fwd")
	return p

static func fk(pose: Dictionary, root: Transform3D) -> Dictionary:
	var out := {"pelvis": root}
	for n in RigSpec.JOINTS:
		var j: Array = RigSpec.JOINTS[n]
		var parent: Transform3D = out[j[0]]
		var anchor: Vector3 = parent * (j[1] - RigSpec.BODIES[j[0]][2])
		var r: Basis = parent.basis * Basis(pose[n])
		out[n] = Transform3D(r, anchor + r * (RigSpec.BODIES[n][2] - j[1]))
	return out

## Altura da pelve para o pe mais baixo encostar no chao.
static func stand_height(pose: Dictionary) -> float:
	var t := fk(pose, Transform3D())
	var low := 0.0
	for f in ["foot_r", "foot_l"]:
		var half: Vector3 = RigSpec.BODIES[f][1] / 2.0
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				low = minf(low, (t[f] * Vector3(sx * half.x, -half.y, sz * half.z)).y)
	return -low

## Escreve ombro e cotovelo para o punho chegar em `target`.
static func arm_ik(pose: Dictionary, side: String, chest: Transform3D, target: Vector3) -> void:
	var shoulder: Vector3 = chest * (RigSpec.JOINTS["uarm_" + side][1] - RigSpec.BODIES["chest"][2])
	var v: Vector3 = chest.basis.inverse() * (target - shoulder)
	var r := clampf(v.length(), 0.15, UPPER + FORE - 0.003)
	var u := v.normalized()
	var elbow := PI - acos(clampf((UPPER * UPPER + FORE * FORE - r * r) / (2.0 * UPPER * FORE), -1.0, 1.0))
	var alpha := acos(clampf((UPPER * UPPER + r * r - FORE * FORE) / (2.0 * UPPER * r), -1.0, 1.0))
	var lat := asin(clampf(u.x / cos(alpha), -1.0, 1.0))
	var flex := atan2(-u.z, -u.y) - atan2(sin(alpha), cos(lat) * cos(alpha))
	pose["uarm_" + side] = q(rad_to_deg(clampf(wrapf(flex, -PI, PI), deg_to_rad(-110), deg_to_rad(110))), rad_to_deg(clampf(lat, -PI / 2.0, PI / 2.0)))
	pose["farm_" + side] = q(rad_to_deg(minf(elbow, deg_to_rad(145))))

## Escreve quadril, joelho e tornozelo para o tornozelo chegar em `target`, pe plano.
static func leg_ik(pose: Dictionary, side: String, pelvis: Transform3D, target: Vector3, yaw: float) -> void:
	var hip: Vector3 = pelvis * (RigSpec.JOINTS["thigh_" + side][1] - RigSpec.BODIES["pelvis"][2])
	var v: Vector3 = pelvis.basis.inverse() * (target - hip)
	var r := clampf(v.length(), 0.2, THIGH + SHIN - 0.005)
	var u := v.normalized()
	var knee := PI - acos(clampf((THIGH * THIGH + SHIN * SHIN - r * r) / (2.0 * THIGH * SHIN), -1.0, 1.0))
	var alpha := acos(clampf((THIGH * THIGH + r * r - SHIN * SHIN) / (2.0 * THIGH * r), -1.0, 1.0))
	var lim: Array = RigSpec.JOINTS["thigh_" + side][5]
	var lat := clampf(asin(clampf(u.x / cos(alpha), -1.0, 1.0)), deg_to_rad(lim[0]), deg_to_rad(lim[1]))
	var flex := atan2(-u.z, -u.y) - atan2(-sin(alpha), cos(lat) * cos(alpha))
	flex = clampf(flex, deg_to_rad(-20), deg_to_rad(120))
	pose["thigh_" + side] = q(rad_to_deg(flex), rad_to_deg(lat))
	pose["shin_" + side] = q(-rad_to_deg(minf(knee, deg_to_rad(140))))
	var shin_basis: Basis = pelvis.basis * Basis(pose["thigh_" + side]) * Basis(pose["shin_" + side])
	var flat := (shin_basis.inverse() * Basis(Vector3.UP, yaw)).get_rotation_quaternion()
	# o pe so dobra ate o limite da junta
	var ang := flat.get_angle()
	var max_ang := deg_to_rad(40)
	pose["foot_" + side] = flat if ang <= max_ang else Quaternion.IDENTITY.slerp(flat, max_ang / ang)
