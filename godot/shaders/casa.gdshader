// Casa do gnomo (arte/casa/gerar_casa.py). Um shader com modos:
//   0 textura (madeira, reboco, telha, pedra, porta) x tom; a cor do vértice (R) escurece o lado de dentro
//   1 rodelas de tronco: cor do vértice R = 1 no topo (anéis) e 0 na lateral (casca das árvores do jogo)
//   2 cor do vértice (flores)      3 cor lisa (ferro, calha, barro, água)
//   4 musgo (as cores da grama)    5 fogo (brilha e tremula)    6 brasas (vermelhas, pulsando)
// Em todos (menos fogo) cresce musgo nas superfícies viradas para cima, com a cor da grama do campo.
shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;   // dupla face: peças finas (telhas, tábuas) não somem vistas por trás
#include "res://shaders/casa.gdshaderinc"
