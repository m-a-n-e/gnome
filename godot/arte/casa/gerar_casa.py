# Casa do gnomo (referência: casinha de reboco, enxaimel, telhado íngreme de telhas de madeira com musgo,
# chaminé de pedra, porta arredondada azul, janelas redondas/arqueadas, rodelas de tronco na entrada,
# floreiras, lenheiro, calha com barril). Cada peça é um objeto separado (animável); a porta gira na
# dobradiça (origem do objeto). A casa é oca: paredes com espessura e recortes, interior mobiliado,
# vidros transparentes separados -> no jogo a luz do sol entra e a luz da lareira sai pelas janelas.
# Medidas em metros (o gnomo tem ~1,9 m). Blender: Z para cima, frente da casa para -Y.
# Uso: python3 gerar_casa.py <saida.glb>
import sys, math, random
import bpy, bmesh
from mathutils import Vector, Matrix, noise

SAIDA = sys.argv[1]
random.seed(4)

# ---------------- medidas ----------------
WX, WY, T = 2.05, 2.25, 0.22        # meia largura, meia profundidade (face de fora), espessura da parede
Z0 = 0.45                           # base das paredes (o piso fica em 0.55)
ZP = 0.55
RIDGE = 6.75                        # cumeeira
INCL = 1.634                        # inclinação do telhado (z por x)
def z_telhado(x): return RIDGE - INCL * abs(x)
BEIRAL_X = 2.68                     # até onde o telhado vai para os lados
BEIRAL_Y = 0.55                     # e para a frente/trás
PORTA_X, PORTA_L, PORTA_H = -0.55, 1.2, 1.9   # centro, largura, altura da parte reta (arco por cima)
JAN_X = 1.22

# ---------------- montagem das malhas ----------------
MATS = {}
def mat(nome):
    if nome not in MATS:
        m = bpy.data.materials.new(nome); MATS[nome] = m
    return MATS[nome]

class Peca:
    # acumula geometria (vários pedaços) num objeto só; cada face tem material, UV e cor
    def __init__(s, nome, origem=(0, 0, 0)):
        s.nome = nome; s.origem = Vector(origem); s.V = []; s.F = []; s.UV = []; s.M = []; s.C = []; s.mats = []
    def mi(s, m):
        if m not in s.mats: s.mats.append(m)
        return s.mats.index(m)
    def add_bm(s, bm, m, cor=(1, 1, 1, 1), uv_mode="caixa", jitter=0.0, semente=0.0):
        # bm já em coordenadas do mundo, com camada UV (se uv_mode == "pronto")
        uvl = bm.loops.layers.uv.active
        bm.verts.index_update(); bm.verts.ensure_lookup_table()
        base = len(s.V)
        for v in bm.verts:
            p = v.co.copy()
            if jitter > 0:
                p += Vector((noise.noise(p * 3.1 + Vector((semente, 0, 0))), noise.noise(p * 3.1 + Vector((0, semente + 5, 0))), noise.noise(p * 3.1 + Vector((0, 0, semente + 9))))) * jitter
            s.V.append(p)
        idx = s.mi(m)
        for f in bm.faces:
            s.F.append([base + v.index for v in f.verts]); s.M.append(idx)
            s.UV.append([tuple(l[uvl].uv) for l in f.loops] if uvl else [(0, 0)] * len(f.verts))
            c = cor(f) if callable(cor) else cor
            s.C.append([c] * len(f.verts))
        bm.free()
    def criar(s, pai=None):
        me = bpy.data.meshes.new(s.nome)
        V = [v - s.origem for v in s.V]
        me.from_pydata([tuple(v) for v in V], [], s.F)
        uvl = me.uv_layers.new(name="UVMap")
        ca = me.color_attributes.new("Cor", 'BYTE_COLOR', 'CORNER')
        i = 0
        for k, p in enumerate(me.polygons):
            p.material_index = s.M[k]; p.use_smooth = True
            for j, li in enumerate(p.loop_indices):
                uvl.data[li].uv = s.UV[k][j]; ca.data[li].color = s.C[k][j]
        for m in s.mats: me.materials.append(mat(m))
        me.validate(); me.update()
        ob = bpy.data.objects.new(s.nome, me); bpy.context.scene.collection.objects.link(ob)
        ob.location = s.origem
        if pai is not None:   # filho (ex.: ferragens da porta): posição relativa ao pai, que não gira
            ob.parent = pai; ob.location = s.origem - pai.location
        return ob

def uv_caixa(bm, esc=1.0):
    # projeção de caixa nas coordenadas locais (antes de girar): veio/tábuas ao longo de x
    uvl = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal; ax = max(range(3), key=lambda i: abs(n[i]))
        for l in f.loops:
            p = l.vert.co
            l[uvl].uv = ((p.y, p.z) if ax == 0 else (p.x, p.z) if ax == 1 else (p.x, p.y))
            l[uvl].uv = (l[uvl].uv[0] * esc, l[uvl].uv[1] * esc)
    return bm

def caixa(sx, sy, sz, chanfro=0.025, seg=2):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    if chanfro > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(chanfro, sx / 2.2, sy / 2.2, sz / 2.2), segments=seg, profile=0.5, affect='EDGES')
    bm.normal_update(); return bm

def cilindro(r, h, seg=16, r2=None, tampas=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=tampas, cap_tris=False, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=h)
    bm.normal_update()
    uvl = bm.loops.layers.uv.verify()
    for f in bm.faces:
        tampa = abs(f.normal.z) > 0.7
        for l in f.loops:
            p = l.vert.co
            if tampa: l[uvl].uv = (p.x / (2 * r) + 0.5, p.y / (2 * r) + 0.5)
            else: l[uvl].uv = (math.atan2(p.y, p.x) * r, p.z)
        # costura do ângulo
        if not tampa:
            us = [l[uvl].uv[0] for l in f.loops]
            if max(us) - min(us) > math.pi * r:
                for l in f.loops:
                    if l[uvl].uv[0] < 0: l[uvl].uv = (l[uvl].uv[0] + 2 * math.pi * r, l[uvl].uv[1])
    return bm

def mover(bm, M):
    bmesh.ops.transform(bm, matrix=M, verts=bm.verts); bm.normal_update(); return bm

def M_(loc=(0, 0, 0), rot=(0, 0, 0), ordem='XYZ'):
    from mathutils import Euler
    return Matrix.Translation(loc) @ Euler(rot, ordem).to_matrix().to_4x4()

def viga(p0, p1, largura, altura, chanfro=0.03, gira=0.0):
    # viga reta de p0 a p1 (seção largura x altura), veio ao longo do comprimento
    p0, p1 = Vector(p0), Vector(p1); d = p1 - p0; L = d.length
    bm = uv_caixa(caixa(L, largura, altura, chanfro), 1.0)
    eixo = d.normalized()
    q = Vector((1, 0, 0)).rotation_difference(eixo)
    R = q.to_matrix().to_4x4() @ Matrix.Rotation(gira, 4, 'X')
    return mover(bm, Matrix.Translation((p0 + p1) / 2) @ R)

def varrer(pts, perfil, fechado=False, tampas=True, cima=Vector((0, 0, 1))):
    # passa um perfil 2D (lista de (a, b)) ao longo do caminho pts; UV: u = comprimento, v = perímetro
    pts = [Vector(p) for p in pts]; n = len(pts)
    bm = bmesh.new(); uvl = bm.loops.layers.uv.verify()
    aneis = []; acc = [0.0]
    for i in range(1, n): acc.append(acc[-1] + (pts[i] - pts[i - 1]).length)
    for i, p in enumerate(pts):
        if fechado: t = (pts[(i + 1) % n] - pts[i - 1]).normalized()
        else: t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        b = t.cross(cima)
        if b.length < 1e-4: b = t.cross(Vector((1, 0, 0)))
        b.normalize(); nn = b.cross(t).normalized()
        aneis.append([bm.verts.new(p + b * a + nn * c) for a, c in perfil])
    per = [0.0]
    for k in range(1, len(perfil) + 1):
        a0 = perfil[k - 1]; a1 = perfil[k % len(perfil)]
        per.append(per[-1] + math.hypot(a1[0] - a0[0], a1[1] - a0[1]))
    m = len(perfil); lim = n if fechado else n - 1
    for i in range(lim):
        A = aneis[i]; B = aneis[(i + 1) % n]
        ua, ub = acc[i], (acc[i + 1] if i + 1 < n else acc[-1] + (pts[0] - pts[-1]).length)
        for k in range(m):
            f = bm.faces.new((A[k], B[k], B[(k + 1) % m], A[(k + 1) % m]))
            for l, uv in zip(f.loops, [(ua, per[k]), (ub, per[k]), (ub, per[k + 1]), (ua, per[k + 1])]): l[uvl].uv = uv
    if tampas and not fechado:
        for anel_, inv in ((aneis[0], True), (aneis[-1], False)):
            f = bm.faces.new(list(reversed(anel_)) if inv else anel_)
            for l, (a, c) in zip(f.loops, list(reversed(perfil)) if inv else perfil): l[uvl].uv = (a + 0.5, c + 0.5)
    bm.normal_update()
    return bm

def retangulo(w, h): return [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]
def redondo(r, n=10): return [(r * math.cos(a), r * math.sin(a)) for a in [i / n * 2 * math.pi for i in range(n)]]

def curva(p0, p1, flecha, n=10, lado=Vector((0, 0, -1))):
    p0, p1 = Vector(p0), Vector(p1)
    return [p0.lerp(p1, i / (n - 1)) + lado * flecha * math.sin(math.pi * i / (n - 1)) for i in range(n)]

def arco(cx, z_reto, larg, y, n=16, z_base=None):
    # contorno de porta/janela: lados retos até z_reto e meio círculo em cima
    r = larg / 2; pts = []
    if z_base is not None: pts.append(Vector((cx - r, y, z_base)))
    for i in range(n + 1):
        a = math.pi - math.pi * i / n
        pts.append(Vector((cx + r * math.cos(a), y, z_reto + r * math.sin(a))))
    if z_base is not None: pts.append(Vector((cx + r, y, z_base)))
    return pts

