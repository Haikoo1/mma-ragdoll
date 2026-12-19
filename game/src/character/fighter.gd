## Um lutador: modos, passos, equilibrio e levantada. Unico que escreve no ActiveRagdoll.
class_name Fighter
extends Node3D

enum Mode { ACTIVE, REACT, FALL, GETUP, KO, STAGGER, GRABBED, CLINCH, SHOOT, SPRAWL, GROUND }

# locomocao (ajustados por varredura medida, ver tests/tools/sweep_walk.gd)
var walk_speed := 0.5            # m/s
var step_time := 0.16
var step_err := 0.06             # pe fora do lugar que dispara um passo, m
var step_lead := 1.0             # quanto a passada antecipa a velocidade
var vel_gain := 900.0            # N por m/s de erro
var home_leash := 0.14           # quanto o centro desejado foge do corpo, m
var cp_follow := 8.0            # quanto o centro desejado persegue o ponto de captura (empurrao)
var fade_dist := 2.0            # a que distancia do apoio a ajuda zera, andando
var h_max := 0.25               # teto de ajuda horizontal, fracao do peso
var getup_time := 2.4           # duracao da levantada, s
var down_time := 1.2             # deitado antes de levantar, s
var getup_over := 900.0          # N por m de pelve fora dos pes
var getup_over_max := 0.25       # teto disso, fracao do peso
const STEP_HEIGHT := 0.09
const ANKLE_Y := 0.09
# posicao de guarda dos pes no referencial do lutador (x direita, z atras)
const STANCE := {"l": Vector3(-0.16, 0, -0.13), "r": Vector3(0.16, 0, 0.13)}
const REACT_TIME := 0.5
const MAX_FORCE := 0.7           # teto de forca externa, fracao do peso
const MAX_TORQUE := 300.0        # teto de torque externo, Nm
const CHAINS := {
	"head": ["head"], "chest": ["chest", "abdomen"], "abdomen": ["abdomen", "chest"], "pelvis": ["abdomen", "thigh_r", "thigh_l"],
	"uarm_r": ["uarm_r", "farm_r", "hand_r"], "uarm_l": ["uarm_l", "farm_l", "hand_l"],
	"farm_r": ["farm_r", "hand_r"], "farm_l": ["farm_l", "hand_l"], "hand_r": ["hand_r"], "hand_l": ["hand_l"],
	"thigh_r": ["thigh_r", "shin_r", "foot_r"], "thigh_l": ["thigh_l", "shin_l", "foot_l"],
	"shin_r": ["shin_r", "foot_r"], "shin_l": ["shin_l", "foot_l"], "foot_r": ["foot_r"], "foot_l": ["foot_l"],
}

var ragdoll: ActiveRagdoll
var intent := FighterIntent.new()
var mode := Mode.ACTIVE
var yaw := 0.0
var look_at_target: Node3D       # se houver, o lutador encara
var opponent: Fighter
var damage := DamageModel.new()
var stamina := Stamina.new()
# atributos (1.0 = 50, o neutro)
var power := 1.0
var speed := 1.0
var wrestling := 1.0
var bjj := 1.0
var technique: StringName = &""    # golpe em andamento
var _frame := 0.0                 # frame 60 Hz do golpe
var _connected := false
var _data := {}                   # dados do golpe em andamento
var attack_count := 0             # para a IA notar um golpe novo colado no anterior
var touched_arm := false
var guard_down := false           # bracos soltos ao lado (boneco de treino)
var locked := false               # gongo ou intervalo: nao anda nem ataca

var _time := 0.0                 # tempo no modo atual
var _home := Vector3.ZERO        # centro desejado no chao
var _plant := {}                 # lado -> posicao do tornozelo apoiado
var _swing := ""
var _swing_from := Vector3.ZERO
var _swing_to := Vector3.ZERO
var _swing_t := 0.0
var _last_swing := "r"
var _guard_h := 0.0
var _react_chain: Array = []
var _stagger_time := 0.0
var _strength := 1.0
var _walk_t := 0.0              # > 0 andando ou freando: valem os limites de caminhada
var _shaken := 0.0               # s restantes em que um golpe ou empurrao ainda pode derrubar
var reach := {}                   # lado -> ponto que o braco busca (grappling)
var ground_root := Transform3D()  # no chao: onde a pelve deve ficar
var ground_pose := {}
var on_top := false               # no chao, por cima: pode socar
var threat := ""                  # no chao: o que o outro esta tentando contra mim ("move", "sub", "stand")
var taken_down := false           # no chao por queda, nao por golpe
var _pull := Vector3.INF
var _pull_rate := 0.0

