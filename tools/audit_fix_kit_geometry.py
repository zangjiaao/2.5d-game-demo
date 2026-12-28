"""Audit & repair normals, duplicate vertices/faces & degenerate geometry across ALL
Beauty Corner and Orthland modular building/arch Blender assets, then re-export clean GLBs
with outward normals and baked Vertex-Color AO (COLOR_0) ready for cull_back Bayer occlusion.

Run headless:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/audit_fix_kit_geometry.py
"""

import os
import sys
import json
from collections import deque
import bpy
import bmesh
from mathutils import Vector

ROOT = "/Volumes/T3/Games/demo/2.5d-game-demo"
sys.path.insert(0, os.path.join(ROOT, "assets/blender/kits"))
from _kit_lib import create_orth_palette
from rebuild_all_hd2d_kits import MAT_NAME_TO_KEY, bake_hd2d_vertex_ao


def audit_and_fix_mesh_object(obj) -> dict:
    """Clean duplicate verts/faces, degenerate edges, and force outward normals per connected shell."""
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()

    init_verts = len(bm.verts)
    init_faces = len(bm.faces)

    # 1. Merge coincident vertices within 0.5mm (preserves intentional sharp corners while removing duplicate verts)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.0005)
    # 2. Dissolve zero-area / degenerate faces & edges
    bmesh.ops.dissolve_degenerate(bm, dist=0.0005, edges=bm.edges[:])

    # 3. Remove exact duplicate faces (faces sharing identical sorted vertex indices)
    seen = set()
    dup_faces = []
    for f in bm.faces:
        key = tuple(sorted(v.index for v in f.verts))
        if key in seen:
            dup_faces.append(f)
        else:
            seen.add(key)
    if dup_faces:
        bmesh.ops.delete(bm, geom=dup_faces, context='FACES_ONLY')

    # 4. Recalculate outward face normals PER CONNECTED SHELL (essential for joined multi-part buildings!)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    visited_f = set()
    shells = 0
    flipped_count = 0

    for f in bm.faces:
        if f in visited_f:
            continue
        # BFS connected faces via shared edges
        shell_faces = []
        q = deque([f])
        visited_f.add(f)
        while q:
            cur = q.popleft()
            shell_faces.append(cur)
            for e in cur.edges:
                for nf in e.link_faces:
                    if nf not in visited_f:
                        visited_f.add(nf)
                        q.append(nf)
        shells += 1
        old_normals = [sf.normal.copy() for sf in shell_faces]
        bmesh.ops.recalc_face_normals(bm, faces=shell_faces)
        # Verify signed volume of closed shell; if negative (inverted inside-out), flip!
        signed_vol = 0.0
        for sf in shell_faces:
            if len(sf.verts) >= 3:
                v0 = sf.verts[0].co
                for k in range(1, len(sf.verts) - 1):
                    v1 = sf.verts[k].co
                    v2 = sf.verts[k + 1].co
                    signed_vol += v0.dot(v1.cross(v2)) / 6.0
        if signed_vol < -1e-5:
            bmesh.ops.reverse_faces(bm, faces=shell_faces)
        for sf, old_n in zip(shell_faces, old_normals):
            if sf.normal.dot(old_n) < 0.0:
                flipped_count += 1

    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()

    return {
        "verts_removed": init_verts - len(mesh.vertices),
        "dup_faces_removed": len(dup_faces),
        "faces_delta": len(mesh.polygons) - init_faces,
        "shells_checked": shells,
        "normals_flipped": flipped_count,
    }


def export_clean_glb(merged, gpath: str):
    mesh = merged.data
    col_attr = mesh.color_attributes.get("Col")
    if col_attr is not None:
        mesh.color_attributes.active_color = col_attr
        mesh.color_attributes.render_color_index = mesh.color_attributes.find("Col")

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


def process_beauty_corner_asset(name: str) -> dict:
    bpath = os.path.join(ROOT, "assets/blender/beauty_corner", f"{name}.blend")
    gpath = os.path.join(ROOT, "assets/models/beauty_corner", f"{name}.glb")
    bpy.ops.wm.open_mainfile(filepath=bpath)
    mesh_objs = [o for o in bpy.data.objects if o.type == 'MESH' and len(o.data.polygons) > 0]
    stats = {"asset": name, "verts_removed": 0, "dup_faces_removed": 0, "normals_flipped": 0, "shells_checked": 0}
    for o in mesh_objs:
        s = audit_and_fix_mesh_object(o)
        for k in ("verts_removed", "dup_faces_removed", "normals_flipped", "shells_checked"):
            stats[k] += s[k]
    bpy.ops.wm.save_as_mainfile(filepath=bpath)
    export_clean_glb(mesh_objs[0], gpath)
    stats["tris"] = sum(max(1, len(p.vertices) - 2) for p in mesh_objs[0].data.polygons)
    return stats


def process_orth_kit_asset(name: str, shared: bool = False) -> dict:
    sub = "shared" if shared else "orth"
    bpath = os.path.join(ROOT, "assets/blender/kits", sub, f"{name}.blend")
    gpath = os.path.join(ROOT, "assets/models/kits", sub, f"{name}.glb")
    bpy.ops.wm.open_mainfile(filepath=bpath)
    new_palette = create_orth_palette()

    studio = bpy.data.collections.get("_Studio_Lights_Cam")
    if studio:
        for o in list(studio.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        bpy.data.collections.remove(studio)

    mesh_objs = [o for o in bpy.data.objects if o.type == 'MESH' and len(o.data.polygons) > 0]
    stats = {"asset": name, "verts_removed": 0, "dup_faces_removed": 0, "normals_flipped": 0, "shells_checked": 0}

    for o in mesh_objs:
        for idx, m in enumerate(o.data.materials):
            if m is None:
                continue
            key = MAT_NAME_TO_KEY.get(m.name.split(".")[0])
            if key and key in new_palette:
                o.data.materials[idx] = new_palette[key]
        s = audit_and_fix_mesh_object(o)
        for k in ("verts_removed", "dup_faces_removed", "normals_flipped", "shells_checked"):
            stats[k] += s[k]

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
    export_clean_glb(merged, gpath)
    stats["tris"] = sum(max(1, len(p.vertices) - 2) for p in merged.data.polygons)
    return stats


if __name__ == "__main__":
    report = []
    for n in ["SM_BC_OctopathTavern", "SM_BC_DioramaTerrace"]:
        report.append(process_beauty_corner_asset(n))
    for n in [
        "SM_Orth_GuildHall", "SM_Orth_Fountain", "SM_Orth_TownGate",
        "SM_Orth_Orphanage", "SM_Orth_Clocktower", "SM_Orth_Tavern",
        "SM_Orth_WharfCrane", "SM_Orth_Forge", "SM_Orth_ShopHouse",
        "SM_Orth_MarketStall", "SM_Orth_Windmill", "SM_Orth_ArchBridge",
    ]:
        report.append(process_orth_kit_asset(n, shared=False))
    for n in ["SM_Shared_LampPost", "SM_Shared_Bench", "SM_Shared_CargoCluster"]:
        report.append(process_orth_kit_asset(n, shared=True))
    print("GEOMETRY_AUDIT_REPORT:", json.dumps(report, indent=2))
