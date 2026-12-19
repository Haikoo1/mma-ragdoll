## Grafo em pe: clinch, soltar, escapar, queda e sprawl. Um por par de lutadores.
## A "ancora" e uma mola com teto de forca entre a mao e a nuca: nao tem como explodir.
class_name Grappling
extends Node

signal takedown(attacker: Fighter)

enum State { NONE, ENTER, CLINCH, SHOOT }

const ENTER_TIME := 0.25
const SHOOT_TIME := 0.45
const CLINCH_RANGE := 1.0        # m entre os corpos para pegar
const SHOOT_RANGE := 1.1
const HOLD_DIST := 0.55
const MAX_HOLD := 8.0            # s: o arbitro separa
const ANCHOR_MAX := 160.0        # N
const BREAK_DIST := 1.3

var a: Fighter
var b: Fighter
var state := State.NONE
var holder: Fighter              # quem comecou
var held: Fighter
var time := 0.0
var escape := 0.0                # 1 = escapou
var _cooldown := {}
var _prev := {}
var _back := 0.0
var ground: Ground                # enquanto o chao nao devolver a colisao, ninguem agarra

func _init(p_a: Fighter, p_b: Fighter) -> void:
	a = p_a
	b = p_b
	process_physics_priority = -5

func against_cage() -> bool:
	if held == null:
		return false
	var p := held.ragdoll.com()
	for k in 8:
		if p.dot(Basis(Vector3.UP, TAU * k / 8.0).z) > Arena.RADIUS - 0.8:
			return true
	return false

func _other(f: Fighter) -> Fighter:
	return b if f == a else a

func _flat(from: Fighter, to: Fighter) -> Vector3:
	var d := to.ragdoll.com() - from.ragdoll.com()
	d.y = 0.0
	return d

func _physics_process(dt: float) -> void:
	var edge := {}
	for f: Fighter in [a, b]:
		edge[f] = f.intent.grapple != &"" and _prev.get(f, &"") == &""
		if f.intent.grapple == &"takedown" and _prev.get(f, &"") == &"clinch":
			edge[f] = true
		_prev[f] = f.intent.grapple
		_cooldown[f] = maxf(_cooldown.get(f, 0.0) - dt, 0.0)
	if a.ragdoll == null or b.ragdoll == null:
		return
	if a.locked or b.locked:
		if state != State.NONE:
			clear()
		return
	time += dt
	match state:
		State.NONE:
			_open(edge)
		State.ENTER:
			_enter_clinch()
		State.CLINCH:
			_clinch(dt, edge)
		State.SHOOT:
			_shoot(edge)

## Os dois no mesmo tick: queda vence clinch; iguais, quem tem mais gas; empate, ninguem.
func _open(edge: Dictionary) -> void:
	if ground and ground.masked():
		return
	var who: Array = [a, b].filter(func(f): return edge[f] and f.intent.grapple != &"submit" and f.mode == Fighter.Mode.ACTIVE and f.technique == &"" and _cooldown[f] <= 0.0)
	if who.size() == 2:
		var score := func(f): return (2.0 if f.intent.grapple == &"takedown" else 0.0) + f.stamina.factor()
		if is_equal_approx(score.call(a), score.call(b)):
			_cooldown[a] = 0.5
			_cooldown[b] = 0.5
			return
		who = [a if score.call(a) > score.call(b) else b]
	if not who.is_empty():
		_start(who[0], State.SHOOT if who[0].intent.grapple == &"takedown" else State.ENTER)

func _start(f: Fighter, s: State) -> void:
	holder = f
	held = _other(f)
	state = s
	time = 0.0
	f.stamina.spend(8.0 if s == State.SHOOT else 4.0)
	if s == State.SHOOT:
		f.set_mode(Fighter.Mode.SHOOT)

func _enter_clinch() -> void:
	if time < 0.1 and holder.intent.grapple == &"takedown" and holder.mode == Fighter.Mode.ACTIVE:
		_start(holder, State.SHOOT)
		return
	if holder.mode != Fighter.Mode.ACTIVE:
		_end(0.5)
		return
	var d := _flat(holder, held)
	holder.pull_home(held.ragdoll.com() - d.normalized() * HOLD_DIST, 6.0)
	var neck := _neck(held)
	holder.reach = {"l": neck, "r": neck}
	if time < ENTER_TIME:
		return
	var free := held.mode in [Fighter.Mode.ACTIVE, Fighter.Mode.REACT, Fighter.Mode.STAGGER]
	if d.length() > CLINCH_RANGE or not free or held.intent.move.y < -0.5:
		_end(0.8)
		return
	holder.set_mode(Fighter.Mode.CLINCH)
	held.grab()
	state = State.CLINCH
	time = 0.0
	escape = 0.0
	_back = 0.0

