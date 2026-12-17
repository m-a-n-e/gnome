# Exporta o gnomo (malhas separadas + esqueleto + animações) para o jogo: assets/gnome/gnomo_feltro.glb
import bpy
bpy.ops.wm.open_mainfile(filepath="/home/claude/gnomo_blender/02_rig.blend")
arm = bpy.data.objects["GnomeRig"]
arm.animation_data.action = None
for o in bpy.data.objects:
    if o.type == 'MESH':
        for md in o.modifiers:
            if md.type == 'SUBSURF': md.show_viewport = False   # no jogo vai a malha base (quads)
# UVs fixas na pose de repouso (projeção de caixa em metros, uma direção por face), para as texturas
# de tecido/couro acompanharem a malha quando ela deforma na animação. No Godot, uv1_scale = repetições por metro.
import bmesh
from mathutils import Vector
EIXOS = [  # (normal, direita, cima)
    (Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))), (Vector((-1, 0, 0)), Vector((0, -1, 0)), Vector((0, 0, 1))),
    (Vector((0, 1, 0)), Vector((-1, 0, 0)), Vector((0, 0, 1))), (Vector((0, -1, 0)), Vector((1, 0, 0)), Vector((0, 0, 1))),
    (Vector((0, 0, 1)), Vector((1, 0, 0)), Vector((0, 1, 0))), (Vector((0, 0, -1)), Vector((-1, 0, 0)), Vector((0, 1, 0))),
]
for o in bpy.data.objects:
    if o.type != 'MESH': continue
    bm = bmesh.new(); bm.from_mesh(o.data)
    uv = bm.loops.layers.uv.verify()
    M = o.matrix_world; R = M.to_3x3()
    for f in bm.faces:
        n = (R @ f.normal).normalized()
        _, dir_, cima = max(EIXOS, key=lambda e: n.dot(e[0]))
        for lp in f.loops:
            p = M @ lp.vert.co
            lp[uv].uv = (p.dot(dir_), p.dot(cima))
    bm.to_mesh(o.data); bm.free()
bpy.ops.export_scene.gltf(filepath="/home/claude/novo/godot/assets/gnome/gnomo_feltro.glb", export_format='GLB',
    use_selection=False, export_apply=True, export_animations=True, export_animation_mode='ACTIONS',
    export_skins=True, export_yup=True, export_materials='EXPORT', export_normals=True, export_texcoords=True, export_tangents=True,
    export_force_sampling=True, export_frame_range=False, export_def_bones=False, export_extras=True)
print("exportado")
