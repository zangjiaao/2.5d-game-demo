"""Batch builder for Call of the Abyss — Orth Cliffside Town & Shared Modular Kit (Route B).

Run headless via:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python build_orth_kit_batch.py

Every exported .glb:
  - Origin at exact ground bottom-center (0, 0, 0), min_z == 0.000
  - Front facade faces -Y in Blender (= +Z facing player camera in Godot)
  - 1 single merged multi-material mesh (visual only; Godot provides clean airtight collisions)
  - World-scale face-normal UVs (roof tiles run down-slope, stone courses horizontal)
"""

import bpy, bmesh, math, os, sys, json
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _kit_lib import (
    reset_kit_scene, create_orth_palette, add_box, add_cyl,
    add_gable_prism, add_pitched_roof_slabs, apply_world_uvs,
    KIT_BLEND_DIR, KIT_GLB_DIR
)

SHARED_BLEND_DIR = "/Volumes/T3/Games/demo/2.5d-game-demo/assets/blender/kits/shared"
SHARED_GLB_DIR   = "/Volumes/T3/Games/demo/2.5d-game-demo/assets/models/kits/shared"
os.makedirs(SHARED_BLEND_DIR, exist_ok=True)
os.makedirs(SHARED_GLB_DIR, exist_ok=True)


def add_framed_window(col, M, name, pos, rot_z_deg=0, w=0.92, h=1.15, shutters=True):
    rad = math.radians(rot_z_deg)
    c, s = math.cos(rad), math.sin(rad)
    def l2w(lx, ly, lz):
        return (pos[0] + lx*c - ly*s, pos[1] + lx*s + ly*c, pos[2] + lz)
    add_box(f"{name}_Glass",  col, l2w(0, -0.02, 0), (w, 0.08, h), M["window_glow"], (0,0,rot_z_deg))
    add_box(f"{name}_Sill",   col, l2w(0, -0.10, -h*0.5 - 0.06), (w + 0.24, 0.22, 0.12), M["stone_trim"], (0,0,rot_z_deg), bevel=0.02)
    add_box(f"{name}_Header", col, l2w(0, -0.08,  h*0.5 + 0.06), (w + 0.20, 0.16, 0.14), M["wood_dark"], (0,0,rot_z_deg))
    add_box(f"{name}_MullV",  col, l2w(0, -0.07, 0), (0.07, 0.06, h), M["wood_dark"], (0,0,rot_z_deg))
    add_box(f"{name}_MullH",  col, l2w(0, -0.07, 0.04), (w, 0.06, 0.07), M["wood_dark"], (0,0,rot_z_deg))
    if shutters:
        for side in (-1, 1):
            add_box(f"{name}_Shut{side}", col, l2w(side*(w*0.5 + 0.18), -0.06, 0), (0.34, 0.07, h), M["wood"], (0,0,rot_z_deg))


def add_wall_lantern(col, M, name, pos, face_y=-1):
    x, y, z = pos
    add_box(f"{name}_Arm",  col, (x, y + face_y*0.24, z + 0.26), (0.07, 0.44, 0.07), M["iron"])
    add_cyl(f"{name}_Cap",  col, (x, y + face_y*0.42, z + 0.16), 0.19, 0.06, 0.12, 6, M["iron"])
    add_cyl(f"{name}_Glow", col, (x, y + face_y*0.42, z - 0.04), 0.14, 0.12, 0.28, 6, M["window_glow"])
    add_cyl(f"{name}_Bot",  col, (x, y + face_y*0.42, z - 0.20), 0.16, 0.08, 0.08, 6, M["iron"])


def save_and_export_single_mesh(name, col, shared=False):
    apply_world_uvs(col)
    bdir = SHARED_BLEND_DIR if shared else KIT_BLEND_DIR
    gdir = SHARED_GLB_DIR if shared else KIT_GLB_DIR
    bpath = os.path.join(bdir, f"{name}.blend")
    gpath = os.path.join(gdir, f"{name}.glb")
    bpy.ops.wm.save_as_mainfile(filepath=bpath)

    # Remove studio helper collection before joining & exporting cleanly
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
    min_z = min(p.z for p in bb)
    dims = (
        round(max(p.x for p in bb) - min(p.x for p in bb), 2),
        round(max(p.y for p in bb) - min(p.y for p in bb), 2),
        round(max(p.z for p in bb) - min(p.z for p in bb), 2),
    )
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
    return {
        "asset": name, "tris": tris, "mats": len(merged.data.materials),
        "dims_m": dims, "min_z": round(min_z, 4), "bytes": os.path.getsize(gpath),
        "glb": gpath
    }


