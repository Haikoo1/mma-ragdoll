## Grafo do chao: passagem, escape, raspagem, levantar, finalizacao. Um por par de lutadores.
## No chao os dois corpos nao colidem entre si (empurravam um ao outro para fora do lugar);
## por isso o soco de cima e medido pela distancia da mao a cabeca.
class_name Ground
extends Node

signal finished(winner: Fighter, method: String)

enum State { NONE, HOLD, MOVE, SUB, STAND }

const P := GroundPoses.Pos
const PASS := {P.GUARD: P.HALF, P.HALF: P.SIDE, P.SIDE: P.MOUNT, P.MOUNT: P.BACK}
const ESCAPE := {P.GUARD: P.MOUNT, P.HALF: P.GUARD, P.SIDE: P.GUARD, P.MOUNT: P.HALF, P.BACK: P.GUARD}
const SUBS_TOP := {P.MOUNT: "armlock", P.BACK: "mata-leao"}
const SUBS_BOTTOM := {P.GUARD: "triangulo", P.HALF: "guilhotina"}
const MOVE_TIME := 1.1
const IDLE_LIMIT := 12.0         # s sem nada acontecendo: o arbitro levanta
const HIT_RADIUS := 0.27         # m da mao ao centro da cabeca
const UNANSWERED := 4            # golpes seguidos em quem esta atordoado e nao reage
# forca do soco por posicao: por cima sem quadril bate menos que em pe; montada e a melhor
const POWER := {P.GUARD: 0.35, P.HALF: 0.45, P.SIDE: 0.55, P.MOUNT: 0.65, P.BACK: 0.45}

var a: Fighter
var b: Fighter
var combat: Node                 # CombatSystem
var state := State.NONE
var pos: int = P.GUARD
var top: Fighter
var bottom: Fighter
var time := 0.0
var progress := 0.0              # da finalizacao
var submission := ""
var actor: Fighter               # quem esta tentando algo

var _frame := Transform3D()
var _to: int = P.GUARD
var _swap := false
var _idle := 0.0
var _unanswered := 0
var _pending := {}               # queda em curso: {top, bottom, t}
var _masks := {}                 # corpo -> mascara original
var _prev := {}
var _cooldown := {}
var _hand_v: Array = []

func _init(p_a: Fighter, p_b: Fighter, p_combat: Node) -> void:
	a = p_a
	b = p_b
	combat = p_combat
	process_physics_priority = -5

func _other(f: Fighter) -> Fighter:
	return b if f == a else a

## A queda pegou: daqui a pouco, quem caiu fica por baixo.
func after_takedown(attacker: Fighter) -> void:
	_pending = {"top": attacker, "bottom": _other(attacker), "t": 0.55}

func begin(p_top: Fighter, p_bottom: Fighter, p_pos: int) -> void:
	top = p_top
	bottom = p_bottom
	pos = p_pos
	var at: Vector3 = bottom.ragdoll.bodies["pelvis"].global_position
	var d: Vector3 = bottom.ragdoll.com() - top.ragdoll.com()
	d.y = 0.0
	at.y = 0.0
	at = at.limit_length(Arena.RADIUS - 1.6)
	_frame = Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), at)
	_separate_masks(true)
	for f: Fighter in [top, bottom]:
		f.reach = {}
		f.technique = &""
		f.taken_down = true
		f.set_mode(Fighter.Mode.GROUND)
	_settle()

## Alvos da posicao atual (ou do meio do caminho) para os dois.
func _apply_targets(from: Dictionary, to: Dictionary, u: float, lower: Fighter, upper: Fighter, frame: Transform3D) -> void:
	for side in [["bottom", lower], ["top", upper]]:
		var f: Fighter = side[1]
		var x: Array = from[side[0]]
		var y: Array = to[side[0]]
		var pose := {}
		for n in x[1]:
			pose[n] = (x[1][n] as Quaternion).slerp(y[1][n], u)
		f.ground_root = frame * (x[0] as Transform3D).interpolate_with(y[0], u)
		f.ground_pose = pose

