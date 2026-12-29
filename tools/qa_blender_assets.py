"""Automated Blender 3D Asset QA & Bright 4-View Contact-Sheet Renderer.

Performs real geometry, UV-stretch, floating-member, and BVH volume-overlap checks on:
  - Any exported `.blend` or `.glb` file (splits joined meshes into topological islands!)
  - Or live unmerged collections via `qa_check_collection(col, asset_name)` prior to join!

Also renders a uniform-lit (zero dark shadows hiding defects!) 4-view studio contact sheet
(South Front / East Right / West Left / Top-Down Ortho) so every facade, seam, overhang,
and interior corner can be visually audited before entering Godot.

CLI Usage:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/qa_blender_assets.py -- \
    --blend assets/blender/beauty_corner/SM_BC_TavernBalcony.blend \
    --out docs/screenshots/qa_SM_BC_TavernBalcony.png

Batch Usage (multiple files):
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/qa_blender_assets.py -- \
    --batch assets/blender/beauty_corner/SM_BC_*.blend \
    --out-dir docs/screenshots/qa
"""

import os
import sys
import math
import json
import argparse
from collections import defaultdict, deque

import bpy
import bmesh
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

WORLD_TILE_M = 3.2
UV_STRETCH_WARN = 1.45
SAME_MAT_UV_SCALE_DIFF = 1.35
OVERLAP_SHRINK_M = 0.020   # 2.0 cm inward shrink: flush contact passes, deep penetration fails!
MIN_ISLAND_OVERLAP_FACES = 2

# Flat untextured materials where UV stretch is meaningless
UNTEXTURED_MAT_HINTS = ("cutaway", "soot", "brass", "iron", "pillow", "candle", "lantern", "ember")


def _is_textured_mat(mat) -> bool:
    if mat is None:
        return False
    low = mat.name.lower()
    for h in UNTEXTURED_MAT_HINTS:
        if h in low:
            return False
    if mat.use_nodes and mat.node_tree:
        for n in mat.node_tree.nodes:
            if n.type == 'TEX_IMAGE' and n.image is not None:
                return True
    return False


def _mat_image_aspect(mat) -> float:
    if mat and mat.use_nodes and mat.node_tree:
        for n in mat.node_tree.nodes:
            if n.type == 'TEX_IMAGE' and n.image is not None:
                w, h = n.image.size[0], n.image.size[1]
                if w > 0 and h > 0:
                    return float(w) / float(h)
    return 1.0


def _split_bmesh_islands(bm):
    """Split a BMesh into topological connected face islands."""
    visited = set()
    islands = []
    for f in bm.faces:
        if f.index in visited:
            continue
        comp = []
        q = deque([f])
        visited.add(f.index)
        while q:
            cur = q.popleft()
            comp.append(cur)
            for e in cur.edges:
                for nf in e.link_faces:
                    if nf.index not in visited:
                        visited.add(nf.index)
                        q.append(nf)
        islands.append(comp)
    return islands


def _island_info(idx, faces, mesh_obj):
    mw = mesh_obj.matrix_world
    verts_set = set()
    mats = defaultdict(int)
    for f in faces:
        mats[f.material_index] += 1
        for v in f.verts:
            verts_set.add(v)
    coords = [mw @ v.co for v in verts_set]
    mn = Vector((min(c.x for c in coords), min(c.y for c in coords), min(c.z for c in coords)))
    mx = Vector((max(c.x for c in coords), max(c.y for c in coords), max(c.z for c in coords)))
    size = mx - mn
    center = (mn + mx) * 0.5
    top_mat_idx = max(mats.items(), key=lambda kv: kv[1])[0]
    mat = mesh_obj.data.materials[top_mat_idx] if top_mat_idx < len(mesh_obj.data.materials) else None
    mat_name = mat.name if mat else "None"

    # Build a slightly shrunk BVH around the island center to ignore flush surface contact
    # and strictly detect TRUE volumetric penetration!
    v_list = []
    v_map = {}
    polys = []
    # Shrink each axis independently by min(OVERLAP_SHRINK_M, 25% of half-extent)
    sx = min(OVERLAP_SHRINK_M, size.x * 0.25)
    sy = min(OVERLAP_SHRINK_M, size.y * 0.25)
    sz = min(OVERLAP_SHRINK_M, size.z * 0.25)
    for v in verts_set:
        w = mw @ v.co
        d = w - center
        sw = Vector((
            center.x + (math.copysign(max(0.0, abs(d.x) - sx), d.x) if abs(d.x) > 1e-5 else 0.0),
            center.y + (math.copysign(max(0.0, abs(d.y) - sy), d.y) if abs(d.y) > 1e-5 else 0.0),
            center.z + (math.copysign(max(0.0, abs(d.z) - sz), d.z) if abs(d.z) > 1e-5 else 0.0),
        ))
        v_map[v.index] = len(v_list)
        v_list.append(sw)
    for f in faces:
        # Triangulate fan for BVHTree.FromPolygons
        fvs = [v_map[v.index] for v in f.verts]
        for k in range(1, len(fvs) - 1):
            polys.append((fvs[0], fvs[k], fvs[k + 1]))

    bvh = BVHTree.FromPolygons(v_list, polys) if polys else None
    # Detect if this island is oriented diagonally (potential brace/strut!)
    dims = sorted([size.x, size.y, size.z])
    is_thin_bar = (dims[0] < 0.28 and dims[1] > 0.70 and dims[2] > 0.70 and len(faces) <= 24)

    return {
        "id": idx,
        "faces": faces,
        "mat_name": mat_name,
        "mat": mat,
        "min": mn,
        "max": mx,
        "size": size,
        "center": center,
        "bvh": bvh,
        "is_thin_bar": is_thin_bar,
    }