func _neck(f: Fighter) -> Vector3:
	return f.ragdoll.bodies["chest"].global_transform * Vector3(0, 0.17, 0)

func _clinch(dt: float, edge: Dictionary) -> void:
	if holder.mode != Fighter.Mode.CLINCH or held.mode != Fighter.Mode.GRABBED:
		_end(1.0)
		return
	if edge[holder] and holder.intent.grapple == &"takedown":
		held.release()
		_start(holder, State.SHOOT)
		return
	var d := _flat(holder, held)
	_back = _back + dt if holder.intent.move.y < -0.5 and holder.intent.grapple == &"" else 0.0
	var cage := against_cage()
	if edge[held]:
		escape += 0.35 * held.stamina.factor() * (0.5 if cage else 1.0)
	escape = maxf(escape - 0.15 * dt, 0.0)
	if escape >= 1.0 or _back > 0.3 or time > MAX_HOLD or d.length() > BREAK_DIST:
		var apart := d.normalized() * 18.0
		held.ragdoll.bodies["chest"].apply_central_impulse(apart)
		holder.ragdoll.bodies["chest"].apply_central_impulse(-apart)
		_end(1.2)
		return
	holder.stamina.spend(3.0 * dt)
	held.stamina.spend((6.0 if cage else 4.0) * dt)

	# o agarrado vem para a distancia do clinch; quem segura so se ele escorregar para longe
	held.pull_home(holder.ragdoll.com() + d.normalized() * HOLD_DIST, 4.0)
	if d.length() > HOLD_DIST + 0.2:
		holder.pull_home(held.ragdoll.com() - d.normalized() * HOLD_DIST, 4.0)
	var neck := _neck(held)
	holder.reach = {"l": neck}
	# a forca entra no antebraco, na altura do punho: a mao e leve e a junta abria
	var arm: RigidBody3D = holder.ragdoll.bodies["farm_l"]
	var wrist: Vector3 = holder.ragdoll.bodies["hand_l"].global_position
	var chest: RigidBody3D = held.ragdoll.bodies["chest"]
	var f := ((neck - wrist) * 600.0 - (arm.linear_velocity - chest.linear_velocity) * 30.0).limit_length(ANCHOR_MAX)
	arm.apply_force(f, wrist - arm.global_position)
	chest.apply_force(-f, neck - chest.global_position)

func _shoot(edge: Dictionary) -> void:
	if holder.mode != Fighter.Mode.SHOOT:
		_end(1.0)
		return
	var d := _flat(holder, held)
	holder.pull_home(held.ragdoll.com() - d.normalized() * 0.35, 8.0)
	var legs: Vector3 = (held.ragdoll.bodies["thigh_l"].global_position + held.ragdoll.bodies["thigh_r"].global_position) * 0.5
	holder.reach = {"l": legs, "r": legs}
	var can_defend := held.mode in [Fighter.Mode.ACTIVE, Fighter.Mode.REACT]
	if edge[held] and can_defend and held.stamina.factor() >= holder.stamina.factor() - 0.15:
		held.stamina.spend(5.0)
		held.sprawl(0.6)
		holder.taken_down = true   # tentou e levou sprawl: se cair, nao foi golpe
		holder.stagger(0.9)
		_end(2.0)
		return
	if time < SHOOT_TIME:
		return
	if d.length() > SHOOT_RANGE or held.mode in [Fighter.Mode.FALL, Fighter.Mode.GETUP, Fighter.Mode.KO]:
		holder.stagger(0.4)
		_end(1.5)
		return
	var dir := d.normalized()
	# atordoado por golpe, a queda conta como knockdown
	held.take_down(held.mode != Fighter.Mode.STAGGER)
	held.ragdoll.bodies["chest"].apply_central_impulse(dir * 55.0)
	for n in ["thigh_l", "thigh_r"]:
		held.ragdoll.bodies[n].apply_central_impulse(-dir * 25.0)
	takedown.emit(holder)
	_end(3.0)

func _end(cooldown: float) -> void:
	if holder:
		holder.reach = {}
		if holder.mode in [Fighter.Mode.CLINCH, Fighter.Mode.SHOOT]:
			holder.set_mode(Fighter.Mode.ACTIVE)
		_cooldown[holder] = cooldown
	if held:
		held.release()
		_cooldown[held] = cooldown
	state = State.NONE
	holder = null
	held = null

func clear() -> void:
	_end(0.0)

