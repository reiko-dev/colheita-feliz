# Uso: python3 tools/modelos/reduzir_sem_rasgar.py ORIGINAL.glb SAIDA.glb ALVO_TRIANGULOS  (pip install bpy)
# O script antigo (logs/fase2_reduzir.py no Mac) aplicava o Decimate sem soldar os vértices
# repartidos nas costuras de UV, e a malha abria em centenas de pedaços.
"""Reduz GLB do Tripo sem rasgar: solda vértices antes do Decimate."""
import bpy, sys, os
ent, sai, alvo = sys.argv[1], sys.argv[2], int(sys.argv[3])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=ent)
import bmesh
antes=depois=0
for o in [o for o in bpy.context.scene.objects if o.type=="MESH"]:
    me=o.data
    bm=bmesh.new(); bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bm.to_mesh(me); bm.free()
    me.calc_loop_triangles(); antes+=len(me.loop_triangles)
    bpy.context.view_layer.objects.active=o
    m=o.modifiers.new("r","DECIMATE"); m.ratio=min(1.0, alvo/len(me.loop_triangles)); m.use_collapse_triangulate=True
    bpy.ops.object.modifier_apply(modifier=m.name)
    me.calc_loop_triangles(); depois+=len(me.loop_triangles)
bpy.ops.export_scene.gltf(filepath=sai, export_format="GLB", export_image_format="JPEG", export_jpeg_quality=90, export_apply=True)
print("RED", os.path.basename(ent), antes, depois)
