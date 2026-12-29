"""Build the Octopath Traveler II Dual-Floor Hero Tavern Interior Diorama (Scheme C) in Blender 5.3:
  1. SM_BC_TavernFloor1.glb     — Ground Floor tavern hall (14.8m x 10.2m, Z=0..3.2m):
                                   * Architectural alignment with SM_BC_OctopathTavern exterior:
                                     - North-East Arched Stone Hearth Fireplace (directly under exterior chimney!)
                                     - North-West Paneled Oak Bar Counter (0.74m chibi height) + Stocked Bottle Rack + Kegs
                                     - North-Center Framed 7-Layer Abyss Expedition Map & Bounty Board
                                     - Crimson Abyss Medallion Hearth Rug, Dining Table Sets & Wagon-Wheel Chandelier
  2. SM_BC_TavernStaircase.glb  — Continuous East-Wall Wooden Staircase (15 oak treads, 31.6 deg slope,
                                   Z=0.0m -> Z=3.20m) for zero-cutscene, seamless 1F <-> 2F walking!
  3. SM_BC_TavernFloor2.glb     — Complete Second Floor (Z=3.20..6.75m) with open Stairwell Cutout & Guard Banister
                                   overlooking 1F, North-East Stone Chimney Flue continuation, West Adventurer Suite
                                   (bed + indigo quilt, writing desk, treasure chest), East Chimney Guest Room
                                   (bed + crimson quilt, bookshelf, chimney stack), Sunlit Corridor & Balcony Doorway!
  4. SM_BC_TavernBalcony.glb    — Walkable Exterior East Wooden Balcony (X=+7.4..+10.2, Z=3.20m) matching
                                   SM_BC_OctopathTavern's exterior east balcony with half-timber facade, balusters,
                                   flowerboxes, hanging lantern & rain-wettable timber!

All seamless textures strictly locked to 40 px/m (3.2m tile) + outward normals + baked Vertex-Color AO!
Run headless:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python assets/blender/beauty_corner/build_tavern_interior.py
"""

import os
import sys
import math
import json
import bpy
import bmesh

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../.."))
sys.path.insert(0, os.path.join(ROOT, "tools"))

HD2D_DIR = os.path.join(ROOT, "assets/textures/hd2d_pbr")
BC_TEX = os.path.join(ROOT, "assets/textures/beauty_corner")
TI_TEX = os.path.join(ROOT, "assets/textures/tavern_interior")
BLEND_OUT = os.path.join(ROOT, "assets/blender/beauty_corner")
GLB_OUT = os.path.join(ROOT, "assets/models/beauty_corner")
os.makedirs(BLEND_OUT, exist_ok=True)
os.makedirs(GLB_OUT, exist_ok=True)

WORLD_TILE_M = 3.2
W_ROOM = 14.8
D_ROOM = 10.2
F2_Z = 3.20
H1 = 3.20
H2 = 3.55


def reset_scene(name: str):
    bpy.ops.wm.read_homefile(use_empty=True)
    bpy.context.scene.unit_settings.system = 'METRIC'
    bpy.context.scene.unit_settings.scale_length = 1.0
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def load_img(path: str, cs: str = 'sRGB'):
    img = bpy.data.images.load(path, check_existing=False)
    img.colorspace_settings.name = cs
    return img


