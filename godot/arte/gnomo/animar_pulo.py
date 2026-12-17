# Animações do pulo, feitas à mão por poses-chave (24 qps):
#   SaltoPrep  - antecipação: agacha (corpo desce e achata), tronco inclina, braços vão para trás
#   SaltoAr    - no ar (em loop): pernas dobradas, braços abertos balançando, tronco inclinado, pés independentes
#   SaltoQueda - aterrissagem: impacto (agacha), braços acompanham, pequeno repique e volta ao repouso
# O rig não tem joelhos: o "dobrar os joelhos" é o corpo descendo/achatando com os pés firmes no chão.
# Cada pose é um conjunto de deslocamentos no espaço da armadura, em volta da cabeça de cada osso.
import math
import bpy
from mathutils import Matrix, Vector

bpy.ops.wm.open_mainfile(filepath="/home/claude/gnomo_blender/02_rig.blend")
arm = bpy.data.objects["GnomeRig"]
cena = bpy.context.scene
for nome in ("SaltoPrep", "SaltoAr", "SaltoQueda"):
    if nome in bpy.data.actions: bpy.data.actions.remove(bpy.data.actions[nome])

OSSOS = ["root", "body", "hand.L", "hand.R", "foot.L", "foot.R", "nose", "beard", "hat1"]
ORDEM = [b.name for b in arm.data.bones]   # já vem dos pais para os filhos


def delta(osso, p):
    """Matriz de deslocamento (espaço de repouso da armadura) do osso para a pose p."""
    h = arm.data.bones[osso].head_local
    T = Matrix.Translation
    if osso == "body":
        dz, incl, ach = p.get("corpo", (0, 0, 1))
        lado = 1 / math.sqrt(ach)
        S = Matrix.Diagonal((lado, lado, ach, 1))
        R = Matrix.Rotation(math.radians(incl), 4, 'X')
        return T((0, 0, dz)) @ T(h) @ R @ S @ T(-h)
    if osso.startswith("hand"):
        atras, abre = p.get("braco" + osso[-2:], (0, 0))
        sinal = -1 if osso.endswith("L") else 1
        R = Matrix.Rotation(math.radians(sinal * abre), 4, 'Y') @ Matrix.Rotation(math.radians(atras), 4, 'X')
        return T(h) @ R @ T(-h)
    if osso.startswith("foot"):
        dy, dz, ponta = p.get("pe" + osso[-2:], (0, 0, 0))
        R = Matrix.Rotation(math.radians(ponta), 4, 'X')
        return T((0, dy, dz)) @ T(h) @ R @ T(-h)
    if osso == "nose":
        dz = p.get("nariz", 0.0)
        return T((0, 0, dz))
    return Matrix.Identity(4)


def pose(p):
    """Aplica a pose p (pais antes dos filhos) e devolve nada; os keyframes são inseridos depois."""
    M = {}
    for nome in ORDEM:
        b = arm.data.bones[nome]
        R = b.matrix_local
        D = delta(nome, p)
        if b.parent is None:
            M[nome] = D @ R
        else:
            Rp = b.parent.matrix_local
            M[nome] = M[b.parent.name] @ Rp.inverted() @ D @ R
        pb = arm.pose.bones[nome]
        pb.matrix = M[nome]
        bpy.context.view_layer.update()


def chave(quadro):
    for nome in ORDEM:
        pb = arm.pose.bones[nome]
        pb.rotation_mode = 'QUATERNION'
        pb.keyframe_insert("location", frame=quadro)
        pb.keyframe_insert("rotation_quaternion", frame=quadro)
        pb.keyframe_insert("scale", frame=quadro)


def acao(nome, poses):
    a = bpy.data.actions.new(nome)
    arm.animation_data.action = a
    for pb in arm.pose.bones:
        pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
    for quadro, p in poses:
        pose(p); chave(quadro)
    a.use_fake_user = True
    print("ação", nome, a.frame_range[:])


NEUTRO = {}

# ---------- 1. antecipação (0,2 s a 24 qps; o jogo toca mais rápido) ----------
acao("SaltoPrep", [
    (0, NEUTRO),
    (2, {"corpo": (-0.03, 4, 0.96), "braco.L": (16, 6), "braco.R": (16, 6), "nariz": -0.004}),
    (5, {"corpo": (-0.06, 8, 0.91), "braco.L": (34, 10), "braco.R": (34, 10), "nariz": -0.008,
         "pe.L": (0.0, 0.0, -4), "pe.R": (0.0, 0.0, -4)}),
])

# ---------- 2. no ar (loop de 16 quadros) ----------
ar = []
for q in range(0, 17, 2):
    f = 2 * math.pi * q / 16
    ar.append((q, {
        "corpo": (0.03 + 0.008 * math.sin(2 * f), 6 + 2 * math.sin(f), 1.04),
        "braco.L": (8 + 14 * math.sin(f), 42 + 9 * math.sin(f + 1.2)),
        "braco.R": (8 - 14 * math.sin(f + 0.4), 42 + 9 * math.sin(f + 2.6)),
        # pernas dobradas (pés para cima e para trás), cada pé no seu ritmo
        "pe.L": (0.035 + 0.045 * math.sin(f), 0.075 + 0.02 * math.cos(f), 18 + 10 * math.sin(f)),
        "pe.R": (0.035 + 0.045 * math.sin(f + 2.2), 0.065 + 0.02 * math.cos(f + 2.2), 18 + 10 * math.sin(f + 2.2)),
        "nariz": 0.004 * math.sin(2 * f),
    }))
acao("SaltoAr", ar)

# ---------- 3. aterrissagem (0,5 s) ----------
acao("SaltoQueda", [
    (0, {"corpo": (-0.05, 6, 0.92), "braco.L": (-6, 30), "braco.R": (-6, 30),
         "pe.L": (0.0, 0.0, -6), "pe.R": (0.0, 0.0, -6), "nariz": -0.012}),
    (3, {"corpo": (-0.08, 9, 0.88), "braco.L": (-18, 20), "braco.R": (-18, 20), "nariz": -0.014}),
    (7, {"corpo": (0.015, -2, 1.035), "braco.L": (6, 7), "braco.R": (6, 7), "nariz": 0.006}),
    (12, NEUTRO),
])

arm.animation_data.action = bpy.data.actions["Idle"]
bpy.ops.wm.save_as_mainfile(filepath="/home/claude/gnomo_blender/02_rig.blend")
print("salvo")
