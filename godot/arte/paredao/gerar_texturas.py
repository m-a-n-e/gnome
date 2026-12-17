# Texturas que repetem sem emenda para o paredão: rocha em camadas e terra com pedras.
# Saída: <pasta>/rocha_cor.jpg, rocha_normal.jpg, terra_cor.jpg, terra_normal.jpg (normal OpenGL, como o Godot).
# Uso: python3 gerar_texturas.py <pasta>
import sys, numpy as np, cv2
from scipy.spatial import cKDTree
N = 1024
Y, X = np.mgrid[0:N, 0:N].astype(np.float32)

def ruido(freq, semente, oitavas=5, aniso=(1, 1)):
    # soma de ondas com frequências inteiras (repete sem emenda); aniso estica em x/y
    r = np.random.default_rng(semente); out = np.zeros((N, N), np.float32); amp = 1.0; tot = 0
    for o in range(oitavas):
        f = freq * 2 ** o
        for _ in range(7):
            kx = int(r.integers(-f, f + 1) * aniso[0]); ky = int(r.integers(-f, f + 1) * aniso[1])
            if kx == 0 and ky == 0: continue
            out += amp * np.sin(2 * np.pi * (kx * X + ky * Y) / N + r.uniform(0, 6.3))
        tot += amp * 2.6; amp *= 0.55
    return out / tot

def voronoi(n, semente, esc=(1.0, 1.0)):
    # F1, F2 e id da célula, com repetição nas bordas; esc estica as células (x mais largo que y, etc.)
    r = np.random.default_rng(semente)
    p = r.uniform(0, N, (n, 2))
    pts = np.concatenate([p + [dx * N, dy * N] for dx in (-1, 0, 1) for dy in (-1, 0, 1)])
    ids = np.tile(np.arange(n), 9)
    s = np.array(esc, np.float32)
    t = cKDTree(pts / s)
    q = np.stack([X.ravel(), Y.ravel()], 1) / s
    d, i = t.query(q, k=2, workers=-1)
    return d[:, 0].reshape(N, N), d[:, 1].reshape(N, N), ids[i[:, 0]].reshape(N, N), r

