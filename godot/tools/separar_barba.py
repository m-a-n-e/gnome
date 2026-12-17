# Separa a barba do gnomo em uma malha própria ("Barba") com uma corrente de ossos
# (beard.1 → beard.2 → beard.3) para o balanço físico no jogo.
# Uso: python3 tools/separar_barba.py entrada.glb saida.glb
import json, struct, sys
import numpy as np
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
d = open(src, 'rb').read()
jl = struct.unpack('<I', d[12:16])[0]
j = json.loads(d[20:20 + jl])
assert not any(n.get('name') == 'Barba' for n in j['nodes']), 'já separado'
b0 = 20 + jl
bl = struct.unpack('<I', d[b0:b0 + 4])[0]
buf = bytearray(d[b0 + 8:b0 + 8 + bl])

NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}
DT = {5126: np.float32, 5121: np.uint8, 5123: np.uint16, 5125: np.uint32}
def acc(i):
    a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]
    off = v.get('byteOffset', 0) + a.get('byteOffset', 0)
    n = NC[a['type']]
    return np.frombuffer(bytes(buf), dtype=DT[a['componentType']], count=a['count'] * n, offset=off).reshape(-1, n).copy()
def novo(arr, tipo, ct, alvo=None, minmax=False):
    global buf
    while len(buf) % 4: buf.append(0)
    raw = np.ascontiguousarray(arr.astype(DT[ct])).tobytes()
    bv = {'buffer': 0, 'byteOffset': len(buf), 'byteLength': len(raw)}
    if alvo: bv['target'] = alvo
    buf += raw
    j['bufferViews'].append(bv)
    a = {'bufferView': len(j['bufferViews']) - 1, 'componentType': ct, 'count': len(arr), 'type': tipo}
    if minmax: a['min'] = arr.min(0).tolist(); a['max'] = arr.max(0).tolist()
    j['accessors'].append(a)
    return len(j['accessors']) - 1

prim = j['meshes'][0]['primitives'][0]
at = prim['attributes']
P = acc(at['POSITION']); N = acc(at['NORMAL']); UV = acc(at['TEXCOORD_0'])
J = acc(at['JOINTS_0']).astype(int); W = acc(at['WEIGHTS_0']); I = acc(prim['indices']).reshape(-1, 3).astype(int)
nomes = [j['nodes'][k]['name'] for k in j['skins'][0]['joints']]
BODY, BEARD = nomes.index('body'), nomes.index('beard')

# --- quais vértices são barba: brancos na textura, na frente, abaixo do nariz, presos ao corpo/barba
tex = np.array(Image.open(src.replace('gnomo.glb', 'gnomo_Image_0.jpg')).convert('RGB')).astype(int)
H, Wd = tex.shape[:2]
col = tex[np.clip((UV[:, 1] * H).astype(int), 0, H - 1), np.clip((UV[:, 0] * Wd).astype(int), 0, Wd - 1)]

# --- cores chapadas por triângulo (tira os pontinhos da textura e o vazamento entre ilhas de UV nos mipmaps)
PAL = np.array([[195, 8, 8], [15, 57, 46], [249, 249, 247], [8, 9, 8], [251, 195, 165]])
def amostra(uv):
    return tex[np.clip((uv[..., 1] * H).astype(int), 0, H - 1), np.clip((uv[..., 0] * Wd).astype(int), 0, Wd - 1)]
votos = np.zeros((len(I), len(PAL)))
tuv = UV[I]
for w in [(1/3, 1/3, 1/3), (0.6, 0.2, 0.2), (0.2, 0.6, 0.2), (0.2, 0.2, 0.6), (0.45, 0.45, 0.1), (0.1, 0.45, 0.45), (0.45, 0.1, 0.45)]:
    c = amostra(tuv[:, 0] * w[0] + tuv[:, 1] * w[1] + tuv[:, 2] * w[2])
    q = np.argmin(((c[:, None, :] - PAL[None]) ** 2).sum(2), 1)
    votos[np.arange(len(I)), q] += 1
