"""Blender 5.3 -b --factory-startup -P tools/build_town_terrain.py"""
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1] / "assets"
BLEND = ROOT / "blender"
# Only natural silhouettes and permanent plateaux. Drop the old stair landing.
PLATES = {
    "Upper_Orphanage": "Upper", "Middle_Tavern": "West",
    "Middle_Guild": "Central", "NE_CraneOutcrop": "Spur",
    "Lower_Market_FountainPlaza": "Lower",
}
ROCKS = ("West_MountainCliff_", "Town_AbyssCliffButtress_", "Abyss_OppositeCliff_",
         "Cliff_WatchButtress", "Cliff_ReturnButtress", "Cliff_WatchSpur",
         "Cliff_StepSpur", "Cliff_GateSpur", "Cliff_GateRoot", "WharfRim_Rock")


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


def plateau(obj, name):
    # Source top rings follow the perimeter. Square off shared lips so temporary
    # crossings meet the terrain flush; close the notches for the old stairs.
    # Keep the source winding and use only the flat top, not the retaining base.
    height = round(max(v.co.z for v in obj.data.vertices), 2)
    ring = [(round(v.co.x, 3), round(v.co.y, 3)) for v in obj.data.vertices if v.co.z > height - 0.01]
    if name == "Upper":
        ring = [(-21.9, 11.8), (-19.5, 10.45), (-15, 10.32), (-12.8, 11.45), (-10, 11), (-5.9, 11)] + ring[5:]
    elif name == "Central":
        # The guild forecourt projects over the market. Keep the stair lip straight.
        ring = ring[:3] + [(-5.8,-.8),(-2.2,-.8),(-.45,-1.45),(1.6,-1.24),
                            (4.8,2.3)] + [(4.9, 10.1), (1.3, 10.1), (-2.5, 11), (-9.5, 11)]
    elif name == "Spur":
        ring[1:3] = [(1.3, 10.1), (4.3, 10.1)]
    elif name == "West":
        ring[1:3] = [(-24.3, -3.4), (-13.6, -3.4)]
        ring = ring[:3] + [(-13.6, 3.1),(-14.25,5.4),(-13.95,8.2),(-16.7,10.8),(-22,10.9)] + ring[9:]
    elif name == "Lower":
        # A rounded east balcony for the fountain and an inset below the homes.
        ring = ring[:3] + [(-12,-21.1),(-8,-20.7),(-5,-18.6),(-2,-17.8),
                            (1,-19.3),(4,-19.8),(7,-18.7),(9,-16.4),
                            (12,-14.5),(12,-10.5),(10, -4.7),(6,-2.9),(4.8,-2.3),
                            (1.6,-1.24),(-.45,-1.45),(-2.2,-.8), (-5.8, -0.8), (-8, -0.1), (-8, 3),
                            (-9.5, 3), (-9.5, 7), (-13.6, 7), (-13.6, -3.4),
                            (-24.3, -3.4), (-25, -4)]
    bottom = {"Upper": -4, "Central": -8, "Spur": -8, "West": -9, "Lower": -12}[name]
    prism(obj, name, ring, bottom, height)


def prism(obj, name, ring, bottom, height):
    n = len(ring)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x, y, z) for z in (bottom, height) for x, y in ring], [],
                     [list(reversed(range(n))), list(range(n, 2*n))] +
                     [(i, (i+1)%n, n+(i+1)%n, n+i) for i in range(n)])
    obj.data = mesh
    obj.name = "Plateau_" + name


def finish(obj, plate):
    mesh = obj.data
    mesh.materials.clear()
    mesh.materials.append(rock)
    if plate:
        mesh.materials.append(grass)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    assert all(e.is_manifold for e in bm.edges), obj.name
    if bm.calc_volume(signed=True) < 0:
        bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    uv = mesh.uv_layers.active or mesh.uv_layers.new()
    for f in mesh.polygons:
        f.material_index = int(bool(plate) and f.normal.z > 0.99)
        # Tangent-plane projection, 128 art pixels per 3.2 m.
        u = Vector((1, 0, 0)) if abs(f.normal.z) > 0.99999 else Vector((0, 0, 1)).cross(f.normal).normalized()
        v = f.normal.cross(u)
        for i in f.loop_indices:
            p = mesh.vertices[mesh.loops[i].vertex_index].co
            uv.data[i].uv = (p.dot(u)/3.2, p.dot(v)/3.2)


bpy.ops.wm.read_factory_settings(use_empty=True)
with bpy.data.libraries.load(str(BLEND / "01_abyss_edge_town_textured.blend")) as (src, dst):
    dst.objects = [n for n in src.objects if n.startswith(ROCKS) or n.removeprefix("Terrace_") in PLATES]
rock = surface("Escarpment", "canyon_cliff.png")
grass = surface("Meadow", "sunlit_grass.png")
for obj in dst.objects:
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.update()
    obj.data = obj.data.copy()
    obj.data.transform(obj.matrix_world)
    obj.location = (0, 0, 0)
    obj.rotation_euler = (0, 0, 0)
    obj.scale = (1, 1, 1)
    obj.modifiers.clear()
    plate = PLATES.get(obj.name.removeprefix("Terrace_"))
    if plate:
        plateau(obj, plate)
    else:
        # Keep exposed peaks out of the traversable envelope.
        points = [v.co for v in obj.data.vertices]
        if obj.name.startswith("West_"):
            limit = -26.8 if min(p.y for p in points) < 10 else -22.6
            if min(p.y for p in points) > 17:
                limit = 22.1
                shift = max(0, limit - min(p.y for p in points))
                for p in points:
                    p.y += shift
            else:
                shift = min(0, limit - max(p.x for p in points))
                for p in points:
                    p.x += shift
        elif obj.name.startswith("Town_"):
            shift = min(0, -0.2 - max(p.z for p in points))
            for p in points:
                p.z += shift
        # Sink the bases into the abyss mist and flare the western foothills
        # inward below grade, keeping the original crowns clear of the meadow.
        for p in points:
            if p.z < 0:
                if obj.name.startswith("West_"):
                    p.x += min(6, -p.z)
                p.z *= 2.8
        # Recess the old buttresses behind the new descent.
        if obj.name.startswith(("Cliff_", "Town_", "WharfRim_")):
            shift = min(0, 11.8 - max(p.x for p in points))
            for p in points:
                p.x += shift
    finish(obj, plate)
# East / north / east switchback. Coordinates here are Blender XY, north = +Y.
for name, height, ring in [
    ("Winch", -4, [(12, -14.5), (16, -15.4), (21.5, -15.4), (23, -14),
                   (23, -10.5), (12, -10.5)]),
    ("Bend", -8, [(19, -10.5), (23, -10.5), (23, 0.5), (20.5, 1.4),
                  (17.5, 0), (17.5, -4), (19, -5)]),
    ("Grove", -12, [(23, -4), (28, -4.5), (33, -5), (36, -3), (36, 1),
                    (32, 2.5), (27, 1), (23, 0.5)]),
]:
    shelf = bpy.data.objects.new(name, bpy.data.meshes.new(name))
    bpy.context.scene.collection.objects.link(shelf)
    prism(shelf, name, ring, -32, height)
    finish(shelf, True)
bpy.data.orphans_purge(do_recursive=True)
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(BLEND / "TownTerrain.blend"), compress=True)
bpy.ops.export_scene.gltf(filepath=str(ROOT / "models/TownTerrain.glb"), export_animations=False)
