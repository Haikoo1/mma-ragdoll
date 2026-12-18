# MMA Ragdoll

Jogo 3D de MMA em que o corpo do lutador é físico o tempo todo: os músculos são motores nas juntas, e cada golpe, empurrão ou queda é resolvido pela simulação, sem trocar para um ragdoll só na hora de cair.

## Onde está hoje

- O lutador fica de pé em guarda, anda em volta do adversário, aguenta empurrões, cai e levanta sozinho.
- Há uma arena simples com o seu lutador e um boneco.
- Os golpes ainda não causam efeito; é o próximo passo.

É um protótipo: o visual é de blocos e não há menu, som nem adversário com inteligência.

## Feito com

Godot 4.8 com a física Jolt, em GDScript.

## Controles

WASD anda. F1 empurra o seu lutador, F2 empurra o boneco, F3 nocauteia o boneco e R reinicia.
