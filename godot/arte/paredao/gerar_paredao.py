# Gera a malha do paredão (anel em volta do mundo) e os pedregulhos, e exporta assets/paredao/paredao.glb.
# A forma grande usa as mesmas contas de scripts/paredao.gd e scripts/terreno.gd (precisam ficar iguais).
# Uso (Blender como módulo Python): python3 gerar_paredao.py <saida.glb>
import sys, math, numpy as np
from scipy.spatial import cKDTree
import bpy

SAIDA = sys.argv[1]
R0 = 262.0; INCLINA = 0.10
NC = 1908            # colunas em volta (~86 cm entre elas; o detalhe fino vem do mapa normal)
NSEG = 36            # pedaços (cada um ~46 m), para o jogo só desenhar o que a câmera vê
U_TOTAL = 1644.0     # comprimento da textura em volta (múltiplo de 2, 3 e 12 m: os ladrilhos fecham sem emenda)

# ---------------- forma grande (igual a paredao.gd / terreno.gd) ----------------
def terreno_h(x, z):
    A = 1.7
    return A * (2.4 * np.sin(x * 0.021 + 0.6) * np.cos(z * 0.017 - 0.3) + 1.3 * np.sin((x * 0.6 + z) * 0.033 + 1.7)
                + 0.7 * np.cos((x - z * 0.8) * 0.051 + 0.4) + 0.35 * np.sin(x * 0.083 + z * 0.061 + 2.1))
def rb(t):
    return (R0 + 5.0 * np.sin(3 * t + 1.0) + 3.5 * np.sin(7 * t + 2.3) + 2.2 * np.sin(13 * t + 0.4) + 1.4 * np.sin(23 * t + 4.1)
            + 0.9 * np.sin(41 * t + 1.7) + 0.5 * np.sin(67 * t + 3.3) + 0.35 * np.sin(97 * t + 0.9) + 0.2 * np.sin(151 * t + 2.6))
def rampa(t): return 5.0 + 1.6 * np.sin(5 * t + 0.7) + 1.0 * np.sin(11 * t + 2.9) + 0.6 * np.sin(29 * t + 1.3)
def altura_rampa(t): return 0.45 * rampa(t) + 1.0
def altura(t): return (19.0 + 4.0 * np.sin(4 * t + 0.3) + 2.5 * np.sin(9 * t + 1.9) + 1.2 * np.sin(19 * t + 0.8)
                       + 0.8 * np.sin(37 * t + 1.1) + 0.45 * np.sin(71 * t + 2.4))
def pe(t):
    r = rb(t) - rampa(t); return terreno_h(r * np.cos(t), r * np.sin(t))
def h_plato(t, d):
    return pe(t) + altura(t) + (1 - np.exp(-d / 30.0)) * (2.0 + 1.5 * np.sin(6 * t + 0.5) + 1.0 * np.sin(13 * t + 2.0))

# ---------------- ruídos ----------------
def hashf(*v):
    s = 0.0
    for k, x in enumerate(v): s = s + np.asarray(x, np.float64) * (12.9898 + 31.7 * k)
    return np.modf(np.abs(np.sin(s) * 43758.5453))[0]

class Ruido2P:
    # ruído de valor 2D, periódico em a (volta inteira = U_TOTAL), suave (interpolação cúbica de Hermite)
    def __init__(self, cel_a, cel_y, semente, y0=-40, y1=90):
        self.na = max(1, int(round(U_TOTAL / cel_a))); self.ca = U_TOTAL / self.na; self.cy = cel_y; self.y0 = y0
        self.ny = int((y1 - y0) / cel_y) + 3
        self.tab = np.random.default_rng(semente).uniform(-1, 1, (self.na, self.ny))
    def __call__(self, a, y):
        fa = a / self.ca; fy = (y - self.y0) / self.cy
        ia = np.floor(fa).astype(int); iy = np.clip(np.floor(fy).astype(int), 0, self.ny - 2)
        u = fa - ia; v = np.clip(fy - iy, 0, 1)
        u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v)
        a0 = ia % self.na; a1 = (ia + 1) % self.na; T = self.tab
        return (T[a0, iy] * (1 - u) + T[a1, iy] * u) * (1 - v) + (T[a0, iy + 1] * (1 - u) + T[a1, iy + 1] * u) * v

def fbm(a, y, cel, semente, oit=4, aniso=1.0):
    s = 0; amp = 1; tot = 0
    for o in range(oit):
        s = s + amp * Ruido2P(cel * aniso / 2 ** o, cel / 2 ** o, semente + o)(a, y); tot += amp; amp *= 0.5
    return s / tot

