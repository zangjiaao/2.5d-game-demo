"""Check cross-object contact in the unjoined survey maquette in Blender."""
from math import cos, sin, radians
from mathutils import Vector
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


# Cast against terrain alone. The landmark layer, roads and platforms must
# never supply their own ground support.

scene = bpy.context.scene
terrain = list(bpy.data.collections['01 • Contours'].objects)
terrain.extend(scene.objects[n] for n in ('Cottage garden','Switchback buttress','West stair landing'))
for obj in objects:
    faces = [set(f.vertices) for f in obj.data.polygons]
    tree = BVHTree.FromPolygons([v.co for v in obj.data.vertices],
                                [f.vertices[:] for f in obj.data.polygons])
    assert all(faces[i] & faces[j] for i,j in tree.overlap(tree)), obj.name


def check_ground(name, x, y, z):
    origin = Vector((x,y,60))
    highest = max((hit[0].z for obj in terrain
                   if (hit := geometry[obj][1].ray_cast(origin, Vector((0,0,-1))))[0] is not None),
                  default=-1)
    assert abs(highest-z) < .12, (name, x, y, z, highest)


roads = {'Round plaza','Market road','Plaza west fork','Entry court','Cloister walk',
         'Entrance','West lane','Mill path','Guild road','East road','Gate threshold','Valley track',
         'Quay threshold','Upper threshold','Garden threshold','Cottage garden path','Inn landing','Guild landing','Tower landing','Bridge approach'}
samples = 0
for obj in objects:
    if obj.name.split('.')[0] not in roads:
        continue
    z = geometry[obj][0][2][0]
    for face in obj.data.polygons:
        if face.normal.z < .999:
            continue
        # Work inside each triangle, including at concave stair junctions.
        for index in face.vertices:
            for t in (.02,.25,.6,1):
                x,y,_ = obj.data.vertices[index].co.lerp(face.center,t)
                check_ground(obj.name,x,y,z)
                samples += 1

# Provisional envelopes from the architecture sheet, not building assets.
# Centre in survey pixels, width and depth in metres, clockwise yaw, elevation.
sites = [
    ('Manor',245,151,20,9,-29,40),
    ('Clock tower',462,267,15,15,0,35),
    ('West mill',95,295,14,14,0,30.2),
    ('East mill',584,269,14,14,0,30),
    ('Forge',121,548,12,10,0,25),
    ('Shop',235,683,10,9,79,25),
    ('Cottage',309,832,8,7,-37,18),
    ('East house',372,596,8,7,74,25),
]
for name,u,v,w,d,angle,z in sites:
    a = radians(angle)
    for i in range(-w,w+1):
        for j in range(-d,d+1):
            x = (u-350)/8 + (i*cos(a)-j*sin(a))/2
            y = (500-v)/8 - (i*sin(a)+j*cos(a))/2
            check_ground(name,x,y,z)
print(f'Terrain check passed for {samples} street samples and {len(sites)} building envelopes')


# Ground support alone misses treads buried under a taller terrace. Test
# all upper triangles, from their centres to just inside each corner.
walk_surfaces = {
    'Mill rise', 'Grand flight', 'Guild steps', 'Inn steps', 'East court',
    'Outer west', 'Mill descent', 'Gate descent', 'Cottage approach',
    'Garden switchback', 'Wall stair', 'Upper access', 'Lower access',
    'Gate approach', 'Main pier', 'Lift landing', 'Cliff gallery',
}
seen = set()
buried = {}
count = 0
samples = 0
for obj in objects:
    label = obj.name.split('.')[0]
    if label not in walk_surfaces:
        continue
    count += 1
    for face in obj.data.polygons:
        if face.normal.z < .99:
            continue
        seen.add(label)
        for index in face.vertices:
            for t in (.02,.25,.6,1):
                p = obj.data.vertices[index].co.lerp(face.center,t)
                origin = Vector((p.x,p.y,60))
                samples += 1
                for rock in terrain:
                    hit = geometry[rock][1].ray_cast(origin, Vector((0,0,-1)))[0]
                    if hit is not None and hit.z > p.z+.04:
                        buried.setdefault(obj.name,(rock.name,tuple(p),hit.z))
assert seen == walk_surfaces, walk_surfaces-seen
assert not buried, buried
print(f'Clear of terrain: {count} stair and deck pieces, {samples} samples')
