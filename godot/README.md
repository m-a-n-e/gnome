# Gnomo no Campo (Godot 4.8)

Um campo de grama com morros suaves e o gnomo.

- `scripts/main.gd`: monta tudo (céu, sol, chão, grama, gnomo, câmera) e cuida do jogo.
- `scripts/terreno.gd` e `shaders/terreno.gdshaderinc`: a mesma função de altura dos morros (manter iguais).
- Árvores: pacote "Gravel Rally tree pack" (`assets/arvores/pacote_arvores.glb`, folhas pintadas no verde da grama). `montar_arvores()` no `main.gd` escolhe os modelos (carvalho, faia, carpino, bétula, plátano, nogueira), monta bosques e árvores soltas; a partir de 75 m cada árvore vira um cartão com uma foto dela tirada ao iniciar o jogo (impostor), e troca os materiais pelos shaders `arvore_casca`/`arvore_folhas`, que balançam no vento como no tutorial "Making trees" do Godot.
- `shaders/grama.gdshader`: folhas de grama por instância, vento e rastro (o gnomo deita a grama, que volta aos poucos).

Controles: WASD anda, Shift corre, Espaço pula, T acelera o tempo, mouse gira a câmera (clique para prender), roda dá zoom, Esc solta o mouse.

Testes com imagem: `xvfb-run godot --path . --script res://tools/shots.gd -- basic|rastro|topo|arvore|ciclo|ceu2` (salva em /tmp/shots).

## Dia e noite
Céu 100% procedural (`shaders/ceu.gdshader`): atmosfera que muda com a altura do sol, nuvens com volume e sombra própria,
sol e lua posicionados pela hora (a lua é grande, com crateras e fases), estrelas e aurora boreal à noite.
A aurora segue o "Aurora sky shader" de BluePhoenix1 (godotshaders.com, CC0), derivado de "Auroras" de nimitz (Shadertoy XtGGRt).
Um dia dura 16 minutos; segure T para acelerar. Uma noite a cada 7 (a primeira, e depois de 7 em 7) é de aurora: céu limpo, muitas estrelas e aurora. As outras são noites com nuvens e estrelas.

## Barba do gnomo
A barba é uma malha separada ("Barba") dentro de `assets/gnome/gnomo.glb`, gerada por `tools/separar_barba.py` a partir do modelo original. Ela fica presa a uma corrente de ossos (`beard.1 → beard.3`); no corpo, o relevo dela foi apagado: o peito virou uma superfície lisa r(altura, ângulo) — a barriga redonda espelhada das costas, ajustada às bordas reais e recolhida só onde passaria da barba — na cor da roupa; para conferir, `tools/shots.gd -- peito` fotografa o gnomo sem a barba; a barba tem frente, costas e aro, formando um volume fechado. O corpo e a barba usam cores chapadas gravadas nos vértices (vermelho, verde, branco, preto e pele) em vez da textura, que tinha pontinhos e vazava cor entre as ilhas de UV quando vista de longe. Em `main.gd`, `montar_barba()` cria um `SpringBoneSimulator3D` que faz a barba balançar com o passo, a corrida, o pulo e as viradas, com uma esfera de colisão na barriga para ela não atravessar o corpo. Ajuste o balanço em `BARBA_ANIM` (quanto do balanço que vem das animações do modelo fica; hoje 30%), `BARBA_RIGIDEZ`, `set_drag` e `set_gravity`.

## Chapéu e pulo
- A ponta do chapéu (`hat2 → hat3`) é uma corrente de mola sem gravidade (`montar_barba()`, `CHAPEU_RIGIDEZ`): tomba para o lado oposto quando o gnomo anda, vira ou pula.
- Pulo em movimento: no ar toca a animação "NoAr" (a caminhada, ou a corrida com Shift, sem os pulinhos: sem o sobe do corpo e sem esticar/achatar, criada em `montar_gnomo()`), com passos curtos (`PASSO_NO_AR`, para os pés não esticarem), e `scripts/pose_salto.gd` abre um pouco os braços (`MAO`). Pulo parado usa a animação de pulo.
- No ar, um vento (`CHAPEU_VENTO`) puxa a ponta do chapéu para trás do movimento o tempo todo; ao cair, ela volta.
- Entre os olhos e o nariz a malha é pintada de pele (`separar_barba.py`).
- Botas: os "pés" do modelo eram só o fundo do corpo e, ao andar, viravam uma lâmina fina. O corpo não segue mais os ossos dos pés (`separar_barba.py`) e cada pé leva uma bota arredondada (`BOTA_TAM`, `BOTA_POS` no `main.gd`).

