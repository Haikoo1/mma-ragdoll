## P0 (descartável): cenarios medidos. godot --headless --fixed-fps 120 --path p0_spike -- <teste> [segundos]
extends Node3D

const DT := 1.0 / 120.0
var secs := 0.0

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var test := args[0] if args.size() > 0 else "stand"
	secs = float(args[1]) if args.size() > 1 else 0.0
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30, 1, 30)
	cs.shape = box
	floor_body.add_child(cs)
	floor_body.position.y = -0.5
	floor_body.collision_layer = 1
	add_child(floor_body)
	await call("t_" + test)
	get_tree().quit()

func out(name_: String, data: Dictionary) -> void:
	print("RESULT ", name_, " ", JSON.stringify(data))

func spawn(pos := Vector3.ZERO, yaw := 0.0, layer := 2, mask := 5, pose := Ragdoll.guard_pose(), limits := true) -> Ragdoll:
	var r := Ragdoll.new()
	r.limits_on = limits
	add_child(r)
	r.build(pos, yaw, layer, mask, pose)
	return r

func tick(rags: Array, n := 1) -> void:
	for i in n:
		await get_tree().physics_frame
		for r in rags:
			r.control(DT)

func drop_floor_contact(r: Ragdoll) -> void:
	r.assist_on = false

# --- criterio 1: convencao do alvo por junta (sem gravidade, pelve congelada, sem limites)
func t_convention() -> void:
	var r := spawn(Vector3(0, 1, 0), 0.0, 2, 0, Ragdoll.rest_pose(), false)
	r.assist_on = false
	r.auto_fall = false
	for b in r.bodies.values():
		b.gravity_scale = 0.0
	r.bodies["pelvis"].freeze = true
	var worst := 0.0
	var per := {}
	for n in Ragdoll.JOINTS:
		var q := Quaternion(Vector3(1, 0.5, 0.3).normalized(), deg_to_rad(25))
		r.target = Ragdoll.rest_pose()
		r.target[n] = q
		await tick([r], 240)
		per[n] = snappedf(r.joint_error_deg(n), 0.01)
		worst = maxf(worst, per[n])
	out("convention", {"worst_deg": worst, "per_joint": per, "faults": r.faults.size()})

# --- sentido dos limites: alvo alem do limite, para os dois lados
func t_limits() -> void:
	var r := spawn(Vector3(0, 1, 0), 0.0, 2, 0, Ragdoll.rest_pose(), true)
	r.assist_on = false
	r.auto_fall = false
	for b in r.bodies.values():
		b.gravity_scale = 0.0
	r.bodies["pelvis"].freeze = true
	var bad := {}
	var worst := 0.0
	for n in Ragdoll.JOINTS:
		var j: Array = Ragdoll.JOINTS[n]
		for side in 2:
			var lim: float = j[4][side]          # flexao, eixo X do mundo
			var ask: float = lim + (20.0 if side == 1 else -20.0)
			r.target = Ragdoll.rest_pose()
			await tick([r], 180)   # volta ao neutro: o motor gira pelo caminho mais curto
			r.target[n] = Quaternion(Vector3.RIGHT, deg_to_rad(ask))
			await tick([r], 240)
			var q := r.joint_quat(n)
			var got := rad_to_deg(wrapf(2.0 * atan2(q.x, q.w), -PI, PI))
			var e := absf(got - lim)
			worst = maxf(worst, e)
			if e > 5.0:
				bad["%s_%d" % [n, side]] = {"limit": lim, "got": snappedf(got, 0.1)}
	out("limits", {"worst_deg": snappedf(worst, 0.1), "bad": bad, "faults": r.faults.size()})

# --- criterio 2: rastreamento em 3 clipes
func clip(name_: String, t: float) -> Dictionary:
	var p := Ragdoll.guard_pose()
	if name_ == "step":
		var a := maxf(sin(t * TAU * 1.0), 0.0)
		p["thigh_l"] = Ragdoll.euler_q(20 + 18 * a, -6)
		p["shin_l"] = Ragdoll.euler_q(-28 - 30 * a)
		p["foot_l"] = Ragdoll.euler_q(8 + 12 * a, 6, 0, "fwd")
	elif name_ == "jab":
		var u := fmod(t, 1.0)
		var a := 0.0
		if u < 0.2:
			a = smoothstep(0.0, 0.2, u)
		elif u < 0.45:
			a = 1.0 - smoothstep(0.2, 0.45, u)
		p["uarm_l"] = Ragdoll.euler_q(45 + 45 * a, -12 + 8 * a)
		p["farm_l"] = Ragdoll.euler_q(115 - 110 * a)
		p["chest"] = Ragdoll.euler_q(-5, 0, -18 * a, "up")
	return p