func spawn(pos: Vector3, p_yaw: float, layer: int, mask: int) -> void:
	yaw = p_yaw
	ragdoll = ActiveRagdoll.new()
	add_child(ragdoll)
	var pose := PoseLibrary.guard()
	_guard_h = PoseLibrary.stand_height(pose)
	_replant(pos)
	# nasce com as pernas ja na base planejada; o atrito nao deixa o pe deslizar ate ela depois
	var hips := Transform3D(_basis(), Vector3(_home.x, _guard_h - 0.01, _home.z))
	for s in STANCE:
		PoseLibrary.leg_ik(pose, s, hips, _plant[s], yaw)
	ragdoll.build(pos, yaw, layer, mask, pose)

## Atributos de 0 a 100 (carreira). 50 e o neutro.
func set_attributes(a: Dictionary) -> void:
	var m := func(k: String, span: float) -> float: return 1.0 + (float(a.get(k, 50)) - 50.0) / 50.0 * span
	power = m.call("power", 0.25)
	speed = m.call("striking", 0.12)
	wrestling = m.call("wrestling", 0.25)
	bjj = m.call("bjj", 0.3)
	stamina.recovery = m.call("cardio", 0.35)
	damage.toughness = m.call("chin", 0.25)

func grapple_skill() -> float:
	return stamina.factor() * wrestling

## Empurrao: impulso repartido no tronco pela massa.
func push(impulse: Vector3) -> void:
	if impulse.length() >= 30.0:
		_shaken = 3.0
	if impulse.length() >= 80.0:
		stagger(1.0)
	var parts := ["abdomen", "chest", "head"]
	var m := 0.0
	for n in parts:
		m += ragdoll.bodies[n].mass
	for n in parts:
		ragdoll.bodies[n].apply_central_impulse(impulse * ragdoll.bodies[n].mass / m)

## Golpe recebido: impulso no corpo e enfraquecimento so da cadeia atingida.
func apply_hit(body: String, impulse: Vector3, force := -1.0) -> void:
	_shaken = 3.0
	ragdoll.bodies[body].apply_central_impulse(impulse)
	if mode != Mode.ACTIVE and mode != Mode.REACT:
		return
	ragdoll.set_strength(1.0, _react_chain)
	_react_chain = CHAINS[body]
	_enter(Mode.REACT)
	ragdoll.set_strength(clampf(1.0 - (impulse.length() / 12.0 if force < 0.0 else force / 30.0), 0.25, 0.8), _react_chain)

## Cambaleio: todos os musculos fracos, sem obedecer ordem de andar, so passos de recuperacao.
func stagger(seconds: float) -> void:
	if mode in [Mode.ACTIVE, Mode.REACT, Mode.STAGGER, Mode.CLINCH, Mode.SHOOT, Mode.SPRAWL]:
		_stagger_time = seconds
		_enter(Mode.STAGGER)

## Agarrado (o grappling em si e do P5): preso no lugar, musculos parcialmente cedidos.
func grab() -> void:
	if mode in [Mode.ACTIVE, Mode.REACT, Mode.STAGGER]:
		_enter(Mode.GRABBED)

func release() -> void:
	if mode == Mode.GRABBED:
		_enter(Mode.ACTIVE)

## Puxa o centro desejado (usado pelo grappling no tick em que e chamado).
func pull_home(to: Vector3, rate: float) -> void:
	_pull = Vector3(to.x, 0, to.z)
	_pull_rate = rate

func set_mode(m: Mode) -> void:
	_enter(m)

func sprawl(seconds: float) -> void:
	_stagger_time = seconds
	technique = &""
	_enter(Mode.SPRAWL)

func take_down(clean := true) -> void:
	taken_down = clean
	_shaken = 3.0
	_enter(Mode.FALL)

func knock_out() -> void:
	if mode == Mode.KO:
		return
	_enter(Mode.KO)

func _enter(m: Mode) -> void:
	if m == Mode.ACTIVE and mode in [Mode.GETUP, Mode.REACT]:
		_strength = 1.0
	if m == Mode.ACTIVE:
		taken_down = false
	mode = m
	_time = 0.0

