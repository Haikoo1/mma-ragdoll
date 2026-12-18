extends "res://tests/test_case.gd"

## Sem ninguem bater nele, o jogador nao pode ir ao chao, faca o que fizer.
func joga(semente: int) -> void:
	var arena := Arena.new()
	tree.root.add_child(arena)
	var sys := CombatSystem.new()
	arena.add_child(sys)
	var a := Fighter.new()
	var b := Fighter.new()
	arena.add_child(a)
	arena.add_child(b)
	a.spawn(Vector3(0, 0, 0.45), 0.0, 2, 5)
	b.spawn(Vector3(0, 0, -0.45), PI, 4, 3)
	sys.add_pair(a, b)
	a.look_at_target = b.ragdoll.bodies["pelvis"]
	b.look_at_target = a.ragdoll.bodies["pelvis"]
	await physics_frames(60)
	var rng := SimRng.new(semente)
	var quedas := 0
	var antes := Fighter.Mode.ACTIVE
	var fazendo := ""
	var primeira := ""
	var troca := 0
	for i in 5400:
		if i >= troca:
			troca = i + 20 + int(rng.next_float() * 200)
			var r := rng.next_float()
			a.intent.move = Vector2.ZERO
			a.intent.defense = FighterIntent.Defense.NONE
			if r < 0.55:
				a.intent.move = Vector2(roundf(rng.next_float() * 2 - 1), roundf(rng.next_float() * 2 - 1)).limit_length(1.0)
				fazendo = "andar %s" % a.intent.move
			elif r < 0.65:
				a.intent.defense = FighterIntent.Defense.BLOCK_HIGH
				fazendo = "bloqueio"
			else:
				fazendo = "parado"
		if rng.next_float() < 0.01:
			var t: StringName = Techniques.DATA.keys()[int(rng.next_float() * 6) % 6]
			if a.attack(t):
				fazendo = "golpe %s andando %s" % [t, a.intent.move]
		await tree.physics_frame
		if a.mode == Fighter.Mode.FALL and antes != Fighter.Mode.FALL:
			quedas += 1
			if primeira == "":
				primeira = "tick %d: %s" % [i, fazendo]
		antes = a.mode
	check(quedas == 0, "semente %d: %d quedas sozinho, primeira %s" % [semente, quedas, primeira])
	arena.free()

func test_nao_cai_sozinho_1() -> void:
	await joga(1)

func test_nao_cai_sozinho_2() -> void:
	await joga(2)

func test_nao_cai_sozinho_3() -> void:
	await joga(3)

func test_nao_cai_sozinho_4() -> void:
	await joga(4)

## O outro lado da regra: quem apanha forte ainda vai ao chao.
func test_quem_apanha_forte_ainda_cai() -> void:
	var arena := Arena.new()
	tree.root.add_child(arena)
	var f := Fighter.new()
	arena.add_child(f)
	f.spawn(Vector3.ZERO, 0.0, 2, 5)
	await physics_frames(60)
	f.push(Vector3(0, 0, 220))
	var caiu := false
	for i in 360:
		await tree.physics_frame
		caiu = caiu or f.mode == Fighter.Mode.FALL
	check(caiu, "empurrao de 220 Ns nao derrubou")
	arena.free()