func t_tracking() -> void:
	var res := {}
	for c in ["guard", "step", "jab"]:
		var r := spawn()
		await tick([r], 240)
		var sum := {}
		var mx := {}
		var n_t := 600
		for i in n_t:
			r.target = clip(c, i * DT)
			await tick([r])
			for n in Ragdoll.JOINTS:
				var e := r.joint_error_deg(n)
				sum[n] = sum.get(n, 0.0) + e * e
				mx[n] = maxf(mx.get(n, 0.0), e)
		var rms_w := 0.0
		var rms_n := ""
		var max_w := 0.0
		var max_n := ""
		for n in Ragdoll.JOINTS:
			var rms := sqrt(sum[n] / n_t)
			if rms > rms_w:
				rms_w = rms
				rms_n = n
			if mx[n] > max_w:
				max_w = mx[n]
				max_n = n
		res[c] = {"rms_worst": snappedf(rms_w, 0.1), "rms_joint": rms_n, "max": snappedf(max_w, 0.1), "max_joint": max_n, "fallen": r.fallen, "assist_peak": snappedf(r.assist_peak, 0.01), "faults": r.faults.size()}
		r.queue_free()
		await get_tree().physics_frame
	out("tracking", res)

# --- ajuste do jab: adiantar o alvo, rigidez e torque so no braco que golpeia
func t_jabtune() -> void:
	var arm := ["uarm_l", "farm_l", "hand_l"]
	var res := {}
	for v in [[0, 1.0, 1.0], [6, 1.0, 1.0], [6, 2.0, 1.0], [6, 3.0, 1.0], [6, 3.0, 2.0], [8, 3.0, 2.0], [10, 4.0, 2.0]]:
		var r := spawn()
		r.boost(arm, v[1], v[2])
		await tick([r], 240)
		var sum := {}
		var mx := 0.0
		var peak := 0.0
		for i in 600:
			r.target = clip("jab", (i + v[0]) * DT)
			await tick([r])
			var ref := clip("jab", i * DT)
			for n in arm:
				var e := rad_to_deg(r.joint_quat(n).angle_to(ref[n]))
				sum[n] = sum.get(n, 0.0) + e * e
				mx = maxf(mx, e)
			peak = maxf(peak, r.bodies["hand_l"].linear_velocity.length())
		var rms := 0.0
		for n in arm:
			rms = maxf(rms, sqrt(sum[n] / 600.0))
		res["lead%d_f%d_t%d" % [v[0], int(v[1]), int(v[2])]] = {"rms": snappedf(rms, 0.1), "max": snappedf(mx, 0.1), "hand_peak_ms": snappedf(peak, 0.1), "faults": r.faults.size(), "fallen": r.fallen}
		r.queue_free()
		await get_tree().physics_frame
	out("jabtune", res)

