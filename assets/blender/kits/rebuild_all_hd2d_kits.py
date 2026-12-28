"""Batch-upgrade ALL 15 Orth architectural & prop GLBs with:
  1. New TapNow Tap Nano 3 crisp Octopath pixel-art PBR textures (Nearest / Closest filtering)
  2. Automatic Vertex-Color Ambient Occlusion + Warm Ground-Contact Shadow/Moss Gradient (COLOR_0)
"""

import bpy, bmesh, math, os, sys, json
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _kit_lib import create_orth_palette, apply_world_uvs, KIT_BLEND_DIR, KIT_GLB_DIR

SHARED_BLEND_DIR = "/Volumes/T3/Games/demo/2.5d-game-demo/assets/blender/kits/shared"
SHARED_GLB_DIR   = "/Volumes/T3/Games/demo/2.5d-game-demo/assets/models/kits/shared"

MAT_NAME_TO_KEY = {
    "M_Orth_Plaster":      "plaster",
    "M_Orth_RoofTile":     "roof",
    "M_Orth_Timber":       "wood",
    "M_Orth_TimberDark":   "wood_dark",
    "M_Orth_StoneWall":    "stone",
    "M_Orth_StoneTrim":    "stone_trim",
    "M_Orth_FountainWater":"water",
    "M_Orth_WindowGlow":   "window_glow",
    "M_Orth_RoseGlass":    "rose_glass",
    "M_Orth_WroughtIron":  "iron",
    "M_Orth_GuildBlue":    "banner_blue",
    "M_Orth_BrassGold":    "gold_trim",
    "M_Orth_AwningStripe": "awning",
    "M_Orth_ForgeEmber":   "ember",
}


def bake_hd2d_vertex_ao(mesh_obj):
    """Writes warm ground-contact AO/moss tint + overhang under-eave shadow into vertex color layer 'Col' (glTF COLOR_0)."""
    mesh = mesh_obj.data
    col_attr = mesh.color_attributes.get("Col")
    if col_attr is None:
        col_attr = mesh.color_attributes.new(name="Col", type='BYTE_COLOR', domain='CORNER')

    bb = [mesh_obj.matrix_world @ Vector(v) for v in mesh_obj.bound_box]
    min_z = min(p.z for p in bb)
    # For buildings resting at Z=0, ground is 0.0; for bridges/wharf with piers below 0, deck/waterline grounding still works cleanly
    ground_z = 0.0 if min_z > -0.2 else min_z

    for poly in mesh.polygons:
        n = poly.normal
        # Downward faces (under roof eaves, balconies, arch vaults) get deep rich warm shadow!
        eave_ao = 0.70 if n.z < -0.35 else (0.88 if abs(n.z) < 0.25 else 1.0)
        for li in poly.loop_indices:
            vco = mesh.vertices[mesh.loops[li].vertex_index].co
            h_above = max(0.0, vco.z - ground_z)
            # Subtle mossy warm ground contact darkening over the bottom 0.85m
            g_t = min(1.0, h_above / 0.85)
            g_r = 0.72 + 0.28 * g_t
            g_g = 0.75 + 0.25 * g_t  # slight mossy green warmth near stones
            g_b = 0.68 + 0.32 * g_t
            # Slight subtle warm top-sun lift above 4m
            sun_lift = 1.0 + min(0.06, max(0.0, (vco.z - 3.5) * 0.012))
            r = min(1.0, g_r * eave_ao * sun_lift)
            g = min(1.0, g_g * eave_ao * sun_lift)
            b = min(1.0, g_b * eave_ao * sun_lift)
            col_attr.data[li].color = (r, g, b, 1.0)


def upgrade_blend_and_export(name: str, shared: bool = False):
    bdir = SHARED_BLEND_DIR if shared else KIT_BLEND_DIR
    gdir = SHARED_GLB_DIR if shared else KIT_GLB_DIR
    bpath = os.path.join(bdir, f"{name}.blend")
    gpath = os.path.join(gdir, f"{name}.glb")

    bpy.ops.wm.open_mainfile(filepath=bpath)
    new_palette = create_orth_palette()

    # Remap every mesh material slot to the brand-new HD-2D TapNow pixel-art PBR palette!
    studio = bpy.data.collections.get("_Studio_Lights_Cam")
    if studio:
        for o in list(studio.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        bpy.data.collections.remove(studio)

    mesh_objs = [o for o in bpy.data.objects if o.type == 'MESH' and len(o.data.polygons) > 0]
    for o in mesh_objs:
        for idx, m in enumerate(o.data.materials):
            if m is None:
                continue
            base_mname = m.name.split(".")[0]
            key = MAT_NAME_TO_KEY.get(base_mname)
            if key and key in new_palette:
                o.data.materials[idx] = new_palette[key]

    # Join cleanly into 1 mesh, bake HD-2D vertex AO + ground moss, and export GLB!
    bpy.ops.object.select_all(action='DESELECT')
    for o in mesh_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if len(mesh_objs) > 1:
        bpy.ops.object.join()
    merged = bpy.context.view_layer.objects.active
    merged.name = name
    merged.data.name = name + "_Mesh"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    bake_hd2d_vertex_ao(merged)

    tris = sum(max(1, len(p.vertices) - 2) for p in merged.data.polygons)
    bpy.ops.object.select_all(action='DESELECT')
    merged.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=gpath,
        export_format='GLB',
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials='EXPORT',
        export_animations=False,
    )
    return {"asset": name, "tris": tris, "bytes": os.path.getsize(gpath)}


if __name__ == "__main__":
    orth_assets = [
        "SM_Orth_GuildHall", "SM_Orth_Fountain", "SM_Orth_TownGate",
        "SM_Orth_Orphanage", "SM_Orth_Clocktower", "SM_Orth_Tavern",
        "SM_Orth_WharfCrane", "SM_Orth_Forge", "SM_Orth_ShopHouse",
        "SM_Orth_MarketStall", "SM_Orth_Windmill", "SM_Orth_ArchBridge",
    ]
    shared_props = [
        "SM_Shared_LampPost", "SM_Shared_Bench", "SM_Shared_CargoCluster",
    ]
    results = []
    for n in orth_assets:
        results.append(upgrade_blend_and_export(n, shared=False))
    for n in shared_props:
        results.append(upgrade_blend_and_export(n, shared=True))
    print("ALL_HD2D_KITS_UPGRADED:", json.dumps(results, indent=2))
