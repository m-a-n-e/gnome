# Três formatos de cogumelo estilizado (como a referência pintada à mão) + texturas.
#   1 "largo":  chapéu largo e baixo com aba evasê e beirada enrolada, pé gordo (mais largo embaixo)
#   2 "redondo": chapéu de sino arredondado, pé curto e curvo
#   3 "cônico": chapéu alto e pontudo (ponta arredondada), pé fino e comprido
# Cada um tem duas peças separadas: Chapeu (por cima + aba + lamelas por baixo) e Pe.
# Texturas (assets/cogumelos/):
#   chapeu_N.png  RGBA: R = tom pintado (0 escuro, 1 claro), G = bolinhas, B = parte de baixo (lamelas),
#                       A = oclusão/sulcos das lamelas. A cor do chapéu vem do jogo (cada cogumelo uma cor).
#   chapeu_N_normal.jpg, pe_N.jpg (cor), pe_N_normal.jpg
# Uso: python3 gerar_cogumelos.py <pasta do projeto godot>
import sys, math, numpy as np, cv2
from scipy.spatial import cKDTree
import bpy

PROJ = sys.argv[1]
SAIDA_TEX = PROJ + "/assets/cogumelos"
SAIDA_GLB = PROJ + "/assets/cogumelos/cogumelos.glb"
NC_CHAPEU, NL_CHAPEU = 26, 24      # colunas em volta e linhas ao longo do perfil
NC_PE, NL_PE = 14, 10
TEX = 1024

# ---------------- formatos ----------------
# perfil do chapéu: (r, z) do topo (r=0) descendo por fora, contornando a beirada e voltando por baixo até o pé
FORMAS = [
    dict(nome="largo",
         chapeu=[(0.0, 1.00), (0.15, 0.99), (0.30, 0.95), (0.42, 0.87), (0.50, 0.785), (0.56, 0.715), (0.615, 0.67), (0.66, 0.645),
                 (0.695, 0.628), (0.712, 0.598), (0.698, 0.566), (0.652, 0.553), (0.55, 0.575), (0.38, 0.61), (0.22, 0.632), (0.13, 0.645)],
         borda=7, pe_alt=0.66, pe_r=[(0.0, 0.235), (0.12, 0.245), (0.3, 0.22), (0.55, 0.18), (0.8, 0.155), (1.0, 0.16)],
         curva=0.03, bolinhas=(11, 0.07, 0.12), sulcos=24),
    dict(nome="redondo",
         chapeu=[(0.0, 0.80), (0.13, 0.79), (0.25, 0.75), (0.35, 0.68), (0.42, 0.59), (0.465, 0.50), (0.49, 0.44),
                 (0.505, 0.41), (0.50, 0.385), (0.475, 0.37), (0.43, 0.375), (0.33, 0.405), (0.2, 0.43), (0.09, 0.445)],
         borda=7, pe_alt=0.43, pe_r=[(0.0, 0.15), (0.15, 0.155), (0.4, 0.125), (0.7, 0.11), (1.0, 0.115)],
         curva=0.09, bolinhas=(9, 0.055, 0.095), sulcos=17),
    dict(nome="conico",
         chapeu=[(0.0, 1.28), (0.06, 1.27), (0.13, 1.23), (0.20, 1.16), (0.26, 1.07), (0.31, 0.98), (0.345, 0.91),
                 (0.37, 0.865), (0.383, 0.84), (0.38, 0.818), (0.355, 0.806), (0.31, 0.815), (0.2, 0.85), (0.075, 0.88)],
         borda=7, pe_alt=0.86, pe_r=[(0.0, 0.115), (0.12, 0.12), (0.35, 0.095), (0.7, 0.08), (1.0, 0.085)],
         curva=0.07, bolinhas=(12, 0.04, 0.075), sulcos=14),
]