# =========================================================================
# 1. SM_Orth_Orphanage — 晨星孤儿院主楼 (Grand 2-Story Hall + Front Gable Wing + Dormers!)
# =========================================================================
def build_orphanage():
    col, _ = reset_kit_scene("SM_Orth_Orphanage")
    M = create_orth_palette()
    W, D, H, RIDGE = 10.8, 5.8, 4.9, 3.3
    PL = 0.68

    # Stone plinth + broad welcoming entry steps at X=+1.8 (front gable entrance)
    add_box("Plinth", col, (0, 0, PL*0.5), (W+0.32, D+0.32, PL), M["stone"], bevel=0.05)
    add_box("PlinthCap", col, (0, 0, PL+0.06), (W+0.42, D+0.42, 0.14), M["stone_trim"], bevel=0.03)
    # Main 2-story plaster hall + gable end walls
    add_box("MainBody", col, (0, 0, PL + (H-PL)*0.5), (W, D, H-PL), M["plaster"], bevel=0.02)
    add_gable_prism("MainGableInfill", col, (0, 0, H), W-0.08, D-0.08, RIDGE-0.08, M["plaster"], 0.0, 0.0, ridge_along_x=True)
    add_pitched_roof_slabs("MainRoof", col, (0, 0, H-0.04), W, D, RIDGE, M["roof"], M["wood_dark"],
                           overhang_x=0.58, overhang_y=0.58, thick=0.22, ridge_along_x=True)

    # Projecting Front-Right Gable Entrance Wing (signature silhouette from panorama!)
    wx, ww, wd = 2.6, 3.8, 1.45
    wy = -D*0.5 - wd*0.5 + 0.10
    add_box("Wing_Plinth", col, (wx, wy, PL*0.5), (ww+0.28, wd+0.24, PL), M["stone"], bevel=0.04)
    add_box("Wing_Body", col, (wx, wy, PL + (H-PL)*0.5), (ww, wd, H-PL), M["plaster"], bevel=0.02)
    add_gable_prism("Wing_Gable", col, (wx, wy + 0.6, H), ww-0.08, wd+1.4, 2.95, M["plaster"], 0.0, 0.0, ridge_along_x=False)
    add_pitched_roof_slabs("Wing_Roof", col, (wx, wy + 0.6, H-0.04), ww, wd+1.4, 3.00, M["roof"], M["wood_dark"],
                           overhang_x=0.48, overhang_y=0.45, thick=0.20, ridge_along_x=False)

    # 2 Cozy Pitched Roof Dormers on left roof slope!
    for dx in (-3.2, -0.6):
        dy = -D*0.30
        dz = H + 1.35
        add_box(f"Dormer_Box_{dx}", col, (dx, dy, dz), (1.35, 1.65, 1.30), M["plaster"])
        add_gable_prism(f"Dormer_Gable_{dx}", col, (dx, dy, dz + 0.65), 1.32, 1.62, 0.80, M["plaster"], 0, 0, ridge_along_x=False)
        add_pitched_roof_slabs(f"Dormer_Roof_{dx}", col, (dx, dy, dz + 0.62), 1.35, 1.68, 0.85, M["roof"], M["wood_dark"],
                               overhang_x=0.24, overhang_y=0.28, thick=0.14, ridge_along_x=False)
        add_framed_window(col, M, f"Dormer_Win_{dx}", (dx, dy - 0.82, dz + 0.05), 0, w=0.72, h=0.82, shutters=False)

    # Timber framing beams, corner quoins & twin stone chimneys
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(f"CornerPost_{sx}_{sy}", col, (sx*(W*0.5+0.03), sy*(D*0.5+0.03), PL+(H-PL)*0.5), (0.26, 0.26, H-PL), M["wood_dark"])
            for qz in (1.05, 1.65, 2.25):
                add_box(f"Quoin_{sx}_{sy}_{qz}", col, (sx*(W*0.5+0.06), sy*(D*0.5+0.06), qz), (0.34, 0.34, 0.32), M["stone_trim"], bevel=0.03)
    for bz in (2.75, H):
        add_box(f"BeltF_{bz}", col, (0, -D*0.5-0.05, bz), (W+0.25, 0.16, 0.22), M["wood_dark"])
        add_box(f"BeltB_{bz}", col, (0,  D*0.5+0.05, bz), (W+0.25, 0.16, 0.22), M["wood_dark"])
        add_box(f"BeltL_{bz}", col, (-W*0.5-0.05, 0, bz), (0.16, D+0.25, 0.22), M["wood_dark"])
        add_box(f"BeltR_{bz}", col, ( W*0.5+0.05, 0, bz), (0.16, D+0.25, 0.22), M["wood_dark"])
    for cx in (-3.6, 3.8):
        add_box(f"Chimney_{cx}", col, (cx, 1.35, H + 2.25), (0.85, 0.85, 3.2), M["stone"], bevel=0.04)
        add_box(f"ChimneyCap_{cx}", col, (cx, 1.35, H + 3.90), (1.05, 1.05, 0.22), M["stone_trim"], bevel=0.03)

    # Grand Orphanage Entrance Door (centered at X = 0.0 on front wall so portal aligns cleanly!)
    front_y = -D*0.5
    add_box("DoorStep1", col, (0, front_y - 0.50, 0.18), (2.5, 0.80, 0.36), M["stone_trim"], bevel=0.03)
    add_box("DoorStep2", col, (0, front_y - 0.24, 0.46), (2.2, 0.48, 0.34), M["stone_trim"], bevel=0.03)
    add_box("DoorFrameL", col, (-0.92, front_y - 0.10, PL+1.10), (0.30, 0.30, 2.20), M["stone_trim"], bevel=0.03)
    add_box("DoorFrameR", col, ( 0.92, front_y - 0.10, PL+1.10), (0.30, 0.30, 2.20), M["stone_trim"], bevel=0.03)
    add_box("DoorLintel", col, ( 0.00, front_y - 0.12, PL+2.22), (2.24, 0.34, 0.32), M["stone_trim"], bevel=0.04)
    add_box("DoorWood",   col, ( 0.00, front_y - 0.02, PL+1.02), (1.56, 0.14, 2.04), M["wood"], bevel=0.02)
    add_box("DoorCanopy", col, ( 0.00, front_y - 0.56, PL+2.56), (2.65, 1.10, 0.18), M["roof"], (16, 0, 0), bevel=0.02)
    add_wall_lantern(col, M, "EntryLanternL", (-1.35, front_y, 2.25))
    add_wall_lantern(col, M, "EntryLanternR", ( 1.35, front_y, 2.25))

    # Warm Glowing Mullioned Windows
    for lx in (-3.8, -2.1):
        add_framed_window(col, M, f"Win_FL_{lx}", (lx, front_y - 0.02, 1.80), 0)
        add_framed_window(col, M, f"Win_FU_{lx}", (lx, front_y - 0.02, 3.85), 0)
    add_framed_window(col, M, "Win_FU_0", (0.0, front_y - 0.02, 3.85), 0)
    wing_front_y = wy - wd*0.5
    add_framed_window(col, M, "Win_WingL", (wx, wing_front_y - 0.02, 1.80), 0, w=1.15, h=1.22)
    add_framed_window(col, M, "Win_WingU", (wx, wing_front_y - 0.02, 3.85), 0, w=1.15, h=1.22)
    add_framed_window(col, M, "Win_WingG", (wx, wing_front_y - 0.02, H + 1.30), 0, w=0.80, h=0.90, shutters=False)
    for bx in (-3.6, 0.0, 3.6):
        add_framed_window(col, M, f"Win_BU_{bx}", (bx, D*0.5 + 0.02, 3.85), 180)

    return save_and_export_single_mesh("SM_Orth_Orphanage", col)