## Árvores leves, pós-processamento e folhas caindo
- As 6 árvores usadas foram tiradas do pacote por `tools/extrair_arvores.gd` e gravadas como `assets/arvores/<nome>.res`; o .glb de 35 MB saiu do projeto. As texturas (`assets/arvores/tex`) estão na metade do tamanho e comprimidas na placa de vídeo (VRAM). A casca vinha com os triângulos ao contrário (o lado de dentro aparecia); a extração inverte a ordem.
- `shaders/pos.gdshader`: um quadrado na frente da câmera faz profundidade de campo (árvores distantes desfocadas, o céu nunca), tom dividido (sombras azuladas, luzes quentes), vinheta e granulado leve. O ambiente também tem oclusão de ambiente em tela (SSAO) e brilho (glow).
- Folhas caindo: 18 emissores de partículas vão sempre para as árvores mais perto do gnomo (`montar_folhas_caindo()`, `atualizar_folhas()`).
- Noite de aurora: volta a ter nuvens, poucas (`cobertura_noite` 0,27), atrás da aurora.
- Andando com S (em direção à câmera) a câmera não tenta mais dar a volta para trás do gnomo.
- Corpo molinho (`scripts/corpo_mole.gd` + molas no `main.gd`): o corpo estica ao sair do chão e no ar, achata ao cair e balança para trás/frente/lados com a inércia (arrancada, freada, curvas).
- Troca suave entre árvore completa e cartão: entre `LONGE-LONGE_FAIXA` e `LONGE+LONGE_FAIXA` uma some e a outra aparece num pontilhado complementar (shader da árvore + `distance_fade` do cartão).
- Profundidade de campo: a borda das árvores contra o céu também desfoca (antes ficavam nítidas).
- Mãos: luvinhas cor de pele (palma + polegar) presas aos ossos das mãos, na ponta das mangas (`MAO_POS`, `MAO_TAM` no `main.gd`).

## Gnomo de feltro (modelado do zero no Blender)
- Fonte em `arte/gnomo/` (pasta ignorada pelo Godot): `gnomo.blend` (malhas, rig e animações), `modelar.py` (peças por campos de distância + retopologia em quads com Quadriflow; chapéu por revolução), `materiais.py` (feltro, lã, pele, couro, lona em Cycles), `rigar.py` (corrente da barba e pesos), `exportar.py` (gera `assets/gnome/gnomo_feltro.glb`) e `render.py` (render de 3 vistas em fundo branco, `render.png`). Rodam com o módulo `bpy` (Blender 5.3) em Python 3.13.
- Peças separadas (cada uma uma malha, para trocar roupa): Chapeu, Cabeca, Nariz, Olho.L/R, Brilho.L/R, Barba, Bigode, Casaco, Manga.L/R, Punho.L/R, Cinto, Barra, Bota.L/R, Mao.L/R, Mochila, Mochila_Tampa, Mochila_Alcas e Corpo (corpo-base por baixo das roupas, escondido no jogo).
- Esqueleto: os mesmos ossos do gnomo anterior (root, body, beard + beard.1-3, eye.L/R, hand.L/R, hat1-3, nose, foot.L/R) e as mesmas animações (Idle, Walk, Jump), então molas da barba/chapéu, corpo molinho e pulo continuam funcionando.
- No jogo, `materiais_gnomo()` troca os materiais do Blender por equivalentes do Godot, pelo nome do material.

