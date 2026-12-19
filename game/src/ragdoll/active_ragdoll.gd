## Corpo fisico: corpos, juntas, musculos, assistencia medida e watchdog.
## Quem manda e o Fighter; este no nao decide nada sozinho.
class_name ActiveRagdoll
extends Node3D

var bodies := {}
var joints := {}
var total_mass := 0.0
var target := {}
var faults: Array[String] = []

var _ineff := {}
var _strength := {}
var _prev := {}
var _spin := {}              # ticks seguidos com giro alto, por corpo

# assistencia: ultimo tick e estatisticas desde reset_stats()
var assist_force := 0.0     # fracao do peso
var assist_torque := 0.0    # Nm
var peak_force := 0.0
var peak_torque := 0.0
var max_tilt := 0.0
var _sum_force := 0.0
var _sum_torque := 0.0
var _ticks := 0

static func basis_for(axis: String) -> Basis:
	var x: Vector3 = {"up": Vector3.UP, "down": Vector3.DOWN, "fwd": Vector3.FORWARD}[axis]
	return Basis(x, Vector3.RIGHT, x.cross(Vector3.RIGHT))

## So chamar depois do primeiro passo de fisica: antes disso o Godot 4.8 cria a junta do
## punho com defeito e ela se solta.
func build(pos: Vector3, yaw: float, layer: int, mask: int, pose: Dictionary) -> void:
	assert(Engine.get_physics_frames() > 0, "criar o ragdoll depois do primeiro passo de fisica")
	for n in RigSpec.BODIES:
		_add_body(n, layer, mask)
	for n in RigSpec.JOINTS:
		_add_joint(n)
	target = pose.duplicate()
	set_strength(1.0)
	place(pos, yaw, pose)

func _add_body(n: String, layer: int, mask: int) -> void:
	var d: Array = RigSpec.BODIES[n]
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
	if n.begins_with("foot") or n.begins_with("shin") or n.begins_with("hand") or n.begins_with("farm"):
		b.contact_monitor = true
		b.max_contacts_reported = 6
	if n.begins_with("foot"):
		var mat := PhysicsMaterial.new()
		mat.friction = 1.0
		b.physics_material_override = mat
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = d[1]
	cs.shape = sh
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = d[1]
	mi.mesh = mesh
	b.add_child(mi)
	b.position = d[2]
	add_child(b)
	bodies[n] = b

func _add_joint(n: String) -> void:
	var j: Array = RigSpec.JOINTS[n]
	var jt := Generic6DOFJoint3D.new()
	jt.transform = Transform3D(basis_for(j[2]), j[1])
	add_child(jt)
	jt.node_a = jt.get_path_to(bodies[j[0]])
	jt.node_b = jt.get_path_to(bodies[n])
	var lim := [j[3], j[4], j[5]]
	var params := [jt.set_param_x, jt.set_param_y, jt.set_param_z]
	var flags := [jt.set_flag_x, jt.set_flag_y, jt.set_flag_z]
	for a in 3:
		# o Godot inverte o sinal dos limites antes de entregar ao Jolt
		params[a].call(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, deg_to_rad(-lim[a][1]))
		params[a].call(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, deg_to_rad(-lim[a][0]))
		flags[a].call(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_SPRING, true)
		flags[a].call(Generic6DOFJoint3D.FLAG_ENABLE_MOTOR, true)
	joints[n] = jt
	_ineff[n] = _chain_inertia(n, j[1])

func _chain_inertia(n: String, anchor: Vector3) -> float:
	var total := 0.0
	var stack := [n]
	while not stack.is_empty():
		var c: String = stack.pop_back()
		var d: Array = RigSpec.BODIES[c]
		var s: Vector3 = d[1]
		total += d[0] * ((d[2] - anchor).length_squared() + s.length_squared() / 12.0)
		for k in RigSpec.JOINTS:
			if RigSpec.JOINTS[k][0] == c:
				stack.append(k)
	return total

func set_strength(s: float, only: Array = []) -> void:
	for n in (only if not only.is_empty() else RigSpec.JOINTS.keys()):
		if is_equal_approx(_strength.get(n, -1.0), s):
			continue
		_strength[n] = s
		var j: Array = RigSpec.JOINTS[n]
		var w: float = TAU * j[6]
		var k: float = maxf(_ineff[n] * w * w * s, 0.5)   # rigidez 0 no Jolt = motor rigido
		var c: float = 2.0 * _ineff[n] * w * maxf(s, 0.15)
		var jt: Generic6DOFJoint3D = joints[n]
		for f in [jt.set_param_x, jt.set_param_y, jt.set_param_z]:
			f.call(Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_STIFFNESS, k)
			f.call(Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_DAMPING, c)
			f.call(Generic6DOFJoint3D.PARAM_ANGULAR_DRIVE_TORQUE_LIMIT, maxf(j[7] * s, 0.5))

func strength_of(n: String) -> float:
	return _strength[n]

## Teleporte. So para spawn e reinicio, nunca durante a luta.
func place(pos: Vector3, yaw: float, pose: Dictionary) -> void:
	var root := Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0, PoseLibrary.stand_height(pose) + 0.002, 0))
	var t := PoseLibrary.fk(pose, root)
	for n in bodies:
		var b: RigidBody3D = bodies[n]
		b.global_transform = t[n]
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
		b.reset_physics_interpolation()

func com() -> Vector3:
	var s := Vector3.ZERO
	for b in bodies.values():
		s += b.global_position * b.mass
	return s / total_mass

