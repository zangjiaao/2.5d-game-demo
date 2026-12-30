"""Generate a mesh per crossing from the same endpoints as Godot. Run in Blender 5.3."""
import json
import math
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
PLAN = json.loads((ROOT / "data/town/terrace_plan.json").read_text())
UP = Vector((0, 0, 1))


def material(name, base):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = nodes.get("Principled BSDF")
    image = nodes.new("ShaderNodeTexImage")
    image.image = bpy.data.images.load(str(ROOT / "assets/textures" / (base + "_albedo.png")), check_existing=True)
    image.image.pack()
    image.interpolation = "Closest"
    mat.node_tree.links.new(image.outputs[0], shader.inputs["Base Color"])
    shader.inputs["Roughness"].default_value = 0.92
    return mat


def world(xyz):
    return Vector((xyz[0], -xyz[2], xyz[1]))


class Crossing:
    def __init__(self, spec):
        self.low = world(spec["low"])
        delta = world(spec["high"]) - self.low
        self.rise = delta.z
        delta.z = 0
        self.run = delta.length
        self.axis = delta.normalized()
        self.side = UP.cross(self.axis)
        self.half = PLAN["crossing_width"] / 2
        self.verts, self.faces, self.indices = [], [], []

    def profile(self, contour, center, width, mat):
        """Extrude a longitudinal section across the deck."""
        n = len(contour)
        start = len(self.verts)
        for offset in (center-width/2, center+width/2):
            for x, z in contour:
                self.verts.append(self.low + self.axis*x + self.side*offset + UP*z)
        faces = [list(range(n)), list(reversed(range(n, 2*n)))]
        for i in range(n):
            j = (i+1) % n
            faces.append([i, j, j+n, i+n])
        self.faces.extend([[start+v for v in f] for f in faces])
        self.indices.extend([mat]*len(faces))

    def grade(self, x):
        return x * self.rise / self.run

    def beam(self, a, b, lateral, width, y, height, mat):
        z, end = self.grade(a)+y, self.grade(b)+y
        self.profile([(a,z),(b,end),(b,end+height),(a,z+height)], lateral, width, mat)

    def railing(self, lateral):
        count = math.ceil(self.run/1.45)
        posts = [0.08 + i*(self.run-0.16)/count for i in range(count+1)]
        for x in posts:
            self.beam(x-.08, x+.08, lateral, .16, .10, .84, 2)
            self.beam(x-.08, x+.08, lateral, .19, .94, .075, 3)
        for a,b in zip(posts, posts[1:]):
            for height in (.39, .79):
                self.beam(a+.08, b-.08, lateral, .09, height, .09, 2)

    def stairs(self, timber):
        n = math.ceil(self.rise/.18)
        for i in range(n):
            a, b = i*self.run/n, (i+1)*self.run/n
            top = self.grade((a+b)/2)+.015
            if timber:
                self.profile([(a,self.grade(a)-.14), (b-.008,self.grade(b-.008)-.14),
                              (b-.008,top), (a,top)], 0, 2*self.half-.36, 2)
            else:
                self.profile([(a,-.03),(b,-.03),(b,top-.05),(a,top-.05)], 0, 2*self.half-.36, 0)
                self.profile([(a,top-.05),(b,top-.05),(b,top),(a,top)], 0, 2*self.half-.36, 1)
        for sign in (-1,1):
            edge = sign*(self.half-.09)
            if timber:
                self.beam(0,self.run,sign*(self.half-.2),.25,-.34,.2,2)
                for i in range(1,math.ceil(self.run/1.5)):
                    x = i*self.run/math.ceil(self.run/1.5)
                    self.profile([(x-.1,0),(x+.1,0),(x+.1,self.grade(x+.1)-.34),
                                  (x-.1,self.grade(x-.1)-.34)],sign*(self.half-.2),.2,2)
            else:
                self.profile([(0,-.03),(self.run,-.03),(self.run,self.rise)],edge,.18,0)
            self.beam(0,self.run,edge,.18,-.14 if timber else 0,.24 if timber else .1,2 if timber else 1)
            self.railing(edge)

    def pier(self):
        # The loading deck cantilevers from the guild cliff over the abyss.
        count = math.ceil(self.run/.24)
        for i in range(count):
            self.beam(i*self.run/count, (i+1)*self.run/count-.008, 0, 2*self.half, -.14, .155, 2)
        for sign in (-1,1):
            edge = sign*(self.half-.10)
            self.beam(0,self.run,edge,.2,-.48,.34,2)
            self.beam(0,self.run,edge,.2,.015,.085,2)
            self.railing(edge)
            self.profile([(self.run-6,-.48),(self.run,-4.4),(self.run,-4),
                          (self.run-5.4,-.48)],edge,.2,2)
        for h in (.37,.78):
            self.beam(0,.14,0,2*self.half-.36,h,.12,2)

    def arch(self):
        # High spring line keeps the valley below open to the player.
        arc = []
        for i in range(25):
            t = math.pi*i/24
            x = self.run*(1-math.cos(t))/2
            arc.append((x, self.grade(x)-2.25+1.65*math.sin(t)))
        self.profile(arc+[(self.run,self.rise-.12),(0,-.12)],0,2*self.half,0)
        self.beam(0,self.run,0,2*self.half,-.12,.015+.12,1)
        for sign in (-1,1):
            edge = sign*(self.half-.09)
            self.beam(0,self.run,edge,.18,.015,.085,1)
            for a,b in zip(arc,arc[1:]):
                self.profile([a,b,(b[0],b[1]+.24),(a[0],a[1]+.24)],sign*(self.half+.04),.08,1)
            self.railing(edge)

    def save(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.verts, [], self.faces)
        for mat in materials:
            mesh.materials.append(mat)
        for f, index in zip(mesh.polygons, self.indices):
            f.material_index = index
        bm = bmesh.new()
        bm.from_mesh(mesh)
        assert all(e.is_manifold for e in bm.edges)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        uv = mesh.uv_layers.new()
        for face in mesh.polygons:
            assert face.area > 1e-6
            u = self.axis if abs(face.normal.z) > .99999 else UP.cross(face.normal).normalized()
            v = face.normal.cross(u)
            for loop in face.loop_indices:
                p = mesh.vertices[mesh.loops[loop].vertex_index].co
                uv.data[loop].uv = (p.dot(u)/3.2, p.dot(v)/3.2)
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, mesh))