def normal(h, forca):
    hb = cv2.copyMakeBorder(h.astype(np.float32), 2, 2, 2, 2, cv2.BORDER_WRAP)
    gx = cv2.Sobel(hb, cv2.CV_32F, 1, 0, ksize=3)[2:-2, 2:-2]; gy = cv2.Sobel(hb, cv2.CV_32F, 0, 1, ksize=3)[2:-2, 2:-2]
    n = np.dstack([-gx * forca, gy * forca, np.ones_like(gx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return np.clip((n * 0.5 + 0.5) * 255, 0, 255).astype(np.uint8)[:, :, ::-1]

def borrar(a, s):
    m = int(s * 3) + 2
    b = cv2.copyMakeBorder(a.astype(np.float32), m, m, m, m, cv2.BORDER_WRAP)
    return cv2.GaussianBlur(b, (0, 0), s)[m:-m, m:-m]

def salvar(pasta, nome, cor, h, forca):
    # JPG de alta qualidade: 3-4x menor que PNG e a diferença não aparece nessas texturas
    cv2.imwrite(f"{pasta}/{nome}_cor.jpg", np.clip(cor[:, :, ::-1] * 255, 0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 94])
    cv2.imwrite(f"{pasta}/{nome}_normal.jpg", normal(h, forca), [cv2.IMWRITE_JPEG_QUALITY, 96])
    print(nome, "média", cor.reshape(-1, 3).mean(0).round(2))

pasta = sys.argv[1]

# ---------------- rocha em camadas (1 ladrilho = ~3 m no jogo) ----------------
def voronoi_em(px, py, n, semente, esc=(1.0, 1.0)):
    # Voronoi em coordenadas deformadas (px, py), repetindo nas bordas
    r = np.random.default_rng(semente)
    p = r.uniform(0, N, (n, 2))
    pts = np.concatenate([p + [dx * N, dy * N] for dx in (-1, 0, 1) for dy in (-1, 0, 1)])
    ids = np.tile(np.arange(n), 9); s = np.array(esc, np.float32)
    d, i = cKDTree(pts / s).query(np.stack([px.ravel(), py.ravel()], 1) / s, k=2, workers=-1)
    return d[:, 0].reshape(N, N), d[:, 1].reshape(N, N), ids[i[:, 0]].reshape(N, N), r

# deformação: as fraturas ficam tortas e irregulares, não um mosaico
wx = X + ruido(3, 40, 4) * 70; wy = Y + ruido(3, 41, 4) * 30
f1, f2, cid, r = voronoi_em(wx, wy, 70, 3, (1.0, 0.5))
nb = 70
aberta = r.uniform(0, 1, (nb,)).astype(np.float32)           # cada bloco decide o quanto a borda dele está aberta
alt_b = r.uniform(-1, 1, nb).astype(np.float32); tom_b = r.uniform(-1, 1, nb).astype(np.float32)
larg = 3.0 + 5.0 * (0.5 + 0.5 * ruido(5, 42, 3))              # fendas de largura variável
borda = f2 - f1
fenda = (1 - np.clip(borda / larg, 0, 1)) ** 1.5
fenda *= np.clip(aberta[cid] * 1.6 - 0.2, 0, 1) * np.clip(0.6 + ruido(6, 43, 3) * 1.5, 0, 1)
# trincas finas que só aparecem em alguns trechos
g1, g2, _, _ = voronoi_em(X + ruido(8, 44, 3) * 25, Y + ruido(8, 45, 3) * 25, 420, 4, (1.0, 0.7))
trinca = (1 - np.clip((g2 - g1) / 1.6, 0, 1)) * np.clip(ruido(4, 46, 3) * 2.5 - 0.2, 0, 1)
# laminação: listras horizontais finas onduladas
dobra = ruido(2, 5, 3) * 30 + ruido(6, 47, 3) * 6
lam = (np.sin(2 * np.pi * (Y + dobra) * 11 / N) * 0.5 + 0.35 * np.sin(2 * np.pi * (Y + dobra * 1.3) * 29 / N + 1.0)
       + 0.25 * np.sin(2 * np.pi * (Y + dobra) * 67 / N + 2.0))
degrau = np.floor((Y + dobra) * 11 / N * 2 + 0.3 * ruido(4, 48, 2)) / 2   # pequenos degraus entre camadas
# superfície áspera de rocha partida (ruído "de cristas")
aspero = 1 - np.abs(ruido(18, 49, 5)); aspero = aspero ** 2
graos = ruido(80, 6, 3)
h = (0.35 * alt_b[cid] - 1.3 * fenda - 0.35 * trinca + 0.16 * lam + 0.04 * degrau
     + 0.45 * ruido(5, 8, 5) + 0.28 * aspero + 0.05 * graos)
h = h - borrar(h, 60) * 0.4
curv = borrar(h, 1.5) - borrar(h, 8)
base = np.array([0.60, 0.55, 0.48], np.float32)
cor = base[None, None, :] * (1 + 0.07 * tom_b[cid])[..., None]
faixa = ruido(1, 50, 2) * 0.5 + np.sin(2 * np.pi * (Y + dobra) * 3 / N) * 0.5   # faixas de cor mais largas
cor = cor * (1 + 0.07 * lam + 0.08 * faixa)[..., None] * (1 + 0.10 * ruido(12, 9, 4))[..., None] * (1 + 0.05 * graos)[..., None]
quente = np.clip(ruido(3, 10, 3) * 1.8, -1, 1)
cor = cor * (1 + quente[..., None] * np.array([0.05, 0.0, -0.06])[None, None, :])
sujeira = np.clip(fenda * 1.3 + trinca * 0.7, 0, 1)
cor = cor * (1 - 0.6 * sujeira)[..., None] + np.array([0.17, 0.13, 0.10])[None, None, :] * (0.4 * sujeira)[..., None]
# escorrido escuro descendo das fendas (água)
escorre = borrar(sujeira, 1.0)
for k in range(1, 40): escorre = np.maximum(escorre, np.roll(sujeira, k * 3, axis=0) * (1 - k / 40) * 0.5)
escorre = borrar(escorre, 2.5) * np.clip(ruido(9, 51, 3) * 2 + 0.3, 0, 1)
cor = cor * (1 - 0.18 * escorre)[..., None]
cor = cor * (1 + 1.4 * np.clip(curv, -0.15, 0.2))[..., None]
liq = np.clip((ruido(14, 11, 3) - 0.45) * 6, 0, 1) * (1 - sujeira)
cor = cor * (1 - 0.3 * liq)[..., None] + np.array([0.55, 0.56, 0.42])[None, None, :] * (0.3 * liq)[..., None]
salvar(pasta, "rocha", np.clip(cor, 0, 1), borrar(h, 0.8), 8.0)

# ---------------- terra com pedras (1 ladrilho = ~2 m no jogo) ----------------
rr = np.random.default_rng(21)
torroes_f1, torroes_f2, tid, _ = voronoi(1600, 22)
solo_h = 0.25 * np.clip((torroes_f2 - torroes_f1) / 6, 0, 1) + 0.25 * ruido(20, 23, 4) + 0.08 * ruido(120, 24, 2)
solo_c = np.array([0.47, 0.38, 0.29], np.float32)[None, None, :] * (1 + 0.18 * ruido(8, 25, 4))[..., None]
solo_c = solo_c * (1 + 0.10 * rr.uniform(-1, 1, 1600)[tid])[..., None]
solo_c *= (0.8 + 0.45 * solo_h)[..., None]
# raizinhas escuras e palha clara
fib = np.zeros((N, N), np.float32); palha = np.zeros((N, N), np.float32)
for alvo, n, cmp in ((fib, 500, 60), (palha, 260, 30)):
    for _ in range(n):
        cx, cy = rr.uniform(0, N, 2); a = rr.uniform(0, np.pi); L = rr.uniform(0.3, 1) * cmp
        pts = []
        for t in np.linspace(-0.5, 0.5, 8):
            b = a + rr.normal() * 0.5 * t
            pts.append((cx + np.cos(b) * L * t, cy + np.sin(b) * L * t))
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                p = (np.array(pts) + [ox, oy]) * 16
                cv2.polylines(alvo, [p.astype(np.int32)], False, float(rr.uniform(0.5, 1)), 1, cv2.LINE_AA, shift=4)
solo_c = solo_c * (1 - 0.4 * fib)[..., None] + np.array([0.62, 0.52, 0.34])[None, None, :] * (0.5 * palha)[..., None]
h = solo_h.copy(); cor = solo_c.copy()
paleta = np.array([[0.56, 0.54, 0.50], [0.66, 0.60, 0.52], [0.45, 0.42, 0.40], [0.60, 0.48, 0.38],
                   [0.35, 0.33, 0.32], [0.72, 0.68, 0.60], [0.52, 0.40, 0.33]], np.float32)
pedras = []
for k in range(260):
    rad = float(np.clip(rr.pareto(1.6) * 14 + 9, 9, 110))
    pedras.append((rr.uniform(0, N), rr.uniform(0, N), rad))
pedras.sort(key=lambda p: -p[2])
ocupado = np.zeros((N, N), bool)
grao_pedra = ruido(70, 31, 3)
for (cx, cy, rad) in pedras:
    R = int(rad * 1.5) + 3
    ys, xs = np.mgrid[-R:R + 1, -R:R + 1].astype(np.float32)
    ang = rr.uniform(0, np.pi); ex = rr.uniform(0.6, 1.0)
    ca, sa = np.cos(ang), np.sin(ang)
    u = (xs * ca + ys * sa); v = (-xs * sa + ys * ca) / ex
    th = np.arctan2(v, u)
    forma = 1 + 0.10 * np.sin(2 * th + rr.uniform(0, 6)) + 0.06 * np.sin(3 * th + rr.uniform(0, 6)) + 0.025 * np.sin(5 * th + rr.uniform(0, 6))
    d = np.sqrt(u * u + v * v) / (rad * forma)
    dentro = d < 1
    iy0 = (ys.astype(int) + int(cy)) % N; ix0 = (xs.astype(int) + int(cx)) % N
    if (ocupado[iy0, ix0] & (d < 1.15)).any(): continue
    ocupado[iy0, ix0] |= d < 1.05
    cupula = np.sqrt(np.clip(1 - d * d, 0, 1)) * (0.35 + rad / 95 * 0.9)
    facetas = 0.15 * np.sin(u / rad * rr.uniform(2, 4) + rr.uniform(0, 6)) * np.cos(v / rad * rr.uniform(2, 4))
    hp = cupula + facetas * cupula
    ruido_local = grao_pedra[(ys.astype(int) + int(cy)) % N, (xs.astype(int) + int(cx)) % N]
    c0 = paleta[rr.integers(len(paleta))] * rr.uniform(0.62, 0.86)
    iy = (ys.astype(int) + int(cy)) % N; ix = (xs.astype(int) + int(cx)) % N
    enterrada = rr.uniform(0.0, 0.25)
    topo = hp - enterrada
    acima = dentro & (topo + 0.05 > h[iy, ix] - 0.0)
    # sombra de contato no solo em volta
    halo = np.clip(1.25 - d, 0, 0.25) * 4 * (~dentro)
    cor[iy, ix] *= (1 - 0.35 * halo)[..., None]
    hh = np.where(acima, np.maximum(h[iy, ix], topo + 0.05), h[iy, ix])
    h[iy, ix] = hh
    lumi = 0.85 + 0.3 * np.clip(cupula / (0.35 + rad / 95 * 0.9), 0, 1)
    cp = c0[None, None, :] * lumi[..., None] * (1 + 0.10 * ruido_local)[..., None]
    bordinha = np.clip((d - 0.82) / 0.18, 0, 1)                  # terra grudada na borda
    cp = cp * (1 - 0.6 * bordinha)[..., None] + solo_c[iy, ix] * (0.6 * bordinha)[..., None]
    cor[iy, ix] = np.where(acima[..., None], cp, cor[iy, ix])
cor *= (1 + 0.08 * ruido(30, 30, 3))[..., None]
salvar(pasta, "terra", np.clip(cor, 0, 1), borrar(h, 0.7), 11.0)
