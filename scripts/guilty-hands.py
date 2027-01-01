"""Rebuild the four skinned hands in preview/guilty/grasp.glb.
blender --background --factory-startup --python scripts/guilty-hands.py
Coordinates are in drawing units relative to the wrist, with depth towards the viewer.
"""
from math import cos, pi, sin
from pathlib import Path

import bpy
from mathutils import Vector

# Cross sections from the tapering cuff to the four knuckles.
# Left and right edges, depth of the centre, half thickness, longitudinal UV.
PINCH_PALM = [
    (8, 80, 9, 80, -18, .4, 0),
    (5, 68, 12, 69, -15, 3, .08),
    (-3, 40, 13, 41, -10, 7, .19),
    (-11, 8, 13, 12, -3, 10, .34),
    (-14, -3, 12, 5, 0, 11, .4),
    (-8, -17, 23, -1, 4, 12, .47),
    (-1, -33, 32, -10, 6, 11, .54),
    (4, -51, 38, -17, 7, 9, .60),
    (7, -59, 41, -21, 7, 7, .65),
]
# The opposite wrist bends over the edge. The knuckle row is almost
# vertical, so the nails hang down instead of reaching up.
RAKE_PALM = [
    (-24,70,-23,70,-24,.4,0),
    (-24,54,-16,56,-19,4,.08),
    (-20,24,0,31,-12,8,.19),
    (-14,2,10,14,-4,12,.34),
    (-11,-10,14,10,0,13,.4),
    (-3,-24,22,7,4,13,.47),
    (9,-36,30,6,10,12,.54),
    (22,-44,38,5,12,10,.60),
    (30,-50,45,3,10,8,.65),
]
REACH_PALM = [
    (49, 59, 50, 59, -24, .4, 0),
    (35, 52, 47, 54, -21, 4, .08),
    (8, 26, 34, 30, -13, 8, .19),
    (-9, 8, 14, 6, -4, 10, .34),
    (-15, 2, 11, -3, 0, 11, .4),
    (-25, -11, 8, -12, 5, 11, .47),
    (-33, -23, 12, -21, 8, 10, .54),
    (-37, -31, 14, -30, 9, 9, .60),
    (-41, -39, 16, -35, 8, 7, .65),
]
# Narrow side view. Stagger the four knuckles up the bevel.
TRACE_PALM = [
    (-22,75,-21,75,-12,.4,0),
    (-20,60,-11,60,-9,3,.08),
    (-14,32,5,36,-6,7,.19),
    (-13,8,12,13,1,10,.34),
    (-14,-1,14,6,4,11,.4),
    (-14,-11,20,0,7,12,.47),
    (-12,-21,27,-5,11,12,.54),
    (-11,-33,32,-10,14,10,.60),
    (-10,-40,36,-16,15,8,.65),
]
# Each finger has its own proximal joint, distal joint and fingertip.
# Three thumbs oppose the fingers behind the rail. Reach opens outwards.
# Open and planted poses share the web. The three phalanges turn in depth.
PINCH = [
    ([(24,-83,12), (38,-94,9), (52,-103,4)], [(23,-85,19), (34,-99,10), (50,-106,-2)]),
    ([(44,-70,15), (61,-77,11), (76,-77,6)], [(40,-79,24), (57,-81,11), (75,-77,-3)]),
    ([(48,-53,14), (64,-56,9), (78,-55,4)], [(48,-58,21), (64,-57,9), (76,-46,-4)]),
    ([(51,-34,11), (65,-36,6), (74,-33,0)], [(52,-35,18), (64,-33,7), (69,-17,-5)]),
    ([(17,-48,-17), (37,-63,-22), (51,-65,-16)], [(17,-48,-17), (34,-57,-24), (47,-60,-17)]),
]
RAKE = [
    ([(54,-61,17), (76,-62,12), (94,-47,6)], [(55,-68,21), (78,-66,11), (90,-50,-4)]),
    ([(63,-41,21), (80,-34,13), (88,-18,4)], [(60,-44,23), (78,-34,10), (81,-18,-3)]),
    ([(62,-21,18), (74,-12,10), (74,2,1)], [(60,-20,20), (71,-10,9), (68,1,-6)]),
    ([(57,-3,16), (61,10,8), (55,19,0)], [(54,2,17), (59,15,7), (53,22,-6)]),
    ([(23,-36,-18), (43,-44,-24), (54,-41,-17)], [(24,-31,-21), (41,-40,-25), (54,-36,-16)]),
]
REACH = [
    ([(-44,-58,10), (-41,-76,7), (-47,-86,3)], [(-40,-60,17), (-41,-75,9), (-39,-85,-5)]),
    ([(-24,-63,13), (-18,-82,8), (-24,-102,3)], [(-21,-67,21), (-18,-84,10), (-21,-96,-4)]),
    ([(1,-61,12), (10,-77,6), (9,-94,0)], [(-1,-63,20), (7,-80,9), (8,-90,-5)]),
    ([(20,-52,11), (22,-67,5), (33,-77,-1)], [(16,-55,17), (21,-67,7), (29,-75,-4)]),
    ([(-42,-19,3), (-55,-29,5), (-65,-42,6)], [(-40,-21,10), (-50,-33,14), (-57,-47,5)]),
]
TRACE = [
    ([(-12,-63,15), (0,-78,9), (15,-82,2)], [(-11,-64,21), (2,-76,11), (15,-75,-4)]),
    ([(13,-58,16), (31,-68,10), (49,-64,2)], [(16,-58,25), (35,-65,10), (47,-59,-4)]),
    ([(33,-42,23), (51,-42,14), (62,-34,1)], [(33,-42,27), (51,-41,16), (59,-33,1)]),
    ([(46,-24,17), (58,-26,12), (65,-18,0)], [(45,-24,22), (58,-24,13), (63,-16,-2)]),
    ([(6,-42,-15), (20,-51,-21), (34,-46,-15)], [(13,-37,-13), (29,-39,-17), (37,-33,-9)]),
]


