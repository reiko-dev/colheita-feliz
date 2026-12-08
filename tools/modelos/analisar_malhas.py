# Uso: python3 tools/modelos/analisar_malhas.py assets/models  (precisa de trimesh)
# Conta arestas de borda (buracos), pedaços soltos e triângulos de cada GLB.
import sys, glob, os, numpy as np, trimesh, json
from collections import Counter
res=[]
for f in sorted(glob.glob(sys.argv[1]+'/**/*.glb', recursive=True)):
    sc=trimesh.load(f, force='scene', process=False)
    for name,g in sc.geometry.items():
        if not isinstance(g, trimesh.Trimesh): continue
        m=g.copy(); 
        m.merge_vertices(merge_tex=True, merge_norm=True)  # weld positions
        faces=m.faces
        e=np.sort(m.edges,axis=1); c=Counter(map(tuple,e))
        boundary=sum(1 for v in c.values() if v==1); nonman=sum(1 for v in c.values() if v>2)
        area=m.area_faces; degen=int((area<1e-10).sum())
        lab=trimesh.graph.connected_component_labels(m.face_adjacency, node_count=len(m.faces))
        sizes=sorted(Counter(lab).values(), reverse=True); comps=sizes
        small=sum(1 for s in sizes if s<20)
        # winding consistency
        try: wc=None
        except: wc=None
        # normals inward fraction per component (only for closed-ish)
        ext=m.extents
        tex=None
        try:
            img=g.visual.material.baseColorTexture or g.visual.material.image
            tex=img.size if img is not None else None
        except Exception: pass
        print(json.dumps(dict(f=os.path.relpath(f,sys.argv[1]),tris=len(g.faces),verts=len(g.vertices),boundary_edges=boundary,nonmanifold=nonman,degenerate=degen,components=len(comps),tiny_comps=small,winding_ok=wc,watertight=m.is_watertight,ext=[round(x,2) for x in ext],tex=tex)),flush=True)

