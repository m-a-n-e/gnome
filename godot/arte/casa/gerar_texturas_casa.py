# Texturas da casa do gnomo (repetem sem emenda; cor + mapa normal, JPG). Tons de madeira tirados das
# árvores do jogo: carvalho (casca sulcada) ~ (0.28, 0.23, 0.18) e faia/nogueira ~ (0.46, 0.41, 0.37).
# Uso: python3 gerar_texturas_casa.py <pasta de saída>
import sys, numpy as np, cv2
N = 1024
Y, X = np.mgrid[0:N, 0:N].astype(np.float32)
pasta = sys.argv[1]

def ruido(freq, semente, oitavas=5, aniso=(1, 1), Xg=None, Yg=None, n=N):
    Xg = X if Xg is None else Xg; Yg = Y if Yg is None else Yg
    r = np.random.default_rng(semente); out = np.zeros(Xg.shape, np.float32); amp = 1.0; tot = 0
    for o in range(oitavas):
        f = freq * 2 ** o
        for _ in range(7):
            kx = int(r.integers(-f, f + 1) * aniso[0]); ky = int(r.integers(-f, f + 1) * aniso[1])
            if kx == 0 and ky == 0: continue
            out += amp * np.sin(2 * np.pi * (kx * Xg / n + ky * Yg / n) + r.uniform(0, 6.3))
        tot += amp * 2.6; amp *= 0.55
    return out / tot

def borrar(a, s):
    m = int(s * 3) + 2
    b = cv2.copyMakeBorder(a.astype(np.float32), m, m, m, m, cv2.BORDER_WRAP)
    return cv2.GaussianBlur(b, (0, 0), s)[m:-m, m:-m]