func com_velocity() -> Vector3:
	var s := Vector3.ZERO
	for b in bodies.values():
		s += b.linear_velocity * b.mass
	return s / total_mass

func tilt_deg() -> float:
	return rad_to_deg(bodies["chest"].global_basis.y.angle_to(Vector3.UP))

## Manda a pose para os motores: rotacao e velocidade alvo (sinal invertido pelo Godot).
func drive(pose: Dictionary, dt: float) -> void:
	for n in joints:
		var q: Quaternion = pose[n]
		var d: Quaternion = q * (_prev.get(n, q) as Quaternion).inverse()
		_prev[n] = q
		if d.w < 0.0:
			d = -d
		var w := Vector3.ZERO
		if d.get_angle() > 0.0001:
			w = d.get_axis() * (d.get_angle() / dt)
		var v := -(basis_for(RigSpec.JOINTS[n][2]).inverse() * w.limit_length(12.0))
		var jt: Generic6DOFJoint3D = joints[n]
		jt.set_angular_target_rotation(q)
		jt.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_TARGET_VELOCITY, v.x)
		jt.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_TARGET_VELOCITY, v.y)
		jt.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_TARGET_VELOCITY, v.z)

## Forca externa na pelve e torque de postura em pelve e torax. Tudo entra na conta.
func assist(force: Vector3, up_gain: float, yaw: float, max_nm: float, pose: Dictionary) -> void:
	var lean := PoseLibrary.fk(pose, Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO))
	var weight := total_mass * Balance.G
	bodies["pelvis"].apply_central_force(force)
	assist_force = force.length() / weight
	assist_torque = 0.0
	for n in ["pelvis", "chest"]:
		var b: RigidBody3D = bodies[n]
		var up_err := b.global_basis.y.cross((lean[n] as Transform3D).basis.y)
		var tq := (up_err * 500.0 - Vector3(b.angular_velocity.x, 0, b.angular_velocity.z) * 35.0).limit_length(maxf(max_nm / 2.0 - 20.0, 0.0))
		var fwd := b.global_basis.z
		var yaw_err := wrapf(yaw - atan2(fwd.x, fwd.z), -PI, PI)
		# deitado, o "frente" aponta para cima e o yaw vira ruido
		var yaw_max := 0.0 if absf(fwd.y) > 0.7 else minf(20.0, max_nm / 2.0)
		tq.y = clampf(yaw_err * 80.0 - b.angular_velocity.y * 8.0, -yaw_max, yaw_max)
		b.apply_torque(tq * up_gain)
		assist_torque += (tq * up_gain).length()

func reset_stats() -> void:
	peak_force = 0.0
	peak_torque = 0.0
	max_tilt = 0.0
	_sum_force = 0.0
	_sum_torque = 0.0
	_ticks = 0

func assist_mean_force() -> float:
	return _sum_force / maxi(_ticks, 1)

func assist_mean_torque() -> float:
	return _sum_torque / maxi(_ticks, 1)

## Chamar uma vez por tick, depois de assist().
func record() -> void:
	_ticks += 1
	_sum_force += assist_force
	_sum_torque += assist_torque
	peak_force = maxf(peak_force, assist_force)
	peak_torque = maxf(peak_torque, assist_torque)
	max_tilt = maxf(max_tilt, tilt_deg())
	_watchdog()

func _watchdog() -> void:
	for n in bodies:
		var b: RigidBody3D = bodies[n]
		# pico de 1 tick e contato duro (mao no chao); explosao se sustenta por 50 ms
		_spin[n] = _spin.get(n, 0) + 1 if b.angular_velocity.length() > 45.0 else 0
		if not b.global_position.is_finite() or b.linear_velocity.length() > 25.0 or _spin[n] == 6:
			faults.append("corpo %s v=%.1f w=%.1f t=%d" % [n, b.linear_velocity.length(), b.angular_velocity.length(), _ticks])
	for n in joints:
		var j: Array = RigSpec.JOINTS[n]
		var a: Vector3 = bodies[j[0]].global_transform * (j[1] - RigSpec.BODIES[j[0]][2])
		var c: Vector3 = bodies[n].global_transform * (j[1] - RigSpec.BODIES[n][2])
		if a.distance_to(c) > 0.05:
			faults.append("junta " + n)

## Leva pelve e torax para onde a pose pede no mundo (posicoes de chao), com teto de forca.
func hold(root: Transform3D, pose: Dictionary, gain: float) -> void:
	var want := PoseLibrary.fk(pose, root)
	var weight := total_mass * Balance.G
	var sum := 0.0
	var twist := 0.0
	for n in ["pelvis", "chest"]:
		var b: RigidBody3D = bodies[n]
		var t: Transform3D = want[n]
		var f := ((t.origin - b.global_position) * 2500.0 - b.linear_velocity * 250.0 + Vector3(0, weight * 0.4, 0)).limit_length(weight * 0.7) * gain
		b.apply_central_force(f)
		sum += f.length()
		var d := (t.basis * b.global_basis.inverse()).get_rotation_quaternion()
		if d.w < 0.0:
			d = -d
		var tq := Vector3.ZERO
		if d.get_angle() > 0.001:
			tq = d.get_axis() * d.get_angle() * 300.0
		tq = (tq - b.angular_velocity * 30.0).limit_length(250.0) * gain
		b.apply_torque(tq)
		twist += tq.length()
	assist_force = sum / weight
	assist_torque = twist
