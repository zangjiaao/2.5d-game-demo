"""Town vegetation using the same sockets, normals and wind channels as the Hero trees."""
from math import cos, sin, radians
from mathutils import Vector
import build_hero_layered_trees as hero

LABELS = dict(fir="冷杉", sapling="幼杉", snag="枯树", windswept="迎风斜树",
              bush="矮灌丛", wildflowers="林间野花", fern="岩蕨", ivy="崖壁垂藤",
              cliff_bush="悬崖灌木", roots="外露树根")
CLIFF = {"ivy", "cliff_bush", "roots"}


class Plant:
    def __init__(self):
        self.bark = hero.make_hero_bark_mat()
        self.leaves = {}

    def wood(self, *points):
        # Each point is (position, radius, wind weight).
        hero.add_curved_tube(self.col, "Branch", [(Vector(p), r, w) for p, r, w in points],
                             8, self.bark, clamp_ground=self.col.name != "roots")

    def leaf(self, texture, anchor, h, yaw, pitch=0, uv=(.5, .5), weight=0):
        if texture not in self.leaves:
            self.leaves[texture] = hero.make_foliage_mat("M_Foliage_"+texture, texture+".png")
        aspect = hero.TEX_ASPECT.get(texture+".png", 1)
        hero.add_socket_foliage_card(
            self.col, "Leaves", Vector(anchor), h*aspect, h, (pitch, 0, yaw),
            self.leaves[texture], uv, weight, min(1, weight+h*.33),
            len(self.col.objects)*.381966, bow_y=h*.1)

    def tree(self, key):
        pine = key in ("fir", "sapling")
        h = dict(fir=4.6, sapling=2.15, snag=3.3, windswept=3.5)[key]
        lean = dict(fir=.02, sapling=-.05, snag=-.13, windswept=.45)[key]

        def stem(t):
            return Vector((h*(lean*t**1.4+.024*sin(6*t)), h*.023*sin(5*t), h*t))

        self.wood(*[(stem(t), h*(.045-.039*t), t*t*.56) for t in (0,.11,.3,.5,.7,.87,1)])
        for a in (0, 1.5, 3.4, 4.9):
            self.wood((stem(.09), h*.026, 0), ((h*.068*cos(a),h*.068*sin(a),h*.035), h*.022, 0),
                      ((h*.125*cos(a),h*.125*sin(a),h*.007), h*.006, 0))
        for i in range(16 if pine else 8):
            t = .29 + .61*i/(15 if pine else 7)
            yaw = i*137.5
            direction = Vector((sin(radians(yaw)), -cos(radians(yaw)), 0))
            span = h*((.28-.2*t) if pine else .26)
            base = stem(t)
            end = base + direction*span
            end.z += h*(.02 if pine else .23)
            mid = base.lerp(end,.53) - Vector((0,0,h*.036))
            w = t*t*.56
            self.wood((base,h*.016,w), (mid,h*.011,w+.05), (end,h*.005,w+.1))
            if key == "snag":
                self.wood((mid,h*.009,w+.05), (mid+Vector((.06,.06,.38)),.012,w+.12))
                continue
            family = "hero_pine_bough_" if pine else "hero_oak_cluster_"
            size = h*(.37-.2*t if pine else .36)
            self.leaf(family+"back", mid, size, yaw+23, -29, weight=w+.05)
            self.leaf(family+"main", end, size*.92, yaw, 14, weight=w+.1)
            if i%2 == 0:
                self.leaf(family+"tip", end, size*.6, yaw-42, -12, (.5,.25), w+.1)
        if key != "snag":
            for yaw in (0, 90):
                self.leaf(family+"tip", stem(1), h*.24, yaw, 0, (.5,.25), .56)
        return stem(.68)

    def build(self, item):
        self.col = item.col
        key = item.key
        center = Vector((0,0,.35))
        if key in ("fir","sapling","snag","windswept"):
            center = self.tree(key)
        elif key in ("bush","cliff_bush"):
            for i in range(7):
                a = i*2.4
                tip = (.48*cos(a), -.35+.28*sin(a) if key in CLIFF else .28*sin(a), .31+.09*cos(a))
                self.wood(((0,0,.035),.032,0), (tip,.012,.08))
                for layer, offset in (("main",0), ("tip",75)):
                    self.leaf("hero_oak_cluster_"+layer, tip, .64 if not offset else .46,
                              i*137+offset, -18, (.5,.25), .08)
        elif key in ("wildflowers","fern"):
            tex = "foliage_flowerbush" if key=="wildflowers" else "foliage_fern_rock"
            for x,y,size in ((-.29,.02,.65),(.2,.14,.85),(.12,-.21,.55)):
                for yaw in (10,100):
                    self.leaf(tex, (x,y,0), size, yaw+x*77, -10, (.5,0))
        elif key == "ivy":
            for x,h in ((-.6,1.3),(.03,2.1),(.65,1.1)):
                self.leaf("foliage_ivy_long", (x,-.07*x,0), h, x*13, -6, (.5,1))
            self.leaf("foliage_ivy_flowers", (.25,-.11,0), 1.36, 4, -12, (.5,1))
        elif key == "roots":
            for i in range(5):
                x = (i-2)*.43
                fork = (x*.8,-.23,-.54)
                self.wood(((0,0,0),.13,0), ((x*.53,-.16,-.15),.095,0),
                          (fork,.068,0), ((x,-.2,-1.3+.32*sin(i*3.7)),.016,0))
                self.wood((fork,.048,0), ((x+.17,-.32,-.78),.026,0), ((x+.32,-.27,-.94),.009,0))
        obj = hero.merge_hero_mesh(key, self.col, center)
        bottom = min(v.co.z for v in obj.data.vertices)
        for vertex in obj.data.vertices:
            vertex.co.z -= bottom
        obj.data.update()
        if key in CLIFF:
            item.info["sockets"]["Cliff"] = [0, round(max(0,-bottom),5), 0]
        return obj
