"""Blender 5.1 : blender -b -t 4 --factory-startup --python-exit-code 1 -P tools/cockpit/build.py [-- fichier.blend].

Les coordonnées de dessin sont celles du pare-brise (1670 × 940).
Un objet par pièce articulée, un matériau commun teinté aux sommets.
"""
import bpy
import sys
import xml.etree.ElementTree as ET
from math import cos, sin, tau, radians, hypot
from pathlib import Path
from mathutils import Vector

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE))
import coachwork
bpy.ops.wm.read_factory_settings(use_empty=True)
font = bpy.data.fonts.load(str(PROJECT / "assets/fonts/Quicksand-Bold.ttf"))
icons = {item.attrib["id"]: item for item in ET.parse(HERE / "icons.svg").getroot()}
material = bpy.data.materials.new("Email")
nodes = material.node_tree.nodes
paint = nodes.new("ShaderNodeVertexColor")
paint.layer_name = "Color"
material.node_tree.links.new(paint.outputs["Color"], nodes.get("Principled BSDF").inputs["Base Color"])

INK, CREAM, WHITE = "55273f", "ffe5bb", "fffaf0"
RED, TRIM, GOLD = "c52538", "632031", "ffb128"
WALNUT, DARK, SHADE = "52303d", "312534", "170f1d"
SEA = "028899"


def rgb(value, factor=1):
    if isinstance(value, str):
        value = value.lstrip("#")
        value = tuple((int(value[i:i+2], 16) / 255.0) ** 2.2 for i in [0, 2, 4])
    return tuple(c * factor for c in value)


def oval(x, y, w, h, count=32):
    return [(x + w*cos(tau*i/count), y + h*sin(tau*i/count)) for i in range(count)]


def rounded(x, y, w, h, r, n=5):
    r = min(r, w/2 - .01, h/2 - .01)
    pts = []
    for side, (cx, cy) in enumerate([(x+w-r, y+h-r), (x+r, y+h-r), (x+r, y+r), (x+w-r, y+r)]):
        for i in range(n+1):
            angle = (side + i/n) * tau/4
            pts.append((cx + r*cos(angle), cy + r*sin(angle)))
    return pts


def transform(x, y, d):
    return Vector(((x-835)*.01, -d*.01, (470-y)*.01))


