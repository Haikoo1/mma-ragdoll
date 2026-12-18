## Placar 10-9 por round: dano causado e quedas.
class_name Scoring
extends RefCounted

const DRAW_MARGIN := 0.1         # diferenca relativa de dano que ainda e empate

static func round_score(dmg_a: float, dmg_b: float, kd_by_a: int, kd_by_b: int) -> Array:
	var pa: float = dmg_a + kd_by_a * 60.0
	var pb: float = dmg_b + kd_by_b * 60.0
	if absf(pa - pb) <= DRAW_MARGIN * maxf(pa, pb):
		return [10, 10]
	# so conta a queda a favor de quem ganhou o round
	var diff := maxi((kd_by_a - kd_by_b) if pa > pb else (kd_by_b - kd_by_a), 0)
	var loser := 9 - mini(diff, 2)
	return [10, loser] if pa > pb else [loser, 10]
