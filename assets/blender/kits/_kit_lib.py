"""Shared modular asset kit helpers for Call of the Abyss (Blender 5.3 -> Godot 4.8).

Conventions:
- Origin at exact bottom-center (0, 0, 0), ground plane Z = 0.0.
- Front facade faces -Y in Blender (= +Z facing player camera in Godot).
- Visual-only GLB exports (Godot handles clean primitive/grid collisions).
"""

import bpy, bmesh, math, os
from mathutils import Vector

TEX_DIR = "/Volumes/T3/Games/demo/2.5d-game-demo/assets/textures"
ORTH_DIR = os.path.join(TEX_DIR, "orth_pbr")
HD2D_DIR = os.path.join(TEX_DIR, "hd2d_pbr")
KIT_BLEND_DIR = "/Volumes/T3/Games/demo/2.5d-game-demo/assets/blender/kits/orth"
KIT_GLB_DIR = "/Volumes/T3/Games/demo/2.5d-game-demo/assets/models/kits/orth"

os.makedirs(KIT_BLEND_DIR, exist_ok=True)
os.makedirs(KIT_GLB_DIR, exist_ok=True)


def reset_kit_scene(asset_name):
    """Starts a clean empty scene with studio lookdev lighting (preserves Blender MCP addon)."""
    bpy.ops.wm.read_homefile(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = 'METRIC'
    scene.unit_settings.scale_length = 1.0
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 960

    c_asset = bpy.data.collections.new(asset_name)
    scene.collection.children.link(c_asset)
    c_studio = bpy.data.collections.new("_Studio_Lights_Cam")
    scene.collection.children.link(c_studio)

    world = bpy.data.worlds.new("Kit_Studio_World")
    scene.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.76, 0.72, 0.68, 1.0)
    bg.inputs["Strength"].default_value = 0.70

    sun_data = bpy.data.lights.new("Studio_GoldenSun", type='SUN')
    sun_data.energy = 3.8
    sun_data.color = (1.0, 0.88, 0.68)
    sun_data.angle = math.radians(2.0)
    sun_obj = bpy.data.objects.new("Studio_GoldenSun", sun_data)
    c_studio.objects.link(sun_obj)
    sun_obj.rotation_euler = (math.radians(52), math.radians(14), math.radians(-38))

    return c_asset, c_studio


def _load_img(path, colorspace='sRGB'):
    img = bpy.data.images.load(path, check_existing=False)
    img.colorspace_settings.name = colorspace
    return img


