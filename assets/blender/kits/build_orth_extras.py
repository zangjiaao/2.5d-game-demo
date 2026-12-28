"""Build 3 extra Route B modular environment props for Orth & Shared Kit:
  1. SM_Orth_ArchBridge.glb  — Sculpted stone arch bridge (deck top at Z=0, arch piers down to Z=-3.8)
  2. SM_Shared_Bench.glb     — Crafted wood & wrought-iron street bench (min_z=0)
  3. SM_Shared_CargoCluster.glb — Delver wooden crates, oak barrel & rope bundle (min_z=0)
"""

import bpy, bmesh, math, os, sys, json
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _kit_lib import (
    reset_kit_scene, create_orth_palette, add_box, add_cyl,
    apply_world_uvs, KIT_BLEND_DIR, KIT_GLB_DIR
)

SHARED_BLEND_DIR = "/Volumes/T3/Games/demo/2.5d-game-demo/assets/blender/kits/shared"
SHARED_GLB_DIR   = "/Volumes/T3/Games/demo/2.5d-game-demo/assets/models/kits/shared"
os.makedirs(SHARED_BLEND_DIR, exist_ok=True)
os.makedirs(SHARED_GLB_DIR, exist_ok=True)


def save_and_export(name, col, shared=False):
    apply_world_uvs(col)
    bdir = SHARED_BLEND_DIR if shared else KIT_BLEND_DIR
    gdir = SHARED_GLB_DIR if shared else KIT_GLB_DIR
    bpath = os.path.join(bdir, f"{name}.blend")
    gpath = os.path.join(gdir, f"{name}.glb")
    bpy.ops.wm.save_as_mainfile(filepath=bpath)

    studio = bpy.data.collections.get("_Studio_Lights_Cam")
    if studio:
        for o in list(studio.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        bpy.data.collections.remove(studio)

    objs = [o for o in col.objects if o.type == 'MESH' and len(o.data.polygons) > 0]
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.ops.object.join()
    merged = bpy.context.view_layer.objects.active
    merged.name = name
    merged.data.name = name + "_Mesh"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    bb = [merged.matrix_world @ Vector(v) for v in merged.bound_box]
    dims = (
        round(max(p.x for p in bb) - min(p.x for p in bb), 2),
        round(max(p.y for p in bb) - min(p.y for p in bb), 2),
        round(max(p.z for p in bb) - min(p.z for p in bb), 2),
    )
    min_z = round(min(p.z for p in bb), 4)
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
    return {"asset": name, "tris": tris, "mats": len(merged.data.materials), "dims_m": dims, "min_z": min_z, "glb": gpath}


def build_arch_bridge():
    col, _ = reset_kit_scene("SM_Orth_ArchBridge")
    M = create_orth_palette()
    # Deck top flush at Z=0.0, spans X in [-3.4..+3.4] (6.8m), Y in [-1.85..+1.85] (3.7m)
    SPAN = 6.8
    W = 3.7
    # Cobble roadway deck slab (top at Z=0.0)
    add_box("Bridge_Deck", col, (0, 0, -0.22), (SPAN, W - 0.50, 0.44), M["stone_trim"], bevel=0.03)
    # Massive left & right stone abutment piers descending to Z=-3.85
    for sx in (-1, 1):
        add_box(f"Bridge_Pier_{sx}", col, (sx * 2.65, 0, -2.05), (1.50, W, 3.60), M["stone"], bevel=0.05)
        add_box(f"Bridge_PierBase_{sx}", col, (sx * 2.65, 0, -3.65), (1.72, W + 0.22, 0.44), M["stone_trim"], bevel=0.04)

    # Sculpted stone arch barrel + protruding voussoir stone ring on both faces!
    arch_r = 2.05
    arch_cz = -2.55
    n_seg = 11
    for i in range(n_seg):
        a0 = math.radians(12 + i * (156.0 / n_seg))
        a1 = math.radians(12 + (i + 1) * (156.0 / n_seg))
        am = 0.5 * (a0 + a1)
        ax = math.cos(am) * arch_r
        az = arch_cz + math.sin(am) * arch_r
        seg_len = 2.0 * arch_r * math.sin(0.5 * (a1 - a0)) + 0.14
        rot_y = math.degrees(am - math.pi * 0.5)
        # Main vault stone
        add_box(f"ArchVault_{i}", col, (ax, 0, az), (seg_len, W - 0.16, 0.46), M["stone"], (0, -rot_y, 0))
        # Spandrel infill between arch curve and deck Z=-0.35
        sp_h = max(0.20, (-0.30) - (az + 0.12))
        add_box(f"Spandrel_{i}", col, (ax, 0, az + 0.12 + sp_h * 0.5), (seg_len * 0.96, W - 0.20, sp_h), M["stone"])
        # Carved protruding voussoir stones on South (-Y) & North (+Y) facades
        for sy in (-1, 1):
            is_key = (i == n_seg // 2)
            vh = 0.62 if is_key else 0.48
            add_box(f"Voussoir_{i}_{sy}", col, (ax, sy * (W * 0.5 + 0.02), az), (seg_len * 0.88, 0.22, vh), M["stone_trim"], (0, -rot_y, 0), bevel=0.02)

    # Flanking carved stone parapet walls (North +Y, South -Y) + corner stone bollards
    for sy in (-1, 1):
        py = sy * (W * 0.5 - 0.20)
        add_box(f"Parapet_{sy}", col, (0, py, 0.46), (SPAN, 0.36, 0.92), M["stone"], bevel=0.03)
        add_box(f"ParapetCap_{sy}", col, (0, py, 0.98), (SPAN + 0.16, 0.46, 0.16), M["stone_trim"], bevel=0.03)
        add_box(f"DeckCornice_{sy}", col, (0, sy * (W * 0.5 + 0.04), -0.18), (SPAN + 0.12, 0.22, 0.24), M["stone_trim"], bevel=0.02)
        for bx in (-3.1, 0.0, 3.1):
            add_box(f"Bollard_{sy}_{bx}", col, (bx, py, 0.62), (0.50, 0.50, 1.24), M["stone_trim"], bevel=0.04)

    return save_and_export("SM_Orth_ArchBridge", col, shared=False)


def build_bench():
    col, _ = reset_kit_scene("SM_Shared_Bench")
    M = create_orth_palette()
    W = 1.95
    # Forged iron side frames
    for sx in (-1, 1):
        x = sx * 0.78
        add_box(f"LegF_{sx}", col, (x, -0.22, 0.24), (0.08, 0.08, 0.48), M["iron"])
        add_box(f"LegB_{sx}", col, (x,  0.22, 0.48), (0.08, 0.08, 0.96), M["iron"], (-10, 0, 0))
        add_box(f"SeatArm_{sx}", col, (x, 0.0, 0.46), (0.08, 0.54, 0.07), M["iron"])
        add_box(f"ArmRest_{sx}", col, (x, -0.02, 0.68), (0.09, 0.52, 0.07), M["wood_dark"], bevel=0.01)
        add_box(f"ArmPost_{sx}", col, (x, -0.22, 0.56), (0.07, 0.07, 0.24), M["iron"])
    # Warm timber seat slats & angled backrest planks
    for iy, y in enumerate((-0.18, -0.02, 0.14)):
        add_box(f"SeatPlank_{iy}", col, (0, y, 0.50), (W, 0.13, 0.05), M["wood"], bevel=0.01)
    for iz, (y, z) in enumerate(((0.24, 0.72), (0.27, 0.88))):
        add_box(f"BackPlank_{iz}", col, (0, y, z), (W, 0.05, 0.13), M["wood"], (-12, 0, 0), bevel=0.01)
    return save_and_export("SM_Shared_Bench", col, shared=True)


def build_cargo_cluster():
    col, _ = reset_kit_scene("SM_Shared_CargoCluster")
    M = create_orth_palette()
    # Large delver shipping crate + wooden banding
    add_box("Crate_Big", col, (-0.38, 0.10, 0.45), (0.90, 0.82, 0.90), M["wood"], (0, 0, 8), bevel=0.02)
    add_box("Crate_BigBand", col, (-0.38, 0.10, 0.45), (0.94, 0.86, 0.14), M["wood_dark"], (0, 0, 8))
    # Small angled top crate
    add_box("Crate_Top", col, (-0.42, 0.14, 1.16), (0.56, 0.54, 0.52), M["wood_dark"], (0, 0, -18), bevel=0.02)
    # Twin oak supply barrels with iron hoops
    for name, bx, by, bh, r in [("Barrel_A", 0.52, 0.18, 0.86, 0.34), ("Barrel_B", 0.34, -0.46, 0.76, 0.30)]:
        add_cyl(name, col, (bx, by, bh * 0.5), r, r * 0.94, bh, 12, M["wood"])
        add_cyl(name + "_H1", col, (bx, by, bh * 0.25), r + 0.02, r + 0.02, 0.07, 12, M["iron"])
        add_cyl(name + "_H2", col, (bx, by, bh * 0.75), r + 0.02, r + 0.02, 0.07, 12, M["iron"])
    # Rolled expedition sack
    add_cyl("ExpeditionSack", col, (-0.32, -0.52, 0.24), 0.26, 0.22, 0.62, 10, M["plaster"], (0, 85, 25))
    return save_and_export("SM_Shared_CargoCluster", col, shared=True)


if __name__ == "__main__":
    res = [build_arch_bridge(), build_bench(), build_cargo_cluster()]
    print("EXTRAS_DONE:", json.dumps(res, indent=2))
