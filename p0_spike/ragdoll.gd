## P0 (descartável): ragdoll de 16 corpos, músculos e assistência de equilíbrio.
class_name Ragdoll
extends Node3D

const G := 9.8
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK

# nome: [massa, tamanho (caixa), centro em repouso]
const BODIES := {
	"pelvis": [8.6, Vector3(0.28, 0.16, 0.18), Vector3(0, 0.99, 0)],
	"abdomen": [12.6, Vector3(0.27, 0.18, 0.16), Vector3(0, 1.16, 0)],
	"chest": [12.3, Vector3(0.34, 0.24, 0.20), Vector3(0, 1.37, 0)],
	"head": [5.3, Vector3(0.16, 0.24, 0.19), Vector3(0, 1.64, 0)],
	"uarm_r": [2.09, Vector3(0.09, 0.28, 0.09), Vector3(0.22, 1.29, 0)],
	"farm_r": [1.00, Vector3(0.07, 0.25, 0.07), Vector3(0.22, 1.01, 0)],
	"hand_r": [0.72, Vector3(0.09, 0.10, 0.09), Vector3(0.22, 0.83, 0)],
	"uarm_l": [2.09, Vector3(0.09, 0.28, 0.09), Vector3(-0.22, 1.29, 0)],
	"farm_l": [1.00, Vector3(0.07, 0.25, 0.07), Vector3(-0.22, 1.01, 0)],
	"hand_l": [0.72, Vector3(0.09, 0.10, 0.09), Vector3(-0.22, 0.83, 0)],
	"thigh_r": [10.9, Vector3(0.14, 0.40, 0.14), Vector3(0.11, 0.71, 0)],
	"shin_r": [3.33, Vector3(0.10, 0.40, 0.10), Vector3(0.11, 0.29, 0)],
	"foot_r": [1.05, Vector3(0.11, 0.08, 0.26), Vector3(0.11, 0.04, -0.05)],
	"thigh_l": [10.9, Vector3(0.14, 0.40, 0.14), Vector3(-0.11, 0.71, 0)],
	"shin_l": [3.33, Vector3(0.10, 0.40, 0.10), Vector3(-0.11, 0.29, 0)],
	"foot_l": [1.05, Vector3(0.11, 0.08, 0.26), Vector3(-0.11, 0.04, -0.05)],
}

# filho: [pai, ancora em repouso, eixo do osso, limite torcao, limite flexao (eixo X do mundo),
#         limite lateral, frequencia Hz, torque maximo Nm]. Graus, regra da mao direita.
const JOINTS := {
	"abdomen": ["pelvis", Vector3(0, 1.07, 0), "up", [-15, 15], [-40, 20], [-25, 25], 9.0, 450.0],
	"chest": ["abdomen", Vector3(0, 1.25, 0), "up", [-30, 30], [-35, 20], [-25, 25], 9.0, 400.0],
	"head": ["chest", Vector3(0, 1.50, 0), "up", [-70, 70], [-50, 55], [-40, 40], 7.0, 90.0],
	"uarm_r": ["chest", Vector3(0.22, 1.45, 0), "down", [-80, 80], [-110, 110], [-90, 90], 6.0, 150.0],
	"farm_r": ["uarm_r", Vector3(0.22, 1.14, 0), "down", [-80, 80], [0, 145], [-3, 3], 6.0, 90.0],
	"hand_r": ["farm_r", Vector3(0.22, 0.88, 0), "down", [-5, 5], [-60, 70], [-25, 25], 6.0, 25.0],
	"uarm_l": ["chest", Vector3(-0.22, 1.45, 0), "down", [-80, 80], [-110, 110], [-90, 90], 6.0, 150.0],
	"farm_l": ["uarm_l", Vector3(-0.22, 1.14, 0), "down", [-80, 80], [0, 145], [-3, 3], 6.0, 90.0],
	"hand_l": ["farm_l", Vector3(-0.22, 0.88, 0), "down", [-5, 5], [-60, 70], [-25, 25], 6.0, 25.0],
	"thigh_r": ["pelvis", Vector3(0.11, 0.91, 0), "down", [-45, 45], [-20, 120], [-30, 45], 8.0, 350.0],
	"shin_r": ["thigh_r", Vector3(0.11, 0.50, 0), "down", [-10, 10], [-140, 0], [-3, 3], 8.0, 300.0],
	"foot_r": ["shin_r", Vector3(0.11, 0.09, 0), "fwd", [-10, 10], [-45, 30], [-20, 20], 8.0, 200.0],
	"thigh_l": ["pelvis", Vector3(-0.11, 0.91, 0), "down", [-45, 45], [-20, 120], [-45, 30], 8.0, 350.0],
	"shin_l": ["thigh_l", Vector3(-0.11, 0.50, 0), "down", [-10, 10], [-140, 0], [-3, 3], 8.0, 300.0],
	"foot_l": ["shin_l", Vector3(-0.11, 0.09, 0), "fwd", [-10, 10], [-45, 30], [-20, 20], 8.0, 200.0],
}