# =========================================================================
# 2. SM_Orth_Clocktower — 哥特钟楼 (Slender Stone Tower + 4 Clock Dials + Spire + Guild Banner!)
# =========================================================================
def build_clocktower():
    col, _ = reset_kit_scene("SM_Orth_Clocktower")
    M = create_orth_palette()
    W = 3.8

    # Heavy battered stone plinth + main stone shaft + corner buttresses
    add_box("BasePlinth", col, (0, 0, 0.55), (W+0.60, W+0.60, 1.10), M["stone"], bevel=0.06)
    add_box("BaseCap",    col, (0, 0, 1.18), (W+0.72, W+0.72, 0.20), M["stone_trim"], bevel=0.04)
    add_box("Shaft_Lower",col, (0, 0, 4.35), (W, W, 6.20), M["plaster"], bevel=0.04)
    add_box("MidCornice", col, (0, 0, 7.55), (W+0.44, W+0.44, 0.34), M["stone_trim"], bevel=0.04)
    add_box("Shaft_Clock",col, (0, 0, 9.25), (W-0.16, W-0.16, 3.10), M["stone"], bevel=0.04)
    add_box("TopCornice", col, (0, 0, 10.95),(W+0.50, W+0.50, 0.42), M["stone_trim"], bevel=0.05)

    # Corner stone quoins & vertical pilasters
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(f"Pilaster_{sx}_{sy}", col, (sx*(W*0.5+0.04), sy*(W*0.5+0.04), 4.35), (0.42, 0.42, 6.20), M["stone_trim"], bevel=0.04)
            add_box(f"UpperPil_{sx}_{sy}", col, (sx*(W*0.48), sy*(W*0.48), 9.25), (0.36, 0.36, 3.10), M["stone_trim"], bevel=0.03)

    # Gothic Pyramidal Terracotta Spire + Brass Finial + Waving Blue Guild Banner Mast!
    add_cyl("Spire_Roof", col, (0, 0, 13.55), 3.05, 0.08, 4.85, 4, M["roof"], (0, 0, 45))
    add_cyl("Spire_Ball", col, (0, 0, 16.05), 0.24, 0.24, 0.36, 10, M["gold_trim"])
    add_cyl("Spire_Mast", col, (0, 0, 17.20), 0.06, 0.04, 2.20, 8, M["iron"])
    add_box("Spire_Flag", col, (0.90, 0, 17.65), (1.70, 0.06, 0.85), M["banner_blue"])

    # 4-Sided Glowing Clock Dials with Brass Rings & Forged Iron Clock Hands!
    cz = 9.25
    d_off = (W - 0.16) * 0.5 + 0.08
    for face, pos, rot in [
        ("S", (0, -d_off, cz), (90, 0, 0)),
        ("N", (0,  d_off, cz), (90, 0, 180)),
        ("E", ( d_off, 0, cz), (90, 0, 90)),
        ("W", (-d_off, 0, cz), (90, 0, -90)),
    ]:
        add_cyl(f"Dial_Ring_{face}", col, pos, 1.18, 1.18, 0.18, 20, M["gold_trim"], rot)
        add_cyl(f"Dial_Face_{face}", col, pos, 1.00, 1.00, 0.22, 20, M["window_glow"], rot)
        # Hour & Minute hands slightly proud of dial
        rad = math.radians(rot[2])
        ox, oy = math.sin(rad)*0.15, -math.cos(rad)*0.15
        add_box(f"Hand_H_{face}", col, (pos[0]+ox, pos[1]+oy, cz + 0.22), (0.09, 0.08, 0.58), M["iron"], (0, 28, rot[2]))
        add_box(f"Hand_M_{face}", col, (pos[0]+ox, pos[1]+oy, cz + 0.26), (0.07, 0.08, 0.82), M["iron"], (0, -42, rot[2]))

    # Arched ground entrance door + tall gothic slit windows
    add_box("DoorFrame", col, (0, -W*0.5-0.10, 2.20), (1.75, 0.30, 2.20), M["stone_trim"], bevel=0.04)
    add_box("DoorLeaf",  col, (0, -W*0.5-0.02, 2.15), (1.28, 0.14, 2.00), M["wood"])
    add_framed_window(col, M, "Win_MidS", (0, -W*0.5 - 0.02, 5.45), 0, w=0.90, h=1.45, shutters=False)
    add_framed_window(col, M, "Win_MidE", (W*0.5 + 0.02, 0, 5.45), 90, w=0.90, h=1.45, shutters=False)
    add_framed_window(col, M, "Win_MidW", (-W*0.5 - 0.02, 0, 5.45), -90, w=0.90, h=1.45, shutters=False)

    return save_and_export_single_mesh("SM_Orth_Clocktower", col)


