"""Build TRUE Octopath Traveler HD-2D Pixel-Art Foliage & Vegetation 3D Kits (ZERO cone trees!).

Every vegetation asset uses:
  - Crisp TapNow Tap Nano 3 pixel-art RGBA cutouts (Nearest / Closest filtering, Alpha Clip)
  - Real 3D wooden trunk base for trees + crossed/angled multi-plane volumetric foliage cards
  - Outward spherical/upward normals so golden sunlight wraps softly across the entire pixel crown!
  - Reusable across Map 1 Orth, Map 2 Forest, Map 3 Layer 1, and Map 4 Layer 2!
"""

import bpy, bmesh, math, os, sys, json
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _kit_lib import reset_kit_scene, create_orth_palette, add_cyl

FOLIAGE_TEX_DIR  = "/Volumes/T3/Games/demo/2.5d-game-demo/assets/textures/hd2d_foliage"
SHARED_BLEND_DIR = "/Volumes/T3/Games/demo/2.5d-game-demo/assets/blender/kits/shared"
SHARED_GLB_DIR   = "/Volumes/T3/Games/demo/2.5d-game-demo/assets/models/kits/shared"
os.makedirs(SHARED_BLEND_DIR, exist_ok=True)
os.makedirs(SHARED_GLB_DIR, exist_ok=True)