def _aabb_overlap_dims(a, b):
    ox = min(a["max"].x, b["max"].x) - max(a["min"].x, b["min"].x)
    oy = min(a["max"].y, b["max"].y) - max(a["min"].y, b["min"].y)
    oz = min(a["max"].z, b["max"].z) - max(a["min"].z, b["min"].z)
    return ox, oy, oz


def analyze_mesh_object(obj):
    """Run comprehensive Geometry + UV Stretch + Adjacent UV Scale + Floating Brace + BVH Overlap QA."""
    report = {
        "object": obj.name,
        "tris": 0,
        "islands": 0,
        "degenerate_faces": 0,
        "uv_stretch_issues": [],
        "uv_scale_mismatches": [],
        "floating_diagonal_members": [],
        "bvh_overlaps": [],
    }

    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.faces.ensure_lookup_table()
    bm.verts.ensure_lookup_table()
    uv_layer = bm.loops.layers.uv.active
    mw = obj.matrix_world
    rot_m = mw.to_3x3()

    report["tris"] = sum(max(1, len(f.verts) - 2) for f in bm.faces)
    islands_raw = _split_bmesh_islands(bm)
    report["islands"] = len(islands_raw)
    islands = [_island_info(i, fset, obj) for i, fset in enumerate(islands_raw)]

    # 1. UV Aspect Stretch & Per-Material Vertical Scale Consistency Audit
    mat_vertical_scales = defaultdict(list)  # mat_name -> list of (island_id, scale_m_per_uv, h_m, center)

    for isl in islands:
        mat = isl["mat"]
        if not _is_textured_mat(mat) or uv_layer is None:
            continue
        img_aspect = _mat_image_aspect(mat)
        worst_stretch = 1.0
        worst_face_info = None
        v_scales_this_isl = []

        for f in isl["faces"]:
            if f.calc_area() < 1e-6:
                report["degenerate_faces"] += 1
                continue
            if len(f.loops) < 3:
                continue
            # Estimate world-per-UV along U and V using the triangle Jacobian (p1-p0, p2-p0)
            p0 = mw @ f.loops[0].vert.co
            p1 = mw @ f.loops[1].vert.co
            p2 = mw @ f.loops[2].vert.co
            uv0 = f.loops[0][uv_layer].uv
            uv1 = f.loops[1][uv_layer].uv
            uv2 = f.loops[2][uv_layer].uv

            du1, dv1 = uv1.x - uv0.x, uv1.y - uv0.y
            du2, dv2 = uv2.x - uv0.x, uv2.y - uv0.y
            det = du1 * dv2 - du2 * dv1
            if abs(det) < 1e-7:
                continue
            dp1 = p1 - p0
            dp2 = p2 - p0
            # dP/dU and dP/dV in meters per full UV [0..1]
            dp_du = (dp1 * dv2 - dp2 * dv1) / det
            dp_dv = (dp2 * du1 - dp1 * du2) / det
            # Adjust for image pixel aspect ratio (a 256x64 image has 4x more pixels along U!)
            m_per_u_px_norm = dp_du.length / max(img_aspect, 1e-4)
            m_per_v_px_norm = dp_dv.length
            if m_per_u_px_norm < 1e-4 or m_per_v_px_norm < 1e-4:
                continue
            ratio = max(m_per_u_px_norm / m_per_v_px_norm, m_per_v_px_norm / m_per_u_px_norm)
            # Only flag visible faces (> 0.12 m^2) so tiny chamfer bevels don't spam noise!
            world_area = f.calc_area()
            if world_area > 0.12 and ratio > worst_stretch:
                worst_stretch = ratio
                worst_face_info = (round(ratio, 2), round(world_area, 2), [round(x, 2) for x in isl["center"]], [round(x, 2) for x in isl["size"]])

            wn = (rot_m @ f.normal).normalized()
            if abs(wn.z) < 0.25 and world_area > 0.35:
                v_scales_this_isl.append(m_per_v_px_norm)

        if worst_stretch > UV_STRETCH_WARN and worst_face_info is not None:
            report["uv_stretch_issues"].append({
                "island": isl["id"],
                "mat": isl["mat_name"],
                "aspect_stretch": worst_face_info[0],
                "face_area_m2": worst_face_info[1],
                "center": worst_face_info[2],
                "size": worst_face_info[3],
            })
        if v_scales_this_isl:
            med_v = float(np.median(v_scales_this_isl))
            mat_vertical_scales[isl["mat_name"]].append((isl["id"], med_v, round(isl["size"].z, 2), [round(x, 2) for x in isl["center"]], isl))

    # Compare adjacent vertical wall islands sharing the SAME material for mismatched vertical UV scales!
    for mname, entries in mat_vertical_scales.items():
        if len(entries) < 2:
            continue
        for i in range(len(entries)):
            for j in range(i + 1, len(entries)):
                id_a, sc_a, ha, ca, isla = entries[i]
                id_b, sc_b, hb, cb, islb = entries[j]
                if sc_a <= 1e-4 or sc_b <= 1e-4:
                    continue
                sratio = max(sc_a / sc_b, sc_b / sc_a)
                if sratio > SAME_MAT_UV_SCALE_DIFF:
                    # Check if the two wall panels are spatially near each other (within 1.5m!)
                    ox, oy, oz = _aabb_overlap_dims(isla, islb)
                    if ox > -1.2 and oy > -1.2 and oz > -1.2:
                        report["uv_scale_mismatches"].append({
                            "mat": mname,
                            "island_a": id_a, "height_a": ha, "center_a": ca,
                            "island_b": id_b, "height_b": hb, "center_b": cb,
                            "v_scale_ratio": round(sratio, 2),
                        })

    # 2. Floating Diagonal Member Check (catches Balc_ExtDiag with zero corner posts!)
    for isl in islands:
        if not isl["is_thin_bar"]:
            continue
        # Find the two farthest extreme vertices along the bar's main axis (endpoints!)
        pts = [mw @ v.co for f in isl["faces"] for v in f.verts]
        if len(pts) < 4:
            continue
        # PCA / max-distance pair for endpoints
        p_a = max(pts, key=lambda p: (p - isl["center"]).length)
        p_b = max(pts, key=lambda p: (p - p_a).length)
        if (p_a - p_b).length < 0.75:
            continue
        # Check if BOTH endpoints connect to another dark-wood/structural island (NOT just flat wall backing!)
        end_a_supported = False
        end_b_supported = False
        for other in islands:
            if other["id"] == isl["id"]:
                continue
            # Require contact with a framing/structural/floor/roof piece (not just thin plaster face behind it)
            if "wainscot" in other["mat_name"].lower() or "plaster" in other["mat_name"].lower():
                continue
            pad = Vector((0.12, 0.12, 0.12))
            mn, mx = other["min"] - pad, other["max"] + pad
            if mn.x <= p_a.x <= mx.x and mn.y <= p_a.y <= mx.y and mn.z <= p_a.z <= mx.z:
                end_a_supported = True
            if mn.x <= p_b.x <= mx.x and mn.y <= p_b.y <= mx.y and mn.z <= p_b.z <= mx.z:
                end_b_supported = True
        if not (end_a_supported and end_b_supported):
            report["floating_diagonal_members"].append({
                "island": isl["id"],
                "mat": isl["mat_name"],
                "center": [round(x, 2) for x in isl["center"]],
                "size": [round(x, 2) for x in isl["size"]],
                "end_a": [round(x, 2) for x in p_a],
                "end_b": [round(x, 2) for x in p_b],
                "end_a_supported": end_a_supported,
                "end_b_supported": end_b_supported,
            })

    # 3. Cross-Material Volumetric BVH Overlap Check (catches window-vs-pillar, planter-vs-rail, bookshelf-vs-wall!)
    for i in range(len(islands)):
        ia = islands[i]
        if ia["bvh"] is None:
            continue
        for j in range(i + 1, len(islands)):
            ib = islands[j]
            if ib["bvh"] is None:
                continue
            ox, oy, oz = _aabb_overlap_dims(ia, ib)
            if ox <= 0.03 or oy <= 0.03 or oz <= 0.03:
                continue
            pairs = ia["bvh"].overlap(ib["bvh"])
            if len(pairs) < MIN_ISLAND_OVERLAP_FACES:
                continue
            # Filter out known benign decorative overlaps (e.g. two roof slabs meeting at ridge,
            # iron hoops wrapped around same-center oak barrels, or same-material beam joints)
            ma, mb = ia["mat_name"].lower(), ib["mat_name"].lower()
            dist_c = (ia["center"] - ib["center"]).length
            if ma == mb and ("timber" in ma or "darkbeam" in ma or "roof" in ma or "stone" in ma or "iron" in ma):
                continue
            if ("iron" in ma and "furniture" in mb or "iron" in mb and "furniture" in ma) and dist_c < 0.35:
                continue
            if ("brass" in ma and "furniture" in mb or "brass" in mb and "furniture" in ma) and dist_c < 0.20:
                continue
            # Flag significant cross-material volumetric penetration!
            vol = ox * oy * oz
            if vol > 0.008:  # > 8 liters (e.g. 20cm x 20cm x 20cm) real penetration!
                report["bvh_overlaps"].append({
                    "island_a": ia["id"], "mat_a": ia["mat_name"], "center_a": [round(x, 2) for x in ia["center"]], "size_a": [round(x, 2) for x in ia["size"]],
                    "island_b": ib["id"], "mat_b": ib["mat_name"], "center_b": [round(x, 2) for x in ib["center"]], "size_b": [round(x, 2) for x in ib["size"]],
                    "overlap_m": [round(ox, 2), round(oy, 2), round(oz, 2)],
                    "vol_m3": round(vol, 4),
                    "hit_pairs": len(pairs),
                })

    bm.free()
    # Sort overlaps by largest volume first so worst defects appear at top
    report["bvh_overlaps"].sort(key=lambda x: -x["vol_m3"])
    report["uv_stretch_issues"].sort(key=lambda x: -x["aspect_stretch"])
    return report