def spline(pts, n=600):
    # Catmull-Rom pelos pontos, amostrada fina
    P = np.array(pts, float); P = np.vstack([P[0] * 2 - P[1], P, P[-1] * 2 - P[-2]])
    out = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        for t in np.linspace(0, 1, n // (len(P) - 3), endpoint=False):
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(P[-2]); return np.array(out)

def perfil(pts, nl):
    d = spline(pts)
    seg = np.linalg.norm(np.diff(d, axis=0), axis=1)
    # mais linhas onde curva (beirada)
    ang = np.zeros(len(d)); v = np.diff(d, axis=0); a = np.arctan2(v[:, 1], v[:, 0])
    curv = np.abs(np.angle(np.exp(1j * np.diff(a)))); ang[1:-1] = curv
    peso = seg * (1 + 0.0) + 0.012 * ang[1:]
    acc = np.concatenate([[0], np.cumsum(peso)]); acc /= acc[-1]
    s_arco = np.concatenate([[0], np.cumsum(seg)]); s_arco /= s_arco[-1]
    alvo = np.linspace(0, 1, nl)
    r = np.interp(alvo, acc, d[:, 0]); z = np.interp(alvo, acc, d[:, 1])
    return r, z, d, s_arco, acc

def hashv(*a):
    s = 0
    for k, x in enumerate(a): s = s + np.asarray(x, float) * (12.9898 + 31.7 * k)
    return np.modf(np.abs(np.sin(s) * 43758.5453))[0]

def ruido3(p, esc, semente):
    # ruído de valor 3D suave
    q = p * esc + semente * 17.3
    i = np.floor(q); f = q - i; f = f * f * (3 - 2 * f)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * (f[..., 2] if dz else 1 - f[..., 2])
                out = out + w * (hashv(i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz) * 2 - 1)
    return out

def fbm3(p, esc, semente, oit=4):
    s = 0; a = 1; t = 0
    for o in range(oit): s = s + a * ruido3(p, esc * 2 ** o, semente + o); t += a; a *= 0.5
    return s / t

def normal_map(h, forca, wrap_x=True):
    hb = cv2.copyMakeBorder(h.astype(np.float32), 2, 2, 2, 2, cv2.BORDER_WRAP if wrap_x else cv2.BORDER_REPLICATE)
    hb[:2] = hb[2]; hb[-2:] = hb[-3]
    gx = cv2.Sobel(hb, cv2.CV_32F, 1, 0, ksize=3)[2:-2, 2:-2]; gy = cv2.Sobel(hb, cv2.CV_32F, 0, 1, ksize=3)[2:-2, 2:-2]
    n = np.dstack([-gx * forca, gy * forca, np.ones_like(gx)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    return np.clip((n * 0.5 + 0.5) * 255, 0, 255).astype(np.uint8)[:, :, ::-1]

def borrar(a, s):
    m = int(s * 3) + 2
    b = cv2.copyMakeBorder(a.astype(np.float32), 0, 0, m, m, cv2.BORDER_WRAP)
    b = cv2.GaussianBlur(b, (0, 0), s); return b[:, m:-m]

def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

# ---------------- textura do chapéu ----------------
def textura_chapeu(k, F, d, acc):
    rng = np.random.default_rng(10 + k)
    H = W = TEX
    v = (np.arange(H) + 0.5) / H                      # posição no perfil (0 topo, 1 junto ao pé)
    u = (np.arange(W) + 0.5) / W
    r = np.interp(v, acc, d[:, 0]); z = np.interp(v, acc, d[:, 1])
    th = u * 2 * np.pi
    P = np.stack([r[:, None] * np.cos(th)[None, :], r[:, None] * np.sin(th)[None, :], np.broadcast_to(z[:, None], (H, W))], -1)
    # onde acaba a parte de cima (começo da beirada) e onde começa a parte de baixo
    i_borda = F["borda"]
    pts = np.array(F["chapeu"]); n_pts = len(pts)
    s_borda = i_borda / (n_pts - 1); s_baixo = (i_borda + 3) / (n_pts - 1)
    # o perfil foi reamostrado: acha a posição (0..1) dos pontos de controle
    def pos_ctrl(j):
        alvo = pts[j]; dd = np.linalg.norm(d - alvo, axis=1); return acc[np.argmin(dd)]
    s_borda = pos_ctrl(i_borda); s_fim_borda = pos_ctrl(i_borda + 2); s_baixo = pos_ctrl(i_borda + 3)
    V = np.broadcast_to(v[:, None], (H, W))
    # tom pintado: claro no topo, escurece para a aba, pinceladas largas e uma faixa clara na beirada
    t_topo = np.clip(V / s_borda, 0, 1)
    tom = 0.86 - 0.5 * t_topo ** 1.3
    pincel = fbm3(P * np.array([1, 1, 0.6]), 5.0, 1 + k, 4)
    tom += 0.07 * pincel + 0.035 * fbm3(P, 22.0, 3 + k, 3)
    vinco = np.exp(-((V - (s_borda - 0.035)) / 0.02) ** 2)          # dobra logo acima da beirada
    tom -= 0.12 * vinco
    labio = sstep(s_borda - 0.01, s_borda + 0.03, V) * (1 - sstep(s_fim_borda - 0.01, s_fim_borda + 0.04, V))
    tom = np.where(V > s_borda - 0.01, 0.42 + 0.28 * labio + 0.05 * pincel, tom)
    # bolinhas na parte de cima, posicionadas na superfície 3D (não esticam perto da ponta)
    nb, rmin, rmax = F["bolinhas"]
    centros = []; raios = []
    tent = 0
    while len(centros) < nb and tent < 5000:
        tent += 1
        sv = rng.uniform(0.0, s_borda - 0.06)
        if rng.uniform() > np.interp(sv, acc, d[:, 0]) / max(d[:, 0]) + 0.15: continue   # pela área
        a = rng.uniform(0, 2 * np.pi)
        rr = np.interp(sv, acc, d[:, 0]); zz = np.interp(sv, acc, d[:, 1])
        c = np.array([rr * np.cos(a), rr * np.sin(a), zz])
        ra = rng.uniform(rmin, rmax) * (1.0 - 0.35 * sv / s_borda)
        if any(np.linalg.norm(c - cc) < (ra + rc) * 1.25 for cc, rc in zip(centros, raios)): continue
        centros.append(c); raios.append(ra)
    centros = np.array(centros); raios = np.array(raios)
    dist, idx = cKDTree(centros).query(P.reshape(-1, 3), k=1, workers=-1)
    dist = dist.reshape(H, W); idx = idx.reshape(H, W)
    forma = 1 + 0.16 * fbm3(P, 30.0, 20 + k, 2) + 0.08 * ruido3(P, 70.0, 30 + k)
    dn = dist / (raios[idx] * forma)
    bol = sstep(1.0, 0.86, dn) * (V < s_borda)
    centro_bol = 1 - np.clip(dn, 0, 1) ** 2
    tom = np.where(bol > 0.01, tom * (1 - bol) + bol * (0.72 + 0.28 * centro_bol + 0.04 * pincel), tom)
    # parte de baixo: lamelas radiais (sulcos ao longo do perfil), escurecendo para o meio
    baixo = sstep(s_fim_borda, s_baixo + 0.04, V)
    n_lam = 72
    fase = th * n_lam / 2 + 0.6 * np.sin(th * 7 + 1.3)
    lam = np.abs(np.sin(fase))[None, :] ** 0.6
    lam = np.broadcast_to(lam, (H, W))
    curta = (np.floor(fase / np.pi) % 2 == 1)[None, :] & (V > s_baixo + (1 - s_baixo) * 0.45)   # lamelas curtas só na borda
    sulco = np.where(curta, 0.15, 1 - lam)
    ao = np.ones((H, W))
    ao = np.where(baixo > 0, 1 - baixo * (0.35 * sulco + 0.45 * sstep(s_baixo, 1.0, V)), ao)
    ao *= 1 - 0.25 * vinco
    tom = np.where(baixo > 0.5, 0.35 + 0.2 * (1 - sulco), tom)
    cor = np.stack([np.clip(tom, 0, 1), bol, baixo, np.clip(ao, 0, 1)], -1)
    cv2.imwrite(f"{SAIDA_TEX}/chapeu_{k + 1}.png", cv2.cvtColor((cor * 255).astype(np.uint8), cv2.COLOR_RGBA2BGRA), [cv2.IMWRITE_PNG_COMPRESSION, 9])
    # relevo: lamelas fundas, bolinhas um tiquinho em alto-relevo, calombos suaves
    h = 0.12 * fbm3(P, 6.0, 40 + k, 2) + 0.35 * bol - 1.8 * baixo * sulco - 0.6 * vinco
    cv2.imwrite(f"{SAIDA_TEX}/chapeu_{k + 1}_normal.jpg", normal_map(h, 1.6), [cv2.IMWRITE_JPEG_QUALITY, 93])
    return s_borda

# ---------------- textura do pé ----------------
def textura_pe(k, F):
    rng = np.random.default_rng(50 + k)
    H, W = TEX, TEX // 2
    v = (np.arange(H) + 0.5) / H          # 0 = topo (embaixo do chapéu), 1 = chão
    u = (np.arange(W) + 0.5) / W
    U, V = np.meshgrid(u, v)
    alt = 1 - V
    base = np.array([0.99, 0.9, 0.77])
    # degradê: sombra do chapéu em cima, claro no meio, brilho quente embaixo, terra no pé
    claro = 0.7 + 0.3 * sstep(0.0, 0.2, V)
    quente = sstep(0.35, 0.92, V)
    cor = base[None, None, :] * claro[..., None]
    cor = cor * (1 - 0.5 * quente[..., None]) + np.array([1.0, 0.76, 0.45])[None, None, :] * (0.5 * quente)[..., None]
    cor = cor * (1 - 0.5 * sstep(0.93, 1.0, V))[..., None] + np.array([0.35, 0.26, 0.2])[None, None, :] * (0.5 * sstep(0.93, 1.0, V))[..., None]
    # sulcos verticais pintados: linhas onduladas que começam e terminam em alturas diferentes
    h = np.zeros((H, W), np.float32); linha = np.zeros((H, W), np.float32); brilho = np.zeros((H, W), np.float32)
    for s in range(F["sulcos"]):
        x0 = (s + rng.uniform(-0.3, 0.3)) / F["sulcos"] * W
        y0 = rng.uniform(0.0, 0.15) * H; y1 = rng.uniform(0.55, 1.0) * H
        amp = rng.uniform(2, 7); fr = rng.uniform(1.5, 3.5); fa = rng.uniform(0, 6)
        ys = np.arange(int(y0), int(y1))
        xs = x0 + amp * np.sin(ys / H * fr * 2 * np.pi + fa) + rng.uniform(-3, 3) * ys / H
        larg = rng.uniform(1.2, 2.6)
        for dx in range(-8, 9):
            xi = (np.round(xs).astype(int) + dx) % W
            peso = np.exp(-(dx / larg) ** 2)
            fade = np.minimum(1, np.minimum((ys - y0) / 60, (y1 - ys) / 90))
            linha[ys, xi] = np.maximum(linha[ys, xi], peso * fade)
            hl = np.exp(-((dx - larg * 2.2) / (larg * 1.5)) ** 2) * fade * 0.7
            brilho[ys, xi] = np.maximum(brilho[ys, xi], hl)
            h[ys, xi] -= peso * fade * 0.8
    escuro = np.array([0.55, 0.45, 0.50])
    cor = cor * (1 - 0.55 * linha[..., None]) + escuro[None, None, :] * (0.55 * linha * claro)[..., None]
    cor = cor * (1 + 0.12 * brilho[..., None])
    # pinceladas suaves
    th = U * 2 * np.pi
    P = np.stack([np.cos(th) * 0.15, np.sin(th) * 0.15, alt * F["pe_alt"]], -1)
    cor *= (1 + 0.06 * fbm3(P * np.array([1, 1, 0.3]), 8.0, 60 + k, 4))[..., None]
    cv2.imwrite(f"{SAIDA_TEX}/pe_{k + 1}.jpg", (np.clip(cor[:, :, ::-1], 0, 1) * 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 92])
    h += 0.25 * fbm3(P, 30.0, 70 + k, 2)
    cv2.imwrite(f"{SAIDA_TEX}/pe_{k + 1}_normal.jpg", normal_map(borrar(h, 0.8), 2.0), [cv2.IMWRITE_JPEG_QUALITY, 93])

# ---------------- malhas ----------------
def nova_malha(nome, P, F, UV):
    me = bpy.data.meshes.new(nome)
    me.vertices.add(len(P)); me.vertices.foreach_set("co", P.astype(np.float32).ravel())
    nl = len(F); me.loops.add(nl * 4); me.polygons.add(nl)
    me.loops.foreach_set("vertex_index", F.astype(np.int32).ravel())
    me.polygons.foreach_set("loop_start", np.arange(nl, dtype=np.int32) * 4)
    me.polygons.foreach_set("loop_total", np.full(nl, 4, np.int32))
    uvl = me.uv_layers.new(name="UVMap"); uvl.data.foreach_set("uv", UV[F.ravel()].astype(np.float32).ravel())
    me.update(); me.validate()
    me.polygons.foreach_set("use_smooth", np.ones(nl, bool))
    ob = bpy.data.objects.new(nome, me); bpy.context.scene.collection.objects.link(ob)
    return ob

def grade(nc, nl):
    i, j = np.meshgrid(np.arange(nc), np.arange(nl - 1), indexing="ij")
    a = i * nl + j; b = (i + 1) * nl + j
    return np.stack([a, b, b + 1, a + 1], -1).reshape(-1, 4)

for o in list(bpy.data.objects): bpy.data.objects.remove(o)
import os; os.makedirs(SAIDA_TEX, exist_ok=True)
for k, F in enumerate(FORMAS):
    rng = np.random.default_rng(k)
    r, z, d, s_arco, acc = perfil(F["chapeu"], NL_CHAPEU)
    textura_chapeu(k, F, d, acc)
    textura_pe(k, F)
    # pé: torneado, levemente curvo
    h = F["pe_alt"]; z_topo = h + 0.04
    zp = np.linspace(-0.06, z_topo, NL_PE)
    rp = np.interp(zp / h, [p[0] for p in F["pe_r"]], [p[1] for p in F["pe_r"]])
    th = np.linspace(0, 2 * np.pi, NC_PE + 1)
    curva = F["curva"]
    off_x = curva * np.clip(zp / h, 0, None) ** 2
    rr = rp[None, :] * (1 + 0.035 * np.sin(3 * th[:, None] + zp[None, :] * 9) + 0.02 * np.sin(5 * th[:, None] + 1.0))
    X = rr * np.cos(th)[:, None] + off_x[None, :]; Y = rr * np.sin(th)[:, None]; Z = np.broadcast_to(zp[None, :], X.shape)
    UV = np.stack([np.broadcast_to((th / (2 * np.pi))[:, None], X.shape), np.broadcast_to(np.clip(zp / z_topo, 0, 1)[None, :], X.shape)], -1)
    ob = nova_malha(f"Cog{k + 1}_Pe", np.stack([X, Y, Z], -1).reshape(-1, 3), grade(NC_PE, NL_PE), UV.reshape(-1, 2))
    # chapéu: torneado, com a aba ondulada; inclina junto com a ponta do pé
    th = np.linspace(0, 2 * np.pi, NC_CHAPEU + 1)
    ond = 1 + 0.035 * np.sin(3 * th + 0.7 + k) + 0.02 * np.sin(5 * th + 2.0) + 0.012 * np.sin(8 * th)
    peso_ond = np.clip((np.arange(NL_CHAPEU) / (NL_CHAPEU - 1)) * 2.2, 0, 1)   # o topo não ondula
    R = r[None, :] * (1 + (ond[:, None] - 1) * peso_ond[None, :])
    Zc = z[None, :] + 0.025 * np.sin(2 * th + k)[:, None] * peso_ond[None, :] * (r[None, :] / r.max())
    X = R * np.cos(th)[:, None]; Y = R * np.sin(th)[:, None]
    # inclinação: segue a tangente da ponta do pé
    incl = math.atan2(2 * curva / h, 1.0)
    ca, sa = math.cos(incl), math.sin(incl)
    zc = Zc - h
    X2 = X * ca + zc * sa; Z2 = -X * sa + zc * ca + h
    X2 = X2 + curva
    UV = np.stack([np.broadcast_to((th / (2 * np.pi))[:, None], X.shape), np.broadcast_to((1 - np.linspace(0, 1, NL_CHAPEU))[None, :], X.shape)], -1)
    # a amostragem do perfil usa "acc" (mesma da textura): linha j está em v = j/(NL-1)
    nova_malha(f"Cog{k + 1}_Chapeu", np.stack([X2, Y, Z2], -1).reshape(-1, 3), grade(NC_CHAPEU, NL_CHAPEU), UV.reshape(-1, 2))
    print("cogumelo", k + 1, F["nome"], "altura %.2f" % (Z2.max()))

# confere a direção das faces (para fora)
for o in bpy.data.objects:
    me = o.data; nl = NL_PE if "Pe" in o.name else NL_CHAPEU
    p = me.polygons[5 * (nl - 1) + (5 if "Pe" in o.name else 4)]
    c = p.center; n = p.normal
    fora = (n.x * c.x + n.y * c.y) > 0 if "Pe" in o.name else n.z > 0
    if not fora: me.flip_normals()
    print(o.name, "invertida" if not fora else "ok")
bpy.ops.export_scene.gltf(filepath=SAIDA_GLB, export_format='GLB', export_apply=True, export_yup=True,
    export_normals=True, export_texcoords=True, export_tangents=True, export_materials='NONE', export_animations=False)
print("exportado")