# =========================================================================
# 3. SM_Orth_Tavern — 探窟酒馆 (L-Shaped Cozy 2-Story Tavern + Balcony + Mug Sign!)
# =========================================================================
def build_tavern():
    col, _ = reset_kit_scene("SM_Orth_Tavern")
    M = create_orth_palette()
    W, D, H, RIDGE = 7.6, 5.6, 4.7, 3.1
    PL = 0.65

    # Main 2-story tavern wing
    add_box("Plinth", col, (0, 0, PL*0.5), (W+0.30, D+0.30, PL), M["stone"], bevel=0.05)
    add_box("Body", col, (0, 0, PL+(H-PL)*0.5), (W, D, H-PL), M["plaster"], bevel=0.02)
    add_gable_prism("Gable", col, (0, 0, H), W-0.08, D-0.08, RIDGE-0.08, M["plaster"], 0, 0, ridge_along_x=True)
    add_pitched_roof_slabs("Roof", col, (0, 0, H-0.04), W, D, RIDGE, M["roof"], M["wood_dark"],
                           overhang_x=0.55, overhang_y=0.55, thick=0.20, ridge_along_x=True)

    # Cozy L-shaped East Side Wing (warm corner silhouette)
    add_box("SidePlinth", col, (3.2, -1.6, PL*0.5), (3.2, 4.0, PL), M["stone"], bevel=0.04)
    add_box("SideBody",   col, (3.2, -1.6, PL+(3.9-PL)*0.5), (3.0, 3.8, 3.9-PL), M["plaster"], bevel=0.02)
    add_gable_prism("SideGable", col, (3.2, -1.6, 3.9), 2.94, 3.74, 2.2, M["plaster"], 0, 0, ridge_along_x=False)
    add_pitched_roof_slabs("SideRoof", col, (3.2, -1.6, 3.86), 3.0, 3.8, 2.25, M["roof"], M["wood_dark"],
                           overhang_x=0.45, overhang_y=0.45, thick=0.18, ridge_along_x=False)

    # Timber framing & stone chimney
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(f"Post_{sx}_{sy}", col, (sx*(W*0.5+0.03), sy*(D*0.5+0.03), PL+(H-PL)*0.5), (0.24, 0.24, H-PL), M["wood_dark"])
    for bz in (2.65, H):
        add_box(f"BeltF_{bz}", col, (0, -D*0.5-0.05, bz), (W+0.24, 0.15, 0.22), M["wood_dark"])
        add_box(f"BeltB_{bz}", col, (0,  D*0.5+0.05, bz), (W+0.24, 0.15, 0.22), M["wood_dark"])
    add_box("Chimney", col, (-2.6, 1.2, H + 2.2), (0.95, 0.95, 3.4), M["stone"], bevel=0.04)
    add_box("ChimneyCap", col, (-2.6, 1.2, H + 3.95), (1.16, 1.16, 0.22), M["stone_trim"], bevel=0.03)

    # Front Doorway (at X = -0.8, -Y face) + Cantilevered Timber Balcony + Hanging Tavern Sign!
    fy = -D*0.5
    add_box("DoorStep", col, (-0.8, fy - 0.36, 0.22), (2.2, 0.72, 0.44), M["stone_trim"], bevel=0.03)
    add_box("DoorFrame", col, (-0.8, fy - 0.08, PL+1.08), (1.85, 0.28, 2.18), M["wood_dark"], bevel=0.03)
    add_box("DoorWood",  col, (-0.8, fy - 0.02, PL+1.02), (1.42, 0.14, 2.02), M["wood"])
    add_wall_lantern(col, M, "TavLanternL", (-2.05, fy, 2.25))
    add_wall_lantern(col, M, "TavLanternR", ( 0.45, fy, 2.25))

    # Hanging Swinging Tavern Signboard on iron bracket!
    add_box("Sign_Bracket", col, (1.45, fy - 0.55, 2.65), (0.08, 1.05, 0.08), M["iron"])
    add_box("Sign_Board",   col, (1.45, fy - 0.85, 2.15), (0.10, 0.92, 0.68), M["wood"], bevel=0.02)
    add_cyl("Sign_MugEmblem", col, (1.45, fy - 0.85, 2.15), 0.18, 0.18, 0.14, 10, M["gold_trim"], (0, 90, 0))

    # 2nd-Floor Overhanging Timber Balcony across front
    balc_z = 2.88
    add_box("Balc_Floor", col, (-1.0, fy - 0.58, balc_z), (4.8, 1.12, 0.18), M["wood"])
    add_box("Balc_Rail",  col, (-1.0, fy - 1.08, balc_z + 0.86), (4.8, 0.14, 0.12), M["wood_dark"])
    for bx in (-3.2, -1.6, 0.0, 1.2):
        add_box(f"Balc_Corbel_{bx}", col, (bx, fy - 0.40, balc_z - 0.42), (0.16, 0.96, 0.16), M["wood_dark"], (38, 0, 0))
    for i in range(8):
        bx = -3.2 + i * (4.4 / 7.0)
        add_box(f"Balc_Post_{i}", col, (bx, fy - 1.08, balc_z + 0.46), (0.10, 0.10, 0.78), M["wood"])

    # Warm glowing tavern windows + wooden oak barrels beside front door
    add_framed_window(col, M, "Win_FL", (-2.6, fy - 0.02, 1.75), 0)
    add_framed_window(col, M, "Win_FU1", (-2.6, fy - 0.02, 3.75), 0)
    add_framed_window(col, M, "Win_FU2", (-0.8, fy - 0.02, 3.75), 0)
    add_framed_window(col, M, "Win_SideF", (3.2, -3.52, 1.75), 0, w=1.05, h=1.15)
    add_framed_window(col, M, "Win_SideU", (3.2, -3.52, 3.05), 0, w=0.95, h=0.95)
    add_cyl("Barrel_1", col, (-3.1, fy - 0.55, 0.42), 0.34, 0.32, 0.84, 10, M["wood_dark"])
    add_cyl("Barrel_2", col, (-2.4, fy - 0.65, 0.42), 0.34, 0.32, 0.84, 10, M["wood"])

    return save_and_export_single_mesh("SM_Orth_Tavern", col)


