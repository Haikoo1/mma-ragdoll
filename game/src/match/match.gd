## A luta: cria os dois, conta rounds, arbitra e pontua. a = canto azul, b = canto vermelho.
class_name Match
extends Node

enum State { FIGHT, REST, OVER }

signal finished(winner: Fighter, method: String)

const CORNERS := [[Vector3(0, 0, 1.2), 0.0, 2, 5], [Vector3(0, 0, -1.2), PI, 4, 3]]
const MAX_KNOCKDOWNS := 3        # no mesmo round: nocaute tecnico
const TAKEDOWN_POINTS := 15.0     # grappling efetivo no placar do round

var rounds := 3
var round_time := 60.0
var rest_time := 8.0

var a: Fighter
var b: Fighter
var combat: CombatSystem
var state := State.FIGHT
var round_number := 1
var clock := 0.0                 # tempo no estado atual
var cards: Array = []            # [pontos a, pontos b] por round
var winner: Fighter              # null = empate
var method := ""
var damage_done := {}            # do round
var knockdowns := {}             # quedas que cada um causou no round
var _down := {}

func _ready() -> void:
	combat = CombatSystem.new()
	add_child(combat)
	var list: Array = []
	for c in CORNERS:
		var f := Fighter.new()
		add_child(f)
		f.spawn(c[0], c[1], c[2], c[3])
		list.append(f)
	a = list[0]
	b = list[1]
	combat.add_pair(a, b)
	a.look_at_target = b.ragdoll.bodies["pelvis"]
	b.look_at_target = a.ragdoll.bodies["pelvis"]
	combat.hit.connect(func(h): damage_done[h.attacker] += h.damage)
	combat.grappling.takedown.connect(func(f): damage_done[f] += TAKEDOWN_POINTS)
	combat.ground.finished.connect(_finish)
	_clear_round()

func _clear_round() -> void:
	damage_done = {a: 0.0, b: 0.0}
	knockdowns = {a: 0, b: 0}
	_down = {a: false, b: false}

func other(f: Fighter) -> Fighter:
	return b if f == a else a

func count_knockdown(fallen: Fighter) -> void:
	knockdowns[other(fallen)] += 1

func total(i: int) -> int:
	return cards.reduce(func(s, c): return s + c[i], 0)

func _physics_process(dt: float) -> void:
	if state == State.OVER:
		return
	clock += dt
	if state == State.REST:
		if clock >= rest_time:
			_start_round()
		return
	for f: Fighter in [a, b]:
		# queda por takedown nao e knockdown
		var down := (f.mode == Fighter.Mode.FALL or f.mode == Fighter.Mode.GETUP) and not f.taken_down
		if down and not _down[f]:
			count_knockdown(f)
		_down[f] = down
	for f: Fighter in [a, b]:
		if f.mode == Fighter.Mode.KO:
			_finish(other(f), "nocaute")
			return
		if knockdowns[f] >= MAX_KNOCKDOWNS:
			_finish(f, "nocaute tecnico")
			return
	if clock >= round_time:
		_end_round()

func _end_round() -> void:
	cards.append(Scoring.round_score(damage_done[a], damage_done[b], knockdowns[a], knockdowns[b]))
	if round_number >= rounds:
		var pa := total(0)
		var pb := total(1)
		_finish(a if pa > pb else (b if pb > pa else null), "decisao")
		return
	state = State.REST
	clock = 0.0
	a.locked = true
	b.locked = true

func _start_round() -> void:
	round_number += 1
	state = State.FIGHT
	clock = 0.0
	_clear_round()
	var list := [a, b]
	for i in 2:
		list[i].reset(CORNERS[i][0], CORNERS[i][1])
	combat.clear_history()

func _finish(who: Fighter, how: String) -> void:
	state = State.OVER
	winner = who
	method = how
	a.locked = true
	b.locked = true
	finished.emit(who, how)