def pedra(raio, semente, achata=1.0, sub=2, alonga=1.15, cortes=0):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    off = Vector((semente * 1.7, semente * 2.3, semente * 0.9))
    rr = random.Random(int(semente * 1000))
    planos = []
    for _ in range(cortes):   # faces de pedra partida
        n = Vector((rr.uniform(-1, 1), rr.uniform(-1, 1), rr.uniform(-0.6, 0.6))).normalized(); planos.append((n, rr.uniform(0.72, 0.92)))
    for v in bm.verts:
        d = v.co.normalized()
        k = 1 + 0.22 * noise.noise(d * 1.4 + off) + 0.08 * noise.noise(d * 3.5 + off)
        for n, dist in planos:
            c = d.dot(n)
            if c > 1e-3: k = min(k, 0.6 * k + 0.4 * dist / c)
        v.co = Vector((d.x * raio * alonga, d.y * raio, d.z * raio * 0.72 * achata)) * k
    bm.normal_update()
    return uv_caixa(bm, 1.0)

def muro_pedras(peca, percurso, comp, z0, z1, semente, pular=None, prof=0.0, escala=1.0, fechado=False, tentativas=1.0):
    # parede de pedras arrumadas "à mão": primeiro as grandes, depois as médias e por fim pedrinhas
    # nos vãos. Tudo num plano (t ao longo do muro, z para cima); percurso(t) -> (ponto, normal para fora)
    rr = random.Random(semente); postas = []
    for (rmin, rmax, tent, sub, fator) in ((0.2 * escala, 0.32 * escala, 900, 2, 1.0), (0.11 * escala, 0.19 * escala, 1500, 2, 0.95), (0.045, 0.09, 2600, 1, 0.9)):
        for _ in range(int(tent * tentativas)):
            r = rr.uniform(rmin, rmax); t = rr.uniform(0, comp); z = rr.uniform(z0 + r * 0.4, z1 - r * 0.55)
            if pular and pular(t, z): continue
            ok = True
            for (t2, z2, r2) in postas:
                dt = min(abs(t - t2), comp - abs(t - t2)) if fechado else abs(t - t2)
                if (dt / 1.12) ** 2 + (z - z2) ** 2 / 0.55 < ((r + r2) * fator * 0.82) ** 2: ok = False; break
            if not ok: continue
            postas.append((t, z, r))
            p, n = percurso(t)
            bm = pedra(r, rr.uniform(0, 100), rr.uniform(0.75, 1.25), sub, rr.uniform(1.0, 1.4), rr.randint(0, 3))
            ang = math.atan2(n.y, n.x) + math.pi / 2
            fora = rr.uniform(-0.03, 0.05) - (0.04 if r < 0.1 else 0.0) + prof
            mover(bm, Matrix.Translation(p + n * fora + Vector((0, 0, z))) @ Matrix.Rotation(ang + rr.uniform(-0.25, 0.25), 4, 'Z') @ Matrix.Rotation(rr.uniform(-0.2, 0.2), 4, 'X') @ Matrix.Rotation(rr.uniform(-0.3, 0.3), 4, 'Y'))
            # cada pedra um tom: cinza mais frio, mais quente, mais claro ou mais escuro
            tom = rr.uniform(0.78, 1.05); q = rr.uniform(-0.06, 0.06)
            peca.add_bm(bm, "Pedra", cor=(tom * (1 + q), tom, tom * (1 - q * 1.2), 1))
    return postas

def poligono_extrudado(pts2d, espessura, plano_y):
    # polígono no plano XZ, extrudado ao longo de +Y a partir de plano_y
    bm = bmesh.new()
    vs = [bm.verts.new((x, plano_y, z)) for x, z in pts2d]
    f = bm.faces.new(vs)
    bmesh.ops.recalc_face_normals(bm, faces=[f])
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    novos = [e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, vec=(0, espessura, 0), verts=novos)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.normal_update()
    return bm

def objeto_bm(nome, bm, material):
    me = bpy.data.meshes.new(nome); bm.to_mesh(me); bm.free()
    me.materials.append(mat(material))
    ob = bpy.data.objects.new(nome, me); bpy.context.scene.collection.objects.link(ob)
    return ob

def recorta(ob, cortadores):
    for c in cortadores:
        md = ob.modifiers.new("corte", 'BOOLEAN'); md.operation = 'DIFFERENCE'; md.solver = 'EXACT'; md.object = c
    bpy.context.view_layer.objects.active = ob
    with bpy.context.temp_override(object=ob, active_object=ob, selected_objects=[ob]):
        for md in list(ob.modifiers): bpy.ops.object.modifier_apply(modifier=md.name)
    # as faces novas do recorte herdam o material do cortador: tudo volta a ser o material da parede
    mat_parede = ob.data.materials[0]
    ob.data.materials.clear(); ob.data.materials.append(mat_parede)
    for p in ob.data.polygons: p.material_index = 0

def cortador(pts2d, y0, y1):
    ob = objeto_bm("_corte", poligono_extrudado(pts2d, y1 - y0, y0), "_x")
    ob.hide_render = True; return ob

def cortador_x(pts2d, x0, x1):
    # mesmo, mas na parede do lado (plano YZ): pts2d = (y, z)
    bm = poligono_extrudado([(y, z) for y, z in pts2d], x1 - x0, 0.0)
    for v in bm.verts: v.co = Vector((x0 + v.co.y, v.co.x, v.co.z))
    bm.normal_update(); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = objeto_bm("_corte", bm, "_x"); return ob

def arco2d(cx, zb, zr, larg, n=18):
    r = larg / 2
    return [(cx - r, zb), (cx + r, zb)] + [(cx + r * math.cos(a), zr + r * math.sin(a)) for a in [math.pi * i / n for i in range(n + 1)]]

def circulo2d(cx, cz, r, n=24): return [(cx + r * math.cos(2 * math.pi * i / n), cz + r * math.sin(2 * math.pi * i / n)) for i in range(n)]

def uv_mundo(ob, esc=1.0, interno_escuro=True, centro=Vector((0, 0, 2.0))):
    # projeção de caixa no mundo (paredes depois dos recortes); faces de dentro ficam com cor mais escura
    me = ob.data
    uvl = me.uv_layers.new(name="UVMap") if not me.uv_layers else me.uv_layers[0]
    ca = me.color_attributes.new("Cor", 'BYTE_COLOR', 'CORNER')
    for p in me.polygons:
        n = p.normal; ax = max(range(3), key=lambda i: abs(n[i]))
        dentro = (centro - p.center).dot(n) > 0 and interno_escuro
        for li in p.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            uvl.data[li].uv = (((v.y, v.z) if ax == 0 else (v.x, v.z) if ax == 1 else (v.x, v.y)))
            ca.data[li].color = (0.62, 0.62, 0.62, 1) if dentro else (1, 1, 1, 1)
    for p in me.polygons: p.use_smooth = False

for o in list(bpy.data.objects): bpy.data.objects.remove(o)

# ================= paredes (ocas, com recortes) =================
frente = [(-WX, Z0), (WX, Z0), (WX, z_telhado(WX) - 0.02), (0.0, RIDGE - 0.12), (-WX, z_telhado(WX) - 0.02)]
parede_f = objeto_bm("Parede_Frente", poligono_extrudado(frente, T, -WY), "Reboco")
parede_t = objeto_bm("Parede_Fundo", poligono_extrudado(frente, T, WY - T), "Reboco")
lado = [(-WY + T, Z0), (WY - T, Z0), (WY - T, z_telhado(WX) - 0.02), (-WY + T, z_telhado(WX) - 0.02)]
def parede_lado(nome, x_fora, x_dentro):
    bm = poligono_extrudado(lado, 1.0, 0.0)
    for v in bm.verts: v.co = Vector((x_dentro + (x_fora - x_dentro) * v.co.y, v.co.x, v.co.z))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return objeto_bm(nome, bm, "Reboco")
parede_d = parede_lado("Parede_Direita", WX, WX - T)
parede_e = parede_lado("Parede_Esquerda", -WX, -WX + T)
PORTA_TOPO = ZP + PORTA_H
JAN_BASE, JAN_RETO, JAN_L = 1.38, 2.12, 0.8
cortes = []
cortes.append((parede_f, [cortador(arco2d(PORTA_X, ZP, PORTA_TOPO, PORTA_L), -WY - 0.1, -WY + T + 0.1)]))
cortes.append((parede_f, [cortador(arco2d(JAN_X, JAN_BASE, JAN_RETO, JAN_L), -WY - 0.1, -WY + T + 0.1)]))
cortes.append((parede_f, [cortador(circulo2d(0.0, 4.55, 0.42), -WY - 0.1, -WY + T + 0.1)]))
cortes.append((parede_t, [cortador([(0.0, 1.55), (0.85, 1.55), (0.85, 2.45), (0.0, 2.45)], WY - T - 0.1, WY + 0.1)]))
cortes.append((parede_d, [cortador_x(circulo2d(-0.75, 2.05, 0.36), WX - T - 0.1, WX + 0.1)]))
cortes.append((parede_e, [cortador_x(arco2d(0.35, 1.45, 2.1, 0.72), -WX - 0.1, -WX + T + 0.1)]))
for ob, cs in cortes:
    recorta(ob, cs)
    for c in cs: bpy.data.objects.remove(c)
for ob in (parede_f, parede_t, parede_d, parede_e): uv_mundo(ob)

# ================= alicerce de pedras =================
pedras = Peca("Alicerce")
def contorno(t):
    # volta no retângulo do alicerce (t em metros)
    L1, L2 = 2 * (WX + 0.12), 2 * (WY + 0.12); per = 2 * (L1 + L2); t %= per
    if t < L1: return Vector((-WX - 0.12 + t, -WY - 0.12, 0)), Vector((0, -1, 0))
    t -= L1
    if t < L2: return Vector((WX + 0.12, -WY - 0.12 + t, 0)), Vector((1, 0, 0))
    t -= L2
    if t < L1: return Vector((WX + 0.12 - t, WY + 0.12, 0)), Vector((0, 1, 0))
    t -= L1
    return Vector((-WX - 0.12, WY + 0.12 - t, 0)), Vector((-1, 0, 0))