def make_mat(name, alb=None, norm=None, rough=None, emi=None, tint=None,
             n_str=0.45, spec=0.16, def_rough=0.86, met=0.0, emi_str=0.0, use_ao=True):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out_n = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out_n.inputs["Surface"])
    bsdf.inputs["Metallic"].default_value = met
    bsdf.inputs["Roughness"].default_value = def_rough
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = spec

    col_out = None
    if alb and os.path.exists(alb):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = load_img(alb, 'sRGB')
        t.interpolation = 'Closest'
        col_out = t.outputs["Color"]
        if tint is not None:
            m = nt.nodes.new("ShaderNodeMix"); m.data_type = 'RGBA'; m.blend_type = 'MULTIPLY'
            m.inputs["Factor"].default_value = 1.0; m.inputs[7].default_value = tint
            nt.links.new(col_out, m.inputs[6])
            col_out = m.outputs[2]
    elif tint is not None:
        r = nt.nodes.new("ShaderNodeRGB"); r.outputs[0].default_value = tint
        col_out = r.outputs[0]

    if col_out is not None:
        if use_ao:
            vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
            ma = nt.nodes.new("ShaderNodeMix"); ma.data_type = 'RGBA'; ma.blend_type = 'MULTIPLY'
            ma.inputs["Factor"].default_value = 1.0
            nt.links.new(col_out, ma.inputs[6]); nt.links.new(vc.outputs["Color"], ma.inputs[7])
            nt.links.new(ma.outputs[2], bsdf.inputs["Base Color"])
        else:
            nt.links.new(col_out, bsdf.inputs["Base Color"])

    if rough and os.path.exists(rough):
        tr = nt.nodes.new("ShaderNodeTexImage"); tr.image = load_img(rough, 'Non-Color'); tr.interpolation = 'Closest'
        nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    if norm and os.path.exists(norm):
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = load_img(norm, 'Non-Color'); tn.interpolation = 'Closest'
        nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = n_str
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    if emi and os.path.exists(emi) and emi_str > 0.0:
        te = nt.nodes.new("ShaderNodeTexImage"); te.image = load_img(emi, 'sRGB'); te.interpolation = 'Closest'
        nt.links.new(te.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emi_str
    return mat


def create_palette():
    return {
        "floor": make_mat(
            "M_TI_OakFloor",
            os.path.join(TI_TEX, "ti_oak_floor_albedo.png"),
            os.path.join(TI_TEX, "ti_oak_floor_normal.png"),
            os.path.join(TI_TEX, "ti_oak_floor_roughness.png"),
            tint=(1.0, 0.96, 0.92, 1.0), n_str=0.38, spec=0.24
        ),
        "wainscot": make_mat(
            "M_TI_Wainscot",
            os.path.join(TI_TEX, "ti_wainscot_albedo.png"),
            os.path.join(TI_TEX, "ti_wainscot_normal.png"),
            os.path.join(TI_TEX, "ti_wainscot_roughness.png"),
            tint=(0.96, 0.92, 0.88, 1.0), n_str=0.44, spec=0.14
        ),
        "plaster": make_mat(
            "M_TI_Plaster",
            os.path.join(HD2D_DIR, "hd2d_plaster_albedo.png"),
            os.path.join(HD2D_DIR, "hd2d_plaster_normal.png"),
            os.path.join(HD2D_DIR, "hd2d_plaster_roughness.png"),
            tint=(0.96, 0.90, 0.80, 1.0), n_str=0.34, spec=0.10
        ),
        "roof": make_mat(
            "M_TI_RoofTile",
            os.path.join(HD2D_DIR, "hd2d_roof_tile_albedo.png"),
            os.path.join(HD2D_DIR, "hd2d_roof_tile_normal.png"),
            os.path.join(HD2D_DIR, "hd2d_roof_tile_roughness.png"),
            tint=(0.92, 0.78, 0.70, 1.0), n_str=0.58, spec=0.16
        ),
        "wood": make_mat(
            "M_TI_OakFurniture",
            os.path.join(HD2D_DIR, "hd2d_wood_albedo.png"),
            os.path.join(HD2D_DIR, "hd2d_wood_normal.png"),
            os.path.join(HD2D_DIR, "hd2d_wood_roughness.png"),
            tint=(0.86, 0.74, 0.62, 1.0), n_str=0.46, spec=0.18
        ),
        "wood_dark": make_mat(
            "M_TI_DarkBeam",
            os.path.join(HD2D_DIR, "hd2d_wood_albedo.png"),
            os.path.join(HD2D_DIR, "hd2d_wood_normal.png"),
            os.path.join(HD2D_DIR, "hd2d_wood_roughness.png"),
            tint=(0.44, 0.31, 0.22, 1.0), n_str=0.50, spec=0.16
        ),
        "stone": make_mat(
            "M_TI_HearthStone",
            os.path.join(BC_TEX, "bc_stone_calm_albedo.png"),
            os.path.join(BC_TEX, "bc_stone_calm_normal.png"),
            os.path.join(BC_TEX, "bc_stone_calm_roughness.png"),
            tint=(0.86, 0.82, 0.78, 1.0), n_str=0.54, spec=0.14
        ),
        "cutaway": make_mat(
            "M_TI_StageCutaway", None, None, None,
            tint=(0.045, 0.038, 0.048, 1.0), def_rough=0.98, spec=0.02, use_ao=False
        ),
        "soot": make_mat(
            "M_TI_FireboxSoot", None, None, None,
            tint=(0.06, 0.045, 0.045, 1.0), def_rough=0.98, spec=0.04, use_ao=False
        ),
        "iron": make_mat(
            "M_TI_WroughtIron",
            os.path.join(HD2D_DIR, "hd2d_wood_albedo.png"), None, None,
            tint=(0.14, 0.14, 0.17, 1.0), met=0.82, def_rough=0.42, spec=0.35
        ),
        "brass": make_mat(
            "M_TI_BrassRail", None, None, None,
            tint=(0.82, 0.64, 0.28, 1.0), met=0.84, def_rough=0.32, spec=0.50, use_ao=False
        ),
        "rug": make_mat(
            "M_TI_HearthRug",
            os.path.join(TI_TEX, "ti_hearth_rug_albedo.png"), None, None,
            def_rough=0.96, spec=0.06, use_ao=True
        ),
        "runner": make_mat(
            "M_TI_CorridorRunner",
            os.path.join(TI_TEX, "ti_corridor_runner_albedo.png"), None, None,
            def_rough=0.96, spec=0.06, use_ao=True
        ),
        "bottles": make_mat(
            "M_TI_BottleShelf",
            os.path.join(TI_TEX, "ti_bottle_shelf_albedo.png"),
            os.path.join(TI_TEX, "ti_bottle_shelf_normal.png"), None,
            n_str=0.55, def_rough=0.45, spec=0.42, use_ao=True
        ),
        "bookshelf": make_mat(
            "M_TI_Bookshelf",
            os.path.join(TI_TEX, "ti_bookshelf_albedo.png"),
            os.path.join(TI_TEX, "ti_bookshelf_normal.png"), None,
            n_str=0.52, def_rough=0.82, spec=0.14, use_ao=True
        ),
        "chest": make_mat(
            "M_TI_TreasureChest",
            os.path.join(TI_TEX, "ti_chest_albedo.png"),
            os.path.join(TI_TEX, "ti_chest_normal.png"), None,
            n_str=0.55, def_rough=0.72, spec=0.22, use_ao=True
        ),
        "quilt_crimson": make_mat(
            "M_TI_QuiltCrimson",
            os.path.join(TI_TEX, "ti_quilt_crimson_albedo.png"), None, None,
            def_rough=0.94, spec=0.06, use_ao=True
        ),
        "quilt_indigo": make_mat(
            "M_TI_QuiltIndigo",
            os.path.join(TI_TEX, "ti_quilt_indigo_albedo.png"), None, None,
            def_rough=0.94, spec=0.06, use_ao=True
        ),
        "pillow": make_mat(
            "M_TI_PillowLinen", None, None, None,
            tint=(0.92, 0.88, 0.80, 1.0), def_rough=0.92, spec=0.06, use_ao=True
        ),
        "map_board": make_mat(
            "M_TI_AbyssMap",
            os.path.join(TI_TEX, "ti_abyss_map_board_albedo.png"), None, None,
            def_rough=0.90, spec=0.10, use_ao=False
        ),
        "embers": make_mat(
            "M_TI_HearthEmbers",
            os.path.join(TI_TEX, "ti_hearth_embers_albedo.png"), None, None,
            os.path.join(TI_TEX, "ti_hearth_embers_emission.png"),
            def_rough=0.40, emi_str=3.2, use_ao=False
        ),
        "window_in": make_mat(
            "M_TI_IndoorWindow",
            os.path.join(TI_TEX, "ti_window_glass_albedo.png"), None, None,
            os.path.join(TI_TEX, "ti_window_glass_emission.png"),
            def_rough=0.22, spec=0.48, emi_str=1.7, use_ao=False
        ),
        "candle": make_mat(
            "M_TI_CandleGlow",
            os.path.join(BC_TEX, "bc_lantern_glass_albedo.png"), None, None,
            os.path.join(BC_TEX, "bc_lantern_glass_emission.png"),
            def_rough=0.25, emi_str=3.8, use_ao=False
        ),
        "flowerbox": make_mat(
            "M_TI_Flowerbox",
            os.path.join(BC_TEX, "bc_flowerbox_albedo.png"), None, None,
            def_rough=0.90, spec=0.10, use_ao=True
        ),
        "foliage_top": make_mat(
            "M_TI_PlanterFoliage", None, None, None,
            tint=(0.18, 0.34, 0.16, 1.0), def_rough=0.92, spec=0.06, use_ao=True
        ),
    }


def add_box(col, name, center, size, mat, rot_deg=(0, 0, 0), bevel=0.0, taper_top=1.0, uv_mode="world",
            wall_z0=0.0, wall_h=3.20):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        t = taper_top if v.co.z > 0 else 1.0
        v.co.x *= size[0] * t
        v.co.y *= size[1] * t
        v.co.z *= size[2]
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=1, affect='EDGES')
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    uv_layer = bm.loops.layers.uv.new("UVMap")
    if uv_mode in ("fit_front", "fit_top", "wainscot_wall", "wainscot_upper"):
        for f in bm.faces:
            n = f.normal
            coords = [l.vert.co for l in f.loops]
            if uv_mode == "fit_top" or (abs(n.z) >= abs(n.x) and abs(n.z) >= abs(n.y)):
                us = [c.x for c in coords]; vs = [c.y for c in coords]
                flip_u = False
            elif abs(n.y) >= abs(n.x):
                us = [c.x for c in coords]; vs = [c.z for c in coords]
                flip_u = (n.y > 0)
            else:
                us = [c.y for c in coords]; vs = [c.z for c in coords]
                flip_u = (n.x < 0)
            u0, u1 = min(us), max(us)
            v0, v1 = min(vs), max(vs)
            du = max(u1 - u0, 1e-4)
            dv = max(v1 - v0, 1e-4)
            for l, uvx, uvy in zip(f.loops, us, vs):
                if uv_mode in ("wainscot_wall", "wainscot_upper"):
                    # WORLD-COORDINATE VERTICAL UV: every wall, cutaway, partition & lintel on the same floor
                    # shares the exact unified [wall_z0, wall_z0 + wall_h] mapping -> ZERO scale mismatch or seam step!
                    wz = center[2] + l.vert.co.z
                    t_z = max(0.0, min(1.0, (wz - wall_z0) / max(wall_h, 0.1)))
                    uu = (uvx - u0) / WORLD_TILE_M
                    if uv_mode == "wainscot_upper":
                        # Exterior cream plaster facade strictly samples the clean plaster zone (0.56..0.88) in world height!
                        vv = 0.56 + 0.32 * t_z
                    else:
                        vv = t_z
                else:
                    uu = (uvx - u0) / du
                    if flip_u:
                        uu = 1.0 - uu
                    vv = (uvy - v0) / dv
                l[uv_layer].uv = (uu, vv)
    bm.to_mesh(mesh); bm.free()
    obj.location = center
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    obj.data.materials.append(mat)
    obj["uv_mode"] = uv_mode
    return obj


def add_timber_bay(col, M, prefix, x_face, y0, y1, z0, z1, include_braces=True, add_mid_rail=True):
    """Parametric Half-Timber Wall Bay (Rule 3): builds Left/Right vertical posts, bottom sill,
    top plate, optional mid rail, and mathematically corner-to-corner knee braces (ZERO floating sticks!).
    """
    ym = (y0 + y1) * 0.5
    bay_w = y1 - y0
    bay_h = z1 - z0
    t_post = 0.16
    t_depth = 0.12
    # Vertical framing posts at BOTH ends of the bay
    add_box(col, f"{prefix}_PostL", (x_face, y0 + t_post * 0.5, z0 + bay_h * 0.5), (t_depth, t_post, bay_h), M["wood_dark"], bevel=0.015)
    add_box(col, f"{prefix}_PostR", (x_face, y1 - t_post * 0.5, z0 + bay_h * 0.5), (t_depth, t_post, bay_h), M["wood_dark"], bevel=0.015)
    # Horizontal sill & top plate beams spanning exact post-to-post
    add_box(col, f"{prefix}_Sill",  (x_face, ym, z0 + 0.09), (t_depth, bay_w, 0.18), M["wood_dark"], bevel=0.015)
    add_box(col, f"{prefix}_Plate", (x_face, ym, z1 - 0.10), (t_depth, bay_w, 0.20), M["wood_dark"], bevel=0.015)
    if add_mid_rail:
        add_box(col, f"{prefix}_MidRail", (x_face, ym, z0 + 1.32), (t_depth * 0.9, bay_w - t_post, 0.14), M["wood_dark"])
    if include_braces and bay_w >= 1.3:
        # Two crisp 45-degree upper knee braces anchored strictly from Post inner face -> Top Plate soffit!
        br_len = min(0.88, bay_w * 0.34)
        off_y = br_len * 0.35
        off_z = br_len * 0.35
        # Left upper corner brace (PostL -> Plate)
        add_box(col, f"{prefix}_BraceL", (x_face, y0 + t_post + off_y - 0.04, z1 - 0.20 - off_z + 0.04),
                (t_depth * 0.85, br_len, 0.12), M["wood_dark"], (45.0, 0, 0))
        # Right upper corner brace (PostR -> Plate)
        add_box(col, f"{prefix}_BraceR", (x_face, y1 - t_post - off_y + 0.04, z1 - 0.20 - off_z + 0.04),
                (t_depth * 0.85, br_len, 0.12), M["wood_dark"], (-45.0, 0, 0))


def add_wooden_planter(col, M, name, center, length_y, depth_x=0.34, height=0.40):
    """3D oak planter box with lush sculpted foliage mound on top (ZERO stretched side textures on top face!)."""
    cx, cy, cz = center
    # Solid oak wooden planter trough + dark trim lip
    add_box(col, f"{name}_Trough", (cx, cy, cz + height * 0.42), (depth_x, length_y, height * 0.84), M["wood_dark"], bevel=0.015)
    add_box(col, f"{name}_Rim",    (cx, cy, cz + height * 0.86), (depth_x + 0.05, length_y + 0.05, 0.07), M["wood"], bevel=0.01)
    # Lush layered foliage cushion + bright blossom tufts on top (no stretched UV!)
    add_box(col, f"{name}_BushMain", (cx, cy, cz + height + 0.06), (depth_x * 0.84, length_y * 0.90, 0.16), M["foliage_top"], bevel=0.04)
    n_tufts = max(2, int(round(length_y / 0.38)))
    for i in range(n_tufts):
        ty = cy - length_y * 0.34 + (length_y * 0.68) * (i / max(1, n_tufts - 1))
        add_box(col, f"{name}_Tuft_{i}", (cx, ty, cz + height + 0.16), (0.20, 0.24, 0.12), M["foliage_top"], (0, 0, (i % 2) * 18 - 9), bevel=0.03)


