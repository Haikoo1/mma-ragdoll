## So a aparencia: troca as caixas por formas arredondadas, com pele, calcao e luvas.
## Colisao, massa e juntas ficam como estavam.
class_name FighterSkin
extends RefCounted

const LOOKS := [
	{"skin": Color(0.80, 0.58, 0.44), "trunks": Color(0.10, 0.22, 0.65), "gloves": Color(0.12, 0.30, 0.85), "hair": Color(0.10, 0.07, 0.05)},
	{"skin": Color(0.48, 0.31, 0.22), "trunks": Color(0.62, 0.08, 0.08), "gloves": Color(0.82, 0.12, 0.10), "hair": Color(0.04, 0.03, 0.02)},
]

static var _mats := {}

static func mat(color: Color, rough := 0.65) -> StandardMaterial3D:
	var key := "%s %f" % [color, rough]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		_mats[key] = m
	return _mats[key]

static func _put(body: Node3D, mesh: Mesh, color: Color, at := Vector3.ZERO, scale := Vector3.ONE, rough := 0.65) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mesh.surface_set_material(0, mat(color, rough)) if mesh is ArrayMesh else mesh.set("material", mat(color, rough))
	mi.mesh = mesh
	mi.position = at
	mi.scale = scale
	body.add_child(mi)
	return mi

## Capsula no eixo Y ocupando a caixa do corpo.
static func _capsule(radius: float, height: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = maxf(height, radius * 2.0)
	m.radial_segments = 16
	m.rings = 4
	return m

static func _ball(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 16
	m.rings = 8
	return m

static func dress(f: Fighter, look: Dictionary) -> void:
	var skin: Color = look.skin
	for n in f.ragdoll.bodies:
		var body: RigidBody3D = f.ragdoll.bodies[n]
		for c in body.get_children():
			if c is MeshInstance3D:
				body.remove_child(c)
				c.queue_free()
		var s: Vector3 = RigSpec.BODIES[n][1]
		var part: String = n.trim_suffix("_l").trim_suffix("_r")
		match part:
			"head":
				var r := s.y * 0.48
				_put(body, _ball(r), skin, Vector3.ZERO, Vector3(0.86, 1.0, 0.94))
				_put(body, _ball(r * 0.98), look.hair, Vector3(0, r * 0.22, r * 0.14), Vector3(0.9, 0.86, 0.94), 0.9)
				for x in [-1.0, 1.0]:
					_put(body, _ball(r * 0.11), Color(0.05, 0.04, 0.04), Vector3(x * r * 0.32, r * 0.08, -r * 0.86), Vector3.ONE, 0.3)
					_put(body, _ball(r * 0.2), skin, Vector3(x * r * 0.86, 0, 0), Vector3(0.5, 1.0, 0.7))
				_put(body, _ball(r * 0.14), skin, Vector3(0, -r * 0.16, -r * 0.92))
				_put(body, _capsule(r * 0.45, r * 1.5), skin, Vector3(0, -r * 0.85, 0.01))   # pescoco
			"chest":
				_put(body, _capsule(s.z * 0.52, s.x * 0.98), skin, Vector3(0, s.y * 0.1, 0)).rotation.z = PI / 2.0
				_put(body, _capsule(s.x * 0.36, s.y * 1.15), skin, Vector3(0, -s.y * 0.08, 0), Vector3(1.0, 1.0, s.z * 0.5 / (s.x * 0.36)))
			"abdomen":
				_put(body, _capsule(s.x * 0.40, s.y * 1.5), skin, Vector3.ZERO, Vector3(1.0, 1.0, s.z * 0.5 / (s.x * 0.40)))
			"pelvis":
				_put(body, _capsule(s.x * 0.47, s.y * 1.45), look.trunks, Vector3.ZERO, Vector3(1.0, 1.0, s.z * 0.54 / (s.x * 0.47)), 0.45)
				_put(body, _capsule(s.x * 0.47, s.x * 0.96), Color(0.93, 0.93, 0.9), Vector3(0, s.y * 0.42, 0), Vector3(1.0, 0.14, s.z * 0.56 / (s.x * 0.47)), 0.4)
			"uarm":
				_put(body, _capsule(s.x * 0.56, s.y * 1.18), skin)
				_put(body, _ball(s.x * 0.72), skin, Vector3(0, s.y * 0.42, 0))      # ombro
			"farm":
				_put(body, _capsule(s.x * 0.52, s.y * 1.12), skin)
			"hand":
				var r := maxf(s.x, s.z) * 0.68
				_put(body, _ball(r), look.gloves, Vector3(0, -s.y * 0.08, 0), Vector3(0.95, 1.15, 1.0), 0.35)
				_put(body, _capsule(r * 0.62, r * 1.3), Color(0.93, 0.93, 0.9), Vector3(0, s.y * 0.42, 0))
			"thigh":
				_put(body, _capsule(s.x * 0.54, s.y * 1.16), skin)
				_put(body, _capsule(s.x * 0.60, s.y * 0.72), look.trunks, Vector3(0, s.y * 0.2, 0), Vector3.ONE, 0.45)
			"shin":
				_put(body, _capsule(s.x * 0.50, s.y * 1.12), skin)
				_put(body, _ball(s.x * 0.55), skin, Vector3(0, s.y * 0.47, 0))       # joelho
			"foot":
				_put(body, _capsule(s.x * 0.50, s.z * 1.04), skin, Vector3.ZERO, Vector3(1.0, 1.0, 0.8)).rotation.x = PI / 2.0
