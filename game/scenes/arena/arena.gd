## Arena: lona, grade octogonal, postes, refletores e publico. Sem camera (quem mostra decide).
## A colisao sao as mesmas caixas de sempre; o resto e so visual.
class_name Arena
extends Node3D

const RADIUS := 4.5          # centro ate o meio de cada parede, m
const HEIGHT := 1.8
const THICKNESS := 0.3
const LAYER_WORLD := 1

const FENCE := "shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix;
void fragment() {
	vec2 p = UV * vec2(34.0, 17.0);
	float a = abs(fract(p.x + p.y) - 0.5);
	float b = abs(fract(p.x - p.y) - 0.5);
	ALBEDO = vec3(0.55, 0.57, 0.6);
	ALPHA = min(a, b) < 0.045 ? 0.55 : 0.0;
}"

func _ready() -> void:
	_environment()
	_static_box(Vector3(12, 1, 12), Transform3D(Basis(), Vector3(0, -0.5, 0)), Color(0.06, 0.06, 0.07))
	_canvas()
	var side := 2.0 * RADIUS * tan(PI / 8.0) + THICKNESS
	var fence := ShaderMaterial.new()
	fence.shader = Shader.new()
	(fence.shader as Shader).code = FENCE
	for k in 8:
		var b := Basis(Vector3.UP, TAU * k / 8.0)
		var at := b * Vector3(0, HEIGHT / 2.0, RADIUS + THICKNESS / 2.0)
		_collider(Vector3(side, HEIGHT, THICKNESS), Transform3D(b, at))
		var net := QuadMesh.new()
		net.size = Vector2(side - THICKNESS, HEIGHT)
		net.material = fence
		_mesh(net, Transform3D(b, b * Vector3(0, HEIGHT / 2.0, RADIUS + 0.02)))
		_box(Vector3(side - THICKNESS, 0.14, 0.16), Transform3D(b, b * Vector3(0, HEIGHT, RADIUS + 0.06)), Color(0.05, 0.05, 0.06))
		var corner := Basis(Vector3.UP, TAU * (k + 0.5) / 8.0)
		var post := CylinderMesh.new()
		post.top_radius = 0.09
		post.bottom_radius = 0.09
		post.height = HEIGHT + 0.12
		var colors := [Color(0.1, 0.22, 0.7), Color(0.08, 0.08, 0.09), Color(0.65, 0.08, 0.08), Color(0.08, 0.08, 0.09)]
		post.material = _mat(colors[k % 4])
		_mesh(post, Transform3D(Basis(), corner * Vector3(0, post.height / 2.0, RADIUS / cos(PI / 8.0) + 0.05)))
	_crowd()

func _environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.015, 0.025)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.72)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 35, 0)
	sun.light_energy = 0.8
	sun.shadow_enabled = true
	add_child(sun)
	for x in [-3.0, 3.0]:
		var spot := SpotLight3D.new()
		spot.position = Vector3(x, 5.0, x * 0.6)
		spot.light_color = Color(1.0, 0.95, 0.88)
		spot.light_energy = 3.0
		spot.spot_range = 12.0
		spot.spot_angle = 45.0
		add_child(spot)
		spot.look_at_from_position(spot.position, Vector3.ZERO)

## Lona: octogono claro com um anel e o centro marcados.
func _canvas() -> void:
	for layer in [[RADIUS / cos(PI / 8.0), Color(0.52, 0.53, 0.56), 0.004], [1.55, Color(0.13, 0.16, 0.3), 0.006], [1.38, Color(0.55, 0.56, 0.58), 0.008]]:
		var disc := CylinderMesh.new()
		disc.top_radius = layer[0]
		disc.bottom_radius = layer[0]
		disc.height = 0.002
		disc.radial_segments = 8
		disc.material = _mat(layer[1], 0.9)
		_mesh(disc, Transform3D(Basis(Vector3.UP, PI / 8.0), Vector3(0, layer[2], 0)))

## Publico simplificado: um unico MultiMesh em arquibancada.
func _crowd() -> void:
	var body := CapsuleMesh.new()
	body.radius = 0.2
	body.height = 0.8
	body.radial_segments = 6
	body.rings = 2
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	body.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = body
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var spots: Array = []
	for row in 5:
		var r := 7.0 + row * 0.8
		var count := int(TAU * r / 0.55)
		for i in count:
			var a := TAU * i / count + rng.randf() * 0.04
			spots.append(Vector3(cos(a) * r, -0.1 + row * 0.45 + rng.randf() * 0.1, sin(a) * r))
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis(), spots[i]))
		mm.set_instance_color(i, Color.from_hsv(rng.randf(), 0.35, rng.randf_range(0.05, 0.2)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	add_child(node)

static func _mat(color: Color, rough := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m

func _mesh(mesh: Mesh, at: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = at
	add_child(mi)

func _box(size: Vector3, at: Transform3D, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(color)
	_mesh(mesh, at)

func _collider(size: Vector3, at: Transform3D) -> void:
	var body := StaticBody3D.new()
	body.transform = at
	body.collision_layer = LAYER_WORLD
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	add_child(body)

func _static_box(size: Vector3, at: Transform3D, color: Color) -> void:
	_collider(size, at)
	_box(size, at, color)
