## Carreira: so dados e regras, sem cena. Salva em JSON.
class_name Career
extends RefCounted

const VERSION := 1
const ATTRS := ["striking", "power", "wrestling", "bjj", "cardio", "chin"]
const ORGS := [["Liga Principal", 1500.0], ["Liga Nacional", 1200.0], ["Circuito Regional", 0.0]]
const CAMPS := {"cardio": "gas para tres rounds", "wrestling": "defesa de queda", "striking": "trocacao", "bjj": "chao"}
const STYLE_ATTRS := {
	"boxeador": {"striking": 55, "power": 48}, "chutador": {"striking": 52, "cardio": 50},
	"pressao": {"power": 52, "chin": 52}, "contra-golpeador": {"striking": 55, "chin": 45},
	"wrestler": {"wrestling": 58, "bjj": 48},
}
const FIRST := ["Caio", "Bruno", "Davi", "Enzo", "Igor", "Jonas", "Levi", "Mauro", "Nilo", "Otto", "Raul", "Saulo", "Tadeu", "Vitor", "Yuri"]
const LAST := ["Barros", "Cardoso", "Duarte", "Farias", "Galvao", "Lacerda", "Moraes", "Nogueira", "Pacheco", "Queiroz", "Rangel", "Seixas", "Toledo", "Valente"]

var name := ""
var style := "boxeador"
var attrs := {}
var fame := 0.0
var money := 0.0
var weeks := 0                   # idade = 22 + weeks / 52
var injury := 0                  # semanas
var wear := 0.0                  # desgaste que nao volta
var rating := 1000.0
var retired := false
var record := {"w": 0, "l": 0, "d": 0}
var history: Array = []          # {opponent, result, method, week, org}
var roster: Array = []           # os outros lutadores
var fight := {}                  # luta marcada: {opponent, weeks, camp, purse}

var _rng: SimRng

static func create(p_name: String, p_style: String, seed_value: int) -> Career:
	var c := Career.new()
	c.name = p_name
	c.style = p_style
	c._rng = SimRng.new(seed_value)
	for a in ATTRS:
		c.attrs[a] = float(STYLE_ATTRS[p_style].get(a, 40))
	for i in 30:
		var level := i / 29.0
		var s: String = STYLE_ATTRS.keys()[c._int(STYLE_ATTRS.size())]
		var o := {"name": "%s %s" % [FIRST[c._int(FIRST.size())], LAST[c._int(LAST.size())]], "style": s,
			"rating": roundf(880.0 + level * 850.0), "attrs": {}}
		for a in ATTRS:
			o.attrs[a] = clampf(roundf(28.0 + level * 55.0 + c._int(13) - 6 + (6 if STYLE_ATTRS[s].has(a) else 0)), 15.0, 95.0)
		c.roster.append(o)
	return c

func _int(n: int) -> int:
	return mini(int(_rng.next_float() * n), n - 1)

func age() -> int:
	return 22 + weeks / 52

## Posicao entre os 31 (1 = campeao).
func rank() -> int:
	return 1 + roster.filter(func(o): return o.rating > rating).size()

func org() -> String:
	for o in ORGS:
		if rating >= o[1]:
			return o[0]
	return ORGS[-1][0]

## Tres nomes perto do seu nivel; o ultimo e o mais dificil. Nao gasta sorteio.
func offers() -> Array:
	var order := range(roster.size())
	order.sort_custom(func(i, j): return absf(roster[i].rating - rating - 40.0) < absf(roster[j].rating - rating - 40.0))
	var near: Array = order.slice(0, 3)
	near.sort_custom(func(i, j): return roster[i].rating < roster[j].rating)
	return near.map(func(i): return {"opponent": i, "weeks": 4 + (i + history.size()) % 4,
		"purse": roundf((roster[i].rating - 700.0) * (1.0 + fame / 100.0))})

func accept(offer: Dictionary, camp: String) -> void:
	fight = offer.duplicate()
	fight.camp = camp

func opponent() -> Dictionary:
	return {} if fight.is_empty() else roster[int(fight.opponent)]

func weeks_left() -> int:
	return 0 if fight.is_empty() else int(fight.weeks)

## "treinar:<atributo>", "sparring", "descansar" ou "midia". Devolve o que aconteceu.
func week(action: String) -> String:
	weeks += 1
	if not fight.is_empty():
		fight.weeks = maxi(int(fight.weeks) - 1, 0)
	var healing := 2 if action == "descansar" else 1
	var hurt := injury > 0
	injury = maxi(injury - healing, 0)
	_decline()
	if action == "descansar":
		return "descansou"
	if action == "midia":
		fame = minf(fame + 3.0, 100.0)
		return "apareceu na midia"
	if hurt:
		return "lesionado: nao rendeu"
	if action == "sparring":
		for a in ["striking", "wrestling", "bjj", "chin"]:
			_train(a, 0.7)
		if _rng.next_float() < 0.08:
			injury = 2 + _int(4)
			return "se machucou no sparring (%d semanas)" % injury
		return "fez sparring"
	var attr := action.get_slice(":", 1)
	_train(attr, 1.6)
	return "treinou %s" % attr