class Part:
    def __init__(self, name, x=835, y=470, depth=0):
        self.name = name
        self.origin = transform(x, y, depth)
        self.verts, self.colors, self.faces = [], [], []
        self.gradient = None

    def vertex(self, point, d, color):
        x, y = point
        self.verts.append(transform(x, y, d)-self.origin)
        self.colors.append((*rgb(color, self.gradient(x,y) if self.gradient else 1), 1.0))
        return len(self.verts)-1

    def plate(self, points, d, color):
        ids = [self.vertex(p, d, color) for p in points]
        area = sum(x*points[(i+1)%len(ids)][1]-y*points[(i+1)%len(ids)][0] for i,(x,y) in enumerate(points))
        self.faces.append(ids[::-1] if area > 0 else ids)

    def skin(self, layers, cap=True, closed=True):
        # Profil moulé en plusieurs anneaux, du dos vers la face visible.
        previous = []
        for points, d, color in layers:
            ring = [self.vertex(p, d, color) for p in points]
            if previous:
                for i in range(0 if closed else 1, len(ring)):
                    self.faces.append([previous[i], previous[i-1], ring[i-1], ring[i]])
            previous = ring
        if cap:
            self.faces.append(previous[::-1])

    def box(self, x, y, w, h, r, d, color, b=4, n=4):
        b = min(b, r*.94)
        self.gradient = lambda px, py: 1.14 - .24*(py-y)/h
        self.skin([(rounded(x+i*b, y+i*b, w-2*i*b, h-2*i*b, r-i*b, n), d+z*b, rgb(color, k))
                   for i,z,k in [(0,-1.25,.4),(.36,-.19,1.09),(1,0,1)]])
        self.gradient = None

    def disk(self, x, y, r, d, color, b=3, n=32):
        self.skin([(oval(x,y,r-i*b,r-i*b,n), d+z*b, rgb(color,k))
                   for i,z,k in [(0,-1.25,.4),(.2,-.4,.89),(1,0,1)]])

    def line(self, pts, width, d, color, closed=False, relief=False):
        normals = []
        for i, p in enumerate(pts):
            a = pts[i-1] if i or closed else p
            b = pts[(i+1)%len(pts)] if i+1 < len(pts) or closed else p
            dx, dy = b[0]-a[0], b[1]-a[1]
            length = max(.001, hypot(dx, dy))
            normals.append((dy/length, -dx/length))
        profile = [(1,0,1),(-1,0,1)]
        if relief:
            profile = [(1,-.8,.35),(.72,-.18,.92),(.12,0,1.12),(-.65,-.14,1),(-1,-.78,.44)]
        self.skin([([(x+v*width*.5*nx, y+v*width*.5*ny) for (x,y),(nx,ny) in zip(pts,normals)],
                    d+z*width*.5, rgb(color,k)) for v,z,k in profile], False, closed)

    def label(self, text, x, y, px, d, color, max_width=None):
        # Faces de lettrage en relief. Pas de parois invisibles par glyphe.
        curve = bpy.data.curves.new("Quicksand", "FONT")
        curve.font, curve.body, curve.resolution_u = font, text, 2
        curve.size = px * 1.37
        obj = bpy.data.objects.new("Gabarit", curve)
        bpy.context.collection.objects.link(obj)
        evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
        mesh = evaluated.to_mesh()
        lo = Vector((min(v.co.x for v in mesh.vertices), min(v.co.y for v in mesh.vertices)))
        hi = Vector((max(v.co.x for v in mesh.vertices), max(v.co.y for v in mesh.vertices)))
        center = (lo+hi)*.5
        scale = min(1, max_width / (hi.x-lo.x)) if max_width else 1
        base = len(self.verts)
        for v in mesh.vertices:
            self.vertex((x+(v.co.x-center.x)*scale, y-(v.co.y-center.y)*scale), d, color)
        for f in mesh.polygons:
            self.faces.append([base+i for i in f.vertices])
        evaluated.to_mesh_clear()
        bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.curves.remove(curve)

    def icon(self, name, x, y, size, d, color=INK, stroke=2.1):
        unit = size/24
        for e in icons[name]:
            a = e.attrib
            if e.tag.endswith("circle"):
                r = unit*float(a["r"])
                pts = oval(x+(float(a["cx"])-12)*unit, y+(float(a["cy"])-12)*unit, r, r, 20)
            else:
                pts = [(x+(float(u)-12)*unit, y+(float(v)-12)*unit)
                       for u,v in (s.split(",") for s in a["points"].split())]
            if "fill" in a:
                self.plate(pts, d, a["fill"])
            self.line(pts, stroke*unit, d+.15, color, not e.tag.endswith("polyline"))
            d += .32

    def finish(self, uv_rect=None):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.verts, [], self.faces)
        mesh.update()
        attr = mesh.color_attributes.new("Color", "BYTE_COLOR", "POINT")
        for entry, color in zip(attr.data, self.colors):
            entry.color = color
        mesh.color_attributes.active_color = attr
        # Repère continu des ombres de contact. Le verre réserve ses UV au portrait.
        x,y,w,h = uv_rect or (0,0,1670,940)
        layer = mesh.uv_layers.new()
        for loop in mesh.loops:
            v = self.verts[loop.vertex_index] + self.origin
            layer.data[loop.index].uv = ((v.x*100+835-x)/w, 1-(470-v.z*100-y)/h)
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        obj.location = self.origin
        mesh.materials.append(material)
        return obj


