"""Upgrade 3 Hero Orth Assets directly from TapNow Tap Nano 3 Asset Breakdown Sheets (01A & 01B):
  1. SM_Orth_Clocktower — Stone tower + 4 corner spire pinnacles + attached pitched chapel annex + timber gallery + freestanding blue banner mast
  2. SM_Orth_WharfCrane — Sleek cantilevered timber pier (4.8m wide x 10.4m long, deck top Z=0) + under-deck truss struts + 3-sided railings + terracotta checkpoint booth + jib crane + twin front hoist beams + roofed gondola cage
  3. SM_Orth_Forge      — Gabled open-air timber smithy pavilion + centered arched glowing blast furnace + ridge chimney + anvil on oak stump + quench barrel + tool rack
"""

import bpy, bmesh, math, os, sys, json
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _kit_lib import (
    reset_kit_scene, create_orth_palette, add_box, add_cyl,
    add_gable_prism, add_pitched_roof_slabs, apply_world_uvs,
    KIT_BLEND_DIR, KIT_GLB_DIR
)
from build_orth_kit_batch import add_framed_window, add_wall_lantern, save_and_export_single_mesh


def build_clocktower_v2():
    col, _ = reset_kit_scene("SM_Orth_Clocktower")
    M = create_orth_palette()
    W = 3.8

    # Main tall Gothic stone tower shaft
    add_box("BasePlinth", col, (0, 0, 0.55), (W+0.55, W+0.55, 1.10), M["stone"], bevel=0.05)
    add_box("BaseCap",    col, (0, 0, 1.18), (W+0.68, W+0.68, 0.20), M["stone_trim"], bevel=0.03)
    add_box("Shaft_Lower",col, (0, 0, 4.35), (W, W, 6.20), M["plaster"], bevel=0.04)
    add_box("MidCornice", col, (0, 0, 7.55), (W+0.44, W+0.44, 0.34), M["stone_trim"], bevel=0.04)
    add_box("Shaft_Clock",col, (0, 0, 9.25), (W-0.14, W-0.14, 3.10), M["stone"], bevel=0.04)
    add_box("TopCornice", col, (0, 0, 10.95),(W+0.54, W+0.54, 0.42), M["stone_trim"], bevel=0.05)

    # Corner stone quoins & 4 Gothic corner spire pinnacles (from Sheet 01A!)
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(f"Pilaster_{sx}_{sy}", col, (sx*(W*0.5+0.04), sy*(W*0.5+0.04), 4.35), (0.42, 0.42, 6.20), M["stone_trim"], bevel=0.04)
            add_box(f"UpperPil_{sx}_{sy}", col, (sx*(W*0.48), sy*(W*0.48), 9.25), (0.36, 0.36, 3.10), M["stone_trim"], bevel=0.03)
            # Corner pinnacle turret at cornice
            px, py = sx * (W * 0.48), sy * (W * 0.48)
            add_box(f"PinnBase_{sx}_{sy}", col, (px, py, 11.55), (0.58, 0.58, 0.85), M["stone_trim"], bevel=0.03)
            add_cyl(f"PinnTip_{sx}_{sy}",  col, (px, py, 12.55), 0.38, 0.03, 1.25, 4, M["roof"], (0, 0, 45))

    # Steep pyramidal terracotta spire + brass finial
    add_cyl("Spire_Roof", col, (0, 0, 13.75), 2.98, 0.08, 5.20, 4, M["roof"], (0, 0, 45))
    add_cyl("Spire_Ball", col, (0, 0, 16.45), 0.24, 0.24, 0.36, 10, M["gold_trim"])
    add_cyl("Spire_Finial", col, (0, 0, 17.35), 0.06, 0.02, 1.50, 8, M["iron"])

    # 4-Sided Glowing Clock Dials with Brass Rings & Forged Iron Clock Hands
    cz = 9.25
    d_off = (W - 0.14) * 0.5 + 0.08
    for face, pos, rot in [
        ("S", (0, -d_off, cz), (90, 0, 0)),
        ("N", (0,  d_off, cz), (90, 0, 180)),
        ("E", ( d_off, 0, cz), (90, 0, 90)),
        ("W", (-d_off, 0, cz), (90, 0, -90)),
    ]:
        add_cyl(f"Dial_Ring_{face}", col, pos, 1.18, 1.18, 0.18, 20, M["gold_trim"], rot)
        add_cyl(f"Dial_Face_{face}", col, pos, 1.00, 1.00, 0.22, 20, M["window_glow"], rot)
        rad = math.radians(rot[2])
        ox, oy = math.sin(rad)*0.15, -math.cos(rad)*0.15
        add_box(f"Hand_H_{face}", col, (pos[0]+ox, pos[1]+oy, cz + 0.22), (0.09, 0.08, 0.58), M["iron"], (0, 28, rot[2]))
        add_box(f"Hand_M_{face}", col, (pos[0]+ox, pos[1]+oy, cz + 0.26), (0.07, 0.08, 0.82), M["iron"], (0, -42, rot[2]))

    # Attached Half-Timbered Side Chapel Annex on East/Front-Right (EXACTLY like Sheet 01A!)
    ax, ay, aw, ad, ah = 2.6, -1.0, 3.8, 4.2, 3.4
    add_box("Annex_Plinth", col, (ax, ay, 0.38), (aw+0.24, ad+0.24, 0.76), M["stone"], bevel=0.04)
    add_box("Annex_Body",   col, (ax, ay, 0.76 + (ah-0.76)*0.5), (aw, ad, ah-0.76), M["plaster"], bevel=0.02)
    add_gable_prism("Annex_Gable", col, (ax, ay, ah), aw-0.06, ad-0.06, 2.25, M["plaster"], 0, 0, ridge_along_x=False)
    add_pitched_roof_slabs("Annex_Roof", col, (ax, ay, ah-0.04), aw, ad, 2.32, M["roof"], M["wood_dark"],
                           overhang_x=0.45, overhang_y=0.45, thick=0.18, ridge_along_x=False)
    # Arched chapel entrance on front face
    add_box("Annex_DoorFrame", col, (ax, ay - ad*0.5 - 0.10, 1.75), (1.72, 0.28, 2.15), M["stone_trim"], bevel=0.04)
    add_box("Annex_DoorLeaf",  col, (ax, ay - ad*0.5 - 0.02, 1.68), (1.26, 0.14, 1.96), M["wood"])
    add_framed_window(col, M, "Annex_WinE", (ax + aw*0.5 + 0.02, ay, 2.05), 90, w=0.90, h=1.10)

    # Small West Stone Buttress Vestibule + Timber Gallery (matching Sheet 01A left side!)
    add_box("WestVest_Body", col, (-2.65, -0.35, 1.45), (2.0, 2.6, 2.90), M["plaster"], bevel=0.03)
    add_pitched_roof_slabs("WestVest_Roof", col, (-2.65, -0.35, 2.86), 2.0, 2.6, 1.15, M["roof"], M["wood_dark"],
                           overhang_x=0.30, overhang_y=0.32, thick=0.14, ridge_along_x=False)
    # Freestanding Blue Cave Raider Guild Flagpole beside Annex (Sheet 01A!)
    add_cyl("Banner_Base", col, (5.25, -1.6, 0.25), 0.34, 0.26, 0.50, 8, M["stone_trim"])
    add_cyl("Banner_Pole", col, (5.25, -1.6, 4.45), 0.08, 0.05, 8.20, 8, M["wood_dark"])
    add_box("Banner_Flag", col, (6.35, -1.6, 7.65), (2.10, 0.07, 1.15), M["banner_blue"])

    # Tower windows
    add_framed_window(col, M, "Win_MidS", (0, -W*0.5 - 0.02, 5.45), 0, w=0.90, h=1.45, shutters=False)
    add_framed_window(col, M, "Win_MidE", (W*0.5 + 0.02, 0, 5.45), 90, w=0.90, h=1.45, shutters=False)
    add_framed_window(col, M, "Win_MidW", (-W*0.5 - 0.02, 0, 5.45), -90, w=0.90, h=1.45, shutters=False)
    return save_and_export_single_mesh("SM_Orth_Clocktower", col)


