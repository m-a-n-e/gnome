# Materiais (Cycles) parecidos com os da referência: feltro (fosco, com brilho de fibra nas bordas
# e microrrelevo de fibras), lã da barba (mechas), pele de vinil macio, olho brilhante, couro e lona.
# Os nomes também são usados pelo jogo para escolher o material equivalente no Godot.
import bpy


def _novo(nome):
    m = bpy.data.materials.get(nome) or bpy.data.materials.new(nome)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes): nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial"); out.location = (600, 0)
    b = nt.nodes.new("ShaderNodeBsdfPrincipled"); b.location = (300, 0)
    nt.links.new(b.outputs[0], out.inputs[0])
    return m, nt, b


def _coord(nt, escala=(1, 1, 1)):
    tc = nt.nodes.new("ShaderNodeTexCoord"); tc.location = (-1200, 0)
    mp = nt.nodes.new("ShaderNodeMapping"); mp.location = (-1000, 0)
    mp.inputs["Scale"].default_value = escala
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    return mp.outputs["Vector"]


def _feltro(nome, cor, var=0.06, fibra=1.0, sheen=0.9):
    m, nt, b = _novo(nome)
    v = _coord(nt)
    # variação de cor manchada do feltro
    n1 = nt.nodes.new("ShaderNodeTexNoise"); n1.location = (-800, 200)
    n1.inputs["Scale"].default_value = 9.0; n1.inputs["Detail"].default_value = 6.0; n1.inputs["Roughness"].default_value = 0.6
    nt.links.new(v, n1.inputs["Vector"])
    hsv = nt.nodes.new("ShaderNodeMix"); hsv.data_type = 'RGBA'; hsv.location = (-300, 200)
    hsv.inputs["A"].default_value = (cor[0] * (1 - var), cor[1] * (1 - var), cor[2] * (1 - var), 1)
    hsv.inputs["B"].default_value = (min(1, cor[0] * (1 + var)), min(1, cor[1] * (1 + var)), min(1, cor[2] * (1 + var)), 1)
    nt.links.new(n1.outputs["Fac"], hsv.inputs["Factor"])
    nt.links.new(hsv.outputs["Result"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.95
    b.inputs["Sheen Weight"].default_value = sheen
    b.inputs["Sheen Roughness"].default_value = 0.55
    b.inputs["Sheen Tint"].default_value = (min(1, cor[0] * 1.6 + 0.25), min(1, cor[1] * 1.6 + 0.25), min(1, cor[2] * 1.6 + 0.25), 1)
    # fibras: ruído bem fino e torcido + manchas maiores, como relevo
    n2 = nt.nodes.new("ShaderNodeTexNoise"); n2.location = (-800, -200)
    n2.inputs["Scale"].default_value = 260.0; n2.inputs["Detail"].default_value = 4.0
    n2.inputs["Distortion"].default_value = 2.5
    nt.links.new(v, n2.inputs["Vector"])
    n3 = nt.nodes.new("ShaderNodeTexNoise"); n3.location = (-800, -450)
    n3.inputs["Scale"].default_value = 28.0; n3.inputs["Detail"].default_value = 3.0
    nt.links.new(v, n3.inputs["Vector"])
    soma = nt.nodes.new("ShaderNodeMath"); soma.operation = 'MULTIPLY_ADD'; soma.location = (-500, -300)
    soma.inputs[1].default_value = 0.35
    nt.links.new(n3.outputs["Fac"], soma.inputs[0]); nt.links.new(n2.outputs["Fac"], soma.inputs[2])
    bump = nt.nodes.new("ShaderNodeBump"); bump.location = (0, -300)
    bump.inputs["Strength"].default_value = 0.6 * fibra; bump.inputs["Distance"].default_value = 0.006
    nt.links.new(soma.outputs[0], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], b.inputs["Normal"])
    m["godot"] = "feltro"
    m.diffuse_color = (*cor, 1)
    return m


def _la(nome, cor):
    # lã penteada: ruído esticado na vertical (fios), visto de qualquer lado; mechas mais largas por cima
    m, nt, b = _novo(nome)
    v = _coord(nt, (95, 95, 5))
    n1 = nt.nodes.new("ShaderNodeTexNoise"); n1.location = (-800, -200)
    n1.inputs["Scale"].default_value = 1.0; n1.inputs["Detail"].default_value = 3.0; n1.inputs["Distortion"].default_value = 0.0
    nt.links.new(v, n1.inputs["Vector"])
    v2 = _coord(nt, (18, 18, 2))
    n2 = nt.nodes.new("ShaderNodeTexNoise"); n2.location = (-800, -450)
    n2.inputs["Scale"].default_value = 1.0; n2.inputs["Detail"].default_value = 2.0
    nt.links.new(v2, n2.inputs["Vector"])
    soma = nt.nodes.new("ShaderNodeMath"); soma.operation = 'MULTIPLY_ADD'; soma.location = (-500, -300)
    soma.inputs[1].default_value = 0.8
    nt.links.new(n2.outputs["Fac"], soma.inputs[0]); nt.links.new(n1.outputs["Fac"], soma.inputs[2])
    cr = nt.nodes.new("ShaderNodeValToRGB"); cr.location = (-300, 200)
    cr.color_ramp.elements[0].color = (cor[0] * 0.66, cor[1] * 0.65, cor[2] * 0.63, 1); cr.color_ramp.elements[0].position = 0.3
    cr.color_ramp.elements[1].color = (*cor, 1); cr.color_ramp.elements[1].position = 0.65
    nt.links.new(n1.outputs["Fac"], cr.inputs["Fac"])
    nt.links.new(cr.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.85
    b.inputs["Sheen Weight"].default_value = 1.0; b.inputs["Sheen Roughness"].default_value = 0.35
    b.inputs["Sheen Tint"].default_value = (1, 1, 1, 1)
    bump = nt.nodes.new("ShaderNodeBump"); bump.location = (0, -300)
    bump.inputs["Strength"].default_value = 0.7; bump.inputs["Distance"].default_value = 0.006
    nt.links.new(soma.outputs[0], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], b.inputs["Normal"])
    m["godot"] = "la"
    m.diffuse_color = (*cor, 1)
    return m


def _liso(nome, cor, rug, sss=0.0, coat=0.0, ruido=0.0, escala=40.0, tipo="liso"):
    m, nt, b = _novo(nome)
    b.inputs["Base Color"].default_value = (*cor, 1)
    b.inputs["Roughness"].default_value = rug
    if sss > 0:
        b.inputs["Subsurface Weight"].default_value = sss
        b.inputs["Subsurface Radius"].default_value = (0.9, 0.35, 0.25)
        b.inputs["Subsurface Scale"].default_value = 0.03
    if coat > 0:
        b.inputs["Coat Weight"].default_value = coat; b.inputs["Coat Roughness"].default_value = 0.05
    if ruido > 0:
        v = _coord(nt)
        n = nt.nodes.new("ShaderNodeTexNoise"); n.location = (-600, -200)
        n.inputs["Scale"].default_value = escala; n.inputs["Detail"].default_value = 6.0
        nt.links.new(v, n.inputs["Vector"])
        bump = nt.nodes.new("ShaderNodeBump"); bump.location = (0, -300)
        bump.inputs["Strength"].default_value = ruido; bump.inputs["Distance"].default_value = 0.003
        nt.links.new(n.outputs["Fac"], bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], b.inputs["Normal"])
    m["godot"] = tipo
    m.diffuse_color = (*cor, 1)
    return m