def dashboard():
    # Moulures du toit, pare-brise et montants.
    p = Part("Roof")
    p.box(-1100,-95,3870,139,23,1,DARK,10)
    p.box(-1100,-105,3870,138,20,9,"a41a27",12)
    p.line([(0,23),(1670,23)],3,10,RED)
    p.finish()
    for right in [False, True]:
        p = Part("RightPost" if right else "LeftPost")
        def at(x):
            return 1670-x if right else x
        p.plate([(at(-90),0),(at(82),0),(at(29),600),(at(75),680),(at(-90),680)], 2,RED)
        edge = [(at(x), y) for x,y in [(86,-10),(76,100),(30,530),(29,565),(34,591),(45,610),(83,634)]]
        for offset, width, color, d in [(-24,64,TRIM,7),(-18,37,RED,13),(0,17,DARK,20),(6,3,"845248",23)]:
            p.line([(x+(-offset if right else offset), y) for x,y in edge],width,d,color,relief=True)
        p.line([(at(14),0),(at(9),98),(at(-16),395)],12,21,"941c30",relief=True)
        p.line([(at(56),33),(at(51),100),(at(22),393)],4,26,"e27c56",relief=True)
        for x,y in [(49,70),(21,448)]:
            p.disk(at(x),y,6,26,TRIM,2,12)
            p.disk(at(x),y,4,29,"c88856",1,12)
        p.finish()
    p = Part("Dashboard")
    # Deux balais au repos sur la traverse basse, derrière la garniture.
    for x, y, slope in [(136,568,-9), (976,600,-11)]:
        p.line([(x-65,y+21),(x+31,y+8),(x+182,y)],10,-218,DARK,relief=True)
        p.line([(x+20,y+3),(x+378,y+slope)],8,-232,"181724",relief=True)
        p.line([(x+24,y+1),(x+373,y+slope-2)],1.9,-230,"867071")
        p.box(x+164,y-5,33,12,4,-213,DARK,2)
        p.disk(x-54,y+20,13,-212,TRIM,3,14)
    p.box(-1100,640,3870,500,40,4,SEA,20)
    p.box(-1100,634,3870,280,42,9,"09586a",22)
    p.box(-990,629,3650,277,49,15,GOLD,14)
    p.box(-980,616,3600,282,50,24,RED,16)
    p.box(-170,602,965,424,110,18,RED,38)
    p.box(-76,618,867,395,102,25,TRIM,20)
    p.box(-56,632,833,377,86,33,DARK,19)
    rim = [(-50,715),(-34,677),(-12,649),(23,627),(67,614),(125,606),(226,601),
           (423,596),(593,599),(685,605),(739,614),(779,631),(798,641),(880,640),
           (1100,634),(1340,630),(1540,632),(1600,636),(1647,645),(1685,679)]
    p.line(rim,34,41,"a71d34",relief=True)
    p.line([(x,y-6) for x,y in rim],12,44,"ed5554",relief=True)
    p.line([(x,y-10) for x,y in rim],2.2,45,"ffafa0")
    p.box(780,647,884,242,46,41,"741b2a",11,8)
    p.box(791,657,863,221,38,45,"201824",9,8)
    p.box(797,663,851,210,34,48,"3d3039",8,8)
    p.box(34,867,199,168,26,47,"181621",10)
    for i in range(7):
        p.box(49,876+i*13,166,9,4,52,"40343e",3,2)
    p.box(912,912,164,50,14,32,DARK,6)
    p.box(925,919,138,27,9,37,SHADE,4)
    for x in (856,1588):
        p.disk(x,929,13,31,"09434e",4,16)
        p.disk(x,928,10,36,"d4a674",4,16)
        p.line([(x-4,932),(x+4,924)],2,37,DARK)
    p.box(240,630,500,207,80,40,"4f3d41",12,8)
    p.box(248,635,484,191,74,45,"141622",12,8)
    p.box(256,641,468,177,70,50,"2d2932",12,8)
    for i, (x, y, r) in enumerate([(385,748,91),(609,743,80)]):
        p.disk(x,y,r+8,55,"18151f",7,52)
        p.disk(x,y,r,62,"ecb376",5,52)
        p.disk(x,y,r-5,64,"231c29",5,52)
        for tick in range(25):
            a = radians(150+tick*10)
            def radial(radius):
                return x+cos(a)*radius, y+sin(a)*radius
            major = tick%4 == 0
            color = "ff4630" if i and tick > 19 else CREAM
            p.line([radial(r-7),radial(r-(20 if major else 13))],3.7 if major else 1.9,66,color)
            if major:
                tx, ty = radial(r-33)
                p.label(str(tick//4*(1 if i else 20)),tx,ty-(6 if tick == 24 else 0),16,67,color)
        if i:
            p.box(x-10,y+17,19,24,4,68,CREAM,2,2)
            p.plate(rounded(x-6,y+21,11,8,2,2),69,DARK)
            p.line([(x+7,y+24),(x+14,y+35),(x+17,y+34),(x+17,y+22),(x+13,y+19)],2.3,69,CREAM)
        else:
            p.label("km/h",x,y+34,16,67,CREAM)
        needle = Part("Fuel" if i else "Speed",x,y,70)
        needle.disk(x,y,13,71,"140e1d",3,16)
        needle.plate([(x-9,y-4),(x+r-14,y-1.6),(x+r-14,y+1.6),(x-9,y+4)],73,"ff7209")
        needle.disk(x,y,8,77,"ff8c17",2,16)
        needle.finish()
    p.finish()


def wheel():
    x,y = 493,871
    p = Part("Wheel",x,y,115)
    p.line(oval(x,y,283,283,88),62,129,"402333",True,True)
    p.line(oval(x,y,287,287,88),45,131,"683e47",True,True)
    p.line(oval(x,y,309,309,88),3,120,"8e625e",True)
    for i in range(80):
        a = i*tau/80
        p.line([(x+266*cos(a+t),y+266*sin(a+t)) for t in (0,.039)],2.4,128,"bc7055")
    for a in (0, tau/4, tau/2):
        def local(dx, dy):
            return x+dx*cos(a)-dy*sin(a), y+dx*sin(a)+dy*cos(a)
        p.plate([local(60,-61),local(263,-33),local(265,30),local(70,36)],101,"6e4234")
        p.plate([local(60,-61),local(263,-33),local(263,12),local(80,15)],104,"e9ae73")
        p.line([local(65,-57),local(260,-31)],5,106,"ffdda5")
    for a in (radians(216), radians(324)):
        p.line([(x+r*cos(a),y+r*sin(a)) for r in (253,314)],5,132,"261626")
    p.disk(x,y,98,126,DARK,18,52)
    p.disk(x,y,91,141,WALNUT,18,52)
    p.finish()
    p = Part("Horn",x,y,151)
    for r,d,c,b in [(67,145,"291825",6),(61,154,GOLD,8),(53,157,"d32b28",5)]:
        p.disk(x,y,r,d,c,b,48)
    shape = [(x+dx,y+dy) for dx,dy in [(-47,12),(-26,-7),(-9,6),(12,-23),(48,6)]]
    p.plate(shape+[(x+47,y+12),(x+37,y+30),(x+21,y+43),(x,y+48),(x-20,y+44),(x-38,y+29)],159,SEA)
    p.plate(shape+[(x+47,y+17),(x+13,y-2),(x-7,y+15),(x-24,y+5),(x-46,y+18)],161,CREAM)
    p.finish()


def controls():
    # Deux glissières, la seconde s’arrête avant la touche d’alimentation.
    p = Part("Keybeds", 1223, 775, 55)
    for x,y,w in [(813,677,819), (813,777,696), (1511,777,121)]:
        p.box(x,y,w,97,20,53,SHADE,3,5)
    p.finish()
    for name,x,y,w,h,color,icon,text,px in [
        ("Play",821,683,217,84,"de5100","person","jouer",39),
        ("Coop",821,782,217,84,"00b2e8","group","coop",39),
        ("Load",1052,683,88,84,CREAM,"folder","",0),
        ("LoadCoop",1052,782,88,84,CREAM,"folder","",0),
        ("Workshop",1156,683,221,84,CREAM,"spanner","Garage",32),
        ("Hangar",1156,782,221,84,CREAM,"hangar","Hangar",32),
        ("Settings",1393,683,231,84,CREAM,"settings","Réglages",32),
        ("More",1393,782,108,84,CREAM,"","",0),
        ("Quit",1516,782,108,84,"ae273c","power","",0),
        ("Cinematic",821,683,319,84,"ffbb34","film","Mode cinématique",29),
        ("Help",1156,683,240,84,CREAM,"help","Comment jouer",28),
        ("Updates",1412,683,212,84,CREAM,"download","Mises à jour",28),
        ("Benchmark",821,782,319,84,CREAM,"gauge","Performances",31),
        ("Credits",1156,782,221,84,CREAM,"star","Crédits",32),
        ("Back",1393,782,108,84,"008c89","back","",0),
    ]:
        cx,cy = x+w/2, y+h/2
        r = 19 if w>200 else 14
        key = Part(name,cx,cy,67)
        key.plate(rounded(x,y+3,w,h+4,r,4),60,rgb(color,.43))
        key.box(x,y,w,h,r,70,color,5,5)
        ink = INK if color == CREAM or name == "Cinematic" else WHITE
        margin = 31 if px in (28,29) else (40 if name == "Settings" else 45)
        if icon:
            size = 33 if px in (28,29) else (45 if name == "Coop" else 40)
            key.icon(icon,x+margin if text else cx,cy,size,72,ink,2.6 if name in ("Quit","Back") else 2.1)
        if text:
            key.label(text,cx+(20 if margin == 31 else 26),cy,px,73,ink,w-margin-39)
        if name == "More":
            for dx,dy in [(36,7),(7,36)]:
                key.box(cx-dx/2,cy-dy/2,dx,dy,3,73,INK,1,3)
        key.finish()
    # Petit écran encastré et flèches latérales. La vignette provient de la flotte Godot.
    p = Part("Sockets")
    p.box(9,729,176,124,19,51,SHADE,5)
    p.box(29,645,171,84,19,51,SHADE,5)
    p.finish()
    p = Part("Selector",97,790,67)
    p.box(13,733,168,113,16,67,CREAM,5,5)
    p.box(36,740,122,71,11,69,"ad7548",4)
    p.box(38,742,118,67,10,71,"443041",3)
    p.plate(rounded(41,745,112,61,8),72,"b2ded7")
    p.plate([(42,793),(152,793),(152,800),(147,805),(48,805),(42,800)],72.2,"82b2ac")
    for s in (-1,1):
        p.line([(97+s*67,766),(97+s*75,775),(97+s*67,784)],5,73,INK)
    p.finish()
    p = Part("Lock",143,790,76)
    p.line([(137,787),(137,781),(139,777),(143,776),(147,777),(149,781),(149,787)],6,75,DARK)
    p.line([(137,787),(137,781),(139,777),(143,776),(147,777),(149,781),(149,787)],3,76,WHITE)
    p.box(131,784,24,19,4,77,DARK,2,3)
    p.box(133,786,20,15,3,79,GOLD,2,3)
    p.disk(143,792,3,80,INK,1,10)
    p.line([(143,793),(143,798)],3,81,INK)
    p.finish()


def guidance():
    p = Part("Guidance",114,685,60)
    p.box(33,648,163,75,15,59,"c78d59",5)
    p.box(34,648,161,71,15,63,CREAM,4)
    p.label("Guidage",100,664,21,65,INK)
    p.disk(159,664,9,65,"976244",2,18)
    p.disk(159,664,7,67,SHADE,1,18)
    p.disk(159,664,5.6,69,"475252",2,18)
    p.box(54,677,121,37,10,66,"8c5744",3)
    p.box(56,678,117,35,9,68,SHADE,3)
    p.finish()
    p = Part("GuideLamp",159,664,70)
    p.disk(159,664,6,70,"23fda3",1.8,20)
    p.disk(157.4,662,1.8,71,WHITE,.6,10)
    p.finish()
    # Bascule à deux ailes sur un axe vertical. Le côté enfoncé rentre
    # dans le logement, le chant opposé laisse voir la tranche de bakélite.
    p = Part("Rocker",114.5,695.5,69)
    def wing(x,y,w,h,r):
        ring = rounded(x,y,w,h,r,3)
        return ring[:4] + [(114.5,y+h)] + ring[4:12] + [(114.5,y)] + ring[12:]
    face = wing(66,684,97,23,5)
    p.skin([(wing(63,681,103,29,6),54,"201324"),
            (wing(61,680,107,31,7),72,"87556a"),
            (wing(64,682,101,27,6),76,"623e4f"),
            (face,77,"402635")],cap=False)
    p.plate(face[4:14],77,"502c43")
    p.plate(face[13:] + face[:5],77,"502c43")
    p.line(oval(86,695.5,6,6,16),2.6,78,CREAM,True)
    p.box(141,689,3,13,1.5,78,WHITE,.8,2)
    for x in (110,114.5,119):
        p.line([(x,687),(x,704)],2,78,"a07378",relief=True)
    for v in p.verts:
        v.y -= .21 * abs(v.x)
    p.finish()


def mirror():
    p = Part("Mirror",1411,116,82)
    p.box(1353,-32,102,92,16,24,"382630",9)
    p.box(1374,-27,60,78,9,38,"99644a",8)
    p.box(1179,25,464,182,70,69,"241724",14,9)
    p.box(1184,28,454,174,66,79,"65424a",10,9)
    p.box(1191,34,440,162,61,83,"201a24",9,9)
    p.line([(1254,31),(1532,31),(1580,32),(1601,38)],2,80,"c28872")
    p.finish()
    p = Part("Glass",1411,115,84)
    bounds = (1199,41,424,148)
    p.plate(rounded(*bounds,54,10),84,"95c8dc")
    p.finish(bounds)
    p = Part("Pine",1430,200,45)
    p.line([(1422,195),(1425,228),(1430,240),(1435,228),(1439,195)],4,42,"ffad25",relief=True)
    p.box(1422,289,16,36,5,46,"715338",4)
    for i, (w,y) in enumerate([(38,312),(33,292),(24,271)]):
        x = 1430
        d = 49+i*4
        points = [(x-w,y-5),(x-4,y-34),(x+3,y-34),(x+w,y-5),(x+w-1,y),(x-w+2,y)]
        p.plate(points,d-2,"123f32")
        p.plate([(px,py-3) for px,py in points],d,["28723d","43963e","7cb338"][i])
        p.plate([(x-2,y-36),(x+w-3,y-6),(x+10,y-9)],d+.5,"a5c43e")
        p.line([(x-w+3,y-10),(x-4,y-36)],2,d+1,"b0d053")
    p.disk(1430,240,5,65,GOLD,2,12)
    p.finish()


def papers():
    p = Part("Visor",428,29,90)
    p.box(49,-164,758,263,38,96,"d58722",13,8)
    p.box(50,-180,757,272,40,107,"eebc85",18,8)
    p.line([(78,77),(115,82),(684,82),(775,78)],3,108,"ffd09e")
    for x,c in [(581,SEA),(639,RED)]:
        p.plate([(x,-80),(x+46,-80),(x-29,86),(x-76,86)],109,c)
    p.box(311,-150,72,250,10,114,DARK,6)
    p.box(318,-151,58,248,7,118,WALNUT,4)
    p.line(rounded(311,71,71,26,6,3),6,123,"a2623a",True,True)
    p.line([(316,78),(376,78)],4,126,GOLD)
    p.finish().rotation_euler.y = radians(2.4)
    for first in (True,False):
        x,y,w,h = (79,52,702,110) if first else (108,124,626,80)
        p = Part("Objectives" if first else "Ranking",x+w/2,y,63 if first else 50)
        d = 64 if first else 47
        p.box(x,y,w,h,7,d,"ffcb5c" if first else "fff0da",5)
        p.icon("crown" if first else "trophy",341 if first else 333,126 if first else 182,
               44 if first else 32,d+1,"b86a0d",1.65)
        p.label("Objectifs" if first else "Classement",475 if first else 460,126 if first else 182,
                41 if first else 34,d+2,INK)
        p.finish()
    p = Part("ObjectiveSheet",410,100,183)
    p.box(55,83,730,497,21,174,"c98428",9)
    p.box(40,76,734,502,19,183,"ffce68",9,8)
    p.line([(71,111),(66,521),(67,548)],2,185,"ffd991")
    p.finish()
    p = Part("RankingSheet",765,100,191)
    p.box(114,95,1300,615,31,180,"e79421",12,8)
    p.box(116,94,1296,608,30,188,"ffb938",10,8)
    p.box(143,130,1244,557,23,194,"c58039",9)
    p.box(144,127,1242,555,22,201,"fff0d9",8)
    for x,s in [(144,1),(1386,-1)]:
        p.plate([(x,605),(x+s*78,683),(x+s*8,683),(x,675)],202,"ef9a14")
        p.line([(x,605),(x+s*78,683)],3,204,"ffda71")
    for x in [282,1148]:
        p.line(rounded(x,94,25,58,11,5),7,210,"9b5311",True,True)
        p.line(rounded(x,93,25,58,11,5),4,212,GOLD,True,True)
    p.finish()


coachwork.build(Part("Coachwork"))
dashboard()
wheel()
controls()
guidance()
mirror()
papers()
# Les variantes et les panneaux sont pilotés dans Godot.
for name, degrees in [("Speed", 258), ("Fuel", 314)]:
    bpy.data.objects[name].rotation_euler.y = radians(degrees)
for name in ("GuideLamp","Lock","ObjectiveSheet","RankingSheet","Cinematic","Help","Updates","Credits","Benchmark","Back"):
    bpy.data.objects[name].hide_set(True)
if "--" in sys.argv:
    camera = bpy.data.cameras.new("Poste de conduite")
    camera.type = 'ORTHO'
    camera.ortho_scale = 16.7
    view = bpy.data.objects.new("Camera", camera)
    bpy.context.collection.objects.link(view)
    view.location.y = -5
    view.rotation_euler.x = radians(90)
    scene = bpy.context.scene
    scene.camera = view
    scene.render.resolution_x, scene.render.resolution_y = 1670, 940
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "VERTEX"
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            area.spaces.active.region_3d.view_perspective = "CAMERA"
            area.spaces.active.shading.color_type = "VERTEX"
            area.spaces.active.overlay.show_overlays = False
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(sys.argv[sys.argv.index("--")+1]).resolve()), compress=True)
    bpy.data.objects.remove(view, do_unlink=True)
print("Cockpit:",len(bpy.context.scene.objects),"objects,",
      sum(len(obj.data.loop_triangles) for obj in bpy.context.scene.objects),"triangles")
bpy.ops.export_scene.gltf(filepath=str(PROJECT / "assets/cockpit.glb"), export_format="GLB",
                          export_animations=False, export_vertex_color="ACTIVE",
                          export_cameras=False, export_lights=False, export_yup=True)