tc = votos.argmax(1)
# triângulo de cor diferente de todos os vizinhos vira a cor da vizinhança
_, wq = np.unique(np.round(P, 5), axis=0, return_inverse=True); wq = wq.ravel()
ares = {}
for ti, t in enumerate(I):
    for a_, b_ in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
        ares.setdefault(tuple(sorted((wq[a_], wq[b_]))), []).append(ti)
viz_t = [[] for _ in range(len(I))]
for ts in ares.values():
    for x in ts:
        viz_t[x] += [y for y in ts if y != x]
for _ in range(3):
    novo_tc = tc.copy()
    for ti in range(len(I)):
        vs = tc[viz_t[ti]]
        if len(vs) and not (vs == tc[ti]).any():
            novo_tc[ti] = np.bincount(vs, minlength=len(PAL)).argmax()
    tc = novo_tc
# suaviza o contorno: triângulo com 2 ou 3 vizinhos de outra cor (a mesma) passa para essa cor
for _ in range(6):
    novo_tc = tc.copy()
    for ti in range(len(I)):
        vs = tc[viz_t[ti]]
        bc = np.bincount(vs, minlength=len(PAL)); bc[tc[ti]] = 0
        if bc.max() >= 2: novo_tc[ti] = bc.argmax()
    if (novo_tc == tc).all(): break
    tc = novo_tc
# entre os olhos e o nariz é pele (o branco que sobrava ali parecia um buraco)
ct = P[I].mean(1)
ax_ = np.abs(ct[:, 0])
tc[(tc == 2) & (ct[:, 2] > 0.12) & (((ct[:, 1] > 0.745) & (ax_ < 0.3)) | ((ct[:, 1] > 0.70) & (ax_ > 0.07) & (ax_ < 0.16) & (ct[:, 2] > 0.25)))] = 4
# vértice compartilhado por triângulos de cores diferentes é duplicado (borda nítida)
chave = {}; novos_v = []; I2 = np.zeros_like(I)
for ti, t in enumerate(I):
    for m, v in enumerate(t):
        k_ = (v, tc[ti])
        if k_ not in chave: chave[k_] = len(novos_v); novos_v.append(k_)
        I2[ti, m] = chave[k_]
orig = np.array([v for v, _ in novos_v]); vcor = np.array([c for _, c in novos_v])
P, N, UV, J, W, I = P[orig], N[orig], UV[orig], J[orig], W[orig], I2
col = PAL[vcor]
print('cores: vértices', len(orig), 'contagem', np.bincount(tc))
def lin(c):
    c = c / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
C = np.hstack([lin(col.astype(float)), np.ones((len(col), 1))]).astype(np.float32)
dom = J[np.arange(len(J)), W.argmax(1)]
_, wid = np.unique(np.round(P, 5), axis=0, return_inverse=True); wid = wid.ravel()
# a barba é todo triângulo branco do corpo abaixo do chapéu (a cor já é por triângulo, então o recorte segue a pintura)
cy = P[I].mean(1)[:, 1]
domt = np.array([np.bincount(dom[t], minlength=len(nomes)).argmax() for t in I])
tri_b = (tc == 2) & (cy < 0.8) & np.isin(domt, [BODY, BEARD])
par = np.arange(wid.max() + 1)
def f(x):
    while par[x] != x: par[x] = par[par[x]]; x = par[x]
    return x
for t in I[tri_b]:
    a, b, c = wid[t]
    for u, v in ((a, b), (b, c)):
        ru, rv = f(u), f(v)
        if ru != rv: par[ru] = rv
raiz = np.array([f(wid[t[0]]) for t in I[tri_b]])
grandes = [r for r in np.unique(raiz) if (raiz == r).sum() >= 30]
idx_b = np.where(tri_b)[0][np.isin(raiz, grandes)]
print('ilhas brancas', len(np.unique(raiz)), 'mantidas', len(grandes))
tri_b = np.zeros(len(I), bool); tri_b[idx_b] = True
print('triângulos da barba', tri_b.sum(), 'de', len(I))