bpy.ops.wm.read_factory_settings(use_empty=True)
materials = [
    material("Retaining", "beauty_corner/bc_stone_calm"),
    material("Paving", "beauty_corner/bc_cobble_calm"),
    material("Timber", "hd2d_pbr/hd2d_wood"),
    material("Caps", "hd2d_pbr/hd2d_wood"),
]
for spec in PLAN["crossings"]:
    span = Crossing(spec)
    if spec["kind"] == "arch":
        span.arch()
    elif spec["kind"] == "pier":
        span.pier()
    else:
        span.stairs(spec["kind"] == "wood")
    prefix = "ArchBridge" if spec["kind"] == "arch" else spec["kind"]
    span.save(prefix+"_"+spec["access"][0])
# Flush timber surfacing on the continuous market terrace.
deck = Crossing(PLAN["planks"])
for i in range(18):
    deck.beam(i*.2, (i+1)*.2-.007, 0, 2.08, .016, .042, 2)
for side in (-1.06,1.06):
    deck.beam(0,deck.run,side,.08,0,.1,2)
for x in (0,deck.run-.1):
    deck.beam(x,x+.1,0,2.04,0,.016,2)
deck.save("MarketBoardwalk")
for spec in PLAN["cliff_rails"]:
    rail = Crossing(spec)
    rail.beam(0,rail.run,0,.2,0,.1,0)
    rail.railing(0)
    rail.save("Rail_"+spec["id"])
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "assets/blender/TownInfrastructure.blend"), compress=True)
bpy.ops.export_scene.gltf(filepath=str(ROOT / "assets/models/TownInfrastructure.glb"), export_animations=False)
