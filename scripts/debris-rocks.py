import bpy, bmesh, random
from pathlib import Path
from mathutils import Vector
# blender --background --factory-startup --python scripts/debris-rocks.py
# Build temporary geometry only. Leave any existing scene and .blend untouched.
out=Path(__file__).resolve().parents[1] / 'Sts2DynamicCardsCode/debris/rock_shapes.gd'
rng=random.Random(1127)
items=[]
for i in range(4):
    bm=bmesh.new()
    bmesh.ops.create_icosphere(bm,subdivisions=2,radius=1.0)
    for v in bm.verts:
        v.co *= rng.uniform(.82,1.18)
        v.co.x *= [1.25,1.02,.81,1.2][i]
        v.co.z *= .83
        v.co.y *= [.84,1.0,1.18,.84][i]
    # Break the boulder with a handful of planar cuts, preserving broad facets.
    for k in range(14):
        n=Vector((rng.uniform(-1,1),rng.uniform(-1,1),rng.uniform(-1,1))).normalized()
        d=rng.uniform(.65,1.0)
        res=bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),dist=.00001,plane_co=n*d,plane_no=n,clear_outer=True)
        edges=[e for e in res['geom_cut'] if isinstance(e,bmesh.types.BMEdge) and e.is_valid and e.is_boundary]
        if edges: bmesh.ops.holes_fill(bm,edges=edges,sides=0)
    bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.012)
    bmesh.ops.dissolve_limit(bm,angle_limit=.21,verts=list(bm.verts),edges=list(bm.edges))
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.normal_update()
    me=bpy.data.meshes.new('Shale %02d'%i)
    bm.to_mesh(me)
    bm.free()
    me.update()
    me.calc_loop_triangles()
    items.append(([round(x*10000) for v in me.vertices for x in v.co],
                  [i for t in me.loop_triangles for i in t.vertices]))
    bpy.data.meshes.remove(me)

rows=['extends RefCounted','',
      '# Planar cuts on four Blender icospheres. Only positions and triangles travel',
      '# with the mod. Rebuild with scripts/debris-rocks.py inside Blender.']
for i,name in enumerate(['POINTS','FACES']):
    rows.extend(['', 'const '+name+' := ['])
    for item in items:
        rows.append('  [')
        verts=item[i]
        for j in range(0,len(verts),24):
            rows.append('    '+','.join(map(str,verts[j:j+24]))+',')
        rows.append('  ],')
    rows.append(']')
out.write_text('\n'.join(rows)+'\n',encoding='utf-8',newline='\n')