def build_wharf_crane_v2():
    """Sleek Cantilevered Official Guild Pier matching TapNow 01, 01B, 01C & Sheet 01B!
    - Deck spans X in [-2.5 .. +2.5] (5.0m wide), Blender Y in [-4.5 .. +5.9] (10.4m long!), deck top at Z = 0.0!
    - Entrance is on -Y (Godot +Z; rotates to -X West when placed with rot_y = -90 deg!)
    - Far cantilevered crane tip & suspended roofed gondola cage hang over +Y (Godot -Z -> +X East Abyss!)
    """
    col, _ = reset_kit_scene("SM_Orth_WharfCrane")
    M = create_orth_palette()
    W, L = 5.0, 10.4
    Y0 = -4.5  # cliff-side entrance edge
    Y1 = Y0 + L # +5.9 cantilevered abyss tip

    # Heavy timber plank deck slab (top surface flush at Z = 0.0)
    add_box("Pier_Deck", col, (0, (Y0+Y1)*0.5, -0.18), (W, L, 0.36), M["wood"], bevel=0.03)
    # Twin longitudinal main deck girders + cross sleeper joists underneath
    for sx in (-1.85, 1.85):
        add_box(f"Girder_{sx}", col, (sx, (Y0+Y1)*0.5 + 0.2, -0.58), (0.36, L + 0.6, 0.44), M["wood_dark"])
    for jy in (-3.6, -1.8, 0.0, 1.8, 3.6, 5.4):
        add_box(f"Joist_{jy}", col, (0, jy, -0.52), (W + 0.50, 0.28, 0.32), M["wood_dark"])

    # Dramatic Under-Deck Cliff Trestle & Diagonal Knee Braces plunging to Z=-4.6 (EXACTLY like Sheet 01B!)
    for sx in (-1.85, 1.85):
        # Vertical stone-footed main trestle leg at Y = -1.6
        add_box(f"TrestleFoot_{sx}", col, (sx, -1.6, -4.35), (0.78, 0.78, 0.90), M["stone_trim"], bevel=0.04)
        add_box(f"TrestleLeg_{sx}",  col, (sx, -1.6, -2.35), (0.38, 0.38, 3.60), M["wood_dark"])
        # Long angled cantilevered diagonal strut supporting the far tip!
        add_box(f"CantStrutLong_{sx}", col, (sx, 1.85, -2.20), (0.34, 7.60, 0.34), M["wood_dark"], (26, 0, 0))
        add_box(f"CantStrutMid_{sx}",  col, (sx, 0.20, -1.85), (0.30, 4.40, 0.30), M["wood_dark"], (36, 0, 0))
        add_box(f"BackLeg_{sx}",       col, (sx, -3.6, -2.10), (0.34, 0.34, 3.30), M["wood_dark"])
    # Transverse X-bracing between left & right trestle bents
    add_box("TrestleCross1", col, (0, -1.6, -2.6), (4.0, 0.24, 0.24), M["wood_dark"])
    add_box("TrestleCross2", col, (0,  1.2, -2.3), (4.0, 0.24, 0.24), M["wood_dark"])
    add_box("TrestleDiag1",  col, (0, -1.6, -2.1), (4.2, 0.20, 0.20), M["wood_dark"], (0, 32, 0))
    add_box("TrestleDiag2",  col, (0, -1.6, -2.1), (4.2, 0.20, 0.20), M["wood_dark"], (0, -32, 0))

    # Sturdy 3-sided Timber Railings (West -X, East +X, Far Tip +Y; Entrance -Y completely open!)
    for side in (-1, 1):
        rx = side * (W * 0.5 - 0.16)
        add_box(f"RailTop_{side}", col, (rx, (Y0+Y1)*0.5, 0.96), (0.18, L, 0.14), M["wood_dark"], bevel=0.02)
        add_box(f"RailMid_{side}", col, (rx, (Y0+Y1)*0.5, 0.50), (0.12, L, 0.10), M["wood"])
        for i in range(8):
            py = Y0 + 0.25 + i * ((L - 0.50) / 7.0)
            add_box(f"Post_{side}_{i}", col, (rx, py, 0.52), (0.20, 0.20, 1.04), M["wood_dark"])
    # Solid closed far-tip railing at Y1 - 0.16 (visual barrier matching Godot 4m invisible wall!)
    add_box("RailTip_Top", col, (0, Y1 - 0.16, 0.96), (W, 0.20, 0.16), M["wood_dark"], bevel=0.02)
    add_box("RailTip_Mid", col, (0, Y1 - 0.16, 0.50), (W, 0.14, 0.12), M["wood"])
    for px in (-1.2, 0.0, 1.2):
        add_box(f"PostTip_{px}", col, (px, Y1 - 0.16, 0.52), (0.20, 0.20, 1.04), M["wood_dark"])

    # Small Terracotta-Roofed Guild Checkpoint Booth perched on West side of deck (Sheet 01B!)
    bx, by = -1.75, -1.2
    add_box("Booth_Body", col, (bx, by, 1.10), (1.35, 1.85, 2.20), M["wood"], bevel=0.02)
    add_pitched_roof_slabs("Booth_Roof", col, (bx, by, 2.18), 1.40, 1.90, 0.85, M["roof"], M["wood_dark"],
                           overhang_x=0.28, overhang_y=0.30, thick=0.14, ridge_along_x=False)
    add_wall_lantern(col, M, "Booth_Lantern", (bx + 0.68, by, 1.95), face_y=1)

    # Angled Wooden Jib Winch Crane on East rail (Sheet 01B!)
    add_box("WinchBase", col, (1.75, 1.2, 0.55), (0.95, 1.10, 1.10), M["wood_dark"], bevel=0.02)
    add_cyl("WinchDrum", col, (1.75, 1.2, 0.82), 0.30, 0.30, 0.85, 10, M["iron"], (0, 90, 0))
    add_box("JibBoom",   col, (1.75, 2.35, 2.25), (0.24, 3.60, 0.24), M["wood_dark"], (46, 0, 0))
    add_box("JibStrut",  col, (1.75, 1.65, 1.55), (0.18, 2.00, 0.18), M["wood_dark"], (18, 0, 0))

    # Twin Projecting Tip Hoist Beams + Iron Cables + Roofed Wooden Gondola Basket hanging over Abyss!
    for sx in (-1.35, 1.35):
        add_box(f"TipBeam_{sx}", col, (sx, Y1 + 0.95, 0.25), (0.28, 3.20, 0.32), M["wood_dark"], (-6, 0, 0))
    add_box("TipCrossBar", col, (0, Y1 + 2.15, 0.42), (3.40, 0.26, 0.28), M["wood_dark"])
    # Hanging Roofed Wooden Gondola Basket (Sheet 01B!)
    gy, gz = Y1 + 2.15, -3.15
    add_box("Gondola_Floor", col, (0, gy, gz), (2.35, 1.85, 0.22), M["wood"], bevel=0.02)
    for rx, ry, rw, rd in [(0,0.86,2.35,0.14),(0,-0.86,2.35,0.14),(-1.10,0,0.14,1.85),(1.10,0,0.14,1.85)]:
        add_box(f"Gond_Wall_{rx}_{ry}", col, (rx, gy+ry, gz+0.48), (rw, rd, 0.85), M["wood"])
    for cx in (-1.05, 1.05):
        for cy in (-0.82, 0.82):
            add_box(f"Gond_Post_{cx}_{cy}", col, (cx, gy+cy, gz+1.05), (0.10, 0.10, 1.95), M["wood_dark"])
    add_pitched_roof_slabs("Gond_Roof", col, (0, gy, gz+2.02), 2.35, 1.85, 0.62, M["wood_dark"], M["wood"],
                           overhang_x=0.22, overhang_y=0.22, thick=0.10, ridge_along_x=True)
    # 2 main iron hoist cables connecting TipCrossBar to Gondola Roof!
    for cx in (-1.0, 1.0):
        add_cyl(f"HoistCable_{cx}", col, (cx, gy, gz + 2.95), 0.045, 0.045, 1.95, 6, M["iron"])

    # Blue Guild Pennant Flag near entrance corner
    add_cyl("PierFlag_Pole", col, (-2.25, Y0 + 0.65, 2.75), 0.07, 0.05, 5.50, 8, M["wood_dark"])
    add_box("PierFlag_Cloth", col, (-1.35, Y0 + 0.65, 4.95), (1.75, 0.06, 0.95), M["banner_blue"])

    return save_and_export_single_mesh("SM_Orth_WharfCrane", col)


