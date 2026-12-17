# Render no estilo da referência: fundo branco, luz de estúdio suave, três vistas (frente, 3/4, costas).
# Uso: python3 render.py arquivo.blend saida.png [largura] [amostras] [pose:quadro]
import sys, math
import bpy
from mathutils import Vector

arq, saida = sys.argv[1], sys.argv[2]
larg = int(sys.argv[3]) if len(sys.argv) > 3 else 1344
amostras = int(sys.argv[4]) if len(sys.argv) > 4 else 64
pose = sys.argv[5] if len(sys.argv) > 5 else ""
bpy.ops.wm.open_mainfile(filepath=arq)
cena = bpy.context.scene
if pose:
    arm = bpy.data.objects["GnomeRig"]
    nome, quadro = pose.split(":")
    arm.animation_data.action = bpy.data.actions[nome]
    cena.frame_set(int(float(quadro)))

cena.render.engine = 'CYCLES'
cena.cycles.device = 'CPU'
cena.cycles.samples = amostras
cena.cycles.use_denoising = True
cena.cycles.max_bounces = 6
cena.render.resolution_x = larg // 3; cena.render.resolution_y = int(larg * 744 / 1344)
cena.render.film_transparent = True
cena.view_settings.view_transform = 'Standard'; cena.view_settings.look = 'None'
cena.view_settings.exposure = 0.0

# mundo: branco suave
w = bpy.data.worlds.get("Estudio") or bpy.data.worlds.new("Estudio")
cena.world = w; w.use_nodes = True
nt = w.node_tree
for n in list(nt.nodes): nt.nodes.remove(n)
bg = nt.nodes.new("ShaderNodeBackground"); bg.inputs[0].default_value = (1, 1, 1, 1); bg.inputs[1].default_value = 0.30
out = nt.nodes.new("ShaderNodeOutputWorld"); nt.links.new(bg.outputs[0], out.inputs[0])

for o in list(bpy.data.objects):
    if o.name.startswith("_est"): bpy.data.objects.remove(o, do_unlink=True)

def luz(nome, tipo, pos, alvo, energia, tam):
    ld = bpy.data.lights.new(nome, tipo); ld.energy = energia
    if tipo == 'AREA': ld.size = tam
    o = bpy.data.objects.new(nome, ld); cena.collection.objects.link(o)
    o.location = pos
    d = Vector(alvo) - Vector(pos); o.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    return o

luz("_est_chave", 'AREA', (-3.0, -4.5, 4.5), (0, 0, 0.9), 420, 3.5)
luz("_est_preench", 'AREA', (4.0, -3.0, 2.0), (0, 0, 0.9), 110, 4.0)
luz("_est_recorte", 'AREA', (1.5, 4.5, 3.5), (0, 0, 1.0), 260, 3.0)
chao = bpy.data.meshes.new("_est_chao")
chao.from_pydata([(-30, -30, 0), (30, -30, 0), (30, 30, 0), (-30, 30, 0)], [], [(0, 1, 2, 3)])
oc = bpy.data.objects.new("_est_chao", chao); cena.collection.objects.link(oc)
mc = bpy.data.materials.new("_est_chao"); mc.use_nodes = True
mc.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (1, 1, 1, 1)
mc.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 1.0
chao.materials.append(mc)
oc.is_shadow_catcher = True

cam_d = bpy.data.cameras.new("_est_cam"); cam_d.lens = 85
cam = bpy.data.objects.new("_est_cam", cam_d); cena.collection.objects.link(cam); cena.camera = cam
import numpy as np
imgs = []
for k, ang in enumerate([0, -95, 180]):
    a = math.radians(ang)
    dist = 6.3
    cam.location = (math.sin(-a) * -dist * 0 + -math.sin(a) * dist, -math.cos(a) * dist, 1.15)
    alvo = Vector((0, 0, 0.93))
    cam.rotation_euler = (alvo - cam.location).to_track_quat('-Z', 'Y').to_euler()
    cena.render.filepath = f"/tmp/_vista{k}.png"
    bpy.ops.render.render(write_still=True)
    imgs.append(f"/tmp/_vista{k}.png")
import cv2
def sobre_branco(p):
    im = cv2.imread(p, cv2.IMREAD_UNCHANGED).astype(np.float32) / 255.0
    a = im[..., 3:4]
    return (np.clip(im[..., :3] + (1 - a) * 1.0, 0, 1) * 255).astype(np.uint8)
cv2.imwrite(saida, np.hstack([sobre_branco(p) for p in imgs]))
print("render", saida)