def add_cyl(col, name, center, rb, rt, h, segs, mat, rot_deg=(0, 0, 0), uv_mode="world"):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=rb, radius2=rt, depth=h)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.loops.layers.uv.new("UVMap")
    bm.to_mesh(mesh); bm.free()
    obj.location = center
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    obj.data.materials.append(mat)
    obj["uv_mode"] = uv_mode
    return obj


def add_indoor_window(col, M, wname, pos, rot_z, w=1.45, h=1.65):
    rad = math.radians(rot_z); c, s = math.cos(rad), math.sin(rad)
    def l2w(lx, ly, lz):
        return (pos[0] + lx * c - ly * s, pos[1] + lx * s + ly * c, pos[2] + lz)
    add_box(col, f"{wname}_Glass", l2w(0, -0.02, 0), (w, 0.08, h), M["window_in"], (0, 0, rot_z), uv_mode="fit_front")
    add_box(col, f"{wname}_Sill", l2w(0, -0.14, -h * 0.5 - 0.07), (w + 0.34, 0.34, 0.14), M["wood_dark"], (0, 0, rot_z), bevel=0.025)
    add_box(col, f"{wname}_Head", l2w(0, -0.10,  h * 0.5 + 0.07), (w + 0.30, 0.24, 0.15), M["wood_dark"], (0, 0, rot_z), bevel=0.02)
    for side in (-1, 1):
        add_box(col, f"{wname}_Jamb{side}", l2w(side * (w * 0.5 + 0.08), -0.08, 0), (0.16, 0.22, h), M["wood_dark"], (0, 0, rot_z))


def add_backed_chair(col, M, name, pos, rot_z_deg):
    rad = math.radians(rot_z_deg); c, s = math.cos(rad), math.sin(rad)
    def l2w(lx, ly, lz):
        return (pos[0] + lx * c - ly * s, pos[1] + lx * s + ly * c, pos[2] + lz)
    add_box(col, f"{name}_Seat", l2w(0, 0, 0.46), (0.50, 0.48, 0.07), M["wood"], (0, 0, rot_z_deg), bevel=0.015)
    for sx in (-0.20, 0.20):
        for sy in (-0.19, 0.19):
            lh = 0.96 if sy > 0 else 0.44
            add_box(col, f"{name}_Leg_{sx}_{sy}", l2w(sx, sy, lh * 0.5), (0.065, 0.065, lh), M["wood_dark"], (0, 0, rot_z_deg))
    add_box(col, f"{name}_BackTop", l2w(0, 0.19, 0.90), (0.48, 0.055, 0.14), M["wood"], (0, 0, rot_z_deg), bevel=0.01)
    add_box(col, f"{name}_BackMid", l2w(0, 0.19, 0.70), (0.42, 0.045, 0.10), M["wood"], (0, 0, rot_z_deg))


def add_dining_table_set(col, M, name, pos, rot_z_deg=0.0, size=(2.20, 1.22)):
    rad = math.radians(rot_z_deg); c, s = math.cos(rad), math.sin(rad)
    def l2w(lx, ly, lz):
        return (pos[0] + lx * c - ly * s, pos[1] + lx * s + ly * c, pos[2] + lz)
    tw, td = size
    add_box(col, f"{name}_Top", l2w(0, 0, 0.76), (tw, td, 0.10), M["wood"], (0, 0, rot_z_deg), bevel=0.022)
    add_box(col, f"{name}_Apron", l2w(0, 0, 0.66), (tw - 0.28, td - 0.24, 0.12), M["wood_dark"], (0, 0, rot_z_deg))
    for sx in (-tw * 0.36, tw * 0.36):
        add_box(col, f"{name}_Trestle_{sx}", l2w(sx, 0, 0.37), (0.14, td - 0.22, 0.70), M["wood_dark"], (0, 0, rot_z_deg), bevel=0.015)
        add_box(col, f"{name}_Foot_{sx}", l2w(sx, 0, 0.06), (0.20, td - 0.08, 0.12), M["wood_dark"], (0, 0, rot_z_deg), bevel=0.015)
    add_box(col, f"{name}_Stretcher", l2w(0, 0, 0.24), (tw * 0.78, 0.10, 0.10), M["wood_dark"], (0, 0, rot_z_deg))
    add_cyl(col, f"{name}_CandHolder", l2w(0.05, 0.0, 0.84), 0.10, 0.06, 0.05, 8, M["brass"])
    add_cyl(col, f"{name}_Candle", l2w(0.05, 0.0, 0.96), 0.045, 0.04, 0.21, 8, M["candle"])
    for mx, my in [(-0.54, 0.22), (0.60, -0.18)]:
        add_cyl(col, f"{name}_Mug_{mx}", l2w(mx, my, 0.90), 0.08, 0.07, 0.18, 8, M["wood"])
        add_cyl(col, f"{name}_MugBand_{mx}", l2w(mx, my, 0.94), 0.082, 0.082, 0.03, 8, M["brass"])
    add_backed_chair(col, M, f"{name}_Ch1", l2w(-0.52,  td * 0.5 + 0.30, 0), rot_z_deg + 8)
    add_backed_chair(col, M, f"{name}_Ch2", l2w( 0.52,  td * 0.5 + 0.30, 0), rot_z_deg - 10)
    add_backed_chair(col, M, f"{name}_Ch3", l2w(-0.48, -td * 0.5 - 0.32, 0), rot_z_deg + 172)


def add_oak_barrel(col, M, name, pos, scale=1.0, horizontal=False, rot_z=0.0):
    rot = (90, 0, rot_z) if horizontal else (0, 0, rot_z)
    z = pos[2] + (0.38 * scale if horizontal else 0.48 * scale)
    add_cyl(col, f"{name}_Body", (pos[0], pos[1], z), 0.34 * scale, 0.31 * scale, 0.94 * scale, 10, M["wood"], rot)
    for off in (-0.24, 0.24):
        if horizontal:
            rad = math.radians(rot_z)
            hx = pos[0] + math.sin(rad) * off * scale
            hy = pos[1] - math.cos(rad) * off * scale
            add_cyl(col, f"{name}_Hoop_{off}", (hx, hy, z), 0.35 * scale, 0.35 * scale, 0.055 * scale, 10, M["iron"], rot)
        else:
            add_cyl(col, f"{name}_Hoop_{off}", (pos[0], pos[1], z + off * scale), 0.35 * scale, 0.35 * scale, 0.055 * scale, 10, M["iron"], rot)


def add_guest_bed(col, M, name, pos, quilt_mat):
    """Cozy carved timber medieval inn bed facing South (-Y), headboard against North wall."""
    bx, by, bz = pos
    # Oak bed frame + four turned corner posts + tall carved headboard
    add_box(col, f"{name}_Frame", (bx, by, bz + 0.24), (1.58, 2.22, 0.26), M["wood_dark"], bevel=0.02)
    add_box(col, f"{name}_Headboard", (bx, by + 1.08, bz + 0.72), (1.66, 0.14, 1.18), M["wood_dark"], bevel=0.025)
    add_box(col, f"{name}_Footboard", (bx, by - 1.08, bz + 0.44), (1.64, 0.12, 0.62), M["wood_dark"], bevel=0.02)
    for sx in (-0.78, 0.78):
        add_box(col, f"{name}_PostN_{sx}", (bx + sx, by + 1.08, bz + 0.78), (0.14, 0.14, 1.56), M["wood_dark"], bevel=0.02)
        add_box(col, f"{name}_PostS_{sx}", (bx + sx, by - 1.08, bz + 0.48), (0.14, 0.14, 0.96), M["wood_dark"], bevel=0.02)
    # Plush quilted mattress + folded linen sheet + 2 soft linen pillows!
    add_box(col, f"{name}_Quilt", (bx, by - 0.02, bz + 0.48), (1.46, 2.02, 0.28), quilt_mat, bevel=0.04, uv_mode="fit_top")
    for px in (-0.34, 0.34):
        add_box(col, f"{name}_Pillow_{px}", (bx + px, by + 0.74, bz + 0.68), (0.58, 0.38, 0.18), M["pillow"], (14, 0, 0), bevel=0.04)