# --- ossos da corrente, no meio da barba
bv = np.unique(I[tri_b])
Pb = P[bv]
def centro(y):
    s = np.abs(Pb[:, 1] - y) < 0.04
    return np.array([0.0, y, (Pb[s, 2].min() + Pb[s, 2].max()) / 2])
Y0 = 0.62  # acima disso a barba fica presa ao rosto
cadeia = [centro(0.62), centro(0.43), centro(0.24)]
ponta = Pb[:, 1].min()
print('ossos', [c.round(3) for c in cadeia], 'ponta', round(float(ponta), 3))

bnode = [i for i, n in enumerate(j['nodes']) if n['name'] == 'beard'][0]
def glob(ni):
    t = np.zeros(3); cur = ni
    while True:
        t += np.array(j['nodes'][cur].get('translation', [0, 0, 0]))
        pai = [k for k, n in enumerate(j['nodes']) if cur in n.get('children', [])]
        if not pai: return t
        cur = pai[0]
g_beard = glob(bnode)
pai, gpai = bnode, g_beard
novos = []
for k, c in enumerate(cadeia):
    j['nodes'].append({'name': 'beard.%d' % (k + 1), 'translation': (c - gpai).tolist()})
    ni = len(j['nodes']) - 1
    j['nodes'][pai].setdefault('children', []).append(ni)
    novos.append(ni); pai, gpai = ni, c
skin = j['skins'][0]
ibm = acc(skin['inverseBindMatrices'])
for c in cadeia:
    m = np.eye(4); m[:3, 3] = -c
    ibm = np.vstack([ibm, m.T.reshape(1, 16)])  # glTF guarda coluna por coluna
skin['joints'] += novos
skin['inverseBindMatrices'] = novo(ibm, 'MAT4', 5126)
J1, J2, J3 = len(nomes), len(nomes) + 1, len(nomes) + 2