per = 4 * (WX + 0.12) + 4 * (WY + 0.12)
def atras_dos_degraus(t, z):
    p, n = contorno(t)
    return n.y < -0.5 and abs(p.x - PORTA_X) < 0.75 and z > 0.05
muro_pedras(pedras, contorno, per, -0.8, 0.56, 7, pular=atras_dos_degraus, fechado=True)
# miolo do alicerce (por baixo do piso), escondido pelas pedras
bm = uv_caixa(caixa(2 * WX + 0.1, 2 * WY + 0.1, 1.35, 0.0), 1.0); mover(bm, Matrix.Translation((0, 0, -0.2)))
pedras.add_bm(bm, "Pedra", cor=(0.5, 0.5, 0.5, 1))
pedras.criar()

# ================= estrutura de madeira (enxaimel) =================
est = Peca("Estrutura")
J = 0.012   # irregularidade "feita à mão"
def add_viga(*a, **kw):
    est.add_bm(viga(*a, **kw), "Viga", jitter=J, semente=random.uniform(0, 50))
# esteios dos cantos, um pouco tortos
for sx in (-1, 1):
    for sy in (-1, 1):
        x, y = sx * (WX + 0.03), sy * (WY + 0.03)
        pts = curva((x, y, 0.42), (x + sx * 0.05, y + sy * 0.03, z_telhado(WX) + 0.05), 0.04, 8, Vector((sx, sy, 0)).normalized())
        est.add_bm(varrer(pts, retangulo(0.27, 0.27)), "Viga", jitter=J, semente=sx + sy * 3)
# frechais (vigas no alto das paredes) e baldrames (em cima das pedras)
zt = z_telhado(WX) + 0.02
for sx in (-1, 1):
    add_viga((sx * (WX + 0.04), -WY - 0.35, zt), (sx * (WX + 0.04), WY + 0.35, zt), 0.24, 0.26)
    add_viga((sx * (WX + 0.03), -WY, ZP - 0.02), (sx * (WX + 0.03), WY, ZP - 0.02), 0.22, 0.2)
for sy in (-1, 1):
    add_viga((-WX - 0.35, sy * (WY + 0.04), zt), (WX + 0.35, sy * (WY + 0.04), zt), 0.24, 0.26)
    add_viga((-WX, sy * (WY + 0.03), ZP - 0.02), (WX, sy * (WY + 0.03), ZP - 0.02), 0.22, 0.2)
# fundo: pendural e escoras no oitão, escoras em X na parede
yb = WY + 0.05
add_viga((0, yb, zt), (0, yb, RIDGE - 0.35), 0.2, 0.18)
for sx in (-1, 1):
    add_viga((sx * 1.6, yb, zt + 0.1), (sx * 0.12, yb, zt + 1.75), 0.16, 0.16)
    add_viga((sx * 1.9, yb, ZP + 0.1), (sx * 1.0, yb, zt - 0.1), 0.15, 0.15)
add_viga((-0.12, yb, ZP + 0.1), (-0.12, yb, zt - 0.1), 0.17, 0.16)   # montante ao lado da janela
add_viga((0.97, yb, ZP + 0.1), (0.97, yb, zt - 0.1), 0.17, 0.16)
# frente: montante entre porta e janela
add_viga((0.32, -WY - 0.05, ZP + 0.1), (0.32, -WY - 0.05, zt - 0.1), 0.17, 0.16)
# lados: um montante no meio e uma escora
for sx in (-1, 1):
    add_viga((sx * (WX + 0.05), 0.75, ZP + 0.1), (sx * (WX + 0.05), 0.75, zt - 0.1), 0.16, 0.17)
    add_viga((sx * (WX + 0.05), 1.05, ZP + 0.15), (sx * (WX + 0.05), 2.0, zt - 0.15), 0.14, 0.14)
# ponta das terças saindo do oitão (frente e fundo) e dos caibros nos beirais
for sy in (-1, 1):
    for sx in (-1, 1):
        for xx in (0.75, 1.5):
            p = Vector((sx * xx, sy * (WY + 0.02), z_telhado(xx) - 0.32))
            bm = cilindro(0.1, 0.5, 10); mover(bm, Matrix.Translation(p + Vector((0, sy * 0.2, 0))) @ Matrix.Rotation(math.pi / 2, 4, 'X'))
            est.add_bm(bm, "Viga", jitter=J, semente=xx)
for sx in (-1, 1):
    for yy in (-1.6, -0.55, 0.55, 1.6):
        add_viga((sx * (WX - 0.15), yy, z_telhado(WX - 0.15) - 0.14), (sx * (WX + 0.55), yy, z_telhado(WX + 0.55) - 0.14), 0.13, 0.15)
est.criar()

# ================= telhado =================
tel = Peca("Telhado")
L_inc = math.hypot(BEIRAL_X, BEIRAL_X * INCL)
ang = math.atan(INCL)
for sx in (-1, 1):
    # tabuado (o forro de baixo aparece por dentro e no beiral)
    d = Vector((sx * math.cos(ang), 0, -math.sin(ang)))
    nrm = Vector((sx * math.sin(ang), 0, math.cos(ang)))
    meio = Vector((0, 0, RIDGE)) + d * (L_inc / 2) + nrm * 0.0
    bm = uv_caixa(caixa(L_inc + 0.08, 2 * (WY + BEIRAL_Y), 0.1, 0.02), 1.0)
    R = Matrix.Rotation(sx * ang, 4, 'Y') if sx > 0 else Matrix.Rotation(sx * ang, 4, 'Y')
    rot = Matrix.Rotation(-sx * (-ang), 4, 'Y')
    M = Matrix.Translation(meio) @ Matrix.Rotation(sx * ang, 4, 'Y')
    tel.add_bm(mover(bm, M), "Tabua")
tel.criar()
telhas = Peca("Telhas")
PASSO, COMP = 0.26, 0.4
n_fil = int(L_inc / PASSO) + 1
for sx in (-1, 1):
    for i in range(n_fil):
        s = L_inc - i * PASSO - COMP + 0.02          # de baixo para cima: as de cima cobrem as de baixo
        if s < -0.15: s = -0.15
        y = -(WY + BEIRAL_Y) - 0.02
        while y < WY + BEIRAL_Y:
            seg_l = random.uniform(0.9, 1.6); y1 = min(y + seg_l, WY + BEIRAL_Y + 0.02)
            bm = bmesh.new(); uvl = bm.loops.layers.uv.verify()
            bm = caixa(COMP, y1 - y, 0.035, 0.008, 1)
            uvl = bm.loops.layers.uv.verify()
            off = random.uniform(0, 2)
            for f in bm.faces:
                for l in f.loops:
                    p = l.vert.co
                    l[uvl].uv = (p.y + (y + y1) / 2 + off, (p.x + COMP / 2) / COMP)
            inc = math.radians(random.uniform(2.5, 4.5))
            ds = s + COMP / 2
            centro = Vector((0, 0, RIDGE)) + Vector((sx * math.cos(ang), 0, -math.sin(ang))) * ds + Vector((sx * math.sin(ang), 0, math.cos(ang))) * (0.09 + random.uniform(-0.006, 0.006))
            # a ponta de baixo de cada fileira levanta um pouco (fica escalonado)
            M = Matrix.Translation(centro + Vector((0, (y + y1) / 2, 0))) @ Matrix.Rotation(sx * (ang - inc), 4, 'Y')
            if sx < 0: M = Matrix.Translation(centro + Vector((0, (y + y1) / 2, 0))) @ Matrix.Rotation(sx * (ang - inc), 4, 'Y') @ Matrix.Scale(-1, 4, Vector((1, 0, 0)))
            mover(bm, M)
            if sx < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
            telhas.add_bm(bm, "Telha", cor=(1, 1, 1, 1), jitter=0.01, semente=i * 3 + sx)
            y = y1 + random.uniform(0.0, 0.03)
telhas.criar()
# cumeeira: um tronco lavrado em cima
cum = Peca("Cumeeira")
cum.add_bm(viga((0, -WY - BEIRAL_Y - 0.15, RIDGE + 0.12), (0, WY + BEIRAL_Y + 0.15, RIDGE + 0.12), 0.26, 0.2), "Viga", jitter=0.015)
cum.criar()
# guarda-pó curvo nas empenas (frente e fundo), com as pontas cruzadas lá em cima
emp = Peca("Empenas")
for sy in (-1, 1):
    yy = sy * (WY + BEIRAL_Y + 0.02)
    for sx in (-1, 1):
        a = Vector((sx * (BEIRAL_X + 0.08), yy, z_telhado(BEIRAL_X + 0.08) - 0.05))
        b = Vector((-sx * 0.22, yy, RIDGE + 0.28 + 0.22 * INCL * 0.95))
        pts = curva(a, b, 0.14, 12, Vector((0, 0, -1)))
        emp.add_bm(varrer(pts, retangulo(0.14, 0.3)), "Viga", jitter=0.014, semente=sx * 2 + sy)
emp.criar()

# ================= chaminé de pedra =================
CH_X, CH_Y = 1.05, 1.1
cha = Peca("Chamine")
z = z_telhado(CH_X + 0.45) - 0.4; k = 0
while z < RIDGE + 0.75:
    for lado_ in range(4):
        for j in range(2):
            r = random.uniform(0.17, 0.22)
            a = lado_ * math.pi / 2
            n = Vector((math.cos(a), math.sin(a), 0))
            tg = Vector((-n.y, n.x, 0))
            p = Vector((CH_X, CH_Y, z)) + n * 0.36 + tg * ((j - 0.5) * 0.4 + (0.1 if (int(z * 5) % 2) else -0.1))
            bm = pedra(r, k * 0.91, 0.9)
            mover(bm, Matrix.Translation(p) @ Matrix.Rotation(a + math.pi / 2 + random.uniform(-0.2, 0.2), 4, 'Z'))
            cha.add_bm(bm, "Pedra", cor=(random.uniform(0.85, 1.0),) * 3 + (1,)); k += 1
    z += 0.26