var bodies := {}
var joints := {}
var ineff := {}
var total_mass := 0.0
var limits_on := true

var target := {}            # filho -> Quaternion relativo ao pai
var velocity_ff := true     # motor PositionAndVelocity: segue tambem a velocidade do alvo
var _prev := {}
var root_target := Vector3(0, 0.95, 0)
var yaw := 0.0
var strength := 1.0
var assist_on := true
var assist_ramp := 1.0
var fallen := false
var auto_fall := true
var assist_frac := 0.0      # forca de assistencia / peso, no ultimo tick
var assist_impulse := 0.0
var assist_peak := 0.0
var balance_d := 0.0
var assist_torque := 0.0    # soma dos torques externos de postura no ultimo tick, Nm
var torque_peak := 0.0
var max_tilt := 0.0
var faults: Array[String] = []

static func basis_for(axis: String) -> Basis:
	var x: Vector3 = {"up": Y, "down": -Y, "fwd": -Z}[axis]
	return Basis(x, X, x.cross(X))

static func euler_q(flex: float, lateral := 0.0, twist := 0.0, axis := "down") -> Quaternion:
	var t: Vector3 = {"up": Y, "down": -Y, "fwd": -Z}[axis]
	return Quaternion(X, deg_to_rad(flex)) * Quaternion(Z, deg_to_rad(lateral)) * Quaternion(t, deg_to_rad(twist))

static func rest_pose() -> Dictionary:
	var p := {}
	for n in JOINTS:
		p[n] = Quaternion.IDENTITY
	return p

static func guard_pose() -> Dictionary:
	var p := rest_pose()
	p["abdomen"] = euler_q(-5, 0, 0, "up")
	p["chest"] = euler_q(-5, 0, 0, "up")
	p["head"] = euler_q(-5, 0, 0, "up")
	p["uarm_r"] = euler_q(35, 12)
	p["uarm_l"] = euler_q(45, -12)
	p["farm_r"] = euler_q(125)
	p["farm_l"] = euler_q(115)
	p["thigh_r"] = euler_q(12, 6)
	p["thigh_l"] = euler_q(20, -6)
	p["shin_r"] = euler_q(-25)
	p["shin_l"] = euler_q(-28)
	p["foot_r"] = euler_q(13, -6, 0, "fwd")
	p["foot_l"] = euler_q(8, 6, 0, "fwd")
	return p

func build(pos: Vector3, p_yaw: float, layer: int, mask: int, pose: Dictionary) -> void:
	yaw = p_yaw
	for n in BODIES:
		var d: Array = BODIES[n]
		var b := RigidBody3D.new()
		b.name = n
		b.mass = d[0]
		total_mass += d[0]
		b.can_sleep = false
		b.collision_layer = layer
		b.collision_mask = mask
		b.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
		b.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
		b.angular_damp = 0.05
		if n.begins_with("foot"):
			b.contact_monitor = true
			b.max_contacts_reported = 4
			var mat := PhysicsMaterial.new()
			mat.friction = 1.0
			b.physics_material_override = mat
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = d[1]
		cs.shape = sh
		b.add_child(cs)
		b.position = d[2]
		add_child(b)
		bodies[n] = b
	for n in JOINTS:
		var j: Array = JOINTS[n]
		var jt := Generic6DOFJoint3D.new()
		jt.name = "j_" + n
		jt.transform = Transform3D(basis_for(j[2]), j[1])
		add_child(jt)
		jt.node_a = jt.get_path_to(bodies[j[0]])
		jt.node_b = jt.get_path_to(bodies[n])
		# Godot inverte o sinal dos limites antes de entregar ao Jolt.
		var lim := [j[3], j[4], j[5]]
		var set_p := [jt.set_param_x, jt.set_param_y, jt.set_param_z]
		var set_f := [jt.set_flag_x, jt.set_flag_y, jt.set_flag_z]
		for a in 3:
			set_p[a].call(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, deg_to_rad(-lim[a][1]))
			set_p[a].call(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, deg_to_rad(-lim[a][0]))
			set_f[a].call(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, limits_on)
			set_f[a].call(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_SPRING, true)
			set_f[a].call(Generic6DOFJoint3D.FLAG_ENABLE_MOTOR, velocity_ff)
		joints[n] = jt
		ineff[n] = _chain_inertia(n, j[1])
	target = pose.duplicate()
	set_strength(1.0)
	teleport(pos, pose)