# =========================================================================
# 4. SM_Orth_WharfCrane — 官方主吊台与悬空吊篮 (Deck at Z=0, Crane & Gondola over +Y Abyss!)
# =========================================================================
def build_wharf_crane():
    col, _ = reset_kit_scene("SM_Orth_WharfCrane")
    M = create_orth_palette()
    # Deck spans X in [-5.6..+5.6], Y in [-2.6..+2.8], surface at Z = 0.0 (sits flush on Middle Tier Y=2.4m!)
    # Guardrails along West, East, and North (+Y Abyss edge), open on South (-Y) for player entry!
    W, D = 11.2, 5.4
    add_box("Wharf_Deck", col, (0, 0, -0.18), (W, D, 0.36), M["wood"], bevel=0.03)
    # Heavy under-deck diagonal cliff struts plunging down into the abyss wall
    for sx in (-4.4, -1.5, 1.5, 4.4):
        add_box(f"Wharf_Strut_{sx}", col, (sx, -0.2, -2.0), (0.36, 5.8, 0.36), M["wood_dark"], (-36, 0, 0))
        add_box(f"Wharf_Beam_{sx}",  col, (sx, 0.0, -0.52), (0.32, D-0.2, 0.34), M["wood_dark"])
    add_box("Wharf_CrossTie", col, (0, 1.8, -1.9), (W-1.2, 0.30, 0.30), M["wood_dark"])

    # Sturdy 3-sided perimeter railings (West, East, North — South -Y open!)
    add_box("Rail_N_Top", col, (0, D*0.5 - 0.14, 0.96), (W, 0.20, 0.16), M["wood_dark"], bevel=0.02)
    add_box("Rail_N_Mid", col, (0, D*0.5 - 0.14, 0.50), (W, 0.14, 0.12), M["wood"])
    for side in (-1, 1):
        rx = side * (W*0.5 - 0.14)
        add_box(f"Rail_S{side}_Top", col, (rx, 0, 0.96), (0.20, D, 0.16), M["wood_dark"], bevel=0.02)
        add_box(f"Rail_S{side}_Mid", col, (rx, 0, 0.50), (0.14, D, 0.12), M["wood"])
        for py in (-2.4, -0.8, 0.8, 2.4):
            add_box(f"RailPost_S{side}_{py}", col, (rx, py, 0.52), (0.22, 0.22, 1.04), M["wood_dark"])
    for px in (-3.6, -1.8, 0.0, 1.8, 3.6):
        add_box(f"RailPost_N_{px}", col, (px, D*0.5 - 0.14, 0.52), (0.22, 0.22, 1.04), M["wood_dark"])

    # Twin Monumental Timber Crane Gantry Towers + Hoist Arm + Suspended Gondola Basket (+Y over void!)
    for side in (-1, 1):
        cx = side * 3.35
        add_box(f"CraneTower_{side}", col, (cx, 2.05, 3.15), (0.48, 0.48, 6.30), M["wood_dark"], bevel=0.03)
        add_box(f"CraneBrace_{side}", col, (cx, 0.65, 2.15), (0.34, 3.80, 0.34), M["wood_dark"], (44, 0, 0))
        add_wall_lantern(col, M, f"CraneLantern_{side}", (cx, 1.75, 4.65), face_y=-1)
    add_box("Crane_CrossBeam", col, (0, 2.05, 6.15), (8.20, 0.56, 0.56), M["wood_dark"], bevel=0.03)
    add_box("Crane_HoistArm",  col, (0, 3.85, 5.90), (0.52, 5.20, 0.52), M["wood_dark"], bevel=0.03)
    add_cyl("Crane_Pulley",    col, (0, 5.85, 5.55), 0.36, 0.36, 0.28, 12, M["iron"], (0, 90, 0))

    # Suspended Wooden Gondola Basket hanging dramatically over the Abyss at Y = +5.85!
    gy, gz = 5.85, -0.85
    add_box("Gondola_Floor", col, (0, gy, gz), (3.0, 2.4, 0.26), M["wood"], bevel=0.03)
    for rx, ry, rw, rd in [(0,1.12,3.0,0.16),(0,-1.12,3.0,0.16),(-1.42,0,0.16,2.4),(1.42,0,0.16,2.4)]:
        add_box(f"Gondola_Wall_{rx}_{ry}", col, (rx, gy+ry, gz+0.55), (rw, rd, 0.95), M["wood"])
    for cx in (-1.25, 1.25):
        for cy in (-0.95, 0.95):
            add_cyl(f"Gondola_Cable_{cx}_{cy}", col, (cx*0.55, gy + cy*0.45, gz + 3.45), 0.045, 0.045, 6.4, 6, M["iron"])

    # Official Guild Checkpoint Guard Booth & Blue Banner Flagpole on East Deck Corner!
    add_box("GuardBooth_Body", col, (4.15, -1.25, 1.25), (2.0, 2.0, 2.50), M["plaster"], bevel=0.03)
    add_pitched_roof_slabs("GuardBooth_Roof", col, (4.15, -1.25, 2.48), 2.0, 2.0, 1.05, M["roof"], M["wood_dark"],
                           overhang_x=0.32, overhang_y=0.32, thick=0.14, ridge_along_x=True)
    add_framed_window(col, M, "GuardBooth_Win", (4.15, -2.27, 1.50), 0, w=0.85, h=0.85, shutters=False)
    add_cyl("GuildFlag_Pole",  col, (-4.95, 2.15, 3.25), 0.08, 0.06, 6.50, 8, M["wood_dark"])
    add_box("GuildFlag_Cloth", col, (-3.95, 2.15, 5.75), (1.95, 0.06, 1.05), M["banner_blue"])

    # Ground-zero alignment note: Wharf has under-deck struts below Z=0 (hangs off cliff), so leave exact Z=0 = deck top!
    return save_and_export_single_mesh("SM_Orth_WharfCrane", col)