bm = uv_caixa(caixa(0.72, 0.72, RIDGE + 0.9 - z_telhado(CH_X + 0.45) + 0.4, 0.0), 1.0)
mover(bm, Matrix.Translation((CH_X, CH_Y, (RIDGE + 0.9 + z_telhado(CH_X + 0.45) - 0.4) / 2)))
cha.add_bm(bm, "Pedra", cor=(0.45, 0.45, 0.45, 1))
bm = uv_caixa(caixa(1.0, 1.0, 0.14, 0.04), 1.0); mover(bm, Matrix.Translation((CH_X, CH_Y, RIDGE + 0.95)))
cha.add_bm(bm, "Pedra", cor=(0.9, 0.9, 0.9, 1))
cha.criar()
fum = bpy.data.objects.new("Fumaca", None); fum.location = (CH_X, CH_Y, RIDGE + 1.05); bpy.context.scene.collection.objects.link(fum)

# ================= porta (gira na dobradiça) =================
hx = PORTA_X - PORTA_L / 2 + 0.03
yp = -WY + 0.06
porta = Peca("Porta", origem=(hx, yp, ZP))
pts = arco2d(PORTA_X, ZP + 0.005, PORTA_TOPO, PORTA_L - 0.04, 20)
bm = poligono_extrudado(pts, 0.08, yp - 0.04)
uvl = bm.loops.layers.uv.verify()
for f in bm.faces:
    for l in f.loops: l[uvl].uv = (l.vert.co.x * 0.8, l.vert.co.z * 0.5)
porta.add_bm(bm, "Porta")
pob = porta.criar()
fer = Peca("Porta_Ferragens", origem=(hx, yp, ZP))
for zz in (ZP + 0.45, ZP + 1.55):
    bm = uv_caixa(caixa(0.85, 0.03, 0.08, 0.01), 1.0); mover(bm, Matrix.Translation((hx + 0.42, yp - 0.06, zz)))
    fer.add_bm(bm, "Ferro")
    bm = cilindro(0.045, 0.12, 8); mover(bm, Matrix.Translation((hx + 0.82, yp - 0.07, zz)) @ Matrix.Rotation(math.pi / 2, 4, 'X'))
    fer.add_bm(bm, "Ferro")
bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.05, radius2=0.05, depth=0.05)
mover(bm, Matrix.Translation((PORTA_X + 0.38, yp - 0.07, ZP + 1.12)) @ Matrix.Rotation(math.pi / 2, 4, 'X')); fer.add_bm(uv_caixa(bm), "Ferro")
anel_pts = [Vector((PORTA_X + 0.38 + 0.1 * math.sin(a), yp - 0.1, ZP + 1.02 + 0.1 * math.cos(a))) for a in [i / 16 * 2 * math.pi for i in range(16)]]
fer.add_bm(varrer(anel_pts, redondo(0.018, 6), fechado=True), "Ferro")
fob = fer.criar(pai=pob)
# batente e moldura em arco
mol = Peca("Porta_Moldura")
mol.add_bm(varrer(arco(PORTA_X, PORTA_TOPO, PORTA_L + 0.16, -WY - 0.05, 20, ZP - 0.02), retangulo(0.17, 0.16), cima=Vector((0, -1, 0))), "Viga", jitter=0.01)
mol.criar()

# ================= janelas: moldura + vidro separado =================
def janela(nome, contorno, eixo_y=True, cruz=None, peitoril=None):
    jm = Peca("Janela_" + nome)
    jm.add_bm(varrer(contorno, retangulo(0.14, 0.13), fechado=True, cima=Vector((0, -1, 0)) if eixo_y else Vector((1, 0, 0))), "Viga", jitter=0.008)
    if cruz:
        for a, b in cruz: jm.add_bm(viga(a, b, 0.06, 0.06, 0.012), "Viga")
    if peitoril:
        a, b = peitoril; jm.add_bm(viga(a, b, 0.2, 0.08, 0.02), "Viga", jitter=0.008)
    jm.criar()
def vidro(nome, pts2d, plano, eixo_y=True):
    bm = bmesh.new()
    if eixo_y: vs = [bm.verts.new((x, plano, z)) for x, z in pts2d]
    else: vs = [bm.verts.new((plano, y, z)) for y, z in pts2d]
    f = bm.faces.new(vs); bm.normal_update()
    uvl = bm.loops.layers.uv.verify()
    for l in f.loops: l[uvl].uv = (l.vert.co.x + l.vert.co.y, l.vert.co.z)
    v = Peca("Vidro_" + nome); v.add_bm(bm, "Vidro"); v.criar()
yf = -WY + T * 0.5
# frente: janela arqueada
ct = [Vector((x, -WY - 0.02, z)) for x, z in arco2d(JAN_X, JAN_BASE, JAN_RETO, JAN_L + 0.04, 18)]
janela("Frente", [ct[1]] + ct[2:] + [ct[0]], cruz=[((JAN_X, -WY - 0.02, JAN_BASE), (JAN_X, -WY - 0.02, JAN_RETO + JAN_L / 2)), ((JAN_X - JAN_L / 2, -WY - 0.02, JAN_RETO - 0.05), (JAN_X + JAN_L / 2, -WY - 0.02, JAN_RETO - 0.05))],
       peitoril=((JAN_X - 0.55, -WY - 0.08, JAN_BASE - 0.05), (JAN_X + 0.55, -WY - 0.08, JAN_BASE - 0.05)))
vidro("Frente", arco2d(JAN_X, JAN_BASE, JAN_RETO, JAN_L, 18), yf)
# frente: janela redonda no oitão
janela("Redonda", [Vector((0.42 * math.cos(a), -WY - 0.02, 4.55 + 0.42 * math.sin(a))) for a in [i / 24 * 2 * math.pi for i in range(24)]],
       cruz=[((-0.42, -WY - 0.02, 4.55), (0.42, -WY - 0.02, 4.55)), ((0, -WY - 0.02, 4.13), (0, -WY - 0.02, 4.97))])
vidro("Redonda", circulo2d(0.0, 4.55, 0.42), yf)
# fundo: janela quadrada com cruz
q = [(0.0, 1.55), (0.85, 1.55), (0.85, 2.45), (0.0, 2.45)]
yb2 = WY + 0.02
janela("Fundo", [Vector((x, yb2, z)) for x, z in q], cruz=[((0.425, yb2, 1.55), (0.425, yb2, 2.45)), ((0.0, yb2, 2.0), (0.85, yb2, 2.0))],
       peitoril=((-0.12, yb2 + 0.06, 1.5), (0.97, yb2 + 0.06, 1.5)))
vidro("Fundo", q, WY - T * 0.5)
# lado direito: redonda
xd = WX + 0.02
janela("Direita", [Vector((xd, -0.75 + 0.36 * math.cos(a), 2.05 + 0.36 * math.sin(a))) for a in [i / 24 * 2 * math.pi for i in range(24)]], eixo_y=False,
       cruz=[((xd, -1.11, 2.05), (xd, -0.39, 2.05)), ((xd, -0.75, 1.69), (xd, -0.75, 2.41))])
vidro("Direita", circulo2d(-0.75, 2.05, 0.36), WX - T * 0.5, eixo_y=False)
# lado esquerdo: arqueada com floreira
xe = -WX - 0.02
ce = [Vector((xe, y, z)) for y, z in arco2d(0.35, 1.45, 2.1, 0.76, 18)]
janela("Esquerda", [ce[1]] + ce[2:] + [ce[0]], eixo_y=False, cruz=[((xe, 0.35, 1.45), (xe, 0.35, 2.48))],
       peitoril=((xe - 0.06, -0.15, 1.4), (xe - 0.06, 0.85, 1.4)))
vidro("Esquerda", arco2d(0.35, 1.45, 2.1, 0.72, 18), -WX + T * 0.5, eixo_y=False)

# ================= trapeira no telhado (lado direito) com janela arqueada =================
tra = Peca("Trapeira")
DX0, DX1, DY, DW = 1.0, 2.05, -0.55, 1.05
zb = z_telhado(DX1)
# paredes laterais da trapeira (triângulo/retângulo até o telhado)
for sy in (-1, 1):
    yy = DY + sy * DW / 2
    pts = [(DX1, zb - 0.1), (DX1, 4.55), (DX0, 4.55), (DX0, z_telhado(DX0) - 0.1)]
    bm = poligono_extrudado(pts, 0.1, yy - 0.05)
    tra.add_bm(uv_caixa(bm), "Reboco")
# frente da trapeira (parede com a janela, feita em pedaços em volta do arco)
jb, jr, jl = zb + 0.12, zb + 0.55, 0.5
frente_t = [(DY - DW / 2, zb - 0.1), (DY + DW / 2, zb - 0.1), (DY + DW / 2, 4.55), (DY - DW / 2, 4.55)]
bmf = poligono_extrudado(frente_t, 0.1, 0.0)
for v in bmf.verts: v.co = Vector((DX1 - 0.05 + v.co.y, v.co.x, v.co.z))
bmesh.ops.recalc_face_normals(bmf, faces=bmf.faces)
tf = objeto_bm("Trapeira_Frente", bmf, "Reboco")
c = cortador_x(arco2d(DY, jb, jr, jl), DX1 - 0.2, DX1 + 0.2)
recorta(tf, [c]); bpy.data.objects.remove(c); uv_mundo(tf, centro=Vector((DX0, DY, 4.0)))
# telhadinho arredondado da trapeira
pts = []
for i in range(13):
    a = math.pi * i / 12
    pts.append((DY - (DW / 2 + 0.12) * math.cos(a), 4.5 + 0.42 * math.sin(a)))