func _chain_inertia(n: String, anchor: Vector3) -> float:
	var total := 0.0
	var stack := [n]
	while not stack.is_empty():
		var c: String = stack.pop_back()
		var d: Array = BODIES[c]
		var s: Vector3 = d[1]
		total += d[0] * ((d[2] - anchor).length_squared() + (s.length_squared() - pow(s[s.max_axis_index()], 2)) / 12.0 + pow(s[s.max_axis_index()], 2) / 12.0)
		for k in JOINTS:
			if JOINTS[k][0] == c:
				stack.append(k)
	return total

func set_strength(s: float, only: Array = []) -> void:
	strength = s
	for n in (only if not only.is_empty() else JOINTS.keys()):
		var j: Array = JOINTS[n]
		var w: float = TAU * j[6]
		var k: float = maxf(ineff[n] * w * w * s, 0.5)   # rigidez 0 no Jolt = motor rigido
		var c: float = 2.0 * ineff[n] * w * maxf(s, 0.15)
		var jt: Generic6DOFJoint3D = joints[n]
		for f in [jt.set_param_x, jt.set_param_y, jt.set_param_z]:
			f.call(Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_STIFFNESS, k)
			f.call(Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_DAMPING, c)
			f.call(Generic6DOFJoint3D.PARAM_ANGULAR_DRIVE_TORQUE_LIMIT, maxf(j[7] * s, 0.5))

## Reforco localizado: multiplica a frequencia e o torque maximo de algumas juntas.
func boost(names: Array, freq_mult: float, torque_mult: float) -> void:
	for n in names:
		var j: Array = JOINTS[n]
		var w: float = TAU * j[6] * freq_mult
		var jt: Generic6DOFJoint3D = joints[n]
		for f in [jt.set_param_x, jt.set_param_y, jt.set_param_z]:
			f.call(Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_STIFFNESS, ineff[n] * w * w)
			f.call(Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_DAMPING, 2.0 * ineff[n] * w)
			f.call(Generic6DOFJoint3D.PARAM_ANGULAR_DRIVE_TORQUE_LIMIT, j[7] * torque_mult)

## Cinematica direta da pose alvo: nome -> Transform3D no mundo.
func fk(pose: Dictionary, root: Transform3D) -> Dictionary:
	var out := {"pelvis": root}
	for n in JOINTS:
		var j: Array = JOINTS[n]
		var parent: Transform3D = out[j[0]]
		var anchor: Vector3 = parent * (j[1] - BODIES[j[0]][2])
		var r: Basis = parent.basis * Basis(pose[n])
		out[n] = Transform3D(r, anchor + r * (BODIES[n][2] - j[1]))
	return out

## Altura da pelve para que o pe mais baixo encoste no chao.
func stand_height(pose: Dictionary) -> float:
	var t := fk(pose, Transform3D())
	var low := 0.0
	for f in ["foot_r", "foot_l"]:
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				low = minf(low, (t[f] * Vector3(sx * 0.055, -0.04, sz * 0.13)).y)
	return -low

func teleport(pos: Vector3, pose: Dictionary, tilt := Basis()) -> void:
	var h := stand_height(pose)
	var root := Transform3D(tilt * Basis(Y, yaw), pos + Vector3(0, h + 0.002, 0))
	root_target = root.origin
	var t := fk(pose, root)
	for n in bodies:
		var b: RigidBody3D = bodies[n]
		b.global_transform = t[n]
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO

func com() -> Vector3:
	var s := Vector3.ZERO
	for b in bodies.values():
		s += b.global_position * b.mass
	return s / total_mass

func momentum() -> Vector3:
	var s := Vector3.ZERO
	for b in bodies.values():
		s += b.linear_velocity * b.mass
	return s

func tilt_deg() -> float:
	return rad_to_deg(bodies["chest"].global_basis.y.angle_to(Y))

func joint_quat(n: String) -> Quaternion:
	var a: Basis = bodies[JOINTS[n][0]].global_basis
	var b: Basis = bodies[n].global_basis
	return (a.inverse() * b).get_rotation_quaternion()

func joint_error_deg(n: String) -> float:
	return rad_to_deg(joint_quat(n).angle_to(target[n]))

func _support() -> Dictionary:
	var pts := PackedVector2Array()
	var feet := []
	for f in ["foot_r", "foot_l"]:
		var b: RigidBody3D = bodies[f]
		if b.get_contact_count() == 0:
			continue
		feet.append(Vector2(b.global_position.x, b.global_position.z))
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var p: Vector3 = b.global_transform * Vector3(sx * 0.055, -0.04, sz * 0.13)
				pts.append(Vector2(p.x, p.z))
	if feet.is_empty():
		return {}
	var c := Vector2.ZERO
	for p in feet:
		c += p
	return {"hull": Geometry2D.convex_hull(pts), "center": c / feet.size()}

