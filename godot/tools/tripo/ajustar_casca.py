# Ajusta a casca do Tripo às medidas do jogo, sem booleanas (a malha do Tripo não é fechada):
#  - gira para a porta ficar no ângulo DA e escala (o oco do Tripo casa com o raio interno RW)
#  - apaga as faces internas do oco (o interior do jogo fica intacto e faz esse papel)
#  - abre o vão da porta apagando as faces dentro do arco e põe um túnel de madeira (material CorteInterno)
# Blender: Z para cima. glTF/jogo: (gx, gy, gz) = (bx, bz, -by); ângulo do jogo a: bx = r sin a, by = -r cos a.
import bpy, bmesh, sys, math, json, numpy as np, mathutils
from mathutils.bvhtree import BVHTree
src, out, info = sys.argv[1], sys.argv[2], sys.argv[3]
SX, SZ, OZ, DOOR_TRIPO = map(float, sys.argv[4:8])
DOOR_R_OUT = float(sys.argv[8])       # raio até onde o túnel da porta vai (face da folha do Tripo)
RW, DA = 5.6, 333.75
HW_ = 2.62 / 2
archH = lambda u: 1.72 + 0.78 * math.sqrt(max(0.0, 1 - u * u))
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
o = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
bpy.context.view_layer.objects.active = o; o.select_set(True); _mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = _mw
gdir = lambda a: mathutils.Vector((math.sin(math.radians(a)), -math.cos(math.radians(a)), 0))
# ângulo do Blender da porta alvo
door_b = math.degrees(math.atan2(gdir(DA).y, gdir(DA).x))
o.location = (-float(sys.argv[9]), -float(sys.argv[10]), 0); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
o.rotation_mode = 'XYZ'; o.rotation_euler = (0, 0, math.radians(door_b - DOOR_TRIPO))
o.scale = (SX, SX, SZ); o.location = (0, 0, OZ)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
o.name = 'TroncoTripo'
mat_cut = bpy.data.materials.new('CorteInterno'); o.data.materials.append(mat_cut); CUT = len(o.data.materials) - 1

dv = gdir(DA); side = mathutils.Vector((-dv.y, dv.x, 0))
def in_arch(p, margin=0.0):
    t = p.dot(dv); x = p.dot(side); y = p.z
    if t < 3.5 or t > DOOR_R_OUT + 3.0: return False
    u = x / (HW_ + margin)
    return abs(u) < 1 and y < archH(u) + margin and y > -1.5

bm = bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table()
from mathutils.bvhtree import BVHTree as _B
_t = _B.FromBMesh(bm)
def _ro(a, y):
    d = gdir(a); loc, *_ = _t.ray_cast(d * 40 + mathutils.Vector((0, 0, y)), -d, 60)
    return loc.xy.length if loc else None
_s = [x for x in [_ro(DA + da, y) for da in (-6, -3, 0, 3, 6) for y in (0.8, 1.4, 2.0, 2.6)] if x]
print('frente no vão:', [round(x, 2) for x in _s])
DOOR_R_OUT = float(np.median(_s)) if DOOR_R_OUT <= 0 else DOOR_R_OUT
print('porta em r = %.2f' % DOOR_R_OUT)

kill = []
for f in bm.faces:
    c = f.calc_center_median(); r = c.xy.length
    n = f.normal
    radial = mathutils.Vector((c.x, c.y, 0)).normalized() if r > 1e-6 else mathutils.Vector((1, 0, 0))
    if r < RW - 0.6 and abs(n.z) > 0.6: kill.append(f); continue   # fundos do copo (discos) dentro do oco
    if in_arch(c): kill.append(f); continue                       # vão da porta
bmesh.ops.delete(bm, geom=kill, context='FACES')


# túnel da porta (paredes, teto e soleira), de dentro da parede até a folha do Tripo
n = 20; prof = [(-HW_, -0.3)] + [(-HW_ + 2 * HW_ * k / n, archH(-1 + 2 * k / n)) for k in range(n + 1)] + [(HW_, -0.3)]
t0, t1 = RW - 0.3, DOOR_R_OUT + 0.08
ring0 = [bm.verts.new(dv * t0 + side * x + mathutils.Vector((0, 0, y))) for x, y in prof]
ring1 = [bm.verts.new(dv * t1 + side * x + mathutils.Vector((0, 0, y))) for x, y in prof]
for i in range(len(prof) - 1):
    f = bm.faces.new((ring0[i], ring1[i], ring1[i + 1], ring0[i + 1])); f.material_index = CUT
