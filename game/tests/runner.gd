## Roda todos os res://tests/unit/test_*.gd. Sai com 1 se algo falhar ou se nada rodar.
extends SceneTree

const DIR := "res://tests/unit/"

func _initialize() -> void:
	_run()

func _run() -> void:
	await physics_frame   # ver ActiveRagdoll.build
	var total := 0
	var failed := 0
	var files := DirAccess.get_files_at(DIR)
	files.sort()
	for f in files:
		if not (f.begins_with("test_") and f.ends_with(".gd")):
			continue
		var only := OS.get_cmdline_user_args()
		if not only.is_empty() and not f.get_basename().trim_prefix("test_") in only:
			continue
		var script: GDScript = load(DIR + f)
		if script == null or not script.can_instantiate():
			total += 1
			failed += 1
			print("FAIL ", f, ": nao carregou")
			continue
		for m in script.get_script_method_list():
			var name_: String = m.name
			if not name_.begins_with("test_"):
				continue
			var t: Object = script.new()
			t.tree = self
			await t.call(name_)
			total += 1
			if t.checks == 0:
				t.failures.append("nenhuma verificacao rodou (erro de script?)")
			if not t.failures.is_empty():
				failed += 1
				for msg in t.failures:
					print("FAIL ", f, " ", name_, ": ", msg)
	print("TESTES: %d rodados, %d falharam" % [total, failed])
	quit(1 if failed > 0 or total == 0 else 0)
