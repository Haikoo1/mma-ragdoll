## Base dos testes. Cada metodo test_* precisa fazer ao menos uma verificacao.
extends RefCounted

var tree: SceneTree
var checks := 0
var failures: Array[String] = []

func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)

func eq(got: Variant, want: Variant, msg := "") -> void:
	check(typeof(got) == typeof(want) and got == want, "%s esperado %s, veio %s" % [msg, want, got])

func physics_frames(n: int) -> void:
	for i in n:
		await tree.physics_frame