### Pulo do gnomo de feltro
`arte/gnomo/animar_pulo.py` cria três ações no rig (rodar depois de `rigar.py`, antes de `exportar.py`):
- **SaltoPrep** (antecipação): joelhos/corpo agacham, tronco inclina, braços vão para trás.
- **SaltoAr** (loop no ar): pernas dobradas com pés se mexendo independentes, braços abertos balançando, tronco levemente inclinado.
- **SaltoQueda** (aterrissagem): impacto achatando o corpo, braços acompanham, pequeno repique e volta ao repouso.

No jogo (`main.gd`) o pulo espera ~0,11 s de antecipação antes de sair do chão; ao cair, parado toca a aterrissagem inteira, andando/correndo só o impacto e segue a caminhada. Cair de um barranco também usa a pose de no ar.

### Chapéu de feltro e balanço
O chapéu (`chapeu()` em `arte/gnomo/modelar.py`) não é mais um cone perfeito: tem calombos largos e suaves, um amassado leve de lado, aba levemente ondulada e enrolada para fora, e a ponta pende um pouco para o lado e para trás. Na altura da cabeça as deformações só empurram para fora, para a cabeça não atravessar.
O balanço ficou mais solto (`main.gd`): `BARBA_RIGIDEZ` 4.5, `CHAPEU_RIGIDEZ` 1.2, menos arrasto nas duas molas, e a ponta do chapéu leva vento também correndo no chão. A parte vertical do vento no pulo é reduzida e limitada para a ponta não dobrar inteira.

### Texturas de tecido
`arte/tecidos/gerar_tecidos.py` gera em `assets/tecidos/` quatro tecidos que repetem sem emenda (cor em cinza + mapa normal): **la_batida** (chapéu: trama miúda com muitos fiapos), **sarja** (casaco e mangas: diagonais de sarja de lã), **malha** (punhos e barra: malha canelada) e **lona** (mochila). Em `materiais_gnomo()` (`main.gd`) cada material de roupa recebe o seu (tabela `tecidos`: textura, repetições por metro, força do relevo). As malhas têm UVs fixas, feitas por `arte/gnomo/exportar.py` na pose de repouso (projeção de caixa em metros), então as texturas ficam presas ao tecido quando ele deforma na animação (projeção triplanar no Godot fazia a textura escorregar); a cor da peça continua vindo de `GNOMO_CORES`.
Para mudar um tecido: edite o script, rode `python3 arte/tecidos/gerar_tecidos.py assets/tecidos` e reimporte (os `.import` já estão com mipmaps e mapa normal ligados).

### Paredão em volta do mundo
Um paredão de terra e pedras com grama no topo contorna o mundo inteiro (raio ~245–280 m, com reentrâncias), alto demais para subir (11–27 m; o pulo alcança ~1,4 m).
- **Forma grande** (`scripts/paredao.gd`): raio do pé, largura e altura da rampa de cascalho, altura do paredão, beirada e platô. O gnomo para no pé da rampa (`Paredao.prende`), a câmera não entra na rocha (`Paredao.bate`) e a **parede invisível** fica 8 m atrás da face do paredão (`Paredao.parede_invisivel`), onde o jogador não chega.
- **Malha** (`arte/paredao/gerar_paredao.py`, Blender como módulo Python → `assets/paredao/paredao.glb`): anel de 3600 colunas em 36 pedaços (o Godot gera os níveis de detalhe ao importar). De baixo para cima: rampa de terra e cascalho, face de rocha com camadas que entram e saem (beiradas e marquises), blocos fraturados com fendas, contrafortes verticais, faixa de terra com a grama pendendo e o platô gramado. Usa as mesmas contas de `paredao.gd` e `terreno.gd` (precisam ficar iguais). Também gera 8 pedregulhos.
- **Texturas** (`arte/paredao/gerar_texturas.py` → `assets/paredao/`): rocha em camadas fraturada e terra com seixos (cor + mapa normal em JPG, repetem sem emenda).
- **Shader** (`shaders/paredao.gdshader`): rocha e terra presas à malha pela UV, tons diferentes por camada e por bloco, oclusão nas fendas e debaixo das marquises (cor do vértice), musgo nas partes inclinadas e grama onde a superfície vira para cima, com as mesmas manchas da grama do campo. Os pedregulhos usam a mesma rocha por projeção triplanar.
- **No jogo** (`montar_paredao()` em `main.gd`): ~2200 pedregulhos meio enterrados na rampa, tufos de grama (`shaders/grama_borda.gdshader`) pendendo da beirada e em grupos na rampa, e ~150 árvores no platô lá em cima.
- Para refazer: `python3 arte/paredao/gerar_texturas.py assets/paredao` e `python3 arte/paredao/gerar_paredao.py $PWD/assets/paredao/paredao.glb`, depois reimportar. `SEM_PAREDAO=1` roda o jogo sem ele (comparação de desempenho).

