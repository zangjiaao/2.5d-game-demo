"""Build a freestanding survey model in an empty Blender 5.3 scene.
Plan coordinates are pixels on the supplied 1024 square, Z is metres above
the ravine floor. No imported geometry, textures, or game layout data.
"""
import math
from math import sin, cos, pi, radians, ceil
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector as V

ROOT = Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
S = 8
palette = {}
for name, color in dict(Meadow='b4c38b', Garden='83965f', Limestone='c6bba3', Stone='dbceb5',
                        StoneShade='afa591', Slate='726960', Paving='e9dbc0', Timber='835335',
                        TimberDeck='be905d', Roof='bd613f', Ridge='e18a58', Ivory='f5e4bc',
                        Window='34424b', Iron='514233', Copper='ad7442', Water='6fc2c6',
                        Flag='4685ae', Canvas='e7ae80').items():
    m = bpy.data.materials.new(name)
    m.diffuse_color = tuple((int(color[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
    m.use_nodes = True
    shader = m.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = m.diffuse_color
    shader.inputs["Roughness"].default_value = .84
    palette[name] = m


def layer(name):
    global collection
    collection = bpy.data.collections.new(name)
    scene.collection.children.link(collection)


def mesh(name, points, faces, mat):
    data = bpy.data.meshes.new(name)
    data.from_pydata([((x-350)/S,(500-y)/S,z) for x,y,z in points], [], faces)
    mats = [mat] * len(faces) if isinstance(mat,str) else mat
    keys = list(dict.fromkeys(mats))
    for k in keys:
        data.materials.append(palette[k])
    for f,k in zip(data.polygons,mats,strict=True):
        f.material_index = keys.index(k)
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    assert all(e.is_manifold for e in bm.edges), name
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    bm.to_mesh(data)
    bm.free()
    data.update()
    uv = data.uv_layers.new()
    for f in data.polygons:
        assert f.area > 1e-6, name
        u = V((1,0,0)) if abs(f.normal.z)>.999999 else V((0,0,1)).cross(f.normal).normalized()
        v = f.normal.cross(u)
        for j in f.loop_indices:
            p = data.vertices[data.loops[j].vertex_index].co
            uv.data[j].uv = (p.dot(u)/3.2,p.dot(v)/3.2)
    obj = bpy.data.objects.new(name,data)
    collection.objects.link(obj)
    return obj


def loft(name, rings, side, top=None):
    n = len(rings[0])
    last = n*(len(rings)-1)
    faces = [list(range(n)),list(range(last,last+n))]
    materials = [side,top or side]
    for off in range(0,last,n):
        for i in range(n):
            a,b = off+i,off+(i+1)%n
            faces.append([a,b,b+n,a+n])
            materials.append(side)
    return mesh(name,sum(rings,[]),faces,materials)


def slab(name,poly,z,h,mat,top=None):
    return loft(name,[[(x,y,t) for x,y in poly] for t in (z,z+h)],mat,top)


def polar(x,y,r,n=16,angle=0):
    return [(x+r*cos(angle+i*2*pi/n),y+r*sin(angle+i*2*pi/n)) for i in range(n)]


def local(x,y,a,u,v):
    return x+u*cos(a)-v*sin(a),y+u*sin(a)+v*cos(a)


def rect(x,y,w,d,a=0):
    return [local(x,y,a,i*w/2,j*d/2) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]


def box(name,x,y,z,w,d,h,mat,a=0):
    return slab(name,rect(x,y,w,d,a),z,h,mat)


def beam(name,a,b,width,mat='Timber'):
    # Work in an isotropic frame for sloping members and cables.
    p,q = (V((x,y,z*S)) for x,y,z in (a,b))
    axis = (q-p).normalized()
    u = axis.cross(V((0,0,1)) if abs(axis.z)<.99 else V((0,1,0))).normalized()*width/2
    v = axis.cross(u)
    rings = []
    for center in (p,q):
        rings.append([(pt.x,pt.y,pt.z/S) for pt in (center-u-v,center+u-v,center+u+v,center-u+v)])
    loft(name,rings,mat)


def pairs(line):
    return zip(line,line[1:])


def rail(line,z,stone=False):
    for p,q in pairs(line):
        n = ceil((V(q)-V(p)).length/14)
        for i in range(n):
            t = V(p).lerp(V(q),i/n)
            box('Pier',*t,z,2,2,1.12,'Stone' if stone else 'Timber')
        if stone:
            beam('Parapet',(*p,z+.38),(*q,z+.38),6,'Stone')
        beam('Coping',(*p,z+1),(*q,z+1),1.5,'Slate' if stone else 'Timber')
    box('End post',*line[-1],z,2,2,1.12,'Stone' if stone else 'Timber')


paving_courses = {}


def path(name,line,z,width,mat='Paving'):
    # Mitered ribbon. Limit the miter length at acute turns.
    paving_courses[z] = paving_courses.get(z,0)+1
    lift = paving_courses[z]*.003
    line = list(map(V,line))
    dirs = [(q-p).normalized() for p,q in pairs(line)]
    offsets = []
    for i,p in enumerate(line):
        a,b = dirs[max(0,i-1)],dirs[min(i,len(dirs)-1)]
        d = (a+b).normalized()
        offsets.append(V((-d.y,d.x))*width*.5/max(.65,d.dot(a)))
    for i,(p,q) in enumerate(pairs(line)):
        u,v = offsets[i:i+2]
        slab(name,[p-u,p+u,q+v,q-v],z,.045+lift,mat)


def stair(name,line,low,high,width,wood=False):
    # Trace curved flights by arc length with shared radial tread edges.
    track = list(map(V,line))
    lens = [(q-p).length for p,q in pairs(track)]
    length = sum(lens)
    n = ceil((high-low)/.23)
    def section(t):
        for i,run in enumerate(lens):
            if t<=run or i==len(lens)-1:
                d = (track[i+1]-track[i]).normalized()
                return track[i]+d*t,V((-d.y,d.x))
            t -= run
    edges = []
    for i in range(n+1):
        p,_ = section(length*i/n)
        tangent = section(min(length,length*i/n+width*.7))[0]-section(max(0,length*i/n-width*.7))[0]
        off = V((-tangent.y,tangent.x)).normalized()*width/2
        edges.append((p-off,p+off))
    for i,((a,b),(c,d)) in enumerate(pairs(edges)):
        h = low+(i+1)*(high-low)/n
        seat = h-.34 if wood else low-.1
        slab(name,[a,b,d,c],seat,h-seat,'TimberDeck' if wood else 'StoneShade','TimberDeck' if wood else 'Paving')
        if not wood:
            beam('Nosing',(*a,h),(*b,h),.42,'Slate')
    for side in range(2):
        for i in range(0,n,5):
            j = min(i+5,n)
            a,b = edges[i][side],edges[j][side]
            za,zb = [low+(high-low)*k/n for k in (i,j)]
            beam('Stringer',(*a,za-.22),(*b,zb-.22),3.6,'Timber' if wood else 'Stone')
            beam('Handrail',(*a,za+1),(*b,zb+1),1.3)
            box('Baluster',*a,za-.2,1.45,1.45,1.27,'Timber')
        box('Baluster',*edges[-1][side],high-.2,1.45,1.45,1.27,'Timber')


layer('01 • Contours')
def land(name,ring,h,base=0,cap='Meadow'):
    # Keep the surveyed crest planar. Subdivide long cliff faces into
    # alternating buttresses and recessed seams, with two shallow ledges.
    rim = []
    for p,q in pairs(ring+[ring[0]]):
        n = ceil((V(p)-V(q)).length/25)
        rim.extend(V(p).lerp(V(q),i/n) for i in range(n))
    rows = []
    for level,amplitude in [(0,0),(.21,3),(.49,4),(.54,2),(.78,3),(.93,1.4),(1,0)]:
        row = []
        for i,p in enumerate(rim):
            left,right = rim[i-1],rim[(i+1)%len(rim)]
            tangent = (right-left).normalized()
            normal = V((-tangent.y,tangent.x))
            scale = min(1,(p-left).length/19,(right-p).length/19)
            relief = sin(i*2.31)+.45*cos(i*5.4+level*8)
            pt = p+normal*(amplitude*scale*relief)
            height = base+(h-base)*(level+.028*sin(i*2.17)*min(amplitude,1))
            row.append((*pt,height))
        rows.append(row)
    obj = loft(name,rows,'Limestone',cap)
    # Cut-stone shoulders distinguish the town walls from the long rock faces.
    if cap == 'Meadow' and name not in {'Fault bed','Upper meadow','South windmill shelf'}:
        for key in ('StoneShade','Stone'):
            obj.data.materials.append(palette[key])
        for face in obj.data.polygons:
            if abs(face.normal.z) > .995:
                continue
            depth = h-face.center.z
            if depth < (h-base)*.08:
                face.material_index = 3
            elif depth < (h-base)*.20:
                face.material_index = 2



def landing(route,width):
    a,b = map(V,route[-2:])
    d = (b-a).normalized()
    off = V((-d.y,d.x))*width/2
    return [tuple(b-off),tuple(b+off)]


# Wall sockets use the same end section as the last tread.
east_steps = [(394,379),(386,332)]
garden_steps = [(412,881),(408,862),(393,840),(378,835),(358,835)]
quay_steps = [(548,571),(552,601),(568,628),(571,646),(562,675),(552,707),(536,728)]
upper_steps = [(572,351),(572,330)]
west_steps = [(35,552),(60,583)]
north_steps = [(355,340),(317,257)]
gate_steps = [(433,884),(442,856),(446,820),(458,792),(482,763)]
inn_steps = [(196,535),(172,492)]
guild_steps = [(313,552),(312,497)]
mill_steps = [(276,920),(248,897),(233,865),(217,807)]
cottage_steps = [(278,804),(302,765)]
mill_lip = landing(mill_steps,26)
cottage_lip = landing(cottage_steps,23)
# Landings are part of the contours, including the solid neck at the gate.
south = [(33,750),(76,771),(133,784),(180,814),*mill_lip,(246,790),(268,772),
         *cottage_lip,(314,777),(325,780),(357,793),(391,798),(426,793),*landing(gate_steps,25),
         (505,773),(522,769),(535,755),(541,743),*landing(quay_steps,13),(527,713)]
land('South windmill shelf',[(33,714),(112,753),(169,769),(272,744),(445,743),(537,719),
      (555,773),(563,806),(559,844),(565,886),(560,912),(545,937),(527,948),
      (446,947),(412,943),(363,951),(301,945),(264,948),(34,948)],3)
land('Market and gate',south+[(497,704),(474,661),(453,609),(467,552),(463,490),
      (315,449),(285,379),(227,371),(187,426),(125,390),(65,364),(27,367),(27,445),(33,536),(59,546),*landing(west_steps,20),(30,611),(27,652)],25)
land('Western mills',[(28,202),(127,209),(150,226),(163,267),(159,305),(155,327),(160,346),(178,355),(193,368),(203,384),(206,393),(206,424),
     (218,442),(197,478),*reversed(landing(inn_steps,32)),(144,508),(121,504),(97,491),(81,470),(67,442),(56,397),(41,380),(31,377)],29)
land('Guild headland',[(265,317),(287,289),(299,255),(335,246),(382,305),(422,327),(490,291),(513,268),(524,245),(525,212),(543,204),(574,195),(603,195),
     (628,204),(642,213),(648,241),(648,271),(645,303),(642,324),(625,337),(605,337),*reversed(landing(upper_steps,15)),
     (554,340),(540,349),(528,369),(517,399),(519,421),(508,443),(483,461),
     (466,484),(442,506),(408,519),(363,520),*reversed(landing(guild_steps,32)),(290,481),(289,430),
     (289,395),(274,371)],30)
land('East tower terrace',[(352,208),(434,177),(473,183),(503,192),(524,205),(525,234),(525,297),
     (523,328),(503,334),(483,332),(461,340),(444,344),(423,343),(408,338),
     *reversed(landing(east_steps,18)),(370,314),(357,279)],35)
court = [(143,163),(333,49),(407,183),(398,203),(382,228),*reversed(landing(north_steps,35)),
         (254,295),(238,302),(224,305),(211,301),(196,287),(181,264),(165,229)]
land('North cloister',court,40)
land('Upper meadow',[(109,34),(482,34),(509,76),(522,128),(544,163),(533,192),
     (512,197),(465,195),(402,197),(318,176),(138,211)],36)
land('West crags',[(33,34),(184,34),(195,57),(190,85),(201,111),(183,144),(148,173),(149,193),(157,221),
     (130,230),(105,228),(76,220),(33,230)],38,0,'StoneShade')
land('Fault bed',[(38,226),(259,128),(486,115),(531,198),(536,254),(508,444),(412,507),
     (207,551),(50,454)],19)
land('North saddle',[(110,213),(257,227),(335,238),(361,320),(285,376),(198,393),(144,335)],25.3)
land('East buttress',[(409,479),(471,423),(510,404),(537,408),(550,441),(541,464),(551,486),
     (548,514),(529,540),(533,558),(557,563),(562,591),(548,621),(526,648),(545,679),
     (535,711),(505,731),(462,697),(422,584)],14)
land('South crags',[(33,740),(69,752),(121,780),(153,793),(166,810),(147,838),(119,852),(103,868),(83,854),(61,828),(33,821)],12,3,'StoneShade')
land('Southern outcrop',[(132,948),(163,886),(192,858),(213,868),(231,904),(235,948)],9,3,'StoneShade')

# The two small west mills stand on a raised knoll above the inn.
mill_rise = [(107,377),(102,354)]
land('Mill knoll',[(35,236),(72,226),(128,229),(153,235),(154,304),(153,353),
     (130,354),*reversed(landing(mill_rise,16)),(65,358),(38,353),(33,319)],30.2,27)
# Rock ribs support the cliff galleries. Do not extend above the lower decks.
land('Rim toe',[(480,335),(529,316),(561,342),(550,378),(561,403),
     (566,433),(553,468),(566,506),(546,562),(507,588),(466,534)],12,0,'StoneShade')
land('West spur',[(32,37),(114,39),(122,91),(136,137),(117,166),(76,178),
     (49,167),(32,180)],41,35,'StoneShade')
land('North fang',[(114,35),(151,35),(149,66),(159,118),(141,157),(126,129)],39.4,36,'Limestone')
land('Valley ridge',[(452,880),(465,827),(485,797),(522,783),(546,811),
     (535,855),(517,885),(503,927),(475,944),(436,946)],8.5,1,'StoneShade')
land('Gate spur',[(460,775),(491,757),(534,753),(548,788),(536,813),
     (503,835),(475,823),(460,817)],12,2,'Limestone')
land('Valley scree',[(154,927),(162,892),(183,872),(209,872),(215,892),
     (205,909),(189,937)],10.5,6,'Limestone')

# Solid backing below the upper trail, keyed to the three bracket rows.
land('Lift spine',[(481,352),(524,318),(548,328),(553,361),(550,383),
     (541,406),(552,426),(545,457),(551,504),(534,520),(482,462)],24.6,0,'StoneShade')
land('Lower ribs',[(479,525),(546,507),(566,543),(558,587),(573,642),
     (564,686),(539,738),(511,777),(458,709)],10,0,'StoneShade')
land('Inner saddle',[(290,303),(343,226),(382,244),(412,319),(371,343)],29.7,18)
land('North bank',[(470,170),(531,172),(542,228),(507,264),(461,223)],29.4,17)
layer('02 • Streets and terraces')
for line,width in [
    ([(42,623),(113,607),(179,588),(207,576),(230,563),(245,548),(253,529),(257,510),(261,443),(260,389)],29),
    ([(257,535),(261,559),(276,582),(295,604),(314,633),(336,660),(359,692)],31),
    ([(313,550),(299,574),(276,579)],23),
    ([(430,715),(465,728),(512,744)],28),
    ([(66,589),(83,597),(130,601),(162,587),(180,572),(196,535)],22)]:
    path('Market road',line,25,width)
# One continuous west apron, with both stair heads cut from the actual rims.
slab('Plaza west fork',[*mill_lip,(246,790),(268,772),*cottage_lip,
      (338,746),(354,718),(292,732),(251,751),(216,770),(203,788)],25,.075,'Paving')
slab('Round plaza',polar(390,710,65,48),25.01,.09,'Paving')
slab('Entry court',polar(506,742,26),25.02,.1,'Paving')
# Timber pavement sits directly on the gate neck.
for i in range(10):
    box('Gate boards',*local(468,731,.32,(i-4.5)*3,0),25,2.91,27,.15,'TimberDeck',.32)
for n,r,band in [(32,44,2.2),(44,61,1.5)]:
    for i in range(n):
        a,b = 2*pi*i/n,2*pi*(i+.98)/n
        poly = [(390+q*cos(t),710+q*sin(t)) for t,q in
                [(a,r),(b,r),(b,r+band),(a,r+band)]]
        slab('Plaza kerb',poly,25.1,.025,'StoneShade')
rail([(33,638),(121,611),(192,589),(230,568)],25,True)
rail([(206,754),(199,725),(189,660),(186,617),(229,612),(263,612)],25,True)
rail([(429,609),(451,642),(465,683),(466,707)],25,True)
rail([(320,770),(358,788),(394,794),(430,788),(451,776)],25,True)
rail([(507,769),(522,764),(534,751),(538,738)],25,True)
path('Cloister walk',[(173,212),(205,267),(223,281),(285,252),(377,199),(343,130)],40,14)
path('Entrance',[(317,257),(303,226),(273,200)],40,19)
rail(court[:6],40,True)
rail(court[6:]+[court[0]],40,True)
for x,y in [(235,249),(269,231),(324,211),(358,191)]:
    box('Parterre',x,y,40,29,10,.38,'Garden',-.49)
slab('Inn landing',[*landing(inn_steps,32),(175,470),(153,477)],29,.07,'Paving')
path('Bridge approach',[(189,410),(205,410)],29,18)
path('Guild landing',[(312,497),(311.85,485)],30,21)
slab('Upper threshold',[*landing(upper_steps,15),(579,311),(560,311)],30,.09,'Paving')
slab('Garden threshold',[*landing(garden_steps,13),(345,828),(345,842)],18,.09,'Paving')
slab('Quay threshold',[*landing(quay_steps,13),(507,735),(513,746)],25,.09,'Paving')
path('Tower landing',[(386,332),(383,314),(396,301)],35,16)
path('West lane',[(40,369),(55,377),(71,378),(90,373),(107,377),(129,368),(145,363),(158,368),(178,383),(193,404),(195,431),(186,454),(165,480)],29,17)
path('Guild road',[(289,408),(302,408),(310,368),(331,354),(354,348),(375,360),(394,379),(411,396),
      (423,414),(429,436),(426,452),(416,470),(400,481),(381,487),(343,490),(307,484)],30,18)
path('East road',[(422,450),(450,458),(473,447),(493,428),(507,407),(511,383),(517,361),(530,343),(546,329),(569,318)],30,16)
rail([(327,498),(358,512),(401,513),(438,501),(462,480)],30,True)
rail([(399,333),(433,340),(454,339),(483,330),(517,328)],35,True)
slab('Gate threshold',[*landing(gate_steps,25),(516,747),(498,733)],25,.07,'Paving')
path('Valley track',[(257,937),(276,920),(315,906),(339,896),(403,881),(433,884)],3,22)
layer('03 • Stairs')
path('Mill path',[(102,354),(99,340.2),(94,325),(94,312),(101,299),(112,293)],30.2,10)
path('Mill path',[(97,332),(83,342),(66,346),(50,341),(42,329),(43,314)],30.2,9)
stair('Mill rise',mill_rise,29,30.2,16)
stair('Grand flight',north_steps,30,40,35)
stair('Guild steps',guild_steps,25,30,32)
stair('Inn steps',inn_steps,25,29,32)
stair('East court',east_steps,30,35,18)
stair('Outer west',west_steps,21,25,20)
stair('Mill descent',mill_steps,3,25,26)
stair('Gate descent',gate_steps,3,25,25)
stair('Cottage approach',cottage_steps,18,25,23)
land('Cottage garden',[(251,815),(268,795),(313,779),(348,810),*reversed(landing(garden_steps,13)),(356,851),(346,859),(307,890),(291,887),(254,833)],18,3)
path('Cottage garden path',[(278,804),(266,829),(294,869),(301,879),(325,861),(344,847),(352,835)],18,12)
stair('Garden switchback',garden_steps,3,18,13,True)
land('Switchback buttress',[(357,839),(376,823),(398,830),(403,849),(385,853)],8,3)
land('West stair landing',[(18,524),(56,545),(82,591),(68,620),(18,644)],21)
layer('04 • Bridge and gantries')
# Extruded stone arch with a graded deck and a true opening.
arch = []
for i in range(33):
    t = pi*i/32
    arch.append((202+87*(1-cos(t))/2,25.1+3.55*sin(t)))
arch.extend([(289,30),(202,29)])
loft('Valley arch',[[(x,y-(x-202)*.102,z) for x,z in arch] for y in (400,421)],'Stone')
for y in (400,421):
    beam('Arch coping',(202,y,29.38),(289,y-8.87,30.38),5.9,'Stone')
    beam('Arch rail',(202,y,29.84),(289,y-8.87,30.84),1.4)
# Long timber platform, hung from a pair of timber bents.
def deck(name,a,b,z,w,openings=None):
    length = (V(b)-V(a)).length
    along = (V(b)-V(a)).normalized()
    side = V((-along.y,along.x))
    n = ceil(length/3.5)
    for i in range(n):
        c = V(a).lerp(V(b),(i+.5)/n)
        box(name,*c,z-.27,length/n-.07,w,.35 if name=='Main pier' else .27,'TimberDeck',math.atan2(along.y,along.x))
    for sign in (-1,1):
        p,q = [V(x)+side*sign*(w/2-2) for x in (a,b)]
        beam('Keel',(*p,z-.58),(*q,z-.58),5)
        gap = (openings or {}).get(sign)
        if gap is None:
            rail([p,q],z)
        else:
            rail([p,(gap-10,p.y)],z)
            rail([(gap+10,p.y),q],z)
        for i in range(1,ceil(length/33)):
            c = p.lerp(q,i/ceil(length/33))
            beam('Knee',(*c,z-.85),(*(c-along*21),z-3.48),2.8)
            beam('Ledger',(*(c-along*21),z-3.48),(*(c-along*21),z-.58),3)


deck('Main pier',(466,466),(662,534),30,53)
for s in (-1,1):
    a = V((466,466))+V((-.328,.945))*s*24
    b = a+V((196,68))
    p = a.lerp(b,.46)
    beam('Support',(*p,29.3),(*p,40),4)
    for end in (a,b):
        beam('Stay',(*p,39.5),(*end,30.5),1.15,'Iron')

beam('Yoke',(548,520,39.8),(566,474,39.8),4.5)
# The two flights reverse direction at the middle deck. Leave the
# guardrails open at their landing points and keep the ladders outboard.
levels = [(363,25,572,600),(429,20,575,575),(495,15,600,574)]
for k,(y,z,north,south) in enumerate(levels):
    deck('Lift landing',(555,y),(624,y),z,24,{-1:north,1:south})
    for dy in (-6,6):
        beam('Lift stile',(624,y+dy,0),(624,y+dy,z+1),2)
    for i in range(1,2*z+1):
        beam('Rung',(624,y-6,i/2),(624,y+6,i/2),1.2)
    if k:
        prev_y,prev_z,_,prev_south = levels[k-1]
        stair('Wall stair',[(north,y-12),(prev_south,prev_y+12)],z,prev_z,14,True)
    for dy in (-7,7):
        beam('Strut',(615,y+dy,z-.7),(536,y+dy,z-7),3.2)
        beam('Anchor',(536,y+dy,z-7),(536,y+dy,z-.78),3.2)
        beam('Socket',(529,y+dy,z-.7),(576,y+dy,z-.7),2.8)
# A two-sheave cage hoist over the open end of the pier. Distances along
# its longitudinal axis are measured from the last plank.
layer('04b • Descent hoist')
yaw = math.atan2(68,196)


def lift(u,v,h):
    return (*local(662,534,yaw,u,v),h)


def drum(name,u,v,h,r,w,mat):
    loft(name,[[lift(u+r*cos(i*pi/12),side,h+r*sin(i*pi/12)/S)
                for i in range(24)] for side in (v-w/2,v+w/2)],mat)


for v in (-19,19):
    for u in (-40,-4):
        beam('Gantry post',lift(u,v,30),lift(u,v,37),3.6)
    beam('Jib',lift(-45,v,37),lift(24,v,37),4)
    beam('Knee brace',lift(-4,v,33),lift(18,v,36.9),3)
    beam('Back brace',lift(-40,v,33),lift(-24,v,36.9),3)
    beam('Drum bearing',lift(-40,v,37),lift(-40,v,38.2),3)
beam('Portal',lift(-4,-21,37),lift(-4,21,37),4)
beam('Head axle',lift(18,-21,37.45),lift(18,21,37.45),2,'Iron')
drum('Winch axle',-40,0,38.2,1.6,44,'Iron')
drum('Winding barrel',-40,0,38.2,6,28,'Timber')
for v in (-15,15):
    drum('Drum flange',-40,v,38.2,8,1.6,'Copper')
for v in range(-13,14,2):
    drum('Cable coil',-40,v,38.2,6.4,1.2,'Iron')
for v in (-11,11):
    drum('Head pulley',18,v,37.45,6,3,'Copper')
    drum('Pulley boss',18,v,37.45,2,4,'Iron')
    beam('Running cable',lift(-40,v,39),lift(18,v,38.2),1.05,'Iron')
    beam('Cage fall',lift(24,v,37.45),lift(24,v,26),1.05,'Iron')
    for u in (5,35):
        beam('Bridle',lift(24,v,26),lift(u,v,24.6),1,'Iron')
beam('Spreader',lift(24,-12,26),lift(24,12,26),1.7,'Iron')
for z in (20.8,24.5):
    box('Cage frame',*lift(20,0,z),32,32,.22,'TimberDeck',yaw)
for v in (-15,15):
    for u in (5,35):
        beam('Cage upright',lift(u,v,21),lift(u,v,24.5),2.2,'Iron')
    for z in (21.5,22.2):
        beam('Cage rail',lift(5,v,z),lift(35,v,z),1.6)
        beam('Cage gate',lift(20+v,-15,z),lift(20+v,15,z),1.6)
    beam('Cage cross',lift(5,v,21),lift(35,v,24.5),1.25,'Iron')
layer('04c • Cliff stairs')
stair('Upper access',upper_steps,25,30,15,True)
stair('Lower access',[(548,571),(550,552),(563,538),(574,507)],14,15,14,True)
stair('Gate approach',quay_steps,14,25,13,True)
for line,z in [([(158,246),(180,291),(211,327),(243,332),(277,315)],34),
               ([(413,352),(438,366),(462,364),(484,356),(519,348),(540,316)],32)]:
    path('Cliff gallery',line,z,13,'TimberDeck')
    rail(line,z)
    for x,y in line:
        beam('Gallery column',(x,y,z-5),(x,y,z),2.4)

layer('05 • Landmark volumes')
# Only the tower view has the high cable anchors.
for side in (-1,1):
    anchor = V((466,466))+V((-.328,.945))*side*24+V((196,68))*.46
    beam('Tie',(*anchor,39),(558,278,39),1,'Iron')


def house(name,x,y,z,w,d,angle,h=5):
    a = radians(angle)
    def at(u,v):
        return local(x,y,a,u,v)
    box(name,x,y,z,w-5,d-5,h,'Ivory',a)
    for level in (0,h-.28):
        box('Sill',x,y,z+level,w-4,d-4,.28,'Timber',a)
    for sign in (-1,1):
        count = max(3,round(w/14))
        for i in range(count):
            u = (w-6)*((i+.5)/count-.5)
            p = at(u,sign*(d/2-2.45))
            if i==count//2 and sign==1:
                box('Oak door',*p,z,6,1,2.35,'Timber',a)
            else:
                for level in range(max(1,int(h/2.5))):
                    box('Window',*p,z+level*2.5+.76,5,1,1.12,'Window',a)
            box('Stud',*at(u-(w-6)/count/2,sign*(d/2-2.4)),z,1,1,h,'Timber',a)
    for gable in (-1,1):
        for v in (-d*.22,d*.22):
            for level in range(max(1,int(h/2.5))):
                box('Side window',*at(gable*(w/2-2.45),v),z+level*2.5+.76,1,5,1.12,'Window',a)
    top = z+h
    # Hipped roof and ridge tiles.
    run = max(1,w-d*.62)
    loft('Hip roof',[[(u,v,top) for u,v in rect(x,y,w,d,a)],
                     [(u,v,top+d/19) for u,v in rect(x,y,run,1.7,a)]],'Roof')
    beam('Ridge',(*at(-run/2,0),top+d/19),(*at(run/2,0),top+d/19),2,'Ridge')
    for i in (-1,1):
        for j in (-1,1):
            beam('Hip',(*at(i*w/2,j*d/2),top),(*at(i*run/2,0),top+d/19),1,'Ridge')


house('Cloister',245,151,40,175,71,-29,6)
for x,y in [(180,158),(308,105),(255,136)]:
    house('Cloister transept',x,y,40,56,32,61,7)
house('East lodge',435,258,35,111,64,64,5)
house('Lodge wing',418,257,35,65,44,-28,6)
house('West inn',130,425,29,99,77,-28)
house('West annexe',96,395,29,56,25,-28,4)
house('Guild hall',338,411,30,110,73,89,6)
house('Guild crossing',341,404,30,110,61,0,5.7)
house('Forge',102,535,25,59,34,-18,3)
house('Forge house',45,474,25,79,36,73,5)
house('East market',372,596,25,78,60,74)
house('South market',235,683,25,104,71,79)
house('Mill cottage',309,832,18,58,49,-37,3.8)
house('Shed',451,405,30,45,31,75,3)
for x,y,a in [(219,506,-44),(204,552,-22),(273,641,-36),(285,681,68),(350,616,72)]:
    for j in range(-3,4):
        box('Striped awning',*local(x,y,radians(a),j*4,0),27.1,4,17,.19,
            'Canvas' if j%2 else 'Ivory',radians(a))
    for i in (-11,11):
        for j in (-7,7):
            box('Awning prop',*local(x,y,radians(a),i,j),25,1,1,2.1,'Timber')


def mill(x,y,z,r,n):
    loft('Mill tower',[[(a,b,h) for a,b in polar(x,y,k,10)] for k,h in [(r*.57,z),(r*.38,z+6)]],'Stone')
    slab('Hub',polar(x,y,4),z+6,.7,'Copper')
    for i in range(n):
        a = i*2*pi/n+.3
        corners = [local(x,y,a,u,v) for u,v in [(3,-1),(r,-r*.12),(r,r*.12),(3,1)]]
        slab('Sail',corners,z+6.25,.14,'TimberDeck')
        beam('Spar',(x,y,z+6.5),(*local(x,y,a,r,0),z+6.5),1)


mill(63,311,30.2,28,7)
mill(119,287,30.2,19,10)
# South mill faces the viewer across the valley. Keep the entire rotor
# forward of the roof, with more than two metres below the lowest sail.
def valley_mill(x,y,z):
    def ring(r,h):
        return [(a,b,z+h) for a,b in polar(x,y,r,12)]
    loft('Valley mill',[ring(18,0),ring(12,7)],'Stone')
    loft('Mill cap',[ring(16,7),ring(2,9.2)],'Roof')
    slab('Footing',polar(x,y,19,12),z,.43,'StoneShade')
    box('Mill entrance',x,y+17,z,7,2,2.15,'Timber')
    for sign in (-1,1):
        box('Mill light',x+sign*7,y+12,z+3.8,3,2,.85,'Window')
    h = z+6.75
    beam('Windshaft',(x,y,h),(x,y+25,h),3.6,'Iron')
    loft('Rotor hub',[[(u,b,h+(v-y)/S) for u,v in polar(x,y,4.6)]
                      for b in (y+18,y+25)],'Copper')
    for i in range(4):
        angle = pi*.21+i*pi/2
        def sail(r,t,b):
            return (x+r*cos(angle)-t*sin(angle),y+b,h+(r*sin(angle)+t*cos(angle))/S)
        beam('Sail stock',sail(0,0,22),sail(35,0,22),1.65)
        corners = [(8,0),(34,0),(34,8),(8,4)]
        loft('Sailcloth',[[sail(r,t,b) for r,t in corners] for b in (20.9,21.45)],'Ivory')
        beam('Trailing edge',sail(8,4,22),sail(34,8,22),1.1)
        for r in range(8,35,5):
            beam('Batten',sail(r,0,22),sail(r,4+(r-8)*4/26,22),1)


valley_mill(376,906,3)
mill(586,272,30,30,6)
for x,y,z,h in [(419,243,35,11),(558,278,30,9)]:
    box('Tower',x,y,z,24,24,h,'Stone')
    for i in range(2):
        box('Louver',x,y+12,z+h-2-i*2,6,1,1.3,'Window')
    loft('Spire',[[(u,v,z+h) for u,v in rect(x,y,28,28)],
                  [(u,v,z+h+5) for u,v in rect(x,y,1,1)]],'Roof')
    beam('Mast',(x,y,z+h+5),(x,y,z+h+8),.85,'Iron')
    box('Pennant',x+8,y,z+h+6.4,16,.45,1.4,'Flag')
# Dial and hands on the south face of the clock tower.
loft('Dial',[[(x,y,43+(v-243)/S) for x,v in polar(419,243,7,24)] for y in (255,256)],'Ivory')
beam('Hour hand',(419,256,43),(415,256,43.25),.9,'Iron')
beam('Minute hand',(419,256,43),(420,256,43.74),.7,'Iron')
layer('06 • Fountain')
for r,z,h,mat in [(40,25.1,.3,'StoneShade'),(36,25.4,.3,'Stone'),(31,25.7,.5,'StoneShade'),
                  (28,26.2,.12,'Water'),(9,26.32,.32,'Stone'),(6,26.64,.8,'StoneShade'),
                  (10,27.44,.25,'Stone'),(8,27.69,.12,'Water'),(3,27.81,.48,'Stone')]:
    slab('Fountain',polar(390,710,r,12),z,h,mat)
for i in range(24):
    a = i*pi/12
    box('Paving inlay',390+51*cos(a),710+51*sin(a),25.1,17,.52,.025,'StoneShade',a)

layer('07 • Orthographic plates')
scene.world = bpy.data.worlds.new('Paper')
scene.world.use_nodes = True
bg = scene.world.node_tree.nodes.get("Background")
bg.inputs["Color"].default_value = (.95,.94,.91,1)
bg.inputs["Strength"].default_value = .83
scene.render.engine = 'CYCLES'
scene.cycles.samples = 4
scene.cycles.max_bounces = 2
scene.cycles.use_denoising = True
scene.view_settings.view_transform = 'AgX'
scene.view_settings.look = 'AgX - Medium High Contrast'
sun = bpy.data.lights.new('Morning','SUN')
sun.energy = 2.3
sun.angle = .18
light = bpy.data.objects.new('Morning',sun)
collection.objects.link(light)
light.rotation_euler = (radians(29),radians(-27),radians(18))
for name,vector,size in [('Plan',(0,0,1),124),('Front',(0,-1,0),135),
                         ('East',(1,0,0),163),('Axon',(.32,-1,1.16),146)]:
    data = bpy.data.cameras.new(name)
    data.type = 'ORTHO'
    data.ortho_scale = size
    cam = bpy.data.objects.new(name,data)
    collection.objects.link(cam)
    offset = V(vector).normalized()*190
    cam.location = V((0,1,24))+offset
    cam.rotation_euler = (-offset).to_track_quat('-Z','Y').to_euler()
    data.clip_end = 500
    if name=='Plan':
        cam.rotation_euler = (0,0,0)
        scene.camera = cam
# Open in a north-up material-colour overview, with the modelling rig hidden.
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            space = area.spaces.active
            space.overlay.show_overlays = False
            space.shading.color_type = 'MATERIAL'
            space.shading.show_cavity = True
            space.region_3d.view_perspective = 'CAMERA'
            space.region_3d.view_camera_zoom = 10
# Use the same geometry for both views. Exclude optional silhouettes only
# in the default view layer so the modelling file opens on the landforms.
terrain = bpy.context.view_layer
terrain.name = "Terrain"
assembly = scene.view_layers.new("With landmarks")
assembly.use = False
for child in terrain.layer_collection.children:
    if child.name.startswith(("05 ", "06 ")):
        child.exclude = True
scene.render.resolution_percentage = 100
scene.render.resolution_x,scene.render.resolution_y = 880,1240
scene.render.image_settings.file_format = 'PNG'
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'assets/blender/TownSurvey.blend'),compress=True)