def _lona(nome, cor):
    # lona de algodão: trama fina (duas ondas cruzadas) + manchas suaves
    m, nt, b = _novo(nome)
    v = _coord(nt)
    w1 = nt.nodes.new("ShaderNodeTexWave"); w1.location = (-800, -150); w1.wave_type = 'BANDS'; w1.bands_direction = 'X'
    w1.inputs["Scale"].default_value = 160.0
    w2 = nt.nodes.new("ShaderNodeTexWave"); w2.location = (-800, -350); w2.wave_type = 'BANDS'; w2.bands_direction = 'Z'
    w2.inputs["Scale"].default_value = 160.0
    nt.links.new(v, w1.inputs["Vector"]); nt.links.new(v, w2.inputs["Vector"])
    mx = nt.nodes.new("ShaderNodeMath"); mx.operation = 'MULTIPLY'; mx.location = (-500, -250)
    nt.links.new(w1.outputs["Fac"], mx.inputs[0]); nt.links.new(w2.outputs["Fac"], mx.inputs[1])
    n1 = nt.nodes.new("ShaderNodeTexNoise"); n1.location = (-800, 200); n1.inputs["Scale"].default_value = 6.0
    nt.links.new(v, n1.inputs["Vector"])
    mc = nt.nodes.new("ShaderNodeMix"); mc.data_type = 'RGBA'; mc.location = (-300, 200)
    mc.inputs["A"].default_value = (cor[0] * 0.88, cor[1] * 0.88, cor[2] * 0.86, 1); mc.inputs["B"].default_value = (*cor, 1)
    nt.links.new(n1.outputs["Fac"], mc.inputs["Factor"]); nt.links.new(mc.outputs["Result"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.9
    b.inputs["Sheen Weight"].default_value = 0.4
    bump = nt.nodes.new("ShaderNodeBump"); bump.location = (0, -300)
    bump.inputs["Strength"].default_value = 0.25; bump.inputs["Distance"].default_value = 0.002
    nt.links.new(mx.outputs[0], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], b.inputs["Normal"])
    m["godot"] = "lona"
    m.diffuse_color = (*cor, 1)
    return m


def _brilho():
    m, nt, b = _novo("Brilho")
    b.inputs["Base Color"].default_value = (1, 1, 1, 1)
    b.inputs["Emission Color"].default_value = (1, 1, 1, 1); b.inputs["Emission Strength"].default_value = 2.5
    m["godot"] = "brilho"; m.diffuse_color = (1, 1, 1, 1)
    return m


def criar():
    srgb = lambda r, g, b: tuple(((c / 255) / 12.92 if c / 255 <= 0.04045 else ((c / 255 + 0.055) / 1.055) ** 2.4) for c in (r, g, b))
    return {
        "Feltro_Vermelho": _feltro("Feltro_Vermelho", srgb(196, 28, 30), var=0.08),
        "Feltro_Marrom": _feltro("Feltro_Marrom", srgb(122, 84, 56), var=0.10),
        "Feltro_Creme": _feltro("Feltro_Creme", srgb(214, 198, 168), var=0.05),
        "La_Barba": _la("La_Barba", srgb(236, 232, 226)),
        "Pele": _liso("Pele", srgb(240, 190, 166), 0.42, sss=0.35, coat=0.08, ruido=0.05, escala=60, tipo="pele"),
        "Pele_Nariz": _liso("Pele_Nariz", srgb(236, 150, 138), 0.38, sss=0.4, coat=0.12, ruido=0.04, escala=60, tipo="pele"),
        "Olho": _liso("Olho", srgb(6, 6, 8), 0.04, coat=1.0, tipo="olho"),
        "Brilho": _brilho(),
        "Couro_Bota": _liso("Couro_Bota", srgb(98, 58, 36), 0.5, coat=0.15, ruido=0.18, escala=35, tipo="couro"),
        "Couro_Escuro": _liso("Couro_Escuro", srgb(70, 44, 30), 0.55, coat=0.1, ruido=0.15, escala=35, tipo="couro"),
        "Sola": _liso("Sola", srgb(48, 34, 26), 0.7, tipo="couro"),
        "Lona": _lona("Lona", srgb(196, 178, 140)),
        "Couro_Alca": _liso("Couro_Alca", srgb(112, 74, 46), 0.5, coat=0.1, ruido=0.15, escala=35, tipo="couro"),
    }