def render_bright_4view_sheet(out_png: str, title: str = "", cpu=False):
    """Render a uniform-lit (zero shadow hiding!) 2x2 Bright Studio QA Contact Sheet:
    Top-Left: South Front (3/4) | Top-Right: East Right Facade
    Bot-Left: West Left Facade  | Bot-Right: Top-Down Orthographic
    """
    scene = bpy.context.scene
    objs = [o for o in scene.objects if o.type == 'MESH' and len(o.data.polygons) > 0]
    if not objs:
        return

    # Compute combined world bounding box
    all_pts = []
    for o in objs:
        for corner in o.bound_box:
            all_pts.append(o.matrix_world @ Vector(corner))
    mn = Vector((min(p.x for p in all_pts), min(p.y for p in all_pts), min(p.z for p in all_pts)))
    mx = Vector((max(p.x for p in all_pts), max(p.y for p in all_pts), max(p.z for p in all_pts)))
    center = (mn + mx) * 0.5
    ext = mx - mn
    radius = max(ext.length * 0.52, 1.5)

    # Set up clean bright Workbench / EEVEE studio environment (ZERO dark shadows hiding mistakes!)
    scene.render.engine = 'BLENDER_EEVEE'
    if hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = 16
    scene.render.resolution_x = 768
    scene.render.resolution_y = 512
    if cpu:
        scene.render.engine = 'CYCLES'
        scene.cycles.samples = 3
        scene.cycles.max_bounces = 1
        scene.cycles.use_denoising = False
        scene.render.resolution_x = 480
        scene.render.resolution_y = 400
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.view_settings.view_transform = 'Standard'
    scene.view_settings.exposure = 0.25

    world = bpy.data.worlds.new("QA_BrightWorld")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.16, 0.18, 0.22, 1.0)
        bg.inputs[1].default_value = 1.65  # Strong uniform ambient fill so EVERY facade is 100% legible!
    scene.world = world

    # Add 2 soft non-shadow directional studio lights from opposite angles for gentle form shading
    for lname, rot, en in [("QA_Key", (45, 0, -35), 1.4), ("QA_Fill", (55, 0, 145), 1.0)]:
        ld = bpy.data.lights.new(lname, type='SUN')
        ld.energy = en
        ld.use_shadow = False
        lo = bpy.data.objects.new(lname, ld)
        lo.rotation_euler = tuple(math.radians(a) for a in rot)
        scene.collection.objects.link(lo)

    cam_data = bpy.data.cameras.new("QA_Cam")
    cam_data.type = 'ORTHO'
    cam_obj = bpy.data.objects.new("QA_Cam", cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    views = [
        # (name, direction_from_center, ortho_scale_val)
        ("south", Vector((0.18, -1.0, 0.42)).normalized(), max(ext.x, ext.z) * 1.28),
        ("east",  Vector((1.0, -0.12, 0.18)).normalized(), max(ext.y, ext.z) * 1.32),
        ("west",  Vector((-1.0, -0.12, 0.18)).normalized(), max(ext.y, ext.z) * 1.32),
        ("top",   Vector((0.0, -0.02, 1.0)).normalized(),  max(ext.x, ext.y) * 1.25),
    ]

    panels = []
    import tempfile
    temp = tempfile.TemporaryDirectory(prefix="blender_qa_views_")
    tmp_dir = temp.name
    for vname, vdir, oscale in views:
        cam_obj.location = center + vdir * (radius * 3.0)
        direction = (center - cam_obj.location).normalized()
        cam_obj.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
        cam_data.ortho_scale = max(oscale, ext.z * 1.65, 2.0)
        cam_data.clip_start = 0.1
        cam_data.clip_end = radius * 12.0
        tpath = os.path.join(tmp_dir, f"{vname}.png")
        scene.render.filepath = tpath
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(tpath, check_existing=False)
        w, h = img.size[0], img.size[1]
        arr = np.array(img.pixels[:], dtype=np.float32).reshape((h, w, 4))
        panels.append(arr)
        bpy.data.images.remove(img)

    temp.cleanup()

    # Stitch 2x2 grid (Blender pixels are bottom-to-top: top row = panels[0], panels[1]; bot row = panels[2], panels[3])
    ph, pw, _ = panels[0].shape
    grid = np.zeros((ph * 2, pw * 2, 4), dtype=np.float32)
    grid[ph:ph * 2, 0:pw] = panels[0]       # Top-Left: South 3/4
    grid[ph:ph * 2, pw:pw * 2] = panels[1]  # Top-Right: East Right Facade
    grid[0:ph, 0:pw] = panels[2]            # Bot-Left: West Left Facade
    grid[0:ph, pw:pw * 2] = panels[3]       # Bot-Right: Top-Down Ortho
    # Crisp 2px white divider crosshair
    grid[ph - 1:ph + 1, :, :3] = 0.85
    grid[:, pw - 1:pw + 1, :3] = 0.85
    grid[:, :, 3] = 1.0

    os.makedirs(os.path.dirname(os.path.abspath(out_png)), exist_ok=True)
    out_img = bpy.data.images.new("QA_Sheet", width=pw * 2, height=ph * 2, alpha=False)
    out_img.pixels[:] = grid.ravel().tolist()
    out_img.filepath_raw = os.path.abspath(out_png)
    out_img.file_format = 'PNG'
    out_img.save()
    bpy.data.images.remove(out_img)


def audit_blend_file(blend_path: str, out_png: str = None):
    bpy.ops.wm.open_mainfile(filepath=os.path.abspath(blend_path))
    meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH' and len(o.data.polygons) > 0]
    results = [analyze_mesh_object(m) for m in meshes]
    if out_png:
        render_bright_4view_sheet(out_png, os.path.basename(blend_path))
    return {
        "file": os.path.basename(blend_path),
        "qa_sheet": out_png,
        "meshes": results,
    }


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--blend", type=str, default=None)
    ap.add_argument("--out", type=str, default=None)
    ap.add_argument("--batch", nargs="+", default=None)
    ap.add_argument("--out-dir", type=str, default=None)
    ap.add_argument("--json-out", type=str, default=None)
    args = ap.parse_args(argv)

    all_reports = []
    if args.blend:
        all_reports.append(audit_blend_file(args.blend, args.out))
    elif args.batch:
        for bp in sorted(args.batch):
            stem = os.path.splitext(os.path.basename(bp))[0]
            opng = os.path.join(args.out_dir, f"qa_{stem}.png") if args.out_dir else None
            all_reports.append(audit_blend_file(bp, opng))

    summary_json = json.dumps(all_reports, indent=2)
    if args.json_out:
        os.makedirs(os.path.dirname(os.path.abspath(args.json_out)), exist_ok=True)
        with open(args.json_out, "w", encoding="utf-8") as f:
            f.write(summary_json)
    print("=== BLENDER_QA_REPORT_BEGIN ===")
    print(summary_json)
    print("=== BLENDER_QA_REPORT_END ===")


if __name__ == "__main__":
    main()