def finalize_and_export(col, name: str, floor_base_z=0.0, room_half_w=7.4, room_half_d=5.1):
    from audit_fix_kit_geometry import audit_and_fix_mesh_object
    objs = [o for o in col.objects if o.type == 'MESH' and len(o.data.polygons) > 0]
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    for o in objs:
        if o.get("uv_mode", "world") == "world":
            bm = bmesh.new(); bm.from_mesh(o.data)
            uv = bm.loops.layers.uv.active or bm.loops.layers.uv.new("UVMap")
            mw = o.matrix_world
            for f in bm.faces:
                n = (mw.to_3x3() @ f.normal).normalized()
                ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
                for l in f.loops:
                    wco = mw @ l.vert.co
                    if az >= ax and az >= ay:
                        l[uv].uv = (wco.x / WORLD_TILE_M, wco.y / WORLD_TILE_M)
                    elif ay >= ax:
                        l[uv].uv = (wco.x / WORLD_TILE_M, wco.z / WORLD_TILE_M)
                    else:
                        l[uv].uv = (wco.y / WORLD_TILE_M, wco.z / WORLD_TILE_M)
            bm.to_mesh(o.data); bm.free()
        audit_and_fix_mesh_object(o)

    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    merged = bpy.context.view_layer.objects.active
    merged.name = name
    merged.data.name = name + "_Mesh"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Bake warm cozy indoor Vertex-Color AO relative to this floor's elevation!
    mesh = merged.data
    col_attr = mesh.color_attributes.get("Col") or mesh.color_attributes.new(name="Col", type='BYTE_COLOR', domain='CORNER')
    mesh.color_attributes.active_color = col_attr
    mesh.color_attributes.render_color_index = mesh.color_attributes.find("Col")

    for poly in mesh.polygons:
        n = poly.normal
        dir_ao = 0.66 if n.z < -0.35 else (0.91 if abs(n.z) < 0.25 else 1.0)
        for li in poly.loop_indices:
            vco = mesh.vertices[mesh.loops[li].vertex_index].co
            rel_z = max(0.0, vco.z - floor_base_z)
            wall_dist = min(room_half_w - min(abs(vco.x), room_half_w), room_half_d - min(abs(vco.y), room_half_d))
            perim_t = min(1.0, max(0.0, wall_dist / 1.10))
            perim_ao = 0.76 + 0.24 * perim_t if vco.x <= room_half_w + 0.2 else 0.90
            h_t = min(1.0, rel_z / 0.52)
            floor_ao = 0.78 + 0.22 * h_t if abs(n.z) < 0.5 else 1.0
            ao = min(1.0, dir_ao * perim_ao * floor_ao)
            col_attr.data[li].color = (ao, ao * 0.98, ao * 0.96, 1.0)

    bpath = os.path.join(BLEND_OUT, f"{name}.blend")
    gpath = os.path.join(GLB_OUT, f"{name}.glb")
    bpy.ops.wm.save_as_mainfile(filepath=bpath)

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
        export_vertex_color='ACTIVE',
        export_animations=False,
    )
    tris = sum(max(1, len(p.vertices) - 2) for p in merged.data.polygons)
    return {"asset": name, "tris": tris, "mats": len(merged.data.materials), "bytes": os.path.getsize(gpath)}