def _make_pbr(name, albedo_path=None, normal_path=None, rough_path=None,
              tint_rgba=None, normal_strength=0.72, spec_level=0.16,
              default_rough=0.88, metallic=0.0, emission_rgba=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out_n = nt.nodes.new("ShaderNodeOutputMaterial"); out_n.location = (500, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled"); bsdf.location = (180, 0)
    nt.links.new(bsdf.outputs["BSDF"], out_n.inputs["Surface"])
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = default_rough
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = spec_level

    if albedo_path and os.path.exists(albedo_path):
        t_bc = nt.nodes.new("ShaderNodeTexImage")
        t_bc.image = _load_img(albedo_path, 'sRGB')
        t_bc.interpolation = 'Closest'
        t_bc.location = (-520, 260)
        color_out = t_bc.outputs["Color"]
        if tint_rgba is not None:
            mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'
            mix.inputs["Factor"].default_value = 1.0; mix.inputs[7].default_value = tint_rgba
            mix.location = (-240, 260)
            nt.links.new(color_out, mix.inputs[6])
            color_out = mix.outputs[2]
        # Multiply baked vertex-color AO & ground moss/grime (glTF COLOR_0!)
        vcol = nt.nodes.new("ShaderNodeVertexColor")
        vcol.layer_name = "Col"
        vcol.location = (-240, 60)
        mix_ao = nt.nodes.new("ShaderNodeMix"); mix_ao.data_type = 'RGBA'; mix_ao.blend_type = 'MULTIPLY'
        mix_ao.inputs["Factor"].default_value = 1.0
        mix_ao.location = (-40, 200)
        nt.links.new(color_out, mix_ao.inputs[6])
        nt.links.new(vcol.outputs["Color"], mix_ao.inputs[7])
        nt.links.new(mix_ao.outputs[2], bsdf.inputs["Base Color"])
    elif tint_rgba is not None:
        bsdf.inputs["Base Color"].default_value = tint_rgba

    if rough_path and os.path.exists(rough_path):
        t_r = nt.nodes.new("ShaderNodeTexImage")
        t_r.image = _load_img(rough_path, 'Non-Color')
        t_r.interpolation = 'Closest'
        t_r.location = (-420, -20)
        nt.links.new(t_r.outputs["Color"], bsdf.inputs["Roughness"])

    if normal_path and os.path.exists(normal_path):
        t_n = nt.nodes.new("ShaderNodeTexImage")
        t_n.image = _load_img(normal_path, 'Non-Color')
        t_n.interpolation = 'Closest'
        t_n.location = (-420, -300)
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = normal_strength
        nmap.location = (-100, -300)
        nt.links.new(t_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    if emission_rgba is not None and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = emission_rgba
            bsdf.inputs["Emission Strength"].default_value = emission_strength

    mat.diffuse_color = tint_rgba if tint_rgba else (0.8, 0.78, 0.74, 1.0)
    return mat


def create_orth_palette():
    """Creates the crisp Octopath-Traveler HD-2D pixel-art PBR material palette (TapNow Tap Nano 3)."""
    return {
        "plaster": _make_pbr(
            "M_Orth_Plaster",
            os.path.join(HD2D_DIR, "hd2d_plaster_albedo.png"),
            os.path.join(HD2D_DIR, "hd2d_plaster_normal.png"),
            os.path.join(HD2D_DIR, "hd2d_plaster_roughness.png"),
            tint_rgba=(1.0, 0.98, 0.94, 1.0), normal_strength=0.45, spec_level=0.10
        ),
        "roof": _make_pbr(
            "M_Orth_RoofTile",
            os.path.join(HD2D_DIR, "hd2d_roof_tile_albedo.png"),
            os.path.join(HD2D_DIR, "hd2d_roof_tile_normal.png"),
            os.path.join(HD2D_DIR, "hd2d_roof_tile_roughness.png"),
            tint_rgba=(1.0, 0.96, 0.92, 1.0), normal_strength=0.92, spec_level=0.14
        ),
        "wood": _make_pbr(
            "M_Orth_Timber",
            os.path.join(HD2D_DIR, "hd2d_wood_albedo.png"),
            os.path.join(HD2D_DIR, "hd2d_wood_normal.png"),
            os.path.join(HD2D_DIR, "hd2d_wood_roughness.png"),
            tint_rgba=(0.98, 0.94, 0.88, 1.0), normal_strength=0.78, spec_level=0.14
        ),
        "wood_dark": _make_pbr(
            "M_Orth_TimberDark",
            os.path.join(HD2D_DIR, "hd2d_wood_albedo.png"),
            os.path.join(HD2D_DIR, "hd2d_wood_normal.png"),
            os.path.join(HD2D_DIR, "hd2d_wood_roughness.png"),
            tint_rgba=(0.64, 0.54, 0.44, 1.0), normal_strength=0.82, spec_level=0.14
        ),
        "stone": _make_pbr(
            "M_Orth_StoneWall",
            os.path.join(HD2D_DIR, "hd2d_stone_wall_albedo.png"),
            os.path.join(HD2D_DIR, "hd2d_stone_wall_normal.png"),
            os.path.join(HD2D_DIR, "hd2d_stone_wall_roughness.png"),
            tint_rgba=(0.98, 0.96, 0.92, 1.0), normal_strength=0.90, spec_level=0.12
        ),
        "stone_trim": _make_pbr(
            "M_Orth_StoneTrim",
            os.path.join(HD2D_DIR, "hd2d_cobble_albedo.png"),
            os.path.join(HD2D_DIR, "hd2d_cobble_normal.png"),
            os.path.join(HD2D_DIR, "hd2d_cobble_roughness.png"),
            tint_rgba=(1.0, 0.97, 0.92, 1.0), normal_strength=0.82, spec_level=0.12
        ),
        "water": _make_pbr(
            "M_Orth_FountainWater",
            os.path.join(TEX_DIR, "waterfall_water.png"),
            os.path.join(TEX_DIR, "waterfall_water_normal.png"),
            None,
            tint_rgba=(0.64, 0.96, 1.0, 1.0), normal_strength=0.45, spec_level=0.72, default_rough=0.14
        ),
        "window_glow": _make_pbr(
            "M_Orth_WindowGlow", None, None, None,
            tint_rgba=(1.0, 0.78, 0.34, 1.0), spec_level=0.50, default_rough=0.20,
            emission_rgba=(1.0, 0.68, 0.24, 1.0), emission_strength=1.8
        ),
        "rose_glass": _make_pbr(
            "M_Orth_RoseGlass", None, None, None,
            tint_rgba=(0.30, 0.82, 0.94, 1.0), spec_level=0.68, default_rough=0.16,
            emission_rgba=(0.42, 0.88, 0.98, 1.0), emission_strength=1.5
        ),
        "iron": _make_pbr(
            "M_Orth_WroughtIron", None, None, None,
            tint_rgba=(0.15, 0.16, 0.19, 1.0), metallic=0.86, default_rough=0.42
        ),
        "banner_blue": _make_pbr(
            "M_Orth_GuildBlue", None, None, None,
            tint_rgba=(0.24, 0.52, 0.80, 1.0), spec_level=0.10, default_rough=0.88
        ),
        "gold_trim": _make_pbr(
            "M_Orth_BrassGold", None, None, None,
            tint_rgba=(0.86, 0.68, 0.32, 1.0), metallic=0.78, default_rough=0.34
        ),
        "awning": _make_pbr(
            "M_Orth_AwningStripe",
            os.path.join(ORTH_DIR, "orth_awning_albedo.png"),
            os.path.join(ORTH_DIR, "orth_awning_normal.png"),
            None,
            normal_strength=0.50, spec_level=0.12, default_rough=0.88
        ),
        "foliage": _make_pbr(
            "M_Orth_Cypress",
            os.path.join(TEX_DIR, "sunlit_grass.png"),
            os.path.join(TEX_DIR, "sunlit_grass_normal.png"),
            os.path.join(TEX_DIR, "sunlit_grass_roughness.png"),
            tint_rgba=(0.36, 0.56, 0.34, 1.0), normal_strength=0.68, spec_level=0.10
        ),
        "ember": _make_pbr(
            "M_Orth_ForgeEmber", None, None, None,
            tint_rgba=(1.0, 0.42, 0.12, 1.0), spec_level=0.30, default_rough=0.35,
            emission_rgba=(1.0, 0.38, 0.08, 1.0), emission_strength=2.8
        ),
    }


TILE_BY_MAT = {
    "M_Orth_Plaster":      3.2,
    "M_Orth_RoofTile":     2.2,
    "M_Orth_Timber":       1.8,
    "M_Orth_TimberDark":   1.8,
    "M_Orth_StoneWall":    2.6,
    "M_Orth_StoneTrim":    2.2,
    "M_Orth_FountainWater":2.2,
    "M_Orth_AwningStripe": 1.6,
    "M_Orth_Cypress":      2.0,
}


def add_box(name, col, center, size, mat, rot_deg=(0, 0, 0), bevel=0.0):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]; v.co.y *= size[1]; v.co.z *= size[2]
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=1, affect='EDGES')
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh); bm.free()
    obj.location = center
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    obj.data.materials.append(mat)
    return obj