### Cogumelos
Três formatos de cogumelo estilizado, como pintados à mão (`arte/cogumelos/gerar_cogumelos.py`, Blender como módulo Python → `assets/cogumelos/`), cada um com **chapéu** (por cima, aba e lamelas por baixo) e **pé** como malhas separadas:
1. **largo**: chapéu largo e baixo com aba evasê e beirada enrolada, pé gordo;
2. **redondo**: chapéu de sino, pé curto e curvo;
3. **cônico**: chapéu alto e pontudo, pé fino e comprido.

Texturas geradas pelo mesmo script: o chapéu é uma textura de "pintura" RGBA (R tom, G bolinhas, B lamelas, A oclusão) e a **cor vem de cada cogumelo** no jogo, então o mesmo modelo sai roxo, laranja, verde-água, vermelho, rosa, azul ou amarelo; as bolinhas são posicionadas na superfície 3D (não esticam). O pé é creme com sulcos pintados e um brilho quente embaixo. `shaders/cogumelo.gdshader` faz as sombras puxarem para o frio e as luzes para o quente, e à noite as bolinhas brilham de leve. Prévia: `arte/cogumelos/render_cogumelos.jpg`.

No jogo (`montar_cogumelos()` em `main.gd`): ~160 grupinhos de 1 a 5 (perto das árvores e soltos no campo), de bem pequenos a gigantes maiores que o gnomo; os grandes seguram o gnomo pelo pé, como um tronco. Para refazer: `python3 arte/cogumelos/gerar_cogumelos.py $PWD` e reimportar (as texturas entram no jogo limitadas a 512 px, `process/size_limit` nos `.import`, para o pacote ficar leve).

### Câmera sem atravessar as coisas
`view()` em `main.gd`: a câmera para um pouco antes do morro, dos troncos, dos cogumelos grandes e do paredão. Se algo tapar a visão perto do gnomo, ela **contorna**: procura o menor desvio para o lado (e, se precisar, para cima) que a deixe a ~2,5 m dele, entra e sai do desvio suavemente (`cam_gira`, `cam_sobe`) e volta ao ângulo normal quando o caminho fica livre. O que fica a menos de ~1 m da câmera (gnomo, troncos, folhas, cogumelos) some num pontilhado em vez de ser cortado pela câmera.

### Casa do gnomo
Casinha de reboco e enxaimel com telhado íngreme de telhas de madeira e musgo, chaminé de pedra, porta arredondada azul-esverdeada com dobradiças e argola, janelas arqueadas/redondas/quadrada, trapeira no telhado, varanda sobre a porta, degraus de rodelas de tronco, floreiras, lenheiro, calha com cano e barril (`arte/casa/gerar_casa.py`, Blender como módulo Python → `assets/casa/casa.glb`; `arte/casa/casa.blend` para abrir no Blender). Fica perto do começo, em `CASA_POS`, de frente (de três-quartos) para onde o gnomo nasce.
- **Peças separadas e animáveis** (cada uma um objeto): paredes, alicerce, estrutura, telhado, telhas, cumeeira, empenas, chaminé, porta (origem na dobradiça; ferragens são filhas dela), moldura, cada janela e cada vidro, trapeira, varanda, degraus, floreiras e flores, lenheiro, lenha, calha, barril, musgo, interior, fogo, vela; marcadores `Fumaca`, `Luz_Lareira`, `Luz_Vela`.
- **Oca e com interior**: paredes com espessura e recortes, piso, lareira acesa, mesa com vela, banquinhos, cama, prateleira com potes, tapete. Os **vidros são transparentes** (`shaders/vidro.gdshader`: reflexo do céu nas bordas, sem sombra), então o sol entra pelas janelas e, à noite, a luz da lareira e da vela (com sombra) sai só pelas janelas e pela porta.
- **Texturas** (`arte/casa/gerar_texturas_casa.py` → `assets/casa/`): viga, tábua, telha, reboco, porta pintada e anéis de tronco. Tons de madeira das árvores do jogo (carvalho nas vigas/telhas, faia/nogueira nas tábuas); a lateral das rodelas e da lenha usa a própria casca das árvores; as pedras usam a rocha do paredão; o **musgo tem as cores da grama** (`shaders/casa.gdshader`, que também faz o musgo crescer nas partes viradas para cima).
- **No jogo** (`montar_casa()`/`casa_atualiza()` em `main.gd`): a porta abre quando o gnomo chega perto e fecha quando ele sai; fumaça na chaminé; a lareira tremula e fica mais forte à noite; a casa, os degraus, o lenheiro e o barril seguram o gnomo e a câmera (`caixas`); árvores, cogumelos e grama não nascem no terreno dela.
- As texturas do paredão, da casa e dos cogumelos entram no pacote como WebP (`compress/mode=1` nos `.import`) para o `.pck` ficar abaixo de 25 MB.

