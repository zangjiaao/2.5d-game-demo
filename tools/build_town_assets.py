"""Build the M2 exterior library with Blender -b -P tools/build_town_assets.py."""
import json
import sys
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/models/town_kit"
DATA = ROOT / "data/town"
sys.path[:0] = [str(ROOT / "assets/blender/beauty_corner"), str(ROOT / "tools")]
import build_octopath_beauty_corner as kit
import build_tavern_interior as interior
import qa_blender_assets as qa
sys.path.insert(0, str(ROOT / "assets/blender/kits"))
import town_foliage
import town_props


class Module:
    def __init__(self, key, label, group):
        self.key = key
        self.col = bpy.data.collections.new(key)
        bpy.context.scene.collection.children.link(self.col)
        self.info = dict(label=label, group=group, sockets={},
                         scene=f"res://assets/models/town_kit/{key}.gltf")

    def box(self, mat, pos, size, rot=(0, 0, 0), fit=False):
        kit.add_box(self.col, mat, pos, size, M[mat], rot,
                    uv_mode="fit_front" if fit else "world")

    def drum(self, mat, pos, r, top, height, rot=(0, 0, 0), sides=10):
        kit.add_cyl(self.col, mat, pos, r, top, height, sides, M[mat], rot)

    def building(self, plot, floors, pitch, dormers=()):
        w, d = plot["width"] - 1.12, plot["depth"] - 1.5
        h = floors * 2.75
        front = -d / 2
        self.info.update(plot=plot["id"], sockets={
            "Door": [0, 0, -front + .14], "Lamp": [.93, 1.96, -front + .1],
            "Crate": [-w/2 + .48, 0, -front + .39]})
        self.box("stone_dark", (0, 0, .18), (w+.18, d+.18, .36))
        for level in range(floors):
            z = level * 2.75
            wall = "stone" if level == 0 and self.key in ("guild", "forge") else "plaster"
            self.box(wall, (0, 0, z+1.38), (w, d, 2.74))
            self.box("wood_dark", (0, 0, z+2.65), (w+.28, d+.29, .2))
            for side in (-1, 1):
                interior.add_timber_bay(self.col, M, "Frame", side*w/2,
                                        front, -front, z+.21, z+2.59, add_mid_rail=False)
                for x in (.77, w/2-.06):
                    self.box("wood_dark", (side*x, front, z+1.38), (.15, .17, 2.6))
                self.box("wood_dark", (side*(w/2-.05), -front, z+1.38), (.16, .17, 2.6))
                kit.add_octopath_window(self.col, M, "Rear", (side*w/4, -front, z+1.47),
                                        rot_z_deg=180, w=.86, h=1.1, shutters=False, flowerbox=False)
                kit.add_octopath_window(self.col, M, "Bay", (side*(w/4+.35), front, z+1.47),
                                        w=min(1, w/2-1.4), h=1.09, shutters=w>5.65,
                                        flowerbox=level > 0)
            if level:
                kit.add_octopath_window(self.col, M, "Upper", (0, front, z+1.47),
                                        w=.85, h=1.15, shutters=False, flowerbox=False)
        self.box("tavern_door", (0, front-.085, 1.13), (1.38, .13, 2.26), fit=True)
        self.box("wood_dark", (0, front-.08, 2.34), (1.7, .23, .16))
        kit.add_gable_wall_infill(self.col, "Gable", (0, 0, h), w, d, pitch-.14, M["plaster"])
        kit.add_swayed_pitched_roof(self.col, "Tiles", (0, 0, h), w, d, pitch,
                                    M["roof"], M["wood_dark"], .32, .33, .18, .12, .10)
        for x in dormers:
            kit.add_dormer(self.col, M, x, front+.76, h+.89)
        if self.key in ("inn", "forge", "ridge_home"):
            for x in ([-2.6, -1.65] if self.key == "forge" else [w/2-.67]):
                self.box("stone", (x, .35, h+pitch/2), (.68, .7, pitch+1))
                self.box("stone_dark", (x, .35, h+pitch+.55), (.83, .85, .2))
                self.drum("roof", (x, .35, h+pitch+.8), .24, .19, .36)
        if self.key == "guild":
            self.drum("stone", (0, 0, h+1.42), .94, .84, 2.88, sides=8)
            self.drum("wood_dark", (0, 0, h+2.86), 1, 1, .22, sides=8)
            self.drum("roof", (0, 0, h+3.93), 1.15, .07, 2, sides=8)
            self.drum("iron", (0, 0, h+5), .065, .025, .6)
        if self.key == "inn":
            self.box("wood_dark", (0, front-.08, 3.04), (1.28, .18, .88))
            self.box("tavern_sign", (0, front-.19, 3.03), (1.15, .1, .81), fit=True)
        if self.key == "market":
            for i in range(13):
                self.box("roof" if i%2 else "plaster", ((i-6)*.49, front-.32, 2.35),
                         (.49, .81, .085), (21, 0, 0))

    def facility(self):
        if self.key == "hoist":
            for x in (-.45, .45):
                self.box("wood_dark", (x, 0, .47), (.15, .39, .94))
                self.box("iron", (x, 0, .1), (.21, .51, .2))
            self.drum("wood", (0, 0, .7), .21, .21, 1.18, (0, 90, 0))
            for x in (-.32, .32):
                self.drum("iron", (x, 0, .7), .3, .3, .07, (0, 90, 0))
            self.box("iron", (.61, 0, .87), (.08, .08, .42))
            self.drum("wood", (.68, 0, 1.04), .055, .055, .13, (0, 90, 0))
            return
        watch = self.key == "watch"
        x, y = (1.09, .74) if watch else (.8, .41)
        for a in (-x, x):
            for b in (-y, y):
                self.box("stone", (a, b, .19), (.34, .34, .38))
                self.box("wood_dark", (a, b, 1.43), (.18, .18, 2.47))
        self.box("wood", (0, y, .68), (2*x, .14, 1.23))
        self.box("wood_dark", (0, 0, 2.59), (2*x+.3, 2*y+.3, .18))
        kit.add_swayed_pitched_roof(self.col, "Shelter", (0, 0, 2.63), 2*x, 2*y, .85,
                                    M["roof"], M["wood_dark"], .22, .21, .12, .06, .05)
        if watch:
            self.scope()
        else:
            self.box("wood", (0, -y, .47), (2*x, .16, .94))
            self.box("wood_dark", (0, -y, .98), (2*x+.19, .47, .11))

    def scope(self):
        self.drum("stone_dark", (0, 0, .12), .32, .23, .24)
        self.drum("wood", (0, 0, .74), .11, .09, 1.06)
        self.drum("iron", (0, 0, 1.37), .23, .09, 1.12, (0, 74, 0))
        self.drum("wood", (-.5, 0, 1.23), .26, .26, .1, (0, 74, 0))

    def export(self, index):
        for obj in self.col.objects:
            if obj.get("uv_mode") == "fit_front":
                mesh = obj.data
                aspect = qa._mat_image_aspect(mesh.materials[0])
                for face in mesh.polygons:
                    points = [mesh.vertices[i].co for i in face.vertices]
                    spans = [max(c)-min(c) for c in zip(*points)]
                    u, v = [s for s in spans if s > 1e-6]
                    ratio = u / (v * aspect)
                    for i in face.loop_indices:
                        uv = mesh.uv_layers.active.data[i].uv
                        uv.x = .5 + (uv.x-.5)*min(1, ratio)
                        uv.y = .5 + (uv.y-.5)*min(1, 1/ratio)
        obj = kit.apply_world_uvs_and_bake_ao(self.col)
        obj.name = self.key
        mesh = obj.data
        # Use face-local distances on slopes and tapered sides.
        for face in mesh.polygons:
            mat = mesh.materials[face.material_index]
            n = face.normal
            if mat != M["shutter"] and max(map(abs, n)) < .99999:
                u = Vector((0, 0, 1)).cross(n).normalized()
                v = n.cross(u)
                for i in face.loop_indices:
                    p = mesh.vertices[mesh.loops[i].vertex_index].co
                    mesh.uv_layers.active.data[i].uv = (p.dot(u)/3.2, p.dot(v)/3.2)
            if mat == M["roof"] and self.key in ("guild", "ridge_home", "watch"):
                for i in face.loop_indices:
                    color = mesh.color_attributes.active_color.data[i]
                    r, g, b, a = color.color
                    color.color = (r*.21, g*.66, b, a)
        self.write_model(obj, index)

    def measure(self, obj):
        bpy.context.view_layer.update()
        xs, ys, zs = zip(*obj.bound_box)
        self.info["bounds"] = [round(i, 5) for i in (min(xs), -max(ys), max(xs), -min(ys), max(zs))]

    def write_model(self, obj, index):
        self.measure(obj)
        bpy.ops.export_scene.gltf(filepath=str(OUT / (self.key+".gltf")), export_format="GLTF_SEPARATE",
                                  export_keep_originals=True, use_selection=True,
                                  export_vertex_color="ACTIVE", export_animations=False)
        obj.location = (index%4*11, index//4*9, 0)


bpy.ops.wm.read_factory_settings(use_empty=True)
OUT.mkdir(parents=True, exist_ok=True)
M = kit.create_octopath_palette()

plots = {p["id"]: p for p in json.loads((DATA/"terrace_plan.json").read_text())["plots"]}
modules = {}
for key, spec in dict(inn=(2, 2.18, [0]), haven=(2, 2.6, [-2, 2]), guild=(2, 1.65),
                      forge=(1, 1.7), market=(1, 1.5), home=(1, 2, [0]),
                      ridge_home=(2, 1.62), cottage=(1, 1.45)).items():
    plot = plots["home" if key == "cottage" else key]
    item = Module(key, {"ridge_home":"高台民居", "cottage":"矮檐民居"}.get(key, plot["label"]), "建筑")
    item.building(plot, *spec)
    modules[key] = item

for key, label in dict(inspection="检查站", watch="观测站", hoist="绞盘", scope="测距镜",
                       barrel="橡木桶", crate="货箱", lamp="街灯", bench="长凳",
                       rock="碎岩").items():
    group = "探窟设施" if key in ("inspection","watch","hoist","scope") else (
        "自然" if key == "rock" else "街具")
    item = Module(key, label, group)
    if key in plots:
        item.info.update(plot=key, sockets={"Operate":[0, 0, plots[key]["depth"]/2]})
        item.facility()
    elif key == "scope":
        item.scope()
    elif key == "barrel":
        interior.add_oak_barrel(item.col, M, key, (0, 0, -.01))
    elif key == "crate":
        item.box("wood", (0, 0, .34), (.65, .61, .68))
        for z in (.05, .63):
            item.box("wood_dark", (0, 0, z), (.73, .69, .1))
        item.box("wood_dark", (0, -.32, .34), (.1, .05, .84), (0, 45, 0))
    elif key == "lamp":
        item.drum("stone", (0, 0, .23), .26, .19, .46)
        item.drum("wood_dark", (0, 0, 1.54), .12, .09, 2.28)
        kit.add_wall_lantern(item.col, M, key, (0, -.05, 2.23))
    elif key == "bench":
        for x in (-.66,.66):
            item.box("wood_dark", (x, 0, .23), (.17, .4, .46))
        for y in (-.14,.14):
            item.box("wood", (0, y, .5), (1.85, .26, .1))
    elif key == "rock":
        for x, y, s in [(-.39, .1, .48), (.28,.1,.56), (0,-.32,.33)]:
            item.drum("cliff", (x,y,s*.5), s, s*.57, s, sides=7)
    modules[key] = item

for index, item in enumerate(modules.values()):
    item.export(index)

plants = town_foliage.Plant()
for key, label in town_foliage.LABELS.items():
    item = Module(key, label, "自然")
    item.info["vegetation"] = True
    item.write_model(plants.build(item), len(modules))
    modules[key] = item

# Reference the existing Hero GLBs in place, measuring their local Godot XZ bounds.
for species, label in (("Oak","原版橡树"), ("Pine","原版松树")):
    path = ROOT / f"assets/models/kits/shared/SM_Hero_{species}Tree.glb"
    key = "hero_"+species.lower()
    item = Module(key, label, "自然")
    item.info.update(scene="res://"+path.relative_to(ROOT).as_posix(), vegetation=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    obj = bpy.context.selected_objects[0]
    for collection in list(obj.users_collection):
        collection.objects.unlink(obj)
    item.col.objects.link(obj)
    obj.name = key
    item.measure(obj)
    index = len(modules)
    obj.location = (index%4*11, index//4*9, 0)
    modules[key] = item

for key, label in {**town_props.LIFE, **town_props.GEAR}.items():
    equipment = key in town_props.GEAR
    item = Module(key, label, "探窟装备" if equipment else "生活装饰")
    town_props.build(item)
    item.export(len(modules))
    if equipment or key == "stall":
        item.info["sockets"]["Operate"] = [0, 0, round(item.info["bounds"][3]+.6, 5)]
    modules[key] = item

(DATA/"catalog.json").write_text(json.dumps({k:v.info for k,v in modules.items()}, indent=2, ensure_ascii=False)+"\n")
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/"assets/blender/TownAssets.blend"), compress=True)

# Reimport the actual deliverables for the same four-view QA as the source.
if "--roundtrip" in sys.argv:
    path = Path(sys.argv[sys.argv.index("--roundtrip")+1]).resolve()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for index, key in enumerate(modules):
        bpy.ops.import_scene.gltf(filepath=str(ROOT / modules[key].info["scene"][6:]))
        obj = bpy.context.selected_objects[0]
        obj.name = key
        obj.location = (index%4*11, index//4*9, 0)
    bpy.ops.wm.save_as_mainfile(filepath=str(path), compress=True)