# --- no corpo, o lugar da barba vira um peito liso: uma membrana suave (bi-laplaciana) esticada
# entre as bordas da barba, sem nenhum relevo dela
import scipy.sparse as sp, scipy.sparse.linalg as spl
nw = wid.max() + 1
Pw = np.zeros((nw, 3)); Pw[wid] = P
inb = np.zeros(nw, bool); inb[wid[I[tri_b]]] = True
borda = np.zeros(nw, bool)
for t in I[~tri_b]: borda[wid[t]] = True       # vértices que também tocam o resto do corpo
E = np.vstack([wid[I][:, [0, 1]], wid[I][:, [1, 2]], wid[I][:, [2, 0]]])
E = np.unique(np.sort(E, 1), axis=0)
A = sp.coo_matrix((np.ones(len(E) * 2), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(nw, nw)).tocsr()
A.data[:] = 1
L = sp.diags(np.asarray(A.sum(1)).ravel()) - A
# a região lisa é a barba mais 3 anéis de vértices em volta (some todo relevo da borda dela),
# só no corpo/barba e abaixo do chapéu; o resto fica preso como está
domw = np.zeros(nw, int); domw[wid] = J[np.arange(len(J)), W.argmax(1)]
podew = np.ones(nw, bool); np.logical_and.at(podew, wid, np.isin(J[np.arange(len(J)), W.argmax(1)], [BODY, BEARD]))
anel = inb.copy()
for _ in range(3):
    anel = anel | (A @ anel.astype(float) > 0)
corw = np.ones(nw, bool); np.logical_and.at(corw, wid, np.isin(vcor, [1, 2]))   # só mexe no branco e no verde
livre = anel & podew & (corw | (Pw[:, 1] < 0.6)) & (Pw[:, 1] < 0.85)   # perto do rosto, pele e chapéu ficam onde estão
L2 = (L @ L).tocsr()
F = np.where(livre)[0]; Cc = np.where(~livre)[0]
M = L[F][:, F].tocsc(); R = L[F][:, Cc]   # harmônica: sem ondas nem relevo
# formato do peito: uma superfície lisa r(y, ângulo) — a barriga redonda espelhada das costas do gnomo,
# um pouco achatada no meio — ajustada às bordas reais e recolhida onde passaria da barba.
# Cada vértice livre vai para o ponto dessa superfície no seu próprio (altura, ângulo): mechas
# sobrepostas da barba antiga caem todas na mesma superfície, com a mesma normal (nada aparece).
from scipy.interpolate import griddata
from scipy.ndimage import gaussian_filter, map_coordinates
Y_0, Y_S, F_0, F_S = 0.0, 0.01, -1.6, 0.02
ny_, nf__ = 91, 161
gy, gf = np.meshgrid(Y_0 + np.arange(ny_) * Y_S, F_0 + np.arange(nf__) * F_S, indexing='ij')
def amostra_g(G, y, f_):
    return map_coordinates(G, [(y - Y_0) / Y_S, (f_ - F_0) / F_S], order=1, mode='nearest')
costas = (domw == BODY) & ~anel & (Pw[:, 2] < -0.02) & (Pw[:, 1] < 0.85)
pts = np.c_[Pw[costas, 1], np.arctan2(Pw[costas, 0], -Pw[costas, 2])]
r_c = np.hypot(Pw[costas, 0], Pw[costas, 2])
q = np.c_[gy.ravel(), gf.ravel()]
G = griddata(pts, r_c, q, method='linear'); Gn = griddata(pts, r_c, q, method='nearest')
G = np.where(np.isnan(G), Gn, G).reshape(ny_, nf__)
G = gaussian_filter(G, 2) * (1.0 - 0.12 * np.cos(gf) ** 2)
phi = np.arctan2(Pw[:, 0], Pw[:, 2]); rw = np.hypot(Pw[:, 0], Pw[:, 2])
# ajuste às bordas: diferença entre o corpo real e o modelo nos vértices presos em volta da região lisa
Ab = A.tocsr()
viz_l = ((Ab @ livre.astype(float)) > 0) & ~livre
Db = rw[viz_l] - amostra_g(G, Pw[viz_l, 1], phi[viz_l])
Dg = griddata(np.c_[Pw[viz_l, 1], phi[viz_l]], Db, q, method='linear')
Dg = np.where(np.isnan(Dg), 0.0, Dg).reshape(ny_, nf__)
Dg = gaussian_filter(Dg, 1)
Rg = G + Dg
# folga em relação à barba: cresce da borda dela (0) até 1,5 cm no meio
bordab = inb & borda
hop = np.where(bordab, 0, 99).astype(float)
for h_ in range(1, 8):
    viz_ = (Ab @ (hop == h_ - 1).astype(float)) > 0
    hop[viz_ & inb & (hop > h_)] = h_
folga = np.minimum(0.015, 0.003 * hop) - 0.004
ib_ = np.where(inb & livre)[0]
iy = np.clip(np.round((Pw[ib_, 1] - Y_0) / Y_S).astype(int), 0, ny_ - 1)
jf = np.clip(np.round((phi[ib_] - F_0) / F_S).astype(int), 0, nf__ - 1)
for it in range(40):
    v = np.maximum(0, amostra_g(Rg, Pw[ib_, 1], phi[ib_]) - (rw[ib_] - folga[ib_]))
    if v.max() < 0.001: break
    Vg = np.zeros_like(Rg); np.maximum.at(Vg, (iy, jf), v)
    from scipy.ndimage import maximum_filter
    Vg = gaussian_filter(maximum_filter(Vg, 9), 5) * 2.0
    Rg = Rg - Vg
Rg = gaussian_filter(Rg, 3) - 0.003   # alisa de novo o resultado
print('recolhimento: iterações', it, 'violação restante', round(float(v.max()), 4))
# posições e normais (da própria superfície)
Pm = Pw.copy()
rl = amostra_g(Rg, Pw[F, 1], phi[F])
Pm[F] = np.c_[np.sin(phi[F]) * rl, Pw[F, 1], np.cos(phi[F]) * rl]
def ponto(y, f_):
    r_ = amostra_g(Rg, y, f_)
    return np.c_[np.sin(f_) * r_, y, np.cos(f_) * r_]
dy_ = ponto(Pw[F, 1] + 0.01, phi[F]) - ponto(Pw[F, 1] - 0.01, phi[F])
df_ = ponto(Pw[F, 1], phi[F] + 0.02) - ponto(Pw[F, 1], phi[F] - 0.02)
nl = np.cross(df_, dy_); nl /= np.linalg.norm(nl, axis=1, keepdims=True) + 1e-12
nl *= np.sign((nl * np.c_[np.sin(phi[F]), np.zeros(len(F)), np.cos(phi[F])]).sum(1))[:, None]
Nw = np.zeros((nw, 3)); Nw[F] = nl
virado = np.zeros(len(I), bool)
kf = livre[wid].astype(float)
P2 = Pm[wid].astype(np.float32)
Nmem = np.where(kf[:, None] > 0, Nw[wid], N).astype(np.float32)
print('peito liso: vértices livres', len(F), 'recuo médio', round(float((Pw[F, 2] - Pm[F, 2]).mean()), 3), 'máx', round(float((Pw[F, 2] - Pm[F, 2]).max()), 3))

# --- malha da barba (cópia dos triângulos, um pouco inflada para cobrir o fundo)
mapa = -np.ones(len(P), int); mapa[bv] = np.arange(len(bv))
Ib = mapa[I[tri_b]]
Pn = P[bv] + N[bv] * 0.004
Jn = np.zeros((len(bv), 4), int); Wn = np.zeros((len(bv), 4), np.float32)
ys = [c[1] for c in cadeia]
for i, v in enumerate(bv):
    y = P[v, 1]
    if y >= Y0 + 0.08:
        w = {}
        for q, x in zip(J[v], W[v]):
            if x > 0: q = BODY if q == BEARD else q; w[q] = w.get(q, 0) + x
        for m, (q, x) in enumerate(sorted(w.items(), key=lambda e: -e[1])[:4]): Jn[i, m] = q; Wn[i, m] = x
        continue
    # entre os ossos da corrente
    if y >= ys[1]: a, b, t = J1, J2, (ys[0] - y) / (ys[0] - ys[1])
    elif y >= ys[2]: a, b, t = J2, J3, (ys[1] - y) / (ys[1] - ys[2])
    else: a, b, t = J3, J3, 0.0
    t = float(np.clip(t, 0, 1)); t = t * t * (3 - 2 * t)
    w = {}
    w[a] = w.get(a, 0) + 1 - t; w[b] = w.get(b, 0) + t
    # perto do queixo mistura com o rosto para não rasgar
    k = float(np.clip((y - (Y0 - 0.04)) / 0.12, 0, 1))
    if k > 0:
        w = {q: x * (1 - k) for q, x in w.items()}
        for q, x in zip(J[v], W[v]):
            if x > 0: q = BODY if q == BEARD else q; w[q] = w.get(q, 0) + x * k
    it = sorted(w.items(), key=lambda e: -e[1])[:4]
    s = sum(x for _, x in it)
    for m, (q, x) in enumerate(it): Jn[i, m] = q; Wn[i, m] = x / s
# contorno da barba sem serrilhado: suaviza a linha da borda (só ao longo dela)
wb = wid[bv]
from collections import Counter as _C
ea = _C()
for t in wb[Ib]:
    for a_, b_ in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])): ea[tuple(sorted((a_, b_)))] += 1