for xx0, xx1, mm in ((DX0 - 0.2, DX1 + 0.18, "Telha"),):
    bm = bmesh.new(); uvl = bm.loops.layers.uv.verify()
    A = [bm.verts.new((xx0, y, z)) for y, z in pts]; B = [bm.verts.new((xx1, y, z)) for y, z in pts]
    Ai = [bm.verts.new((xx0, y, z - 0.08)) for y, z in pts]; Bi = [bm.verts.new((xx1, y, z - 0.08)) for y, z in pts]
    acc = 0
    for i in range(len(pts) - 1):
        dl = math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1])
        f = bm.faces.new((A[i], B[i], B[i + 1], A[i + 1]))
        for l, uv in zip(f.loops, [(acc, 0), (acc, 1), (acc + dl, 1), (acc + dl, 0)]): l[uvl].uv = (uv[0] * 1.0, uv[1])
        f = bm.faces.new((Ai[i + 1], Bi[i + 1], Bi[i], Ai[i]))
        for l in f.loops: l[uvl].uv = (l.vert.co.y, l.vert.co.x)
        f = bm.faces.new((A[i], A[i + 1], Ai[i + 1], Ai[i]))
        for l in f.loops: l[uvl].uv = (l.vert.co.y, l.vert.co.z)
        f = bm.faces.new((B[i + 1], B[i], Bi[i], Bi[i + 1]))
        for l in f.loops: l[uvl].uv = (l.vert.co.y, l.vert.co.z)
        acc += dl
    bm.normal_update()
    tra.add_bm(bm, "Telha_Arco", jitter=0.01)
tra.add_bm(varrer([(DX1 + 0.2, DY + (DW / 2 + 0.14) * math.cos(math.pi - math.pi * i / 12), 4.5 + 0.44 * math.sin(math.pi * i / 12)) for i in range(13)], retangulo(0.12, 0.12), cima=Vector((1, 0, 0))), "Viga", jitter=0.01)
tra.criar()
xt = DX1 + 0.02
ct = [Vector((xt, y, z)) for y, z in arco2d(DY, jb, jr, jl + 0.03, 14)]
janela("Trapeira", [ct[1]] + ct[2:] + [ct[0]], eixo_y=False, cruz=[((xt, DY, jb), (xt, DY, jr + jl / 2))])
vidro("Trapeira", arco2d(DY, jb, jr, jl, 14), DX1 - 0.02, eixo_y=False)
# fundo escuro da trapeira (sótão)
bm = uv_caixa(caixa(0.05, DW, 1.2, 0)); mover(bm, Matrix.Translation((DX0 + 0.05, DY, zb + 0.5)))
s = Peca("Trapeira_Fundo"); s.add_bm(bm, "Reboco", cor=(0.35, 0.35, 0.35, 1)); s.criar()

# ================= varanda: telhadinho sobre a porta =================
var = Peca("Varanda")
VX, VY0, VY1, VZ, VR = PORTA_X, -WY - 0.02, -WY - 0.95, PORTA_TOPO + 0.75, 1.0   # centro, da parede até, beiral, cumeeira, meia largura
vang = math.atan2(0.62, VR)
vL = math.hypot(VR, 0.62)
for sx in (-1, 1):
    d = Vector((sx * math.cos(vang), 0, -math.sin(vang)))
    meio = Vector((VX, (VY0 + VY1) / 2, VZ)) + d * (vL / 2)
    bm = uv_caixa(caixa(vL + 0.05, VY0 - VY1, 0.08, 0.015)); var.add_bm(mover(bm, Matrix.Translation(meio) @ Matrix.Rotation(sx * vang, 4, 'Y')), "Tabua")
    for i in range(5):
        s_ = vL - i * 0.22 - 0.34 + 0.02
        bm = caixa(0.34, VY0 - VY1 + 0.08, 0.03, 0.006, 1)
        uvl = bm.loops.layers.uv.verify(); off = random.uniform(0, 2)
        for f in bm.faces:
            for l in f.loops: l[uvl].uv = (l.vert.co.y + off, (l.vert.co.x + 0.17) / 0.34)
        cen = Vector((VX, (VY0 + VY1) / 2, VZ)) + d * (s_ + 0.17) + Vector((sx * math.sin(vang), 0, math.cos(vang))) * 0.07
        M = Matrix.Translation(cen) @ Matrix.Rotation(sx * (vang - 0.06), 4, 'Y')
        if sx < 0: M = M @ Matrix.Scale(-1, 4, Vector((1, 0, 0)))
        mover(bm, M)
        if sx < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
        var.add_bm(bm, "Telha", jitter=0.008)
    # guarda-pó curvo e mão-francesa
    a = Vector((VX + sx * (VR + 0.1), VY1 - 0.03, VZ - (VR + 0.1) * math.tan(vang) - 0.04)); b = Vector((VX - sx * 0.2, VY1 - 0.03, VZ + 0.2 * math.tan(vang) + 0.1))
    var.add_bm(varrer(curva(a, b, 0.06, 8), retangulo(0.1, 0.18)), "Viga", jitter=0.01)
    pts = [Vector((VX + sx * 0.78, -WY - 0.02, PORTA_TOPO - 0.35 + 0.0)), Vector((VX + sx * 0.8, -WY - 0.45, PORTA_TOPO + 0.05)), Vector((VX + sx * 0.82, VY1 + 0.15, VZ - 0.78 * math.tan(vang) - 0.08))]
    var.add_bm(varrer(curva(pts[0], pts[2], 0.12, 9, Vector((0, 0.5, -1)).normalized()), retangulo(0.1, 0.1)), "Viga", jitter=0.01)
var.criar()

# ================= degraus de rodelas de tronco =================
# topo de cada degrau (z) e posição; as rodelas descem bem para dentro do chão, então nunca ficam no ar
DEGRAUS = [(-0.22, -0.98, 0.62 * 0.8, -0.04), (0.24, -1.02, 0.62 * 0.8, -0.04), (0.0, -0.72, 0.5, 0.2), (0.0, -0.5, 0.42, 0.42)]
deg = Peca("Degraus")
for k_, (ox, dy, r, topo) in enumerate(DEGRAUS):
    alt = topo + 0.9
    bm = cilindro(r, alt, 18)
    mover(bm, Matrix.Translation((PORTA_X + ox + random.uniform(-0.04, 0.04), -WY + dy, topo - alt / 2)) @ Matrix.Rotation(random.uniform(0, 6), 4, 'Z') @ Matrix.Rotation(random.uniform(-0.03, 0.03), 4, 'X'))
    deg.add_bm(bm, "Aneis", cor=lambda f: (1, 1, 1, 1) if f.normal.z > 0.7 else (0, 0, 0, 1), jitter=0.01, semente=k_)
deg.criar()

# ================= floreiras e flores =================
def floreira(nome, a, b, normal_fora):
    a, b = Vector(a), Vector(b); fl = Peca("Floreira_" + nome)
    fl.add_bm(viga(a, b, 0.24, 0.2, 0.02), "Tabua", jitter=0.01)
    for t_ in (0.2, 0.8):
        p = a.lerp(b, t_) + Vector((0, 0, -0.18))
        fl.add_bm(viga(p, p - normal_fora * 0.0 + Vector((0, 0, -0.01)) + normal_fora * 0.2, 0.05, 0.06, 0.01), "Viga")
    fl.criar()
    flo = Peca("Flores_" + nome)
    cores = [(0.92, 0.15, 0.12), (0.98, 0.78, 0.12), (0.35, 0.4, 0.95), (0.98, 0.97, 0.94), (0.95, 0.35, 0.65), (0.7, 0.35, 0.9)]
    L = (b - a).length
    for i in range(int(L / 0.07)):
        p = a.lerp(b, random.uniform(0.05, 0.95)) + Vector((0, 0, 0.1)) + normal_fora * random.uniform(-0.06, 0.06)
        h = random.uniform(0.08, 0.26)
        top = p + Vector((random.uniform(-0.05, 0.05), random.uniform(-0.05, 0.05), h)) + normal_fora * random.uniform(0, 0.08)
        flo.add_bm(varrer([p, top], redondo(0.008, 4), tampas=False), "Flor", cor=(0.25, 0.55, 0.22, 1))
        if random.random() < 0.65:
            # florzinha: 5 pétalas em volta de um miolo amarelo
            c = random.choice(cores)
            for pe in range(5):
                bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
                a_ = pe / 5 * 2 * math.pi
                for v in bm.verts: v.co = Vector((v.co.x * 0.03 + 0.03, v.co.y * 0.018, v.co.z * 0.008))
                mover(bm, Matrix.Translation(top) @ Matrix.Rotation(random.uniform(-0.4, 0.4), 4, 'X') @ Matrix.Rotation(a_, 4, 'Z'))
                flo.add_bm(uv_caixa(bm), "Flor", cor=c + (1,))
            bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.016)
            c = (0.98, 0.75, 0.15)
            mover(bm, Matrix.Translation(top) @ Matrix.Rotation(random.uniform(-0.4, 0.4), 4, 'X'))
            flo.add_bm(uv_caixa(bm), "Flor", cor=c + (1,))
        else:
            bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
            for v in bm.verts: v.co = Vector((v.co.x * 0.06, v.co.y * 0.02, v.co.z * 0.035))
            mover(bm, Matrix.Translation(top - Vector((0, 0, 0.04))) @ Matrix.Rotation(random.uniform(0, 6), 4, 'Z'))
            flo.add_bm(uv_caixa(bm), "Flor", cor=(0.3, 0.6, 0.25, 1))
    flo.criar()
floreira("Frente", (JAN_X - 0.48, -WY - 0.18, JAN_BASE - 0.22), (JAN_X + 0.48, -WY - 0.18, JAN_BASE - 0.22), Vector((0, -1, 0)))
floreira("Esquerda", (-WX - 0.18, -0.15, 1.23), (-WX - 0.18, 0.85, 1.23), Vector((-1, 0, 0)))