def sculpt(name, palm, digits, contact, fan_angles, finger_widths, open_thumb=False):
    verts, uvs, faces, rows = [], [], [], []
    socket = 18 if open_thumb else 14

    def point(co, u, v=0):
        uvs.append((u, 1 - v))
        verts.append(Vector(co))
        return len(verts) - 1

    def bridge(a, b, thumb_socket=False):
        for i in range(len(a)):
            if thumb_socket and socket <= i < socket+2:
                continue
            j = (i+1) % len(a)
            faces.append((a[i], a[j], b[j], b[i]))

    for k, (x, y, ex, ey, z, depth, u) in enumerate(palm):
        ring = []
        for i in range(20):
            across = i if i <= 9 else 18 - i
            t = (across + 1.) / 10.
            side = 1 if i <= 9 else -1
            bulge = (1 - abs(2*t-1)**3)**.5
            ridge = 1.35 if k >= 5 and i % 2 and i < 9 else 0
            h = depth*side*bulge + ridge
            ring.append(point((x+(ex-x)*t, y+(ey-y)*t, z+h), u, ridge*.18))
        if rows:
            bridge(rows[-1], ring, k in (5,6))
        rows.append(ring)
    faces.append(tuple(reversed(rows[0])))

    edge = rows[-1]
    web = [edge[19]] + [point((verts[edge[i]]+verts[edge[18-i]])*.5, .65)
                       for i in (2,4,6)] + [edge[9]]
    roots = []
    for i in range(4):
        a = 2*i
        roots.append([edge[a], edge[a+1], edge[a+2], web[i+1],
                      edge[16-a], edge[17-a], edge[18-a], web[i]])
    roots.append([rows[k][(socket+j)%20] for k,j in ((4,0),(4,1),(4,2),(5,2),
                                                       (6,2),(6,1),(6,0),(5,0))])

    def finger(base, joints, index):
        bones = [base] + list(map(Vector, joints))
        directions = [(b-a).normalized() for a, b in zip(bones, bones[1:])]
        # Transport the web's cross section through the bends. A single
        # ring bisecting each knuckle avoids pinching the inside of a curl.
        web = roots[index]
        axis = (verts[web[3]]-verts[web[7]]).normalized()
        previous = axis.cross(verts[web[1]]-verts[web[5]]).normalized()
        profile = [(.36,5.65), (.65,5.08), (1.,5.53), (1.5,4.42), (2.,4.61),
                   (2.54,4.16), (2.80,3.56), (2.95,2.16), (3.,.68)]
        rings = []
        for distance, width in profile:
            b = min(int(distance), 2)
            pos = bones[b].lerp(bones[b+1], distance-b)
            tangent = directions[b]
            if distance in (1.,2.):
                tangent = (directions[b-1] + tangent).normalized()
            axis = previous.rotation_difference(tangent) @ axis
            normal = tangent.cross(axis).normalized()
            previous = tangent
            width *= finger_widths[index]
            ring = []
            for j in range(8):
                angle = (3-j)*pi/4
                ring.append(pos + width*(cos(angle)*axis + .86*sin(angle)*normal))
            rings.append(ring)
        # A narrow bevel on either side of each joint keeps the silhouette
        # from coming to a sharp point when the finger folds over the rail.
        for k, (distance, _) in enumerate(profile):
            cuts = ((.26,0.),(.07,.07),(0.,.26)) if distance in (1.,2.) else ((0.,0.),)
            for left, right in cuts:
                for j, pos in enumerate(rings[k]):
                    if left or right:
                        pos = pos*(1-left-right)+rings[k-1][j]*left+rings[k+1][j]*right
                    yield pos, distance + .4*(right-left), j

    labels = ['Index', 'Middle', 'Ring', 'Little', 'Thumb']
    chains, weights = [], []
    for i, (root, (opened, closed)) in enumerate(zip(roots, digits)):
        base = sum((verts[v] for v in root), Vector()) / len(root)
        chains.append([base] + list(map(Vector, opened)))
        first = len(verts)
        for pos, d, j in finger(base, opened, i):
            behind = i == 4 and not open_thumb
            index = point(pos, .65+d*.115, 1 if behind else (.24 if j == 1 and d < 1 else 0))
            weights.append((index, i, d))
        for k in range(first, len(verts), 8):
            ring = list(range(k, k+8))
            bridge(root, ring)
            root = ring
        faces.append(tuple(root))

    # Round only the join between palm and fingers. Keep the angular
    # phalanges, the silhouettes of the nails and all contact points intact.
    neighbors = [set() for _ in verts]
    for face in faces:
        for a,b in zip(face,face[1:]+face[:1]):
            neighbors[a].add(b)
            neighbors[b].add(a)
    for _ in range(2):
        rounded = verts.copy()
        for index in set().union(*roots):
            adjacent = neighbors[index]
            average = sum((verts[v] for v in adjacent),Vector())/len(adjacent)
            rounded[index] = verts[index].lerp(average,.53)
        verts = rounded

    def blender(p):
        return (p.x/100, -p.z/100, -p.y/100)

    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([blender(v) for v in verts], [], faces)
    mesh.polygons.foreach_set('use_smooth', [True]*len(mesh.polygons))
    uv = mesh.uv_layers.new()
    for loop in mesh.loops:
        uv.data[loop.index].uv = uvs[loop.vertex_index]
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    # Only guide directions are needed from the drawings. Godot obtains
    # the pivots and lengths from the bind pose and rotates each link.
    obj['contact_finger'] = contact
    obj['fan_angles'] = list(fan_angles)
    obj['rest_tips'] = [v/100 for p in (b[-1] for b in chains) for v in (p.x,-p.y,p.z)]
    obj['press'] = [v/100 for _, closed in digits for x,y,z in closed for v in (x,-y,z)]

    rig = bpy.data.armatures.new(name+'Bones')
    arm = bpy.data.objects.new(name+'Rig', rig)
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    arm.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    wrist = rig.edit_bones.new('Palm')
    wrist.head = (0,0,0)
    wrist.tail = (0,0,.26)
    # The palm is the contact frame. The taper trails from the wrist
    # independently so it can settle while the fingers hold the rail.
    cuff = rig.edit_bones.new('Cuff')
    cuff.head = (0,0,0)
    cuff.tail = blender(verts[0])
    cuff.parent = wrist
    for digit, chain in zip(labels, chains):
        parent = wrist
        for k, (a,b) in enumerate(zip(chain,chain[1:])):
            link = rig.edit_bones.new(digit+str(k))
            link.head, link.tail = blender(a), blender(b)
            link.parent = parent
            link.use_connect = k > 0
            parent = link
    bpy.ops.object.mode_set(mode='OBJECT')
    obj.parent = arm
    obj.modifiers.new('Grasp','ARMATURE').object = arm
    palm = obj.vertex_groups.new(name='Palm')
    palm.add(list(range(weights[0][0])), 1., 'REPLACE')
    sleeve = obj.vertex_groups.new(name='Cuff')
    for ring, influence in zip(rows,(1.,1.,.84,.35,.06)):
        palm.add(ring,1.-influence,'REPLACE')
        sleeve.add(ring,influence,'REPLACE')
    groups = [[obj.vertex_groups.new(name=label+str(k)) for k in range(3)] for label in labels]
    # Narrow dual-bone blends over the bevels, rigid shafts between them.
    for index, i, d in weights:
        # The web belongs mostly to the palm. Transfer the load across
        # two rings, keeping adjacent roots apart when fingers spread.
        web = .85 if d < .4 else (.34 if d < .7 else 0.)
        if web:
            palm.add([index],web,'REPLACE')
        proximal = max(0.,min(1.,.5+(1.-d)*2.9))
        distal = max(0.,min(1.,.5+(d-2.)*2.9))
        for group, w in zip(groups[i],(proximal,1.-proximal-distal,distal)):
            if w > 0.:
                group.add([index],w*(1.-web),'REPLACE')
    obj.select_set(True)


bpy.ops.object.select_all(action='DESELECT')
sculpt('Pinch', PINCH_PALM, PINCH, 1, (-20,-10,4,18), (1.,1.04,.96,.84,1.18))
sculpt('Rake', RAKE_PALM, RAKE, 0, (-13,-6,3,12), (1.04,1.08,1.,.89,1.18))
sculpt('Reach', REACH_PALM, REACH, 1, (-5,-2,2,4), (.91,.96,.89,.75,1.23), open_thumb=True)
sculpt('Trace', TRACE_PALM, TRACE, 0, (-11,3,3,3), (.99,1.03,.96,.87,1.14))
out = Path(__file__).resolve().parents[1] / 'preview/guilty/grasp.glb'
bpy.ops.export_scene.gltf(filepath=str(out), use_selection=True, export_format='GLB',
                          export_tangents=False, export_skins=True,
                          export_animations=False, export_materials='NONE', export_extras=True)