def build_forge_v2():
    """Gabled Open-Air Timber Blacksmith Forge Pavilion matching Sheet 01A Bottom-Center!"""
    col, _ = reset_kit_scene("SM_Orth_Forge")
    M = create_orth_palette()
    W, D, H = 6.6, 4.6, 3.15

    # Cobble-stone paved smithy pad
    add_box("Forge_Pad", col, (0, 0, 0.10), (W + 0.4, D + 0.4, 0.20), M["stone_trim"], bevel=0.03)
    # 4 heavy stone-footed corner oak posts + knee braces + open timber trusses
    for sx in (-1, 1):
        for sy in (-1, 1):
            px, py = sx * (W*0.5 - 0.25), sy * (D*0.5 - 0.25)
            add_box(f"Foot_{sx}_{sy}", col, (px, py, 0.42), (0.48, 0.48, 0.68), M["stone"], bevel=0.03)
            add_box(f"Post_{sx}_{sy}", col, (px, py, 1.95), (0.28, 0.28, 2.45), M["wood_dark"], bevel=0.02)
            add_box(f"BraceX_{sx}_{sy}", col, (px - sx*0.42, py, 2.72), (0.85, 0.16, 0.18), M["wood_dark"], (0, sx*40, 0))
            add_box(f"BraceY_{sx}_{sy}", col, (px, py - sy*0.42, 2.72), (0.16, 0.85, 0.18), M["wood_dark"], (-sy*40, 0, 0))
    # Horizontal roof beams + true pitched gabled terracotta roof!
    for sy in (-1, 1):
        add_box(f"EaveBeam_{sy}", col, (0, sy*(D*0.5 - 0.25), H), (W, 0.26, 0.26), M["wood_dark"])
    for sx in (-1, 1):
        add_box(f"TieBeam_{sx}", col, (sx*(W*0.5 - 0.25), 0, H), (0.26, D, 0.26), M["wood_dark"])
    add_pitched_roof_slabs("Forge_Roof", col, (0, 0, H - 0.02), W, D, 1.85, M["roof"], M["wood_dark"],
                           overhang_x=0.55, overhang_y=0.58, thick=0.20, ridge_along_x=True)

    # Centered Arched Stone Blast Furnace + Glowing Firebox + Tall Ridge Chimney (Sheet 01A!)
    add_box("Furnace_Base",   col, (0.0, 0.95, 0.85), (2.45, 1.75, 1.50), M["stone"], bevel=0.05)
    add_box("Furnace_Ledge",  col, (0.0, 0.25, 0.82), (2.60, 0.65, 0.24), M["stone_trim"], bevel=0.03)
    add_box("Furnace_Hood",   col, (0.0, 1.00, 2.05), (2.10, 1.55, 1.15), M["stone"], bevel=0.05)
    add_box("Furnace_Chimney",col, (0.0, 0.85, 4.15), (1.12, 1.12, 3.30), M["stone"], bevel=0.04)
    add_box("Furnace_Cap",    col, (0.0, 0.85, 5.88), (1.36, 1.36, 0.22), M["stone_trim"], bevel=0.03)
    add_box("Furnace_Fire",   col, (0.0, 0.14, 1.18), (1.28, 0.22, 0.86), M["ember"])
    add_box("Furnace_ArchTop",col, (0.0, 0.10, 1.66), (1.58, 0.28, 0.24), M["stone_trim"], bevel=0.03)

    # Forged Iron Anvil on Oak Stump centered in front + Quench Trough + Tool Rack + Coal Box!
    add_cyl("Anvil_Stump", col, (0.0, -1.15, 0.44), 0.44, 0.40, 0.68, 10, M["wood_dark"])
    add_box("Anvil_Base",  col, (0.0, -1.15, 0.86), (0.85, 0.38, 0.22), M["iron"], bevel=0.02)
    add_box("Anvil_Body",  col, (0.0, -1.15, 1.06), (1.18, 0.34, 0.24), M["iron"], bevel=0.03)
    add_cyl("Anvil_Horn",  col, (-0.72, -1.15, 1.08), 0.16, 0.03, 0.48, 8, M["iron"], (0, -90, 0))
    # Stone water quench trough on East side
    add_box("Quench_Trough", col, (2.05, 0.20, 0.56), (1.25, 0.95, 0.92), M["stone_trim"], bevel=0.03)
    add_box("Quench_Water",  col, (2.05, 0.20, 0.96), (0.98, 0.68, 0.10), M["water"])
    # Coal crate & oak water barrel on West side
    add_box("Coal_Bin",     col, (-2.15, -0.55, 0.48), (1.10, 0.85, 0.76), M["wood_dark"], bevel=0.02)
    add_cyl("Water_Barrel", col, (-2.05, 0.65, 0.56), 0.38, 0.36, 0.92, 12, M["wood"])

    return save_and_export_single_mesh("SM_Orth_Forge", col)


if __name__ == "__main__":
    res = [build_clocktower_v2(), build_wharf_crane_v2(), build_forge_v2()]
    print("UPGRADE_HEROES_DONE:", json.dumps(res, indent=2))