bviz = {}
for (a_, b_), c in ea.items():
    if c == 1: bviz.setdefault(a_, []).append(b_); bviz.setdefault(b_, []).append(a_)
bw = {}
for i, w_ in enumerate(wb): bw.setdefault(w_, []).append(i)
pos = {w_: Pn[bw[w_][0]].copy() for w_ in bviz}
pos_c = {w_: P2[bv[bw[w_][0]]].copy() for w_ in bviz}
for _ in range(8):
    novo_p = {}
    for w_, vs in bviz.items():
        if len(vs) != 2: novo_p[w_] = pos[w_]; continue
        novo_p[w_] = 0.5 * pos[w_] + 0.25 * (pos[vs[0]] + pos[vs[1]])
    pos = novo_p
P2b = P2[bv].copy()
for w_ in bviz:
    d_ = pos[w_] - Pn[bw[w_][0]]
    for i in bw[w_]:
        Pn[i] = pos[w_]; P2b[i] = P2b[i] + d_
print('borda suavizada', len(bviz))
# costas da barba: a mesma superfície no formato recuado, com a face virada, formando um volume fechado
nb = len(bv)
Pc = P2b + Nmem[bv] * 0.002
Pn = np.vstack([Pn, Pc]); Nn = np.vstack([N[bv], -Nmem[bv]]); UVn = np.vstack([UV[bv], UV[bv]])
Jn = np.vstack([Jn, Jn]); Wn = np.vstack([Wn, Wn])
Ib = np.vstack([Ib, Ib[:, ::-1] + nb])
# aro: fecha a borda entre a frente e as costas da barba
from collections import Counter
ar = Counter()
for t in Ib[:len(Ib) // 2]:
    for a_, b_ in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])): ar[(a_, b_)] += 1
