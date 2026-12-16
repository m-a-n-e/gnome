# Gnomo no Campo (Godot 4.8)

Um campo de grama com morros suaves, o gnomo e o carrinho dele.

- `scripts/main.gd`: monta tudo (céu, sol, chão, grama, gnomo, carro, câmera) e cuida do jogo.
- `scripts/terreno.gd` e `shaders/terreno.gdshaderinc`: a mesma função de altura dos morros (manter iguais).
- `shaders/grama.gdshader`: folhas de grama por instância, vento e rastro (o gnomo e as rodas deitam a grama, que volta aos poucos).
- `assets/carro/carro.tscn`: o carro com rig (chassi, volante, rodas).

Controles: WASD anda, Shift corre, Espaço pula, E entra/sai do carro, mouse gira a câmera (clique para prender), roda dá zoom, Esc solta o mouse.

Testes com imagem: `xvfb-run godot --path . --script res://tools/shots.gd -- basic|rastro|topo|dirige` (salva em /tmp/shots).

## Dia e noite
Céus HDRI do Poly Haven (CC0) em `assets/ceus/`, um para cada período (amanhecer, nascer do sol, manhã, meio-dia, tarde, pôr do sol, crepúsculo e noite com Via Láctea).
A lista com hora, exposição e cor da luz está em `CEUS` no `main.gd`. Um dia dura 16 minutos; segure T para acelerar. As fotos são importadas como VRAM comprimida (BC6H).