### Troncos de madeira
Os troncos das árvores usam as madeiras da casa: **metade** com a madeira dos pilares (`assets/casa/viga_*`) e **metade** com a variação avermelhada (`assets/casa/madeira2_*`, mesma receita em `arte/casa/gerar_texturas_casa.py`, outra cor), sorteado pela posição de cada árvore (`shaders/arvore_vento.gdshaderinc`, `usa_madeira`). O veio corre ao longo do tronco; a escala (1 ladrilho = 2 m) é medida de cada modelo em `metros_por_uv()` (`main.gd`). A lenha do lenheiro também é da variação.

### Casa: entrar, porta com E e polimento
- **Entrar na casa**: a porta abre e fecha com **E** (dica na tela quando o gnomo está perto, por fora ou por dentro). As paredes, a porta fechada, a mesa, a cama, a lareira, o lenheiro, o barril e as toras seguram o gnomo e a câmera (`caixas` em `montar_casa()`); a câmera também não atravessa o telhado nem a chaminé (`bate_caixa`). O chão do gnomo vem de `chao()`: terreno, piso da casa, soleira e os degraus de rodelas (`CASA_DEGRAUS`).
- **Alicerce** feito por `muro_pedras()` (`gerar_casa.py`): primeiro pedras grandes, depois médias e pedrinhas nos vãos, cada uma com formato (achatada, quinas cortadas) e tom diferentes; tufos de musgo rasteiros, mais no fundo e no lado esquerdo.
- **Calha** logo abaixo da beirada, com caimento para o fundo, tampas nas pontas e ganchos; a água sai por um bocal, o cano desce preso no esteio e termina sobre a boca do **barril**, que é oco, com fundo, aros e água dentro. Barril e toras soltas assentam no terreno (`Lenha_Solta` é peça própria); os degraus e os esteios do lenheiro descem para dentro do chão.
- **Lareira nova**: pés e coifa de pedra até o telhado, fundo com fuligem, consolo de madeira com potes, soleira de pedras lisas, cães de ferro, lenha cruzada queimada, brasas pulsando (`modo 6`), chamas em cartões cruzados (`shaders/fogo.gdshader`) e faíscas.
- **Tecidos do interior** (`gerar_texturas_casa.py`): tapete trançado redondo, colcha de retalhos costurada (com dobra) e linho no colchão, travesseiro e vela; cama com cabeceira de tábuas.
- `shaders/casa.gdshader` desenha os dois lados das peças (nada some visto por trás) e usa a cor do vértice para dar um tom a cada pedra.

