## Detecta o contato dos golpes e resolve impulso e dano. Roda antes dos lutadores no tick.
class_name CombatSystem
extends Node

signal hit(info: Dictionary)

const RESTITUTION := 0.15
const MIN_SPEED := 1.0           # m/s de aproximacao para contar como golpe

var _pairs: Array = []
var _found: Array = []           # acertos do tick, aplicados depois de olhar os dois lados
var grappling: Grappling          # do ultimo par adicionado (a luta tem um so)
var ground: Ground
var _vel := {}                   # corpo -> velocidades dos ultimos passos (mais nova no fim)

func _init() -> void:
	process_physics_priority = -10

func add_pair(a: Fighter, b: Fighter) -> void:
	_pairs.append([a, b])
	_pairs.append([b, a])
	a.opponent = b
	b.opponent = a
	grappling = Grappling.new(a, b)
	add_child(grappling)
	ground = Ground.new(a, b, self)
	add_child(ground)
	grappling.takedown.connect(ground.after_takedown)
	grappling.ground = ground

func _physics_process(_dt: float) -> void:
	for p in _pairs:
		_resolve(p[0], p[1])
	for h in _found:
		_apply(h)
	_found.clear()
	for p in _pairs:
		for b in (p[0] as Fighter).ragdoll.bodies.values():
			if not _vel.has(b):
				_vel[b] = []
			_vel[b].append(b.linear_velocity)
			if _vel[b].size() > 4:
				_vel[b].pop_front()

func _apply(h: Dictionary) -> void:
	(h.attacker as Fighter).ragdoll.bodies["chest"].apply_central_impulse(-h.push)
	h.damage = (h.defender as Fighter).receive_hit(h.body, h.region, h.push, h.impulse, h.quality * (h.attacker as Fighter).power)
	hit.emit(h)

static func region_of(body: String) -> String:
	if body == "head":
		return "head"
	if body in ["chest", "abdomen", "pelvis"]:
		return "body"
	if body.begins_with("thigh") or body.begins_with("shin") or body.begins_with("foot"):
		return "leg_" + body.right(1)
	return "arm"

func _resolve(a: Fighter, d: Fighter) -> void:
	if not a.can_hit():
		return
	for striker in a.striking_bodies():
		for other in striker.get_colliding_bodies():
			var name := String(other.name)
			if d.ragdoll.bodies.get(name) != other:
				continue
			var n: Vector3 = (other.global_position - striker.global_position).normalized()
			var v := 0.0
			var hs: Array = _vel.get(striker, [])
			var ho: Array = _vel.get(other, [])
			for k in mini(hs.size(), ho.size()):
				v = maxf(v, (hs[k] - ho[k]).dot(n))
			if v < MIN_SPEED:
				continue
			var tech: Dictionary = Techniques.DATA[a.technique]
			var m_t: float = other.mass
			var mu: float = tech.mass * m_t / (tech.mass + m_t)
			var j := (1.0 + RESTITUTION) * mu * v * a.stamina.factor()
			# o contato fisico ja transferiu a parte do membro; completa o que falta
			var extra := maxf(j - striker.mass * m_t / (striker.mass + m_t) * v, 0.0)
			var quality := 1.3 if d.is_open() else 1.0
			var region := region_of(name)
			if region == "arm":
				if a.touched_arm:
					continue
				a.touched_arm = true
			else:
				a.mark_hit()

			_found.append({"technique": a.technique, "body": name, "region": region, "speed": v, "impulse": j,
				"push": n * extra, "quality": quality, "attacker": a, "defender": d})
			if region != "arm":
				return

## Soco no chao, medido pela distancia (os corpos nao colidem la).
func ground_hit(a: Fighter, d: Fighter, region: String, v: float, quality: float) -> void:
	var body := "head" if region == "head" else "farm_l"
	var tech: Dictionary = Techniques.DATA[a.technique]
	var m_t: float = d.ragdoll.bodies[body].mass
	var j: float = (1.0 + RESTITUTION) * tech.mass * m_t / (tech.mass + m_t) * v * a.stamina.factor()
	_found.append({"technique": a.technique, "body": body, "region": region, "speed": v, "impulse": j,
		"push": Vector3.DOWN * j * 0.5, "quality": quality, "attacker": a, "defender": d})

## Depois de teleportar os lutadores, as velocidades guardadas nao valem mais.
func clear_history() -> void:
	_vel.clear()
	_found.clear()
	if grappling:
		grappling.clear()
	if ground:
		ground.clear()
