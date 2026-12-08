# Uso: python3 tools/modelos/tapar_buracos.py ENTRADA.glb SAIDA.glb  (pip install bpy, ou blender -b -P)
import bpy, bmesh, sys
ent, sai = sys.argv[1], sys.argv[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=ent)
for o in [o for o in bpy.context.scene.objects if o.type=="MESH"]:
    bm=bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    antes=sum(1 for e in bm.edges if e.is_boundary)
    r=bmesh.ops.holes_fill(bm, edges=bm.edges, sides=200)
    bmesh.ops.recalc_face_normals(bm, faces=r['faces'])
    depois=sum(1 for e in bm.edges if e.is_boundary)
    print("TAPAR", antes, depois, len(r['faces']))
    bm.to_mesh(o.data); bm.free()
bpy.ops.export_scene.gltf(filepath=sai, export_format="GLB", export_image_format="JPEG", export_jpeg_quality=90)