func _physics_process(dt: float) -> void:
	if ragdoll == null:
		return
	_time += dt
	_shaken = maxf(_shaken - dt, 0.0)
	stamina.tick(dt)
	damage.tick(dt)
	if mode not in [Mode.ACTIVE, Mode.REACT, Mode.CLINCH, Mode.GROUND]:
		technique = &""
	ragdoll.assist_force = 0.0
	ragdoll.assist_torque = 0.0
	match mode:
		Mode.ACTIVE, Mode.REACT, Mode.STAGGER, Mode.GRABBED, Mode.CLINCH, Mode.SHOOT, Mode.SPRAWL:
			_standing(dt)
		Mode.GROUND:
			_on_ground(dt)
		Mode.FALL:
			ragdoll.set_strength(0.3)
			ragdoll.drive(PoseLibrary.falling(), dt)
			if _time > down_time and ragdoll.com_velocity().length() < 0.6:
				_enter(Mode.GETUP)
		Mode.GETUP:
			_get_up(dt)
		Mode.KO:
			# musculos apagam em rampa, sem troca instantanea
			ragdoll.set_strength(maxf(1.0 - _time / 0.25, 0.03))
			ragdoll.drive(ragdoll.target, dt)
	ragdoll.record()

func _basis() -> Basis:
	return Basis(Vector3.UP, yaw)

func _desired_foot(side: String) -> Vector3:
	var p: Vector3 = _home + _basis() * STANCE[side]
	p.y = ANKLE_Y
	return p

func _replant(at: Vector3) -> void:
	_home = Vector3(at.x, 0, at.z)
	_swing = ""
	for s in STANCE:
		_plant[s] = _desired_foot(s)

func _support() -> Dictionary:
	var pts := PackedVector2Array()
	var feet := []
	for f in ["foot_r", "foot_l"]:
		var b: RigidBody3D = ragdoll.bodies[f]
		if not b.get_colliding_bodies().any(func(o): return o.collision_layer & Arena.LAYER_WORLD):
			continue
		feet.append(Vector2(b.global_position.x, b.global_position.z))
		for sx in [-0.055, 0.055]:
			for sz in [-0.13, 0.13]:
				var p: Vector3 = b.global_transform * Vector3(sx, -0.04, sz)
				pts.append(Vector2(p.x, p.z))
	if feet.is_empty():
		return {}
	var c := Vector2.ZERO
	for p in feet:
		c += p
	return {"hull": Geometry2D.convex_hull(pts), "center": c / feet.size()}

