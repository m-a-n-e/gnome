# Gnomo no Campo (Godot 4.8)

Um campo de grama com morros suaves e o gnomo.

- `scripts/main.gd`: monta tudo (céu, sol, chão, grama, gnomo, câmera) e cuida do jogo.
- `scripts/terreno.gd` e `shaders/terreno.gdshaderinc`: a mesma função de altura dos morros (manter iguais).
- `scripts/arvore.gd` e `shaders/arvore_*.gdshader`: árvores procedurais no estilo do tutorial "Making trees" do Godot (tronco com o pé enterrado e galhos, copa densa de cartões de folhinhas com normais para fora, cor de vértice vermelha = balanço no vento). Textura do cacho de folhas em `assets/arvores/folhas.png`.
- `shaders/grama.gdshader`: folhas de grama por instância, vento e rastro (o gnomo deita a grama, que volta aos poucos).

Controles: WASD anda, Shift corre, Espaço pula, T acelera o tempo, mouse gira a câmera (clique para prender), roda dá zoom, Esc solta o mouse.

Testes com imagem: `xvfb-run godot --path . --script res://tools/shots.gd -- basic|rastro|topo|arvore|ciclo|ceu2` (salva em /tmp/shots).

## Dia e noite
Céu 100% procedural (`shaders/ceu.gdshader`): atmosfera que muda com a altura do sol, nuvens com volume e sombra própria,
sol e lua posicionados pela hora (a lua é grande, com crateras e fases), estrelas e aurora boreal à noite.
A aurora segue o "Aurora sky shader" de BluePhoenix1 (godotshaders.com, CC0), derivado de "Auroras" de nimitz (Shadertoy XtGGRt).
Um dia dura 16 minutos; segure T para acelerar. Uma noite a cada 7 (a primeira, e depois de 7 em 7) é de aurora: céu limpo, muitas estrelas e aurora. As outras são noites com nuvens e estrelas.
