"""Build Expert-Spec 5-Layer Hierarchical Wind-Animated Hero Trees (Octopath Traveler II HD-2D).

Builds & exports BOTH hero trees to:
  - `assets/blender/kits/shared/SM_Hero_OakTree.blend`  & `assets/models/kits/shared/SM_Hero_OakTree.glb`
  - `assets/blender/kits/shared/SM_Hero_PineTree.blend` & `assets/models/kits/shared/SM_Hero_PineTree.glb`
  - `assets/models/kits/shared/hero_trees_metadata.json` (3-layer spatial envelope & wind metadata)

5-Layer Hierarchical Architecture:
  - L0 Roots:   4 sculpted tapered 3D root flares gripping Z=0 (`R=0, G=0, A=0`)
  - L1 Trunk:   Curved tapered 3D bark trunk with seamless 40 px/m world UVs
  - L2 Branches: Sturdy angled 3D boughs visibly supporting the foliage canopy (`G=0, A=0`)
  - L3+L4 Cards: 19 subdivided 4x4 gently bowed pixel-art foliage cluster cards anchored directly
                 onto their parent branch tips with matched `R = parent_branch_end_R, G = 0.0`
                 at the attachment socket, smoothly ramping to free outer tips (`R -> 1.0, G -> 1.0`),
                 unique per-card `B` phase, `A = 1.0`, and soft outward spherical lighting normals!

Run headless:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python assets/blender/kits/build_hero_layered_trees.py
"""

import os
import sys
import math
import json
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

ROOT             = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../.."))
FOLIAGE_TEX_DIR  = os.path.join(ROOT, "assets/textures/hd2d_foliage")
SHARED_BLEND_DIR = os.path.join(ROOT, "assets/blender/kits/shared")
SHARED_GLB_DIR   = os.path.join(ROOT, "assets/models/kits/shared")
META_PATH        = os.path.join(SHARED_GLB_DIR, "hero_trees_metadata.json")
os.makedirs(SHARED_BLEND_DIR, exist_ok=True)
os.makedirs(SHARED_GLB_DIR, exist_ok=True)

WORLD_TILE_M = 3.2  # 40 px/m = 3.2m per 128-logical-pixel seamless tile!

# Native texture aspect ratios (w / h) so every card maintains ~1.00 UV aspect ratio (zero stretch!)
TEX_ASPECT = {
    "hero_oak_cluster_back.png":  64.0 / 48.0,  # 1.333
    "hero_oak_cluster_main.png":  48.0 / 36.0,  # 1.333
    "hero_oak_cluster_tip.png":   28.0 / 24.0,  # 1.167
    "hero_pine_bough_back.png":   64.0 / 40.0,  # 1.600
    "hero_pine_bough_main.png":   52.0 / 34.0,  # 1.529
    "hero_pine_bough_tip.png":    28.0 / 22.0,  # 1.273
}


# =============================================================================
# Materials (Bark Solid + Alpha-Clip Pixel Foliage)
# =============================================================================

