## Dano localizado. Recebe impulso (Ns) e qualidade; nao mexe no corpo.
class_name DamageModel
extends RefCounted

const PER_NS := {"head": 4.0, "body": 3.2, "leg": 4.2, "arm": 0.6}
const KO := 100.0
const STUN := 55.0
const TRAUMA_DECAY := 16.0       # por segundo

var trauma := 0.0                # agudo, na cabeca
var wear := 0.0                  # acumulado na luta, baixa o limiar
var body := 0.0
var legs := {"l": 0.0, "r": 0.0}
var knocked_out := false
var toughness := 1.0             # queixo

## region: "head", "body", "leg_l", "leg_r" ou "arm". Devolve o dano causado.
func apply(region: String, impulse: float, quality: float) -> float:
	var kind := region.get_slice("_", 0)
	var dmg: float = impulse * quality * PER_NS[kind] / toughness
	match kind:
		"head":
			trauma += dmg
			wear += dmg * 0.06
			knocked_out = knocked_out or trauma >= KO - wear
		"body":
			body += dmg
		"leg":
			legs[region.get_slice("_", 1)] += dmg
	return dmg

func stunned() -> bool:
	return trauma >= STUN - wear * 0.5

func leg_strength(side: String) -> float:
	return clampf(1.0 - legs[side] / 300.0, 0.45, 1.0)

func tick(dt: float) -> void:
	trauma = maxf(trauma - TRAUMA_DECAY * dt, 0.0)