# ---------------- grade (colunas x linhas) ----------------
t = np.arange(NC + 1) / NC * 2 * np.pi          # a última coluna repete a primeira (fecha o anel)
a = np.arange(NC + 1) / NC * U_TOTAL           # coordenada "em volta" (m de textura)
RB = rb(t); RP = rampa(t); HT = altura_rampa(t); G = pe(t); H = altura(t); TOPO = G + H
Y_FE = TOPO - 1.8
R_FE = RB + INCLINA * (Y_FE - G)                # fim da face (onde começa a faixa de terra)

linhas_y = []; linhas_r = []; linhas_tipo = []   # tipo: 0 rocha, 1 terra, 2 platô
# 1) começa enterrado
linhas_y.append(G - 3.0); linhas_r.append(RB - RP - 1.5); linhas_tipo.append(1)
# 2) rampa de terra e cascalho
NR = 14
ruido_rampa = fbm(a[:, None], np.zeros((1, NR)) + np.arange(NR)[None, :] * 0.35, 1.6, 300, 3)
for j in range(NR):
    s = j / (NR - 1)
    y = G + s * HT
    r = RB - RP * (1 - s) ** 1.5 + 0.28 * ruido_rampa[:, j] * (1 - s) * (s > 0)
    linhas_y.append(y); linhas_r.append(r); linhas_tipo.append(1)
# 3) face de rocha
NF = 58
for j in range(1, NF + 1):
    s = j / NF
    y = (G + HT) + s * (Y_FE - G - HT)
    linhas_y.append(y); linhas_r.append(RB + INCLINA * (y - G)); linhas_tipo.append(0)
# 4) faixa de terra com a grama pendendo na beirada (dy a partir do topo, dr a partir do fim da face)
for dy, dr in [(-1.45, -0.2), (-1.1, -0.35), (-0.75, -0.5), (-0.45, -0.68), (-0.2, -0.82), (-0.05, -0.88), (0.05, -0.75), (0.1, -0.45)]:
    linhas_y.append(TOPO + dy); linhas_r.append(R_FE + dr); linhas_tipo.append(1)
# 5) platô
for d in [0.0, 0.6, 1.4, 2.5, 4.0, 6.0, 9.0, 13.0, 18.0, 25.0, 34.0, 46.0, 62.0, 80.0]:
    linhas_y.append(h_plato(t, d) + 0.1); linhas_r.append(R_FE + d); linhas_tipo.append(2)

Yg = np.stack([np.broadcast_to(v, t.shape) for v in linhas_y], 1).astype(np.float64)
Rg = np.stack([np.broadcast_to(v, t.shape) for v in linhas_r], 1).astype(np.float64)
tipo = np.array(linhas_tipo)
NL = Yg.shape[1]
A2 = np.broadcast_to(a[:, None], Yg.shape)
face = tipo == 0
print("grade", Yg.shape)