def make_hero_bark_mat():
    """Seamless 40 px/m warm grooved bark material (NO vertex-color albedo multiply since Col stores wind!)."""
    mat = bpy.data.materials.new("M_HeroBark")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out_n = nt.nodes.new("ShaderNodeOutputMaterial"); out_n.location = (460, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled"); bsdf.location = (160, 0)
    nt.links.new(bsdf.outputs["BSDF"], out_n.inputs["Surface"])
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.90
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.12

    t_alb = nt.nodes.new("ShaderNodeTexImage")
    img_a = bpy.data.images.load(os.path.join(FOLIAGE_TEX_DIR, "hero_bark_albedo.png"), check_existing=False)
    img_a.colorspace_settings.name = 'sRGB'
    t_alb.image = img_a
    t_alb.interpolation = 'Closest'
    t_alb.location = (-360, 220)
    nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])

    t_r = nt.nodes.new("ShaderNodeTexImage")
    img_r = bpy.data.images.load(os.path.join(FOLIAGE_TEX_DIR, "hero_bark_roughness.png"), check_existing=False)
    img_r.colorspace_settings.name = 'Non-Color'
    t_r.image = img_r
    t_r.interpolation = 'Closest'
    t_r.location = (-360, -20)
    nt.links.new(t_r.outputs["Color"], bsdf.inputs["Roughness"])

    t_n = nt.nodes.new("ShaderNodeTexImage")
    img_n = bpy.data.images.load(os.path.join(FOLIAGE_TEX_DIR, "hero_bark_normal.png"), check_existing=False)
    img_n.colorspace_settings.name = 'Non-Color'
    t_n.image = img_n
    t_n.interpolation = 'Closest'
    t_n.location = (-360, -280)
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 0.50
    nmap.location = (-80, -280)
    nt.links.new(t_n.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    mat.diffuse_color = (0.34, 0.24, 0.17, 1.0)
    return mat


def make_foliage_mat(name: str, tex_file: str, roughness: float = 0.92):
    """Crisp double-sided Alpha-Clip pixel foliage material (auto-detected by Hd2dOcclusionSetup.gd!)."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = False
    nt = mat.node_tree
    nt.nodes.clear()
    out_n = nt.nodes.new("ShaderNodeOutputMaterial"); out_n.location = (440, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled"); bsdf.location = (140, 0)
    nt.links.new(bsdf.outputs["BSDF"], out_n.inputs["Surface"])
    bsdf.inputs["Roughness"].default_value = roughness
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.06

    t_img = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(os.path.join(FOLIAGE_TEX_DIR, tex_file), check_existing=False)
    img.colorspace_settings.name = 'sRGB'
    t_img.image = img
    t_img.interpolation = 'Closest'
    t_img.extension = 'CLIP'
    t_img.location = (-380, 120)

    math_n = nt.nodes.new("ShaderNodeMath")
    math_n.operation = 'GREATER_THAN'
    math_n.inputs[1].default_value = 0.45
    math_n.location = (-100, -100)

    nt.links.new(t_img.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(t_img.outputs["Alpha"], math_n.inputs[0])
    nt.links.new(math_n.outputs["Value"], bsdf.inputs["Alpha"])

    if hasattr(mat, "blend_method"):
        mat.blend_method = 'CLIP'
    if hasattr(mat, "alpha_threshold"):
        mat.alpha_threshold = 0.45
    return mat


# =============================================================================
# Parametric 3D Organic Wood Geometry (L0 Roots, L1 Trunk, L2 Branches)
# =============================================================================

def add_curved_tube(col, name: str, points_r_w: list, segs: int, mat, cap_start: bool = True, cap_end: bool = True, clamp_ground: bool = True):
    """Build an organic curved tapered 3D bark tube along [(Vector(x,y,z), radius, wind_R), ...].

    Features:
      - Exact arc-length world-space UVs at 40 px/m (3.2m per tile) -> ZERO UV stretch!
      - Smooth synchronized wind vertex color `(wind_R, 0.0, 0.0, 0.0)` baked into `Col`!
      - Clean outward normals and optional end caps.
    """
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    col_layer = bm.loops.layers.color.new("Col")

    n_pts = len(points_r_w)
    rings = []
    arc_len = 0.0
    prev_t = None
    prev_n = None

    for idx, (pt, rad, w_r) in enumerate(points_r_w):
        p = Vector(pt)
        if idx > 0:
            arc_len += (p - Vector(points_r_w[idx - 1][0])).length
        if idx == 0:
            tang = (Vector(points_r_w[1][0]) - p).normalized()
        elif idx == n_pts - 1:
            tang = (p - Vector(points_r_w[idx - 1][0])).normalized()
        else:
            tang = (Vector(points_r_w[idx + 1][0]) - Vector(points_r_w[idx - 1][0])).normalized()
        if tang.length < 1e-6:
            tang = Vector((0, 0, 1))

        # Parallel transport frame to prevent twisting along curved branches
        if prev_n is None:
            ref = Vector((1, 0, 0)) if abs(tang.x) < 0.85 else Vector((0, 1, 0))
            n_vec = tang.cross(ref).normalized()
        else:
            axis = prev_t.cross(tang)
            if axis.length > 1e-6:
                ang = prev_t.angle(tang)
                n_vec = (Matrix.Rotation(ang, 3, axis.normalized()) @ prev_n).normalized()
            else:
                n_vec = prev_n
            # Re-orthogonalize
            n_vec = (n_vec - tang * n_vec.dot(tang)).normalized()
        b_vec = tang.cross(n_vec).normalized()
        prev_t, prev_n = tang, n_vec

        ring_verts = []
        v_uv = arc_len / WORLD_TILE_M
        circum = 2.0 * math.pi * max(rad, 0.04)
        for s in range(segs):
            ang = (s / segs) * 2.0 * math.pi
            offset = (n_vec * math.cos(ang) + b_vec * math.sin(ang)) * rad
            vco = p + offset
            # Clamp root/base vertices cleanly so min_z never dips below 0.0
            if clamp_ground and vco.z < 0.0:
                vco.z = 0.0
            v = bm.verts.new(vco)
            ring_verts.append((v, (s / segs) * (circum / WORLD_TILE_M), v_uv, w_r))
        rings.append((ring_verts, circum / WORLD_TILE_M, v_uv, w_r))

    # Connect rings with quads
    for i in range(len(rings) - 1):
        r0, c0, v0, w0 = rings[i]
        r1, c1, v1, w1 = rings[i + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            va, u0a, _, _ = r0[s]
            vb, u0b, _, _ = r0[sn]
            vc, u1b, _, _ = r1[sn]
            vd, u1a, _, _ = r1[s]
            # Wrap seam U smoothly to full circumference
            if sn == 0:
                u0b = c0
                u1b = c1
            f = bm.faces.new((va, vb, vc, vd))
            f.smooth = True
            uvs = ((u0a, v0), (u0b, v0), (u1b, v1), (u1a, v1))
            ws = (w0, w0, w1, w1)
            for loop, uv_val, wv in zip(f.loops, uvs, ws):
                loop[uv_layer].uv = uv_val
                loop[col_layer] = (wv, 0.0, 0.0, 0.0)

    if cap_start:
        r0, c0, v0, w0 = rings[0]
        f = bm.faces.new([item[0] for item in reversed(r0)])
        f.smooth = False
        for loop in f.loops:
            loop[uv_layer].uv = (loop.vert.co.x / WORLD_TILE_M, loop.vert.co.y / WORLD_TILE_M)
            loop[col_layer] = (w0, 0.0, 0.0, 0.0)

    if cap_end:
        r1, c1, v1, w1 = rings[-1]
        f = bm.faces.new([item[0] for item in r1])
        f.smooth = False
        for loop in f.loops:
            loop[uv_layer].uv = (loop.vert.co.x / WORLD_TILE_M, loop.vert.co.y / WORLD_TILE_M)
            loop[col_layer] = (w1, 0.0, 0.0, 0.0)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(mat)
    return obj


# =============================================================================
# 4x4 Bowed Socket-Anchored Foliage Cluster Card Builder (L3 + L4)
# =============================================================================

def add_socket_foliage_card(
    col,
    name: str,
    anchor_world: Vector,
    width: float,
    height: float,
    rot_euler_deg: tuple,
    mat,
    anchor_uv: tuple,
    parent_r: float,
    tip_r: float,
    card_phase: float,
    bow_y: float = 0.22,
    droop_z: float = 0.0,
):
    """Add a 4x4 subdivided bowed pixel foliage card anchored directly at `anchor_world`!

    Socket Attachment & Hierarchical Wind Contract:
      - `anchor_uv = (au, av)` maps directly to local `(0, 0, 0)` -> sits ON `anchor_world` (branch tip!).
      - At `anchor_uv`, `R = parent_r` and `G = 0.0` (100% locked to parent branch tip sway, ZERO detach!).
      - Distance `d` from `anchor_uv` smoothly ramps `R: parent_r -> tip_r` and `G: 0.0 -> 1.0`.
      - `B = card_phase` (unique per card in 0..1), `A = 1.0`.
      - Explicitly triangulated 4x4 grid (25 verts, 32 tris) for deterministic bow shading & clean QA.
    """
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    col_layer = bm.loops.layers.color.new("Col")

    divs = 4
    au, av = anchor_uv
    max_d = max(
        math.hypot(0.0 - au, 0.0 - av),
        math.hypot(1.0 - au, 0.0 - av),
        math.hypot(0.0 - au, 1.0 - av),
        math.hypot(1.0 - au, 1.0 - av),
        1e-4,
    )

    # Local card coordinates: X spans width, Z spans height, -Y is outward front bow
    grid = []
    for iy in range(divs + 1):
        v_uv = iy / divs
        row = []
        for ix in range(divs + 1):
            u_uv = ix / divs
            x = (u_uv - au) * width
            z = (v_uv - av) * height

            # Normalized distance from the socket attachment point [0..1]
            d_raw = math.hypot(u_uv - au, v_uv - av)
            d_t = min(1.0, d_raw / max_d)

            # Smooth outward convex bow (zero at anchor so anchor stays pinned cleanly to socket!)
            # Bell-shaped across card width/height, shifted so anchor has y=0
            bell_p = (1.0 - abs(u_uv - 0.5) * 1.85) * (1.0 - abs(v_uv - 0.5) * 1.55)
            bell_a = (1.0 - abs(au - 0.5) * 1.85) * (1.0 - abs(av - 0.5) * 1.55)
            y = -bow_y * (bell_p - bell_a)

            # Optional conifer outer-tip gravity droop away from anchor
            z_droop = -droop_z * (d_t ** 1.7)

            # Hierarchical wind weights locked tightly at the branch socket!
            r_w = min(1.0, max(0.0, parent_r + (tip_r - parent_r) * (d_t ** 1.20)))
            g_w = min(1.0, max(0.0, (d_t ** 1.25)))
            b_w = card_phase % 1.0

            v = bm.verts.new((x, y, z + z_droop))
            row.append((v, u_uv, v_uv, (r_w, g_w, b_w, 1.0)))
        grid.append(row)

    for iy in range(divs):
        for ix in range(divs):
            v00, u00, w00, c00 = grid[iy][ix]
            v10, u10, w10, c10 = grid[iy][ix + 1]
            v11, u11, w11, c11 = grid[iy + 1][ix + 1]
            v01, u01, w01, c01 = grid[iy + 1][ix]
            # Symmetric triangulation across card center for smooth symmetric dome bow
            if (ix < divs // 2) ^ (iy < divs // 2):
                tris = (
                    ((v00, u00, w00, c00), (v10, u10, w10, c10), (v11, u11, w11, c11)),
                    ((v00, u00, w00, c00), (v11, u11, w11, c11), (v01, u01, w01, c01)),
                )
            else:
                tris = (
                    ((v00, u00, w00, c00), (v10, u10, w10, c10), (v01, u01, w01, c01)),
                    ((v10, u10, w10, c10), (v11, u11, w11, c11), (v01, u01, w01, c01)),
                )
            for tri in tris:
                f = bm.faces.new((tri[0][0], tri[1][0], tri[2][0]))
                f.smooth = True
                for loop, data in zip(f.loops, tri):
                    loop[uv_layer].uv = (data[1], data[2])
                    loop[col_layer] = data[3]

    bm.to_mesh(mesh)
    bm.free()

    obj.location = Vector(anchor_world)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_euler_deg), 'XYZ')
    obj.data.materials.append(mat)
    return obj


# =============================================================================
# Merge, Bake Spherical Foliage Normals, Export .blend + .glb & Measure Metadata
# =============================================================================

def merge_hero_mesh(name, col, crown_center):
    # Join all objects in collection into 1 clean multi-material mesh (keeps exact active Col attribute!)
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

    mesh = merged.data

    # Ensure active & render color attribute is "Col" BEFORE saving & exporting!
    col_attr = mesh.color_attributes.get("Col")
    if col_attr is not None:
        mesh.color_attributes.active_color = col_attr
        mesh.color_attributes.render_color_index = mesh.color_attributes.find("Col")

    # Apply soft outward spherical lighting normals on FOLIAGE cards while preserving crisp cylindrical normals on BARK!
    loop_normals = [Vector((0, 0, 1))] * len(mesh.loops)
    for poly in mesh.polygons:
        mat = mesh.materials[poly.material_index] if poly.material_index < len(mesh.materials) else None
        is_foliage = (mat is not None and "foliage" in mat.name.lower())
        for li in poly.loop_indices:
            v_idx = mesh.loops[li].vertex_index
            vco = mesh.vertices[v_idx].co
            if is_foliage:
                d = vco - crown_center
                d.z = max(d.z * 0.72 + 0.58, 0.16)
                loop_normals[li] = d.normalized() if d.length > 1e-4 else Vector((0, 0, 1))
            else:
                vn = mesh.vertices[v_idx].normal
                loop_normals[li] = vn.normalized() if vn.length > 1e-4 else poly.normal
    mesh.normals_split_custom_set(loop_normals)

    return merged


def finalize_hero_tree(name: str, col, crown_center: Vector, card_count: int) -> dict:
    """Save clean .blend, merge into single GLB mesh with spherical foliage normals, and return exact metadata."""
    bpy.context.preferences.filepaths.save_version = 0

    bpath = os.path.join(SHARED_BLEND_DIR, f"{name}.blend")
    gpath = os.path.join(SHARED_GLB_DIR, f"{name}.glb")

    # Remove studio collection so .blend stays clean for QA & scene inspection
    studio = bpy.data.collections.get("_Studio_Lights_Cam")
    if studio:
        for o in list(studio.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        bpy.data.collections.remove(studio)

    merged = merge_hero_mesh(name, col, crown_center)
    mesh = merged.data
    col_attr = mesh.color_attributes.get("Col")

    # Save clean .blend (with merged mesh & exact custom normals so QA audits the exact exported asset!)
    bpy.ops.wm.save_as_mainfile(filepath=bpath)
    # Remove any accidental .blend1 backup
    b1 = bpath + "1"
    if os.path.exists(b1):
        os.remove(b1)

    # Measure exact 3-layer spatial envelope directly from mesh vertices & vertex colors
    all_zs = []
    trunk_radii = []
    fol_radii = []
    fol_zs = []
    max_r_val = 0.0
    max_g_val = 0.0

    # Gather vertex material membership
    fol_vert_indices = set()
    bark_vert_indices = set()
    for poly in mesh.polygons:
        mat = mesh.materials[poly.material_index] if poly.material_index < len(mesh.materials) else None
        is_fol = (mat is not None and "foliage" in mat.name.lower())
        for v_idx in poly.vertices:
            if is_fol:
                fol_vert_indices.add(v_idx)
            else:
                bark_vert_indices.add(v_idx)

    for v in mesh.vertices:
        all_zs.append(v.co.z)
        r_xy = math.hypot(v.co.x, v.co.y)
        # Measure pure trunk shaft radius (above root flares, below lowest branch fork)
        if v.index in bark_vert_indices and 0.45 <= v.co.z <= 1.10:
            trunk_radii.append(r_xy)
        if v.index in fol_vert_indices:
            fol_radii.append(r_xy)
            fol_zs.append(v.co.z)

    if col_attr is not None:
        for d in col_attr.data:
            if d.color[0] > max_r_val:
                max_r_val = float(d.color[0])
            if d.color[1] > max_g_val:
                max_g_val = float(d.color[1])

    min_z = min(all_zs)
    max_z = max(all_zs)
    total_height_m = round(max_z - min_z, 3)
    trunk_radius_m = round(max(trunk_radii) if trunk_radii else 0.25, 3)
    crown_radius_m = round(max(fol_radii) if fol_radii else 1.5, 3)
    crown_min_z_m = round(min(fol_zs) if fol_zs else 1.5, 3)
    crown_max_z_m = round(max(fol_zs) if fol_zs else max_z, 3)

    # Exact peak horizontal sway from `hd2d_bayer_occlusion_foliage.gdshader` at strong wind (wstr=1.0, gust=0.6):
    #   main_disp = (1.0 + 0.6 * 1.15) * 1.0 * 0.34 * max_R
    #   tip_disp  = (0.28 + 0.85 + 0.6 * 0.5) * 0.085 * max_G
    wind_amp = 0.34
    flutter_amp = 0.085
    max_wind_sway_m = round(
        (1.0 + 0.6 * 1.15) * wind_amp * max_r_val + (0.28 + 0.85 + 0.6 * 0.5) * flutter_amp * max_g_val,
        3,
    )
    wind_envelope_radius_m = round(crown_radius_m + max_wind_sway_m, 3)
    tri_count = sum(max(1, len(p.vertices) - 2) for p in mesh.polygons)

    # Export GLB with ACTIVE vertex colors (COLOR_0) + custom normals + Clip alpha masks!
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

    return {
        "total_height_m": total_height_m,
        "trunk_radius_m": trunk_radius_m,
        "crown_radius_m": crown_radius_m,
        "crown_min_z_m": crown_min_z_m,
        "crown_max_z_m": crown_max_z_m,
        "max_wind_sway_m": max_wind_sway_m,
        "wind_envelope_radius_m": wind_envelope_radius_m,
        "card_count": card_count,
        "tri_count": tri_count,
        "min_z_m": round(min_z, 4),
        "max_wind_R": round(max_r_val, 3),
        "max_flutter_G": round(max_g_val, 3),
        "blend": os.path.relpath(bpath, ROOT),
        "glb": os.path.relpath(gpath, ROOT),
    }


# =============================================================================
# Hero Tree 1: SM_Hero_OakTree (~4.8m tall, ~3.8m spread, 24 foliage cards)
# =============================================================================

def build_hero_oak():
    from _kit_lib import reset_kit_scene
    col, _ = reset_kit_scene("SM_Hero_OakTree")
    m_bark = make_hero_bark_mat()
    m_back = make_foliage_mat("M_Foliage_OakBack", "hero_oak_cluster_back.png")
    m_main = make_foliage_mat("M_Foliage_OakMain", "hero_oak_cluster_main.png")
    m_tip  = make_foliage_mat("M_Foliage_OakTip",  "hero_oak_cluster_tip.png")

    def outward_yaw(az_deg: float) -> float:
        return az_deg + 90.0

    # -------------------------------------------------------------------------
    # L1 Trunk: Sculpted subtly curved oak trunk (Z = 0.0 -> 2.34m, R: 0.0 -> 0.26)
    # -------------------------------------------------------------------------
    trunk_pts = [
        (( 0.00,  0.00, 0.00), 0.34, 0.00),
        (( 0.02, -0.02, 0.44), 0.26, 0.03),
        (( 0.04, -0.02, 0.98), 0.23, 0.09),
        (( 0.02,  0.01, 1.54), 0.21, 0.16),
        ((-0.01,  0.02, 2.00), 0.19, 0.22),
        ((-0.02,  0.01, 2.34), 0.16, 0.26),
    ]
    add_curved_tube(col, "L1_Trunk", trunk_pts, segs=8, mat=m_bark, cap_start=True, cap_end=True)

    # -------------------------------------------------------------------------
    # L0 Roots: 4 tapered organic root flares gripping Z=0 (R=0.0, G=0.0, A=0.0)
    # -------------------------------------------------------------------------
    for ri, (az_deg, reach, r_start, r_end) in enumerate((
        (-132, 0.56, 0.13, 0.045),
        ( -42, 0.52, 0.12, 0.045),
        (  48, 0.54, 0.12, 0.042),
        ( 142, 0.50, 0.11, 0.042),
    )):
        az = math.radians(az_deg)
        dx, dy = math.cos(az), math.sin(az)
        r_pts = [
            ((dx * 0.24, dy * 0.24, 0.42), r_start, 0.0),
            ((dx * (reach * 0.68), dy * (reach * 0.68), 0.16), r_start * 0.72, 0.0),
            ((dx * reach, dy * reach, 0.04), r_end, 0.0),
        ]
        add_curved_tube(col, f"L0_Root_{ri}", r_pts, segs=6, mat=m_bark, cap_start=True, cap_end=True)

    # -------------------------------------------------------------------------
    # L2 Primary Branches: 5 balanced 360-deg radial boughs (equal X & Y fullness!)
    # + 1 central upper crown fork so S/E/W silhouettes are ALL lush & broad (~3.7m spread!)
    # -------------------------------------------------------------------------
    radial_boughs = [
        # (name, az_deg, z_start, start_R, reach, z_end, end_R, r0, r2)
        ("S",  -86.0, 1.92, 0.20, 1.24, 2.66, 0.39, 0.120, 0.052),
        ("SW", -154.0, 1.98, 0.21, 1.32, 2.74, 0.40, 0.120, 0.052),
        ("NW",  142.0, 2.08, 0.22, 1.28, 2.84, 0.40, 0.115, 0.050),
        ("NE",   62.0, 2.12, 0.23, 1.26, 2.82, 0.40, 0.115, 0.050),
        ("E",   -16.0, 2.00, 0.21, 1.30, 2.72, 0.40, 0.120, 0.052),
    ]
    sockets = {}
    for bname, az_deg, zs, rw0, reach, ze, rw2, rad0, rad2 in radial_boughs:
        az = math.radians(az_deg)
        dx, dy = math.cos(az), math.sin(az)
        p0 = Vector((dx * 0.15, dy * 0.15, zs))
        p1 = Vector((dx * (reach * 0.54), dy * (reach * 0.54), (zs + ze) * 0.5 + 0.14))
        p2 = Vector((dx * reach, dy * reach, ze))
        rw1 = round((rw0 + rw2) * 0.5, 4)
        add_curved_tube(
            col, f"L2_Branch_{bname}",
            [(p0, rad0, rw0), (p1, (rad0 + rad2) * 0.56, rw1), (p2, rad2, rw2)],
            segs=6, mat=m_bark, cap_start=True, cap_end=True,
        )
        # Upper sub-twig fork rising into the mid-upper shoulder ring (exact socket lockstep!)
        az_sub = math.radians(az_deg + 34.0)
        sdx, sdy = math.cos(az_sub), math.sin(az_sub)
        p_sub = Vector((sdx * (reach * 0.84), sdy * (reach * 0.84), ze + 0.56))
        rw_sub = round(rw2 + 0.05, 4)
        add_curved_tube(
            col, f"L2_SubTwig_{bname}",
            [(p1, rad0 * 0.62, rw1), (p_sub, rad2 * 0.72, rw_sub)],
            segs=5, mat=m_bark, cap_start=True, cap_end=True,
        )
        sockets[bname] = {
            "az": az_deg, "dir": Vector((dx, dy, 0.0)),
            "mid": p1, "mid_r": rw1,
            "tip": p2, "tip_r": rw2,
            "sub": p_sub, "sub_r": rw_sub, "sub_az": az_deg + 34.0,
        }

    # Central upper crown leader + 4 short dome-support forks (N/S/E/W) tucked inside shoulder ring!
    add_curved_tube(
        col, "L2_Branch_Top",
        [((-0.02, 0.01, 2.32), 0.11, 0.26), ((-0.01, 0.00, 3.04), 0.085, 0.34), ((0.00, 0.00, 3.68), 0.06, 0.42)],
        segs=6, mat=m_bark, cap_start=True, cap_end=True,
    )
    dome_sockets = {}
    for dname, az_deg in (("S", -88.0), ("E", 2.0), ("N", 92.0), ("W", -178.0)):
        az = math.radians(az_deg)
        dx, dy = math.cos(az), math.sin(az)
        p_tip = Vector((dx * 0.76, dy * 0.76, 3.74))
        add_curved_tube(
            col, f"L2_DomeFork_{dname}",
            [(Vector((0.0, 0.0, 3.58)), 0.055, 0.41), (p_tip, 0.032, 0.48)],
            segs=5, mat=m_bark, cap_start=True, cap_end=True,
        )
        dome_sockets[dname] = {"az": az_deg, "tip": p_tip, "tip_r": 0.48}

    # -------------------------------------------------------------------------
    # L3 + L4 Layered Oak Foliage Dome (24 cards = 5 Back + 10 Ring Main + 4 Dome Cap + 5 Tip)
    # Every single card anchors DIRECTLY at its parent L2 branch/sub-twig socket (exact XYZ & R)!
    # -------------------------------------------------------------------------
    oak_anchor_uv = (0.50, 0.14)
    oak_dome_anchor_uv = (0.50, 0.24)  # tucks base stem inside dome interior so zero brown dot shows on top!
    card_count = 0

    # --- 5 Deep Shadow Interior Clusters (M_Foliage_OakBack, aspect = 1.333) ---
    asp_b = TEX_ASPECT["hero_oak_cluster_back.png"]
    back_phases = (0.06, 0.25, 0.47, 0.68, 0.87)
    for bi, bname in enumerate(("S", "SW", "NW", "NE", "E")):
        sk = sockets[bname]
        h = 1.62
        add_socket_foliage_card(
            col, f"L3_Back_{bname}", sk["mid"], h * asp_b, h,
            (-32.0, 0.0, outward_yaw(sk["az"])), m_back,
            oak_anchor_uv, sk["mid_r"], 0.72, back_phases[bi], bow_y=0.24,
        )
        card_count += 1

    # --- 10 Volumetric Lower & Mid-Upper Ring Clusters (M_Foliage_OakMain, aspect = 1.333) ---
    asp_m = TEX_ASPECT["hero_oak_cluster_main.png"]
    low_phases = (0.12, 0.31, 0.53, 0.74, 0.91)
    mid_phases = (0.19, 0.38, 0.59, 0.81, 0.03)
    for bi, bname in enumerate(("S", "SW", "NW", "NE", "E")):
        sk = sockets[bname]
        h_low = 1.54
        add_socket_foliage_card(
            col, f"L3_MainLow_{bname}", sk["tip"], h_low * asp_m, h_low,
            (-30.0, 0.0, outward_yaw(sk["az"])), m_main,
            oak_anchor_uv, sk["tip_r"], 0.86, low_phases[bi], bow_y=0.26,
        )
        card_count += 1
        h_mid = 1.48
        add_socket_foliage_card(
            col, f"L3_MainMid_{bname}", sk["sub"], h_mid * asp_m, h_mid,
            (-42.0, 0.0, outward_yaw(sk["sub_az"])), m_main,
            oak_dome_anchor_uv, sk["sub_r"], 0.92, mid_phases[bi], bow_y=0.26,
        )
        card_count += 1

    # --- 4 Gentle Hemispherical Crown-Dome Cap Cards (M_Foliage_OakMain, aspect = 1.333) ---
    dome_phases = {"S": 0.15, "E": 0.41, "N": 0.66, "W": 0.88}
    dome_pitch = {"S": -58.0, "E": -60.0, "N": -60.0, "W": -62.0}
    for dname in ("S", "E", "N", "W"):
        ds = dome_sockets[dname]
        h_dom = 1.52
        add_socket_foliage_card(
            col, f"L3_DomeCap_{dname}", ds["tip"], h_dom * asp_m, h_dom,
            (dome_pitch[dname], 0.0, outward_yaw(ds["az"])), m_main,
            oak_dome_anchor_uv, ds["tip_r"], 0.98, dome_phases[dname], bow_y=0.28,
        )
        card_count += 1

    # --- 5 Sunlit Outer Silhouette & Crown-Crest Tip Clusters (M_Foliage_OakTip, aspect = 1.167) ---
    asp_t = TEX_ASPECT["hero_oak_cluster_tip.png"]
    tip_placements = [
        ("Tip_SW", "SW", "tip", -18.0, -34.0, 1.06, 0.94, 0.17),
        ("Tip_SE", "E",  "tip", -26.0, -34.0, 1.06, 0.94, 0.43),
        ("Tip_NW", "NW", "tip",  12.0, -34.0, 1.04, 0.95, 0.69),
        ("Tip_NE", "NE", "tip", -10.0, -34.0, 1.04, 0.95, 0.84),
    ]
    for tag, bname, sk_key, yaw_off, pitch, h_tip, tr, ph in tip_placements:
        sk = sockets[bname]
        add_socket_foliage_card(
            col, f"L4_{tag}", sk[sk_key], h_tip * asp_t, h_tip,
            (pitch, 0.0, outward_yaw(sk["az"] + yaw_off)), m_tip,
            oak_anchor_uv, sk["tip_r"], tr, ph, bow_y=0.20,
        )
        card_count += 1

    # Soft sunlit upper crown-crest puff resting smoothly over the center dome (~4.8m peak!)
    add_socket_foliage_card(
        col, "L4_Tip_Crest", Vector((-0.06, -0.44, 4.18)), 1.12 * asp_t, 1.12,
        (-56.0, 0.0, outward_yaw(-104.0)), m_tip,
        oak_dome_anchor_uv, 0.48, 1.00, 0.96, bow_y=0.24,
    )
    card_count += 1

    return finalize_hero_tree("SM_Hero_OakTree", col, crown_center=Vector((0.0, 0.0, 3.45)), card_count=card_count)


# =============================================================================
# Hero Tree 2: SM_Hero_PineTree (~5.6m tall, ~3.0m spread, 24 foliage cards)
# =============================================================================

def build_hero_pine():
    from _kit_lib import reset_kit_scene
    col, _ = reset_kit_scene("SM_Hero_PineTree")
    m_bark = make_hero_bark_mat()
    m_back = make_foliage_mat("M_Foliage_PineBack", "hero_pine_bough_back.png")
    m_main = make_foliage_mat("M_Foliage_PineMain", "hero_pine_bough_main.png")
    m_tip  = make_foliage_mat("M_Foliage_PineTip",  "hero_pine_bough_tip.png")

    def outward_yaw(az_deg: float) -> float:
        return az_deg + 90.0

    # -------------------------------------------------------------------------
    # L1 Tall Tapered Alpine Trunk (Z = 0.0 -> 5.14m, R: 0.0 -> 0.50, tucked inside apex!)
    # -------------------------------------------------------------------------
    def trunk_r_at_z(z: float) -> float:
        t = max(0.0, min(1.0, z / 5.14))
        return round((t ** 1.35) * 0.50, 4)

    def trunk_xy_at_z(z: float) -> tuple:
        t = max(0.0, min(1.0, z / 5.14))
        return (0.035 * math.sin(t * math.pi), -0.02 * math.sin(t * math.pi * 1.3))

    trunk_pts = []
    for z, rad in (
        (0.00, 0.27),
        (0.45, 0.22),
        (1.52, 0.18),
        (2.44, 0.145),
        (3.30, 0.11),
        (4.12, 0.075),
        (4.74, 0.044),
        (5.14, 0.020),
    ):
        tx, ty = trunk_xy_at_z(z)
        trunk_pts.append(((tx, ty, z), rad, trunk_r_at_z(z)))
    add_curved_tube(col, "L1_Trunk", trunk_pts, segs=8, mat=m_bark, cap_start=True, cap_end=True)

    # -------------------------------------------------------------------------
    # L0 Roots: 4 tapered alpine root flares gripping Z=0 (R=0, G=0, A=0)
    # -------------------------------------------------------------------------
    for ri, (az_deg, reach) in enumerate(((-138, 0.48), (-44, 0.46), (46, 0.45), (138, 0.46))):
        az = math.radians(az_deg)
        dx, dy = math.cos(az), math.sin(az)
        r_pts = [
            ((dx * 0.20, dy * 0.20, 0.36), 0.095, 0.0),
            ((dx * (reach * 0.65), dy * (reach * 0.65), 0.14), 0.068, 0.0),
            ((dx * reach, dy * reach, 0.035), 0.035, 0.0),
        ]
        add_curved_tube(col, f"L0_Root_{ri}", r_pts, segs=6, mat=m_bark, cap_start=True, cap_end=True)

    # -------------------------------------------------------------------------
    # L2 Whorled Horizontal 3D Branches across 4 Dense Staggered 4-Way Tiers!
    # -------------------------------------------------------------------------
    tier_defs = [
        # (tier_idx, z_attach, az_list_deg, reach, drop_z, r0, r1, extra_r)
        (1, 1.56, (-135, -45,  45, 135), 0.62, -0.16, 0.068, 0.030, 0.12),
        (2, 2.46, ( -90,   0,  90, 180), 0.48, -0.10, 0.058, 0.026, 0.13),
        (3, 3.30, (-135, -45,  45, 135), 0.35, -0.05, 0.046, 0.022, 0.14),
        (4, 4.10, ( -90,   0,  90, 180), 0.22,  0.00, 0.034, 0.018, 0.14),
    ]
    tier_sockets = {1: [], 2: [], 3: [], 4: []}

    for ti, z_att, az_list, reach, drop_z, r0, r1, extra_r in tier_defs:
        tx, ty = trunk_xy_at_z(z_att)
        base_r = trunk_r_at_z(z_att)
        trunk_surf_r = max(0.04, 0.21 - (z_att / 5.14) * 0.17)
        for bi, az_deg in enumerate(az_list):
            az = math.radians(az_deg)
            dx, dy = math.cos(az), math.sin(az)
            p0 = Vector((tx + dx * trunk_surf_r, ty + dy * trunk_surf_r, z_att))
            p1 = Vector((tx + dx * (reach * 0.56), ty + dy * (reach * 0.56), z_att + drop_z * 0.35))
            p2 = Vector((tx + dx * reach, ty + dy * reach, z_att + drop_z))
            w1 = round(base_r + extra_r * 0.55, 4)
            w2 = round(base_r + extra_r, 4)
            add_curved_tube(
                col, f"L2_T{ti}_Branch_{bi}",
                [(p0, r0, base_r), (p1, (r0 + r1) * 0.55, w1), (p2, r1, w2)],
                segs=5, mat=m_bark, cap_start=True, cap_end=True,
            )
            tier_sockets[ti].append({
                "az_deg": az_deg,
                "mid": p1, "mid_r": w1,
                "tip": p2, "tip_r": w2,
                "dir": Vector((dx, dy, 0.0)),
            })

    # -------------------------------------------------------------------------
    # L3 + L4 Tiered Pine Bough Cards (24 cards across 5 overlapping conical tiers!)
    # -------------------------------------------------------------------------
    pine_bough_anchor_uv = (0.50, 0.78)
    pine_cap_anchor_uv   = (0.50, 0.28)
    card_count = 0

    # --- 3 Deep Shadow Interior Spruce Boughs (Tiers 1 & 2 shadow core) ---
    asp_pb = TEX_ASPECT["hero_pine_bough_back.png"]
    for idx_b, (ti, bi, h, pitch, z_off, yaw_shift, tr, ph) in enumerate((
        (1, 0, 1.24, -38.0, 0.34,  36.0, 0.52, 0.08),
        (1, 2, 1.24, -38.0, 0.34,  36.0, 0.52, 0.41),
        (2, 1, 1.08, -36.0, 0.28,  36.0, 0.68, 0.73),
    )):
        sk = tier_sockets[ti][bi]
        anchor = sk["mid"] + Vector((0, 0, z_off))
        add_socket_foliage_card(
            col, f"L3_PineBack_{idx_b}", anchor, h * asp_pb, h,
            (pitch, 0.0, outward_yaw(sk["az_deg"] + yaw_shift)), m_back,
            pine_bough_anchor_uv, sk["mid_r"], tr, ph, bow_y=0.20, droop_z=0.09,
        )
        card_count += 1

    # --- 12 Layered Sweeping Main Pine Boughs across Tiers 1, 2, 3 (4-way full coverage!) ---
    asp_pm = TEX_ASPECT["hero_pine_bough_main.png"]
    phase_seq = [0.11, 0.23, 0.36, 0.49, 0.62, 0.75, 0.88, 0.16, 0.31, 0.54, 0.71, 0.93]
    p_idx = 0
    for ti, h, pitch, z_off, in_pull, tr, bow, droop in (
        (1, 1.32, -40.0, 0.44, 0.10, 0.64, 0.22, 0.12),  # ~3.0m lush lower spruce skirt!
        (2, 1.18, -38.0, 0.38, 0.07, 0.76, 0.19, 0.10),  # seamless overlap over Tier 1!
        (3, 1.02, -36.0, 0.36, 0.04, 0.86, 0.16, 0.08),  # full 4-way mid-upper whorl!
    ):
        for bi, sk in enumerate(tier_sockets[ti]):
            anchor = sk["tip"] - sk["dir"] * in_pull + Vector((0, 0, z_off))
            add_socket_foliage_card(
                col, f"L3_PineMain_T{ti}_{bi}", anchor, h * asp_pm, h,
                (pitch, 0.0, outward_yaw(sk["az_deg"])), m_main,
                pine_bough_anchor_uv, sk["tip_r"], tr, phase_seq[p_idx % len(phase_seq)],
                bow_y=bow, droop_z=droop,
            )
            p_idx += 1
            card_count += 1

    # --- 4 Tier 4 Upper Transition Boughs (eliminates ANY bare upper trunk neck!) ---
    asp_pt = TEX_ASPECT["hero_pine_bough_tip.png"]
    for bi, sk in enumerate(tier_sockets[4]):
        h = 0.98
        anchor = sk["tip"] + Vector((0, 0, 0.34))
        add_socket_foliage_card(
            col, f"L4_PineTrans_T4_{bi}", anchor, h * asp_pt, h,
            (-36.0, 0.0, outward_yaw(sk["az_deg"])), m_tip,
            pine_bough_anchor_uv, sk["tip_r"], 0.94, (0.14 + bi * 0.24) % 1.0,
            bow_y=0.14, droop_z=0.06,
        )
        card_count += 1

    # --- 4 Tier 5 Pitched Conical Apex Boughs (-38 deg cone around trunk tip, ZERO vertical X!) ---
    tx_a, ty_a = trunk_xy_at_z(5.06)
    r_a = trunk_r_at_z(5.06)
    for ci, az_deg in enumerate((-135.0, -45.0, 45.0, 135.0)):
        az = math.radians(az_deg)
        dx, dy = math.cos(az), math.sin(az)
        h_cone = 0.88
        anchor = Vector((tx_a + dx * 0.06, ty_a + dy * 0.06, 5.08))
        add_socket_foliage_card(
            col, f"L4_PineApexCone_{ci}", anchor, h_cone * asp_pt, h_cone,
            (-38.0, 0.0, outward_yaw(az_deg)), m_tip,
            pine_bough_anchor_uv, r_a, 0.98, (0.21 + ci * 0.23) % 1.0,
            bow_y=0.12, droop_z=0.04,
        )
        card_count += 1

    # --- 1 Soft Gently-Tilted Crown Peak Cap (-46 deg) enclosing trunk tip to ~5.6m! ---
    tx_top, ty_top = trunk_xy_at_z(5.14)
    r_top = trunk_r_at_z(5.14)
    h_cap = 0.68
    add_socket_foliage_card(
        col, "L4_PineApexCap", Vector((tx_top, ty_top - 0.14, 5.22)), h_cap * asp_pt, h_cap,
        (-46.0, 0.0, outward_yaw(-95.0)), m_tip,
        pine_cap_anchor_uv, r_top, 1.00, 0.89,
        bow_y=0.12, droop_z=0.0,
    )
    card_count += 1

    return finalize_hero_tree("SM_Hero_PineTree", col, crown_center=Vector((0.0, 0.0, 3.10)), card_count=card_count)


if __name__ == "__main__":
    oak_meta = build_hero_oak()
    pine_meta = build_hero_pine()
    metadata = {
        "SM_Hero_OakTree": oak_meta,
        "SM_Hero_PineTree": pine_meta,
    }
    with open(META_PATH, "w", encoding="utf-8") as f:
        json.dump(metadata, f, indent=2)
    print("HERO_TREES_BUILT:", json.dumps(metadata, indent=2))
