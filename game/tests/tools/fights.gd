## IA contra IA. -- primeira quantidade  (lutas de 3 x 30 s, pares de estilos em rodizio)
extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await physics_frame
	var args := OS.get_cmdline_user_args()
	var first := int(args[0]) if args.size() > 0 else 0
	var count := int(args[1]) if args.size() > 1 else 1
	var names: Array = Brain.STYLES.keys()
	var pairs: Array = []
	for i in names.size():
		for j in range(i + 1, names.size()):
			pairs.append([names[i], names[j]])
	for n in range(first, first + count):
		var pair: Array = pairs[n % pairs.size()]
		if (n / pairs.size()) % 2 == 1:   # troca de canto
			pair = [pair[1], pair[0]]
		var arena := Arena.new()
		root.add_child(arena)
		var m := Match.new()
		m.round_time = 30.0
		m.rest_time = 0.5
		arena.add_child(m)
		var brains := [Brain.new(pair[0], n * 2 + 1), Brain.new(pair[1], n * 2 + 2)]
		var hits := [0]
		m.combat.hit.connect(func(_h): hits[0] += 1)
		var td := [0]
		m.combat.grappling.takedown.connect(func(_f): td[0] += 1)
		var ticks := 0
		while m.state != Match.State.OVER and ticks < 14000:
			brains[0].think(m.a, m.b, 1.0 / 120.0)
			brains[1].think(m.b, m.a, 1.0 / 120.0)
			await physics_frame
			ticks += 1
		for f in [m.a, m.b]:
			for x in f.ragdoll.faults.slice(0, 3):
				print("FAULT %d %s|%s %s" % [n, pair[0], pair[1], x])
		var won := "empate" if m.winner == null else str(pair[0] if m.winner == m.a else pair[1])
		var method: String = m.method if m.state == Match.State.OVER else "TRAVOU"
		print("FIGHT %d %s|%s vence=%s por=%s quedas=%d acertos=%d falhas=%d" % [n, pair[0], pair[1], won, method, td[0], hits[0], m.a.ragdoll.faults.size() + m.b.ragdoll.faults.size()])
		arena.free()
	quit()