# =========================================================================
# 5. SM_Orth_Forge — 露天铁匠锻炉 (Timber Canopy + Glowing Stone Hearth + Anvil + Quench Barrel!)
# =========================================================================
def build_forge():
    col, _ = reset_kit_scene("SM_Orth_Forge")
    M = create_orth_palette()
    W, D = 6.2, 4.4

    # Raised stone & timber forge deck
    add_box("Forge_Plinth", col, (0, 0, 0.10), (W, D, 0.20), M["stone_trim"], bevel=0.03)
    for px in (-2.8, 0.0, 2.8):
        for py in (-1.9, 1.9):
            add_box(f"Forge_Post_{px}_{py}", col, (px, py, 1.65), (0.26, 0.26, 3.10), M["wood_dark"], bevel=0.02)
    add_box("Forge_TopBeamF", col, (0, -1.9, 3.15), (W+0.2, 0.24, 0.24), M["wood_dark"])
    add_box("Forge_TopBeamB", col, (0,  1.9, 3.35), (W+0.2, 0.24, 0.24), M["wood_dark"])
    # Sloped terracotta tile shed roof
    add_box("Forge_TileRoof", col, (0, 0, 3.45), (W + 0.85, D + 0.95, 0.22), M["roof"], (10, 0, 0), bevel=0.03)

    # Arched Stone Hearth Furnace + Blazing Glowing Embers + Chimney!
    add_box("Hearth_Base",   col, (1.55, 0.85, 1.05), (2.2, 1.65, 1.90), M["stone"], bevel=0.05)
    add_box("Hearth_Hood",   col, (1.55, 0.85, 2.35), (1.95, 1.45, 0.85), M["stone_trim"], bevel=0.04)
    add_box("Hearth_Chimney",col, (1.55, 1.05, 3.95), (1.05, 1.05, 2.60), M["stone"], bevel=0.04)
    add_box("Hearth_Cap",    col, (1.55, 1.05, 5.30), (1.25, 1.25, 0.20), M["stone_trim"], bevel=0.03)
    add_box("Hearth_Fire",   col, (1.55, 0.02, 1.00), (1.15, 0.20, 0.90), M["ember"])

    # Forged Iron Anvil on Oak Stump + Quench Water Barrel + Weapon Rack!
    add_cyl("Anvil_Stump", col, (-0.75, -0.25, 0.42), 0.46, 0.42, 0.65, 10, M["wood_dark"])
    add_box("Anvil_Base",  col, (-0.75, -0.25, 0.84), (0.85, 0.38, 0.22), M["iron"], bevel=0.02)
    add_box("Anvil_Body",  col, (-0.75, -0.25, 1.04), (1.15, 0.34, 0.24), M["iron"], bevel=0.03)
    add_cyl("Anvil_Horn",  col, (-1.45, -0.25, 1.06), 0.16, 0.03, 0.48, 8, M["iron"], (0, -90, 0))
    add_cyl("Quench_Barrel", col, (-2.15, 0.75, 0.58), 0.42, 0.40, 0.96, 12, M["wood"])
    add_cyl("Quench_Water",  col, (-2.15, 0.75, 1.02), 0.35, 0.35, 0.08, 12, M["water"])
    add_box("Forge_WorkBench", col, (-1.65, 1.35, 0.56), (1.85, 0.75, 0.92), M["wood"], bevel=0.02)

    return save_and_export_single_mesh("SM_Orth_Forge", col)


