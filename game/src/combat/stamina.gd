## explosao (burst) volta rapido; folego (gas) e o teto dela.
class_name Stamina
extends RefCounted

var burst := 100.0
var gas := 100.0
var recovery := 1.0

func spend(cost: float) -> void:
	burst = maxf(burst - cost, 0.0)
	gas = maxf(gas - cost * 0.08, 30.0)

## 1.0 cheio; cai quando a explosao fica abaixo de 40.
func factor() -> float:
	return 1.0 if burst >= 40.0 else lerpf(0.6, 1.0, burst / 40.0)

func tick(dt: float) -> void:
	burst = minf(burst + 10.0 * recovery * dt, gas)