# --- velocidade do golpe: realimentacao de velocidade (motor PositionAndVelocity)
func t_speed() -> void:
	var res := {}
	var axes := {"uarm_l": Vector2(45, 90), "farm_l": Vector2(115, 5)}   # flexao inicial e final
	for v in [[0.0, 0.2, 0], [1.0, 0.2, 0], [-1.0, 0.2, 0], [1.0, 0.2, 4], [-1.0, 0.2, 4], [1.0, 0.12, 4], [-1.0, 0.12, 4]]:
		var ff: float = v[0]
		var dur: float = v[1]
		var lead: int = v[2]
		var r := spawn()
		await tick([r], 240)
		if ff != 0.0:
			for n in axes:
				r.joints[n].set_flag_y(Generic6DOFJoint3D.FLAG_ENABLE_MOTOR, true)
				r.joints[n].set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_TARGET_VELOCITY, 0.0)
		var peak := 0.0
		var sum := 0.0
		var count := int(dur * 120) + 12
		for i in count:
			var u := clampf((i + lead) * DT / dur, 0.0, 1.0)
			var s := smoothstep(0.0, 1.0, u)
			var ds := 6.0 * u * (1.0 - u) / dur
			var p := Ragdoll.guard_pose()
			for n in axes:
				p[n] = Ragdoll.euler_q(lerpf(axes[n].x, axes[n].y, s), -12 + 8 * s if n == "uarm_l" else 0.0)
				if ff != 0.0:
					r.joints[n].set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_TARGET_VELOCITY, ff * deg_to_rad(axes[n].y - axes[n].x) * ds)
			r.target = p
			await tick([r])
			peak = maxf(peak, r.bodies["hand_l"].linear_velocity.length())
			var ref_u := smoothstep(0.0, 1.0, clampf(i * DT / dur, 0.0, 1.0))
			var e := rad_to_deg(r.joint_quat("farm_l").angle_to(Ragdoll.euler_q(lerpf(115, 5, ref_u))))
			sum += e * e
		res["ff%d_dur%d_lead%d" % [int(ff), int(dur * 1000), lead]] = {"hand_peak_ms": snappedf(peak, 0.1), "elbow_rms": snappedf(sqrt(sum / count), 0.1), "faults": r.faults.size()}
		r.queue_free()
		await get_tree().physics_frame
	out("speed", res)

# --- conferencia visual (precisa de janela): salva out/view_*.png
func t_view() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(Vector3(3.0, 1.3, 0.4), Vector3(0, 0.95, 0.4))
	cam.fov = 45
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 60, 0)
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(8, 8)
	ground.mesh = pm
	add_child(ground)
	var a := spawn(Vector3(0, 0, -0.1), PI, 2, 5)
	var b := spawn(Vector3(0, 0, 0.95), 0.0, 4, 3)
	for k in 2:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = [Color(0.8, 0.15, 0.1), Color(0.1, 0.3, 0.8)][k]
		for body in [a, b][k].bodies.values():
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = (body.get_child(0) as CollisionShape3D).shape.size
			mi.mesh = bm
			mi.material_override = mat
			body.add_child(mi)
	await tick([a, b], 360)
	await _shot("guarda")
	for i in 24:
		a.target = clip("jab", minf((i + 3) * DT, 0.2))
		await tick([a, b])
	await _shot("jab")
	b.bodies["chest"].apply_central_impulse(Vector3(0, 0, 250))
	await tick([a, b], 60)
	await _shot("queda")

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://out/view_%s.png" % n)

# --- criterio 4: em pe parado
func t_stand() -> void:
	var r := spawn()
	var n := int((secs if secs > 0 else 600.0) / DT)
	var sum := 0.0
	var count := 0
	var tq_sum := 0.0
	var fell_at := -1.0
	for i in n:
		await tick([r])
		if i > 240:
			sum += r.assist_frac
			tq_sum += r.assist_torque
			count += 1
		if r.fallen and fell_at < 0:
			fell_at = i * DT
			break
	out("stand", {"seconds": n * DT, "fell_at": fell_at, "assist_mean": snappedf(sum / maxi(count, 1), 0.001), "assist_peak": snappedf(r.assist_peak, 0.01), "torque_mean_Nm": snappedf(tq_sum / maxi(count, 1), 0.1), "torque_peak_Nm": snappedf(r.torque_peak, 0.1), "tilt": snappedf(r.tilt_deg(), 0.1), "faults": r.faults.size()})

# sem assistencia: quanto tempo os musculos sozinhos seguram
func t_noassist() -> void:
	var r := spawn()
	r.assist_on = false
	var fell_at := -1.0
	for i in 1200:
		await tick([r])
		if r.fallen:
			fell_at = i * DT
			break
	out("noassist", {"fell_at": fell_at})