func _standing(dt: float) -> void:
	if mode == Mode.REACT:
		var u := clampf(_time / REACT_TIME, 0.0, 1.0)
		var from := ragdoll.strength_of(_react_chain[0])
		ragdoll.set_strength(1.0 if u >= 1.0 else move_toward(from, 1.0, dt / REACT_TIME), _react_chain)
		if u >= 1.0:
			_enter(Mode.ACTIVE)
	elif mode == Mode.STAGGER:
		_fade_strength(0.6 if _time < _stagger_time else 1.0, dt)
		if _time >= _stagger_time and _strength >= 1.0:   # a perna machucada nunca chega a 1
			_enter(Mode.ACTIVE)
	elif mode == Mode.SPRAWL:
		_fade_strength(1.0, dt)
		if _time >= _stagger_time:
			_enter(Mode.ACTIVE)
	elif mode == Mode.GRABBED:
		_fade_strength(0.7, dt)
	else:
		_fade_strength(1.0, dt)

	for s in ["l", "r"]:
		if damage.leg_strength(s) < 1.0:
			ragdoll.set_strength(snappedf(_strength * damage.leg_strength(s), 0.05), ["thigh_" + s, "shin_" + s, "foot_" + s])
	if look_at_target:
		var d := look_at_target.global_position - ragdoll.com()
		yaw = lerp_angle(yaw, atan2(-d.x, -d.z), 4.0 * dt)

	var com := ragdoll.com()
	var vel := ragdoll.com_velocity()
	var cp := Balance.capture_point(com, vel)
	var sup := _support()
	var d := 0.0
	if not sup.is_empty():
		d = Balance.dist_to_poly(cp, sup.hull)
	var state := Balance.classify(d if technique == &"" else 0.0, 0.33, ragdoll.tilt_deg())
	# quem nao apanhou nao cai: so vai ao chao abalado (ou se o corpo ja desabou de vez)
	var calm := _shaken <= 0.0
	if (state == Balance.State.FALL and not calm) or com.y < (0.35 if calm else 0.6):
		_enter(Mode.FALL)
		return

	var order := intent.move if mode in [Mode.ACTIVE, Mode.REACT, Mode.CLINCH] and technique == &"" and not locked else Vector2.ZERO
	var move := _basis() * Vector3(order.x, 0, -order.y) * walk_speed
	_walk_t = 1.0 if order != Vector2.ZERO else maxf(_walk_t - dt, 0.0)
	_home += move * dt
	# a casa nao foge do corpo; empurrado, ela acompanha o ponto de captura
	var flat := Vector3(com.x, 0, com.z)
	# so parado: andando, o ponto de captura fica a frente por definicao e perseguir dispara o corpo
	if state == Balance.State.STEP and order == Vector2.ZERO:
		_home = _home.lerp(Vector3(cp.x, 0, cp.y), cp_follow * dt)
	if _pull != Vector3.INF:
		_home = _home.lerp(_pull, minf(_pull_rate * dt, 1.0))
		_walk_t = 1.0
		_pull = Vector3.INF
	_home = flat + (_home - flat).limit_length(home_leash)
	if technique == &"":
		_step_feet(dt, move)
	else:
		_walk_t = 1.0

	# pose: pernas por IK a partir da pelve desejada, o resto em guarda
	var pelvis: RigidBody3D = ragdoll.bodies["pelvis"]
	var low: float = {Mode.SHOOT: 0.22, Mode.SPRAWL: 0.16}.get(mode, 0.0)
	var want := Vector3(_home.x, _guard_h - 0.01 - low, _home.z)
	var hip_frame := Transform3D(_basis() * Basis(Vector3.RIGHT, 0.0), pelvis.global_position + (want - pelvis.global_position).limit_length(0.1))
	var pose := PoseLibrary.guard()
	for s in STANCE:
		var foot: Vector3 = _plant[s]
		if _swing == s:
			var u := _swing_t / step_time
			foot = _swing_from.lerp(_swing_to, smoothstep(0.0, 1.0, u))
			foot.y += sin(u * PI) * STEP_HEIGHT
		PoseLibrary.leg_ik(pose, s, hip_frame, foot, yaw)
	_combat_pose(pose, hip_frame, dt)
	_grapple_pose(pose, hip_frame)
	ragdoll.target = pose
	ragdoll.drive(pose, dt)

	if calm or not sup.is_empty():
		var weight := ragdoll.total_mass * Balance.G
		var fade := 1.0 if calm else clampf(1.0 - d / (fade_dist if _walk_t > 0.0 else 0.5), 0.0, 1.0)
		var fy := clampf((_guard_h - pelvis.global_position.y) * 2500.0 - vel.y * 250.0, 0.0, MAX_FORCE * weight * 0.8)
		var h := Vector2(want.x - com.x, want.z - com.z) * 700.0 + Vector2(move.x - vel.x, move.z - vel.z) * vel_gain
		h = h.limit_length((0.6 if calm else (h_max if _walk_t > 0.0 else 0.18)) * weight)
		# tombando sem ter apanhado: segura o tronco com mais forca antes de virar queda
		var firm := 2.0 if calm and ragdoll.tilt_deg() > 35.0 else 1.0
		ragdoll.assist((Vector3(h.x, fy, h.y) * fade).limit_length(MAX_FORCE * weight), fade * firm, yaw, MAX_TORQUE * firm, pose)

## Rampa de forca de todos os musculos, em degraus de 0.05 para nao reescrever as juntas a cada tick.
func _fade_strength(to: float, dt: float) -> void:
	_strength = move_toward(_strength, to, 2.0 * dt)
	ragdoll.set_strength(snappedf(_strength, 0.05))

func _step_feet(dt: float, move: Vector3) -> void:
	if _swing != "":
		_swing_t += dt
		if _swing_t >= step_time:
			_plant[_swing] = _swing_to
			_last_swing = _swing
			_swing = ""
		return
	# escolhe o pe mais fora do lugar; empate: andando, sai primeiro o pe do lado do
	# movimento (nao encolhe a base); parado, alterna
	var best := ""
	var best_err := step_err
	for s in ["l", "r"]:
		var first: bool = s != _last_swing if move == Vector3.ZERO else (_basis() * STANCE[s]).dot(move) > 0.0
		var err: float = (_plant[s] - _desired_foot(s)).length() + (0.02 if first else 0.0)
		if err > best_err:
			best = s
			best_err = err
	if best == "":
		return
	_swing = best
	_swing_t = 0.0
	_swing_from = _plant[best]
	_swing_to = _desired_foot(best) + move * step_time * step_lead

