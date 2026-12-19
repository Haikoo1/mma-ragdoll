# MMA Ragdoll

Jogo 3D de MMA em que o corpo do lutador é físico o tempo todo: os músculos são motores nas juntas, e cada golpe, empurrão ou queda é resolvido pela simulação, sem trocar para um ragdoll só na hora de cair.

## Onde está hoje

- O lutador fica de pé em guarda, anda em volta do adversário, aguenta empurrões, cambaleia e levanta sozinho. Só vai ao chão quando apanha.
- Seis golpes: jab, direto, gancho e chutes baixo, médio e alto.
- O impacto vem do contato entre os corpos, com dano na cabeça, no tronco e nas pernas, gasto de energia, bloqueio e nocaute.
- Lutas completas: três rounds, árbitro, placar por round, decisão, nocaute e nocaute técnico.
- Clinch (também contra a grade), escape, soco no clinch, queda e defesa de queda (sprawl).
- Adversário com cinco estilos: boxeador, chutador, pressão, contra-golpeador e wrestler.

É um protótipo: o visual é de blocos, não há menu nem som, e ainda não há luta no chão (depois da queda o lutador só levanta). Os golpes são mais lentos que os de verdade.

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
| E | clinch; agarrado, apertar várias vezes para escapar; na queda do adversário, defender |
| S + E | tentar a queda |
| 1 a 5 | escolher o estilo do adversário |
| 0 | adversário parado, para treinar |
| R | começar outra luta |