aro = [(a_, b_) for (a_, b_), c in ar.items() if (b_, a_) not in ar]
Ib = np.vstack([Ib] + [np.array([[b_, a_, a_ + nb], [b_, a_ + nb, b_ + nb]]) for a_, b_ in aro])
print('aro', len(aro))
bprim = {'attributes': {
    'POSITION': novo(Pn.astype(np.float32), 'VEC3', 5126, 34962, True),
    'NORMAL': novo(Nn.astype(np.float32), 'VEC3', 5126, 34962),
    'TEXCOORD_0': novo(UVn, 'VEC2', 5126, 34962),
    'JOINTS_0': novo(Jn, 'VEC4', 5121, 34962),
    'WEIGHTS_0': novo(Wn, 'VEC4', 5126, 34962),
    'COLOR_0': novo(np.tile(np.append(lin(PAL[2].astype(float)), 1.0), (len(Pn), 1)).astype(np.float32), 'VEC4', 5126, 34962)},
    'indices': novo(Ib.reshape(-1, 1), 'SCALAR', 5123 if len(Pn) < 65535 else 5125, 34963),
    'material': prim['material'], 'mode': 4}
j['meshes'].append({'name': 'Barba', 'primitives': [bprim]})
j['nodes'].append({'name': 'Barba', 'mesh': len(j['meshes']) - 1, 'skin': 0})
rig = [i for i, n in enumerate(j['nodes']) if n['name'] == 'GnomeRig'][0]
j['nodes'][rig]['children'].append(len(j['nodes']) - 1)