# ================= lenheiro (lado direito, atrás) =================
len_ = Peca("Lenheiro")
LX0, LX1, LY0, LY1 = WX + 0.05, WX + 0.95, 0.45, 1.85
for yy in (LY0, LY1):
    len_.add_bm(viga((LX1, yy, -0.9), (LX1, yy, 1.45), 0.12, 0.12), "Viga", jitter=0.01)
bm = uv_caixa(caixa(1.15, LY1 - LY0 + 0.4, 0.07, 0.015))
mover(bm, Matrix.Translation(((LX0 + LX1) / 2 + 0.05, (LY0 + LY1) / 2, 1.62)) @ Matrix.Rotation(-0.42, 4, 'Y'))
len_.add_bm(bm, "Tabua")
for yy in (LY0 - 0.02, LY1 + 0.02):
    for zz in (0.25, 0.6, 0.95):
        len_.add_bm(viga((LX0, yy, zz), (LX1 + 0.05, yy, zz), 0.03, 0.18, 0.01), "Tabua", jitter=0.008)
len_.add_bm(viga((LX0, LY0 - 0.1, 0.02), (LX1, LY0 - 0.1, 0.02), 0.1, 0.06), "Viga")
len_.criar()
lenha = Peca("Lenha")
for fila in range(5):
    for i in range(6):
        r = random.uniform(0.09, 0.12)
        p = Vector((LX0 + 0.1 + i * 0.135 + (0.06 if fila % 2 else 0), (LY0 + LY1) / 2 + random.uniform(-0.05, 0.05), 0.15 + fila * 0.2))
        if p.x > LX1 - 0.05: continue
        bm = cilindro(r, LY1 - LY0 - random.uniform(0.05, 0.2), 9)
        mover(bm, Matrix.Translation(p) @ Matrix.Rotation(math.pi / 2, 4, 'X') @ Matrix.Rotation(random.uniform(0, 6), 4, 'Z'))
        lenha.add_bm(bm, "Aneis", cor=lambda f: (1, 1, 1, 1) if abs(f.normal.y) > 0.7 else (0, 0, 0, 1), jitter=0.008)
lenha.criar()
# toras soltas no chão (objeto próprio: no jogo assenta no terreno). Duas deitadas lado a lado e uma por cima
solta = Peca("Lenha_Solta", origem=(LX1 + 0.45, LY0 - 0.2, 0.0))
for (dx, dy, z_, giro) in ((0.0, -0.12, 0.1, 0.25), (0.05, 0.12, 0.1, 0.3), (0.03, 0.0, 0.28, 0.27)):
    bm = cilindro(0.1, 0.6, 10)
    mover(bm, Matrix.Translation((LX1 + 0.45 + dx, LY0 - 0.2 + dy, z_)) @ Matrix.Rotation(giro, 4, 'Z') @ Matrix.Rotation(math.pi / 2, 4, 'Y'))
    solta.add_bm(bm, "Aneis", cor=lambda f: (1, 1, 1, 1) if abs(f.normal.dot(Vector((math.cos(0.27), math.sin(0.27), 0)))) > 0.7 else (0, 0, 0, 1), jitter=0.006)
solta.criar()

# ================= calha, cano e barril (fundo, lado esquerdo) =================
# a calha fica logo embaixo da beirada esquerda, com caimento para o fundo e tampas nas pontas; a água sai
# por um bocal no fundo da calha, desce pelo cano (preso no esteio do canto) e cai na boca do barril.
cal = Peca("Calha")
xg = -(BEIRAL_X - 0.04)
z_beira = z_telhado(BEIRAL_X) + 0.02           # pé das telhas
Y0C, Y1C = -WY - BEIRAL_Y + 0.02, WY + BEIRAL_Y - 0.02
zg0, zg1 = z_beira - 0.06, z_beira - 0.16       # caimento: mais alta na frente, mais baixa no fundo
R_C, E_C = 0.085, 0.012
perfil_u = [(R_C * math.cos(a), R_C * math.sin(a)) for a in [math.pi + math.pi * i / 10 for i in range(11)]] + \
           [((R_C - E_C) * math.cos(a), (R_C - E_C) * math.sin(a)) for a in [2 * math.pi - math.pi * i / 10 for i in range(11)]]
cal.add_bm(varrer([(xg, Y0C, zg0), (xg, Y1C, zg1)], perfil_u, cima=Vector((0, 0, 1))), "Calha")
for yy, zz in ((Y0C, zg0), (Y1C, zg1)):   # tampas das pontas (meio disco)
    bm = bmesh.new(); uvl = bm.loops.layers.uv.verify()
    vs = [bm.verts.new((xg + R_C * math.cos(a), yy, zz + R_C * math.sin(a))) for a in [math.pi + math.pi * i / 10 for i in range(11)]]
    f = bm.faces.new(vs); bm.normal_update()
    cal.add_bm(uv_caixa(bm), "Calha")
for yy in (-2.2, -0.9, 0.4, 1.7):   # ganchos presos na beirada
    zz = zg0 + (zg1 - zg0) * (yy - Y0C) / (Y1C - Y0C)
    pts = [(xg + 0.1, yy, z_beira - 0.01)] + [(xg + R_C * 1.12 * math.cos(a), yy, zz + R_C * 1.12 * math.sin(a)) for a in [math.pi * 0.0 - math.pi * i / 8 for i in range(9)]]
    cal.add_bm(varrer(pts, retangulo(0.03, 0.008), cima=Vector((0, 1, 0))), "Ferro")
# bocal no fundo da calha e cano: desce, faz curva para encostar no esteio, desce, e sai por cima do barril
YC = Y1C - 0.1
zc = zg0 + (zg1 - zg0) * (YC - Y0C) / (Y1C - Y0C)
BX, BY = xg - 0.22, WY + 0.62                      # barril logo atrás da quina, embaixo da saída da calha
# cano: desce reto do bocal e, perto do barril, faz uma curva suave até a boca dele
def curva45(a_, b_, c_, n=5):
    a_, b_, c_ = Vector(a_), Vector(b_), Vector(c_)
    return [(a_ * (1 - t) ** 2 + b_ * 2 * t * (1 - t) + c_ * t * t) for t in [i / (n - 1) for i in range(n)]]
cano = [(xg, YC, zc - 0.04)] + curva45((xg, YC, 1.75), (xg, YC, 1.45), (BX, BY - 0.05, 1.27)) + [(BX, BY, 1.12)]
cal.add_bm(varrer(cano, redondo(0.048, 12)), "Calha")
cal.add_bm(mover(cilindro(0.062, 0.06, 12), Matrix.Translation((xg, YC, zc - 0.06))), "Calha")   # anel do bocal
for zz in (2.15, 1.65):   # braçadeiras do cano presas no esteio do canto
    pts = [(-WX - 0.12, WY + 0.12, zz), (xg + 0.045, YC - 0.035, zz)]
    cal.add_bm(varrer(pts, retangulo(0.035, 0.012)), "Ferro")
    cal.add_bm(varrer([(xg + 0.056 * math.cos(a), YC + 0.056 * math.sin(a), zz) for a in [i / 12 * 2 * math.pi for i in range(12)]], retangulo(0.03, 0.01), fechado=True), "Ferro")
cal.criar()
# barril oco (aduelas por fora e por dentro, borda em cima, fundo), com água quase na boca; origem no pé
bar = Peca("Barril", origem=(BX, BY, 0.0))
pf = [(0.0, 0.33), (0.25, 0.37), (0.5, 0.39), (0.75, 0.37), (1.0, 0.33)]
H = 0.95; NSEG = 20; ESP = 0.03
bm = bmesh.new(); uvl = bm.loops.layers.uv.verify()
fora = [[bm.verts.new((BX + rr * math.cos(2 * math.pi * i / NSEG), BY + rr * math.sin(2 * math.pi * i / NSEG), zz * H)) for i in range(NSEG)] for zz, rr in pf]
dentro_ = [[bm.verts.new((BX + (rr - ESP) * math.cos(2 * math.pi * i / NSEG), BY + (rr - ESP) * math.sin(2 * math.pi * i / NSEG), max(zz * H, 0.06))) for i in range(NSEG)] for zz, rr in pf]
def quad(a_, b_, c_, d_, uvs):
    f = bm.faces.new((a_, b_, c_, d_))
    for l, uv in zip(f.loops, uvs): l[uvl].uv = uv
for j in range(len(pf) - 1):
    for i in range(NSEG):
        i2 = (i + 1) % NSEG; u0 = i / NSEG * 2.3; u1 = (i + 1) / NSEG * 2.3; v0 = pf[j][0] * H; v1 = pf[j + 1][0] * H
        quad(fora[j][i], fora[j][i2], fora[j + 1][i2], fora[j + 1][i], [(v0, u0), (v0, u1), (v1, u1), (v1, u0)])
        quad(dentro_[j][i2], dentro_[j][i], dentro_[j + 1][i], dentro_[j + 1][i2], [(v0, u1), (v0, u0), (v1, u0), (v1, u1)])
for i in range(NSEG):   # borda de cima
    i2 = (i + 1) % NSEG
    quad(fora[-1][i], fora[-1][i2], dentro_[-1][i2], dentro_[-1][i], [(0, i / NSEG * 2.3), (0, (i + 1) / NSEG * 2.3), (0.03, (i + 1) / NSEG * 2.3), (0.03, i / NSEG * 2.3)])
fundo_f = bm.faces.new(list(reversed(fora[0])))                      # fundo por fora
for l in fundo_f.loops: l[uvl].uv = (l.vert.co.x, l.vert.co.y)
fundo_d = bm.faces.new([bm.verts.new((v.co.x, v.co.y, 0.06)) for v in dentro_[0]])   # fundo por dentro
for l in fundo_d.loops: l[uvl].uv = (l.vert.co.x, l.vert.co.y)
bm.normal_update()
bar.add_bm(bm, "Tabua")
for zz, rr in ((0.1, 0.36), (0.5, 0.395), (0.9, 0.36)):
    bar.add_bm(varrer([(BX + (rr + 0.006) * math.cos(a), BY + (rr + 0.006) * math.sin(a), zz * H) for a in [i / 24 * 2 * math.pi for i in range(24)]], retangulo(0.06, 0.016), fechado=True), "Ferro")
