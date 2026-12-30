"""Blender 5.3 -b --factory-startup -P tools/build_town_terrain.py"""
from pathlib import Path
from math import sin, cos
import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[1] / "assets"
BLEND = ROOT / "blender"


def surface(name, filename):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(str(ROOT / "textures" / filename))
    tex.image.pack()
    tex.interpolation = "Closest"
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = 0.96
    mat.node_tree.links.new(tex.outputs[0], shader.inputs["Base Color"])
    return mat



# In Blender XY north is +Y. Straight shared edges are bridge or stair sockets.
WEST = [(-26,-1),(-23.6,-2.8),(-21,-3.4),(-17,-3.4),(-15,-2.85),(-13.6,-1.2)]
GUILD = [(-8,.1),(-6.65,-.51),(-5.8,-.8),(-2.2,-.8),(-.55,-1.87),
         (1.2,-1.94),(3,-1.32),(4.8,.45),(5.35,2.45)]
# Continuous southern apron. The long straight section receives the short stair.
SOUTH = [(-28,-22.6),(-23,-23.5),(-17,-22.7),(-12,-22),(-3,-22),
         (.35,-19.65),(2.55,-20.6),(4.65,-20.8)]
TERRACES = {
    "Woodland": (-1.2, [(-34,-28),(-33,-38),(-20,-41),(-5,-40),(3,-37),
                        (5,-30),(4.2,-26),(5.6,-23)] + list(reversed(SOUTH))),
    "Upper": (10.2, [(-24,15),(-22,12.4),(-20,11.8),(-17,11.64),(-14.6,11.45),
                    (-12.7,11.55),(-10,11),(-5.9,11),(-4.1,10.68),(-2.5,11.25),
                    (-1.2,12.7),(-.55,15.5),(-1,18.6),(-4,20.95),(-8.8,21.6),
                    (-13,24),(-18,24.5),(-23.5,22.7)]),
    "West": (4.6, WEST + [(-13.6,3.2),(-13.8,5.1),(-13.35,8.4),(-16.4,10.55),
                          (-19,11.28),(-23,10.4),(-25.6,8.2),(-28,7.35),(-30,4.2),
                          (-29.4,1.3)]),
    "Central": (5.2, GUILD + [(7.7,2.95),(8.55,4.25),(8.38,5.6),(7.1,6.42),
                              (4.65,6.85),(4.46,10.1),(1.3,10.1),(-2.5,11),
                              (-9.5,11),(-9.5,3),(-8,3)]),
    "Spur": (6.6, [(.54,12.2),(1.3,10.1),(4.46,10.1),(5.75,9.24),(7.7,9.65),
                   (8.66,11.4),(7.65,13.9),(6.95,16.35),(4.85,17.72),(2.3,17.9),(.33,16.62)]),
    "Lower": (0, [(-29,-9),(-28.8,-14),(-30.2,-18.5)] + SOUTH + [
                  (6.88,-20.29),(8.63,-19.17),
                  (9.58,-17.25),(9.83,-15.83),(12,-14.5),(12,-10.5),(11.15,-8.62),
                  (11.46,-6.24),(9.1,-4.15),(6.55,-3.89),(5.49,-2.16)]
                 + list(reversed(GUILD)) + [(-8,3),(-9.5,3),(-9.5,7),(-13.6,7)]
                 + list(reversed(WEST)) + [(-28,-3.3),(-28.2,-6.8)]),
    "Winch": (-4, [(12,-14.5),(16,-15.4),(21.5,-15.4),(23,-14),(23,-10.5),
                   (19,-10.5),(16.5,-10.12),(12,-10.5)]),
    "Bend": (-8, [(19,-10.5),(23,-10.5),(23,.5),
                  (20.5,1.4),(17.5,0),(17.5,-4),(19,-5)]),
    "Grove": (-12, [(23,-4),(28,-4.5),(33,-5),(36,-3),(36,1),(32,2.5),(27,1),(23,.5)]),
}


def loft(name, sections):
    # Keep the caps planar. Triangulate twisted rock facets before UV projection.
    n = len(sections[0])
    vertices = [p for section in sections for p in section]
    last = len(vertices)-n
    faces = [list(reversed(range(n))), list(range(last,last+n))]
    for row in range(0,last,n):
        for i in range(n):
            a, b = row+i, row+(i+1)%n
            faces.extend([(a,b,b+n), (a,b+n,a+n)])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def terrace(name, height, ring):
    # Recessed strata below the coping. Bring the rock back to the contact
    # line at street level, without extending into the navigable space.
    sections = []
    for depth, inset, relief in [(0,0,0),(.19,.015,0),(.24,.065,0),(.78,.065,0),
                                 (.9,.03,0),(1.35,.32,.09),(2.48,.55,.22),
                                 (2.72,.36,.12),(3.94,.22,.14),(4.6,0,0),
                                 (7,.04,.03),(10.2,0,0),(15,.4,.28),(29,.41,.18),(46,.08,0)]:
        row = []
        for i, (x,y) in enumerate(ring):
            p = Vector((x,y))
            tangent = (p-Vector(ring[i-1])).normalized() + (Vector(ring[(i+1)%len(ring)])-p).normalized()
            inward = Vector((-tangent.y,tangent.x)).normalized()
            shift = inset+relief*sin(i*3.85+depth)
            # Avoid folding the short inside corners at bridge abutments.
            if name in ("Lower","Central","West") and -15 < x < 6 and y > -4:
                shift = min(.18,shift)
            q = p + inward*shift
            row.append((q.x,q.y,height-depth+relief*cos(x*2+y)))
        sections.append(row)
    finish(loft("Plateau_"+name, sections), True, height)