# =============================================================================
# 1. SM_BC_TavernFloor1 — Ground Floor Tavern Hall (Aligned NE Fireplace + NW Bar!)
# =============================================================================
def build_floor1():
    col = reset_scene("SM_BC_TavernFloor1")
    M = create_palette()
    W, D, H, TH = W_ROOM, D_ROOM, H1, 0.56

    # Main aged oak plank floor + dark cutaway plinth beneath
    add_box(col, "F1_OakFloor", (0, 0, -0.18), (W + 0.2, D + 0.2, 0.36), M["floor"], bevel=0.02)
    add_box(col, "F1_StageBase", (0, 0, -0.92), (W + 1.3, D + 1.3, 1.25), M["cutaway"])

    # North, West, East 1F walls (Z = 0 .. 3.20m) — West/East stop at exact D (zero corner box overlap!)
    add_box(col, "F1_WallN",  (0, D * 0.5 + TH * 0.5, H * 0.5), (W + TH * 2, TH, H), M["wainscot"], uv_mode="wainscot_wall", wall_z0=0.0, wall_h=H)
    add_box(col, "F1_WallW",  (-W * 0.5 - TH * 0.5, 0, H * 0.5), (TH, D, H), M["wainscot"], uv_mode="wainscot_wall", wall_z0=0.0, wall_h=H)
    add_box(col, "F1_WallE",  ( W * 0.5 + TH * 0.5, 0, H * 0.5), (TH, D, H), M["wainscot"], uv_mode="wainscot_wall", wall_z0=0.0, wall_h=H)
    add_box(col, "F1_WallSL", (-4.55, -D * 0.5 - TH * 0.5, 0.52), (5.9, TH, 1.04), M["wainscot"], uv_mode="wainscot_wall", wall_z0=0.0, wall_h=H)
    add_box(col, "F1_WallSR", ( 4.55, -D * 0.5 - TH * 0.5, 0.52), (5.9, TH, 1.04), M["wainscot"], uv_mode="wainscot_wall", wall_z0=0.0, wall_h=H)
    # Dark stage cutaway caps along top of F1 walls (clean cutaway rim when viewing F1 alone!)
    add_box(col, "F1_CapN", (0, D * 0.5 + TH * 0.5, H + 0.04), (W + TH * 2 + 0.08, TH + 0.08, 0.08), M["cutaway"])
    add_box(col, "F1_CapW", (-W * 0.5 - TH * 0.5, 0, H + 0.04), (TH + 0.08, D + TH * 2 + 0.08, 0.08), M["cutaway"])
    add_box(col, "F1_CapE", ( W * 0.5 + TH * 0.5, 0, H + 0.04), (TH + 0.08, D + TH * 2 + 0.08, 0.08), M["cutaway"])
    add_box(col, "F1_CapSL", (-4.55, -D * 0.5 - TH * 0.5, 1.08), (6.0, TH + 0.10, 0.12), M["cutaway"])
    add_box(col, "F1_CapSR", ( 4.55, -D * 0.5 - TH * 0.5, 1.08), (6.0, TH + 0.10, 0.12), M["cutaway"])

    # Heavy Dark-Oak Wall Pilasters positioned strictly BETWEEN windows (zero window/pillar collision!)
    for px in (-7.22, -1.25, 1.05, 5.25, 7.22):
        add_box(col, f"F1_PilN_{px}", (px, D * 0.5 - 0.10, H * 0.5), (0.32, 0.26, H), M["wood_dark"], bevel=0.02)
    for py in (-4.88, 0.0, 4.88):
        for sx in (-1, 1):
            add_box(col, f"F1_PilS_{sx}_{py}", (sx * (W * 0.5 - 0.10), py, H * 0.5), (0.26, 0.32, H), M["wood_dark"], bevel=0.02)
    add_box(col, "F1_CornN", (0, D * 0.5 - 0.12, H - 0.12), (W, 0.26, 0.24), M["wood_dark"], bevel=0.02)
    add_box(col, "F1_CornW", (-W * 0.5 + 0.12, 0, H - 0.12), (0.26, D, 0.24), M["wood_dark"], bevel=0.02)
    add_box(col, "F1_CornE", ( W * 0.5 - 0.12, 0, H - 0.12), (0.26, D, 0.24), M["wood_dark"], bevel=0.02)

    # Recessed 1F Leaded Windows centered cleanly inside West wall bays (+/-2.35, 1.3m clear of all pilasters!)
    add_indoor_window(col, M, "F1_WinW_N", (-W * 0.5 + 0.04,  2.35, 2.02), -90.0, w=1.42, h=1.42)
    add_indoor_window(col, M, "F1_WinW_S", (-W * 0.5 + 0.04, -2.35, 2.02), -90.0, w=1.42, h=1.42)
    add_indoor_window(col, M, "F1_WinN_C", (-0.15, D * 0.5 - 0.04, 2.34), 0.0, w=1.48, h=1.24)

    # Exit threshold & jambs (South Doorway X=0, Y=-5.1)
    add_box(col, "F1_ExitThresh", (0, -D * 0.5 - 0.10, 0.03), (2.95, 0.85, 0.08), M["stone"], bevel=0.02)
    for sx in (-1, 1):
        add_box(col, f"F1_ExitJamb_{sx}", (sx * 1.56, -D * 0.5 - 0.18, 0.56), (0.28, 0.58, 1.12), M["wood_dark"], bevel=0.02)
    add_box(col, "F1_ExitMat", (0.0, -4.45, 0.015), (2.45, 1.15, 0.03), M["rug"], uv_mode="fit_top")

    # -------------------------------------------------------------------------
    # NORTH-EAST ARCHED STONE HEARTH FIREPLACE (X = +2.85, Y = +4.45 -> DIRECTLY UNDER EXTERIOR CHIMNEY!)
    # -------------------------------------------------------------------------
    fx, fy = 2.85, 4.45
    add_box(col, "F1_HearthApron", (fx, fy - 0.55, 0.06), (3.55, 2.20, 0.12), M["stone"], bevel=0.03)
    add_box(col, "F1_FirePierL", (fx - 1.15, fy, 0.94), (0.88, 1.28, 1.68), M["stone"], bevel=0.04)
    add_box(col, "F1_FirePierR", (fx + 1.15, fy, 0.94), (0.88, 1.28, 1.68), M["stone"], bevel=0.04)
    add_box(col, "F1_FireLintel", (fx, fy - 0.04, 1.70), (3.25, 1.36, 0.40), M["stone"], bevel=0.04)
    add_box(col, "F1_FireKeystone", (fx, fy - 0.70, 1.72), (0.46, 0.20, 0.48), M["stone"], bevel=0.03)
    add_box(col, "F1_ChimneyBreast", (fx, fy + 0.08, 2.60), (2.68, 1.14, 1.24), M["stone"], bevel=0.04, taper_top=0.86)
    add_box(col, "F1_MantelShelf", (fx, fy - 0.20, 1.98), (3.60, 1.56, 0.17), M["wood_dark"], bevel=0.03)
    for sx in (-1.30, 1.30):
        add_box(col, f"F1_MantelCorb_{sx}", (fx + sx, fy - 0.74, 1.76), (0.20, 0.34, 0.30), M["wood_dark"], (26, 0, 0))
    add_cyl(col, "F1_MantelCandL", (fx - 1.18, fy - 0.76, 2.19), 0.05, 0.045, 0.22, 8, M["candle"])
    add_cyl(col, "F1_MantelCandR", (fx + 1.18, fy - 0.76, 2.19), 0.05, 0.045, 0.22, 8, M["candle"])
    add_cyl(col, "F1_MantelMug1", (fx - 0.58, fy - 0.72, 2.16), 0.085, 0.075, 0.18, 8, M["brass"])
    add_cyl(col, "F1_MantelMug2", (fx + 0.62, fy - 0.72, 2.16), 0.085, 0.075, 0.18, 8, M["wood"])

    add_box(col, "F1_FireboxBack", (fx, fy + 0.42, 0.84), (1.54, 0.24, 1.46), M["soot"])
    add_box(col, "F1_EmberBed", (fx, fy - 0.04, 0.17), (1.38, 0.84, 0.12), M["embers"], uv_mode="fit_top")
    add_cyl(col, "F1_FireLog1", (fx - 0.12, fy - 0.08, 0.33), 0.11, 0.10, 0.94, 8, M["wood_dark"], (12, 82, 18))
    add_cyl(col, "F1_FireLog2", (fx + 0.14, fy - 0.02, 0.35), 0.11, 0.10, 0.90, 8, M["wood_dark"], (-10, 84, -22))
    add_cyl(col, "F1_Cauldron", (fx, fy - 0.06, 0.72), 0.27, 0.21, 0.36, 10, M["iron"])
    add_cyl(col, "F1_CauldronChain", (fx, fy - 0.06, 1.18), 0.025, 0.025, 0.60, 6, M["iron"])
    # Crimson & Gold Abyss Medallion Hearth Rug right in front of the NE Fireplace!
    add_box(col, "F1_HearthRug", (fx - 0.15, fy - 2.65, 0.015), (4.10, 2.75, 0.03), M["rug"], uv_mode="fit_top")

    # -------------------------------------------------------------------------
    # NORTH-CENTER FRAMED 7-LAYER ABYSS EXPEDITION MAP & BOUNTY BOARD
    # -------------------------------------------------------------------------
    add_box(col, "F1_AbyssMapBoard", (-0.15, 5.02, 1.02), (1.66, 0.10, 1.06), M["map_board"], uv_mode="fit_front")

    # -------------------------------------------------------------------------
    # NORTH-WEST OAK BAR COUNTER (0.74m CHIBI HEIGHT!) + BOTTLE RACK + ALE KEGS
    # -------------------------------------------------------------------------
    bx, by = -4.05, 2.45
    add_box(col, "F1_BarFrontBody", (bx, by, 0.33), (5.00, 0.72, 0.66), M["wood_dark"], bevel=0.02)
    add_box(col, "F1_BarFrontTop",  (bx, by - 0.04, 0.695), (5.28, 0.98, 0.09), M["wood"], bevel=0.02)
    add_box(col, "F1_BarSideBody",  (bx + 2.18, by + 1.05, 0.33), (0.68, 2.10, 0.66), M["wood_dark"], bevel=0.02)
    add_box(col, "F1_BarSideTop",   (bx + 2.18, by + 1.05, 0.695), (0.94, 2.22, 0.09), M["wood"], bevel=0.02)
    add_cyl(col, "F1_BarFootrail",  (bx, by - 0.54, 0.15), 0.035, 0.035, 4.70, 8, M["brass"], (0, 90, 0))
    for rx in (-1.9, 0.0, 1.9):
        add_box(col, f"F1_BarBrk_{rx}", (bx + rx, by - 0.46, 0.15), (0.06, 0.22, 0.06), M["brass"])
    for mx in (-1.5, -0.35, 1.30):
        add_cyl(col, f"F1_BarMug_{mx}", (bx + mx, by - 0.12, 0.83), 0.085, 0.075, 0.18, 8, M["wood"])
        add_cyl(col, f"F1_BarMugR_{mx}", (bx + mx, by - 0.12, 0.88), 0.088, 0.088, 0.03, 8, M["brass"])
    add_cyl(col, "F1_BarCandle", (bx + 0.65, by - 0.16, 0.86), 0.048, 0.044, 0.22, 8, M["candle"])

    for sx in (-1.65, -0.55, 0.55, 1.65):
        stx, sty = bx + sx, by - 0.92
        add_cyl(col, f"F1_StoolT_{sx}", (stx, sty, 0.48), 0.23, 0.23, 0.065, 10, M["wood"])
        for a in (45, 135, 225, 315):
            ar = math.radians(a)
            add_cyl(col, f"F1_StoolL_{sx}_{a}", (stx + math.cos(ar) * 0.14, sty + math.sin(ar) * 0.14, 0.23),
                    0.033, 0.028, 0.46, 6, M["wood_dark"])

    # Stocked 3-tier Back-Bar Bottle Rack against North-West Wall (fits cleanly under Z=3.20m!)
    add_box(col, "F1_BackBarBase", (bx, 4.72, 0.44), (4.45, 0.66, 0.88), M["wood_dark"], bevel=0.02)
    add_box(col, "F1_BackBarRack", (bx, 4.86, 1.84), (4.20, 0.40, 1.92), M["bottles"], uv_mode="fit_front")
    add_box(col, "F1_BackBarCrown", (bx, 4.78, 2.88), (4.54, 0.56, 0.18), M["wood_dark"], bevel=0.025)
    add_oak_barrel(col, M, "F1_AleKegW", (bx - 2.75, 4.55, 0.10), scale=0.88, horizontal=True)
    add_oak_barrel(col, M, "F1_AleKegE", (bx + 2.65, 4.55, 0.10), scale=0.88, horizontal=True)

    # -------------------------------------------------------------------------
    # DINING TABLES, CORNER BARRELS & SUSPENDED WAGON-WHEEL CHANDELIER
    # -------------------------------------------------------------------------
    add_dining_table_set(col, M, "F1_TableW", (-4.35, -1.95, 0.0), rot_z_deg=6.0,  size=(2.20, 1.22))
    add_dining_table_set(col, M, "F1_TableE", ( 2.25, -2.05, 0.0), rot_z_deg=-7.0, size=(2.20, 1.22))
    add_oak_barrel(col, M, "F1_BarrelSW1", (-6.70, -4.25, 0.0), scale=0.94)
    add_box(col, "F1_CrateSW", (-5.78, -4.38, 0.34), (0.76, 0.68, 0.68), M["wood"], (0, 0, 12), bevel=0.02)

    # Wrought-iron Wagon-Wheel Chandelier hanging cleanly under 1F ceiling (Z = 2.68m, well clear of stairwell!)
    cx, cy, cz = -0.35, -0.55, 2.68
    add_cyl(col, "F1_ChandChain", (cx, cy, cz + 0.28), 0.032, 0.032, 0.52, 8, M["iron"])
    add_cyl(col, "F1_ChandHub",   (cx, cy, cz), 0.17, 0.14, 0.18, 10, M["iron"])
    r_w = 1.02
    for i in range(8):
        ang = i * 45.0; ar = math.radians(ang); sx, sy = math.cos(ar), math.sin(ar)
        add_box(col, f"F1_ChSpoke_{i}", (cx + sx * r_w * 0.5, cy + sy * r_w * 0.5, cz), (r_w, 0.065, 0.075), M["wood_dark"], (0, 0, ang))
        am = math.radians(ang + 22.5)
        add_box(col, f"F1_ChRim_{i}", (cx + math.cos(am) * r_w, cy + math.sin(am) * r_w, cz), (0.09, 0.82, 0.12), M["iron"], (0, 0, ang + 22.5))
        add_cyl(col, f"F1_ChPlate_{i}", (cx + sx * r_w, cy + sy * r_w, cz + 0.09), 0.10, 0.08, 0.035, 8, M["iron"])
        add_cyl(col, f"F1_ChCand_{i}",  (cx + sx * r_w, cy + sy * r_w, cz + 0.21), 0.05, 0.045, 0.20, 8, M["candle"])

    return finalize_and_export(col, "SM_BC_TavernFloor1", floor_base_z=0.0)