func _settle() -> void:
	if top and bottom:
		top.reach = {}
		bottom.reach = {}
	_unanswered = 0
	state = State.HOLD
	time = 0.0
	actor = null
	submission = ""
	top.on_top = true
	bottom.on_top = false
	var lay := GroundPoses.layout(pos)
	_apply_targets(lay, lay, 0.0, bottom, top, _frame)

func _physics_process(dt: float) -> void:
	if a.ragdoll == null or b.ragdoll == null:
		return
	var edge := {}
	for f: Fighter in [a, b]:
		edge[f] = f.intent.grapple != &"" and f.intent.grapple != _prev.get(f, &"")
		_prev[f] = f.intent.grapple
		_cooldown[f] = maxf(_cooldown.get(f, 0.0) - dt, 0.0)
	if not _pending.is_empty():
		_pending.t -= dt
		if _pending.bottom.mode != Fighter.Mode.FALL or _pending.top.locked:
			_pending = {}
		elif _pending.t <= 0.0:
			begin(_pending.top, _pending.bottom, P.GUARD)
			_pending = {}
	if state == State.NONE:
		_restore_masks()
		return
	if top.mode != Fighter.Mode.GROUND or bottom.mode != Fighter.Mode.GROUND:
		_leave()
		return
	if top.locked:           # gongo: fica onde esta ate o round novo
		return
	time += dt
	_idle += dt
	if edge[bottom] or not bottom.damage.stunned():
		_unanswered = 0
	for f: Fighter in [a, b]:
		f.threat = ""
	if state != State.HOLD and actor != null:
		_other(actor).threat = {State.MOVE: "move", State.SUB: "sub", State.STAND: "stand" if actor == bottom else ""}[state]
	_strikes()
	match state:
		State.HOLD:
			_hold(edge)
		State.MOVE:
			_move(edge)
		State.SUB:
			_sub(dt, edge)
		State.STAND:
			_standup(edge)
	if state != State.NONE and state != State.SUB and _idle > IDLE_LIMIT:
		_stand()

func _hold(edge: Dictionary) -> void:
	for f: Fighter in [top, bottom]:
		if not edge[f] or _cooldown[f] > 0.0 or f.technique != &"":
			continue
		var on_top := f == top
		var what: StringName = f.intent.grapple
		if what == &"takedown" and not on_top and pos not in [P.GUARD, P.HALF]:
			what = &"clinch"
		match what:
			&"takedown":     # S+E: levantar
				if on_top or pos in [P.GUARD, P.HALF]:
					state = State.STAND
					actor = f
					time = 0.0
					f.stamina.spend(4.0)
					return
			&"submit":
				var subs: Dictionary = SUBS_TOP if on_top else SUBS_BOTTOM
				if subs.has(pos):
					state = State.SUB
					actor = f
					submission = subs[pos]
					progress = 0.35
					time = 0.0
					_idle = 0.0
					f.stamina.spend(8.0)
					return
			_:
				var table: Dictionary = PASS if on_top else ESCAPE
				if table.has(pos):
					state = State.MOVE
					actor = f
					_to = table[pos]
					_swap = not on_top and pos == P.GUARD
					time = 0.0
					f.stamina.spend(5.0)
					return

func _resists(f: Fighter) -> bool:
	return f.grapple_skill() >= actor.grapple_skill() - 0.15

