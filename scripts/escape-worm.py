"""blender --background --factory-startup --python scripts/escape-worm.py

A soft support for the game's painted mouth. In Blender space the lip is
one unit across the radius, the throat sinks below Z=0. No game artwork
is read or exported. Only the depth profile, positions and faces travel.
"""
import math
from pathlib import Path

import bmesh
import bpy

output = Path(__file__).resolve().parents[1] / 'Sts2DynamicCardsCode/frantic_escape/worm_shapes.gd'
bm = bmesh.new()
center = bm.verts.new((0, 0, -.35))
previous = []
for radius, z in [(.24, -.30), (.48, -.18), (.69, -.055), (.80, .018),
                  (.89, .049), (.96, .026), (1.06, -.018)]:
    ring = []
    for i in range(40):
        a = math.tau * i / 40
        ring.append(bm.verts.new((radius * math.cos(a), radius * math.sin(a), z)))
    for i in range(len(ring)):
        if not previous:
            bm.faces.new((center, ring[i-1], ring[i]))
        else:
            bm.faces.new((previous[i-1], ring[i-1], ring[i], previous[i]))
    previous = ring

# A single intentional open perimeter hidden under the sand.
assert sum(edge.is_boundary for edge in bm.edges) == len(previous)
assert all(e.is_manifold or e.is_boundary for e in bm.edges)
mesh = bpy.data.meshes.new('SM_Burrow')
bm.to_mesh(mesh)
bm.free()
assert not mesh.validate()
mesh.update()
mesh.calc_loop_triangles()
assert all(f.area > .00001 and f.normal.z > 0 for f in mesh.loop_triangles)
print(mesh.name, len(mesh.loop_triangles), 'triangles')
lines = ['extends RefCounted', '', '# Generated in Blender by scripts/escape-worm.py. Units are 1/1000 radius.']
for key, values in [
    ('POINTS', [round(x * 1000) for v in mesh.vertices for x in v.co]),
    ('FACES', [v for f in mesh.loop_triangles for v in f.vertices])
]:
    lines.extend(['', 'const ' + key + ' := ['])
    for j in range(0, len(values), 24):
        lines.append('  ' + ','.join(map(str, values[j:j+24])) + ',')
    lines.append(']')
output.write_text('\n'.join(lines) + '\n', encoding='utf-8', newline='\n')
bpy.data.meshes.remove(mesh)