# ---------------- detalhes da face de rocha ----------------
Af = A2[:, face]; Yf = Yg[:, face]
Tf = np.broadcast_to(t[:, None], Af.shape)
# camadas: horizontais (y do mundo), levemente onduladas; cada camada entra ou sai um pouco -> beiradas e marquises
yl = (Yf + 1.2 * np.sin(Tf * 3 + 0.5) + 0.6 * np.sin(Tf * 11) + 0.5 * fbm(Af, Yf, 9.0, 10, 2, 4.0)) / 2.3
k = np.floor(yl); f = yl - k
o = 0.5 * (hashf(k) * 2 - 1) + 0.3 * (hashf(k + 100) * 2 - 1) * np.sin(Tf * (7 + (k % 5)) + k)
duro = hashf(k + 200) > 0.55                     # camadas duras saem mais e têm a borda de baixo em marquise
o = np.where(duro, o + 0.35, o - 0.1)
perfil = 0.22 * np.sin(np.pi * np.clip(f, 0, 1)) ** 0.6 - 0.12 * np.clip((0.2 - f) / 0.2, 0, 1) * duro
camada = o + perfil
# blocos fraturados (Voronoi em (a, y), com as coordenadas entortadas para as fendas ficarem irregulares)
wa = Af + 1.4 * fbm(Af, Yf, 6.0, 20, 3); wy = Yf + 0.7 * fbm(Af, Yf, 5.0, 21, 3)
rng = np.random.default_rng(5)
npts = 2600
pa = rng.uniform(0, U_TOTAL, npts); py = rng.uniform(-30, 80, npts)
esc = np.array([1.0 / 4.2, 1.0 / 2.0])
pts = np.concatenate([np.stack([pa + sh, py], 1) for sh in (-U_TOTAL, 0, U_TOTAL)]) * esc
ids = np.tile(np.arange(npts), 3)
d, ii = cKDTree(pts).query(np.stack([wa.ravel(), wy.ravel()], 1) * esc, k=2, workers=-1)
F1 = d[:, 0].reshape(Af.shape); F2 = d[:, 1].reshape(Af.shape); cel = ids[ii[:, 0]].reshape(Af.shape)
sai = rng.uniform(-0.3, 0.4, npts); aberta = rng.uniform(0.2, 1.0, npts)
fenda = (1 - np.clip((F2 - F1) / 0.09, 0, 1)) ** 1.6 * aberta[cel]
blocos = sai[cel] - 0.55 * fenda
# sulcos verticais e calombos grandes + aspereza
grande = 0.9 * fbm(Af, Yf, 14.0, 30, 3, 0.6) + 1.6 * fbm(Af, Yf, 30.0, 32, 2, 0.4)
# contrafortes: colunas largas que saem da parede, separadas por sulcos (ruído "de cristas" esticado na vertical)
crista = 1 - np.abs(fbm(Af, Yf, 26.0, 33, 3, 0.32)) * 2.2
contraforte = 1.3 * np.clip(crista, -0.6, 1.0)
grande = grande + contraforte
fino = 0.10 * fbm(Af, Yf, 1.2, 40, 3)
desl = camada + blocos + grande + fino          # positivo = sai para a frente (na direção do gnomo)
peso = np.clip((Yf - (G + HT)[:, None]) / 1.2, 0, 1) * np.clip((Y_FE[:, None] - Yf) / 1.2, 0, 1)
Rg[:, face] = Rg[:, face] - desl * peso
# terra: calombos
terra = tipo == 1
Rg[:, terra] -= 0.06 * fbm(A2[:, terra], Yg[:, terra], 0.9, 50, 2)

# ---------------- cores dos vértices: R = oclusão, G = tom do bloco, B = tom da camada, A = terra(1)/rocha(0) ----------------
ao = np.ones(Yg.shape)
ao_f = 1 - 0.75 * np.clip(fenda * 1.3, 0, 1)
# debaixo de marquise: se a rocha logo acima sai mais para a frente, fica na sombra
Rf = Rg[:, face]
for passo in (1, 2, 3, 4, 6):
    acima = np.roll(Rf, -passo, axis=1); acima[:, -passo:] = Rf[:, -passo:]
    ao_f = np.minimum(ao_f, 1 - 0.6 * np.clip((Rf - acima) / (0.35 * passo ** 0.5), 0, 1))
ao[:, face] = ao_f
# pé da rampa e faixa de terra um pouco mais escuros
ao[:, 0:2] = 0.6
cor = np.zeros(Yg.shape + (4,))
cor[..., 0] = np.clip(ao, 0, 1)
tom_b = np.full(Yg.shape, 0.5); tom_b[:, face] = rng.uniform(0, 1, npts)[cel]
tom_c = np.full(Yg.shape, 0.5); tom_c[:, face] = hashf(k + 300)
qual = np.zeros(NL); qual[len(linhas_tipo) - 22:len(linhas_tipo) - 14] = 0.5; qual[tipo == 2] = 1.0
# na faixa de terra de cima, B = posição na faixa (0 embaixo, 1 em cima): a grama escorre por cima dela
pos_faixa = np.zeros(NL); pos_faixa[len(linhas_tipo) - 22:len(linhas_tipo) - 14] = np.linspace(0.12, 1.0, 8)
tom_c = np.where(qual[None, :] == 0.5, pos_faixa[None, :], tom_c)
tom_b = np.where((tipo == 0)[None, :], tom_b, qual[None, :])
cor[..., 1] = tom_b; cor[..., 2] = tom_c
cor[..., 3] = np.where(tipo[None, :] == 0, 0.0, 1.0)
# a rocha vira terra perto da faixa de cima e da rampa (transição suave)
cor[:, face, 3] = np.clip(1 - peso * 3, 0, 1) * 0.9

# ---------------- posições (Godot: x, y, z) -> Blender (x, -z, y) ----------------
X = Rg * np.cos(t)[:, None]; Z = Rg * np.sin(t)[:, None]
# UV: u = em volta (m), v = altura (m, para baixo); no platô v continua pela distância
V = -Yg.copy()
plato = tipo == 2
V[:, plato] = -(Yg[:, plato] + (Rg[:, plato] - R_FE[:, None]))

