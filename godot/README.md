# Gnomo no Campo (Godot 4.8)

Um campo de grama com morros suaves, o gnomo e o carrinho dele.

- `scripts/main.gd`: monta tudo (céu, sol, chão, grama, gnomo, carro, câmera) e cuida do jogo.
- `scripts/terreno.gd` e `shaders/terreno.gdshaderinc`: a mesma função de altura dos morros (manter iguais).
- `shaders/grama.gdshader`: folhas de grama por instância, vento e rastro (o gnomo e as rodas deitam a grama, que volta aos poucos).
- `assets/carro/carro.tscn`: o carro com rig (chassi, volante, rodas).

Controles: WASD anda, Shift corre, Espaço pula, E entra/sai do carro, mouse gira a câmera (clique para prender), roda dá zoom, Esc solta o mouse.

Testes com imagem: `xvfb-run godot --path . --script res://tools/shots.gd -- basic|rastro|topo|dirige` (salva em /tmp/shots).

## Dia e noite
Céu 100% procedural (`shaders/ceu.gdshader`): atmosfera que muda com a altura do sol, nuvens com volume e sombra própria,
sol e lua posicionados pela hora (a lua é grande, com crateras e fases), estrelas e aurora boreal à noite.
A aurora segue o "Aurora sky shader" de BluePhoenix1 (godotshaders.com, CC0), derivado de "Auroras" de nimitz (Shadertoy XtGGRt).
Um dia dura 16 minutos; segure T para acelerar. Uma noite a cada 7 (a primeira, e depois de 7 em 7) é de aurora: céu limpo, muitas estrelas e aurora. As outras são noites com nuvens e estrelas.
