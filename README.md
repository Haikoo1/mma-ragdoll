# MMA Ragdoll

Jogo 3D de MMA em que o corpo do lutador é físico o tempo todo: os músculos são motores nas juntas, e cada golpe, empurrão ou queda é resolvido pela simulação, sem trocar para um ragdoll só na hora de cair.

## Onde está hoje

- O lutador fica de pé em guarda, anda em volta do adversário, aguenta empurrões, cambaleia, cai e levanta sozinho.
- Seis golpes: jab, direto, gancho e chutes baixo, médio e alto.
- O impacto vem do contato entre os corpos, com dano na cabeça, no tronco e nas pernas, gasto de energia, bloqueio e nocaute.
- Há uma arena simples com o seu lutador e um boneco de treino.

É um protótipo: o visual é de blocos, não há menu nem som, e o boneco só ataca ao acaso. Os golpes ainda são mais lentos que os de verdade.

## Feito com

Godot 4.8 com a física Jolt, em GDScript.

## Controles

| Tecla | Ação |
|---|---|
| WASD | andar |
| J / I | jab / direto |
| Shift + J | gancho |
| K / L | chute (com Ctrl no corpo, com Shift + Ctrl na perna) |
| Espaço | bloquear (andando para trás, bloqueio baixo) |
| F1 / F2 | empurrar o seu lutador / o boneco |
| F3 | nocautear o boneco |
| F4 | o boneco começa ou para de atacar |
| R | reiniciar |
