# Gera texturas de tecido que repetem sem emenda (cor em tons de cinza + mapa normal OpenGL/Godot).
# Uso: python3 gerar_tecidos.py <pasta de saída>
import sys, numpy as np, cv2
N = 512
rng = np.random.default_rng(7)
y, x = np.mgrid[0:N, 0:N].astype(np.float32)

def ruido(freq, semente, oitavas=4):
    # ruído suave que repete: soma de ondas com frequências inteiras
    r = np.random.default_rng(semente); out = np.zeros((N, N), np.float32); amp = 1.0
    for o in range(oitavas):
        f = freq * 2 ** o
        for _ in range(6):
            kx, ky = r.integers(-f, f + 1, 2)
            if kx == 0 and ky == 0: continue
            out += amp * np.sin(2 * np.pi * (kx * x + ky * y) / N + r.uniform(0, 6.3))
        amp *= 0.5
    return out / (np.abs(out).max() + 1e-6)

def fiapos(n, comp, semente, ang=None):
    # fibras finas soltas (desenhadas com antialias e repetidas nas bordas)
    r = np.random.default_rng(semente); im = np.zeros((N, N), np.float32)
    for _ in range(n):
        a = r.uniform(0, np.pi) if ang is None else ang + r.normal(0, 0.35)
        cx, cy = r.uniform(0, N, 2); L = r.uniform(0.4, 1.0) * comp
        # curva levemente
        pts = []
        for t in np.linspace(-0.5, 0.5, 6):
            b = a + 0.6 * t * r.normal()
            pts.append((cx + np.cos(b) * L * t, cy + np.sin(b) * L * t))
        v = r.uniform(0.4, 1.0)
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                p = np.array([(px + ox, py + oy) for px, py in pts]) * 16
                cv2.polylines(im, [p.astype(np.int32)], False, v, 1, cv2.LINE_AA, shift=4)
    return im

def trama(fios, padrao, espessura=0.86, ondula=0.35):
    # padrao(i, j) -> True se o fio vertical (urdidura) passa por cima na célula (i, j)
    c = N / fios
    gi = (x // c).astype(int) % fios; gj = (y // c).astype(int) % fios
    u = (x % c) / c * 2 - 1; v = (y % c) / c * 2 - 1      # -1..1 dentro da célula
    cima = np.vectorize(padrao)(gi, gj)
    perfil = lambda d: np.sqrt(np.clip(1 - (d / espessura) ** 2, 0, 1))
    # urdidura (vertical) e trama (horizontal), cada uma sobe e desce ao cruzar
    hv = perfil(u) * (1 + ondula * np.where(cima, np.cos(v * np.pi / 2), -np.cos(v * np.pi / 2)))
    hh = perfil(v) * (1 + ondula * np.where(cima, -np.cos(u * np.pi / 2), np.cos(u * np.pi / 2)))
    h = np.where(cima, np.maximum(hv, hh * 0.6), np.maximum(hh, hv * 0.6))
    vert = np.where(cima, hv >= hh * 0.6, hv > hh)          # qual fio aparece em cada pixel
    # cada fio tem um tom um pouco diferente e fibras torcidas ao longo dele
    tom_v = rng.uniform(-1, 1, fios)[gi]; tom_h = rng.uniform(-1, 1, fios)[gj]
    tom = np.where(vert, tom_v, tom_h)
    tor = np.where(vert, np.sin((y + u * c * 0.8) * 2 * np.pi / (c * 0.55)), np.sin((x + v * c * 0.8) * 2 * np.pi / (c * 0.55)))
    return h, tom, tor * perfil(np.where(vert, u, v))

def normal(h, forca):
    hb = cv2.copyMakeBorder(h, 2, 2, 2, 2, cv2.BORDER_WRAP)
    gx = cv2.Sobel(hb, cv2.CV_32F, 1, 0, ksize=3)[2:-2, 2:-2]; gy = cv2.Sobel(hb, cv2.CV_32F, 0, 1, ksize=3)[2:-2, 2:-2]
    n = np.dstack([-gx * forca, gy * forca, np.ones_like(h)])   # verde para cima (OpenGL, como o Godot)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return np.clip((n * 0.5 + 0.5) * 255, 0, 255).astype(np.uint8)[:, :, ::-1]   # BGR para o cv2

def salvar(nome, cor, h, forca, pasta):
    cor = np.clip(cor, 0, 1)
    cv2.imwrite(f"{pasta}/{nome}_cor.png", (cor * 255).astype(np.uint8))
    cv2.imwrite(f"{pasta}/{nome}_normal.png", normal(h, forca))
    print(nome, "cor média %.2f" % cor.mean())

pasta = sys.argv[1]
mancha = ruido(2, 11)                       # manchas largas, como tingimento irregular

# sarja de lã (casaco): diagonais 2/2 bem visíveis, fiapos por cima
h, tom, tor = trama(48, lambda i, j: (i + j) % 4 < 2, 0.9, 0.3)
fz = fiapos(2600, 22, 1)
hh = h + 0.12 * tor + 0.25 * fz
cor = 0.88 + 0.025 * tom * h + 0.05 * tor + 0.06 * mancha - 0.10 * (1 - h) + 0.08 * fz
salvar("sarja", cor, cv2.GaussianBlur(hh, (0, 0), 0.7), 2.2, pasta)

# lã batida (chapéu): trama simples miúda quase escondida por muita fibra, mais "flanela"
h, tom, tor = trama(64, lambda i, j: (i + j) % 2 == 0, 0.95, 0.25)
fz = fiapos(5200, 18, 2) + 0.6 * fiapos(1400, 40, 3)
hh = 0.55 * h + 0.08 * tor + 0.45 * fz + 0.25 * ruido(8, 4)
cor = 0.88 + 0.04 * tom * h + 0.06 * mancha - 0.07 * (1 - h) + 0.07 * fz + 0.03 * ruido(16, 5)
salvar("la_batida", cor, cv2.GaussianBlur(hh, (0, 0), 0.8), 1.8, pasta)

# malha canelada (punhos e barra): colunas de pontos em "V" ao longo de v
col, lin = 24, 40
cw, ch = N / col, N / lin
u = (x % cw) / cw * 2 - 1; v = (y % ch) / ch
lado = np.sign(u); w = np.abs(u)
centro = 0.5 * (1 - v) + 0.15                   # cada perna do V sobe para o meio
d = (w - centro) / 0.34
perna = np.sqrt(np.clip(1 - d ** 2, 0, 1))
canela = 0.75 + 0.25 * np.cos(((x // cw) % 2) * np.pi)          # colunas alternadas mais fundas (canelado)
h = perna * canela
tor = np.sin((v * 2 + lado * w) * np.pi * 3) * perna
fz = fiapos(1800, 16, 6)
cor = 0.92 + 0.05 * tor + 0.05 * mancha - 0.14 * (1 - h) + 0.07 * fz
salvar("malha", cor, cv2.GaussianBlur(h + 0.08 * tor + 0.2 * fz, (0, 0), 0.7), 2.4, pasta)

# lona (mochila): trama simples grossa e firme
h, tom, tor = trama(40, lambda i, j: (i + j) % 2 == 0, 0.92, 0.45)
fz = fiapos(700, 14, 8)
cor = 0.88 + 0.03 * tom * h + 0.04 * tor + 0.05 * mancha - 0.12 * (1 - h) + 0.06 * fz
salvar("lona", cor, cv2.GaussianBlur(h + 0.1 * tor + 0.1 * fz, (0, 0), 0.6), 2.6, pasta)