## No chao: motores na pose da posicao e o tronco levado ao lugar. Segue fisico.
func _on_ground(dt: float) -> void:
	_fade_strength(0.8, dt)
	var pose: Dictionary = ground_pose.duplicate()
	var root: Transform3D = ragdoll.bodies["pelvis"].global_transform
	_combat_pose(pose, root, dt)
	_grapple_pose(pose, root)
	ragdoll.target = pose
	ragdoll.drive(pose, dt)
	ragdoll.hold(ground_root, ground_pose, clampf(_time * 2.0, 0.15, 1.0))

## Levantada: encolhe, poe os pes por baixo e sobe, com ajuda externa limitada.
func _get_up(dt: float) -> void:
	var u := clampf(_time / getup_time, 0.0, 1.0)
	var pose := PoseLibrary.crouch()
	if u > 0.5:
		var w := smoothstep(0.5, 1.0, u)
		var g := PoseLibrary.guard()
		for n in pose:
			pose[n] = (pose[n] as Quaternion).slerp(g[n], w)
	ragdoll.set_strength(snappedf(clampf(0.3 + u * 1.4, 0.3, 1.0), 0.05))
	ragdoll.target = pose
	ragdoll.drive(pose, dt)

	var pelvis: RigidBody3D = ragdoll.bodies["pelvis"]
	var weight := ragdoll.total_mass * Balance.G
	var h := lerpf(0.3, _guard_h, smoothstep(0.1, 0.9, u))
	var fy := clampf((h - pelvis.global_position.y) * 3000.0 - pelvis.linear_velocity.y * 350.0, 0.0, MAX_FORCE * weight * 0.98)
	var feet: Vector3 = (ragdoll.bodies["foot_r"].global_position + ragdoll.bodies["foot_l"].global_position) * 0.5
	var over := Vector2(feet.x - pelvis.global_position.x, feet.z - pelvis.global_position.z) * getup_over \
			- Vector2(pelvis.linear_velocity.x, pelvis.linear_velocity.z) * 150.0
	over = over.limit_length(getup_over_max * weight)
	var ramp := clampf(u * 4.0, 0.0, 1.0)
	ragdoll.assist((Vector3(over.x, fy, over.y) * ramp).limit_length(MAX_FORCE * weight), ramp, yaw, MAX_TORQUE, pose)

	if u >= 1.0:
		if ragdoll.tilt_deg() < 30.0 and pelvis.global_position.y > 0.75:
			# o plano parte de onde os tornozelos ficaram; os passos levam de volta a guarda
			_replant(ragdoll.com())
			for s in STANCE:
				var a: Vector3 = ragdoll.bodies["foot_" + s].global_transform * Vector3(0, 0.05, 0.05)
				_plant[s] = Vector3(a.x, ANKLE_Y, a.z)
			_enter(Mode.ACTIVE)
		else:
			_enter(Mode.FALL)

## Comeca um golpe se o lutador estiver livre.
func attack(tech: StringName, level := -1, side := "") -> bool:
	if mode == Mode.GROUND and (not on_top or not Techniques.DATA.has(tech) or Techniques.DATA[tech].limb != "arm"):
		return false
	if locked or not Techniques.DATA.has(tech) or technique != &"" or mode not in [Mode.ACTIVE, Mode.CLINCH, Mode.GROUND]:
		return false
	# no clinch a mao esquerda esta na nuca: so socos com a direita
	if mode == Mode.CLINCH and (Techniques.DATA[tech].limb != "arm" or Techniques.DATA[tech].side != "r"):
		return false
	_data = Techniques.DATA[tech].duplicate()
	if level >= 0:
		_data.level = level if _data.limb == "leg" else mini(level, 1)
	if side != "":
		_data.side = side
	technique = tech
	_frame = 0.0
	_connected = false
	touched_arm = false
	attack_count += 1
	stamina.spend(Techniques.DATA[tech].cost)
	return true

func can_hit() -> bool:
	if technique == &"" or _connected or locked or mode not in [Mode.ACTIVE, Mode.REACT, Mode.CLINCH, Mode.GROUND]:
		return false
	var d := _data
	return _frame >= d.startup - 5 and _frame <= d.startup + d.active + 3

func mark_hit() -> void:
	_connected = true

## Aberto para contra-golpe: no meio do proprio golpe, fora da janela ativa.
func is_open() -> bool:
	if technique == &"":
		return false
	var d := _data
	return _frame < d.startup or _frame > d.startup + d.active