# --- criterio 5: empurroes
func t_push() -> void:
	var res := {}
	var dirs := {"front": Vector3(0, 0, 1), "back": Vector3(0, 0, -1), "side": Vector3(1, 0, 0)}
	for j in [40.0, 250.0]:
		for d in dirs:
			var r := spawn()
			await tick([r], 360)
			r.assist_impulse = 0.0
			r.assist_peak = 0.0
			r.torque_peak = 0.0
			r.max_tilt = 0.0
			r.bodies["chest"].apply_central_impulse(dirs[d] * j)
			await tick([r], 240)
			res["%d_%s" % [int(j), d]] = {"fallen": r.fallen, "max_tilt": snappedf(r.max_tilt, 0.1), "torque_peak_Nm": snappedf(r.torque_peak, 1.0), "assist_impulse_Ns": snappedf(r.assist_impulse, 1.0), "assist_peak": snappedf(r.assist_peak, 0.01), "faults": r.faults.size()}
			r.queue_free()
			await get_tree().physics_frame
	out("push", res)

# --- criterios 3 e 10: soco e latencia
func t_punch() -> void:
	var res := {}
	for lead in [0, 2, 4]:
		var r := spawn()
		await tick([r], 360)
		var hand: RigidBody3D = r.bodies["hand_l"]
		var start := hand.global_position
		var moved_at := -1
		var vel_at := -1
		var v0 := hand.linear_velocity
		var peak_v := 0.0
		var end_pose := clip("jab", 0.2)
		for i in 24:   # 0,2 s
			r.target = clip("jab", minf((i + 1 + lead) * DT, 0.2))
			await tick([r])
			if moved_at < 0 and hand.global_position.distance_to(start) > 0.01:
				moved_at = i
			if vel_at < 0 and (hand.linear_velocity - v0).length() > 0.2:
				vel_at = i
			peak_v = maxf(peak_v, hand.linear_velocity.length())
		await get_tree().physics_frame
		var world: Vector3 = r.fk(end_pose, Transform3D(Basis(Vector3.UP, r.yaw), r.root_target))["hand_l"].origin
		var from_chest: Transform3D = r.bodies["chest"].global_transform
		var ref: Dictionary = r.fk(end_pose, Transform3D())
		var rel: Vector3 = from_chest * ((ref["chest"] as Transform3D).affine_inverse() * ref["hand_l"].origin)
		res["lead_%d" % lead] = {"err_world_cm": snappedf(hand.global_position.distance_to(world) * 100, 0.1), "err_chest_cm": snappedf(hand.global_position.distance_to(rel) * 100, 0.1), "ticks_1cm": moved_at, "ticks_0.2ms": vel_at, "peak_speed": snappedf(peak_v, 0.1), "fallen": r.fallen}
		r.queue_free()
		await get_tree().physics_frame
	out("punch", res)

# --- criterio 8: ombro
func t_shoulder() -> void:
	var r := spawn()
	await tick([r], 240)
	var peak := 0.0
	var max_jump := 0.0
	var err_peak := 0.0
	var prev := r.joint_quat("uarm_r")
	for i in 960:
		var u := i / 960.0
		var p := Ragdoll.guard_pose()
		if u < 0.5:
			p["uarm_r"] = Ragdoll.euler_q(110 * sin(u * 2.0 * TAU), 12, 60 * sin(u * 4.0 * TAU))
		else:
			p["uarm_r"] = Ragdoll.euler_q(10, 12 + 78 * sin((u - 0.5) * TAU))
		p["farm_r"] = Ragdoll.euler_q(30)
		r.target = p
		await tick([r])
		var q := r.joint_quat("uarm_r")
		max_jump = maxf(max_jump, rad_to_deg(q.angle_to(prev)))
		prev = q
		peak = maxf(peak, (r.bodies["uarm_r"].angular_velocity - r.bodies["chest"].angular_velocity).length())
		if i > 120:
			err_peak = maxf(err_peak, r.joint_error_deg("uarm_r"))
	out("shoulder", {"peak_rad_s": snappedf(peak, 0.1), "max_step_deg": snappedf(max_jump, 0.1), "max_err_deg": snappedf(err_peak, 0.1), "fallen": r.fallen, "faults": r.faults.size()})