# =============================================================================
# 2. SM_BC_TavernStaircase — Continuous East-Wall Staircase (Z = 0.0 -> 3.20m!)
# =============================================================================
def build_staircase():
    col = reset_scene("SM_BC_TavernStaircase")
    M = create_palette()

    # Ascends South -> North along East Wall: X in [5.58..7.22] (center 6.40, width 1.64m)
    # Shifted 0.90m North (Y from -2.45 [Z=0.0] to +2.75 [Z=3.20m], 5.20m run, gentle 31.6 deg slope)
    # so Floor 2 opens a bright, wide 2.5m South-East Balcony Hallway in plain sight of the player!
    st_x = 6.40
    st_w = 1.64
    y0, y1 = -2.45, 2.75
    n_steps = 15
    dy = (y1 - y0) / n_steps
    dz = F2_Z / n_steps

    for i in range(n_steps):
        sy = y0 + (i + 0.5) * dy
        sz = (i + 1) * dz
        # Solid riser + chunky overhanging oak tread!
        add_box(col, f"St_Step_{i}", (st_x, sy, sz - dz * 0.5), (st_w, dy + 0.06, dz + 0.02), M["wood"], bevel=0.015)
        add_box(col, f"St_Under_{i}", (st_x, sy, (sz - dz) * 0.5), (st_w - 0.08, dy + 0.02, max(0.06, sz - dz)), M["wood_dark"])
        if i % 3 == 0 or i == n_steps - 1:
            add_box(col, f"St_Post_{i}", (st_x - st_w * 0.5 + 0.06, sy, sz + 0.46), (0.09, 0.09, 0.94), M["wood_dark"])

    # Heavy sloped West stringer beam trimmed cleanly above Z=0.0 + smooth sloped handrail!
    slope_len = math.hypot(y1 - y0, F2_Z)
    slope_ang = math.degrees(math.atan2(F2_Z, y1 - y0))
    ym = (y0 + y1) * 0.5
    add_box(col, "St_StringerW", (st_x - st_w * 0.5 - 0.04, ym + 0.04, F2_Z * 0.5 + 0.04), (0.12, slope_len - 0.16, 0.28), M["wood_dark"], (slope_ang, 0, 0), bevel=0.015)
    add_box(col, "St_HandrailW", (st_x - st_w * 0.5 + 0.06, ym, F2_Z * 0.5 + 0.92), (0.12, slope_len + 0.28, 0.11), M["wood_dark"], (slope_ang, 0, 0), bevel=0.015)
    # Chunky bottom & top newel posts
    add_box(col, "St_NewelBot", (st_x - st_w * 0.5 + 0.06, y0 - 0.08, 0.58), (0.16, 0.16, 1.16), M["wood_dark"], bevel=0.02)
    add_box(col, "St_NewelTop", (st_x - st_w * 0.5 + 0.06, y1 + 0.06, F2_Z + 0.54), (0.16, 0.16, 1.08), M["wood_dark"], bevel=0.02)
    # Cozy under-stair barrel & crate tucked neatly beneath the north-east landing (Y=+3.6..+4.5, Z=0)
    add_oak_barrel(col, M, "St_UnderBarrel1", (6.55, 3.65, 0.0), scale=0.90)
    add_oak_barrel(col, M, "St_UnderBarrel2", (6.55, 4.50, 0.0), scale=0.82)
    add_box(col, "St_UnderCrate", (5.68, 4.45, 0.34), (0.70, 0.70, 0.68), M["wood"], (0, 0, 8), bevel=0.02)

    return finalize_and_export(col, "SM_BC_TavernStaircase", floor_base_z=0.0)


