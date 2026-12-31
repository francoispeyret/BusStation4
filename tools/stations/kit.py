"""Pièces en mètres, quai à Z = 0. Le voyageur regarde vers +Y."""
from collections import defaultdict
from contextlib import contextmanager
from itertools import product
from math import cos, sin, tau, pi

from mathutils import Vector, Matrix, Euler

parts = defaultdict(list)
_part = "Charpente"


@contextmanager
def group(name):
    global _part
    old, _part = _part, name
    try:
        yield
    finally:
        _part = old


def mesh(verts, faces, color):
    faces = list(faces)
    colors = [color] * len(faces) if isinstance(color, str) else list(color)
    if len(faces) != len(colors):
        raise ValueError("Il faut une couleur par face")
    parts[_part].append(([tuple(p) for p in verts], faces, colors))


def _block(pos, size, color, bevel, axes):
    r = [abs(v) / 2 for v in size]
    cut = min(bevel, min(r) * .85)
    points, faces, ids = [], [], {}
    for corner in product([-1, 1], repeat=3):
        for axis in range(3):
            if cut or axis == 0:
                q = [s * (r[i] - (cut if i != axis else 0)) for i, s in enumerate(corner)]
                points.append(Vector(pos) + axes @ Vector(q))
            ids[corner, axis] = len(points) - 1
        if cut:
            faces.append(tuple(ids[corner, i] for i in range(3)))
    for i in range(3):
        j, k = (i + 1) % 3, (i + 2) % 3
        def corner(a, b, c):
            p = [0, 0, 0]
            p[i], p[j], p[k] = a, b, c
            return tuple(p)
        for side in (-1, 1):
            faces.append([ids[corner(side, u, v), i] for u, v in
                          [(-1, -1), (1, -1), (1, 1), (-1, 1)]])
            if cut:
                for t in (-1, 1):
                    a, b = corner(side, t, -1), corner(side, t, 1)
                    faces.append((ids[a, i], ids[b, i], ids[b, j], ids[a, j]))
    mesh(points, faces, color)


def box(pos, size, color, bevel=0, rot=(0, 0, 0)):
    _block(pos, size, color, bevel, Euler(rot).to_matrix())


def _axes(delta):
    z = delta.normalized()
    x = Vector((0, 1, 0)).cross(z)
    if x.length < .0001:
        x = Vector((1, 0, 0))
    x.normalize()
    return Matrix((x, z.cross(x), z)).transposed()


def beam(a, b, w, d, color, bevel=0):
    delta = Vector(b) - Vector(a)
    _block((Vector(a) + Vector(b)) / 2, (w, d, delta.length), color, bevel, _axes(delta))


def tube(a, b, r, color, n=8, r2=None):
    if r2 is None:
        r2 = r
    axes = _axes(Vector(b) - Vector(a))
    circle = [axes @ Vector((cos(tau*i/n), sin(tau*i/n), 0)) for i in range(n)]
    points = [Vector(p) + u * radius for p, radius in [(a, r), (b, r2)] for u in circle]
    faces = [list(reversed(range(n))), list(range(n, 2*n))]
    faces += [(i, (i+1) % n, n+(i+1) % n, n+i) for i in range(n)]
    mesh(points, faces, color)


def cyl(pos, r, h, color, n=12, r2=None):
    dz = Vector((0, 0, h/2))
    tube(Vector(pos)-dz, Vector(pos)+dz, r, color, n, r2)