def normal(h, forca):
    hb = cv2.copyMakeBorder(h.astype(np.float32), 2, 2, 2, 2, cv2.BORDER_WRAP)
    gx = cv2.Sobel(hb, cv2.CV_32F, 1, 0, ksize=3)[2:-2, 2:-2]; gy = cv2.Sobel(hb, cv2.CV_32F, 0, 1, ksize=3)[2:-2, 2:-2]
    n = np.dstack([-gx * forca, gy * forca, np.ones_like(gx)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    return np.clip((n * 0.5 + 0.5) * 255, 0, 255).astype(np.uint8)[:, :, ::-1]

def salvar(nome, cor, h, forca):
    cv2.imwrite(f"{pasta}/{nome}_cor.jpg", np.clip(cor[:, :, ::-1] * 255, 0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 93])
    cv2.imwrite(f"{pasta}/{nome}_normal.jpg", normal(h, forca), [cv2.IMWRITE_JPEG_QUALITY, 94])
    print(nome, "média", cor.reshape(-1, 3).mean(0).round(3))

def mistura(a, b, t): return a * (1 - t[..., None]) + b * t[..., None]
C = lambda *v: np.array(v, np.float32)[None, None, :]

def veio(semente, freq_v=40, ond=30.0, Xg=None, Yg=None):
    # veios de madeira correndo ao longo de x (u): listras em y entortadas por ruído
    Xg = X if Xg is None else Xg; Yg = Y if Yg is None else Yg
    w = Yg + ruido(2, semente, 3, (1, 0.5), Xg, Yg) * ond + ruido(6, semente + 1, 3, (1, 0.3), Xg, Yg) * ond * 0.25
    anel = np.sin(2 * np.pi * w * freq_v / N + ruido(3, semente + 2, 2, (1, 1), Xg, Yg) * 3)
    fino = ruido(90, semente + 3, 2, (0.15, 1.0), Xg, Yg)
    return anel, fino

def nos(semente, n, Xg=None, Yg=None):
    # nós da madeira: manchas ovais escuras com anéis em volta
    Xg = X if Xg is None else Xg; Yg = Y if Yg is None else Yg
    r = np.random.default_rng(semente); out = np.zeros(Xg.shape, np.float32)
    for _ in range(n):
        cx, cy = r.uniform(0, N, 2); rx, ry = r.uniform(10, 26), r.uniform(5, 11)
        dx = (Xg - cx + N / 2) % N - N / 2; dy = (Yg - cy + N / 2) % N - N / 2
        d = np.sqrt((dx / rx) ** 2 + (dy / ry) ** 2)
        out = np.maximum(out, np.clip(1.4 - d, 0, 1) * (0.6 + 0.4 * np.cos(d * 9)))
    return out

# ---------------- viga: madeira lavrada, veio ao longo de u (1 ladrilho = 2 m) ----------------
# a mesma receita faz a variação "madeira2" (outra cor), usada em metade das árvores e na lenha
def madeira_lavrada(nome, semente, escuro, claro, nos_cor, cinza, forca_cinza):
    anel, fino = veio(semente, 26, 18)
    no = nos(semente + 1, 9)
    racha = np.clip(1 - np.abs(ruido(3, semente + 2, 3, (0.12, 1))) * 45, 0, 1) * (ruido(2, semente + 3, 2, (0.3, 1)) > 0.15)   # rachaduras ao longo do veio
    h = 0.25 * anel + 0.15 * fino - 0.9 * racha - 0.3 * no + 0.35 * ruido(4, semente + 4, 4, (0.4, 1))
    base = mistura(C(*escuro), C(*claro), 0.5 + 0.5 * ruido(2, semente + 5, 3, (0.3, 1)))
    cor = base * (1 + 0.12 * anel + 0.08 * fino)[..., None]
    cor = mistura(cor, C(*nos_cor), np.clip(0.75 * no + 0.85 * racha, 0, 1))
    cor = mistura(cor, C(*cinza), np.clip(ruido(3, semente + 6, 3) * 1.6 - 0.2, 0, 1) * forca_cinza)   # partes acinzentadas pelo tempo
    salvar(nome, cor, borrar(h, 0.8), 5.0)
madeira_lavrada("viga", 1, (0.36, 0.26, 0.17), (0.47, 0.36, 0.25), (0.17, 0.11, 0.07), (0.50, 0.47, 0.42), 0.35)
madeira_lavrada("madeira2", 51, (0.26, 0.14, 0.09), (0.40, 0.23, 0.15), (0.12, 0.06, 0.04), (0.43, 0.36, 0.33), 0.25)

# ---------------- tábuas: nogueira/faia acinzentada, tábuas ao longo de u, juntas em v ----------------
nt = 11
tab = (Y / N * nt).astype(int)
fy = (Y / N * nt) % 1
junta = np.clip(1 - np.minimum(fy, 1 - fy) * nt * 9, 0, 1)
rng = np.random.default_rng(8)
tom_t = rng.uniform(-1, 1, nt)[tab % nt]
desloc = rng.uniform(0, N, nt)[tab % nt]
cort = ((X + desloc) % (N * 0.73)) < 3                  # emendas de topo
anel, fino = veio(9, 30, 22, (X + desloc) % N, Y)
no = nos(10, 10)
h = 0.2 * anel + 0.12 * fino - 1.2 * junta - 0.8 * cort - 0.25 * no + 0.15 * tom_t
base = mistura(C(0.40, 0.34, 0.27), C(0.52, 0.45, 0.37), 0.5 + 0.5 * tom_t)
cor = base * (1 + 0.10 * anel + 0.08 * fino)[..., None]
cor = mistura(cor, C(0.13, 0.10, 0.08), np.clip(junta * 0.9 + cort * 0.8 + no * 0.6, 0, 1))
salvar("tabua", cor, borrar(h, 0.7), 5.0)

# ---------------- telha de madeira: 1 fileira (v 0 em cima -> 1 na ponta), 2 m de largura ----------------
H2 = 512
Yt, Xt = np.mgrid[0:H2, 0:N].astype(np.float32)
cor = np.zeros((H2, N, 3), np.float32); h = np.zeros((H2, N), np.float32)
rng = np.random.default_rng(12)
x = 0.0
while x < N:
    w = rng.uniform(70, 150); x0, x1 = x, min(x + w, N)
    m = (Xt >= x0) & (Xt < x1)
    fx = (Xt - x0) / (x1 - x0)
    comp = rng.uniform(0.88, 1.0) * H2                    # algumas telhas mais curtas
    ponta = comp - 18 * (np.abs(fx - 0.5) * 2) ** 3 - rng.uniform(0, 10) * np.sin(fx * 7 + rng.uniform(0, 6))   # canto gasto
    dentro = m & (Yt < ponta)
    tom = rng.uniform(-1, 1)
    base = mistura(C(0.30, 0.22, 0.15), C(0.44, 0.35, 0.26), np.full((H2, N), 0.5 + 0.5 * tom, np.float32))
    a_v, f_v = veio(int(13 + x), 26, 14, Yt * 2, Xt * 2)   # veio descendo a telha
    c = base * (1 + 0.12 * a_v[..., ] + 0.08 * f_v)[..., None]
    c = c * (0.88 + 0.16 * (Yt / H2))[..., None]          # a parte de cima fica na sombra da fileira de cima
    borda = np.clip(1 - np.minimum(fx, 1 - fx) * (x1 - x0) / 5, 0, 1)
    c = mistura(c, C(0.14, 0.10, 0.07), borda * 0.7)
    gasto = np.clip((Yt - (ponta - 40)) / 40, 0, 1)         # a ponta é mais clara/acinzentada (sol e chuva)
    c = mistura(c, C(0.52, 0.48, 0.42), gasto * 0.4)
    cor = np.where(dentro[..., None], c, cor)
    h = np.where(dentro, 0.3 + 0.15 * a_v + 0.1 * f_v + 0.4 * (Yt / H2) - 0.8 * borda, h)
    x = x1 + rng.uniform(2, 5)
cor = np.where((h == 0)[..., None], C(0.16, 0.11, 0.08), cor)   # vão entre telhas: escuro
h = np.where(h == 0, -0.6, h)
cv2.imwrite(f"{pasta}/telha_cor.jpg", np.clip(cor[:, :, ::-1] * 255, 0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 93])
hb = cv2.GaussianBlur(h, (0, 0), 0.8)
gx = cv2.Sobel(hb, cv2.CV_32F, 1, 0, ksize=3); gy = cv2.Sobel(hb, cv2.CV_32F, 0, 1, ksize=3)
nn = np.dstack([-gx * 4, gy * 4, np.ones_like(gx)]); nn /= np.linalg.norm(nn, axis=2, keepdims=True)
cv2.imwrite(f"{pasta}/telha_normal.jpg", np.clip((nn * 0.5 + 0.5) * 255, 0, 255).astype(np.uint8)[:, :, ::-1], [cv2.IMWRITE_JPEG_QUALITY, 94])
print("telha")

# ---------------- reboco creme (1 ladrilho = 2 m) ----------------
desp = ruido(3, 20, 4)
mancha = ruido(2, 21, 3)
from scipy.spatial import cKDTree
r = np.random.default_rng(22); pts = r.uniform(0, N, (60, 2))
pp = np.concatenate([pts + [dx * N, dy * N] for dx in (-1, 0, 1) for dy in (-1, 0, 1)])
d, _ = cKDTree(pp).query(np.stack([(X + ruido(4, 23, 3) * 40).ravel(), (Y + ruido(4, 24, 3) * 40).ravel()], 1), k=2, workers=-1)
trinca = (1 - np.clip((d[:, 1] - d[:, 0]).reshape(N, N) / 1.5, 0, 1)) * np.clip(ruido(3, 25, 3) * 3 - 0.6, 0, 1)
h = 0.35 * ruido(10, 26, 5) + 0.25 * desp - 0.9 * trinca
cor = mistura(C(0.80, 0.74, 0.62), C(0.90, 0.85, 0.74), 0.5 + 0.5 * mancha)
cor = cor * (1 + 0.06 * ruido(30, 27, 3))[..., None]
cor = mistura(cor, C(0.55, 0.48, 0.38), np.clip(trinca * 0.8, 0, 1))
cor = mistura(cor, C(0.70, 0.64, 0.52), np.clip(desp * 2 - 0.4, 0, 1) * 0.35)
salvar("reboco", cor, borrar(h, 1.0), 3.0)

# ---------------- porta: tábuas verticais pintadas de azul-esverdeado, tinta gasta ----------------
nt = 8
tab = (X / N * nt).astype(int); fx = (X / N * nt) % 1
junta = np.clip(1 - np.minimum(fx, 1 - fx) * nt * 7, 0, 1)
anel, fino = veio(30, 26, 16, Y, X)
madeira = mistura(C(0.36, 0.27, 0.19), C(0.46, 0.36, 0.26), 0.5 + 0.5 * anel)
desgaste = np.clip(ruido(6, 31, 4) * 1.8 + junta * 0.9 - 0.55 + 0.25 * fino, 0, 1)
tinta = mistura(C(0.20, 0.42, 0.46), C(0.28, 0.52, 0.55), 0.5 + 0.5 * ruido(3, 32, 3))
tinta = tinta * (1 + 0.06 * fino + 0.05 * anel)[..., None]
cor = mistura(tinta, madeira, sstep := np.clip((desgaste - 0.45) * 4, 0, 1))
cor = mistura(cor, C(0.08, 0.10, 0.10), junta * 0.85)
h = 0.15 * anel + 0.1 * fino - 1.2 * junta - 0.2 * sstep
salvar("porta", cor, borrar(h, 0.7), 5.0)

# ---------------- anéis de tronco (topo das rodelas e da lenha), 1 rodela por ladrilho ----------------
cx = cy = N / 2
dx = X - cx; dy = Y - cy
rr = np.sqrt(dx ** 2 + dy ** 2) / (N / 2)
ang = np.arctan2(dy, dx)
rr2 = rr * (1 + 0.04 * np.sin(ang * 3 + 1) + 0.02 * np.sin(ang * 7))
aneis = np.sin(rr2 * 2 * np.pi * 18 + ruido(3, 40, 2) * 2)
raios = np.clip(1 - np.abs(np.sin(ang * 5 + ruido(2, 41, 2) * 2)) * 60, 0, 1) * (rr > 0.25) * (rr < 0.85)
cerne = np.clip(1 - rr2 / 0.6, 0, 1)
cor = mistura(C(0.62, 0.48, 0.32), C(0.72, 0.58, 0.40), 0.5 + 0.5 * aneis)
cor = mistura(cor, C(0.50, 0.34, 0.20), cerne * 0.6)
cor = mistura(cor, C(0.22, 0.15, 0.10), np.clip(raios * 0.8, 0, 1))
casca = np.clip((rr2 - 0.88) / 0.05, 0, 1)
cor = mistura(cor, C(0.22, 0.17, 0.13), casca)
h = 0.15 * aneis - 0.8 * raios - 0.4 * casca
salvar("aneis", cor, borrar(h, 0.8), 4.0)

# ---------------- tapete trançado redondo (o disco inteiro numa textura: centro em 0.5, 0.5) ----------------
dx = (X - N / 2) / (N / 2); dy = (Y - N / 2) / (N / 2)
rr = np.sqrt(dx ** 2 + dy ** 2); ang = np.arctan2(dy, dx)
n_aneis = 15
pos = rr * n_aneis
anel_i = np.floor(pos).astype(int); fr = pos - anel_i
rng = np.random.default_rng(70)
paleta = np.array([[0.56, 0.18, 0.13], [0.72, 0.52, 0.26], [0.30, 0.38, 0.36], [0.84, 0.78, 0.64], [0.42, 0.27, 0.22], [0.64, 0.30, 0.18], [0.50, 0.44, 0.30]], np.float32)   # tons de lã tingida, sóbrios
seq = [0, 3, 1, 4, 0, 3, 6, 5, 3, 2, 4, 1, 3, 0, 5, 4]
cor_anel = paleta[np.array(seq)[np.clip(anel_i, 0, 15)]]
# trança: cada anel é uma corda de 3 fios cruzando (chevrons ao longo do ângulo)
nfi = (2 * np.pi * (anel_i + 0.5) / n_aneis * 40).astype(np.float32)   # quantos laços por volta, proporcional ao perímetro
fase = ang * nfi / (2 * np.pi) * 6
tranca = np.abs(((fase + (fr - 0.5) * 2.2) % 2) - 1)            # zig-zag
fio = np.clip(1 - np.abs(fr - 0.5) * 2, 0, 1) ** 0.5            # cada anel é abaulado
h = fio * (0.6 + 0.4 * tranca) + 0.08 * ruido(60, 71, 2)
cor = cor_anel * (0.6 + 0.4 * fio[..., None]) * (0.8 + 0.25 * tranca[..., None])
cor *= (1 + 0.08 * ruido(30, 72, 3))[..., None]
fora = rr > (n_aneis - 0.5) / n_aneis
cor[fora] = C(0.6, 0.5, 0.4)[0, 0]
salvar("tapete", cor, borrar(h, 0.8), 4.0)

# ---------------- colcha de retalhos (1 ladrilho = 1 m, 5 x 5 quadrados) ----------------
nq = 5; q = N // nq
qi = (X // q).astype(int); qj = (Y // q).astype(int)
fx = (X % q) / q; fy = (Y % q) / q
pal = np.array([[0.70, 0.20, 0.16], [0.86, 0.72, 0.42], [0.25, 0.45, 0.50], [0.90, 0.86, 0.76], [0.52, 0.30, 0.42], [0.36, 0.52, 0.30], [0.78, 0.45, 0.25]], np.float32)
rng = np.random.default_rng(80)
escolha = rng.integers(0, len(pal), (nq, nq)); padrao = rng.integers(0, 4, (nq, nq))
base = pal[escolha[qj % nq, qi % nq]]
pad = padrao[qj % nq, qi % nq]
# estampas simples: liso, xadrezinho, bolinhas, listras
xadrez = (((fx * 8).astype(int) + (fy * 8).astype(int)) % 2).astype(np.float32)
bol = (np.sqrt(((fx * 6) % 1 - 0.5) ** 2 + ((fy * 6) % 1 - 0.5) ** 2) < 0.22).astype(np.float32)
lis = (((fx + fy) * 10) % 1 < 0.35).astype(np.float32)
estampa = np.select([pad == 1, pad == 2, pad == 3], [xadrez * 0.25, bol * 0.35, lis * 0.22], 0)
cor = base * (1 - estampa[..., None]) + C(0.95, 0.92, 0.85) * estampa[..., None]
trama = 0.5 + 0.5 * np.sin(X * 2 * np.pi / 5) * np.sin(Y * 2 * np.pi / 5)
cor *= (0.9 + 0.12 * trama)[..., None]
borda = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy))
costura_d = np.clip(1 - borda * q / 3, 0, 1)                    # emenda funda entre os retalhos
pesponto = ((np.abs(borda * q - 9) < 1.2) & ((((X + Y) // 7) % 2) == 0)).astype(np.float32)   # pontinhos da costura
cor = cor * (1 - 0.45 * costura_d[..., None]) + C(0.95, 0.9, 0.78) * (pesponto * 0.8)[..., None]
estofo = np.sin(np.clip(np.minimum(fx, 1 - fx) * 2, 0, 1) * np.pi / 2) * np.sin(np.clip(np.minimum(fy, 1 - fy) * 2, 0, 1) * np.pi / 2)
h = 0.7 * estofo ** 0.5 - 0.8 * costura_d + 0.05 * trama + 0.06 * ruido(40, 81, 2)
salvar("colcha", cor, borrar(h, 1.0), 4.0)

# ---------------- linho cru (lençol, colchão, travesseiro, vela) ----------------
fios_x = np.sin(X * 2 * np.pi / 4.0 + ruido(20, 90, 2) * 2); fios_y = np.sin(Y * 2 * np.pi / 4.0 + ruido(20, 91, 2) * 2)
irreg = ruido(12, 92, 3, (1, 0.2)) * 0.5 + ruido(12, 93, 3, (0.2, 1)) * 0.5
h = 0.3 * fios_x * (fios_y > 0) + 0.3 * fios_y * (fios_x <= 0) + 0.25 * irreg
cor = mistura(C(0.84, 0.79, 0.68), C(0.92, 0.88, 0.79), 0.5 + 0.5 * ruido(3, 94, 3))
cor *= (0.92 + 0.08 * fios_x * fios_y + 0.06 * irreg)[..., None]
salvar("linho", cor, borrar(h, 0.6), 2.5)
