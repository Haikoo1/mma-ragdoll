## Arena cinza: chao, cage octogonal, luz. Sem camera (quem mostra decide).
class_name Arena
extends Node3D

const RADIUS := 4.5          # centro ate o meio de cada parede, m
const HEIGHT := 1.8
const THICKNESS := 0.3
const LAYER_WORLD := 1

func _ready() -> void:
	_static_box(Vector3(12, 1, 12), Transform3D(Basis(), Vector3(0, -0.5, 0)), Color(0.55, 0.55, 0.55))
	var side := 2.0 * RADIUS * tan(PI / 8.0) + THICKNESS
	for k in 8:
		var b := Basis(Vector3.UP, TAU * k / 8.0)
		var at := b * Vector3(0, HEIGHT / 2.0, RADIUS + THICKNESS / 2.0)
		_static_box(Vector3(side, HEIGHT, THICKNESS), Transform3D(b, at), Color(0.2, 0.2, 0.22, 0.35))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	add_child(sun)

func _static_box(size: Vector3, at: Transform3D, color: Color) -> void:
	var body := StaticBody3D.new()
	body.transform = at
	body.collision_layer = LAYER_WORLD
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	mi.mesh = mesh
	body.add_child(mi)
	add_child(body)
