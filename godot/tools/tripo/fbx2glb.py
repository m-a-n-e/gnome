# FBX do Tripo (texturas embutidas) -> GLB, juntando as malhas
import bpy, sys
src, out = sys.argv[1], sys.argv[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=src)
bpy.ops.file.unpack_all(method='WRITE_LOCAL') if bpy.data.use_autopack else None
ms = [o for o in bpy.context.scene.objects if o.type == 'MESH']
for o in bpy.context.scene.objects: o.select_set(o in ms)
bpy.context.view_layer.objects.active = ms[0]
if len(ms) > 1: bpy.ops.object.join()
o = bpy.context.view_layer.objects.active
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
import mathutils
bb = [o.matrix_world @ mathutils.Vector(v) for v in o.bound_box]
mn = [min(v[i] for v in bb) for i in range(3)]; mx = [max(v[i] for v in bb) for i in range(3)]
print('MESHES', len(ms), 'FACES', len(o.data.polygons), 'BB', [round(x,3) for x in mn], [round(x,3) for x in mx])
for m in o.data.materials:
    if m and m.use_nodes:
        print('MAT', m.name, [n.image.name for n in m.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image])
bpy.ops.export_scene.gltf(filepath=out, use_selection=True, export_format='GLB', export_yup=True)