def add_cyl(name, col, center, r1, r2, depth, segs, mat, rot_deg=(0, 0, 0)):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh); bm.free()
    obj.location = center
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    obj.data.materials.append(mat)
    return obj


def add_gable_prism(name, col, center_base, width, depth, ridge_h, mat, overhang_x=0.45, overhang_y=0.45, ridge_along_x=True):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    w = (width + overhang_x * 2) * 0.5
    d = (depth + overhang_y * 2) * 0.5
    bm = bmesh.new()
    if ridge_along_x:
        verts = [
            bm.verts.new((-w, -d, 0)), bm.verts.new(( w, -d, 0)),
            bm.verts.new(( w,  d, 0)), bm.verts.new((-w,  d, 0)),
            bm.verts.new((-w,  0, ridge_h)), bm.verts.new(( w,  0, ridge_h)),
        ]
        bm.faces.new((verts[0], verts[1], verts[2], verts[3]))
        bm.faces.new((verts[0], verts[1], verts[5], verts[4]))
        bm.faces.new((verts[2], verts[3], verts[4], verts[5]))
        bm.faces.new((verts[3], verts[0], verts[4]))
        bm.faces.new((verts[1], verts[2], verts[5]))
    else:
        verts = [
            bm.verts.new((-w, -d, 0)), bm.verts.new(( w, -d, 0)),
            bm.verts.new(( w,  d, 0)), bm.verts.new((-w,  d, 0)),
            bm.verts.new(( 0, -d, ridge_h)), bm.verts.new(( 0,  d, ridge_h)),
        ]
        bm.faces.new((verts[0], verts[1], verts[2], verts[3]))
        bm.faces.new((verts[0], verts[4], verts[5], verts[3]))
        bm.faces.new((verts[1], verts[2], verts[5], verts[4]))
        bm.faces.new((verts[0], verts[1], verts[4]))
        bm.faces.new((verts[2], verts[3], verts[5]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh); bm.free()
    obj.location = center_base
    obj.data.materials.append(mat)
    return obj


def add_pitched_roof_slabs(name, col, center_base, width, depth, ridge_h, mat_roof, mat_trim,
                           overhang_x=0.50, overhang_y=0.50, thick=0.20, ridge_along_x=True):
    """Builds thick overhanging roof planes + ridge beam + gable fascia trim (true architectural craft!)."""
    w = (width + overhang_x * 2) * 0.5
    d = (depth + overhang_y * 2) * 0.5
    cx, cy, cz = center_base
    if ridge_along_x:
        slope_len = math.hypot(d, ridge_h) + 0.14
        ang = math.degrees(math.atan2(ridge_h, d))
        add_box(f"{name}_SlopeS", col, (cx, cy - d*0.5, cz + ridge_h*0.5), (w*2, slope_len, thick), mat_roof, ( ang, 0, 0), bevel=0.02)
        add_box(f"{name}_SlopeN", col, (cx, cy + d*0.5, cz + ridge_h*0.5), (w*2, slope_len, thick), mat_roof, (-ang, 0, 0), bevel=0.02)
        add_box(f"{name}_RidgeCap", col, (cx, cy, cz + ridge_h + 0.08), (w*2 + 0.16, 0.28, 0.24), mat_trim, bevel=0.03)
    else:
        slope_len = math.hypot(w, ridge_h) + 0.14
        ang = math.degrees(math.atan2(ridge_h, w))
        add_box(f"{name}_SlopeW", col, (cx - w*0.5, cy, cz + ridge_h*0.5), (slope_len, d*2, thick), mat_roof, (0, -ang, 0), bevel=0.02)
        add_box(f"{name}_SlopeE", col, (cx + w*0.5, cy, cz + ridge_h*0.5), (slope_len, d*2, thick), mat_roof, (0,  ang, 0), bevel=0.02)
        add_box(f"{name}_RidgeCap", col, (cx, cy, cz + ridge_h + 0.08), (0.28, d*2 + 0.16, 0.24), mat_trim, bevel=0.03)


def apply_world_uvs(col):
    """Applies clean world-scale face-normal UVs (roof tiles run down-slope, walls horizontal!)."""
    z_up = Vector((0.0, 0.0, 1.0))
    x_axis = Vector((1.0, 0.0, 0.0))
    for o in col.objects:
        if o.type != 'MESH' or len(o.data.polygons) == 0:
            continue
        mesh = o.data
        if not mesh.uv_layers:
            mesh.uv_layers.new(name="UVMap")
        uv_layer = mesh.uv_layers.active.data
        mw = o.matrix_world
        rw = mw.to_3x3()
        for poly in mesh.polygons:
            mname = mesh.materials[poly.material_index].name if (poly.material_index < len(mesh.materials) and mesh.materials[poly.material_index]) else ""
            tile = TILE_BY_MAT.get(mname, 2.5)
            wn = rw @ poly.normal
            wn = wn.normalized() if wn.length > 1e-6 else z_up
            az = abs(wn.z)
            if az > 0.78:
                u_dir, v_dir = Vector((1, 0, 0)), Vector((0, 1, 0))
            elif az > 0.18:
                u_dir = z_up.cross(wn)
                u_dir = u_dir.normalized() if u_dir.length > 1e-5 else x_axis
                v_dir = wn.cross(u_dir).normalized()
                if v_dir.z < 0:
                    v_dir = -v_dir; u_dir = -u_dir
            else:
                u_dir = z_up.cross(wn)
                u_dir = u_dir.normalized() if u_dir.length > 1e-5 else x_axis
                v_dir = z_up
            for li in poly.loop_indices:
                vco = mw @ mesh.vertices[mesh.loops[li].vertex_index].co
                uv_layer[li].uv = (vco.dot(u_dir) / tile, vco.dot(v_dir) / tile)


def finalize_and_export_kit_asset(asset_name, col):
    """Applies world UVs, saves editable .blend, merges via pure bmesh (context-safe!), and exports GLB."""
    apply_world_uvs(col)

    # Save editable multi-part source .blend first!
    blend_path = os.path.join(KIT_BLEND_DIR, f"{asset_name}.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)

    # Pure bmesh multi-material merge into 1 clean mesh at world origin (0,0,0) — ZERO context issues!
    objs = [o for o in col.objects if o.type == 'MESH' and len(o.data.polygons) > 0]
    merged_mesh = bpy.data.meshes.new(asset_name + "_Mesh")
    mat_list = []
    mat_to_idx = {}

    bm_all = bmesh.new()
    uv_dst = bm_all.loops.layers.uv.new("UVMap")

    for o in objs:
        src_mesh = o.data
        mw = o.matrix_world
        # Map local material slots to merged material list
        local_map = {}
        for i, m in enumerate(src_mesh.materials):
            if m is None:
                continue
            if m.name not in mat_to_idx:
                mat_to_idx[m.name] = len(mat_list)
                mat_list.append(m)
            local_map[i] = mat_to_idx[m.name]

        bm_tmp = bmesh.new()
        bm_tmp.from_mesh(src_mesh)
        bm_tmp.transform(mw)
        uv_src = bm_tmp.loops.layers.uv.active

        vert_map = {}
        for v in bm_tmp.verts:
            vert_map[v.index] = bm_all.verts.new(v.co)
        bm_all.verts.ensure_lookup_table()

        for f in bm_tmp.faces:
            try:
                nf = bm_all.faces.new([vert_map[v.index] for v in f.verts])
            except ValueError:
                continue
            nf.material_index = local_map.get(f.material_index, 0)
            nf.smooth = f.smooth
            if uv_src is not None:
                for loop_src, loop_dst in zip(f.loops, nf.loops):
                    loop_dst[uv_dst].uv = loop_src[uv_src].uv
        bm_tmp.free()

    bmesh.ops.recalc_face_normals(bm_all, faces=bm_all.faces[:])
    bm_all.to_mesh(merged_mesh)
    bm_all.free()
    for m in mat_list:
        merged_mesh.materials.append(m)

    export_col = bpy.data.collections.new("_ExportTemp")
    bpy.context.scene.collection.children.link(export_col)
    merged = bpy.data.objects.new(asset_name, merged_mesh)
    export_col.objects.link(merged)

    min_z = min((merged.matrix_world @ Vector(v)).z for v in merged.bound_box)
    tris = sum(max(1, len(p.vertices) - 2) for p in merged.data.polygons)

    # Export ONLY the 1 merged mesh cleanly using a VIEW_3D context override!
    glb_path = os.path.join(KIT_GLB_DIR, f"{asset_name}.glb")
    win = bpy.context.window or (bpy.context.window_manager.windows[0] if bpy.context.window_manager.windows else None)
    area = next((a for a in win.screen.areas if a.type == 'VIEW_3D'), None) if win else None
    region = next((r for r in area.regions if r.type == 'WINDOW'), None) if area else None
    override_kw = {"active_object": merged, "selected_objects": [merged], "selected_editable_objects": [merged]}
    if win:
        override_kw["window"] = win
    if area:
        override_kw["area"] = area
    if region:
        override_kw["region"] = region
    with bpy.context.temp_override(**override_kw):
        bpy.ops.export_scene.gltf(
            filepath=glb_path,
            export_format='GLB',
            use_selection=True,
            export_yup=True,
            export_apply=True,
            export_texcoords=True,
            export_normals=True,
            export_materials='EXPORT',
            export_animations=False,
        )

    # Clean up temp export copy so live Blender keeps all clean editable parts
    bpy.data.objects.remove(merged, do_unlink=True)
    bpy.data.meshes.remove(merged_mesh, do_unlink=True)
    bpy.data.collections.remove(export_col)
    vl_main = bpy.context.view_layer.layer_collection.children.get(asset_name)
    if vl_main:
        bpy.context.view_layer.active_layer_collection = vl_main

    return {
        "asset": asset_name,
        "blend": blend_path,
        "glb": glb_path,
        "bytes": os.path.getsize(glb_path),
        "tris": tris,
        "mats": len(mat_list),
        "min_z": round(min_z, 4),
    }