# --- criterio 9: impulso de golpe, varredura e colisao
func t_impact() -> void:
	var a := spawn(Vector3(0, 0, 0), PI, 2, 5)          # olha para +Z
	var low := Ragdoll.guard_pose()                     # alvo de bracos baixos, sem bloquear
	for n in ["uarm_r", "uarm_l", "farm_r", "farm_l"]:
		low[n] = Quaternion.IDENTITY
	var b := spawn(Vector3(0, 0, 3.0), 0.0, 4, 3, low)  # olha para -Z, longe
	await tick([a, b], 360)
	# soco em seco para saber onde o punho passa de verdade
	var start: Vector3 = a.bodies["hand_l"].global_position
	for i in 24:
		a.target = clip("jab", minf((i + 7) * DT, 0.2))
		await tick([a, b])
	var reach: Vector3 = a.bodies["hand_l"].global_position
	a.target = Ragdoll.guard_pose()
	await tick([a, b], 360)
	var hand: RigidBody3D = a.bodies["hand_l"]
	var head: RigidBody3D = b.bodies["chest"]   # alvo do golpe: tronco (altura do punho)
	var space := get_world_3d().direct_space_state
	var probe := SphereShape3D.new()
	probe.radius = 0.07
	# aproxima o alvo da trajetoria do soco
	var aim := start.lerp(reach, 0.9) + (reach - start).normalized() * 0.08
	var shift := aim - head.global_position
	shift.y = 0
	for body in b.bodies.values():
		body.global_position += shift
	b.root_target += shift
	await tick([a, b], 2)
	hand.add_collision_exception_with(head)
	var hit := {}
	for i in 36:
		a.target = clip("jab", minf((i + 7) * DT, 0.2))
		var prev_pos := hand.global_position
		await tick([a, b])
		if hit.is_empty():
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = probe
			q.transform = Transform3D(Basis(), prev_pos)
			q.motion = hand.global_position - prev_pos
			q.collision_mask = 4
			var frac := space.cast_motion(q)
			q.transform.origin = prev_pos + q.motion * frac[1]
			q.motion = Vector3.ZERO
			for h in space.intersect_shape(q, 8):
				if h.collider == head:
					var n := (head.global_position - hand.global_position).normalized()
					var vn := maxf((hand.linear_velocity - head.linear_velocity).dot(n), 0.0)
					var ma := 2.5
					var mt := head.mass
					var jmag := (1.0 + 0.1) * (ma * mt / (ma + mt)) * vn
					var pa := a.momentum()
					var pb := b.momentum()
					head.apply_central_impulse(n * jmag)
					hand.apply_central_impulse(-n * jmag)
					await get_tree().physics_frame
					var gain := (b.momentum() - pb).dot(n)
					var loss := -(a.momentum() - pa).dot(n)
					hit = {"tick": i, "v_n": snappedf(vn, 0.01), "J": snappedf(jmag, 0.01), "target_gain": snappedf(gain, 0.01), "attacker_loss": snappedf(loss, 0.01)}
	# religa a colisao so quando nao houver sobreposicao
	var relit := false
	var peak := 0.0
	for i in 240:
		await tick([a, b])
		a.target = clip("jab", 0.45)
		if not relit and hand.global_position.distance_to(head.global_position) > 0.2:
			hand.remove_collision_exception_with(head)
			relit = true
		peak = maxf(peak, hand.linear_velocity.length())
	out("impact", {"head_to_reach_cm": snappedf(head.global_position.distance_to(reach) * 100, 0.1), "travel_cm": snappedf(start.distance_to(reach) * 100, 0.1), "hit": hit,"relit": relit, "peak_hand_speed_after": snappedf(peak, 0.1), "faults": a.faults.size() + b.faults.size()})

