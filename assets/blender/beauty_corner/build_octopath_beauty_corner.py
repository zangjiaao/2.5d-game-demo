"""Build the Octopath Traveler II 15m x 15m Beauty Corner Hero Assets in Blender 5.3:
  1. SM_BC_OctopathTavern.glb  — Handcrafted jettying half-timber tavern with swayed terracotta roof,
                                 carved corbels, recessed doorway, glowing pixel leaded windows,
                                 louvered shutters, flower boxes, hanging ale-mug sign, chimney & AO.
  2. SM_BC_DioramaTerrace.glb  — Organic terraced cobblestone plaza with stone curbs, worn stairs,
                                 buttressed retaining wall, displaced rocky cliff drop-off, timber
                                 overlook rail & foreground stone arch framing stub.

All PBR tiling strictly locks to 40 px/m (3.2m per 128-art-pixel seamless tile = exact 1:1 with hero_walk.png).
Run headless:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python assets/blender/beauty_corner/build_octopath_beauty_corner.py
"""

import os
import math
import json
import bpy
import bmesh
from mathutils import Vector, Matrix

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../.."))
HD2D_DIR = os.path.join(ROOT, "assets/textures/hd2d_pbr")
BC_TEX = os.path.join(ROOT, "assets/textures/beauty_corner")
BLEND_OUT = os.path.join(ROOT, "assets/blender/beauty_corner")
GLB_OUT = os.path.join(ROOT, "assets/models/beauty_corner")
os.makedirs(BLEND_OUT, exist_ok=True)
os.makedirs(GLB_OUT, exist_ok=True)

# Exact 40 px/m visual lock (128 art-pixels / 3.2m = 40 px/m == 1 / 0.025 PIXEL_SIZE!)
WORLD_TILE_M = 3.2