# =============================================================================
# 3. SM_BC_TavernFloor2 — Complete 2F Guest Rooms, Corridor, Stairwell Overlook & Chimney Stack!
# =============================================================================
def build_floor2():
    col = reset_scene("SM_BC_TavernFloor2")
    M = create_palette()
    W, D, Z0, H, TH = W_ROOM, D_ROOM, F2_Z, H2, 0.56
    deck_t = 0.24
    deck_z = Z0 - deck_t * 0.5

    # -------------------------------------------------------------------------
    # 2F OAK FLOOR DECK WITH OPEN STAIRWELL CUTOUT (X: +5.50..+7.40, Y: -2.48..+2.75)
    # Leaves a huge, completely visible 2.6m-wide South-East Balcony Hallway (Y: -5.10..-2.48)!
    # -------------------------------------------------------------------------
    # (1) Main Western & Central Deck: X in [-7.40 .. +5.50], Y in [-5.10 .. +5.10]
    add_box(col, "F2_DeckMain", (-0.95, 0.0, deck_z), (12.90, D + 0.10, deck_t), M["floor"], bevel=0.015)
    # (2) North-East Top Stair Landing: X in [+5.50 .. +7.40], Y in [+2.75 .. +5.10]
    add_box(col, "F2_DeckNorthLand", (6.45, 3.925, deck_z), (1.92, 2.40, deck_t), M["floor"], bevel=0.015)
    # (3) Wide Sunlit South-East Balcony Foyer: X in [+5.50 .. +7.40], Y in [-5.10 .. -2.48]
    add_box(col, "F2_DeckSouthBridge", (6.45, -3.79, deck_z), (1.92, 2.64, deck_t), M["floor"], bevel=0.015)

    # Stairwell Overlook Guard Banister (look straight down into Floor 1's tavern hall & fireplace!)
    add_box(col, "F2_WellCurbW", (5.48, 0.135, Z0 + 0.06), (0.16, 5.36, 0.12), M["wood_dark"], bevel=0.015)
    add_box(col, "F2_WellRailW", (5.48, 0.135, Z0 + 0.94), (0.14, 5.36, 0.12), M["wood_dark"], bevel=0.015)
    for py in (-2.48, -1.44, -0.40, 0.64, 1.68, 2.75):
        add_box(col, f"F2_WellPostW_{py}", (5.48, py, Z0 + 0.48), (0.10, 0.10, 0.94), M["wood_dark"])
    add_box(col, "F2_WellCurbS", (6.44, -2.50, Z0 + 0.06), (1.96, 0.16, 0.12), M["wood_dark"], bevel=0.015)
    add_box(col, "F2_WellRailS", (6.44, -2.50, Z0 + 0.94), (1.96, 0.14, 0.12), M["wood_dark"], bevel=0.015)
    for px in (6.10, 6.78):
        add_box(col, f"F2_WellPostS_{px}", (px, -2.50, Z0 + 0.48), (0.10, 0.10, 0.94), M["wood_dark"])

    # -------------------------------------------------------------------------
    # 2F PERIMETER WALLS (WORLD-HEIGHT UV LOCKED TO [Z0, Z0+H] -> ZERO SEAM/SCALE MISMATCH!)
    # -------------------------------------------------------------------------
    add_box(col, "F2_WallN", (0, D * 0.5 + TH * 0.5, Z0 + H * 0.5), (W + TH * 2, TH, H), M["wainscot"], uv_mode="wainscot_wall", wall_z0=Z0, wall_h=H)
    add_box(col, "F2_WallW", (-W * 0.5 - TH * 0.5, 0, Z0 + H * 0.5), (TH, D, H), M["wainscot"], uv_mode="wainscot_wall", wall_z0=Z0, wall_h=H)
    # East Wall split around wide 1.80m Balcony Doorway in PLAIN SIGHT (Y in [-4.55 .. -2.75], center -3.65!)
    add_box(col, "F2_WallE_Main",  (W * 0.5 + TH * 0.5,  1.175, Z0 + H * 0.5), (TH, 7.85, H), M["wainscot"], uv_mode="wainscot_wall", wall_z0=Z0, wall_h=H)
    add_box(col, "F2_WallE_South", (W * 0.5 + TH * 0.5, -4.825, Z0 + H * 0.5), (TH, 0.55, H), M["wainscot"], uv_mode="wainscot_wall", wall_z0=Z0, wall_h=H)
    add_box(col, "F2_WallE_Lint",  (W * 0.5 + TH * 0.5, -3.650, Z0 + 2.35 + (H - 2.35) * 0.5), (TH, 1.80, H - 2.35), M["wainscot"], uv_mode="wainscot_wall", wall_z0=Z0, wall_h=H)
    # Symmetrical dark-oak doorframe casing wrapping cleanly around both inner & outer faces of the East wall!
    add_box(col, "F2_BalcDoorPostN", (W * 0.5 + TH * 0.5, -2.76, Z0 + 1.18), (TH + 0.10, 0.20, 2.36), M["wood_dark"], bevel=0.02)
    add_box(col, "F2_BalcDoorPostS", (W * 0.5 + TH * 0.5, -4.54, Z0 + 1.18), (TH + 0.10, 0.20, 2.36), M["wood_dark"], bevel=0.02)
    add_box(col, "F2_BalcDoorHead",  (W * 0.5 + TH * 0.5, -3.65, Z0 + 2.38), (TH + 0.12, 1.98, 0.20), M["wood_dark"], bevel=0.02)

    # Low South Cutaway Curb (0.52m high so 2F South hallway & Balcony Doorway stay 100% visible from camera!)
    add_box(col, "F2_WallS", (0, -D * 0.5 - TH * 0.5, Z0 + 0.26), (W + TH * 2, TH, 0.52), M["wainscot"], uv_mode="wainscot_wall", wall_z0=Z0, wall_h=H)
    for wx in (-4.20, 0.0, 4.10):
        add_box(col, f"F2_FrontWinSill_{wx}", (wx, -D * 0.5 - 0.10, Z0 + 0.54), (1.75, 0.42, 0.12), M["wood_dark"], bevel=0.02)

    # Dark Octopath cutaway stage caps on all 2F outer walls
    add_box(col, "F2_CapN", (0, D * 0.5 + TH * 0.5, Z0 + H + 0.08), (W + TH * 2 + 0.12, TH + 0.12, 0.16), M["cutaway"])
    add_box(col, "F2_CapW", (-W * 0.5 - TH * 0.5, 0, Z0 + H + 0.08), (TH + 0.12, D + TH * 2 + 0.12, 0.16), M["cutaway"])
    add_box(col, "F2_CapE", ( W * 0.5 + TH * 0.5, 0, Z0 + H + 0.08), (TH + 0.12, D + TH * 2 + 0.12, 0.16), M["cutaway"])
    add_box(col, "F2_CapS", (0, -D * 0.5 - TH * 0.5, Z0 + 0.58), (W + TH * 2 + 0.12, TH + 0.10, 0.10), M["cutaway"])

    # Heavy 2F Wall Pilasters aligned to corners & partition wall (100% clear of all 2F West/North windows!)
    for px in (-7.22, -1.55, 3.75, 7.22):
        add_box(col, f"F2_PilN_{px}", (px, D * 0.5 - 0.10, Z0 + H * 0.5), (0.30, 0.24, H), M["wood_dark"], bevel=0.02)
    for py in (-4.88, 1.25, 4.88):
        add_box(col, f"F2_PilW_{py}", (-W * 0.5 + 0.10, py, Z0 + H * 0.5), (0.24, 0.30, H), M["wood_dark"], bevel=0.02)
    add_box(col, "F2_CornN", (0, D * 0.5 - 0.12, Z0 + H - 0.14), (W, 0.26, 0.26), M["wood_dark"], bevel=0.02)
    add_box(col, "F2_CornW", (-W * 0.5 + 0.12, 0, Z0 + H - 0.14), (0.26, D, 0.26), M["wood_dark"], bevel=0.02)
    add_box(col, "F2_CornE", ( W * 0.5 - 0.12, 0, Z0 + H - 0.14), (0.26, D, 0.26), M["wood_dark"], bevel=0.02)

    # 2F Recessed Leaded Windows (2 West Wall: West Suite + Corridor, 2 North Wall — zero pillar collisions!)
    add_indoor_window(col, M, "F2_WinW_Room", (-W * 0.5 + 0.04,  3.15, Z0 + 2.15), -90.0, w=1.42, h=1.55)
    add_indoor_window(col, M, "F2_WinW_Corr", (-W * 0.5 + 0.04, -1.95, Z0 + 2.15), -90.0, w=1.42, h=1.55)
    add_indoor_window(col, M, "F2_WinN_West", (-4.15, D * 0.5 - 0.04, Z0 + 2.18), 0.0, w=1.45, h=1.48)
    add_indoor_window(col, M, "F2_WinN_Land", ( 5.75, D * 0.5 - 0.04, Z0 + 2.18), 0.0, w=1.28, h=1.44)

    # -------------------------------------------------------------------------
    # GUEST ROOM INTERIOR CUTAWAY PARTITION WALLS (H = 1.48m waist-high cutaway with 1.75m open doorways!)
    # -------------------------------------------------------------------------
    ph = 1.48
    pt = 0.26
    # Center Divider between West Guest Suite & East Chimney Guest Room (world-height UV -> crisp wainscoting!)
    add_box(col, "F2_PartCenter", (-1.55, 3.15, Z0 + ph * 0.5), (pt, 3.85, ph), M["wainscot"], uv_mode="wainscot_wall", wall_z0=Z0, wall_h=H)
    add_box(col, "F2_PartCenterCap", (-1.55, 3.15, Z0 + ph + 0.05), (pt + 0.08, 3.90, 0.10), M["wood_dark"], bevel=0.015)
    # East Divider shifted to X = +3.75 so Stair-to-Corridor East Gallery is a wide 1.65m (ZERO pinch-point!)
    add_box(col, "F2_PartEast", (3.75, 3.15, Z0 + ph * 0.5), (pt, 3.85, ph), M["wainscot"], uv_mode="wainscot_wall", wall_z0=Z0, wall_h=H)
    add_box(col, "F2_PartEastCap", (3.75, 3.15, Z0 + ph + 0.05), (pt + 0.08, 3.90, 0.10), M["wood_dark"], bevel=0.015)

    # South Corridor Partition Wall (Y = +1.25) with 2 wide 1.75m open doorways!
    for seg_name, x0, x1 in [
        ("PartS_1", -7.38, -4.95),
        ("PartS_2", -3.20,  0.45),
        ("PartS_3",  2.20,  3.88),
    ]:
        cx = (x0 + x1) * 0.5
        cw = x1 - x0
        add_box(col, f"F2_{seg_name}", (cx, 1.25, Z0 + ph * 0.5), (cw, pt, ph), M["wainscot"], uv_mode="wainscot_wall", wall_z0=Z0, wall_h=H)
        add_box(col, f"F2_{seg_name}_Cap", (cx, 1.25, Z0 + ph + 0.05), (cw + 0.06, pt + 0.08, 0.10), M["wood_dark"], bevel=0.015)
    # Timber doorway posts framing both guest room entrances
    for dx in (-4.95, -3.20, 0.45, 2.20):
        add_box(col, f"F2_DoorPost_{dx}", (dx, 1.25, Z0 + ph * 0.5 + 0.04), (0.18, pt + 0.10, ph + 0.08), M["wood_dark"], bevel=0.02)

    # -------------------------------------------------------------------------
    # WEST ADVENTURER SUITE (X = -7.30 .. -1.65, Y = +1.35 .. +5.00)
    # -------------------------------------------------------------------------
    add_guest_bed(col, M, "F2_WestBed", (-5.95, 3.72, Z0), M["quilt_indigo"])
    # Bedside nightstand + glowing wax candle
    add_box(col, "F2_WestNightstand", (-4.72, 4.55, Z0 + 0.34), (0.64, 0.58, 0.68), M["wood_dark"], bevel=0.02)
    add_cyl(col, "F2_WestCandle", (-4.72, 4.55, Z0 + 0.80), 0.045, 0.04, 0.22, 8, M["candle"])
    # Adventurer's writing desk + chair + candle + wall chart
    add_box(col, "F2_WestDeskTop", (-2.68, 4.42, Z0 + 0.74), (1.42, 0.76, 0.09), M["wood"], bevel=0.02)
    for sx in (-0.58, 0.58):
        add_box(col, f"F2_WestDeskLeg_{sx}", (-2.68 + sx, 4.42, Z0 + 0.36), (0.12, 0.64, 0.72), M["wood_dark"])
    add_cyl(col, "F2_DeskCand", (-2.20, 4.52, Z0 + 0.90), 0.045, 0.04, 0.22, 8, M["candle"])
    add_backed_chair(col, M, "F2_DeskChair", (-2.68, 3.62, Z0), 186.0)
    # Iron-strapped Adventure Treasure Chest near West window!
    add_box(col, "F2_TreasureChest", (-6.55, 2.02, Z0 + 0.32), (1.02, 0.64, 0.64), M["chest"], (0, 0, 82), bevel=0.025, uv_mode="fit_front")
    # Cozy bedroom rug
    add_box(col, "F2_WestRug", (-4.25, 2.72, Z0 + 0.015), (2.75, 1.95, 0.03), M["rug"], uv_mode="fit_top")

    # -------------------------------------------------------------------------
    # EAST CHIMNEY GUEST ROOM (X = -1.42 .. +3.92, Y = +1.35 .. +5.00)
    # -------------------------------------------------------------------------
    # STONE CHIMNEY STACK RISING DIRECTLY FROM FLOOR 1'S HEARTH FIREPLACE AT (X = +2.85, Y = +4.45)!
    add_box(col, "F2_ChimneyStack", (2.85, 4.52, Z0 + H * 0.5), (2.15, 1.06, H), M["stone"], bevel=0.04, taper_top=0.88)
    add_box(col, "F2_ChimneyShelf", (2.85, 4.18, Z0 + 1.52), (2.34, 0.58, 0.14), M["wood_dark"], bevel=0.02)
    add_cyl(col, "F2_ChimneyCand",  (2.40, 4.02, Z0 + 1.70), 0.045, 0.04, 0.22, 8, M["candle"])
    # Crimson quilted double bed + stocked South-facing Abyss bookshelf flush against North wall + East reading nightstand!
    add_guest_bed(col, M, "F2_EastBed", (-0.56, 3.72, Z0), M["quilt_crimson"])
    # Bookshelf flush against North wall facing South (X in [+0.42..+1.66], 100% clear of bed, chimney & East wall!)
    add_box(col, "F2_EastBookshelf", (1.04, 4.82, Z0 + 0.98), (1.24, 0.44, 1.96), M["bookshelf"], (0, 0, 0), bevel=0.02, uv_mode="fit_front")
    add_box(col, "F2_EastNightstand", (3.26, 2.55, Z0 + 0.34), (0.56, 0.60, 0.68), M["wood_dark"], bevel=0.02)
    add_cyl(col, "F2_EastCandle", (3.26, 2.55, Z0 + 0.80), 0.045, 0.04, 0.22, 8, M["candle"])
    add_box(col, "F2_EastRug", (1.18, 2.65, Z0 + 0.015), (2.55, 1.88, 0.03), M["rug"], uv_mode="fit_top")

    # -------------------------------------------------------------------------
    # 2F SUNLIT WOODEN CORRIDOR & WIDE BALCONY FOYER FURNISHINGS
    # -------------------------------------------------------------------------
    # Dedicated 4:1 woven crimson hallway runner guiding the eye cleanly toward the Balcony Foyer!
    add_box(col, "F2_CorrRunner", (-0.95, -1.65, Z0 + 0.015), (7.40, 1.85, 0.03), M["runner"], uv_mode="fit_top")
    # Welcoming woven crimson doormat right at the wide Balcony Doorway visually signaling the exit to the balcony!
    add_box(col, "F2_BalcDoormat", (6.35, -3.65, Z0 + 0.015), (1.65, 1.15, 0.03), M["rug"], uv_mode="fit_top")
    # Oak Waiting Bench + Traveler's Luggage Trunks + Grounded West Wall Planter
    add_box(col, "F2_CorrBenchSeat", (-1.35, 0.68, Z0 + 0.46), (1.85, 0.52, 0.09), M["wood"], bevel=0.02)
    for sx in (-0.75, 0.75):
        add_box(col, f"F2_CorrBenchLeg_{sx}", (-1.35 + sx, 0.68, Z0 + 0.23), (0.12, 0.44, 0.46), M["wood_dark"])
    add_box(col, "F2_CorrBenchBack", (-1.35, 0.90, Z0 + 0.80), (1.82, 0.09, 0.42), M["wood"], bevel=0.015)
    add_box(col, "F2_Luggage1", (2.95, 0.68, Z0 + 0.26), (0.96, 0.56, 0.52), M["chest"], (0, 0, -6), bevel=0.02, uv_mode="fit_front")
    add_wooden_planter(col, M, "F2_WestPlanter", (-7.14, -1.95, Z0), length_y=1.24, depth_x=0.34, height=0.40)
    # Cozy Candle Side Table tucked warmly in the North-East Top Landing corner (ZERO corridor obstruction!)
    add_cyl(col, "F2_OverlookTbl", (6.72, 4.48, Z0 + 0.38), 0.34, 0.34, 0.76, 10, M["wood_dark"])
    add_cyl(col, "F2_OverlookCand", (6.72, 4.48, Z0 + 0.88), 0.045, 0.04, 0.22, 8, M["candle"])

    return finalize_and_export(col, "SM_BC_TavernFloor2", floor_base_z=Z0)