static func _dist_to_poly(p: Vector2, poly: PackedVector2Array) -> float:
	if Geometry2D.is_point_in_polygon(p, poly):
		return 0.0
	var best := INF
	for i in poly.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, poly[i], poly[i + 1])))
	return best

## Chamar uma vez por tick: motores, equilibrio, assistencia, watchdog.
func control(dt: float) -> void:
	var pose := target.duplicate()
	var c := com()
	var v := momentum() / total_mass
	var sup := _support()
	assist_frac = 0.0
	assist_torque = 0.0
	max_tilt = maxf(max_tilt, tilt_deg())
	if not sup.is_empty():
		var cp := Vector2(c.x, c.z) + Vector2(v.x, v.z) / sqrt(G / maxf(c.y, 0.3))
		balance_d = _dist_to_poly(cp, sup.hull)
		if not fallen:
			# estrategia de tornozelo
			var err := Basis(Y, yaw).inverse() * Vector3(cp.x - sup.center.x, 0, cp.y - sup.center.y)
			for f in ["foot_r", "foot_l"]:
				pose[f] = Quaternion(X, clampf(err.z * 1.2, -0.25, 0.25)) * pose[f]
	for n in joints:
		joints[n].set_angular_target_rotation(pose[n])
		if velocity_ff:
			_feed_velocity(n, dt)
	if auto_fall and not fallen and (balance_d > 0.45 or tilt_deg() > 60.0):
		fallen = true
		set_strength(0.3)
	if assist_on and not fallen and not sup.is_empty():
		_assist(c, v, sup.center, clampf(1.0 - balance_d / 0.45, 0.0, 1.0) * assist_ramp, dt)
	_watchdog()

func _assist(c: Vector3, v: Vector3, center: Vector2, w: float, dt: float) -> void:
	var weight := total_mass * G
	var pelvis: RigidBody3D = bodies["pelvis"]
	var fy := clampf((root_target.y - pelvis.global_position.y) * 2500.0 - v.y * 250.0, 0.0, weight)
	var h := Vector2(center.x - c.x, center.y - c.z) * 900.0 - Vector2(v.x, v.z) * 200.0
	h = h.limit_length(0.15 * weight)
	var f := Vector3(h.x, fy, h.y) * w
	pelvis.apply_central_force(f)
	assist_frac = f.length() / weight
	assist_impulse += f.length() * dt
	assist_peak = maxf(assist_peak, assist_frac)
	for n in ["pelvis", "chest"]:
		var b: RigidBody3D = bodies[n]
		var want := Basis(Y, yaw)
		var up_err := b.global_basis.y.cross(Y)
		var fwd := b.global_basis.z
		var yaw_err := wrapf(yaw - atan2(fwd.x, fwd.z), -PI, PI)
		var tq := (up_err * 400.0 - Vector3(b.angular_velocity.x, 0, b.angular_velocity.z) * 30.0).limit_length(125.0)
		tq.y = clampf(yaw_err * 80.0 - b.angular_velocity.y * 8.0, -20.0, 20.0)
		b.apply_torque(tq * w)
		assist_torque += (tq * w).length()
	torque_peak = maxf(torque_peak, assist_torque)

func _watchdog() -> void:
	for n in bodies:
		var b: RigidBody3D = bodies[n]
		if not b.global_position.is_finite() or b.linear_velocity.length() > 25.0:
			faults.append("corpo " + n)
	for n in joints:
		var j: Array = JOINTS[n]
		var a: Vector3 = bodies[j[0]].global_transform * (j[1] - BODIES[j[0]][2])
		var bb: Vector3 = bodies[n].global_transform * (j[1] - BODIES[n][2])
		if a.distance_to(bb) > 0.05:
			faults.append("junta " + n)

## Velocidade do alvo, no referencial da junta. O Godot entrega o sinal invertido ao Jolt.
func _feed_velocity(n: String, dt: float) -> void:
	var q: Quaternion = target[n]
	var d: Quaternion = q * (_prev.get(n, q) as Quaternion).inverse()
	_prev[n] = q
	if d.w < 0.0:
		d = -d
	var w := Vector3.ZERO
	if d.get_angle() > 0.0001:
		w = d.get_axis() * (d.get_angle() / dt)
	var v := -(basis_for(JOINTS[n][2]).inverse() * w.limit_length(20.0))
	var jt: Generic6DOFJoint3D = joints[n]
	jt.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_TARGET_VELOCITY, v.x)
	jt.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_TARGET_VELOCITY, v.y)
	jt.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_TARGET_VELOCITY, v.z)