def reset_scene(col_name: str):
    bpy.ops.wm.read_homefile(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = 'METRIC'
    scene.unit_settings.scale_length = 1.0
    col = bpy.data.collections.new(col_name)
    scene.collection.children.link(col)
    return col


def load_img(path: str, colorspace: str = 'sRGB'):
    img = bpy.data.images.load(path, check_existing=False)
    img.colorspace_settings.name = colorspace
    return img


def make_pbr_mat(
    name: str,
    albedo_path: str = None,
    normal_path: str = None,
    rough_path: str = None,
    emission_path: str = None,
    tint_rgba=None,
    normal_strength: float = 0.45,
    spec_level: float = 0.14,
    default_rough: float = 0.88,
    metallic: float = 0.0,
    emission_strength: float = 0.0,
    use_vertex_ao: bool = True,
):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out_n = nt.nodes.new("ShaderNodeOutputMaterial")
    out_n.location = (520, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (200, 0)
    nt.links.new(bsdf.outputs["BSDF"], out_n.inputs["Surface"])

    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = default_rough
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = spec_level

    color_out = None
    if albedo_path and os.path.exists(albedo_path):
        t_bc = nt.nodes.new("ShaderNodeTexImage")
        t_bc.image = load_img(albedo_path, 'sRGB')
        t_bc.interpolation = 'Closest'
        t_bc.location = (-560, 260)
        color_out = t_bc.outputs["Color"]
        if tint_rgba is not None:
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = 'RGBA'
            mix.blend_type = 'MULTIPLY'
            mix.inputs["Factor"].default_value = 1.0
            mix.inputs[7].default_value = tint_rgba
            mix.location = (-280, 260)
            nt.links.new(color_out, mix.inputs[6])
            color_out = mix.outputs[2]
    elif tint_rgba is not None:
        rgb_n = nt.nodes.new("ShaderNodeRGB")
        rgb_n.outputs[0].default_value = tint_rgba
        rgb_n.location = (-280, 260)
        color_out = rgb_n.outputs[0]

    if color_out is not None:
        if use_vertex_ao:
            vcol = nt.nodes.new("ShaderNodeVertexColor")
            vcol.layer_name = "Col"
            vcol.location = (-280, 60)
            mix_ao = nt.nodes.new("ShaderNodeMix")
            mix_ao.data_type = 'RGBA'
            mix_ao.blend_type = 'MULTIPLY'
            mix_ao.inputs["Factor"].default_value = 1.0
            mix_ao.location = (-40, 200)
            nt.links.new(color_out, mix_ao.inputs[6])
            nt.links.new(vcol.outputs["Color"], mix_ao.inputs[7])
            nt.links.new(mix_ao.outputs[2], bsdf.inputs["Base Color"])
        else:
            nt.links.new(color_out, bsdf.inputs["Base Color"])

    if rough_path and os.path.exists(rough_path):
        t_r = nt.nodes.new("ShaderNodeTexImage")
        t_r.image = load_img(rough_path, 'Non-Color')
        t_r.interpolation = 'Closest'
        t_r.location = (-420, -40)
        nt.links.new(t_r.outputs["Color"], bsdf.inputs["Roughness"])

    if normal_path and os.path.exists(normal_path):
        t_n = nt.nodes.new("ShaderNodeTexImage")
        t_n.image = load_img(normal_path, 'Non-Color')
        t_n.interpolation = 'Closest'
        t_n.location = (-420, -300)
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = normal_strength
        nmap.location = (-100, -300)
        nt.links.new(t_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    if emission_path and os.path.exists(emission_path) and emission_strength > 0.0:
        t_e = nt.nodes.new("ShaderNodeTexImage")
        t_e.image = load_img(emission_path, 'sRGB')
        t_e.interpolation = 'Closest'
        t_e.location = (-420, -560)
        nt.links.new(t_e.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    return mat


def create_octopath_palette():
    """Zero flat-plastic surfaces! Every architectural piece uses calibrated 40 px/m pixel PBR."""
    return {
        "cobble": make_pbr_mat(
            "M_BC_Cobble",
            os.path.join(BC_TEX, "bc_cobble_calm_albedo.png"),
            os.path.join(BC_TEX, "bc_cobble_calm_normal.png"),
            os.path.join(BC_TEX, "bc_cobble_calm_roughness.png"),
            tint_rgba=(0.94, 0.90, 0.86, 1.0), normal_strength=0.45, spec_level=0.18
        ),
        "stone": make_pbr_mat(
            "M_BC_StoneWall",
            os.path.join(BC_TEX, "bc_stone_calm_albedo.png"),
            os.path.join(BC_TEX, "bc_stone_calm_normal.png"),
            os.path.join(BC_TEX, "bc_stone_calm_roughness.png"),
            tint_rgba=(0.92, 0.88, 0.84, 1.0), normal_strength=0.52, spec_level=0.14
        ),
        "stone_dark": make_pbr_mat(
            "M_BC_StoneTrim",
            os.path.join(BC_TEX, "bc_stone_calm_albedo.png"),
            os.path.join(BC_TEX, "bc_stone_calm_normal.png"),
            os.path.join(BC_TEX, "bc_stone_calm_roughness.png"),
            tint_rgba=(0.74, 0.70, 0.66, 1.0), normal_strength=0.58, spec_level=0.15
        ),
        "cliff": make_pbr_mat(
            "M_BC_Cliff",
            os.path.join(HD2D_DIR, "hd2d_cliff_albedo.png"),
            os.path.join(HD2D_DIR, "hd2d_cliff_normal.png"),
            os.path.join(HD2D_DIR, "hd2d_cliff_roughness.png"),
            tint_rgba=(0.76, 0.70, 0.65, 1.0), normal_strength=0.55, spec_level=0.10
        ),
        "plaster": make_pbr_mat(
            "M_BC_Plaster",
            os.path.join(HD2D_DIR, "hd2d_plaster_albedo.png"),
            os.path.join(HD2D_DIR, "hd2d_plaster_normal.png"),
            os.path.join(HD2D_DIR, "hd2d_plaster_roughness.png"),
            tint_rgba=(0.95, 0.89, 0.78, 1.0), normal_strength=0.35, spec_level=0.10
        ),
        "roof": make_pbr_mat(
            "M_BC_RoofTile",
            os.path.join(HD2D_DIR, "hd2d_roof_tile_albedo.png"),
            os.path.join(HD2D_DIR, "hd2d_roof_tile_normal.png"),
            os.path.join(HD2D_DIR, "hd2d_roof_tile_roughness.png"),
            tint_rgba=(0.92, 0.78, 0.70, 1.0), normal_strength=0.62, spec_level=0.16
        ),
        "wood": make_pbr_mat(
            "M_BC_Timber",
            os.path.join(HD2D_DIR, "hd2d_wood_albedo.png"),
            os.path.join(HD2D_DIR, "hd2d_wood_normal.png"),
            os.path.join(HD2D_DIR, "hd2d_wood_roughness.png"),
            tint_rgba=(0.86, 0.76, 0.66, 1.0), normal_strength=0.52, spec_level=0.14
        ),
        "wood_dark": make_pbr_mat(
            "M_BC_TimberDark",
            os.path.join(HD2D_DIR, "hd2d_wood_albedo.png"),
            os.path.join(HD2D_DIR, "hd2d_wood_normal.png"),
            os.path.join(HD2D_DIR, "hd2d_wood_roughness.png"),
            tint_rgba=(0.48, 0.36, 0.28, 1.0), normal_strength=0.58, spec_level=0.16
        ),
        "iron": make_pbr_mat(
            "M_BC_WroughtIron",
            os.path.join(HD2D_DIR, "hd2d_wood_albedo.png"),
            None, None,
            tint_rgba=(0.14, 0.14, 0.17, 1.0), metallic=0.82, default_rough=0.44, spec_level=0.35
        ),
        # Dedicated UV-mapped (0..1) architectural detail materials!
        "window_leaded": make_pbr_mat(
            "M_BC_WindowLeaded",
            os.path.join(BC_TEX, "bc_window_leaded_albedo.png"),
            os.path.join(BC_TEX, "bc_window_leaded_normal.png"),
            None,
            os.path.join(BC_TEX, "bc_window_leaded_emission.png"),
            normal_strength=0.55, spec_level=0.45, default_rough=0.28,
            emission_strength=2.2, use_vertex_ao=False
        ),
        "tavern_door": make_pbr_mat(
            "M_BC_TavernDoor",
            os.path.join(BC_TEX, "bc_tavern_door_albedo.png"),
            os.path.join(BC_TEX, "bc_tavern_door_normal.png"),
            None,
            normal_strength=0.65, spec_level=0.18, default_rough=0.82, use_vertex_ao=True
        ),
        "tavern_sign": make_pbr_mat(
            "M_BC_TavernSign",
            os.path.join(BC_TEX, "bc_tavern_sign_albedo.png"),
            None, None,
            spec_level=0.16, default_rough=0.84, use_vertex_ao=False
        ),
        "shutter": make_pbr_mat(
            "M_BC_Shutter",
            os.path.join(BC_TEX, "bc_shutter_albedo.png"),
            os.path.join(BC_TEX, "bc_shutter_normal.png"),
            None,
            normal_strength=0.55, spec_level=0.14, default_rough=0.86, use_vertex_ao=True
        ),
        "lantern_glass": make_pbr_mat(
            "M_BC_LanternGlass",
            os.path.join(BC_TEX, "bc_lantern_glass_albedo.png"),
            None, None,
            os.path.join(BC_TEX, "bc_lantern_glass_emission.png"),
            spec_level=0.40, default_rough=0.22, emission_strength=3.4, use_vertex_ao=False
        ),
        "flowerbox": make_pbr_mat(
            "M_BC_Flowerbox",
            os.path.join(BC_TEX, "bc_flowerbox_albedo.png"),
            None, None,
            spec_level=0.10, default_rough=0.90, use_vertex_ao=True
        ),
    }


DETAIL_01_MATS = {
    "M_BC_WindowLeaded", "M_BC_TavernDoor", "M_BC_TavernSign",
    "M_BC_Shutter", "M_BC_LanternGlass", "M_BC_Flowerbox"
}


def add_box(col, name, center, size, mat, rot_deg=(0, 0, 0), bevel=0.0, taper_top=1.0, uv_mode="world"):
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
    if uv_mode == "fit_front":
        # Map every face neatly to 0..1 upright so windows/doors/signs/shutters fit cleanly!
        for f in bm.faces:
            n = f.normal
            # Local tangent/bitangent for upright 0..1 fit
            coords = [l.vert.co for l in f.loops]
            if abs(n.y) >= abs(n.x) and abs(n.y) >= abs(n.z):
                us = [c.x for c in coords]; vs = [c.z for c in coords]
                flip_u = (n.y > 0)
            elif abs(n.x) >= abs(n.z):
                us = [c.y for c in coords]; vs = [c.z for c in coords]
                flip_u = (n.x < 0)
            else:
                us = [c.x for c in coords]; vs = [c.y for c in coords]
                flip_u = False
            u0, u1 = min(us), max(us)
            v0, v1 = min(vs), max(vs)
            du = max(u1 - u0, 1e-4)
            dv = max(v1 - v0, 1e-4)
            for l, u_val, v_val in zip(f.loops, us, vs):
                uu = (u_val - u0) / du
                if flip_u:
                    uu = 1.0 - uu
                vv = (v_val - v0) / dv
                l[uv_layer].uv = (uu, vv)
    bm.to_mesh(mesh)
    bm.free()
    obj.location = center
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    obj.data.materials.append(mat)
    obj["uv_mode"] = uv_mode
    return obj


def add_cyl(col, name, center, r_bot, r_top, depth, segs, mat, rot_deg=(0, 0, 0), uv_mode="world"):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r_bot, radius2=r_top, depth=depth)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.loops.layers.uv.new("UVMap")
    bm.to_mesh(mesh)
    bm.free()
    obj.location = center
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    obj.data.materials.append(mat)
    obj["uv_mode"] = uv_mode
    return obj


def add_swayed_pitched_roof(col, name, base_center, width, depth, ridge_h, mat_roof, mat_trim,
                            overhang_x=0.68, overhang_y=0.68, thick=0.22, sag=0.16, flare=0.14):
    """Handcrafted Octopath II pitched roof with subtle organic sag along the ridge,
    flared eaves, chunky gable bargeboards & exposed rafter tails!
    Ridge runs along X; slopes fall toward -Y (front) and +Y (back).
    """
    cx, cy, cz = base_center
    hw = width * 0.5 + overhang_x
    hd = depth * 0.5 + overhang_y

    # Create subdivided curved roof shell (9 segments along X, 6 along each slope)
    mesh = bpy.data.meshes.new(name + "_ShellMesh")
    obj = bpy.data.objects.new(name + "_Shell", mesh)
    col.objects.link(obj)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    nx, ns = 8, 5
    for side in (-1, 1):  # -1 = front slope (-Y), +1 = back slope (+Y)
        top_grid = []
        bot_grid = []
        for ix in range(nx + 1):
            tx = ix / nx  # 0..1 along X
            x = cx - hw + tx * (2.0 * hw)
            # Gentle medieval roof sway/sag in the middle of the ridge!
            sag_curve = math.sin(tx * math.pi)
            row_t = []
            row_b = []
            for islp in range(ns + 1):
                ts = islp / ns  # 0 = ridge, 1 = eave
                y = cy + side * (ts * hd)
                # Concave flare near eaves + slight ridge sway
                z_lin = cz + ridge_h * (1.0 - ts)
                z_flare = flare * (ts * ts) - flare * ts * 0.55
                z_sag = -sag * sag_curve * (1.0 - ts * 0.45)
                z = z_lin + z_flare + z_sag
                row_t.append(bm.verts.new((x, y, z + thick * 0.5)))
                row_b.append(bm.verts.new((x, y, z - thick * 0.5)))
            top_grid.append(row_t)
            bot_grid.append(row_b)

        slope_len = math.hypot(hd, ridge_h)
        for ix in range(nx):
            for islp in range(ns):
                v00, v10 = top_grid[ix][islp], top_grid[ix + 1][islp]
                v11, v01 = top_grid[ix + 1][islp + 1], top_grid[ix][islp + 1]
                verts_t = (v00, v10, v11, v01) if side > 0 else (v00, v01, v11, v10)
                ft = bm.faces.new(verts_t)
                for l in ft.loops:
                    co = l.vert.co
                    u = (co.x - (cx - hw)) / WORLD_TILE_M
                    # V runs cleanly down the roof slope so tiles always point down!
                    v_dist = math.hypot(co.y - cy, (cz + ridge_h) - co.z) / WORLD_TILE_M
                    l[uv_layer].uv = (u, -v_dist)

                b00, b10 = bot_grid[ix][islp], bot_grid[ix + 1][islp]
                b11, b01 = bot_grid[ix + 1][islp + 1], bot_grid[ix][islp + 1]
                verts_b = (b00, b01, b11, b10) if side > 0 else (b00, b10, b11, b01)
                fb = bm.faces.new(verts_b)
                for l in fb.loops:
                    co = l.vert.co
                    l[uv_layer].uv = (co.x / WORLD_TILE_M, co.y / WORLD_TILE_M)

        # Cap eave edge & gable edges
        for ix in range(nx):
            v0, v1 = top_grid[ix][ns], top_grid[ix + 1][ns]
            b1, b0 = bot_grid[ix + 1][ns], bot_grid[ix][ns]
            fe = bm.faces.new((v0, v1, b1, b0) if side < 0 else (v0, b0, b1, v1))
            for l in fe.loops:
                l[uv_layer].uv = (l.vert.co.x / WORLD_TILE_M, l.vert.co.z / WORLD_TILE_M)
        for ix_end, rev in ((0, side < 0), (nx, side > 0)):
            for islp in range(ns):
                v0, v1 = top_grid[ix_end][islp], top_grid[ix_end][islp + 1]
                b1, b0 = bot_grid[ix_end][islp + 1], bot_grid[ix_end][islp]
                fg = bm.faces.new((v0, v1, b1, b0) if rev else (v0, b0, b1, v1))
                for l in fg.loops:
                    l[uv_layer].uv = (l.vert.co.y / WORLD_TILE_M, l.vert.co.z / WORLD_TILE_M)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(mat_roof)
    obj["uv_mode"] = "custom"

    # Heavy curved ridge beam cap + exposed timber rafter tails under eaves!
    add_box(col, f"{name}_RidgeBeam", (cx, cy, cz + ridge_h + thick * 0.45 - sag * 0.45),
            (2.0 * hw + 0.16, 0.28, 0.24), mat_trim, bevel=0.03)
    # Chunky gable bargeboards framing left & right roof ends
    slope_ang = math.degrees(math.atan2(ridge_h, hd))
    barge_len = math.hypot(hd, ridge_h) + 0.20
    for sx in (-1, 1):
        bx = cx + sx * (hw - 0.04)
        for sy in (-1, 1):
            by = cy + sy * (hd * 0.5)
            bz = cz + ridge_h * 0.5 - 0.02
            add_box(col, f"{name}_Barge_{sx}_{sy}", (bx, by, bz),
                    (0.18, barge_len, 0.26), mat_trim, (-sy * slope_ang, 0, 0), bevel=0.02)
    # Exposed timber rafter tails poking under front & back eaves (classic Octopath miniature detail!)
    n_rafters = max(5, int(width * 1.4))
    for i in range(n_rafters):
        rx = cx - width * 0.46 + (i / max(1, n_rafters - 1)) * (width * 0.92)
        for sy in (-1, 1):
            add_box(col, f"{name}_Rafter_{i}_{sy}", (rx, cy + sy * (hd - 0.28), cz - 0.06),
                    (0.13, 0.56, 0.14), mat_trim, (-sy * (slope_ang * 0.65), 0, 0))


def add_gable_wall_infill(col, name, center, width, depth, ridge_h, mat):
    """Triangular gable prism infill under the roof."""
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    bm = bmesh.new()
    hw, hd = width * 0.5, depth * 0.5
    v_l0 = bm.verts.new((-hw, -hd, 0.0))
    v_l1 = bm.verts.new((-hw,  hd, 0.0))
    v_lt = bm.verts.new((-hw,  0.0, ridge_h))
    v_r0 = bm.verts.new(( hw, -hd, 0.0))
    v_r1 = bm.verts.new(( hw,  hd, 0.0))
    v_rt = bm.verts.new(( hw,  0.0, ridge_h))
    bm.faces.new((v_l0, v_l1, v_lt))
    bm.faces.new((v_r1, v_r0, v_rt))
    bm.faces.new((v_l0, v_lt, v_rt, v_r0))
    bm.faces.new((v_lt, v_l1, v_r1, v_rt))
    bm.faces.new((v_l0, v_r0, v_r1, v_l1))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.loops.layers.uv.new("UVMap")
    bm.to_mesh(mesh)
    bm.free()
    obj.location = center
    obj.data.materials.append(mat)
    obj["uv_mode"] = "world"
    return obj


def add_octopath_window(col, M, name, pos, rot_z_deg=0.0, w=1.08, h=1.32, shutters=True, flowerbox=True):
    """Recessed 3D stone sill + timber header + pixel-art leaded glowing window + louvered shutters + flowerbox."""
    rad = math.radians(rot_z_deg)
    c, s = math.cos(rad), math.sin(rad)

    def l2w(lx, ly, lz):
        return (pos[0] + lx * c - ly * s, pos[1] + lx * s + ly * c, pos[2] + lz)

    # Recessed dark timber casing + glowing pixel leaded-glass pane
    add_box(col, f"{name}_FrameTop", l2w(0, -0.09, h * 0.5 + 0.07), (w + 0.28, 0.22, 0.15), M["wood_dark"], (0, 0, rot_z_deg), bevel=0.02)
    add_box(col, f"{name}_Sill", l2w(0, -0.14, -h * 0.5 - 0.07), (w + 0.34, 0.30, 0.14), M["stone_dark"], (0, 0, rot_z_deg), bevel=0.025)
    add_box(col, f"{name}_Pane", l2w(0, -0.03, 0.0), (w, 0.06, h), M["window_leaded"], (0, 0, rot_z_deg), uv_mode="fit_front")

    if shutters:
        sw = w * 0.40
        for side in (-1, 1):
            # Slightly angled open louvered shutters (12 deg open -> catches warm raking sunlight!)
            add_box(col, f"{name}_Shut{side}",
                    l2w(side * (w * 0.5 + sw * 0.52), -0.09, 0.0),
                    (sw, 0.07, h * 0.98), M["shutter"], (0, 0, rot_z_deg - side * 12.0), uv_mode="fit_front")

    if flowerbox:
        add_box(col, f"{name}_FBox",
                l2w(0, -0.22, -h * 0.5 - 0.20),
                (w + 0.14, 0.28, 0.44), M["flowerbox"], (0, 0, rot_z_deg), uv_mode="fit_front")


def add_dormer(col, M, dx, dy, dz):
    add_box(col, "Dormer_Body", (dx, dy + 0.04, dz - 0.16), (1.42, 1.72, 1.10), M["plaster"])
    add_box(col, "Dormer_BeamL", (dx - 0.72, dy - 0.84, dz - 0.14), (0.14, 0.14, 1.12), M["wood_dark"])
    add_box(col, "Dormer_BeamR", (dx + 0.72, dy - 0.84, dz - 0.14), (0.14, 0.14, 1.12), M["wood_dark"])
    add_octopath_window(col, M, "Dormer_Win", (dx, dy - 0.86, dz - 0.02), 0.0, w=0.88, h=0.94, shutters=False, flowerbox=True)
    # Dormer pitched mini-roof (^ gable shape: left slopes down-left = -38 deg around Y, right slopes down-right = +38 deg!)
    add_box(col, "Dormer_RoofL", (dx - 0.56, dy - 0.12, dz + 0.96), (1.30, 2.25, 0.16), M["roof"], (0, -38, 0), bevel=0.02)
    add_box(col, "Dormer_RoofR", (dx + 0.56, dy - 0.12, dz + 0.96), (1.30, 2.25, 0.16), M["roof"], (0,  38, 0), bevel=0.02)
    add_box(col, "Dormer_GableFill", (dx, dy - 0.82, dz + 0.68), (1.16, 0.14, 0.54), M["plaster"])
    add_box(col, "Dormer_Ridge", (dx, dy - 0.12, dz + 1.38), (0.20, 2.34, 0.18), M["wood_dark"])


def add_wall_lantern(col, M, name, pos, face_y=-1):
    x, y, z = pos
    add_box(col, f"{name}_WallPlate", (x, y + face_y * 0.03, z + 0.14), (0.14, 0.06, 0.42), M["iron"])
    add_box(col, f"{name}_Arm", (x, y + face_y * 0.26, z + 0.28), (0.07, 0.48, 0.07), M["iron"])
    add_box(col, f"{name}_Brace", (x, y + face_y * 0.18, z + 0.14), (0.06, 0.34, 0.06), M["iron"], (face_y * 42, 0, 0))
    add_cyl(col, f"{name}_Cap", (x, y + face_y * 0.44, z + 0.16), 0.22, 0.05, 0.14, 6, M["iron"])
    add_box(col, f"{name}_Glass", (x, y + face_y * 0.44, z - 0.04), (0.24, 0.24, 0.30), M["lantern_glass"], uv_mode="fit_front")
    add_cyl(col, f"{name}_Bot", (x, y + face_y * 0.44, z - 0.22), 0.16, 0.06, 0.09, 6, M["iron"])


def apply_world_uvs_and_bake_ao(col, is_terrace=False):
    """Apply strict 40 px/m (3.2m tile) box-projected UVs to world-mode meshes, join & bake rich warm AO."""
    objs = [o for o in col.objects if o.type == 'MESH' and len(o.data.polygons) > 0]
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    # Apply world-scale 40 px/m UVs on every mesh marked uv_mode == 'world'
    for o in objs:
        if o.get("uv_mode", "world") != "world":
            continue
        mesh = o.data
        bm = bmesh.new()
        bm.from_mesh(mesh)
        uv_layer = bm.loops.layers.uv.active or bm.loops.layers.uv.new("UVMap")
        mw = o.matrix_world
        for f in bm.faces:
            n = (mw.to_3x3() @ f.normal).normalized()
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for l in f.loops:
                wco = mw @ l.vert.co
                if az >= ax and az >= ay:
                    u, v = wco.x / WORLD_TILE_M, wco.y / WORLD_TILE_M
                elif ay >= ax:
                    u, v = wco.x / WORLD_TILE_M, wco.z / WORLD_TILE_M
                else:
                    u, v = wco.y / WORLD_TILE_M, wco.z / WORLD_TILE_M
                l[uv_layer].uv = (u, v)
        bm.to_mesh(mesh)
        bm.free()

    # Join cleanly into 1 multi-material mesh
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    merged = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Bake rich warm Octopath II diorama Vertex-Color AO (ground moss/damp + deep under-eave shadow!)
    mesh = merged.data
    col_attr = mesh.color_attributes.get("Col") or mesh.color_attributes.new(name="Col", type='BYTE_COLOR', domain='CORNER')
    mesh.color_attributes.active_color = col_attr
    mesh.color_attributes.render_color_index = mesh.color_attributes.find("Col")
    for poly in mesh.polygons:
        n = poly.normal
        # Strong under-eave / jetty overhang darkening + slight wall coolness vs sunlit tops
        if n.z < -0.30:
            dir_ao = 0.56
        elif abs(n.z) < 0.25:
            dir_ao = 0.88
        else:
            dir_ao = 1.00

        for li in poly.loop_indices:
            vco = mesh.vertices[mesh.loops[li].vertex_index].co
            if not is_terrace:
                # Ground-contact dampness/moss shadow rising 1.05m from Z=0
                h = max(0.0, vco.z)
                gt = min(1.0, h / 1.05)
                gr = 0.64 + 0.36 * gt
                gg = 0.66 + 0.34 * gt
                gb = 0.60 + 0.40 * gt
                # Extra crevice shadow right under 2nd-floor jetty overhang (Z in 2.6..3.2)
                jetty_ao = 0.78 if (2.55 <= vco.z <= 3.15 and n.z < 0.2) else 1.0
                r = min(1.0, gr * dir_ao * jetty_ao)
                g = min(1.0, gg * dir_ao * jetty_ao)
                b = min(1.0, gb * dir_ao * jetty_ao)
            else:
                # For the street terrace: darken cliff drops (Z < -0.15) & retaining wall base (Y near back wall)
                cliff_t = 1.0 if vco.z >= -0.12 else max(0.42, 1.0 + vco.z * 0.10)
                # Subtle cobble-to-retaining-wall contact seam darkening near Y=+2.0..+3.2 & Z near 0
                wall_seam = 0.76 if (1.6 <= vco.y <= 3.2 and -0.1 <= vco.z <= 0.75) else 1.0
                r = min(1.0, cliff_t * dir_ao * wall_seam)
                g = min(1.0, cliff_t * dir_ao * wall_seam * (1.02 if wall_seam < 0.9 else 1.0))
                b = min(1.0, cliff_t * dir_ao * wall_seam * 0.97)
            col_attr.data[li].color = (r, g, b, 1.0)
    return merged


def export_glb(merged, name: str):
    merged.name = name
    merged.data.name = name + "_Mesh"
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
# 1. SM_BC_OctopathTavern — Hero Craftsmanship Octopath II Jettying Tavern!
# =============================================================================
def build_octopath_tavern():
    col = reset_scene("SM_BC_OctopathTavern")
    M = create_octopath_palette()

    # Ground floor stone hall (W=7.4, D=5.0, H=3.05) + battered stone plinth
    W1, D1, H1 = 7.4, 5.0, 3.05
    add_box(col, "StonePlinth", (0, 0, 0.42), (W1 + 0.46, D1 + 0.44, 0.84), M["stone_dark"], bevel=0.05, taper_top=0.96)
    add_box(col, "GroundStoneHall", (0, 0, 0.84 + (H1 - 0.84) * 0.5), (W1, D1, H1 - 0.84), M["stone"], bevel=0.03)
    # Chunky staggered corner quoins along ground floor
    for sx in (-1, 1):
        for sy in (-1, 1):
            for i, qz in enumerate((1.10, 1.56, 2.02, 2.48)):
                qw = 0.48 if i % 2 == 0 else 0.34
                qd = 0.34 if i % 2 == 0 else 0.48
                add_box(col, f"Quoin_{sx}_{sy}_{i}",
                        (sx * (W1 * 0.5 + 0.04), sy * (D1 * 0.5 + 0.04), qz),
                        (qw, qd, 0.36), M["stone_dark"], bevel=0.03)

    # Second floor JETTYING OVERHANG (+0.48m wider & deeper!) — signature Octopath II silhouette!
    W2, D2, H2 = W1 + 0.86, D1 + 0.86, 2.75
    Z2 = H1
    add_box(col, "JettyFloorPlate", (0, 0, Z2 + 0.12), (W2 + 0.16, D2 + 0.16, 0.24), M["wood_dark"], bevel=0.03)
    add_box(col, "UpperPlasterHall", (0, 0, Z2 + 0.24 + (H2 - 0.24) * 0.5), (W2, D2, H2 - 0.24), M["plaster"], bevel=0.02)

    # Carved angled wooden corbel brackets supporting the 2nd-floor overhang along front & sides!
    for cx in (-3.2, -1.6, 0.0, 1.6, 3.2):
        for sy in (-1, 1):
            add_box(col, f"CorbelF_{cx}_{sy}", (cx, sy * (D1 * 0.5 + 0.18), Z2 - 0.22),
                    (0.22, 0.54, 0.36), M["wood_dark"], (sy * 28, 0, 0), bevel=0.02)
            add_box(col, f"CorbelTop_{cx}_{sy}", (cx, sy * (D1 * 0.5 + 0.24), Z2 - 0.04),
                    (0.26, 0.62, 0.16), M["wood_dark"], bevel=0.02)
    for cy in (-1.8, 0.0, 1.8):
        for sx in (-1, 1):
            add_box(col, f"CorbelS_{cy}_{sx}", (sx * (W1 * 0.5 + 0.18), cy, Z2 - 0.22),
                    (0.54, 0.22, 0.36), M["wood_dark"], (0, -sx * 28, 0), bevel=0.02)

    # Proud 3D Half-Timber Framing on Upper Story (posts + mid-rail + diagonal knee braces!)
    top_z = Z2 + H2
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(col, f"UPost_{sx}_{sy}", (sx * (W2 * 0.5 + 0.03), sy * (D2 * 0.5 + 0.03), Z2 + H2 * 0.5),
                    (0.26, 0.26, H2), M["wood_dark"], bevel=0.02)
    # Front & back vertical timber studs + horizontal beams + diagonal corner braces
    for px in (-2.2, 0.0, 2.2):
        add_box(col, f"FStud_{px}", (px, -D2 * 0.5 - 0.03, Z2 + H2 * 0.5), (0.18, 0.14, H2), M["wood_dark"])
        add_box(col, f"BStud_{px}", (px,  D2 * 0.5 + 0.03, Z2 + H2 * 0.5), (0.18, 0.14, H2), M["wood_dark"])
    add_box(col, "EaveBeamF", (0, -D2 * 0.5 - 0.05, top_z - 0.08), (W2 + 0.28, 0.20, 0.22), M["wood_dark"])
    add_box(col, "EaveBeamB", (0,  D2 * 0.5 + 0.05, top_z - 0.08), (W2 + 0.28, 0.20, 0.22), M["wood_dark"])
    for sx in (-1, 1):
        # Proper corner-to-corner knee braces connecting corner posts (±W2/2) cleanly to eave beam (clear of shutters!)
        add_box(col, f"FDiag_{sx}", (sx * (W2 * 0.5 - 0.42), -D2 * 0.5 - 0.03, top_z - 0.54),
                (0.16, 0.12, 1.18), M["wood_dark"], (0, sx * 42, 0))
        add_box(col, f"SideBeam_{sx}", (sx * (W2 * 0.5 + 0.05), 0, top_z - 0.08), (0.20, D2 + 0.28, 0.22), M["wood_dark"])
        add_box(col, f"SideMid_{sx}", (sx * (W2 * 0.5 + 0.04), 0, Z2 + 1.25), (0.16, D2 + 0.12, 0.16), M["wood_dark"])

    # Handcrafted Swayed Terracotta Roof + Gable Infill + Cozy Roof Dormer + Tapered Stone Chimney!
    RIDGE_H = 3.25
    add_gable_wall_infill(col, "MainGable", (0, 0, top_z - 0.04), W2 - 0.08, D2 - 0.08, RIDGE_H - 0.08, M["plaster"])
    # Gable cross timber beams on East & West ends
    for sx in (-1, 1):
        gx = sx * (W2 * 0.5 + 0.02)
        add_box(col, f"GableCollar_{sx}", (gx, 0, top_z + 1.45), (0.16, D2 * 0.56, 0.18), M["wood_dark"])
        add_box(col, f"GableKing_{sx}", (gx, 0, top_z + 1.45), (0.16, 0.18, 2.80), M["wood_dark"])
    add_swayed_pitched_roof(col, "MainRoof", (0, 0, top_z - 0.04), W2, D2, RIDGE_H, M["roof"], M["wood_dark"],
                            overhang_x=0.72, overhang_y=0.72, thick=0.22, sag=0.18, flare=0.16)

    # Cozy Pitched Roof Dormer Window overlooking the street (X = -1.65)!
    # Keep Dormer_Body strictly tucked below the pitched dormer roof slopes (zero plaster poking through roof tiles!)
    dx, dy, dz = -1.65, -D2 * 0.34, top_z + 1.12
    add_dormer(col, M, dx, dy, dz)

    # Tapered Weathered Stone Chimney on East-Back Slope with Clay Flue Pots!
    chx, chy = 2.65, 1.25
    add_box(col, "Chimney_Shaft", (chx, chy, top_z + 1.85), (1.18, 1.18, 3.80), M["stone"], bevel=0.05, taper_top=0.84)
    add_box(col, "Chimney_Crown", (chx, chy, top_z + 3.82), (1.16, 1.16, 0.24), M["stone_dark"], bevel=0.03)
    for ox in (-0.24, 0.24):
        add_cyl(col, f"Chimney_Pot_{ox}", (chx + ox, chy, top_z + 4.18), 0.18, 0.14, 0.54, 8, M["roof"])

    # Welcoming Recessed Tavern Entry Porch + Pixel Oak Door + Glowing Lanterns + Hanging Ale-Mug Sign!
    ex, ey = 0.0, -D1 * 0.5
    # Two worn stone doorstep risers
    add_box(col, "EntryStep1", (ex, ey - 0.72, 0.12), (2.45, 1.38, 0.24), M["stone_dark"], bevel=0.03)
    add_box(col, "EntryStep2", (ex, ey - 0.42, 0.30), (2.05, 0.86, 0.20), M["stone"], bevel=0.025)
    # Recessed dark stone arch surround + pixel iron-strapped oak tavern door!
    add_box(col, "DoorSurroundL", (ex - 0.88, ey - 0.10, 1.42), (0.34, 0.30, 2.15), M["stone_dark"], bevel=0.03)
    add_box(col, "DoorSurroundR", (ex + 0.88, ey - 0.10, 1.42), (0.34, 0.30, 2.15), M["stone_dark"], bevel=0.03)
    add_box(col, "DoorLintel", (ex, ey - 0.12, 2.54), (2.18, 0.34, 0.34), M["stone_dark"], bevel=0.03)
    add_box(col, "TavernDoorLeaf", (ex, ey - 0.01, 1.38), (1.42, 0.12, 2.06), M["tavern_door"], uv_mode="fit_front")

    # Timber Entry Canopy Roof overhanging the doorway + 2 heavy timber porch posts!
    for sx in (-1, 1):
        px = ex + sx * 1.12
        add_box(col, f"PorchFoot_{sx}", (px, ey - 1.24, 0.28), (0.34, 0.34, 0.56), M["stone_dark"], bevel=0.03)
        add_box(col, f"PorchPost_{sx}", (px, ey - 1.24, 1.50), (0.20, 0.20, 1.98), M["wood_dark"], bevel=0.02)
        add_box(col, f"PorchBrace_{sx}", (px - sx * 0.26, ey - 1.24, 2.22), (0.56, 0.14, 0.14), M["wood_dark"], (0, sx * 42, 0))
    add_box(col, "PorchBeamF", (ex, ey - 1.24, 2.50), (2.60, 0.20, 0.20), M["wood_dark"])
    add_box(col, "PorchRoofSlab", (ex, ey - 0.78, 2.74), (2.88, 1.65, 0.16), M["roof"], (20, 0, 0), bevel=0.02)

    # Flanking Wrought-Iron Glowing Wall Lanterns + Iconic Hanging Ale-Mug Tavern Sign!
    add_wall_lantern(col, M, "EntryLanternL", (ex - 1.28, ey, 2.18), face_y=-1)
    add_wall_lantern(col, M, "EntryLanternR", (ex + 1.28, ey, 2.18), face_y=-1)
    # Hanging Tavern Sign on East corner facing the street
    sg_x, sg_y, sg_z = 3.85, -D1 * 0.5 - 0.15, 2.85
    add_box(col, "SignBracket", (sg_x + 0.52, sg_y, sg_z + 0.42), (1.18, 0.08, 0.08), M["iron"])
    add_box(col, "SignBrace", (sg_x + 0.34, sg_y, sg_z + 0.16), (0.72, 0.06, 0.06), M["iron"], (0, -40, 0))
    add_cyl(col, "SignChainL", (sg_x + 0.36, sg_y, sg_z + 0.28), 0.025, 0.025, 0.26, 6, M["iron"])
    add_cyl(col, "SignChainR", (sg_x + 0.88, sg_y, sg_z + 0.28), 0.025, 0.025, 0.26, 6, M["iron"])
    add_box(col, "TavernSignBoard", (sg_x + 0.62, sg_y, sg_z - 0.12), (0.96, 0.09, 0.72), M["tavern_sign"], uv_mode="fit_front")

    # Cozy Glowing Leaded-Glass Windows (Ground & Jetty Upper Floor + Side Facades!)
    add_octopath_window(col, M, "Win_G_L", (-2.35, -D1 * 0.5, 1.82), 0.0, w=1.18, h=1.28, shutters=True, flowerbox=True)
    add_octopath_window(col, M, "Win_G_R", ( 2.35, -D1 * 0.5, 1.82), 0.0, w=1.18, h=1.28, shutters=True, flowerbox=True)
    add_octopath_window(col, M, "Win_U_L", (-2.25, -D2 * 0.5, Z2 + 1.48), 0.0, w=1.08, h=1.24, shutters=True, flowerbox=True)
    add_octopath_window(col, M, "Win_U_C", ( 0.00, -D2 * 0.5, Z2 + 1.48), 0.0, w=1.16, h=1.28, shutters=True, flowerbox=True)
    add_octopath_window(col, M, "Win_U_R", ( 2.25, -D2 * 0.5, Z2 + 1.48), 0.0, w=1.08, h=1.24, shutters=True, flowerbox=True)
    # East & West side windows so 3/4 oblique camera catches warm glowing side panes too!
    add_octopath_window(col, M, "Win_E_G", ( W1 * 0.5, -0.5, 1.82), 90.0, w=1.06, h=1.24, shutters=True, flowerbox=True)
    add_octopath_window(col, M, "Win_E_U", ( W2 * 0.5, -0.4, Z2 + 1.48), 90.0, w=1.04, h=1.20, shutters=True, flowerbox=False)
    add_octopath_window(col, M, "Win_W_U", (-W2 * 0.5, -0.4, Z2 + 1.48), -90.0, w=1.04, h=1.20, shutters=True, flowerbox=False)

    # Cozy Side Wooden Balcony on East Facade (2nd floor overlooking the abyss stairs!)
    add_box(col, "EastBalc_Floor", (W2 * 0.5 + 0.58, 0.2, Z2 + 0.14), (1.28, 3.05, 0.18), M["wood"], bevel=0.02)
    for by in (-1.1, 0.2, 1.5):
        add_box(col, f"EastBalc_Strut_{by}", (W1 * 0.5 + 0.50, by, Z2 - 0.36), (1.20, 0.16, 0.18), M["wood_dark"], (0, -34, 0))
    add_box(col, "EastBalc_RailE", (W2 * 0.5 + 1.14, 0.2, Z2 + 1.06), (0.12, 3.05, 0.12), M["wood_dark"])
    add_box(col, "EastBalc_RailN", (W2 * 0.5 + 0.58, 1.66, Z2 + 1.06), (1.20, 0.12, 0.12), M["wood_dark"])
    add_box(col, "EastBalc_RailS", (W2 * 0.5 + 0.58, -1.26, Z2 + 1.06), (1.20, 0.12, 0.12), M["wood_dark"])
    for by in (-1.24, -0.52, 0.20, 0.92, 1.64):
        add_box(col, f"EastBalc_Post_{by}", (W2 * 0.5 + 1.14, by, Z2 + 0.62), (0.11, 0.11, 0.92), M["wood_dark"])

    # Grounded Wooden Oak Barrels & Cargo Crates nestled beside the West Tavern Wall!
    for i, (bx, by, sc) in enumerate([(-4.02, -1.45, 1.0), (-4.05, -0.58, 0.92), (-3.32, -2.75, 0.88)]):
        add_cyl(col, f"Barrel_{i}", (bx, by, 0.46 * sc), 0.34 * sc, 0.31 * sc, 0.92 * sc, 10, M["wood"])
        add_cyl(col, f"BarrelHoopT_{i}", (bx, by, 0.68 * sc), 0.35 * sc, 0.35 * sc, 0.06, 10, M["iron"])
        add_cyl(col, f"BarrelHoopB_{i}", (bx, by, 0.24 * sc), 0.35 * sc, 0.35 * sc, 0.06, 10, M["iron"])
    add_box(col, "Crate1", (3.85, -2.72, 0.36), (0.74, 0.70, 0.72), M["wood"], (0, 0, 11), bevel=0.02)
    add_box(col, "Crate2", (4.58, -2.54, 0.28), (0.58, 0.58, 0.56), M["wood_dark"], (0, 0, -14), bevel=0.02)

    merged = apply_world_uvs_and_bake_ao(col, is_terrace=False)
    return export_glb(merged, "SM_BC_OctopathTavern")


# =============================================================================
# 2. SM_BC_DioramaTerrace — Organic 16m x 16m Cliffside Street Corner Base!
# =============================================================================
def build_diorama_terrace():
    col = reset_scene("SM_BC_DioramaTerrace")
    M = create_octopath_palette()

    # 1. Main Walkable Cobblestone Plaza (X in [-9.0 .. +6.2], Blender Y in [-6.5 .. +4.8], top at Z = 0.0)
    #    Note: Blender +Y = Godot -Z (back/north); Blender -Y = Godot +Z (front/south toward camera!)
    add_box(col, "CobbleMain", (-1.4, -0.8, -0.22), (15.4, 11.4, 0.44), M["cobble"], bevel=0.03)
    # Solid heavy stone retaining foundation skirt beneath the entire plaza (ZERO floating gap at bottom!)
    add_box(col, "PlazaFoundationSkirt", (-1.4, -0.8, -2.85), (15.0, 11.0, 4.90), M["stone_dark"], bevel=0.06)

    # Raised Beveled Stone Sidewalk Apron right under the Hero Tavern (X in [-7.6..+1.8], Y in [+0.4..+4.8], Z=+0.14)
    add_box(col, "TavernSidewalk", (-2.6, 2.55, 0.07), (9.8, 4.4, 0.14), M["stone"], bevel=0.025)
    # Individual hand-laid beveled stone curb blocks lining the sidewalk edge (breaks straight CG lines!)
    for i in range(13):
        cx = -7.2 + i * 0.76
        jitter_y = math.sin(i * 1.7) * 0.025
        jitter_z = math.cos(i * 2.3) * 0.012
        add_box(col, f"Curb_{i}", (cx, 0.34 + jitter_y, 0.09 + jitter_z),
                (0.71, 0.24, 0.19), M["stone_dark"], (0, 0, math.sin(i) * 1.5), bevel=0.03)

    # 2. Elevated Upper Retaining Wall & Cliff Terrace Behind Tavern (Y in [+4.6 .. +11.2], Z = +2.6m!)
    add_box(col, "UpperTerraceBody", (-1.8, 7.9, 1.30), (16.4, 6.6, 2.60), M["stone"], bevel=0.04)
    add_box(col, "UpperTerracePave", (-1.8, 7.9, 2.62), (16.2, 6.4, 0.08), M["cobble"], bevel=0.02)
    # Coping stone cap ledges + heavy stone buttresses breaking up the retaining wall
    for i in range(11):
        cx = -8.6 + i * 1.48
        add_box(col, f"Coping_{i}", (cx, 4.58, 2.68), (1.42, 0.44, 0.18), M["stone_dark"], bevel=0.03)
    for bx in (-7.8, -3.2, 1.6, 5.4):
        add_box(col, f"Buttress_{bx}", (bx, 4.38, 1.25), (0.86, 0.72, 2.52), M["stone_dark"], bevel=0.04, taper_top=0.84)

    # 3. Handcrafted Worn Stone Staircase on East Side climbing from Plaza (Z=0) -> Upper Terrace (Z=+2.6m)!
    #    Stairs located at X = +3.55 (width 2.5m), running from Y = -0.2 up to Y = +4.6
    n_steps = 11
    y_start, y_end = -0.15, 4.65
    for s in range(n_steps):
        t = (s + 0.5) / n_steps
        sy = y_start + t * (y_end - y_start)
        sz_top = (s + 1) / n_steps * 2.60
        step_d = (y_end - y_start) / n_steps + 0.08
        # Slight handcrafted stone block variation
        w_var = 2.48 + math.sin(s * 1.9) * 0.05
        add_box(col, f"StairStep_{s}", (3.65, sy, sz_top * 0.5), (w_var, step_d, sz_top), M["stone"], bevel=0.025)
        add_box(col, f"StairLip_{s}", (3.65, sy - step_d * 0.46, sz_top - 0.05), (w_var + 0.08, 0.14, 0.10), M["stone_dark"], bevel=0.02)
    # Flank stepped stone cheek walls framing the staircase
    for side in (-1, 1):
        wx = 3.65 + side * 1.42
        for k in range(4):
            ky = 0.25 + k * 1.25
            kh = 0.95 + k * 0.65
            add_box(col, f"StairCheek_{side}_{k}", (wx, ky, kh * 0.5), (0.38, 1.32, kh), M["stone_dark"], bevel=0.03)

    # 4. Organic Displaced Craggy Cliff Drop-Off along East Edge (X > +6.0) & South-East Drop!
    #    Subdivided rock columns & angled craggy facets — ZERO flat box cliff!
    cliff_clusters = [
        (7.4,  2.4, -3.4, 3.4, 5.2, 5.2, (4, -12, 8)),
        (7.8, -2.4, -3.6, 3.6, 5.6, 5.2, (-5, -14, -10)),
        (7.0, -6.2, -3.9, 4.0, 4.0, 4.8, (6, -8, 16)),
        (2.4, -7.8, -4.4, 6.2, 3.0, 4.6, (-4, 5, -6)),
        (-4.5, -7.8, -4.4, 9.0, 3.0, 4.6, (3, -4, 4)),
        (7.6,  7.4, -2.2, 3.8, 6.8, 8.2, (-3, -10, 12)),
        (-10.2, 3.5, -1.8, 3.8, 12.0, 8.8, (2, 12, -8)),
    ]
    for idx, (cx, cy, cz, sx, sy, sz, rot) in enumerate(cliff_clusters):
        mesh = bpy.data.meshes.new(f"CliffCrag_{idx}_Mesh")
        obj = bpy.data.objects.new(f"CliffCrag_{idx}", mesh)
        col.objects.link(obj)
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=3, use_grid_fill=True)
        for v in bm.verts:
            # Organic stratified limestone ledge displacement!
            strata = math.sin(v.co.z * 11.0 + idx) * 0.08
            crag = math.cos(v.co.x * 7.5 + v.co.y * 6.5 + idx * 1.7) * 0.11
            taper = 0.88 if v.co.z > 0.2 else 1.12
            v.co.x = (v.co.x * taper + crag + strata * 0.5) * sx
            v.co.y = (v.co.y * taper + crag * 0.8) * sy
            v.co.z = (v.co.z + strata * 0.25) * sz
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm.loops.layers.uv.new("UVMap")
        bm.to_mesh(mesh)
        bm.free()
        obj.location = (cx, cy, cz)
        obj.rotation_euler = tuple(math.radians(a) for a in rot)
        obj.data.materials.append(M["cliff"])
        obj["uv_mode"] = "world"

    # 5. Cliffside Rustic Timber & Stone Overlook Parapet along East Edge (X = +5.95, Y in [-5.8..+0.4])
    add_box(col, "EastCurbBase", (5.95, -2.8, 0.16), (0.48, 6.4, 0.34), M["stone_dark"], bevel=0.03)
    for i in range(6):
        py = -5.6 + i * 1.12
        add_box(col, f"EastPost_{i}", (5.95, py, 0.66), (0.18, 0.18, 1.04), M["wood_dark"], bevel=0.02)
    add_box(col, "EastRailTop", (5.95, -2.8, 1.12), (0.18, 6.1, 0.13), M["wood_dark"], bevel=0.02)
    add_box(col, "EastRailMid", (5.95, -2.8, 0.68), (0.12, 6.1, 0.09), M["wood"])

    # Upper Terrace Stone Parapet along Back-East & Back-West so upper terrace feels finished
    add_box(col, "UpperParapetW", (-6.2, 4.68, 2.98), (7.6, 0.36, 0.66), M["stone_dark"], bevel=0.03)
    add_box(col, "UpperParapetE", (0.2, 4.68, 2.98), (3.8, 0.36, 0.66), M["stone_dark"], bevel=0.03)

    # 6. Foreground Framing Miniature Elements (closer to camera -> creates creamy Octopath foreground bokeh!)
    #    Low stone garden wall & weathered corner pillar at South-West (-6.8, -5.6) + South-East (+4.8, -5.8)
    add_box(col, "FgWallSW", (-5.6, -5.85, 0.56), (4.6, 0.62, 1.12), M["stone"], bevel=0.04)
    add_box(col, "FgCapSW", (-5.6, -5.85, 1.16), (4.8, 0.74, 0.16), M["stone_dark"], bevel=0.03)
    add_box(col, "FgPillarSW", (-3.2, -5.85, 0.92), (0.86, 0.86, 1.84), M["stone_dark"], bevel=0.04)
    add_box(col, "FgPillarCapSW", (-3.2, -5.85, 1.90), (1.02, 1.02, 0.18), M["stone"], bevel=0.03)

    # Foreground right stone parapet corner
    add_box(col, "FgWallSE", (4.2, -5.85, 0.52), (3.8, 0.58, 1.04), M["stone"], bevel=0.04)
    add_box(col, "FgCapSE", (4.2, -5.85, 1.08), (4.0, 0.70, 0.16), M["stone_dark"], bevel=0.03)
    add_box(col, "FgPillarSE", (2.2, -5.85, 0.82), (0.78, 0.78, 1.64), M["stone_dark"], bevel=0.04)

    # 7. Hero Wrought-Iron Cobblestone Streetlamp (with glowing pixel lantern glass!) right at X=+1.6, Y=-1.6
    lx, ly = 1.65, -1.65
    add_box(col, "LampBase", (lx, ly, 0.24), (0.52, 0.52, 0.48), M["stone_dark"], bevel=0.04, taper_top=0.80)
    add_cyl(col, "LampPole", (lx, ly, 1.85), 0.10, 0.065, 2.95, 8, M["iron"])
    add_box(col, "LampArm", (lx - 0.30, ly, 3.22), (0.70, 0.08, 0.08), M["iron"])
    add_box(col, "LampBrace", (lx - 0.22, ly, 2.98), (0.48, 0.06, 0.06), M["iron"], (0, 42, 0))
    add_cyl(col, "LampCap", (lx - 0.58, ly, 3.12), 0.26, 0.05, 0.18, 6, M["iron"])
    add_box(col, "LampGlass", (lx - 0.58, ly, 2.86), (0.28, 0.28, 0.36), M["lantern_glass"], uv_mode="fit_front")
    add_cyl(col, "LampBot", (lx - 0.58, ly, 2.64), 0.18, 0.06, 0.10, 6, M["iron"])

    # Warm Wooden Street Bench facing the plaza near the sidewalk
    bx, by = -5.5, -1.6
    add_box(col, "BenchSeat", (bx, by, 0.46), (1.85, 0.54, 0.10), M["wood"], (0, 0, 14), bevel=0.02)
    add_box(col, "BenchBack", (bx - 0.06, by + 0.24, 0.82), (1.85, 0.09, 0.42), M["wood"], (-12, 0, 14), bevel=0.02)
    for sx in (-0.72, 0.72):
        add_box(col, f"BenchLeg_{sx}", (bx + sx * math.cos(math.radians(14)), by + sx * math.sin(math.radians(14)), 0.24),
                (0.10, 0.46, 0.48), M["iron"], (0, 0, 14))

    merged = apply_world_uvs_and_bake_ao(col, is_terrace=True)
    return export_glb(merged, "SM_BC_DioramaTerrace")


if __name__ == "__main__":
    res = [
        build_octopath_tavern(),
        build_diorama_terrace(),
    ]
    print("BEAUTY_CORNER_BUILT:", json.dumps(res, indent=2))
