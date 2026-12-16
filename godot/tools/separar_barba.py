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
branco = (col.min(1) > 150) & (col.max(1) - col.min(1) < 60)
dom = J[np.arange(len(J)), W.argmax(1)]
sel = branco & (P[:, 2] > 0.08) & (P[:, 1] < 0.78) & np.isin(dom, [BODY, BEARD])
# solda por posição para que costuras de UV não quebrem a seleção
_, wid = np.unique(np.round(P, 5), axis=0, return_inverse=True); wid = wid.ravel()
selw = np.zeros(wid.max() + 1, bool); np.logical_or.at(selw, wid, sel)
# triângulos com os três cantos na barba; fecha buraquinhos (2 de 3)
tsel = selw[wid[I]].sum(1)
tri_b = tsel == 3
tri_b |= (tsel == 2)
# remove ilhas pequenas (pontinhos brancos soltos)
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
cont = {r: (raiz == r).sum() for r in np.unique(raiz)}
grande = max(cont, key=cont.get)
idx_b = np.where(tri_b)[0][raiz == grande]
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

# --- no corpo, o lugar da barba vira um "forro" recuado, para não aparecer buraco quando ela balança
borda = np.zeros(wid.max() + 1, bool)
for t in I[~tri_b]: borda[wid[t]] = True       # vértices que também tocam o resto do corpo
dentro = selw & ~borda
# distância (em saltos) até a borda, para recuar aos poucos
dist = np.full(wid.max() + 1, 99); dist[borda & selw] = 0
viz = [[] for _ in range(wid.max() + 1)]
for t in I[tri_b]:
    a, b, c = wid[t]; viz[a] += [b, c]; viz[b] += [a, c]; viz[c] += [a, b]
fila = list(np.where(dist == 0)[0])
while fila:
    nf = []
    for u in fila:
        for v in viz[u]:
            if dist[v] > dist[u] + 1: dist[v] = dist[u] + 1; nf.append(v)
    fila = nf
kf = np.clip(dist[wid] / 6.0, 0, 1) * (P[:, 1] < Y0 + 0.06)
kf[~selw[wid]] = 0
P2 = P.copy()
P2[:, 2] = P[:, 2] - kf * np.clip(P[:, 2] - 0.2, 0, None) * 0.7   # achata a barba de baixo em direção ao peito
P2 -= N * (kf * 0.012)[:, None]

# --- malha da barba (cópia dos triângulos, um pouco inflada para cobrir o fundo)
mapa = -np.ones(len(P), int); mapa[bv] = np.arange(len(bv))
Ib = mapa[I[tri_b]]
Pn = P[bv] + N[bv] * 0.004
Jn = np.zeros((len(bv), 4), int); Wn = np.zeros((len(bv), 4), np.float32)
ys = [c[1] for c in cadeia]
for i, v in enumerate(bv):
    y = P[v, 1]
    if y >= Y0 + 0.08:
        Jn[i], Wn[i] = J[v], W[v]; continue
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
            if x > 0: w[q] = w.get(q, 0) + x * k
    it = sorted(w.items(), key=lambda e: -e[1])[:4]
    s = sum(x for _, x in it)
    for m, (q, x) in enumerate(it): Jn[i, m] = q; Wn[i, m] = x / s
# costas da barba: a mesma superfície no formato recuado, com a face virada, formando um volume fechado
nb = len(bv)
Pc = P2[bv] - N[bv] * 0.002
Pn = np.vstack([Pn, Pc]); Nn = np.vstack([N[bv], -N[bv]]); UVn = np.vstack([UV[bv], UV[bv]])
Jn = np.vstack([Jn, Jn]); Wn = np.vstack([Wn, Wn])
Ib = np.vstack([Ib, Ib[:, ::-1] + nb])
bprim = {'attributes': {
    'POSITION': novo(Pn.astype(np.float32), 'VEC3', 5126, 34962, True),
    'NORMAL': novo(Nn.astype(np.float32), 'VEC3', 5126, 34962),
    'TEXCOORD_0': novo(UVn, 'VEC2', 5126, 34962),
    'JOINTS_0': novo(Jn, 'VEC4', 5121, 34962),
    'WEIGHTS_0': novo(Wn, 'VEC4', 5126, 34962),
    'COLOR_0': novo(np.vstack([C[bv], C[bv]]), 'VEC4', 5126, 34962)},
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
mk = np.clip(kf * 4.0, 0, 1)
# todo o branco da frente do corpo (o que sobra em volta da barba) também vira roupa
mk[(vcor == 2) & (P[:, 2] > 0.05) & (P[:, 1] < 0.8) & np.isin(dom2, [BODY, BEARD])] = 1.0
mk = mk[:, None]
C2 = (C2 * (1 - mk) + verde * mk).astype(np.float32)
prim['attributes'] = {
    'POSITION': novo((P2 - N * (kf * 0.03)[:, None]).astype(np.float32), 'VEC3', 5126, 34962, True),
    'NORMAL': novo(N, 'VEC3', 5126, 34962),
    'TEXCOORD_0': novo(UV, 'VEC2', 5126, 34962),
    'JOINTS_0': novo(J, 'VEC4', 5121, 34962),
    'WEIGHTS_0': novo(W.astype(np.float32), 'VEC4', 5126, 34962),
    'COLOR_0': novo(C2, 'VEC4', 5126, 34962)}
prim['indices'] = novo(I.reshape(-1, 1), 'SCALAR', 5125, 34963)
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