# --- criterio 11: levantada (10 de costas, 10 de brucos)
func t_getup() -> void:
	var res := {}
	for side in ["back", "front"]:
		var ok := 0
		var faults := 0
		var lying := 0
		var crane := [0.0, 0.0]
		for k in 10:
			var r := spawn()
			r.auto_fall = false
			await tick([r], 120)
			r.fallen = true
			r.set_strength(0.2)
			r.bodies["chest"].apply_central_impulse(Vector3(randf_range(-10, 10), 0, 120.0 if side == "back" else -120.0))
			await tick([r], 360)
			var face: float = -(r.bodies["chest"] as RigidBody3D).global_basis.z.y
			if r.bodies["pelvis"].global_position.y < 0.45 and (face > 0.5 if side == "back" else face < -0.5):
				lying += 1
			var from := r.bodies["pelvis"].global_position as Vector3
			var h := r.stand_height(Ragdoll.guard_pose())
			r.fallen = false
			r.set_strength(1.0)
			var feet: Vector3 = (r.bodies["foot_r"].global_position + r.bodies["foot_l"].global_position) * 0.5
			for i in 360:
				var u := minf(i / 240.0, 1.0)
				r.root_target = Vector3(from.x, lerpf(0.2, h, u), from.z)
				var used := _lift(r, u)
				crane[0] = maxf(crane[0], used.x)
				crane[1] = maxf(crane[1], used.y)
				await tick([r])
			r.assist_ramp = 1.0
			await tick([r], 240)
			if r.tilt_deg() < 30 and r.bodies["pelvis"].global_position.y > 0.75:
				ok += 1
			faults += r.faults.size()
			r.queue_free()
			await get_tree().physics_frame
		res[side] = {"ok": ok, "of": 10, "faults": faults, "lying_as_asked": lying, "crane_peak_weight": snappedf(crane[0], 0.01), "crane_peak_Nm": snappedf(crane[1], 1.0)}
	out("getup", res)

## Guindaste temporario: forca externa que ergue a pelve e endireita o tronco, mesmo sem pe no chao.
func _lift(r: Ragdoll, u: float) -> Vector2:
	var nm := 0.0
	var p: RigidBody3D = r.bodies["pelvis"]
	var w := r.total_mass * 9.8
	var f := clampf((r.root_target.y - p.global_position.y) * 3000.0 - p.linear_velocity.y * 300.0, 0.0, 1.3 * w)
	p.apply_central_force(Vector3(-p.linear_velocity.x * 150, f, -p.linear_velocity.z * 150))
	for n in ["pelvis", "chest"]:
		var b: RigidBody3D = r.bodies[n]
		var t := (b.global_basis.y.cross(Vector3.UP) * 500.0 - b.angular_velocity * 40.0).limit_length(250.0)
		b.apply_torque(t)
		nm += t.length()
	return Vector2(f / w, nm)

# --- criterios 6 e 7: dois corpos empilhados e custo
func t_pile() -> void:
	var a := spawn(Vector3.ZERO, 0.0, 2, 5)
	var b := spawn(Vector3(0.1, 1.9, 0.1), 1.0, 4, 3)
	for r in [a, b]:
		r.fallen = true
		r.set_strength(0.3)
	var n := int((secs if secs > 0 else 600.0) / DT)
	for i in n:
		if i % 600 == 0 and i > 0:   # chute periodico
			b.bodies["pelvis"].apply_central_impulse(Vector3(randf_range(-80, 80), 120, randf_range(-80, 80)))
		await tick([a, b])
		if a.faults.size() + b.faults.size() > 50:
			break
	out("pile", {"seconds": n * DT, "faults": a.faults.size() + b.faults.size(), "first": (a.faults + b.faults).slice(0, 5)})

func t_perf() -> void:
	var a := spawn(Vector3(-0.6, 0, 0), 0.0, 2, 5)
	var b := spawn(Vector3(0.6, 0, 0), 0.0, 4, 3)
	var n := int((secs if secs > 0 else 60.0) / DT)
	var script_us: Array[float] = []
	var phys_ms: Array[float] = []
	var last := Time.get_ticks_usec()
	var frame_ms: Array[float] = []
	for i in n:
		await get_tree().physics_frame
		var now := Time.get_ticks_usec()
		frame_ms.append((now - last) / 1000.0)
		last = now
		var t0 := Time.get_ticks_usec()
		a.control(DT)
		b.control(DT)
		script_us.append(float(Time.get_ticks_usec() - t0))
	script_us.sort()
	frame_ms.sort()
	var p := int(n * 0.95)
	# frame_ms = um tick inteiro em headless (script + Jolt + laco do motor); 2 ticks por frame a 60 fps
	out("perf", {"ticks": n, "script_p95_ms_per_tick": snappedf(script_us[p] / 1000.0, 0.001), "tick_p95_ms": snappedf(frame_ms[p], 0.001), "est_p95_ms_per_frame": snappedf(frame_ms[p] * 2, 0.001), "fallen": [a.fallen, b.fallen]})