bm = bmesh.new(); bmesh.ops.create_circle(bm, cap_ends=True, segments=NSEG, radius=0.345)
mover(bm, Matrix.Translation((BX, BY, H - 0.1))); bar.add_bm(uv_caixa(bm), "Agua")
bar.criar()

# ================= interior =================
dentro = Peca("Interior")
bm = uv_caixa(caixa(2 * (WX - T) + 0.02, 2 * (WY - T) + 0.02, 0.1, 0.0)); mover(bm, Matrix.Translation((0, 0, ZP - 0.05)))
dentro.add_bm(bm, "Piso")
# mesa redonda com banquinhos
bm = cilindro(0.5, 0.07, 20); mover(bm, Matrix.Translation((-0.75, -0.6, ZP + 0.78))); dentro.add_bm(bm, "Tabua")
bm = cilindro(0.08, 0.75, 8); mover(bm, Matrix.Translation((-0.75, -0.6, ZP + 0.38))); dentro.add_bm(bm, "Viga")
bm = cilindro(0.3, 0.05, 12); mover(bm, Matrix.Translation((-0.75, -0.6, ZP + 0.025))); dentro.add_bm(bm, "Viga")
for ang_ in (0.3, 2.6):
    p = Vector((-0.75 + 0.78 * math.cos(ang_), -0.6 + 0.78 * math.sin(ang_), ZP))
    bm = cilindro(0.2, 0.06, 12); mover(bm, Matrix.Translation(p + Vector((0, 0, 0.45)))); dentro.add_bm(bm, "Tabua")
    for k_ in range(3):
        q_ = p + Vector((0.13 * math.cos(k_ * 2.1), 0.13 * math.sin(k_ * 2.1), 0.22))
        dentro.add_bm(mover(cilindro(0.025, 0.45, 6), Matrix.Translation(q_)), "Viga")
# prateleira com potes
dentro.add_bm(mover(uv_caixa(caixa(1.2, 0.28, 0.05, 0.01)), Matrix.Translation((0.6, WY - T - 0.15, ZP + 1.4))), "Tabua")
for k_ in (0.1, 1.1):
    dentro.add_bm(mover(uv_caixa(caixa(0.05, 0.22, 0.18, 0.01)), Matrix.Translation((k_, WY - T - 0.13, ZP + 1.3))), "Viga")
for k_ in range(4):
    bm = cilindro(random.uniform(0.07, 0.1), random.uniform(0.15, 0.26), 12, r2=0.05)
    mover(bm, Matrix.Translation((0.15 + k_ * 0.28, WY - T - 0.15, ZP + 1.52)))
    dentro.add_bm(bm, "Barro")
dentro.criar()
# tapete trançado redondo
tap = Peca("Tapete")
tap.add_bm(mover(cilindro(0.85, 0.02, 40), Matrix.Translation((-0.6, -0.5, ZP + 0.012))), "Tapete")
tap.criar()
# cama: estrutura de tábuas com cabeceira, colchão de linho, colcha de retalhos e travesseiro
CBX, CBY = -WX + T + 0.56, WY - T - 1.02
cama = Peca("Cama")
cama.add_bm(mover(uv_caixa(caixa(1.04, 1.94, 0.22, 0.03)), Matrix.Translation((CBX, CBY, ZP + 0.24))), "Tabua")
for sx_ in (-1, 1):
    for sy_ in (-1, 1):
        cama.add_bm(mover(uv_caixa(caixa(0.1, 0.1, 0.36, 0.02)), Matrix.Translation((CBX + sx_ * 0.47, CBY + sy_ * 0.92, ZP + 0.18))), "Viga")
for k_ in range(5):   # cabeceira de tábuas com o topo arredondado
    yk = CBX - 0.42 + k_ * 0.21
    hk = 0.75 + 0.12 * math.sin(math.pi * (k_ + 0.5) / 5)
    cama.add_bm(mover(uv_caixa(caixa(0.2, 0.05, hk, 0.02)), Matrix.Translation((yk, CBY + 0.96, ZP + 0.12 + hk / 2)) @ Matrix.Rotation(math.pi / 2, 4, 'Z') @ Matrix.Rotation(math.pi / 2, 4, 'Z')), "Tabua")
cama.add_bm(mover(uv_caixa(caixa(1.04, 0.1, 0.08, 0.02)), Matrix.Translation((CBX, CBY + 0.96, ZP + 0.98))), "Viga")
cama.criar()
colchao = Peca("Colchao")
colchao.add_bm(mover(uv_caixa(caixa(0.96, 1.86, 0.2, 0.08, 3)), Matrix.Translation((CBX, CBY, ZP + 0.45))), "Linho")
colchao.add_bm(mover(uv_caixa(caixa(0.7, 0.36, 0.14, 0.07, 3)), Matrix.Translation((CBX, CBY + 0.68, ZP + 0.6)) @ Matrix.Rotation(0.06, 4, 'X')), "Linho")
colchao.criar()
colcha = Peca("Colcha")
bm = uv_caixa(caixa(1.06, 1.3, 0.26, 0.05, 3)); mover(bm, Matrix.Translation((CBX, CBY - 0.3, ZP + 0.47)))
colcha.add_bm(bm, "Colcha", jitter=0.012)
bm = uv_caixa(caixa(1.07, 0.16, 0.27, 0.06, 3)); mover(bm, Matrix.Translation((CBX, CBY + 0.33, ZP + 0.49)) @ Matrix.Rotation(-0.25, 4, 'X'))   # dobra da colcha
colcha.add_bm(bm, "Colcha", jitter=0.01)
colcha.criar()

# ================= lareira de pedra (parede da direita, embaixo da chaminé) =================
XF = WX - T                      # face de dentro da parede
LY0F, LY1F = CH_Y - 0.9, CH_Y + 0.9
lar = Peca("Lareira")
# núcleo (pedra rebocada que as pedras cobrem): pés, coifa até o telhado e fundo da fornalha
def bloco_xz(pts_xz, y0, y1, cor=(0.55, 0.55, 0.55, 1)):
    bm = poligono_extrudado(pts_xz, y1 - y0, y0); lar.add_bm(uv_caixa(bm), "Pedra", cor=cor)
for ya, yb in ((LY0F, LY0F + 0.36), (LY1F - 0.36, LY1F)):
    bloco_xz([(XF - 0.62, ZP), (XF, ZP), (XF, ZP + 1.32), (XF - 0.62, ZP + 1.32)], ya, yb)
bloco_xz([(XF - 0.08, ZP), (XF, ZP), (XF, ZP + 1.35), (XF - 0.08, ZP + 1.35)], LY0F, LY1F, cor=(0.25, 0.22, 0.2, 1))   # fundo com fuligem
XC = XF - 0.5
bloco_xz([(XC, ZP + 1.55), (XF, ZP + 1.55), (XF, z_telhado(XF) - 0.07), (XC, z_telhado(XC) - 0.07)], CH_Y - 0.5, CH_Y + 0.5)
bloco_xz([(XF - 0.66, ZP + 1.33), (XF, ZP + 1.33), (XF, ZP + 1.55), (XC, ZP + 1.55)], LY0F + 0.05, LY1F - 0.05)
# pedras por fora: frente dos pés, lados dos pés, dentro da boca, coifa (frente e lados)
def lado(p0, d, n):
    p0, d, n = Vector(p0), Vector(d), Vector(n)
    return lambda t: (p0 + d * t, n)
muro_pedras(lar, lado((XF - 0.62, LY0F, 0), (0, 1, 0), (-1, 0, 0)), 0.36, ZP + 0.02, ZP + 1.3, 31, escala=0.7)
muro_pedras(lar, lado((XF - 0.62, LY1F - 0.36, 0), (0, 1, 0), (-1, 0, 0)), 0.36, ZP + 0.02, ZP + 1.3, 32, escala=0.7)
muro_pedras(lar, lado((XF - 0.62, LY0F, 0), (1, 0, 0), (0, -1, 0)), 0.62, ZP + 0.02, ZP + 1.3, 33, escala=0.7)
muro_pedras(lar, lado((XF - 0.62, LY1F, 0), (1, 0, 0), (0, 1, 0)), 0.62, ZP + 0.02, ZP + 1.3, 34, escala=0.7)
muro_pedras(lar, lado((XF - 0.62, LY0F + 0.36, 0), (1, 0, 0), (0, 1, 0)), 0.55, ZP + 0.02, ZP + 1.3, 35, escala=0.6, prof=-0.02)
muro_pedras(lar, lado((XF - 0.62, LY1F - 0.36, 0), (1, 0, 0), (0, -1, 0)), 0.55, ZP + 0.02, ZP + 1.3, 36, escala=0.6, prof=-0.02)
abaixo_telhado = lambda f: (lambda t, z: z > z_telhado(f(t)) - 0.22)
muro_pedras(lar, lado((XC, CH_Y - 0.5, 0), (0, 1, 0), (-1, 0, 0)), 1.0, ZP + 1.55, z_telhado(XC) - 0.12, 37, escala=0.75)
muro_pedras(lar, lado((XC, CH_Y - 0.5, 0), (1, 0, 0), (0, -1, 0)), 0.5, ZP + 1.55, z_telhado(XC), 38, escala=0.7, pular=abaixo_telhado(lambda t: XC + t))
muro_pedras(lar, lado((XC, CH_Y + 0.5, 0), (1, 0, 0), (0, 1, 0)), 0.5, ZP + 1.55, z_telhado(XC), 39, escala=0.7, pular=abaixo_telhado(lambda t: XC + t))
# soleira de pedras lisas na frente
for k_ in range(9):
    r = random.uniform(0.16, 0.24)
    p = Vector((XF - 0.75 - random.uniform(0, 0.45), CH_Y + random.uniform(-0.85, 0.85), ZP + 0.02))
    bm = pedra(r, 60 + k_, 0.25, 2, 1.2, 2); mover(bm, Matrix.Translation(p) @ Matrix.Rotation(random.uniform(0, 6), 4, 'Z'))
    lar.add_bm(bm, "Pedra", cor=(0.8, 0.78, 0.76, 1))
