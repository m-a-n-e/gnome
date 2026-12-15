# Gnomo na Torre — Godot 4

Versão Godot do protótipo em Three.js: um gnomo que mora dentro do tronco de uma árvore gigante.
Tudo o que existia no protótipo foi trazido com as mesmas regras de construção (medidas, cores em degradê, física e câmeras).

**Abrir:** instale o [Godot 4.8](https://godotengine.org/download) (versão padrão, não a .NET), abra o Godot,
clique em **Importar**, escolha o arquivo `project.godot` desta pasta e aperte **F5** para jogar.
Na primeira abertura o Godot importa os arquivos; pode levar alguns segundos.

## Controles

| Tecla | Ação |
|---|---|
| W A S D / setas | andar (no carro: acelerar, ré e virar) |
| Shift | correr (no carro: turbo) |
| Espaço | pular (no carro: frear) |
| E | abrir/fechar a porta, entrar/sair do carro |
| Clique (lá fora) | abrir/fechar a porta mirando nela |
| Mouse (lá fora) | olhar em volta |
| Roda do mouse | aproximar e afastar |
| T (segurar) | o tempo passa 40× mais rápido |
| Esc / P | pausar |
| R | recomeçar |

## O que tem

- Torre dentro do tronco, com escada em espiral, dois andares e o corte da parede que acompanha a câmera
- Escadas e andares que esmaecem quando tapam o gnomo
- Porta com mola, que só abre perto dela
- Câmera de dentro (quase ortográfica) e de fora (terceira pessoa), com transição suave
- Mundo aberto: grama com vento e dois níveis de detalhe, árvores, árvores gigantes, cogumelos, caminhos de pedra com terra em degradê e postes de luz
- Carro de madeira com rig (suspensão, rodas, volante), motor trepidando, fumaça e animações de entrar e sair
- Ciclo de dia e noite (1 hora do jogo = 25 s) com nuvens, pôr do sol, estrelas e lua
- Pós-processamento: profundidade de campo, brilho (glow), névoa volumétrica, vinheta, aberração leve e grão

## Estrutura

```
scenes/main.tscn        cena principal (mundo, grama, gnomo, câmera, sol, ambiente, interface)
scripts/main.gd         jogabilidade: física, câmeras, porta, carro, dia e noite, grama
scripts/rules.gd        medidas e fórmulas do mundo (raio do tronco, porta, terreno…)
scripts/gnome_lean.gd   inclina corpo e chapéu do gnomo depois da animação (balanço no carro)
scripts/ui.gd           menu de pausa, avisos, relógio e acabamento de tela
shaders/                tronco com corte, grama e árvores com vento, céu, materiais com degradê
world/world.scn         mundo gerado (tronco, chão, árvores, cogumelos, caminhos, carro, porta…)
world/grass.scn         grama em pedaços de 6 m (perto e longe)
world/colliders.json    colisores das árvores e postes, posição inicial, dados da porta
assets/                 gnomo animado (glb) e fonte Fredoka
tools/                  ferramentas para regenerar o mundo e testar
```

### Regenerar o mundo

O mundo foi gerado pelo protótipo e convertido para cenas do Godot:

1. `tools/threejs/` tem o protótipo e o exportador (`export.py`, usa Playwright) que grava `tools/data/world.json` e `world.bin`.
   Para usar só o que já foi exportado: `gunzip -k tools/data/world.bin.gz`.
2. `godot --path . --script res://tools/build_world.gd` recria `world/world.scn` e `world/grass.scn`.

`tools/shots.gd` abre o jogo, coloca o gnomo em vários lugares e salva capturas em `/tmp/shots` (teste automático).

## Créditos

- Gnomo adaptado de ["Christmas Gnome Ornament"](https://sketchfab.com/3d-models/christmas-gnome-ornament-3d-printable-568f20b0e55a46fb89fa2b1bdb7c5909) por Stlify AI,
  licença [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/) (uso não comercial, com atribuição). Rigado e animado para o jogo.
- Fonte [Fredoka](https://github.com/hafontia/Fredoka-One), licença SIL Open Font License 1.1 (`assets/fonts/OFL.txt`).

## Casca do tronco (Tripo)
A casca externa da árvore-casa foi gerada no Tripo Studio (Smart Mesh, game-ready) a partir da imagem de referência e
ajustada no Blender por `tools/tripo/ajustar_casca.py` (centraliza o oco, gira a porta para o ângulo DA, escala,
apaga a parede interna do Tripo e abre o vão da porta com um túnel). O script grava `tools/data/casca_info.json`;
`python3 tools/apply_tripo.py` gera `world/casca_perfil.json` (raio externo e altura da borda por ângulo) e os
colisores das raízes. O interior continua o mesmo; a parede interna termina na borda da casca (`trunk.gdshader`, use_rim).

## Casa nova (Tripo P2) e interior vazio
Imagens das peças geradas no Firefly; modelos gerados no Tripo Studio (Smart Mesh P2): tronco, moldura e folha da porta,
degraus, poste com lanterna, lanterna de parede e janela (`assets/casa`, `assets/tronco`). Exportados em FBX
(o GLB do MCP travava) e convertidos com `tools/tripo/fbx2glb.py`; o tronco é ajustado por `tools/tripo/ajustar_casca.py`.
O interior ficou vazio (sem escada/andares): a parede de dentro é o lado interno da casca do Tripo com a textura
`assets/interior/parede.png`, e o piso segue o contorno medido (`assets/interior/piso.png`).