def nova_malha(nome, P, F, UV=None, C=None):
    me = bpy.data.meshes.new(nome)
    me.vertices.add(len(P)); me.vertices.foreach_set("co", P.astype(np.float32).ravel())
    nl = len(F); me.loops.add(nl * 4); me.polygons.add(nl)
    me.loops.foreach_set("vertex_index", F.astype(np.int32).ravel())
    me.polygons.foreach_set("loop_start", np.arange(nl, dtype=np.int32) * 4)
    me.polygons.foreach_set("loop_total", np.full(nl, 4, np.int32))
    if UV is not None:
        uvl = me.uv_layers.new(name="UVMap")
        uvl.data.foreach_set("uv", UV[F.ravel()].astype(np.float32).ravel())
    if C is not None:
        ca = me.color_attributes.new("Cor", 'BYTE_COLOR', 'POINT')
        ca.data.foreach_set("color", C.astype(np.float32).ravel())
    me.update(); me.validate()
    me.polygons.foreach_set("use_smooth", np.ones(nl, bool))
    ob = bpy.data.objects.new(nome, me); bpy.context.scene.collection.objects.link(ob)
    return ob

for o in list(bpy.data.objects): bpy.data.objects.remove(o)
por_seg = NC // NSEG
for s in range(NSEG):
    c0 = s * por_seg; c1 = c0 + por_seg + 1
    nc = c1 - c0
    P = np.stack([X[c0:c1], -Z[c0:c1], Yg[c0:c1]], -1).reshape(-1, 3)
    UV = np.stack([A2[c0:c1], V[c0:c1]], -1).reshape(-1, 2)
    C = cor[c0:c1].reshape(-1, 4)
    i, j = np.meshgrid(np.arange(nc - 1), np.arange(NL - 1), indexing="ij")
    v00 = i * NL + j; v10 = (i + 1) * NL + j; v11 = (i + 1) * NL + j + 1; v01 = i * NL + j + 1
    F = np.stack([v00, v01, v11, v10], -1).reshape(-1, 4)
    nova_malha("Paredao_%02d" % s, P, F, UV, C)

# confere o lado das faces: na face de rocha a normal tem que apontar para o centro do mundo
ob = bpy.data.objects["Paredao_00"]; me = ob.data
pc = me.polygons[(10) * (NL - 1) + 40]
cen = pc.center; n = pc.normal
if n.x * cen.x + n.y * cen.y > 0:   # aponta para fora -> inverte todas
    for o in bpy.data.objects:
        o.data.flip_normals()
print("normal conferida")

# ---------------- pedregulhos (variações; o jogo espalha cópias no pé do paredão) ----------------
def pedra(k):
    r = np.random.default_rng(100 + k)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=5, radius=1.0)
    ob = bpy.context.active_object; ob.name = "Pedra_%d" % k
    me = ob.data
    P = np.zeros(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", P); P = P.reshape(-1, 3)
    dirs = P / np.linalg.norm(P, axis=1, keepdims=True)
    # cortes planos (faces de rocha partida) + calombos
    raio = np.ones(len(P))
    for _ in range(r.integers(6, 11)):
        nrm = r.normal(size=3); nrm /= np.linalg.norm(nrm); dist = r.uniform(0.6, 0.92)
        c = dirs @ nrm
        raio = np.minimum(raio, np.where(c > 1e-3, dist / np.maximum(c, 1e-3), 9))
    # arredonda os cortes (pedra gasta) e põe calombos
    ruido = np.zeros(len(P))
    for o in range(4):
        f = 1.6 * 2 ** o; v = r.normal(size=(3, 3))
        ruido += 0.5 ** o * np.sin(dirs @ v[0] * f + r.uniform(0, 6)) * np.cos(dirs @ v[1] * f + r.uniform(0, 6))
    raio = 0.75 * raio + 0.25 * np.minimum(raio, 0.95) + 0.045 * ruido
    P = dirs * raio[:, None] * np.array([r.uniform(0.9, 1.25), r.uniform(0.8, 1.1), r.uniform(0.55, 0.8)])
    me.vertices.foreach_set("co", P.astype(np.float32).ravel()); me.update()
    for p in me.polygons: p.use_smooth = True
    m = ob.modifiers.new("menos", 'DECIMATE'); m.ratio = 0.22
    bpy.ops.object.modifier_apply(modifier="menos")
    return ob
for k in range(8): pedra(k)

# ---------------- exporta ----------------
bpy.ops.export_scene.gltf(filepath=SAIDA, export_format='GLB', use_selection=False, export_apply=True,
    export_yup=True, export_normals=True, export_texcoords=True, export_tangents=False,
    export_vertex_color='ACTIVE', export_all_vertex_colors=True, export_materials='NONE', export_animations=False)
print("exportado", SAIDA)
