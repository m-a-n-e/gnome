# Modela o gnomo do zero, peça por peça, cada uma um objeto separado (roupas trocáveis), com malha
# em quads (Quadriflow) e materiais de materiais.py. Usa o esqueleto e as animações do gnomo antigo
# (00_import.blend) para manter as proporções dos ossos. Saída: 01_modelo.blend
# Blender: z para cima, frente do gnomo = -y, esquerda dele = +x.
import sys, math
sys.path.insert(0, "/home/claude/gnomo_blender")
import numpy as np
import bpy, bmesh
from mathutils import Vector
import sdf as S
import materiais

bpy.ops.wm.open_mainfile(filepath="/home/claude/gnomo_blender/00_import.blend")
for o in list(bpy.data.objects):
    if o.type == 'MESH': bpy.data.objects.remove(o, do_unlink=True)
for m in list(bpy.data.meshes): bpy.data.meshes.remove(m)
for m in list(bpy.data.materials): bpy.data.materials.remove(m)
MAT = materiais.criar()
col = bpy.data.collections.new("Gnomo"); bpy.context.scene.collection.children.link(col)
ARM = bpy.data.objects["GnomeRig"]
PECAS = {}


def objeto(nome, vs, fs, mat):
    me = bpy.data.meshes.new(nome)
    me.from_pydata([tuple(v) for v in vs], [], [tuple(f) for f in fs])
    me.update()
    ob = bpy.data.objects.new(nome, me); col.objects.link(ob)
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    me.materials.append(MAT[mat])
    PECAS[nome] = ob
    return ob


def _so_maior_ilha(me):
    bm = bmesh.new(); bm.from_mesh(me)
    ilhas = []; vist = set()
    for f in bm.faces:
        if f.index in vist: continue
        pilha = [f]; ilha = []
        while pilha:
            g = pilha.pop()
            if g.index in vist: continue
            vist.add(g.index); ilha.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in vist: pilha.append(h)
        ilhas.append(ilha)
    ilhas.sort(key=len)
    for il in ilhas[:-1]:
        if len(il) < 40: bmesh.ops.delete(bm, geom=il, context='FACES')
    bm.to_mesh(me); bm.free()


def remesh_quads(ob, faces, voxel, suaviza=True):
    # marching cubes -> remesh em voxel (fecha tudo, manifold) -> Quadriflow (quads limpos seguindo a forma).
    # Se o Quadriflow recusar, tenta outras sementes/voxels; no fim, fica a malha do voxel (também só quads).
    base = ob.data.copy(); vox_bom = None
    for tent, (vx, sem) in enumerate([(voxel, 1), (voxel * 1.4, 7), (voxel * 2.0, 3)]):
        velho = ob.data; ob.data = base.copy()
        if velho is not base: bpy.data.meshes.remove(velho)
        ob.data.remesh_voxel_size = vx; ob.data.use_remesh_fix_poles = True
        with bpy.context.temp_override(active_object=ob, object=ob, selected_objects=[ob], selected_editable_objects=[ob]):
            bpy.ops.object.voxel_remesh()
            _so_maior_ilha(ob.data)
            if vox_bom is None: vox_bom = ob.data.copy()
            r = bpy.ops.object.quadriflow_remesh(target_faces=faces, use_mesh_symmetry=False, use_preserve_sharp=False,
                                                 use_preserve_boundary=False, smooth_normals=False, seed=sem)
        if r == {'FINISHED'}: break
        print("quadriflow recusou", ob.name, "tentativa", tent)
    else:
        print("quadriflow falhou em", ob.name, "- fica a malha do voxel")
        velho = ob.data; ob.data = vox_bom.copy(); bpy.data.meshes.remove(velho)
        # o voxel fino tem quads demais: dissolve anéis alternados (continua só quads)
        dc = ob.modifiers.new("Menos", 'DECIMATE'); dc.decimate_type = 'UNSUBDIV'; dc.iterations = 1
        with bpy.context.temp_override(active_object=ob, object=ob):
            bpy.ops.object.modifier_apply(modifier=dc.name)
    bpy.data.meshes.remove(base)
    if vox_bom is not None: bpy.data.meshes.remove(vox_bom)
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(ob.data); bm.free()
    if suaviza:
        for p in ob.data.polygons: p.use_smooth = True


