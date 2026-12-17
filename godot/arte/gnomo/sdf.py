# Campos de distância (SDF) para as peças orgânicas do gnomo.
# Coordenadas do Blender: z para cima, a frente do gnomo é -y, a esquerda dele é +x.
import numpy as np
from skimage import measure


def caixa_red(p, c, h, r):
    q = np.abs(p - np.asarray(c)) - (np.asarray(h) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(np.max(q, axis=-1), 0) - r


def capsula(p, a, b, r):
    a = np.asarray(a, float); b = np.asarray(b, float)
    pa = p - a; ba = b - a
    h = np.clip((pa @ ba) / (ba @ ba), 0, 1)
    return np.linalg.norm(pa - h[..., None] * ba, axis=-1) - r


def capsula_cone(p, a, b, ra, rb):
    # cápsula com raio que muda de ra (em a) para rb (em b)
    a = np.asarray(a, float); b = np.asarray(b, float)
    pa = p - a; ba = b - a
    h = np.clip((pa @ ba) / (ba @ ba), 0, 1)
    return np.linalg.norm(pa - h[..., None] * ba, axis=-1) - (ra + (rb - ra) * h)


def elipsoide(p, c, r):
    q = (p - np.asarray(c)) / np.asarray(r)
    k0 = np.linalg.norm(q, axis=-1); k1 = np.linalg.norm(q / np.asarray(r), axis=-1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


def esfera(p, c, r):
    return np.linalg.norm(p - np.asarray(c), axis=-1) - r


def suave(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def suave_menos(a, b, k):
    # a menos b, com borda suave
    h = np.clip(0.5 - 0.5 * (a + b) / k, 0, 1)
    return a * (1 - h) + (-b) * h + k * h * (1 - h)


def ruido3(p, escala, semente=0):
    # ruído de valor 3D barato (interpolação suave numa grade com hash)
    q = p * escala + semente * 17.31
    i = np.floor(q).astype(np.int64); f = q - i
    u = f * f * (3 - 2 * f)
    def h(ix, iy, iz):
        n = (ix * 73856093) ^ (iy * 19349663) ^ (iz * 83492791) ^ (semente * 2654435761)
        n = (n ^ (n >> 13)) * 1274126177
        return ((n ^ (n >> 16)) & 0xffff) / 65535.0
    r = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (u[..., 0] if dx else 1 - u[..., 0]) * (u[..., 1] if dy else 1 - u[..., 1]) * (u[..., 2] if dz else 1 - u[..., 2])
                r = r + w * h(i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz)
    return r * 2 - 1


def malha(sdf, lo, hi, passo):
    xs = np.arange(lo[0], hi[0], passo); ys = np.arange(lo[1], hi[1], passo); zs = np.arange(lo[2], hi[2], passo)
    g = np.stack(np.meshgrid(xs, ys, zs, indexing='ij'), -1)
    v = sdf(g)
    # bordas da caixa sempre "fora": a superfície fecha mesmo se a peça encostar na caixa
    v[0] = v[-1] = v[:, 0] = v[:, -1] = v[:, :, 0] = v[:, :, -1] = passo
    n_corte = 0
    vs, fs, _, _ = measure.marching_cubes(v, 0.0, spacing=(passo, passo, passo))
    vs += np.asarray(lo)
    return vs, fs[:, ::-1]
