## Equilibrio: ponto de captura, poligono de apoio e classificacao.
class_name Balance
extends RefCounted

enum State { STABLE, UNSTABLE, STEP, FALL }

const G := 9.8
const MAX_TILT := 60.0

static func capture_point(com: Vector3, vel: Vector3) -> Vector2:
	return Vector2(com.x, com.z) + Vector2(vel.x, vel.z) / sqrt(G / maxf(com.y, 0.3))

## `poly` no formato de Geometry2D.convex_hull (primeiro ponto repetido no fim).
static func dist_to_poly(p: Vector2, poly: PackedVector2Array) -> float:
	if Geometry2D.is_point_in_polygon(p, poly):
		return 0.0
	var best := INF
	for i in poly.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, poly[i], poly[i + 1])))
	return best

static func classify(d: float, base_width: float, tilt_deg: float) -> State:
	if d > 1.5 * base_width or tilt_deg > MAX_TILT:
		return State.FALL
	if d > 0.5 * base_width:
		return State.STEP
	return State.STABLE if d <= 0.0 else State.UNSTABLE