# consolo de madeira em cima da boca
lar.add_bm(viga((XF - 0.68, LY0F - 0.12, ZP + 1.44), (XF - 0.68, LY1F + 0.12, ZP + 1.44), 0.2, 0.24, 0.03), "Viga", jitter=0.012)
lar.add_bm(viga((XF - 0.6, LY0F - 0.1, ZP + 1.6), (XF - 0.6, LY1F + 0.1, ZP + 1.6), 0.34, 0.06, 0.02), "Tabua")
lar.criar()
# coisas em cima do consolo: potinhos e uma chaleira de ferro
enf = Peca("Lareira_Enfeites")
for k_, dy in enumerate((-0.7, -0.45, 0.55, 0.75)):
    bm = cilindro(random.uniform(0.05, 0.07), random.uniform(0.12, 0.2), 10, r2=0.04); mover(bm, Matrix.Translation((XF - 0.6, CH_Y + dy, ZP + 1.72)))
    enf.add_bm(bm, "Barro")
enf.criar()
# lenha cruzada, brasas e fogo
YM = CH_Y
lenhal = Peca("Lenha_Lareira")
for k_, (giro, dz, dx) in enumerate(((0.5, 0.07, 0.0), (-0.5, 0.07, 0.05), (0.05, 0.19, 0.02), (1.25, 0.12, -0.05))):
    bm = cilindro(0.065, 0.62, 9); mover(bm, Matrix.Translation((XF - 0.32 + dx, YM, ZP + dz)) @ Matrix.Rotation(giro, 4, 'Z') @ Matrix.Rotation(math.pi / 2, 4, 'X') @ Matrix.Rotation(0.12, 4, 'Y'))
    lenhal.add_bm(bm, "Aneis", cor=lambda f: (0, 0, 0, 1), jitter=0.008)
for k_ in range(2):   # pés de ferro (cães de lareira)
    lenhal.add_bm(viga((XF - 0.55, YM + (k_ - 0.5) * 0.5, ZP + 0.02), (XF - 0.1, YM + (k_ - 0.5) * 0.5, ZP + 0.02), 0.04, 0.05, 0.01), "Ferro")
    lenhal.add_bm(mover(cilindro(0.025, 0.22, 8), Matrix.Translation((XF - 0.55, YM + (k_ - 0.5) * 0.5, ZP + 0.12))), "Ferro")
lenhal.criar()
bras = Peca("Brasas")
for k_ in range(26):
    r = random.uniform(0.03, 0.065)
    p = Vector((XF - 0.32 + random.uniform(-0.2, 0.2), YM + random.uniform(-0.35, 0.35), ZP + 0.02))
    bm = pedra(r, 200 + k_, 0.8, 1, 1.0, 1); mover(bm, Matrix.Translation(p))
    bras.add_bm(bm, "Brasa", cor=(random.uniform(0.3, 1.0),) * 3 + (1,))
bras.criar()
fogo = Peca("Fogo")
def chama(p, alt, larg, giro):
    # três cartões cruzados; UV.x = largura (0..1), v (Blender) = 1 - altura -> no Godot UV.y = altura
    for k_ in range(3):
        a_ = giro + k_ * math.pi / 3
        d = Vector((math.cos(a_), math.sin(a_), 0)) * larg / 2
        bm = bmesh.new(); uvl = bm.loops.layers.uv.verify()
        vs = [bm.verts.new(p - d), bm.verts.new(p + d), bm.verts.new(p + d + Vector((0, 0, alt))), bm.verts.new(p - d + Vector((0, 0, alt)))]
        f = bm.faces.new(vs)
        for l, uv in zip(f.loops, [(0, 1), (1, 1), (1, 0), (0, 0)]): l[uvl].uv = uv
        bm.normal_update(); fogo.add_bm(bm, "Fogo", cor=(random.random(), 0, 0, 1))
chama(Vector((XF - 0.32, YM, ZP + 0.1)), 0.75, 0.42, 0.2)
for k_ in range(6):
    chama(Vector((XF - 0.32 + random.uniform(-0.12, 0.12), YM + random.uniform(-0.25, 0.25), ZP + 0.08)), random.uniform(0.32, 0.55), random.uniform(0.18, 0.28), random.uniform(0, 3))
fogo.criar()
vela = Peca("Vela")
vela.add_bm(mover(cilindro(0.035, 0.16, 10), Matrix.Translation((-0.65, -0.55, ZP + 0.9))), "Linho")
vela.add_bm(mover(cilindro(0.06, 0.02, 12), Matrix.Translation((-0.65, -0.55, ZP + 0.825))), "Barro")
vela.criar()
chv = Peca("Vela_Chama")
fogo_bk = fogo; fogo = chv
chama(Vector((-0.65, -0.55, ZP + 0.975)), 0.08, 0.035, 0.0)
fogo = fogo_bk
chv.criar()
for nome, p in (("Luz_Lareira", (XF - 0.75, CH_Y, ZP + 0.55)), ("Luz_Vela", (-0.65, -0.55, ZP + 1.12)), ("Faiscas", (XF - 0.32, CH_Y, ZP + 0.35))):
    e = bpy.data.objects.new(nome, None); e.location = p; bpy.context.scene.collection.objects.link(e)

# ================= musgo (tufos em cima do telhado, cumeeira, varanda e pedras) =================
mus = Peca("Musgo")
def tufo_musgo(p, nrm, raio, sem):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3 if raio > 0.16 else 2, radius=1.0)
    off = Vector((sem, sem * 1.3, sem * 0.7)); alonga = random.uniform(0.7, 1.4)
    for v in bm.verts:
        d = v.co.normalized()
        # almofadinha fofa: vários calombos pequenos por cima, base achatada encostada no telhado
        k_ = 1 + 0.3 * noise.noise(d * 2.0 + off) + 0.18 * noise.noise(d * 6 + off) + 0.08 * noise.noise(d * 14 + off)
        v.co = Vector((d.x * raio * k_, d.y * raio * k_ * alonga, max(d.z, -0.1) * raio * (0.55 if raio > 0.12 else 0.4) * k_))
    q = Vector((0, 0, 1)).rotation_difference(nrm)
    mover(bm, Matrix.Translation(p) @ q.to_matrix().to_4x4())
    mus.add_bm(uv_caixa(bm), "Musgo")
for i in range(11):
    sx = random.choice((-1, 1)); s_ = random.uniform(0.2, L_inc - 0.3)
    if random.random() < 0.35: s_ = random.uniform(0.05, 0.6)           # mais musgo perto da cumeeira
    y = random.uniform(-WY - BEIRAL_Y + 0.2, WY + BEIRAL_Y - 0.2)
    if CH_X - 0.6 < sx * s_ * math.cos(ang) < CH_X + 0.6 and abs(y - CH_Y) < 0.6: continue
    nrm = Vector((sx * math.sin(ang), 0, math.cos(ang)))
    p = Vector((0, y, RIDGE)) + Vector((sx * math.cos(ang), 0, -math.sin(ang))) * s_ + nrm * 0.1
    tufo_musgo(p, nrm, random.uniform(0.12, 0.26), i * 2.1)
for i in range(9):
    tufo_musgo(Vector((random.uniform(-0.1, 0.1), random.uniform(-WY - 0.5, WY + 0.5), RIDGE + 0.2)), Vector((0, 0, 1)), random.uniform(0.12, 0.24), 100 + i)
for sx in (-1, 1):
    tufo_musgo(Vector((VX + sx * 0.3, (VY0 + VY1) / 2, VZ - 0.15)), Vector((sx * math.sin(vang), 0, math.cos(vang))), 0.3, 200 + sx)
tufo_musgo(Vector((VX, (VY0 + VY1) / 2, VZ + 0.05)), Vector((0, 0, 1)), 0.22, 210)
for i in range(34):   # nas pedras do alicerce: tufos rasteiros, mais no fundo e no lado esquerdo (sombra)
    t_ = random.uniform(0, per)
    p, n = contorno(t_)
    if n.y < -0.5 and abs(p.x - PORTA_X) < 1.0: continue
    if (n.y < -0.5 or n.x > 0.5) and random.random() < 0.45: continue
    z_ = random.choice((0.56, 0.56, 0.5, 0.38, 0.25))
    nrm = (n * (1.0 if z_ < 0.45 else 0.4) + Vector((0, 0, 1.0 if z_ >= 0.45 else 0.5))).normalized()
    tufo_musgo(p + n * (0.2 if z_ < 0.45 else 0.08) + Vector((0, 0, z_)), nrm, random.uniform(0.04, 0.08) if z_ < 0.45 else random.uniform(0.06, 0.12), 300 + i)
mus.criar()

# ================= exporta =================
for o in bpy.data.objects:
    if o.name.startswith("_"): bpy.data.objects.remove(o)
# polígonos de muitos lados viram triângulos (para o mapa normal funcionar)
for o in bpy.data.objects:
    if o.type != 'MESH': continue
    bm = bmesh.new(); bm.from_mesh(o.data)
    ng = [f for f in bm.faces if len(f.verts) > 4]
    if ng: bmesh.ops.triangulate(bm, faces=ng, quad_method='BEAUTY', ngon_method='EAR_CLIP')
    bm.to_mesh(o.data); bm.free()
bpy.ops.wm.save_as_mainfile(filepath=SAIDA.replace(".glb", ".blend").replace("assets/casa", "arte/casa"))
bpy.ops.export_scene.gltf(filepath=SAIDA, export_format='GLB', export_apply=True, export_yup=True, export_normals=True,
    export_texcoords=True, export_tangents=True, export_vertex_color='ACTIVE', export_all_vertex_colors=True,
    export_materials='EXPORT', export_animations=False, export_extras=False)
print("objetos:", sorted(o.name for o in bpy.data.objects))
print("exportado")