# =========================================================================
# 6. SM_Orth_ShopHouse — 欧式街角商铺/民居 (Reusable Half-Timber Cottage + Striped Awning!)
# =========================================================================
def build_shop_house():
    col, _ = reset_kit_scene("SM_Orth_ShopHouse")
    M = create_orth_palette()
    W, D, H, RIDGE = 5.8, 4.6, 3.9, 2.6
    PL = 0.55

    add_box("Plinth", col, (0, 0, PL*0.5), (W+0.24, D+0.24, PL), M["stone"], bevel=0.04)
    add_box("Body", col, (0, 0, PL+(H-PL)*0.5), (W, D, H-PL), M["plaster"], bevel=0.02)
    add_gable_prism("Gable", col, (0, 0, H), W-0.06, D-0.06, RIDGE-0.06, M["plaster"], 0, 0, ridge_along_x=True)
    add_pitched_roof_slabs("Roof", col, (0, 0, H-0.04), W, D, RIDGE, M["roof"], M["wood_dark"],
                           overhang_x=0.48, overhang_y=0.48, thick=0.18, ridge_along_x=True)
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(f"Post_{sx}_{sy}", col, (sx*(W*0.5+0.03), sy*(D*0.5+0.03), PL+(H-PL)*0.5), (0.22, 0.22, H-PL), M["wood_dark"])
    add_box("Belt", col, (0, -D*0.5-0.04, 2.35), (W+0.20, 0.14, 0.18), M["wood_dark"])
    add_box("Chimney", col, (1.85, 1.05, H+1.85), (0.76, 0.76, 2.60), M["stone"], bevel=0.03)

    fy = -D*0.5
    add_box("DoorStep", col, (-1.15, fy - 0.30, 0.18), (1.65, 0.60, 0.36), M["stone_trim"], bevel=0.02)
    add_box("DoorFrame", col, (-1.15, fy - 0.06, PL+0.96), (1.35, 0.22, 1.92), M["wood_dark"])
    add_box("DoorWood",  col, (-1.15, fy - 0.02, PL+0.92), (1.05, 0.12, 1.84), M["wood"])
    # Striped red-and-cream shop awning + window display crate!
    add_box("Shop_Awning", col, (1.05, fy - 0.72, 2.22), (3.15, 1.48, 0.12), M["awning"], (18, 0, 0), bevel=0.02)
    add_framed_window(col, M, "Win_ShopL", (1.05, fy - 0.02, 1.42), 0, w=1.45, h=1.05, shutters=False)
    add_framed_window(col, M, "Win_ShopU1", (-1.35, fy - 0.02, 3.12), 0, w=0.85, h=0.95)
    add_framed_window(col, M, "Win_ShopU2", ( 1.35, fy - 0.02, 3.12), 0, w=0.85, h=0.95)
    add_box("Shop_Crate1", col, (1.65, fy - 0.55, 0.34), (0.75, 0.65, 0.68), M["wood"], bevel=0.02)
    add_box("Shop_Crate2", col, (0.85, fy - 0.50, 0.28), (0.62, 0.55, 0.56), M["wood_dark"], bevel=0.02)

    return save_and_export_single_mesh("SM_Orth_ShopHouse", col)


# =========================================================================
# 7. SM_Orth_MarketStall — 红白条纹遮阳篷集市摊位 (Reusable Market Prop!)
# =========================================================================
def build_market_stall():
    col, _ = reset_kit_scene("SM_Orth_MarketStall")
    M = create_orth_palette()
    W, D = 2.7, 1.5
    add_box("Counter_Body", col, (0, 0, 0.46), (W, D, 0.92), M["wood"], bevel=0.02)
    add_box("Counter_Top",  col, (0, 0, 0.96), (W+0.18, D+0.18, 0.12), M["wood_dark"], bevel=0.02)
    for sx in (-1, 1):
        for sy in (-1, 1):
            h = 2.65 if sy > 0 else 2.30
            add_box(f"Post_{sx}_{sy}", col, (sx*(W*0.46), sy*(D*0.44), h*0.5), (0.14, 0.14, h), M["wood_dark"])
    add_box("Awning_Canvas", col, (0, -0.05, 2.52), (W+0.48, D+0.68, 0.12), M["awning"], (15, 0, 0), bevel=0.02)
    # Stacked merchant crates & goods on counter
    add_box("Goods_Crate1", col, (-0.75, 0.05, 1.24), (0.68, 0.54, 0.44), M["wood_dark"], (0, 0, 10), bevel=0.02)
    add_box("Goods_Crate2", col, ( 0.05, 0.12, 1.20), (0.62, 0.48, 0.36), M["wood"], (0, 0, -6), bevel=0.02)
    add_cyl("Goods_Jar",    col, ( 0.78, 0.00, 1.26), 0.22, 0.16, 0.48, 10, M["roof"])

    return save_and_export_single_mesh("SM_Orth_MarketStall", col)