# =============================================================================
# 4. SM_BC_TavernBalcony — Walkable Exterior East Wooden Balcony (Matches Exterior!)
# =============================================================================
def build_east_balcony():
    col = reset_scene("SM_BC_TavernBalcony")
    M = create_palette()
    Z0 = F2_Z

    # Walkable timber deck extending East outside the tavern wall: X in [7.40 .. 10.25], Y in [-4.95 .. +0.70]
    bx0, bx1 = 7.40, 10.25
    by0, by1 = -4.95, 0.70
    bw, bd = bx1 - bx0, by1 - by0
    bcx, bcy = (bx0 + bx1) * 0.5, (by0 + by1) * 0.5

    add_box(col, "Balc_Deck", (bcx, bcy, Z0 - 0.12), (bw + 0.12, bd + 0.12, 0.24), M["wood"], bevel=0.02)
    # Heavy diagonal timber support corbels underneath (just like SM_BC_OctopathTavern's EastBalc!)
    for sy in (-4.40, -2.15, 0.15):
        add_box(col, f"Balc_Strut_{sy}", (bx0 + 0.95, sy, Z0 - 0.72), (1.85, 0.22, 0.24), M["wood_dark"], (0, -34, 0), bevel=0.02)
        add_box(col, f"Balc_Joist_{sy}", (bcx, sy, Z0 - 0.26), (bw, 0.20, 0.20), M["wood_dark"])

    # Exterior half-timber facade aligned to the shifted wide Balcony Doorway (Y in [-4.56 .. -2.66])!
    # Constructed via parametric add_timber_bay() with exact world-height UV across all 3 wall pieces!
    add_box(col, "Balc_ExtFacadeN", (bx0 + 0.56, -0.97, Z0 + H2 * 0.5), (0.08, 3.38, H2), M["wainscot"], uv_mode="wainscot_upper", wall_z0=Z0, wall_h=H2)
    add_box(col, "Balc_ExtLint",    (bx0 + 0.56, -3.61, Z0 + 2.46 + (H2 - 2.46) * 0.5), (0.08, 1.90, H2 - 2.46), M["wainscot"], uv_mode="wainscot_upper", wall_z0=Z0, wall_h=H2)
    add_box(col, "Balc_ExtSouthP",  (bx0 + 0.56, -4.81, Z0 + H2 * 0.5), (0.08, 0.50, H2), M["wainscot"], uv_mode="wainscot_upper", wall_z0=Z0, wall_h=H2)
    # Two symmetric 1.69m half-timber bays from North doorway post (Y=-2.66) to North balcony corner (Y=+0.72)!
    add_timber_bay(col, M, "Balc_BayS", bx0 + 0.61, -2.66, -0.97, Z0, Z0 + H2, include_braces=True, add_mid_rail=True)
    add_timber_bay(col, M, "Balc_BayN", bx0 + 0.61, -0.97,  0.72, Z0, Z0 + H2, include_braces=True, add_mid_rail=True)
    add_box(col, "Balc_DoorTopPlate", (bx0 + 0.61, -3.86, Z0 + H2 - 0.10), (0.12, 2.42, 0.20), M["wood_dark"], bevel=0.015)
    add_box(col, "Balc_SouthCornerPost", (bx0 + 0.61, -4.98, Z0 + H2 * 0.5), (0.14, 0.16, H2), M["wood_dark"], bevel=0.015)
    # Terracotta timber eave awning protecting the balcony doorway & wall!
    add_box(col, "Balc_EaveRoof", (bx0 + 1.06, bcy, Z0 + 3.52), (1.65, bd + 0.45, 0.18), M["roof"], (0, 22, 0), bevel=0.02)

    # Chunky Carved Wooden Balcony Railings + Balusters around East, North & South perimeters!
    rh = 0.98
    add_box(col, "Balc_RailE", (bx1 - 0.08, bcy, Z0 + rh), (0.15, bd, 0.13), M["wood_dark"], bevel=0.02)
    add_box(col, "Balc_RailN", (bcx, by1 - 0.08, Z0 + rh), (bw, 0.15, 0.13), M["wood_dark"], bevel=0.02)
    add_box(col, "Balc_RailS", (bcx, by0 + 0.08, Z0 + rh), (bw, 0.15, 0.13), M["wood_dark"], bevel=0.02)
    add_box(col, "Balc_MidE",  (bx1 - 0.08, bcy, Z0 + 0.22), (0.11, bd, 0.10), M["wood_dark"])
    add_box(col, "Balc_MidN",  (bcx, by1 - 0.08, Z0 + 0.22), (bw, 0.11, 0.10), M["wood_dark"])
    add_box(col, "Balc_MidS",  (bcx, by0 + 0.08, Z0 + 0.22), (bw, 0.11, 0.10), M["wood_dark"])

    for sy in (-4.85, -3.75, -2.65, -1.55, -0.45, 0.60):
        add_box(col, f"Balc_PostE_{sy}", (bx1 - 0.08, sy, Z0 + rh * 0.5), (0.13, 0.13, rh), M["wood_dark"], bevel=0.015)
    for sx in (8.25, 9.20):
        add_box(col, f"Balc_PostN_{sx}", (sx, by1 - 0.08, Z0 + rh * 0.5), (0.12, 0.12, rh), M["wood_dark"], bevel=0.015)
        add_box(col, f"Balc_PostS_{sx}", (sx, by0 + 0.08, Z0 + rh * 0.5), (0.12, 0.12, rh), M["wood_dark"], bevel=0.015)

    # Cozy Balcony Details: 3D Oak Planters with lush foliage tops aligned parallel inside East railing (zero stretch/clip!)
    for fidx, fy in enumerate((-2.35, -0.75)):
        add_wooden_planter(col, M, f"Balc_Planter_{fidx}", (bx1 - 0.38, fy, Z0), length_y=1.18, depth_x=0.34, height=0.40)
    # Hanging wall lantern mounted cleanly on the exterior wall beside the wide balcony doorway!
    lx, ly, lz = bx0 + 0.64, -2.42, Z0 + 2.18
    add_box(col, "Balc_LanArm", (lx + 0.18, ly, lz + 0.22), (0.48, 0.07, 0.07), M["iron"])
    add_cyl(col, "Balc_LanCap", (lx + 0.36, ly, lz + 0.12), 0.19, 0.05, 0.12, 6, M["iron"])
    add_box(col, "Balc_LanGlass", (lx + 0.36, ly, lz - 0.06), (0.22, 0.22, 0.28), M["candle"], uv_mode="fit_front")
    add_cyl(col, "Balc_LanBot", (lx + 0.36, ly, lz - 0.22), 0.14, 0.05, 0.08, 6, M["iron"])
    # Small outdoor barrel & stool at North corner of balcony
    add_oak_barrel(col, M, "Balc_Barrel", (8.25, 0.05, Z0), scale=0.86)
    add_cyl(col, "Balc_Stool", (9.25, -0.05, Z0 + 0.26), 0.24, 0.22, 0.52, 10, M["wood"])

    return finalize_and_export(col, "SM_BC_TavernBalcony", floor_base_z=Z0, room_half_w=10.5, room_half_d=5.1)


if __name__ == "__main__":
    res = [
        build_floor1(),
        build_staircase(),
        build_floor2(),
        build_east_balcony(),
    ]
    print("DUAL_FLOOR_TAVERN_BUILT:", json.dumps(res, indent=2))