def ball(pos, r, color, n=8):
    a, b, c = (r, r, r) if isinstance(r, (int, float)) else r
    rings = max(3, n//2)
    verts = [(0, 0, -c)]
    for j in range(1, rings):
        angle = pi * (j / rings - .5)
        for i in range(n):
            t = tau * i / n
            verts.append((a*cos(t)*cos(angle), b*sin(t)*cos(angle), c*sin(angle)))
    top = len(verts)
    verts.append((0, 0, c))
    faces = []
    for i in range(n):
        k, l = i+1, 1+(i+1) % n
        faces.append((0, l, k))
        for _ in range(rings-2):
            faces.append((k, l, l+n, k+n))
            k, l = k+n, l+n
        faces.append((k, l, top))
    mesh([Vector(pos)+Vector(p) for p in verts], faces, color)


def glass(verts):
    with group("Vitrage"):
        mesh(verts, [tuple(range(len(verts)))], "~#7acddd")


def pendant(x, y, z, length=.40, style="bell", metal="#824a27", r=.16):
    with group("Suspensions"):
        bottom = z - length
        light = "!#ffcf6a"
        h = min(r*1.50, length*.78)
        tip = bottom+h
        cyl((x,y,z-.016), r*.44, .042, metal, 8)
        cyl((x,y,(tip+z)/2), .016, z-tip+.04, metal, 7)
        cyl((x,y,tip), r*.34, .05, metal, 8)
        if style == "cube":
            box((x,y,bottom+h*.5), (r*1.55, r*1.55, h), "!#ffe1a0", .018)
        elif style == "bell":
            cyl((x,y,bottom+h*.70), r*.67, h*.64, metal, 12, r*.38)
            cyl((x,y,bottom+h*.37), r, h*.22, metal, 12, r*.65)
            cyl((x,y,bottom+h*.25), r*.94, h*.06, light)
            ball((x,y,bottom+h*.24), r*.40, "!#fff7c0")
        elif style == "crystal":
            cyl((x,y,bottom+h*.27), .01, h*.54, light, 6, r*.86)
            cyl((x,y,bottom+h*.76), r*.86, h*.48, "!#ffe193", 6, r*.29)
        elif style == "acorn":
            cyl((x,y,bottom+h*.23), .015, .46*h, light, 9, r*.78)
            cyl((x,y,bottom+h*.56), r*.78, .23*h, "!#ffdb76", 9, r*.71)
            cyl((x,y,bottom+h*.81), r*.96, .36*h, metal, 10, r*.36)
            cyl((x,y,bottom+h*.66), r, .032, metal, 10)
        elif style == "globe":
            ball((x,y,bottom+h*.50), (r,r,h*.57), "!#ffe69a", 12)
        else:
            basket = style == "basket"
            n = 4 if style == "lantern" else 10
            cyl((x,y,bottom+.86*h), r, .29*h, metal, n, .34*r)
            cyl((x,y,bottom+.12*h), r*.62, .14*h, metal, n, r*.84)
            cyl((x,y,bottom+.44*h), r*.53, .59*h, light, n, r*.76)
            for i in range(n):
                t = tau * i/n
                start = (x+r*.75*cos(t), y+r*.75*sin(t), bottom+.14*h)
                for dt in ((-.81, .81) if basket else (0,)):
                    end = (x+r*.91*cos(t+dt), y+r*.91*sin(t+dt), bottom+.74*h)
                    tube(start, end, .009 if not basket else .015, metal, 5)
            if style == "cage":
                cyl((x,y,bottom+.44*h), r*.80, .018, metal, 10)


def bench(wood, metal, x=-.52, y=.43, w=2.24, style="slats"):
    with group("Banc"):
        rustic = style in ("rustic", "log")
        city = style == "city"
        for u in (-.424, 0, .424):
            a = x + w*u
            if rustic:
                cyl((a,y,.195), .158, .39, metal, 7, .125)
            elif city:
                cyl((a,y,.039), .107, .075, metal)
                cyl((a,y,.22), .056, .37, metal)
            else:
                for s in (-1, 1):
                    beam((a,y+s*.20,.005), (a,y+s*.14,.38), .092,.09, metal, .009)
            box((a,y,.385), (.11,.495,.078), metal, .009)
            beam((a,y+.213,.38), (a,y+.305,1.01), .073,.072, metal)
        for i in range(3):
            if city:
                cx = x+(i-1)*w/3
                box((cx,y,.452),(w/3-.016,.53,.105),wood,.035)
                box((cx,y+.216,.736),(w/3-.016,.10,.55),wood,.045,(-.138,0,0))
            else:
                box((x,y+.17*(i-1),.456), (w,.162,.083), wood,.012)
                if style == "cushion":
                    box((x+w*(i-1)/3,y,.545),(w/3-.014,.53,.102),"#2c37b1",.036)
                if style not in ("curved", "rustic", "log"):
                    box((x,y+.22+.022*i,.646+.157*i),(w,.07,.143),wood,.012,(-.14,0,0))
                    for s in (-1,1):
                        a = x+w*.424*s
                        tube((a,y+.17+.022*i,.646+.157*i), (a,y+.2+.022*i,.646+.157*i),
                             .016,"#eeb75b",6)
        if rustic or style == "curved":
            heights = [.932,.987,1.034,1.075,1.084,1.075,1.034,.987,.932]
            if rustic:
                heights = [1.01,.971,1.024,.986,1.02,1.082,1.038,1.002,1.049]
            verts = []
            for i, h in enumerate(heights):
                a = x+w*(i/8-.5)
                for dy, dz in [(.18,.585),(.28,.585),(.33,h),(.23,h)]:
                    verts.append((a,y+dy,dz))
            faces = [(4*i+j,4*i+(j+1)%4,4*i+(j+1)%4+4,4*i+j+4)
                     for i in range(8) for j in range(4)]
            mesh(verts, faces+[(0,1,2,3),(32,33,34,35)], wood)
        if style in ("arms","city","curved","cushion"):
            for u in ([-.47,-.157,.157,.47] if style == "arms" else [-.47,.47]):
                a = x+u*w
                rail = [(a,y-.17,.399),(a,y-.17,.635),(a,y-.108,.70),(a,y+.20,.70)]
                for p, q in zip(rail, rail[1:]):
                    beam(p,q,.07,.074,metal,.011)


def board(frame, x=1.18, y=.73, z=1.42, w=.92, h=1.32, legs=False):
    """Le schéma de ligne reste lisible de loin, sans texte matriciel."""
    with group("Horaires"):
        if legs:
            for s in (-1,1):
                box((x+s*.37*w,y,(z-h*.5)/2),(.063,.06,z-h*.5),frame)
                box((x+s*.37*w,y,.034),(.123,.14,.068),frame,.009)
        box((x,y,z),(w,.12,h),frame,.032)
        box((x,y-.061,z),(w-.098,.012,h-.103),"!#ffe5ae",.004)
        box((x,y-.073,z+h*.445),(.50*w,.029,.026),"!#fff6d8")
        for i, color in enumerate(["!#d64c34","!#27659a","!#339267","!#893f9b"]):
            line = z+h*(.308-.119*i)
            points = [(x+u*w,y-.074,line+v*h) for u,v in
                      [(-.347,0),(-.19,0),(-.087,.044),(.135,.044),(.20,.00),(.342,.00)]]
            if i%2:
                points = [(a,b,2*line-c+.041*h) for a,b,c in points]
            for a,b in zip(points,points[1:]):
                beam(a,b,.025,.009,color)
            for a,b,c in points[::2]+[points[-1]]:
                tube((a,b+.004,c),(a,b-.004,c),.032,color,8)
                tube((a,b-.004,c),(a,b-.007,c),.014,"!#fff3cc",8)
            row = z-h*(.154+i*.071)
            box((x-.335*w,y-.074,row),(.077*w,.009,.031),color)
            for j in range(3):
                box((x+w*(j*.208-.139),y-.074,row),(.141*w,.009,.021),"!#68504a")
        for u,v in product([-1,1],repeat=2):
            a, b = x+u*(w/2-.029), z+v*(h/2-.031)
            tube((a,y-.062,b),(a,y-.07,b),.016,"#eeb664",6)


def sign():
    with group("Poteau"):
        ink = "#18475b"
        brass = "#dcac5c"
        cyl((-.51,0,1.46),.055,2.91,ink,10)
        for z,r,h,col in [(.04,.152,.08,ink),(.14,.10,.16,ink),(.23,.092,.03,brass),
                          (2.31,.078,.045,brass),(2.87,.078,.045,brass)]:
            cyl((-.51,0,z),r,h,col,10)
        ball((-.51,0,2.97),.082,ink)
        box((0,0,2.59),(1.085,.132,.536),ink,.045)
        for side in (-1,1):
            box((0,side*.067,2.59),(1.02,.012,.481),brass,.009)
            box((0,side*.075,2.59),(.995,.008,.454),"#17475e",.004)
