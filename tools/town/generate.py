"""Blender 5.3 batch entry point. Keep source .blend files outside Godot import."""
import json
import sys
from pathlib import Path

import bpy
import bmesh

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "generated/town"
QA = OUT / ".source"
sys.path[:0] = [str(ROOT / p) for p in ("tools/town", "tools", "assets/blender/beauty_corner")]
import gate
import layout
import poisson
import qa_blender_assets as qa
import build_octopath_beauty_corner as kit
import build_tavern_interior as interior


def build(b):
    name = b["id"]
    col = kit.reset_scene(name)
    m = kit.create_octopath_palette()
    w, d, ridge = b["width"], b["depth"], b["ridge"]
    front = -d/2
    upper = w + .48
    kind = b["kind"]

    def box(key, pos, size, mat, fit=False):
        kit.add_box(col, key, pos, size, m[mat], uv_mode="fit_front" if fit else "world")

    box("Hall", (0, 0, 1.5), (w, d, 3), "stone_dark" if kind == "blacksmith" else "stone")
    box("Jetty", (0, 0, 3.12), (upper, d+.48, .24), "wood_dark")
    box("Upper", (0, 0, 4.64), (upper, d+.48, 2.8), "plaster")
    for side in (-1, 1):
        for i in range(2):
            length = d/2+.24
            interior.add_timber_bay(col, m, f"Side{side}_{i}", side*(upper/2+.06),
                                    (i-1)*length, i*length, 3.24, 6.04)
        kit.add_octopath_window(col, m, f"Side{side}", (side*w/2, 0, 1.58),
                                side*90, shutters=True, flowerbox=False)
        for i in range(4):
            x = upper*(i/3-.5)
            box(f"Post{i}_{side}", (x, side*(d/2+.30), 4.64), (.15, .12, 2.8), "wood_dark")
        box(f"Plate{side}", (0, side*(d/2+.30), 5.93), (upper, .14, .22), "wood_dark")
        box(f"Jamb{side}", (side*.8, front-.08, 1.16), (.18, .16, 2.32), "wood_dark")
        kit.add_octopath_window(col, m, f"Ground{side}", (side*w*.32, front, 1.72),
                                w=1.22 if kind == "shop" else 1.04, shutters=kind != "blacksmith",
                                flowerbox=False)
    for i in (-1, 0, 1):
        kit.add_octopath_window(col, m, f"Upper{i}", (i*upper/3, front-.24, 4.58),
                                shutters=kind != "blacksmith", flowerbox=False)
    box("Door", (0, front-.055, 1.15), (1.42, .11, 2.30), "tavern_door", True)
    box("Lintel", (0, front-.08, 2.54), (1.92, .16, .44), "wood_dark")
    for key in b["decor"]:
        x, z, offset = b["sockets"][key]
        pos = (x, front-offset, z)
        if key == "barrel":
            interior.add_oak_barrel(col, m, key, pos)
        elif key == "lamp":
            kit.add_wall_lantern(col, m, key, pos)
        elif key == "flowers":
            box(key, pos, (1.18, .28, .42), "flowerbox", True)
        elif key == "sign":
            box(key, pos, (.84, .08, .62), "tavern_sign", True)
    if kind == "shop":
        # Shingled canopies sit on the front wall, clear of the central approach.
        for side in (-1, 1):
            kit.add_box(col, "Awning", (side*w*.32, front-.51, 2.66),
                        (2.36, 1.04, .1), m["roof"], (18, 0, 0))
    kit.add_gable_wall_infill(col, "Gable", (0, 0, 6.04), upper, d+.48, ridge-.16, m["plaster"])
    kit.add_swayed_pitched_roof(col, "Roof", (0, 0, 6.04), upper, d+.48, ridge, m["roof"], m["wood_dark"])
    for i in range(b["dormers"]):
        kit.add_dormer(col, m, (2*i-b["dormers"]+1)*w*.22, -.36*(d+.48), 6.04+ridge*.345+.32)
    if kind in ("blacksmith", "tavern"):
        for i in range(2 if kind == "blacksmith" else 1):
            x = w*.35-i*.96
            box("Flue", (x, .85, 6.04+ridge*.64), (.74, .75, ridge*1.12), "stone_dark")
            box("Cap", (x, .85, 6.16+ridge*1.20), (.92, .94, .24), "stone")
    parts = []
    for obj in col.objects:
        mesh = obj.data
        tag = mesh.attributes.new("part", "INT", "FACE")
        for face in mesh.polygons:
            tag.data[face.index].value = len(parts)
        parts.append(obj.name.split(".")[0])
        if obj.get("uv_mode") == "fit_front":
            # Preserve the texel aspect on thin returns and narrow shutters.
            aspect = qa._mat_image_aspect(mesh.materials[0])
            for face in mesh.polygons:
                coords = [mesh.vertices[i].co for i in face.vertices]
                lengths = [max(p[i] for p in coords)-min(p[i] for p in coords) for i in range(3)]
                u, v = [side for side in lengths if side > 1e-6]
                ratio = u / (v * aspect)
                for index in face.loop_indices:
                    uv = mesh.uv_layers.active.data[index].uv
                    uv.x = .5 + (uv.x-.5)*min(1, ratio)
                    uv.y = .5 + (uv.y-.5)*min(1, 1/ratio)
    merged = kit.apply_world_uvs_and_bake_ao(col)
    merged.name = name
    report = qa.analyze_mesh_object(merged)
    bm = bmesh.new()
    bm.from_mesh(merged.data)
    layer = bm.faces.layers.int["part"]
    islands = qa._split_bmesh_islands(bm)
    report["parts"] = [parts[island[0][layer]] for island in islands]
    report["inconsistent_edges"] = sum(e.is_manifold and not e.is_contiguous for e in bm.edges)
    report["inverted"] = []
    for part, faces in zip(report["parts"], islands):
        # Signed volume is meaningful only on a closed shell.
        if all(e.is_manifold for f in faces for e in f.edges):
            volume = sum(f.calc_center_median().dot(f.normal) * f.calc_area() for f in faces) / 3
            if volume <= 0:
                report["inverted"].append(part)
    x0, z0, x1, z1 = b["footprint"]
    report["outside_lot"] = sum(not (x0 <= b["x"] + v.co.x <= x1 and
                                      z0 <= -d/2 - v.co.y <= z1) for v in bm.verts)
    bm.free()
    (QA / f"{name}.json").write_text(json.dumps(report, indent=2))
    print(name, {k:len(v) if isinstance(v,list) else v for k,v in report.items()}, flush=True)
    gate.check(report)
    kit.export_glb(merged, name)
    # Share the original textures across all five facades in Godot.
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.gltf"),
                              export_format="GLTF_SEPARATE", export_keep_originals=True,
                              use_selection=True, export_vertex_color="ACTIVE", export_animations=False)
    qa.render_bright_4view_sheet(str(QA / f"{name}.png"), cpu=True)


if __name__ == "__main__":
    config = json.loads(Path(sys.argv[sys.argv.index("--")+1]).read_text())
    zones = layout.plan(config)
    QA.mkdir(parents=True, exist_ok=True)
    kit.BLEND_OUT, kit.GLB_OUT = str(QA), str(QA)
    points = poisson.sample(config, zones, QA / "scatter.blend")
    config["scatter"] = layout.scatter(config, zones, points)
    print("Poisson", len(points), len(config["scatter"]), flush=True)
    for building in config["buildings"]:
        build(building)
        (OUT / (building["id"] + "_inside.tscn")).write_text(layout.interior_scene(building))
    (OUT / "layout.json").write_text(json.dumps(config, indent=2, ensure_ascii=False))
