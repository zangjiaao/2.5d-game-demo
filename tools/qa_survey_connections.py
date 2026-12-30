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
