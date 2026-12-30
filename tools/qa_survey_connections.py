"""Check cross-object contact in the unjoined survey maquette in Blender."""
import bpy
from mathutils.bvhtree import BVHTree

# qa_blender_assets analyzes the islands of each object in isolation.
# Also test whether the separate objects share a path to the foundations.
deps = bpy.context.evaluated_depsgraph_get()
objects = [o for o in bpy.context.scene.objects if o.type == 'MESH']
parent = {o: o for o in objects}
epsilon = .025


def root(o):
    while parent[o] != o:
        parent[o] = parent[parent[o]]
        o = parent[o]
    return o


def build(o):
    obj = o.evaluated_get(deps)
    pts = [obj.matrix_world @ v.co for v in obj.data.vertices]
    bounds = [(min(axis), max(axis)) for axis in zip(*pts)]
    tree = BVHTree.FromPolygons(pts, [f.vertices[:] for f in obj.data.polygons], epsilon=epsilon)
    return bounds, tree


# Sweep along X, then test only candidate pairs in world coordinates.
geometry = {obj: build(obj) for obj in objects}
active = {}
for obj in sorted(objects, key=lambda o: geometry[o][0][0][0]):
    bounds, tree = geometry[obj]
    for other in list(active):
        box, other_tree = active[other]
        if box[0][1]+2*epsilon < bounds[0][0]:
            del active[other]
            continue
        if any(b+2*epsilon < c or d+2*epsilon < a for (a,b),(c,d) in zip(bounds,box)):
            continue
        u,v = root(obj),root(other)
        if u != v and tree.overlap(other_tree):
            parent[u] = v
    active[obj] = bounds,tree
base = root(bpy.data.objects['Market and gate'])
loose = [obj.name for obj in objects if root(obj) != base]
assert not loose, loose
print(f'Survey contact check passed for {len(objects)} objects')


def parts(label):
    group = [o for o in objects if o.name.split('.')[0] == label]
    assert group, label
    return group


# A connected foundation alone does not guarantee a continuous paved fork.
fork = bpy.data.objects['Plaza west fork']
assert geometry[fork][1].overlap(geometry[bpy.data.objects['Round plaza']][1])
# The last tread and the underside of the paving share an edge, not volume.
for name in ('Cottage approach', 'Mill descent'):
    last = max(parts(name), key=lambda o: geometry[o][0][2][1])
    matches = [v for v in fork.data.vertices
               if any((v.co-w.co).length < .001 for w in last.data.vertices)]
    assert len(matches) == 2, (name,len(matches))

# Separate the entire suspended cage from the pier along its local axis.
def projections(group):
    for obj in group:
        for vertex in obj.data.vertices:
            p = obj.matrix_world @ vertex.co
            yield (196*p.x-68*p.y)/(196**2+68**2)**.5


gap = min(projections(parts('Cage frame')))-max(projections(parts('Main pier')))
assert gap > .45, gap

# Full swept radius in the vertical XZ plane, including the tip battens.
shaft = geometry[bpy.data.objects['Windshaft']][0]
x, z = (sum(shaft[i])/2 for i in (0,2))
sails = parts('Sailcloth')+parts('Sail stock')+parts('Batten')+parts('Trailing edge')
radius = max(((v.co.x-x)**2+(v.co.z-z)**2)**.5 for o in sails for v in o.data.vertices)
ground = geometry[bpy.data.objects['South windmill shelf']][0][2][1]
assert z-radius-ground > 2
front = min(geometry[o][0][1][0] for o in parts('Valley mill')+parts('Mill cap'))
assert max(geometry[o][0][1][1] for o in sails) < front
print(f'Fork connected, cage clearance {gap:.2f} m, rotor ground clearance {z-radius-ground:.2f} m')