func striking_bodies() -> Array:
	var d := _data
	var names := ["hand_", "farm_"] if d.limb == "arm" else ["foot_", "shin_"]
	return names.map(func(n): return ragdoll.bodies[n + d.side])

func receive_hit(body: String, region: String, impulse: Vector3, j: float, quality: float) -> float:
	if mode in [Mode.KO, Mode.FALL, Mode.GETUP]:   # no chao ou apagado: so a fisica
		ragdoll.bodies[body].apply_central_impulse(impulse)
		return 0.0
	var dmg := damage.apply(region, j, quality)
	technique = &"" if region == "head" else technique   # golpe na cabeca interrompe
	if damage.knocked_out:
		ragdoll.bodies[body].apply_central_impulse(impulse)
		knock_out()
		return dmg
	apply_hit(body, impulse, j)
	if mode == Mode.SHOOT and region == "head":
		stagger(0.5)
	if damage.body >= 100.0 and mode != Mode.GROUND:
		damage.body = 40.0
		_enter(Mode.FALL)
	elif damage.stunned():
		stagger(1.2)
	return dmg

func _aim_point() -> Vector3:
	var d := _data
	var body: String = ["head", "chest", "thigh_l" if d.side == "r" else "thigh_r"][d.level]
	if opponent:
		return opponent.ragdoll.bodies[body].global_position
	var height: float = [1.6, 1.3, 0.65][d.level]
	var at := ragdoll.bodies["pelvis"].global_position as Vector3
	return Vector3(at.x, height, at.z) - _basis().z * 0.8

## Aplica golpe ou bloqueio por cima da pose de locomocao.
func _combat_pose(pose: Dictionary, root: Transform3D, dt: float) -> void:
	if technique != &"":
		var d := _data
		_frame += dt * 60.0 * stamina.factor() * speed
		if _frame >= d.startup + d.active + d.recovery:
			technique = &""
		elif d.limb == "arm":
			Strike.arm(pose, technique, d, _frame, root, _aim_point())
		else:
			Strike.leg(pose, d, _frame, root, _aim_point(), yaw)
	elif guard_down:
		pose["uarm_r"] = PoseLibrary.q(0, 65)
		pose["uarm_l"] = PoseLibrary.q(0, -65)
		pose["farm_r"] = PoseLibrary.q(10)
		pose["farm_l"] = PoseLibrary.q(10)
	elif intent.defense != FighterIntent.Defense.NONE and reach.is_empty():
		Strike.block(pose, intent.defense == FighterIntent.Defense.BLOCK_HIGH)

## Tronco baixo na queda e no sprawl; bracos buscam o ponto pedido.
func _grapple_pose(pose: Dictionary, root: Transform3D) -> void:
	if mode == Mode.SHOOT or mode == Mode.SPRAWL:
		pose["abdomen"] = PoseLibrary.q(-30 if mode == Mode.SHOOT else -40, 0, 0, "up")
		pose["chest"] = PoseLibrary.q(-20, 0, 0, "up")
	if reach.is_empty():
		return
	var chest: Transform3D = PoseLibrary.fk(pose, root)["chest"]
	for s in reach:
		if not (technique != &"" and _data.limb == "arm" and _data.side == s):
			PoseLibrary.arm_ik(pose, s, chest, reach[s])

## Volta ao canto para um novo round. Teleporte: so entre rounds.
func reset(pos: Vector3, p_yaw: float) -> void:
	yaw = p_yaw
	mode = Mode.ACTIVE
	technique = &""
	locked = false
	_time = 0.0
	_shaken = 0.0
	taken_down = false
	on_top = false
	threat = ""
	reach = {}
	_pull = Vector3.INF
	_walk_t = 0.0
	_strength = 1.0
	_react_chain = []
	damage.trauma = 0.0
	damage.knocked_out = false
	damage.body *= 0.5
	damage.legs.l *= 0.6
	damage.legs.r *= 0.6
	stamina.gas = minf(stamina.gas + 25.0, 100.0)
	stamina.burst = stamina.gas
	ragdoll.set_strength(1.0)
	_replant(pos)
	var pose := PoseLibrary.guard()
	var hips := Transform3D(_basis(), Vector3(_home.x, _guard_h - 0.01, _home.z))
	for s in STANCE:
		PoseLibrary.leg_ik(pose, s, hips, _plant[s], yaw)
	ragdoll.target = pose
	ragdoll.place(pos, yaw, pose)
