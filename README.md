# MMA Ragdoll

Jogo 3D de MMA em que o corpo do lutador é físico o tempo todo: os músculos são motores nas juntas, e cada golpe, empurrão ou queda é resolvido pela simulação, sem trocar para um ragdoll só na hora de cair.

## Onde está hoje

- O lutador fica de pé em guarda, anda em volta do adversário, aguenta empurrões, cambaleia e levanta sozinho. Só vai ao chão quando apanha.
- Seis golpes: jab, direto, gancho e chutes baixo, médio e alto.
- O impacto vem do contato entre os corpos, com dano na cabeça, no tronco e nas pernas, gasto de energia, bloqueio e nocaute.
- Lutas completas: três rounds, árbitro, placar por round, decisão, nocaute e nocaute técnico.
- Clinch (também contra a grade), escape, soco no clinch, queda e defesa de queda (sprawl).
- Luta no chão: guarda, meia-guarda, lateral, montada e costas, com passagem, escape, raspagem, golpes de cima, levantada e quatro finalizações (mata-leão, armlock, triângulo e guilhotina).
- Modelo de lutador, arena com público, sons, três ângulos de câmera e replay em câmera lenta.
- Modo carreira: camp, treino, lesões, ranking, três organizações, idade e aposentadoria, com progresso salvo.
- Menu com luta rápida, carreira e ajustes.
- Adversário com cinco estilos: boxeador, chutador, pressão, contra-golpeador e wrestler.

É um protótipo: o visual é simples e gerado pelo próprio jogo, e as transições no chão ainda são simples (são movimentos do próprio corpo, sem animação capturada). Os golpes são mais lentos que os de verdade.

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
| E | em pé: clinch, escapar e defender queda. No chão: avançar (por cima), escapar (por baixo) e defender |
| S + E | tentar a queda; no chão, levantar |
| Shift + E | no chão, tentar finalizar |
| C | trocar a câmera |
| Esc | voltar ao menu |
| 1 a 5 | escolher o estilo do adversário |
| 0 | adversário parado, para treinar |
| R | começar outra luta |