# o forro do corpo fica um pouco mais para dentro que as costas da barba
# o corpo é regravado inteiro (os vértices foram duplicados nas bordas de cor)
# o forro embaixo da barba fica verde como a roupa, recuado: não aparece uma segunda barba parada
C2 = C.copy()
dom2 = J[np.arange(len(J)), W.argmax(1)]
verde = np.append(lin(PAL[1].astype(float)), 1.0)
mk = kf * np.isin(vcor, [1, 2])   # o que foi alisado vira roupa (pele, chapéu e cinto mantêm a cor)
# todo o branco da frente do corpo (o que sobra em volta da barba) também vira roupa
mk[(vcor == 2) & (P[:, 1] < 0.8) & np.isin(dom2, [BODY, BEARD])] = 1.0
mk = mk[:, None]
C2 = (C2 * (1 - mk) + verde * mk).astype(np.float32)
# perto do rosto, o que sobra por baixo da barba é pele (se a borda dela recuar, aparece rosto e não roupa)
pele = np.append(lin(PAL[4].astype(float)), 1.0)
rosto = (vcor == 2) & (P[:, 1] > 0.6) & (P[:, 2] > 0.1)
C2[rosto] = pele
# o corpo não segue mais o osso da barba: o peso que era dela passa para o corpo
Jc = J.copy(); Wc = W.astype(np.float32).copy()
for i in np.where((J == BEARD).any(1))[0]:
    w = {}
    for q, x in zip(J[i], W[i]):
        if x > 0: q = BODY if q == BEARD else q; w[q] = w.get(q, 0) + x
    it = sorted(w.items(), key=lambda e: -e[1])[:4]
    Jc[i] = 0; Wc[i] = 0
    for m, (q, x) in enumerate(it): Jc[i, m] = q; Wc[i, m] = x
# os "pés" do modelo eram só o fundo do corpo: ao andar viravam uma lâmina fina.
# Agora o corpo não segue os ossos dos pés; main.gd põe botas de verdade neles.
FL, FR = nomes.index('foot.L'), nomes.index('foot.R')
wpe = np.stack([(Wc * (Jc == FL)).sum(1), (Wc * (Jc == FR)).sum(1)], 1)
sapato = np.zeros(len(Jc), bool)   # o fundo do corpo não segue mais os pés: no jogo há botas próprias presas aos ossos dos pés
lado = np.where(wpe[:, 0] >= wpe[:, 1], FL, FR)
for i in np.where(sapato)[0]:
    Jc[i] = [lado[i], 0, 0, 0]; Wc[i] = [1, 0, 0, 0]
for i in np.where(~sapato & (wpe.sum(1) > 0))[0]:
    w = {}
    for q, x in zip(Jc[i], Wc[i]):
        if x > 0: q = BODY if q in (FL, FR) else q; w[q] = w.get(q, 0) + x
    Jc[i] = 0; Wc[i] = 0
    for m, (q, x) in enumerate(sorted(w.items(), key=lambda e: -e[1])[:4]): Jc[i, m] = q; Wc[i, m] = x
print('sapatos rígidos', int(sapato.sum()), 'corpo solto dos pés', int((~sapato & (wpe.sum(1) > 0)).sum()))
print('vértices do corpo soltos do osso da barba', int((J == BEARD).any(1).sum()))
prim['attributes'] = {
    'POSITION': novo((P2 - Nmem * (kf * 0.025)[:, None]).astype(np.float32), 'VEC3', 5126, 34962, True),
    'NORMAL': novo(Nmem, 'VEC3', 5126, 34962),
    'TEXCOORD_0': novo(UV, 'VEC2', 5126, 34962),
    'JOINTS_0': novo(Jc, 'VEC4', 5121, 34962),
    'WEIGHTS_0': novo(Wc.astype(np.float32), 'VEC4', 5126, 34962),
    'COLOR_0': novo(C2, 'VEC4', 5126, 34962)}
prim['indices'] = novo(I[~virado].reshape(-1, 1), 'SCALAR', 5125, 34963)
# o material passa a usar só a cor dos vértices
m0 = j['materials'][prim['material']]['pbrMetallicRoughness']; m0.pop('baseColorTexture', None)

# --- grava
j['buffers'][0]['byteLength'] = len(buf)
while len(buf) % 4: buf.append(0)
js = json.dumps(j, separators=(',', ':')).encode()
while len(js) % 4: js += b' '
out = struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(buf))
out += struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(buf), 0x004E4942) + bytes(buf)
open(dst, 'wb').write(out)
print('ok', dst)