func _move(edge: Dictionary) -> void:
	var other := _other(actor)
	if edge[other] and time > 0.05 and _resists(other):
		other.stamina.spend(4.0)
		_cooldown[actor] = 1.5
		_cooldown[other] = 0.5
		_settle()
		return
	var u := smoothstep(0.0, 1.0, time / MOVE_TIME)
	var from := GroundPoses.layout(pos)
	var to := GroundPoses.layout(_to)
	if _swap:
		var turned := Transform3D(_frame.basis.rotated(Vector3.UP, PI), _frame.origin)
		# quem raspa sobe: a pelve de cada um vai direto para o papel novo
		for side in [[bottom, from.bottom, to.top], [top, from.top, to.bottom]]:
			var f: Fighter = side[0]
			var x: Array = side[1]
			var y: Array = side[2]
			f.ground_root = (_frame * (x[0] as Transform3D)).interpolate_with(turned * (y[0] as Transform3D), u)
			var pose := {}
			for n in x[1]:
				pose[n] = (x[1][n] as Quaternion).slerp(y[1][n], u)
			f.ground_pose = pose
	else:
		_apply_targets(from, to, u, bottom, top, _frame)
	for f: Fighter in [top, bottom]:
		var bent := GroundPoses.apply_arc(f.ground_root, f.ground_pose, GroundPoses.arc(u, _swap, (f == bottom) == _swap))
		f.ground_root = bent[0]
		f.ground_pose = bent[1]
	if time < MOVE_TIME:
		return
	if _swap:
		_frame = Transform3D(_frame.basis.rotated(Vector3.UP, PI), _frame.origin)
		var was := top
		top = bottom
		bottom = was
	pos = _to
	_idle = 0.0
	_cooldown[actor] = 0.8
	_cooldown[_other(actor)] = 0.3
	_settle()

func _sub(dt: float, edge: Dictionary) -> void:
	var other := _other(actor)
	progress += 0.3 * actor.stamina.factor() * actor.bjj * dt
	if edge[other] and _cooldown[other] <= 0.0:
		_cooldown[other] = 0.25   # apertar mais rapido que isso nao conta
		progress -= 0.11 * other.stamina.factor() * other.bjj
		other.stamina.spend(1.5)
	actor.stamina.spend(4.0 * dt)
	_animate_sub(other)
	if progress >= 1.0:
		var who := actor
		_reset_state()
		finished.emit(who, "finalizacao")
		state = State.NONE
	elif progress <= 0.0 or time > 10.0:
		actor.reach = {}
		other.reach = {}
		_cooldown[actor] = 3.0
		_idle = 0.0
		_settle()

## Leva os dois da posicao para a pose da finalizacao e aponta as maos.
func _animate_sub(other: Fighter) -> void:
	var u := smoothstep(0.0, 0.8, time)
	_apply_targets(GroundPoses.layout(pos), GroundPoses.submission(submission, progress, time), u, bottom, top, _frame)
	var his := other.ragdoll.bodies
	var head: Vector3 = his["head"].global_position
	match submission:
		"armlock":
			var wrist: Vector3 = his["hand_r"].global_position
			actor.reach = {"l": wrist, "r": wrist}
		"mata-leao":   # um braco por baixo do queixo, o outro atras da cabeca
			var b: Basis = his["chest"].global_basis
			actor.reach = {"r": head - b.z * 0.1 - b.x * 0.12 - b.y * 0.08, "l": head + b.z * 0.14}
			other.reach = {"r": actor.ragdoll.bodies["farm_r"].global_position, "l": actor.ragdoll.bodies["farm_r"].global_position}
		"triangulo":
			actor.reach = {"l": head, "r": head}
		"guilhotina":
			actor.reach = {"r": head - Vector3(0, 0.08, 0), "l": head - Vector3(0, 0.12, 0)}

func _standup(edge: Dictionary) -> void:
	var other := _other(actor)
	if actor == bottom and edge[other] and _resists(other):
		other.stamina.spend(3.0)
		_cooldown[actor] = 1.5
		_settle()
		return
	if time >= (0.4 if actor == top else 0.8):
		_stand()

func _stand() -> void:
	for f: Fighter in [a, b]:
		f.set_mode(Fighter.Mode.GETUP)
	_leave()

