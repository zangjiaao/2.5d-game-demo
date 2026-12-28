"""Split SM_Orth_Windmill into two clean GLB hierarchy nodes:
  - Windmill_Tower (static stone plinth, timber A-frame trestle, rings, nacelle)
  - Windmill_Rotor (exact pivot at axle hub (0, -1.05, 7.48) so Godot rotates rotor.rotation.z cleanly!)

Run headless:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/split_windmill_rotor.py
"""

import os
import sys
import json
import bpy
from mathutils import Vector

ROOT = "/Volumes/T3/Games/demo/2.5d-game-demo"
sys.path.insert(0, os.path.join(ROOT, "assets/blender/kits"))
sys.path.insert(0, os.path.join(ROOT, "tools"))

from _kit_lib import create_orth_palette
from rebuild_all_hd2d_kits import MAT_NAME_TO_KEY, bake_hd2d_vertex_ao
from audit_fix_kit_geometry import audit_and_fix_mesh_object

ROTOR_PREFIXES = ("Hub", "Spoke_", "Sail_", "WheelRim_")
HUB_PIVOT = Vector((0.0, -1.05, 7.48))  # Exact axle center from build_windmill(): 0.98 + 6.2 + 0.30 = 7.48


def join_group(objs, name: str, pivot: Vector):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if len(objs) > 1:
        bpy.ops.object.join()
    merged = bpy.context.view_layer.objects.active
    merged.name = name
    merged.data.name = name + "_Mesh"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Bake Vertex-Color AO in world coordinates BEFORE shifting pivot!
    bake_hd2d_vertex_ao(merged)

    # Shift mesh vertices so object origin sits cleanly at `pivot`!
    if pivot.length > 1e-5:
        for v in merged.data.vertices:
            v.co -= pivot
        merged.data.update()
        merged.location = pivot

    col_attr = merged.data.color_attributes.get("Col")
    if col_attr is not None:
        merged.data.color_attributes.active_color = col_attr
        merged.data.color_attributes.render_color_index = merged.data.color_attributes.find("Col")
    return merged


def main():
    bpath = os.path.join(ROOT, "assets/blender/kits/orth/SM_Orth_Windmill.blend")
    gpath = os.path.join(ROOT, "assets/models/kits/orth/SM_Orth_Windmill.glb")
    bpy.ops.wm.open_mainfile(filepath=bpath)

    studio = bpy.data.collections.get("_Studio_Lights_Cam")
    if studio:
        for o in list(studio.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        bpy.data.collections.remove(studio)

    new_palette = create_orth_palette()
    tower_objs = []
    rotor_objs = []

    for o in list(bpy.data.objects):
        if o.type != 'MESH' or len(o.data.polygons) == 0:
            continue
        for idx, m in enumerate(o.data.materials):
            if m is None:
                continue
            key = MAT_NAME_TO_KEY.get(m.name.split(".")[0])
            if key and key in new_palette:
                o.data.materials[idx] = new_palette[key]
        audit_and_fix_mesh_object(o)
        if o.name.startswith(ROTOR_PREFIXES):
            rotor_objs.append(o)
        else:
            tower_objs.append(o)

    tower = join_group(tower_objs, "Windmill_Tower", Vector((0.0, 0.0, 0.0)))
    rotor = join_group(rotor_objs, "Windmill_Rotor", HUB_PIVOT)

    # Export BOTH Windmill_Tower and Windmill_Rotor in the same GLB!
    bpy.ops.object.select_all(action='DESELECT')
    tower.select_set(True)
    rotor.select_set(True)
    bpy.context.view_layer.objects.active = tower
    bpy.ops.export_scene.gltf(
        filepath=gpath,
        export_format='GLB',
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials='EXPORT',
        export_vertex_color='ACTIVE',
        export_animations=False,
    )
    print("WINDMILL_SPLIT_DONE:", json.dumps({
        "tower_tris": sum(max(1, len(p.vertices) - 2) for p in tower.data.polygons),
        "rotor_tris": sum(max(1, len(p.vertices) - 2) for p in rotor.data.polygons),
        "rotor_pivot_blender": [HUB_PIVOT.x, HUB_PIVOT.y, HUB_PIVOT.z],
        "glb": gpath,
    }, indent=2))


if __name__ == "__main__":
    main()
