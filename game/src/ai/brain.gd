## Adversario por utilidade: ve o outro com atraso, escolhe distancia, defesa e golpe.
## So produz intencao e pede golpes; quem move o corpo e o Fighter.
class_name Brain
extends RefCounted

const REACTION := 0.25           # s de atraso para perceber um golpe
# chao: acoes por segundo (passar/escapar), chance de defender, finalizar, levantar, socar
const GROUND := {
	"boxeador": {"act": 0.35, "defend": 0.4, "sub": 0.04, "stand": 0.5, "punch": 0.9},
	"chutador": {"act": 0.35, "defend": 0.55, "sub": 0.05, "stand": 0.5, "punch": 0.7},
	"pressao": {"act": 0.45, "defend": 0.45, "sub": 0.08, "stand": 0.15, "punch": 1.2},
	"contra-golpeador": {"act": 0.35, "defend": 0.5, "sub": 0.08, "stand": 0.35, "punch": 0.7},
	"wrestler": {"act": 0.7, "defend": 0.7, "sub": 0.2, "stand": 0.05, "punch": 0.8},
}
# dist: onde gosta de ficar; rate: golpes por segundo; block: chance de defender o que viu
const STYLES := {
	"boxeador": {"dist": 0.9, "rate": 1.15, "block": 0.55, "counter": 1.0, "clinch": 0.05, "shoot": 0.02, "sprawl": 0.45, "w": {&"jab": 4.0, &"cross": 3.0, &"hook": 2.0, &"low_kick": 0.3}},
	"chutador": {"dist": 0.92, "rate": 1.45, "block": 0.55, "counter": 1.0, "clinch": 0.03, "shoot": 0.02, "sprawl": 0.45, "w": {&"jab": 2.0, &"cross": 1.5, &"low_kick": 3.0, &"mid_kick": 2.0, &"high_kick": 1.0}},
	"pressao": {"dist": 0.82, "rate": 1.0, "block": 0.25, "counter": 1.0, "clinch": 0.12, "shoot": 0.06, "sprawl": 0.4, "w": {&"jab": 3.0, &"cross": 2.0, &"hook": 2.0, &"low_kick": 1.0}},
	"contra-golpeador": {"dist": 0.95, "rate": 0.8, "block": 0.55, "counter": 1.25, "clinch": 0.03, "shoot": 0.03, "sprawl": 0.5, "w": {&"jab": 2.0, &"cross": 4.0, &"hook": 1.0, &"low_kick": 1.0}},
	"wrestler": {"dist": 0.85, "rate": 0.9, "block": 0.45, "counter": 1.0, "clinch": 0.3, "shoot": 0.3, "sprawl": 0.7, "w": {&"jab": 3.0, &"cross": 2.0, &"hook": 1.0, &"low_kick": 0.5}},
}

var style: Dictionary
var _floor: Dictionary
var _threat_seen := 0.0
var _guarding := false
var _punch_seen := false
var _rng: SimRng
var _seen := 0.0                 # ha quanto tempo o golpe do outro esta visivel
var _decided := false
var _last_attack := 0
var _block_left := 0.0
var _side := 0.0
var _side_left := 0.0
var _counter_left := 0.0         # janela logo depois do golpe do outro
var _shoot_seen := 0.0           # ha quanto tempo a queda do outro esta visivel
var _tap := 0.0                  # espera entre apertos para escapar

func _init(name: String, seed_value: int) -> void:
	style = STYLES[name]
	_floor = GROUND[name]
	_rng = SimRng.new(seed_value)