# =========================================================================
# 8. SM_Orth_Windmill — 镂空木桁架 12 叶风车 (Signature Orth Silhouette!)
# =========================================================================
def build_windmill():
    col, _ = reset_kit_scene("SM_Orth_Windmill")
    M = create_orth_palette()
    tower_h, wheel_r = 6.2, 3.2

    add_cyl("Base_Plinth", col, (0, 0, 0.45), 1.65, 1.42, 0.90, 8, M["stone"])
    add_cyl("Base_Cap",    col, (0, 0, 0.96), 1.50, 1.45, 0.14, 8, M["stone_trim"])
    # 4 tapered open timber A-frame trestle legs
    for sx in (-1, 1):
        for sy in (-1, 1):
            p0 = Vector((sx*1.05, sy*1.05, 0.98))
            p1 = Vector((sx*0.36, sy*0.36, 0.98 + tower_h))
            vec = p1 - p0
            mid = (p0 + p1) * 0.5
            mesh = bpy.data.meshes.new(f"Leg_{sx}_{sy}_Mesh")
            obj = bpy.data.objects.new(f"Leg_{sx}_{sy}", mesh)
            col.objects.link(obj)
            bm = bmesh.new()
            bmesh.ops.create_cube(bm, size=1.0)
            for v in bm.verts:
                v.co.x *= 0.24; v.co.y *= 0.24; v.co.z *= vec.length
            bm.to_mesh(mesh); bm.free()
            obj.location = mid
            obj.rotation_euler = vec.to_track_quat('Z', 'Y').to_euler()
            obj.data.materials.append(M["wood_dark"])
    for frac, wr in [(0.35, 1.75), (0.68, 1.25)]:
        add_box(f"Ring_{frac}", col, (0, 0, 0.98 + tower_h*frac), (wr, wr, 0.22), M["wood"])

    hub_z = 0.98 + tower_h + 0.30
    add_box("Nacelle", col, (0, 0.15, hub_z), (1.05, 1.55, 0.85), M["wood_dark"], bevel=0.03)
    add_cyl("Hub",     col, (0, -0.95, hub_z), 0.30, 0.30, 0.75, 12, M["iron"], (90, 0, 0))
    # 12 radial slatted wooden sails + circular outer wooden rim!
    n_b = 12
    for i in range(n_b):
        ang = i * (360.0 / n_b)
        ar = math.radians(ang)
        add_box(f"Spoke_{i}", col, (math.sin(ar)*wheel_r*0.52, -1.05, hub_z + math.cos(ar)*wheel_r*0.52),
                (0.12, 0.08, wheel_r*0.96), M["wood_dark"], (0, ang, 0))
        add_box(f"Sail_{i}",  col, (math.sin(ar)*wheel_r*0.60, -1.10, hub_z + math.cos(ar)*wheel_r*0.60),
                (0.42, 0.05, wheel_r*0.68), M["plaster"], (0, ang, 0))
        am = math.radians(ang + 180.0 / n_b)
        seg = 2.0 * (wheel_r * 0.96) * math.sin(math.pi / n_b)
        add_box(f"WheelRim_{i}", col, (math.sin(am)*wheel_r*0.96, -1.05, hub_z + math.cos(am)*wheel_r*0.96),
                (seg + 0.08, 0.12, 0.14), M["wood_dark"], (0, ang + 180.0/n_b, 0))

    return save_and_export_single_mesh("SM_Orth_Windmill", col)


# =========================================================================
# 9. SM_Shared_LampPost — 锻铁暖光街灯柱 (Reusable Town / Forest / Layer 1!)
# =========================================================================
def build_lamp_post():
    col, _ = reset_kit_scene("SM_Shared_LampPost")
    M = create_orth_palette()
    add_cyl("Base_Stone", col, (0, 0, 0.22), 0.32, 0.24, 0.44, 8, M["stone_trim"])
    add_cyl("Post_Shaft", col, (0, 0, 1.85), 0.09, 0.06, 2.95, 8, M["iron"])
    add_box("Post_Arm",   col, (0, -0.34, 3.22), (0.08, 0.72, 0.08), M["iron"])
    add_box("Post_Brace", col, (0, -0.26, 2.98), (0.07, 0.54, 0.07), M["iron"], (-42, 0, 0))
    add_cyl("Lamp_Cap",   col, (0, -0.62, 3.06), 0.24, 0.06, 0.18, 6, M["iron"])
    add_cyl("Lamp_Glass", col, (0, -0.62, 2.80), 0.17, 0.14, 0.36, 6, M["window_glow"])
    add_cyl("Lamp_Bot",   col, (0, -0.62, 2.58), 0.18, 0.08, 0.10, 6, M["iron"])
    return save_and_export_single_mesh("SM_Shared_LampPost", col, shared=True)


# =========================================================================
# 10. SM_Shared_Cypress — 立体手绘层叠柏树 (Reusable Town / Forest / Layer 1!)
# =========================================================================
def build_cypress():
    col, _ = reset_kit_scene("SM_Shared_Cypress")
    M = create_orth_palette()
    add_cyl("Trunk",  col, (0, 0, 0.55), 0.28, 0.20, 1.10, 8, M["wood_dark"])
    add_cyl("Tier1",  col, (0, 0, 1.75), 1.15, 0.45, 1.80, 10, M["foliage"])
    add_cyl("Tier2",  col, (0, 0, 2.95), 0.92, 0.32, 1.75, 10, M["foliage"])
    add_cyl("Tier3",  col, (0, 0, 4.15), 0.66, 0.18, 1.55, 10, M["foliage"])
    add_cyl("Tip",    col, (0, 0, 5.05), 0.36, 0.03, 0.95, 10, M["foliage"])
    return save_and_export_single_mesh("SM_Shared_Cypress", col, shared=True)


if __name__ == "__main__":
    summary = []
    for fn in [
        build_orphanage, build_clocktower, build_tavern, build_wharf_crane,
        build_forge, build_shop_house, build_market_stall, build_windmill,
        build_lamp_post, build_cypress
    ]:
        summary.append(fn())
    print("BATCH_KIT_DONE:", json.dumps(summary, indent=2))