# soleira
f = bm.faces.new((ring0[-1], ring1[-1], ring1[0], ring0[0])); f.material_index = CUT
bmesh.ops.recalc_face_normals(bm, faces=[])
bm.to_mesh(o.data); bm.free()
# UV para o túnel: reaproveita um canto da textura (cor de madeira); o shader usa cor lisa no material CorteInterno
bvh = BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get())
def body(y):
    res = []
    for k in range(360):
        best = None
        for da in (-0.4, 0, 0.4):
            d = gdir(k + da)
            loc, nor, idx, dist = bvh.ray_cast(d * 40 + mathutils.Vector((0, 0, y)), -d, 60)
            if loc is not None:
                best = loc.xy.length if best is None else max(best, loc.xy.length)
        res.append(best)
    return res
rim = []
for k in range(360):
    d = gdir(k); best = None
    for rr in np.linspace(RW + 0.1, RW + 1.2, 12):
        loc, *_ = bvh.ray_cast(d * rr + mathutils.Vector((0, 0, 40)), mathutils.Vector((0, 0, -1)), 60)
        if loc is not None and loc.z > 2.5: best = loc.z if best is None else max(best, loc.z)
    rim.append(best)
def top_at(p):
    loc, *_ = bvh.ray_cast(mathutils.Vector((p.x, p.y, 3.4)), mathutils.Vector((0, 0, -1)), 10)
    return loc.z if loc is not None else None
b1 = body(1.0)
b1 = [v if v is not None else RW + 1 for v in b1]
rout = [min(b1[(k + d) % 360] for d in range(-6, 7)) for k in range(360)]
# porta: interpola por cima do vão
a0, a1 = int(DA - 17), int(DA + 17)
for k in range(a0, a1 + 1):
    t = (k - a0) / (a1 - a0); rout[k % 360] = rout[a0 % 360] * (1 - t) + rout[a1 % 360] * t
low = [v if v is not None else 0 for v in body(0.15)]
roots = []; k = 0
flag = [low[k] > rout[k] + 1.2 and abs(((k - DA + 540) % 360) - 180) > 15 for k in range(360)]
start = next(k for k in range(360) if not flag[k])
grp = []
for j in range(361):
    k = (start + j) % 360
    if flag[k] and j < 360: grp.append(k)
    elif grp:
        am = max(grp, key=lambda q: low[q])
        if low[am] > rout[am] + 2.5: roots.append((am, low[am]))
        grp = []
cols = []
for am, tip in roots:
    d = gdir(am); sd = mathutils.Vector((-d.y, d.x, 0))
    rr = rout[am] - 0.3
    while rr < tip - 0.25:
        p = d * rr; h = top_at(p)
        if h is None or h < -0.2: rr += 0.6; continue
        w = 0.0
        for s_ in (1, -1):
            for q in np.arange(0.1, 3.0, 0.1):
                hh = top_at(p + sd * s_ * q)
                if hh is None or hh < h * 0.35 - 0.3: w = max(w, q); break
        rad = max(0.45, min(2.2, w * 0.95))
        gx, gz = p.x, -p.y
        cols.append([round(gx, 4), round(gz, 4), round(rad, 4), round(rad * 0.9, 4), round(h + 0.78 * 0 + 0.0, 4)])
        rr += max(0.5, rad * 0.8)
print('raizes', len(roots), 'colisores', len(cols))
def r_in(a, y):
    loc, *_ = bvh.ray_cast(mathutils.Vector((0, 0, y)), gdir(a), 30)
    return loc.xy.length if loc else None
HS = [0.05, 0.8, 1.6, 2.5, 4.0, 6.0, 8.0]
rin = {('%.2f' % h): [r_in(k, h) or RW for k in range(360)] for h in HS}
me = o.data
json.dump({"rin": rin, "rin_h": HS, "door_r_used": DOOR_R_OUT, "rout": rout, "roots": [list(r) for r in roots], "colliders": cols, "low": low, "rim": rim, "door_r": DOOR_R_OUT, "verts": len(me.vertices), "faces": len(me.polygons)}, open(info, 'w'))
print('faces', len(me.polygons), 'killed', len(kill))
bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
bpy.ops.export_scene.gltf(filepath=out, use_selection=True, export_format='GLB', export_yup=True, export_apply=True)
bpy.ops.wm.save_as_mainfile(filepath=out.replace('.glb', '.blend'))