### Câmera dentro da casa
Uma câmera orbital dentro de um cômodo de 3,6 × 4 m fica sempre apertada. Quando o gnomo entra, a câmera passa a ficar **presa no alto**, no canto da frente do lado oposto à dobradiça, olhando para ele com a lente mais aberta (74°) e deslizando devagar conforme ele anda (`view()`, `cam_teto`). A troca dura ~1 s (`casa_corte`): **entrando**, a câmera sai de trás do gnomo, passa pelo alto do arco da porta e sobe até o canto; **saindo**, desce do canto para trás dele (olhando para a porta) e o segue para fora. Os controles seguem a direção real da câmera (`controle_yaw`). (A vista em corte das paredes continua no shader, desligada.)

### Porta
Abre **para fora**, ao lado dos degraus (`PORTA_ABRE`; para dentro ela tampava a vista da câmera do cômodo) e a folha é um obstáculo onde estiver (`porta_empurra()`): fechada tranca a entrada; aberta, o gnomo não atravessa a folha por nenhum dos lados.

### Desempenho
Medido com `tools/shots.gd -- perf` (triângulos por lugar, na tela e nas sombras; `RAPIDO=1` só os totais) e `-- perf_casa` (dentro da casa, peça por peça):

| lugar | tela: início → 1ª rodada → agora | sombras: início → agora |
|---|---|---|
| início | 3,33 M → 1,96 M → 1,48 M | 0,88 M → 0,63 M |
| casa (fora) | 3,27 M → 1,96 M → 1,46 M | 1,21 M → 0,31 M |
| floresta | 3,37 M → 1,96 M → 1,50 M | 0,90 M → 0,55 M |
| paredão | 3,34 M → 1,95 M → 1,50 M | 0,27 M → 0,15 M |
| dentro da casa | 3,22 M → 1,71 M → 1,03 M | 2,91 M → 0,50 M |

- **Grama** (era ~82% da tela): cada anel é dividido em blocos (`montar_grama()`, `tile_off`/`tile_n` no shader). O Godot não desenha os blocos fora da câmera, os blocos inteiros fora da faixa do anel nem existem, e nos blocos mais longe a folha tem menos segmentos (5,5 m no anel de perto, 18 m no do meio). Visual igual.
- **Caixas justas na grama**: a altura da caixa de cada bloco vem do relevo embaixo dele (`grama_caixas()`, grade de alturas de 2 m em `alt_faixa()`, refeita quando o anel anda 1 m). Antes cada bloco tinha 80 m de altura e quase nunca saía da vista.
- **Oclusão** (`rendering/occlusion_culling`): paredes, empenas, telhado, alicerce e piso da casa formam um oclusor (`Oclusor`, em `montar_casa()`). De dentro, a grama, as árvores e os cogumelos de fora só são desenhados onde aparecem pelas janelas e pela porta; de fora, a casa esconde o que está atrás dela. O Godot leva alguns quadros para montar a estrutura da oclusão no começo.
- **Chão**: 2,5 m entre vértices (o relevo é suave; diferença < 1 cm).
- **Sombras**: as luzes de dentro da casa só fazem sombra das paredes, telhado e porta (`shadow_caster_mask`, camada 2), a da vela não faz sombra e as duas apagam de longe; o sol usa 2 faixas de sombra em vez de 4. Com a câmera dentro da casa, a sombra do sol e a da lua vão só até 16 m (a luz que entra pelas janelas continua; as árvores lá longe saem do mapa de sombra).
- **Casa sem `discard` nos móveis**: a vista em corte (desligada desde a câmera no teto) saiu dos shaders, junto com os gêmeos de sombra e os materiais duplicados. Os móveis de dentro (piso, mesa, cama, tapete, lareira) usam `casa_solido.gdshader`, igual a `casa.gdshader` mas sem o pontilhado de quando a câmera encosta: sem `discard` a placa de vídeo descarta os pixels escondidos antes de pintá-los. O corpo dos dois está em `casa.gdshaderinc`.
- **F2** troca a qualidade (Alta / **Média**, padrão / Baixa) e **F3** mostra FPS, triângulos, chamadas de desenho e o tempo de GPU, de CPU (preparar o desenho) e dos scripts, para ver quem segura o quadro. A Média usa MSAA 2x e oclusão de ambiente em meia resolução; a Baixa troca o MSAA por FXAA, desliga a oclusão de ambiente, o desfoque e o brilho, desenha o 3D a 80% com FSR e encurta a sombra.