def peca_sdf(nome, f, lo, hi, passo, faces, mat, sub=1):
    vs, fs = S.malha(f, lo, hi, passo)
    ob = objeto(nome, vs, fs, mat)
    remesh_quads(ob, faces, passo * 0.9)
    if sub:
        md = ob.modifiers.new("Suave", 'SUBSURF'); md.levels = sub; md.render_levels = 2
    print("peça", nome, len(ob.data.polygons), "faces")
    return ob


def espelha(ob, nome):
    me = ob.data.copy(); me.name = nome
    for v in me.vertices: v.co.x = -v.co.x
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.reverse_faces(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    o2 = bpy.data.objects.new(nome, me); col.objects.link(o2)
    for md in ob.modifiers:
        m2 = o2.modifiers.new(md.name, md.type)
        if md.type == 'SUBSURF': m2.levels = md.levels; m2.render_levels = md.render_levels
    PECAS[nome] = o2
    return o2

# ---------------- medidas (em metros) ----------------
Z_TOPO = 1.90
NARIZ_C = np.array([0.0, -0.44, 0.80]); NARIZ_R = 0.152
OLHO_C = np.array([0.215, -0.372, 0.828]); OLHO_R = 0.064
OMBRO = np.array([0.30, 0.01, 0.63]); PULSO = np.array([0.47, -0.035, 0.40])


def raio_casaco(z):
    # perfil do casaco (raio em x) de cima para baixo
    zs = [0.17, 0.22, 0.33, 0.50, 0.62, 0.70, 0.80]
    rs = [0.430, 0.425, 0.410, 0.395, 0.360, 0.300, 0.240]
    return np.interp(z, zs, rs)

# ---------------- chapéu (malha de revolução, quads) ----------------
def chapeu():
    nseg, nan = 56, 36
    T0 = 0.86          # daqui para cima a ponta fecha numa calota arredondada
    vs = []; fs = []
    for i in range(nan):
        t = i / (nan - 1)
        for j in range(nseg):
            a = 2 * math.pi * j / nseg
            c = math.cos(a)           # 1 na frente, -1 atrás
            z0 = 0.73 + 0.21 * max(c, 0) ** 1.8 - 0.04 * max(-c, 0)   # na frente a aba passa logo acima dos olhos
            zt = Z_TOPO - 0.06
            def raio(tt): return 0.45 * (1 - tt) ** 0.80 * (1 + 0.10 * math.sin(math.pi * tt ** 0.75))
            if t <= T0:
                z = z0 + (zt - z0) * (t / T0) ** 0.95 * T0 / T0 * (1.0)
                z = z0 + (zt - z0) * (t / T0) ** 0.95
                r = raio(t)
            else:
                q = (t - T0) / (1 - T0) * math.pi / 2
                r0 = raio(T0)
                r = r0 * math.cos(q)
                z = zt + r0 * 0.85 * math.sin(q)
            k = min(t / T0, 1.0)
            # deformações leves de feltro de verdade (nada de cone perfeito de E.V.A.):
            # calombos largos e suaves, um amassado de lado, aba levemente ondulada e enrolada
            # para fora, e a ponta que pende um pouco para o lado e para trás.
            # Na parte da cabeça (até z ~1.12) só empurra para fora, para a cabeça não atravessar.
            f = (0.55 * math.sin(2 * a + 0.9 + 2.1 * t) + 0.35 * math.sin(3 * a - 1.3 + 3.4 * t)
                 + 0.25 * math.sin(5 * a + 2.0 - 1.7 * t))
            amassado = math.exp(-((t - 0.62) / 0.13) ** 2) * math.exp(-(1 - math.cos(a - 2.2)) / 0.35)
            if z < 1.12:
                dr = 0.008 * (f * 0.5 + 0.55)
            else:
                dr = 0.016 * f * min(1.0, (z - 1.12) / 0.15) - 0.035 * amassado
            aba = max(0.0, 1 - t / 0.07)
            dr += 0.012 * aba ** 2                      # a aba enrola um tiquinho para fora
            z += (0.010 * math.sin(3 * a + 0.4) + 0.006 * math.sin(7 * a - 1.0)) * aba   # borda ondulada
            r = max(r + dr * (r / 0.45) ** 0.35, 0.0) if t <= T0 else r + dr * math.cos(q)
            kk = max(0.0, (k - 0.35) / 0.65)
            lado = 0.05 * kk ** 2     # pende um pouco para a esquerda (só acima da cabeça)
            vs.append((r * math.sin(a) + lado, -r * math.cos(a) * 0.96 + 0.06 * k ** 2 + 0.02 * k ** 3, z))
    for i in range(nan - 1):
        for j in range(nseg):
            a = i * nseg + j; b = i * nseg + (j + 1) % nseg
            fs.append((a, b, b + nseg, a + nseg))
    ob = objeto("Chapeu", vs, fs, "Feltro_Vermelho")
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bm.to_mesh(ob.data); bm.free()
    for p in ob.data.polygons: p.use_smooth = True
    so = ob.modifiers.new("Espessura", 'SOLIDIFY'); so.thickness = 0.03; so.offset = -1; so.use_rim = True; so.use_even_offset = True
    tx = bpy.data.textures.new("FeltroOndas", 'CLOUDS'); tx.noise_scale = 0.18
    dp = ob.modifiers.new("Ondulado", 'DISPLACE'); dp.texture = tx; dp.strength = 0.016; dp.mid_level = 0.5
    dp.texture_coords = 'OBJECT'
    md = ob.modifiers.new("Suave", 'SUBSURF'); md.levels = 1; md.render_levels = 2
    return ob

# ---------------- cabeça, nariz, olhos ----------------
def raio_touca(z):
    # raio de dentro do chapéu em cada altura (mesma conta do chapéu, menos a espessura do feltro)
    t = np.clip((z - 0.73) / (Z_TOPO - 0.06 - 0.73), 0, 1) ** (1 / 0.95) * 0.86
    return 0.45 * (1 - t) ** 0.80 * (1 + 0.10 * np.sin(np.pi * t ** 0.75)) - 0.045


def cabeca(p):
    # cabeça que enche a touca: acompanha o lado de dentro do chapéu (não fica vão nem fura o feltro)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    rr = np.sqrt(x ** 2 + (y / 0.96) ** 2)
    d = np.maximum(rr - raio_touca(z), np.maximum(0.70 - z, z - 1.08))   # só até onde o chapéu ainda é rígido
    d = S.suave(d, S.elipsoide(p, (0.0, -0.04, 0.80), (0.36, 0.36, 0.17)), 0.06)   # bochechas e queixo
    return d * 0.95


def nariz(p):
    d = S.elipsoide(p, NARIZ_C, (NARIZ_R, NARIZ_R * 0.92, NARIZ_R * 1.02))
    d = S.suave(d, S.esfera(p, NARIZ_C + np.array([0, 0.05, 0.07]), 0.085), 0.05)
    return d


def brilho(p, lado=1.0):
    # brilhos estilizados do olho: um grande em cima (luz vindo do alto, à esquerda de quem olha) e um pequeno embaixo
    c = OLHO_C * np.array([lado, 1, 1]); R = OLHO_R   # mesma direção de luz nos dois olhos
    d1 = np.array([-0.42, -0.62, 0.66]); d1 /= np.linalg.norm(d1)
    d2 = np.array([0.30, -0.80, -0.50]); d2 /= np.linalg.norm(d2)
    a = S.elipsoide(p, c + d1 * R * 0.93, (0.019, 0.010, 0.016))
    b = S.elipsoide(p, c + d2 * R * 0.95, (0.009, 0.006, 0.008))
    return np.minimum(a, b)


def olho(p):
    return S.elipsoide(p, OLHO_C, (OLHO_R, OLHO_R * 0.8, OLHO_R * 1.08))

# ---------------- barba e bigode ----------------
def barba(p):
    d = 1.0
    # mechas: cápsulas que afinam, saindo do rosto e descendo para a ponta, com barriga para a frente e
    # um leve ondulado; cada mecha tem os próprios fios (sulcos) e entre elas fica um vinco
    rng = np.random.default_rng(7)
    for k in range(13):
        u = -1 + 2 * k / 12
        # raiz de cada mecha encostada (e um pouco enterrada) na bochecha: segue a curva do rosto
        xa = u * 0.31
        za = 0.70 - 0.05 * abs(u) ** 1.5
        ya = -0.04 - 0.36 * math.sqrt(max(0.0, 1 - (xa / 0.37) ** 2)) + 0.035
        zb = 0.06 + 0.30 * abs(u) ** 1.7 + rng.uniform(-0.02, 0.02)
        xb = u * 0.15 + rng.uniform(-0.015, 0.015)
        yb = -0.50 + 0.10 * abs(u) ** 1.5
        xm = u * 0.33 + rng.uniform(-0.02, 0.02); ym = -0.58 + 0.13 * abs(u) ** 1.8; zm = (za + zb) * 0.5 + 0.07
        x2 = (xm + xb) / 2 + 0.03 * math.sin(k * 2.1); y2 = (ym + yb) / 2 - 0.01; z2 = (zm + zb) / 2
        ra = 0.072 + 0.01 * (1 - abs(u)); rm = 0.08; r2 = 0.055; rb = 0.014
        e = S.suave(S.capsula_cone(p, (xa, ya, za), (xm, ym, zm), ra, rm), S.capsula_cone(p, (xm, ym, zm), (x2, y2, z2), rm, r2), 0.03)
        e = S.suave(e, S.capsula_cone(p, (x2, y2, z2), (xb, yb, zb), r2, rb), 0.02)
        d = e if isinstance(d, float) else S.suave(d, e, 0.012)
    d = S.suave(d, S.elipsoide(p, (0, -0.42, 0.45), (0.30, 0.10, 0.30)), 0.06)
    fio = S.ruido3(p * np.array([1, 1, 0.10]), 85.0, 3)
    return d + 0.0045 * fio


def bigode(p):
    # bigode fofo logo abaixo do nariz, caindo para os lados e se misturando com a barba
    d = 1.0
    for s in (1, -1):
        e = S.elipsoide(p, (0.09 * s, -0.53, 0.675), (0.11, 0.07, 0.065))
        e = S.suave(e, S.capsula_cone(p, (0.15 * s, -0.52, 0.65), (0.22 * s, -0.47, 0.57), 0.05, 0.02), 0.03)
        d = e if isinstance(d, float) else S.suave(d, e, 0.03)
    fio = S.ruido3(p * np.array([1, 1, 0.3]), 90.0, 5)
    return d + 0.004 * fio


# ---------------- casaco, punhos, barra, cinto ----------------
def casaco(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    R = raio_casaco(z)
    rr = np.sqrt(x ** 2 + (y / 0.97) ** 2)
    d = np.maximum(rr - R, np.maximum(0.175 - z, z - 0.80))
    d = d * 0.92
    # (as mangas são peças separadas: Manga.L/R; assim o braço gira sem esticar o casaco)
    # ombro levemente arredondado onde a manga encaixa
    for s in (1, -1):
        d = S.suave(d, S.esfera(p, (0.26 * s, 0.01, 0.62), 0.10), 0.05)
    # costura na barra
    d = d + 0.003 * np.exp(-((z - 0.215) / 0.004) ** 2)
    # dobras suaves do feltro
    d = d + 0.006 * S.ruido3(p, 7.0, 11)
    return d


def manga(p):
    # manga do casaco: tubo de feltro que afina do ombro ao pulso, com o topo enfiado no ombro do casaco
    topo = np.array([0.255, 0.01, 0.645])
    eixo = (PULSO - topo) / np.linalg.norm(PULSO - topo)
    fim = PULSO - eixo * 0.075            # a ponta da manga termina dentro do punho creme
    d = S.capsula_cone(p, topo, fim, 0.112, 0.086)
    d = S.suave(d, S.esfera(p, topo, 0.105), 0.03)
    # dobras suaves do feltro no cotovelo
    meio = (topo + PULSO) / 2
    d = d + 0.004 * np.exp(-np.sum((p - meio) ** 2, -1) / 0.004) * np.sin(p[..., 2] * 140)
    return d + 0.004 * S.ruido3(p, 9.0, 13)


def punho(p):
    # punho creme: cilindro grosso arredondado no fim da manga, no eixo do braço
    a = PULSO - OMBRO; a = a / np.linalg.norm(a)
    c = PULSO - a * 0.015
    q = p - c; h = q @ a
    rho = np.linalg.norm(q - h[..., None] * a, axis=-1)
    dx = rho - 0.083; dy = np.abs(h) - 0.026
    d = np.linalg.norm(np.maximum(np.stack([dx, dy], -1), 0), axis=-1) + np.minimum(np.maximum(dx, dy), 0) - 0.016
    return d + 0.002 * S.ruido3(p, 40.0, 2)


def barra(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    rr = np.sqrt(x ** 2 + (y / 0.97) ** 2)
    R = 0.400 + 0.027 * np.clip((0.19 - z) / 0.05, 0, 1)   # fica por dentro do casaco e abre embaixo da barra dele
    d = np.maximum(rr - R, np.maximum(0.095 - z, z - 0.25))
    d = d - 0.006
    d = d + 0.0025 * np.exp(-((z - 0.118) / 0.003) ** 2)
    return d + 0.003 * S.ruido3(p, 12.0, 4)


def cinto(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    rr = np.sqrt(x ** 2 + (y / 0.97) ** 2)
    zc = 0.385; R = raio_casaco(zc) + 0.004
    dx = np.abs(rr - R) - 0.008; dz = np.abs(z - zc) - 0.030
    d = np.linalg.norm(np.maximum(np.stack([dx, dz], -1), 0), axis=-1) + np.minimum(np.maximum(dx, dz), 0) - 0.003
    return d

# ---------------- botas ----------------
def bota(p):
    x0 = 0.20
    d = S.elipsoide(p, (x0, -0.19, 0.068), (0.115, 0.19, 0.08))            # pé com o bico para a frente
    d = S.suave(d, S.elipsoide(p, (x0, -0.04, 0.075), (0.105, 0.11, 0.08)), 0.04)   # calcanhar
    d = S.suave(d, S.capsula(p, (x0, -0.07, 0.10), (x0, -0.05, 0.19), 0.08), 0.04)  # cano (fica sob a barra)
    d = S.suave(d, S.elipsoide(p, (x0, -0.30, 0.085), (0.08, 0.08, 0.06)), 0.04)   # bico arredondado mais alto
    d = np.maximum(d, -(p[..., 2] - 0.0))
    return d + 0.002 * S.ruido3(p, 30.0, 8)


# ---------------- mãos ----------------
def mao(p):
    # mão fechada (como a referência): local x para fora, y para cima, z para a frente; ponto zero no pulso
    a = PULSO - OMBRO; a = a / np.linalg.norm(a)
    base = PULSO + a * 0.012
    # base local: "para baixo" = a; "frente" = -y global; "fora" = cruzado
    baixo = a; frente = np.array([0.0, -1.0, 0.0]); frente = frente - baixo * (frente @ baixo); frente /= np.linalg.norm(frente)
    fora = np.cross(frente, baixo)
    if fora[0] < 0: fora = -fora
    q = p - base
    lx = q @ fora; ly = -(q @ baixo); lz = q @ frente
    L = np.stack([lx, ly, lz], -1) / 1.55
    # mão fofinha: palma gordinha quase oval, dedos grossos e curtos com vincos suaves, polegar rechonchudo
    d = S.elipsoide(L, (0.0, -0.066, 0.0), (0.040, 0.052, 0.054))
    d = S.suave(d, S.caixa_red(L, np.array([0.0, -0.072, 0.0]), (0.034, 0.040, 0.046), 0.034), 0.02)
    for zz, comp, r in [(-0.034, 0.110, 0.0185), (-0.0113, 0.118, 0.0200), (0.0113, 0.120, 0.0200), (0.034, 0.114, 0.0190)]:
        f = S.capsula(L, (0.008, -0.074, zz), (0.006, -comp, zz), r)
        f = S.suave(f, S.capsula(L, (0.006, -comp, zz), (-0.012, -comp - 0.004, zz * 0.96), r * 0.96), 0.010)
        d = S.suave(d, f, 0.0085)
    t = S.capsula(L, (-0.008, -0.052, 0.036), (-0.006, -0.076, 0.068), 0.023)
    t = S.suave(t, S.esfera(L, (-0.010, -0.084, 0.072), 0.021), 0.012)
    d = S.suave(d, t, 0.014)
    d = S.suave(d, S.capsula(L, (0.0, -0.030, 0.0), (0.0, 0.03, 0.0), 0.033), 0.014)
    return d * 1.55

# ---------------- mochila ----------------
def mochila(p):
    d = S.caixa_red(p, (0, 0.485, 0.40), (0.225, 0.095, 0.215), 0.07)
    d = S.suave(d, S.caixa_red(p, (0, 0.48, 0.60), (0.19, 0.07, 0.03), 0.03), 0.03)   # alto arredondado
    for s in (1, -1):   # bolsos dos lados
        d = S.suave(d, S.caixa_red(p, (0.25 * s, 0.485, 0.32), (0.04, 0.068, 0.095), 0.028), 0.012)
    return d + 0.002 * S.ruido3(p, 18.0, 9)


def aba(p):
    # tampa da mochila: lâmina grossa que cobre o alto e desce na frente (lado de fora = +y)
    d = S.caixa_red(p, (0, 0.585, 0.475), (0.205, 0.014, 0.14), 0.03)
    d = S.suave(d, S.caixa_red(p, (0, 0.51, 0.62), (0.205, 0.085, 0.014), 0.012), 0.03)
    return d


def alcas(p):
    d = 1.0
    for s in (1, -1):
        e = S.capsula(p, (0.12 * s, 0.40, 0.58), (0.17 * s, 0.22, 0.745), 0.022)
        e = S.suave(e, S.capsula(p, (0.17 * s, 0.22, 0.745), (0.20 * s, -0.12, 0.74), 0.022), 0.02)
        e = S.suave(e, S.capsula(p, (0.20 * s, -0.12, 0.74), (0.22 * s, -0.36, 0.50), 0.022), 0.02)
        # (sem alça de baixo: ficava espetada para fora do casaco)
        d = e if isinstance(d, float) else np.minimum(d, e)
    # tira e fivela no meio da tampa
    d = np.minimum(d, S.caixa_red(p, (0, 0.604, 0.44), (0.028, 0.008, 0.10), 0.006))
    d = np.minimum(d, S.caixa_red(p, (0, 0.612, 0.395), (0.042, 0.009, 0.032), 0.007))
    return d

# ---------------- corpo base (embaixo das roupas) ----------------
def corpo(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    rr = np.sqrt(x ** 2 + y ** 2)
    d = np.maximum(rr - (raio_casaco(z) - 0.03), np.maximum(0.12 - z, z - 0.78))
    for s in (1, -1):
        d = S.suave(d, S.capsula(p, (0.2 * s, -0.05, 0.2), (0.2 * s, -0.05, 0.08), 0.07), 0.04)
    return d * 0.9


chapeu()
peca_sdf("Cabeca", cabeca, (-0.46, -0.46, 0.55), (0.46, 0.44, 1.14), 0.008, 2000, "Pele")
peca_sdf("Nariz", nariz, (-0.18, -0.6, 0.66), (0.18, -0.25, 1.0), 0.004, 900, "Pele_Nariz")
o = peca_sdf("Olho.L", olho, (0.13, -0.46, 0.74), (0.30, -0.28, 0.92), 0.003, 300, "Olho")
espelha(o, "Olho.R")
peca_sdf("Brilho.L", brilho, (0.12, -0.47, 0.76), (0.30, -0.36, 0.92), 0.0015, 200, "Brilho", sub=0)
peca_sdf("Brilho.R", lambda q: brilho(q, -1.0), (-0.30, -0.47, 0.76), (-0.12, -0.36, 0.92), 0.0015, 200, "Brilho", sub=0)
peca_sdf("Barba", barba, (-0.52, -0.72, 0.02), (0.52, -0.12, 0.84), 0.0055, 7000, "La_Barba")
peca_sdf("Bigode", bigode, (-0.36, -0.66, 0.50), (0.36, -0.34, 0.78), 0.0035, 1600, "La_Barba")
peca_sdf("Casaco", casaco, (-0.62, -0.48, 0.15), (0.62, 0.48, 0.84), 0.0065, 6000, "Feltro_Marrom")
o = peca_sdf("Manga.L", manga, (0.10, -0.16, 0.28), (0.60, 0.16, 0.80), 0.0045, 1600, "Feltro_Marrom")
espelha(o, "Manga.R")
o = peca_sdf("Punho.L", punho, (0.33, -0.16, 0.28), (0.60, 0.10, 0.52), 0.003, 700, "Feltro_Creme")
espelha(o, "Punho.R")
peca_sdf("Barra", barra, (-0.47, -0.47, 0.08), (0.47, 0.47, 0.27), 0.0055, 2200, "Feltro_Creme")
peca_sdf("Cinto", cinto, (-0.45, -0.45, 0.34), (0.45, 0.45, 0.43), 0.0035, 1600, "Couro_Escuro")
o = peca_sdf("Bota.L", bota, (0.04, -0.44, -0.01), (0.36, 0.12, 0.30), 0.004, 1400, "Couro_Bota")
espelha(o, "Bota.R")
o = peca_sdf("Mao.L", mao, (0.30, -0.28, 0.05), (0.72, 0.18, 0.48), 0.003, 2200, "Pele")
espelha(o, "Mao.R")
peca_sdf("Mochila", mochila, (-0.34, 0.36, 0.14), (0.34, 0.62, 0.70), 0.006, 2800, "Lona")
peca_sdf("Mochila_Tampa", aba, (-0.25, 0.40, 0.30), (0.25, 0.63, 0.67), 0.004, 1200, "Lona")
peca_sdf("Mochila_Alcas", alcas, (-0.30, -0.42, 0.18), (0.30, 0.64, 0.79), 0.004, 2400, "Couro_Alca")
peca_sdf("Corpo", corpo, (-0.62, -0.50, 0.0), (0.62, 0.50, 0.86), 0.012, 1500, "Feltro_Creme")

# sola das botas: faces de baixo com material de sola
for nm in ("Bota.L", "Bota.R"):
    ob = PECAS[nm]; ob.data.materials.append(MAT["Sola"])
    for pl in ob.data.polygons:
        if pl.center.z < 0.018: pl.material_index = 1
# a fivela da tampa usa couro escuro: faces da frente centrais
ob = PECAS["Mochila_Alcas"]; ob.data.materials.append(MAT["Couro_Escuro"])
for pl in ob.data.polygons:
    if abs(pl.center.x) < 0.05 and pl.center.y > 0.60 and 0.36 < pl.center.z < 0.43: pl.material_index = 1

bpy.context.scene.unit_settings.system = 'METRIC'
bpy.ops.wm.save_as_mainfile(filepath="/home/claude/gnomo_blender/01_modelo.blend")
print("salvo", {k: len(v.data.polygons) for k, v in PECAS.items()})