def massif(name, outline, summit, lean):
    sections = []
    highland = name in ("West_Ridge","North_Ridge","Highland","Far_Rim")
    for z, scale, rough in [(-49,1.22,0),(-13,1.08,1),(0,1,1),(.32,.98,.5),
                             (.54,.91,.8),(.62,.95,.6),(.88,.79,.32),(1,.72,0)]:
        row = []
        for i,(x,y) in enumerate(outline):
            t = max(0,z)
            crest = summit
            if highland:
                crest *= 1 + .19*sin(2.28*i) + .11*sin(i*4.83)
            row.append((x+lean[0]*t+(scale-1)*sin(i*4)*2,
                        y+lean[1]*t+(scale-1)*sin(i*3)*2,
                        (crest*z if z>0 else z)+rough*sin(i*8)*min(1.8, summit*.12)))
        sections.append(row)
    finish(loft(name,sections),False)


def finish(obj, plate, height=0):
    mesh = obj.data
    mesh.materials.clear()
    mesh.materials.append(rock)
    mesh.materials.append(grass)
    if plate:
        mesh.materials.append(wall)
        mesh.materials.append(coping)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    if not plate:
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts)>3])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    assert all(e.is_manifold for e in bm.edges), obj.name
    if bm.calc_volume(signed=True) < 0:
        bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    faces = [list(f.vertices) for f in mesh.polygons]
    tree = BVHTree.FromPolygons([v.co for v in mesh.vertices], faces)
    for a,b in tree.overlap(tree):
        assert set(faces[a]).intersection(faces[b]), (obj.name, a, b)
    tint = mesh.color_attributes.new(name="Strata", type="BYTE_COLOR", domain="CORNER")
    mesh.color_attributes.active_color = tint
    uv = mesh.uv_layers.active or mesh.uv_layers.new()
    for f in mesh.polygons:
        depth = height - f.center.z
        if plate and depth < .91:
            f.material_index = 1 if depth < .001 else (2 if .24 < depth < .78 else 3)
        elif not plate and f.normal.z > .9:
            f.material_index = 1
        # Tangent-plane projection, 128 art pixels per 3.2 m.
        u = Vector((1, 0, 0)) if abs(f.normal.z) > 0.99999 else Vector((0, 0, 1)).cross(f.normal).normalized()
        v = f.normal.cross(u)
        for i in f.loop_indices:
            p = mesh.vertices[mesh.loops[i].vertex_index].co
            shade = 1.0
            if f.material_index == 0:
                shade = (.78 + .12*sin(p.x*1.53 + p.y*.8) + .08*sin(p.z*1.75))
                shade *= max(.46, min(1, 1+p.z*.035))
            tint.data[i].color = (shade, shade, min(1, .12+shade*.88), 1)
            uv.data[i].uv = (p.dot(u)/3.2, p.dot(v)/3.2)


bpy.ops.wm.read_factory_settings(use_empty=True)

rock = surface("Escarpment", "hd2d_pbr/hd2d_cliff_albedo.png")
grass = surface("Meadow", "sunlit_grass.png")
wall = surface("Retaining", "hd2d_pbr/hd2d_stone_wall_albedo.png")
coping = surface("Coping", "beauty_corner/bc_stone_calm_albedo.png")
for name, (height, ring) in TERRACES.items():
    terrace(name, height, ring)

# A stepped L-shaped upland ties the western slopes into the northern ridge.
massif("West_Ridge", [(-46,-25),(-34,-22),(-27.95,-15),(-29.2,-10),(-28.7,-5),(-27.9,0),
                      (-29,5),(-24,10),(-19,14),(-21,23),(-28,29),(-46,33)], 9, (-6,1))
massif("North_Ridge", [(-46,15),(-27,13),(-23,19),(-17,22),(-12,21),(-6,20),
                       (-2,19),(3,22),(8,25),(5,33),(-8,42),(-28,38),(-46,43)], 16, (-3,6))
massif("Highland", [(-57,-18),(-40,-10),(-35,3),(-39,9),(-33,17),(-31,27),
                    (-14,33),(-3,38),(-12,54),(-56,53)], 27, (-3,4))
massif("Far_Rim", [(36,55),(23,47),(27,41),(39,33),(47,31),(57,18),
                   (58,6),(64,-10),(78,-8),(82,49),(61,63)], 15, (7,6))
# Lower shelves hug the exposed faces, below the playable lips.
massif("Lookout_Foot", [(4,3),(6.8,1.85),(8.6,2.28),(9.3,4),(8.6,5.35),(6,5.9),(4,5)],
       2.4, (-.4,.3))
massif("Watch_Foot", [(5,10),(7.8,8.3),(9.2,9.4),(10,11.8),(8.5,13.1),(6,14)],
       3.8, (-.3,.4))
massif("West_Foothill", [(-35,-9),(-30,-8),(-28,-4),(-26,0),(-27,5),(-31,8),(-36,7)],
       3.5, (-1,1))
massif("North_Saddle", [(-18,8),(-14,6),(-10,7),(-8,8),(-8,15),(-15,17)],
       4.35, (0,1.5))
# Scenic continuation beyond the path boundary, below the playable meadow.
terrace("Backdrop", -1.26, [(-56,-23),(-55,-85),(3,-85),(7,-46),(6,-32),
                              (4,-28),(-10,-27),(-25,-25)])
bpy.data.objects["Plateau_Backdrop"].name = "Southern_Horizon"
bpy.data.orphans_purge(do_recursive=True)
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(BLEND / "TownTerrain.blend"), compress=True)
bpy.ops.export_scene.gltf(filepath=str(ROOT / "models/TownTerrain.glb"), export_animations=False, export_vertex_color="ACTIVE")