## Quanto mais alto o atributo, mais devagar sobe; depois dos 32 quase nao sobe.
func _train(attr: String, gain: float) -> void:
	var older := 0.35 if age() >= 32 else 1.0
	attrs[attr] = minf(attrs[attr] + gain * (100.0 - attrs[attr]) / 60.0 * older, 99.0)

func _decline() -> void:
	if age() >= 33:
		for a in ["cardio", "power", "chin"]:
			attrs[a] = maxf(attrs[a] - 0.04 * (age() - 32), 15.0)
	if age() >= 40:
		retired = true

## Atributos na noite da luta: camp ajuda, desgaste e lesao atrapalham.
func fight_attrs() -> Dictionary:
	var out := attrs.duplicate()
	if fight.has("camp"):
		out[fight.camp] = minf(out[fight.camp] + 8.0, 99.0)
	out.chin = maxf(out.chin - wear, 10.0)
	if injury > 0:
		for a in ATTRS:
			out[a] *= 0.85
	return out

static func _strength(a: Dictionary) -> float:
	return a.striking * 1.2 + a.power + a.wrestling + a.bjj * 0.8 + a.cardio + a.chin

## Resolve a luta marcada sem jogar. Devolve {result: 1/0/-1, method}.
func simulate_fight() -> Dictionary:
	var me := fight_attrs()
	var him: Dictionary = opponent().attrs
	var chance := 1.0 / (1.0 + exp(-(_strength(me) - _strength(him)) / 40.0))
	var roll := _rng.next_float()
	var result := 0 if absf(roll - chance) < 0.015 else (1 if roll < chance else -1)
	var winner: Dictionary = me if result >= 0 else him
	var how := _rng.next_float()
	var method := "decisao"
	if result != 0 and how < winner.power / 220.0:
		method = "nocaute"
	elif result != 0 and how < winner.power / 220.0 + winner.bjj / 420.0:
		method = "finalizacao"
	apply_result(result, method)
	return {"result": result, "method": method}

## Fecha a luta marcada (simulada ou jogada).
func apply_result(result: int, method: String) -> void:
	var o := opponent()
	var expected := 1.0 / (1.0 + pow(10.0, (o.rating - rating) / 400.0))
	var bonus := 1.25 if method != "decisao" else 1.0
	var delta := roundf(110.0 * ((result + 1) / 2.0 - expected) * bonus)
	history.append({"opponent": o.name, "result": result, "method": method, "week": weeks, "org": org()})
	rating = maxf(rating + delta, 700.0)
	o.rating = maxf(o.rating - delta * 0.5, 700.0)
	record[["l", "d", "w"][result + 1]] += 1
	fame = clampf(fame + result * 5.0 * bonus + 1.0, 0.0, 100.0)
	money += fight.purse * (2.0 if result > 0 else 1.0)
	wear = minf(wear + (4.0 if result < 0 and method == "nocaute" else 1.0), 40.0)
	injury = maxi(injury, (3 + _int(6)) if result < 0 and method != "decisao" else _int(3))
	fight = {}
	_world()
	if wear >= 30.0:
		retired = true

## Os outros tambem lutam.
func _world() -> void:
	for i in 6:
		var a: Dictionary = roster[_int(roster.size())]
		var b: Dictionary = roster[_int(roster.size())]
		if a == b:
			continue
		var p := 1.0 / (1.0 + pow(10.0, (b.rating - a.rating) / 400.0))
		var d := roundf(30.0 * ((1.0 if _rng.next_float() < p else 0.0) - p))
		a.rating += d
		b.rating -= d

func to_dict() -> Dictionary:
	return {"version": VERSION, "name": name, "style": style, "attrs": attrs, "fame": fame, "money": money,
		"weeks": weeks, "injury": injury, "wear": wear, "rating": rating, "retired": retired, "record": record,
		"history": history, "roster": roster, "fight": fight, "rng": str(_rng.get_state())}

static func from_dict(d: Dictionary) -> Career:
	var c := Career.new()
	for k in ["name", "style", "attrs", "fame", "money", "wear", "rating", "retired", "history", "roster", "fight"]:
		c.set(k, d[k])
	c.weeks = int(d.weeks)
	c.injury = int(d.injury)
	for k in ["w", "l", "d"]:
		c.record[k] = int(d.record[k])
	for h in c.history:
		h.result = int(h.result)
		h.week = int(h.week)
	if not c.fight.is_empty():
		c.fight.opponent = int(c.fight.opponent)
		c.fight.weeks = int(c.fight.weeks)
	c._rng = SimRng.new(0)
	c._rng.set_state(int(d.rng))
	return c

## Grava num temporario e renomeia: queda de energia nao estraga o save anterior.
func save(path: String) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "\t", true, true))
	f.close()
	return DirAccess.rename_absolute(tmp, path) == OK

static func load_from(path: String) -> Career:
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return null
	if int(json.data.get("version", 0)) != VERSION or not json.data.has("rng"):
		return null
	return from_dict(json.data)
