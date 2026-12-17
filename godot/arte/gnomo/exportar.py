# Exporta o gnomo (malhas separadas + esqueleto + animações) para o jogo: assets/gnome/gnomo_feltro.glb
import bpy
bpy.ops.wm.open_mainfile(filepath="/home/claude/gnomo_blender/02_rig.blend")
arm = bpy.data.objects["GnomeRig"]
arm.animation_data.action = None
for o in bpy.data.objects:
    if o.type == 'MESH':
        for md in o.modifiers:
            if md.type == 'SUBSURF': md.show_viewport = False   # no jogo vai a malha base (quads)
bpy.ops.export_scene.gltf(filepath="/home/claude/novo/godot/assets/gnome/gnomo_feltro.glb", export_format='GLB',
    use_selection=False, export_apply=True, export_animations=True, export_animation_mode='ACTIONS',
    export_skins=True, export_yup=True, export_materials='EXPORT', export_normals=True, export_texcoords=True,
    export_force_sampling=True, export_frame_range=False, export_def_bones=False, export_extras=True)
print("exportado")