func _strikes() -> void:
	var hand: RigidBody3D = null
	if top.technique != &"":
		hand = top.striking_bodies()[0]
		_hand_v.append(hand.linear_velocity.length())
		if _hand_v.size() > 4:
			_hand_v.pop_front()
	else:
		_hand_v.clear()
		return
	if not top.can_hit():
		return
	var head: RigidBody3D = bottom.ragdoll.bodies["head"]
	if hand.global_position.distance_to(head.global_position) > HIT_RADIUS:
		return
	var v: float = _hand_v.max()
	if v < combat.MIN_SPEED:
		return
	top.mark_hit()
	# defender custa gas; exausto, a guarda nao fecha
	var blocked := bottom.intent.defense != FighterIntent.Defense.NONE and bottom.stamina.factor() >= 0.75 and bottom.stamina.burst >= 8.0
	# cabeca presa no chao nao recua: bate mais
	combat.ground_hit(top, bottom, "arm" if blocked else "head", v, POWER[pos])
	if blocked:
		bottom.stamina.spend(7.0)
		_unanswered = 0
	else:
		_idle = 0.0
		note_hit(top)

## Golpe de cima que entrou: conta para o arbitro parar.
func note_hit(who: Fighter) -> void:
	if who != top or not bottom.damage.stunned():
		return
	_unanswered += 1
	if _unanswered >= UNANSWERED:
		var winner := top
		_reset_state()
		finished.emit(winner, "nocaute tecnico")
		state = State.NONE

func _leave() -> void:
	for f: Fighter in [a, b]:
		if f.mode == Fighter.Mode.GROUND:
			f.set_mode(Fighter.Mode.GETUP)
	_reset_state()

func _reset_state() -> void:
	for f: Fighter in [a, b]:
		f.reach = {}
		f.on_top = false
		f.threat = ""
	state = State.NONE
	top = null
	bottom = null
	actor = null
	submission = ""
	_unanswered = 0
	_idle = 0.0

## Ainda sem colisao entre os dois (no chao ou saindo dele).
func masked() -> bool:
	return not _masks.is_empty()

## Round novo: os dois ja foram para os cantos.
func clear() -> void:
	_pending = {}
	_reset_state()
	_separate_masks(false)

func _separate_masks(on: bool) -> void:
	for f: Fighter in [a, b]:
		for body: RigidBody3D in f.ragdoll.bodies.values():
			if on:
				if not _masks.has(body):
					_masks[body] = body.collision_mask
				body.collision_mask = Arena.LAYER_WORLD
			elif _masks.has(body):
				body.collision_mask = _masks[body]
	if not on:
		_masks.clear()

## Depois de levantar, a colisao entre eles so volta quando nenhum corpo esta dentro do outro
## (religar sobreposto arranca as juntas). Enquanto isso, afasta.
func _restore_masks() -> void:
	if _masks.is_empty():
		return
	if not _overlapping():
		_separate_masks(false)
		return
	if a.mode != Fighter.Mode.ACTIVE or b.mode != Fighter.Mode.ACTIVE:
		return
	var d := b.ragdoll.com() - a.ragdoll.com()
	d.y = 0.0
	var away := d.normalized() if d.length() > 0.05 else Vector3.BACK
	var mid := (a.ragdoll.com() + b.ragdoll.com()) * 0.5
	a.pull_home(mid - away * 0.6, 3.0)
	b.pull_home(mid + away * 0.6, 3.0)

func _overlapping() -> bool:
	var space := a.ragdoll.bodies["pelvis"].get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	for body: RigidBody3D in a.ragdoll.bodies.values():
		var q := PhysicsShapeQueryParameters3D.new()
		var shape := body.get_child(0) as CollisionShape3D
		q.shape = shape.shape
		q.transform = shape.global_transform
		q.collision_mask = int(_masks.get(body, 0)) & ~Arena.LAYER_WORLD
		if not space.intersect_shape(q, 1).is_empty():
			return true
	return false