func think(me: Fighter, foe: Fighter, dt: float) -> void:
	var intent := me.intent
	intent.move = Vector2.ZERO
	intent.defense = FighterIntent.Defense.NONE
	intent.grapple = &""
	if me.locked:
		return
	_tap -= dt
	if me.mode == Fighter.Mode.GROUND:
		_on_ground(me, foe, dt)
		return
	# agarrado: fica apertando para escapar
	if me.mode == Fighter.Mode.GRABBED:
		if _tap <= 0.0:
			_tap = 0.45 - 0.25 * style.sprawl
			intent.grapple = &"clinch"
		return
	# segurando: bate com a direita ou derruba
	if me.mode == Fighter.Mode.CLINCH:
		if _rng.next_float() < style.shoot * 2.0 * dt:
			intent.grapple = &"takedown"
		elif me.technique == &"" and _rng.next_float() < style.rate * dt:
			me.attack(&"cross")
		return
	# viu a queda vindo: sprawl, se perceber a tempo
	if foe.mode == Fighter.Mode.SHOOT:
		var antes := _shoot_seen
		_shoot_seen += dt
		if antes < REACTION and _shoot_seen >= REACTION and _rng.next_float() < style.sprawl:
			intent.grapple = &"clinch"
			return
	else:
		_shoot_seen = 0.0
	if me.locked or me.mode != Fighter.Mode.ACTIVE:
		return
	var delta := foe.ragdoll.com() - me.ragdoll.com()
	var dist := Vector2(delta.x, delta.z).length()
	# com o outro no chao, afasta e espera o arbitro
	if foe.mode in [Fighter.Mode.FALL, Fighter.Mode.GETUP, Fighter.Mode.KO]:
		intent.move = Vector2(0, -1) if dist < 1.6 else Vector2.ZERO
		return

	if foe.attack_count != _last_attack:
		if _decided:
			_counter_left = 0.6
		_last_attack = foe.attack_count
		_seen = 0.0
		_decided = false
	if foe.technique != &"":
		_seen += dt
		if _seen >= REACTION and not _decided:
			_decided = true
			if dist < 1.3 and _rng.next_float() < style.block:
				_block_left = 0.35
	else:
		if _decided:
			_counter_left = 0.6
		_seen = 0.0
		_decided = false
	if _block_left > 0.0:
		_block_left -= dt
		intent.defense = FighterIntent.Defense.BLOCK_HIGH
		return

	_side_left -= dt
	if _side_left <= 0.0:
		_side_left = 0.6 + _rng.next_float()
		_side = [-1.0, 0.0, 0.0, 1.0][int(_rng.next_float() * 4.0) % 4] * 0.6
	if dist > style.dist + 0.08:
		intent.move = Vector2(0, 1)
	elif dist < style.dist - 0.15:
		intent.move = Vector2(0, -1)
	else:
		intent.move = Vector2(_side, 0)

	_counter_left -= dt
	var rate: float = style.rate * me.stamina.factor() * me.stamina.factor()
	if _counter_left > 0.0:
		rate *= style.counter
	if dist < 1.0 and me.technique == &"" and foe.mode == Fighter.Mode.ACTIVE:
		if _rng.next_float() < style.shoot * dt:
			intent.grapple = &"takedown"
			return
		if _rng.next_float() < style.clinch * dt:
			intent.grapple = &"clinch"
			return
	if me.technique == &"" and _rng.next_float() < rate * dt:
		var tech := _pick(dist)
		if tech != &"":
			me.attack(tech)

## Sorteio pesado entre os golpes que alcancam dali.
func _pick(dist: float) -> StringName:
	var options := {}
	var sum := 0.0
	for t in style.w:
		var reach: float = Techniques.DATA[t].range
		if dist <= reach + 0.12 and dist >= reach - 0.3:
			options[t] = style.w[t]
			sum += style.w[t]
	var r := _rng.next_float() * sum
	for t in options:
		r -= options[t]
		if r <= 0.0:
			return t
	return &""

## No chao: defende o que percebeu a tempo; senao passa, escapa, soca, finaliza ou levanta.
func _on_ground(me: Fighter, foe: Fighter, dt: float) -> void:
	var intent := me.intent
	# por baixo: fecha a guarda contra o soco que percebeu
	if not me.on_top:
		if foe.technique == &"":
			_punch_seen = false
			_guarding = false
		elif not _punch_seen:
			_punch_seen = true
			_guarding = _rng.next_float() < _floor.defend
		if _guarding:
			intent.defense = FighterIntent.Defense.BLOCK_HIGH
	if me.threat != "":
		_threat_seen += dt
		if me.threat == "sub":       # finalizacao: aperta sem parar
			if _threat_seen >= REACTION and _tap <= 0.0:
				# aperto irregular: quem defende mal nao acompanha
				_tap = (0.68 - 0.35 * _floor.defend) * (0.6 + 0.8 * _rng.next_float())
				intent.grapple = &"clinch"
		elif _threat_seen >= REACTION and _threat_seen - dt < REACTION and _rng.next_float() < _floor.defend:
			intent.grapple = &"clinch"
		return
	_threat_seen = 0.0
	var stamina := me.stamina.factor()
	if _rng.next_float() < _floor.sub * stamina * dt:
		intent.grapple = &"submit"
	elif _rng.next_float() < _floor.stand * dt:
		intent.grapple = &"takedown"
	elif _rng.next_float() < _floor.act * stamina * dt:
		intent.grapple = &"clinch"
	elif me.on_top and me.technique == &"" and _rng.next_float() < _floor.punch * stamina * dt:
		me.attack(&"cross" if _rng.next_float() < 0.6 else &"jab")
