# Rig do gnomo novo: usa o esqueleto do gnomo antigo (mesmos ossos e animações, assim o jogo e as
# animações Idle/Walk/Jump continuam valendo), acrescenta a corrente da barba (beard.1-3) e pinta os
# pesos de cada peça. Saída: 02_rig.blend
import sys, math
import numpy as np
import bpy
from mathutils import Vector

bpy.ops.wm.open_mainfile(filepath="/home/claude/gnomo_blender/01_modelo.blend")
arm = bpy.data.objects["GnomeRig"]

# ---- corrente da barba ----
CADEIA = [("beard.1", (0, -0.46, 0.62), (0, -0.53, 0.43)),
          ("beard.2", (0, -0.53, 0.43), (0, -0.53, 0.24)),
          ("beard.3", (0, -0.53, 0.24), (0, -0.51, 0.08))]
with bpy.context.temp_override(active_object=arm, object=arm, selected_objects=[arm]):
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm.data.edit_bones
    pai = eb["beard"]
    for nome, h, t in CADEIA:
        if nome in eb: eb.remove(eb[nome])
        b = eb.new(nome); b.head = Vector(h); b.tail = Vector(t); b.parent = pai; b.use_connect = False
        b.roll = 0.0
        pai = b
    bpy.ops.object.mode_set(mode='OBJECT')


def suav(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def pesos(ob, fn):
    # fn(co Nx3) -> dict osso -> array de pesos
    co = np.array([v.co[:] for v in ob.data.vertices])
    ws = fn(co)
    tot = sum(ws.values())
    for k in ws: ws[k] = ws[k] / np.maximum(tot, 1e-9)
    for vg in list(ob.vertex_groups): ob.vertex_groups.remove(vg)
    for osso, w in ws.items():
        vg = ob.vertex_groups.new(name=osso)
        for i in np.nonzero(w > 1e-4)[0]:
            vg.add([int(i)], float(w[i]), 'REPLACE')


def um(osso):
    return lambda co: {osso: np.ones(len(co))}


def chapeu(co):
    # a aba fica presa ao rosto (corpo); o chapéu passa para hat1 aos poucos e só depois dobra (hat2, hat3).
    # A cabeça, que mora dentro do chapéu, usa a mesma conta: os dois se deformam juntos.
    z = co[:, 2]
    w1 = suav(z, 0.92, 1.30); w2 = suav(z, 1.22, 1.50); w3 = suav(z, 1.48, 1.74)
    return {"body": 1 - w1, "hat1": w1 * (1 - w2), "hat2": w1 * w2 * (1 - w3), "hat3": w1 * w2 * w3}


def barba(co):
    z = co[:, 2]
    topo = suav(z, 0.56, 0.68)
    c1 = suav(z, 0.43, 0.62); c2 = suav(z, 0.24, 0.43)
    w1 = (1 - topo) * c1; w2 = (1 - topo) * (1 - c1) * c2; w3 = (1 - topo) * (1 - c1) * (1 - c2)
    return {"beard": topo, "beard.1": w1, "beard.2": w2, "beard.3": w3}


OMBRO = np.array([0.30, 0.01, 0.63]); PULSO = np.array([0.47, -0.035, 0.40])


def casaco(co):
    out = {"body": np.ones(len(co)), "hand.L": np.zeros(len(co)), "hand.R": np.zeros(len(co))}
    for s, osso in ((1, "hand.L"), (-1, "hand.R")):
        a = OMBRO * [s, 1, 1]; b = PULSO * [s, 1, 1]; ab = b - a
        t = ((co - a) @ ab) / (ab @ ab)
        dist = np.linalg.norm(co - (a + np.clip(t, 0, 1)[:, None] * ab), axis=1)
        perto = 1 - suav(dist, 0.13, 0.19)
        w = suav(t, 0.05, 0.95) * perto * (co[:, 0] * s > 0.2)
        out[osso] = w; out["body"] = out["body"] - w
    out["body"] = np.clip(out["body"], 0, 1)
    return out


def barra_saia(co):
    # a barra do casaco e a saia creme acompanham um pouco as pernas: perto de cada pé, a parte de
    # baixo vai junto com o osso do pé (o bico da bota não fura o pano quando ele dá o passo)
    x, z = co[:, 0], co[:, 2]
    baixo = 1 - suav(z, 0.12, 0.30)
    wl = 0.75 * baixo * np.exp(-((x - 0.2) ** 2) / (2 * 0.11 ** 2))
    wr = 0.75 * baixo * np.exp(-((x + 0.2) ** 2) / (2 * 0.11 ** 2))
    return {"body": 1 - wl - wr, "foot.L": wl, "foot.R": wr}


REGRAS = {
    "Chapeu": chapeu, "Barba": barba, "Bigode": um("beard"), "Casaco": barra_saia,
    "Cabeca": chapeu, "Nariz": um("nose"), "Olho.L": um("eye.L"), "Olho.R": um("eye.R"), "Brilho.L": um("eye.L"), "Brilho.R": um("eye.R"),
    "Manga.L": um("hand.L"), "Manga.R": um("hand.R"), "Punho.L": um("hand.L"), "Punho.R": um("hand.R"), "Mao.L": um("hand.L"), "Mao.R": um("hand.R"),
    "Bota.L": um("foot.L"), "Bota.R": um("foot.R"),
    "Barra": barra_saia, "Cinto": um("body"), "Mochila": um("body"), "Mochila_Tampa": um("body"),
    "Mochila_Alcas": um("body"), "Corpo": um("body"),
}

for nome, fn in REGRAS.items():
    ob = bpy.data.objects[nome]
    # o que não é subdivisão vira geometria de verdade antes do rig (espessura e ondulado do chapéu)
    for md in list(ob.modifiers):
        if md.type in ('SOLIDIFY', 'DISPLACE'):
            with bpy.context.temp_override(active_object=ob, object=ob):
                bpy.ops.object.modifier_apply(modifier=md.name)
    pesos(ob, fn)
    ob.parent = arm; ob.matrix_parent_inverse = arm.matrix_world.inverted()
    am = ob.modifiers.new("Armature", 'ARMATURE'); am.object = arm
    while ob.modifiers[0].name != "Armature":
        with bpy.context.temp_override(active_object=ob, object=ob):
            bpy.ops.object.modifier_move_up(modifier="Armature")

arm.data.pose_position = 'POSE'
if arm.animation_data is None: arm.animation_data_create()
arm.animation_data.action = bpy.data.actions["Idle"]
bpy.ops.wm.save_as_mainfile(filepath="/home/claude/gnomo_blender/02_rig.blend")
print("rig salvo", [b.name for b in arm.data.bones])
