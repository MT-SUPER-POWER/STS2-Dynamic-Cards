"""blender --background --factory-startup --python scripts/escape-worm.py

Build an open throat and a seated bite on one radial mesh. Z is up, +Y
faces the camera. Export the two heights on each vertex, without artwork.
The original painted mouth and mantle come from the game at runtime.
"""
import math
from pathlib import Path

import bmesh
import bpy

output = Path(__file__).resolve().parents[1] / 'Sts2DynamicCardsCode/frantic_escape/worm_shapes.gd'
segments = 40
# Radius, Z with the throat exposed, Z with the teeth closed.
# The common outer roll continues into the wall below the sand plane.
profile = [
    (.24, -.055, .044), (.48, -.034, .057), (.69, -.010, .043),
    (.80, .003, .050), (.89, .010, .061), (.96, .005, .042),
    (1., 0., 0.), (.983, -.038, -.038), (.939, -.083, -.083),
    (.872, -.158, -.158), (.811, -.283, -.283), (.797, -.460, -.460),
    (.850, -.78, -.78),
]

bm = bmesh.new()
center = bm.verts.new((0., 0., -.065))
previous = []
closed = [.024]
for radius, z, bite in profile:
    ring = []
    for i in range(segments):
        a = math.tau * i / segments
        ring.append(bm.verts.new((radius * math.cos(a), radius * math.sin(a), z)))
        closed.append(bite)
    for i in range(segments):
        if previous:
            bm.faces.new((previous[i-1], ring[i-1], ring[i], previous[i]))
        else:
            bm.faces.new((center, ring[i-1], ring[i]))
    previous = ring

# Only the buried end of the tube is open.
assert sum(e.is_boundary for e in bm.edges) == segments
assert all(e.is_manifold or e.is_boundary for e in bm.edges)
mesh = bpy.data.meshes.new('SM_Burrow')
bm.to_mesh(mesh)
bm.free()
assert not mesh.validate()
mesh.update()
mesh.calc_loop_triangles()
assert len(mesh.vertices) == len(closed)

# The orthographic canvas has no depth buffer. Draw the visible half of
# the mantle first and the face over it. Both meet on the Z=0 ring.
wall, face = [], []
for f in mesh.loop_triangles:
    assert f.area > .00001
    if min(closed[i] for i in f.vertices) < 0.:
        if f.normal.y > 0.:
            wall.extend(f.vertices)
    else:
        assert f.normal.z > 0.
        face.extend(f.vertices)

points = [round(x * 1000) for v in mesh.vertices for x in (*v.co, closed[v.index])]
for v in mesh.vertices:
    v.co.z = closed[v.index]
mesh.update()
assert all(f.area > .00001 for f in mesh.loop_triangles)
print(mesh.name, len(face)//3, 'face triangles,', len(wall)//3, 'wall triangles')
lines = ['extends RefCounted', '', '# Blender XYZ and closed Z, 1/1000 radius. Rebuild with scripts/escape-worm.py.']
for key, values in [('POINTS', points), ('FACES', wall + face)]:
    lines.extend(['', 'const ' + key + ' := ['])
    for j in range(0, len(values), 24):
        lines.append('  ' + ','.join(map(str, values[j:j+24])) + ',')
    lines.append(']')
output.write_text('\n'.join(lines) + '\n', encoding='utf-8', newline='\n')
bpy.data.meshes.remove(mesh)