def make_pixel_card_mat(name: str, tex_file: str, roughness: float = 0.92):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = False
    nt = mat.node_tree
    nt.nodes.clear()
    out_n = nt.nodes.new("ShaderNodeOutputMaterial"); out_n.location = (420, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled"); bsdf.location = (120, 0)
    nt.links.new(bsdf.outputs["BSDF"], out_n.inputs["Surface"])
    bsdf.inputs["Roughness"].default_value = roughness
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.08
    if "Alpha" in bsdf.inputs:
        pass

    t_img = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(os.path.join(FOLIAGE_TEX_DIR, tex_file), check_existing=False)
    img.colorspace_settings.name = 'sRGB'
    t_img.image = img
    t_img.interpolation = 'Closest'
    t_img.extension = 'CLIP'
    t_img.location = (-360, 120)

    # Hard alpha clip threshold in node tree so Blender EEVEE & glTF both export MASK alphaMode!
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


def add_foliage_card(col, name, center, width, height, rot_deg, mat, bend=0.0, card_phase=0.5, is_hanging=False):
    """Add a 4x4 subdivided pixel foliage card with baked hierarchical RGB wind vertex colors!
      - R: overall bend weight (0 at anchor, 1 at free tip)
      - G: outer leaf-tip high-frequency flutter weight (0 at center trunk axis, 1 at outer leaf edges)
      - B: per-card phase offset (organic desync across crossed cards)
      - A: 1.0 (marks vertex as foliage leaf vs wood trunk)
    """
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    col_layer = bm.loops.layers.color.new("Col")

    # 4x4 subdivided grid -> smooth curved wind bend + organic edge flutter with only 32 tris per card!
    divs = 4
    hw, hh = width * 0.5, height * 0.5
    grid = []
    for iy in range(divs + 1):
        v_uv = iy / divs
        row = []
        z = -hh + v_uv * height
        for ix in range(divs + 1):
            u_uv = ix / divs
            x = -hw + u_uv * width
            # Gentle outward bow in center for lush 3D crown volume
            y = bend * (1.0 - abs(u_uv - 0.5) * 2.0) * (1.0 - abs(v_uv - 0.5) * 1.4)
            # Hierarchical wind weights:
            # - Standing trees/bushes anchor at bottom (v_uv=0), sway most at top (v_uv=1)
            # - Hanging ivy anchors at top ledge (v_uv=1), sways most at hanging tips (v_uv=0)
            h_t = (1.0 - v_uv) if is_hanging else v_uv
            r_weight = min(1.0, max(0.0, (h_t ** 1.35)))
            edge_dist = abs(u_uv - 0.5) * 2.0
            g_flutter = min(1.0, max(0.0, (0.28 + 0.72 * edge_dist) * (0.15 + 0.85 * h_t)))
            b_phase = (card_phase + 0.08 * u_uv + 0.05 * v_uv) % 1.0
            row.append((bm.verts.new((x, y, z)), u_uv, v_uv, (r_weight, g_flutter, b_phase, 1.0)))
        grid.append(row)

    for iy in range(divs):
        for ix in range(divs):
            v00, u00, w00, c00 = grid[iy][ix]
            v10, u10, w10, c10 = grid[iy][ix + 1]
            v11, u11, w11, c11 = grid[iy + 1][ix + 1]
            v01, u01, w01, c01 = grid[iy + 1][ix]
            f = bm.faces.new((v00, v10, v11, v01))
            f.smooth = True
            for loop, (u, v), col_v in zip(f.loops, ((u00, w00), (u10, w10), (u11, w11), (u01, w01)), (c00, c10, c11, c01)):
                loop[uv_layer].uv = (u, v)
                loop[col_layer] = col_v

    bm.to_mesh(mesh); bm.free()
    obj.location = center
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    obj.data.materials.append(mat)
    return obj


def bake_trunk_wind_colors(trunk_obj, total_tree_h: float):
    """Give 3D wooden trunk subtle synchronized base-anchored wind flex (R=0 at ground -> ~0.30 at top, G=0, A=0)."""
    mesh = trunk_obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv = bm.loops.layers.uv.active or bm.loops.layers.uv.new("UVMap")
    col_layer = bm.loops.layers.color.active or bm.loops.layers.color.new("Col")
    mw = trunk_obj.matrix_world
    for f in bm.faces:
        for l in f.loops:
            wco = mw @ l.vert.co
            l[uv].uv = (l.vert.co.x + l.vert.co.y, l.vert.co.z)
            h_t = max(0.0, min(1.0, wco.z / max(0.5, total_tree_h)))
            r_w = (h_t ** 1.45) * 0.55
            l[col_layer] = (r_w, 0.0, 0.25, 0.0)
    bm.to_mesh(mesh)
    bm.free()


def export_foliage_kit(name, col, crown_center_z=2.4):
    """Join all foliage cards + trunk into 1 clean mesh with soft spherical outward lighting normals & export GLB."""
    bpath = os.path.join(SHARED_BLEND_DIR, f"{name}.blend")
    gpath = os.path.join(SHARED_GLB_DIR, f"{name}.glb")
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

    # Apply soft upward-biased spherical normals so crossed foliage cards receive lush Octopath wrap lighting!
    mesh = merged.data
    center = Vector((0.0, 0.0, crown_center_z))
    n_loops = len(mesh.loops)
    custom_normals = []
    for loop in mesh.loops:
        vco = mesh.vertices[loop.vertex_index].co
        d = vco - center
        d.z = max(d.z * 0.75 + 0.55, 0.15)
        n = d.normalized() if d.length > 1e-4 else Vector((0, 0, 1))
        custom_normals.append(n)
    mesh.normals_split_custom_set(custom_normals)

    bb = [merged.matrix_world @ Vector(v) for v in merged.bound_box]
    dims = (
        round(max(p.x for p in bb) - min(p.x for p in bb), 2),
        round(max(p.y for p in bb) - min(p.y for p in bb), 2),
        round(max(p.z for p in bb) - min(p.z for p in bb), 2),
    )
    min_z = round(min(p.z for p in bb), 4)
    tris = sum(max(1, len(p.vertices) - 2) for p in mesh.polygons)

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
    return {"asset": name, "tris": tris, "dims_m": dims, "min_z": min_z, "glb": gpath}


def build_cypress_hd2d():
    col, _ = reset_kit_scene("SM_Shared_Cypress")
    M = create_orth_palette()
    fmat = make_pixel_card_mat("M_HD2D_CypressCard", "foliage_cypress.png")
    trunk = add_cyl("Trunk", col, (0, 0, 0.75), 0.24, 0.12, 1.50, 8, M["wood_dark"])
    bake_trunk_wind_colors(trunk, 5.2)
    for i, (ang, ph) in enumerate(((0, 0.15), (60, 0.52), (120, 0.84))):
        add_foliage_card(col, f"CypressCard_{i}", (0, 0, 2.85), 3.25, 4.75, (0, 0, ang), fmat, bend=0.18, card_phase=ph)
    return export_foliage_kit("SM_Shared_Cypress", col, crown_center_z=2.2)


def build_pine_hd2d():
    col, _ = reset_kit_scene("SM_Shared_PineTree")
    M = create_orth_palette()
    fmat = make_pixel_card_mat("M_HD2D_PineCard", "foliage_pine.png")
    trunk = add_cyl("Trunk", col, (0, 0, 0.85), 0.28, 0.14, 1.70, 8, M["wood_dark"])
    bake_trunk_wind_colors(trunk, 5.6)
    for i, (ang, ph) in enumerate(((10, 0.18), (70, 0.54), (130, 0.87))):
        add_foliage_card(col, f"PineCard_{i}", (0, 0, 3.10), 4.10, 5.10, (0, 0, ang), fmat, bend=0.22, card_phase=ph)
    return export_foliage_kit("SM_Shared_PineTree", col, crown_center_z=2.4)


def build_broadleaf_hd2d():
    col, _ = reset_kit_scene("SM_Shared_BroadleafTree")
    M = create_orth_palette()
    fmat = make_pixel_card_mat("M_HD2D_BroadleafCard", "foliage_broadleaf.png")
    trunk = add_cyl("Trunk", col, (0, 0, 0.95), 0.34, 0.20, 1.90, 8, M["wood_dark"])
    bake_trunk_wind_colors(trunk, 4.8)
    for i, (ang, ph) in enumerate(((0, 0.12), (60, 0.48), (120, 0.82))):
        add_foliage_card(col, f"LeafCard_{i}", (0, 0, 2.95), 4.35, 3.65, (0, 0, ang), fmat, bend=0.28, card_phase=ph)
    return export_foliage_kit("SM_Shared_BroadleafTree", col, crown_center_z=2.5)


def build_flowerbush_hd2d():
    col, _ = reset_kit_scene("SM_Shared_FlowerBush")
    fmat = make_pixel_card_mat("M_HD2D_FlowerBushCard", "foliage_flowerbush.png")
    for i, (ang, ph) in enumerate(((0, 0.10), (60, 0.44), (120, 0.78))):
        add_foliage_card(col, f"BushCard_{i}", (0, 0, 0.72), 1.85, 1.44, (0, 0, ang), fmat, bend=0.14, card_phase=ph)
    return export_foliage_kit("SM_Shared_FlowerBush", col, crown_center_z=0.55)


def build_hanging_ivy_hd2d():
    col, _ = reset_kit_scene("SM_Shared_HangingIvy")
    fmat = make_pixel_card_mat("M_HD2D_IvyCard", "foliage_ivy_long.png")
    add_foliage_card(col, "IvyFront", (0, -0.06, -1.25), 2.35, 2.50, (0, 0, 0), fmat, bend=-0.10, card_phase=0.22, is_hanging=True)
    add_foliage_card(col, "IvyDepth", (0.15, -0.16, -1.15), 1.85, 2.20, (0, 0, 6), fmat, bend=-0.08, card_phase=0.68, is_hanging=True)
    return export_foliage_kit("SM_Shared_HangingIvy", col, crown_center_z=-1.0)


def build_balcony_ivy_hd2d():
    col, _ = reset_kit_scene("SM_Shared_BalconyIvy")
    fmat = make_pixel_card_mat("M_HD2D_BalconyIvyCard", "foliage_ivy_flowers.png")
    add_foliage_card(col, "BalcIvyFront", (0, -0.05, -0.95), 2.10, 1.90, (0, 0, 0), fmat, bend=-0.08, card_phase=0.35, is_hanging=True)
    return export_foliage_kit("SM_Shared_BalconyIvy", col, crown_center_z=-0.8)


def build_fern_rock_hd2d():
    col, _ = reset_kit_scene("SM_Shared_FernRock")
    fmat = make_pixel_card_mat("M_HD2D_FernRockCard", "foliage_fern_rock.png")
    for i, (ang, ph) in enumerate(((0, 0.25), (72, 0.72))):
        add_foliage_card(col, f"FernCard_{i}", (0, 0, 0.72), 1.95, 1.45, (0, 0, ang), fmat, bend=0.12, card_phase=ph)
    return export_foliage_kit("SM_Shared_FernRock", col, crown_center_z=0.55)


def build_wall_grass_hd2d():
    col, _ = reset_kit_scene("SM_Shared_WallGrass")
    fmat = make_pixel_card_mat("M_HD2D_WallGrassCard", "foliage_wall_grass.png")
    add_foliage_card(col, "WallGrassCard", (0, 0, 0.56), 2.15, 1.12, (0, 0, 0), fmat, bend=-0.06, card_phase=0.45)
    return export_foliage_kit("SM_Shared_WallGrass", col, crown_center_z=0.45)


if __name__ == "__main__":
    summary = [
        build_cypress_hd2d(),
        build_pine_hd2d(),
        build_broadleaf_hd2d(),
        build_flowerbush_hd2d(),
        build_hanging_ivy_hd2d(),
        build_balcony_ivy_hd2d(),
        build_fern_rock_hd2d(),
        build_wall_grass_hd2d(),
    ]
    print("HD2D_FOLIAGE_DONE:", json.dumps(summary, indent=2))
