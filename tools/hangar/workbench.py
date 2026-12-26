"""Accessoires de l'atelier. En mètres, mur à Y=0, sol à Z=0, face vers -Y."""

from math import cos, sin, tau

import bpy
from mathutils import Matrix, Vector


# Teintes sRGB. Les métaux peints gardent le brillant de leur émail.
FINISH = {
    "acier": ("b6c8d7", .42, .37), "alu": ("e2e8e4", .36, .34),
    "ardoise": ("485370", .16, .6), "nuit": ("282c45", .12, .57),
    "gomme": ("171c30", 0, .86), "bleu": ("2c638b", .18, .4),
    "turquoise": ("42b4af", .1, .41), "vermillon": ("da3443", .16, .41),
    "carmin": ("ad2538", .12, .49), "laque": ("fa5250", .14, .39),
    "jaune": ("ffb746", .13, .45), "or": ("ffba33", .46, .32),
    "laiton": ("cc7727", .37, .34), "reflet": ("ffe59a", .35, .29),
    "noyer": ("69393a", 0, .74), "bois": ("ac623d", 0, .76),
    "pin": ("d68b51", 0, .7), "miel": ("eaab60", 0, .74),
    "cuir": ("894534", 0, .73), "papier": ("ffe7c0", 0, .79),
}


def _material(finish):
    name = "Atelier-" + finish
    if name not in bpy.data.materials:
        mat = bpy.data.materials.new(name)
        color, metal, rough = FINISH[finish]
        rgba = tuple((int(color[i:i+2], 16)/255)**2.2 for i in (0, 2, 4)) + (1,)
        mat.diffuse_color, mat.metallic, mat.roughness = rgba, metal, rough
        inputs = mat.node_tree.nodes["Principled BSDF"].inputs
        inputs["Base Color"].default_value = rgba
        inputs["Metallic"].default_value = metal
        inputs["Roughness"].default_value = rough
    return bpy.data.materials[name]


class _Parts:
    """Regroupe les solides en un maillage par finition et par meuble."""

    def __init__(self):
        self.data = {}

    def add(self, finish, rings):
        verts, faces = self.data.setdefault(finish, ([], []))
        count = len(rings[0])
        base = len(verts)
        faces.append(list(reversed(range(base, base+count))))
        for ring in rings:
            start = len(verts)
            verts.extend(ring)
            if start != base:
                for i in range(count):
                    a, b = start+i, start+(i+1) % count
                    faces.append((a-count, b-count, b, a))
        faces.append(list(range(start, start+count)))

    def profile(self, finish, at, points, depth, angle=0):
        # Contour antihoraire vu de face, extrudé vers la caméra.
        pos, rot = Vector(at), Matrix.Rotation(angle, 3, 'Y')
        rings = [[pos + rot @ Vector((x, y, z)) for x, z in points]
                 for y in (depth/2, -depth/2)]
        if sum(x*points[i-1][1] - z*points[i-1][0] for i, (x, z) in enumerate(points)) > 0:
            rings = [ring[::-1] for ring in rings]
        self.add(finish, rings)

    def box(self, finish, at, size, bevel=0, angle=0):
        x, y, z = (s/2 for s in size)
        c = min(bevel, x*.85, y*.85, z*.85)
        if c:
            outline = [(-x+c, -z), (x-c, -z), (x, -z+c), (x, z-c),
                       (x-c, z), (-x+c, z), (-x, z-c), (-x, -z+c)]
        else:
            outline = [(-x, -z), (x, -z), (x, z), (-x, z)]
        self.profile(finish, at, outline, y*2, angle)

    def turned(self, finish, at, section, sides=10, axis=(0, 0, 1)):
        pos, rot = Vector(at), Vector(axis).to_track_quat("Z", "Y")
        circle = [(cos(tau*i/sides), sin(tau*i/sides)) for i in range(sides)]
        self.add(finish, [[pos + rot @ Vector((r*x, r*y, h)) for x, y in circle]
                          for h, r in section])

    def rod(self, finish, a, b, r, sides=8):
        v = Vector(b) - Vector(a)
        self.turned(finish, a, ((0, r), (v.length, r)), sides, v)

    def pin(self, finish, x, y, z, r, depth):
        self.rod(finish, (x, y, z), (x, y-depth, z), r)

    def finish(self, name):
        for finish, (verts, faces) in self.data.items():
            label = name + "-" + finish
            mesh = bpy.data.meshes.new(label)
            mesh.from_pydata(verts, [], faces)
            mesh.materials.append(_material(finish))
            mesh.update()
            bpy.context.collection.objects.link(bpy.data.objects.new(label, mesh))


def _spanner(p, x, size, angle):
    # Fourches opposées et gorge frappée dans le manche.
    head = [(-.059, .33), (-.143, .395), (-.164, .49), (-.133, .567),
            (-.079, .599), (-.079, .487), (0, .445), (.079, .487),
            (.079, .599), (.133, .567), (.164, .49), (.143, .395), (.059, .33)]
    z = 4.12-.49*size
    shape = [(u*size, v*size) for u, v in head + [(-a, -b) for a, b in head]]
    p.profile("alu", (x, -.24, z), shape, .081, angle)
    p.box("acier", (x, -.281, z), (.056*size, .01, .62*size), .018, angle)
    p.pin("nuit", x+sin(angle)*.49*size, -.14, 4.12, .04, .18)


def _pliers(p, x, color, spread):
    for side in (-1, 1):
        outline = [(0, .009), (.11, -.16), (.103, -.34), (.136, -.47),
                   (.22, -.43), (.192, -.31), (.20, -.13), (.064, .052)]
        p.profile(color, (x, -.245, 2.45), [(side*u*spread, v) for u, v in outline], .11)
        jaw = [(-.036, -.08), (.049, -.08), (.119, .117), (.083, .31),
               (.026, .31), (.036, .153), (-.07, .053)]
        p.profile("ardoise", (x, -.25, 2.45), [(side*u, v) for u, v in jaw], .081)
        p.pin("nuit", x+.128*side, -.144, 2.49, .03, .17)
    p.pin("acier", x, -.28, 2.45, .076, .032)


def _drill(p, x, z, color, scale):
    def part(finish, dx, dz, w, d, h, cut=.02, angle=0):
        p.box(finish, (x+dx*scale, -.295, z+dz*scale),
              (w*scale, d*scale, h*scale), cut, angle)

    part("nuit", .095, -.272, .22, .212, .506, .032, -.22)
    part(color, .156, -.277, .116, .233, .31, .038, -.22)
    part("vermillon", -.057, -.176, .08, .11, .131)
    part("gomme", .122, -.519, .392, .285, .161, .035)
    part(color, .122, -.489, .39, .29, .065)
    part(color, 0, 0, .635, .276, .316, .076)
    for i in range(3):
        part("nuit", .129+.05*i, .044, .024, .289, .112, 0, .24)
    for offset, extent, r, finish in [(.29, .448, .13, "nuit"), (.43, .582, .084, "jaune"),
                                       (.56, .721, .033, "acier")]:
        p.rod(finish, (x-offset*scale, -.295, z), (x-extent*scale, -.295, z), r*scale)
    for dx in (-.241, .264):
        p.pin("nuit", x+dx*scale, -.144, z-.164*scale, .04, .26)


def bench():
    p = _Parts()
    p.box("noyer", (0, -.063, 3.075), (5.6, .126, 2.85), .044)
    p.box("bois", (0, -.124, 3.075), (5.39, .044, 2.64))
    for side in (-1, 1):
        p.box("pin", (side*2.72, -.115, 3.075), (.16, .16, 2.85), .024)
        p.box("pin", (0, -.115, 3.075+side*1.35), (5.31, .16, .15))
        for z in (1.75, 4.4):
            p.pin("ardoise", side*2.72, -.187, z, .044, .025)
    for i, x in enumerate((-2.28, -1.78, -1.32, -.90, -.515, -.166, .15)):
        _spanner(p, x, 1.03-i*.073, (.028, -.034, .012)[i % 3])
    for x, color, spread in ((-2.27, "vermillon", .78), (-1.75, "nuit", 1.16), (-1.15, "bleu", 1)):
        _pliers(p, x, color, spread)
    # Râtelier de tournevis, marteaux et perceuses à batterie.
    p.box("noyer", (-.016, -.24, 2.436), (1.44, .213, .089), .014)
    for i, color in enumerate(("vermillon", "jaune", "turquoise", "bleu")):
        x = -.552+.356*i
        p.turned("nuit", (x, -.265, 2.47), [(0, .085), (.051, .098), (.12, .076),
                                                 (.324, .114), (.47, .11), (.524, .067)])
        p.rod(color, (x, -.265, 2.47), (x, -.265, 2.57), .103)
        p.rod("acier", (x, -.265, 2.401), (x, -.265, 1.92+.04*i), .025)
    for i, color in enumerate(("carmin", "bleu", "nuit")):
        x = .565+.344*i
        p.box("miel", (x, -.239, 3.766), (.083, .102, .73), .015)
        p.box("nuit", (x, -.239, 3.51), (.102, .128, .27), .024)
        p.box("ardoise", (x, -.245, 4.008), (.258, .169, .206), .02)
        p.box(color, (x-.119, -.245, 4.008), (.066, .181, .219), .02)
        p.pin("nuit", x+.074, -.143, 3.88, .036, .162)
    _drill(p, 2.196, 3.824, "bleu", 1.075)
    _drill(p, 1.536, 2.716, "alu", 1.025)
    p.box("nuit", (2.247, -.241, 2.447), (.458, .184, .52), .084)
    p.pin("jaune", 2.247, -.329, 2.482, .14, .045)
    p.pin("nuit", 2.247, -.365, 2.482, .072, .023)

    # Caissons et plateau en hêtre.
    p.box("noyer", (0, -.55, 1.178), (5.4, 1.1, .164), .024)
    p.box("pin", (0, -.55, 1.243), (5.4, 1.1, .074), .012)
    p.box("cuir", (0, -.178, .421), (4.62, .153, .24))
    for side in (-1, 1):
        x = side*1.79
        p.box("nuit", (x, -.534, .115), (1.14, .81, .23))
        p.box("ardoise", (x, -.517, .62), (1.295, .966, 1.014), .042)
        for i in range(3):
            z = .317+i*.31
            p.box("bois", (x, -1, z), (1.134, .069, .276), .022)
            p.box("nuit", (x, -1.051, z+.032), (.445, .065, .087), .021)
            p.box("acier", (x, -1.076, z+.05), (.41, .04, .045))
        for offset in (-.595, .595):
            p.box("nuit", (x+offset, -.991, .628), (.063, .065, .97))

    # Pots de peinture cerclés, chiffon, boîte de forets et étau.
    for x, y, r, h, color in [(-2.01, -.478, .193, .36, "carmin"), (-1.69, -.722, .131, .211, "papier"),
                               (-.364, -.468, .144, .32, "turquoise")]:
        p.rod(color, (x, y, 1.29), (x, y, 1.28+h), r, 12)
        for z in (1.28, 1.28+h-.032):
            p.rod("acier", (x, y, z), (x, y, z+.035), r+.009, 12)
    p.box("papier", (.321, -.771, 1.293), (.74, .411, .026))
    p.box("bleu", (-.81, -.541, 1.37), (.448, .394, .18), .022)
    for i in range(4):
        x = -.968+.107*i
        p.rod("acier", (x, -.552, 1.45), (x-.015*i, -.535, 1.642-.038*i), .035)
    p.box("bleu", (1.918, -.712, 1.338), (.665, .53, .116), .032)
    p.box("bleu", (1.931, -.753, 1.493), (.586, .384, .247), .051)
    for x in (1.69, 2.134):
        p.box("nuit", (x, -.758, 1.601), (.158, .364, .241), .026)
        p.box("acier", (x, -.758, 1.727), (.18, .373, .074))
    p.rod("acier", (2.184, -.789, 1.503), (2.44, -.789, 1.503), .054)
    p.rod("alu", (2.39, -1.031, 1.427), (2.39, -.691, 1.545), .022)
    p.finish("Etabli")


def _cup(p, x, z, h, body):
    # Coupe creuse à pied, lèvre ourlée et deux anses ajourées.
    def piece(color, shape):
        p.turned(color, (x, -.33, z), [(a*h, b*h) for a, b in shape], 12)

    p.box("nuit", (x, -.33, z+.073*h), (.452*h, .338*h, .146*h), .022)
    p.box("or", (x, -.33-.173*h, z+.073*h), (.256*h, .022, .078*h))
    piece("laiton", [(.144, .201), (.222, .173), (.282, .064), (.405, .052)])
    piece(body, [(.359, .061), (.44, .132), (.596, .212), (.753, .235), (.95, .247)])
    piece("reflet", [(.943, .247), (.96, .273), (1, .273), (1, .212), (.935, .21)])
    for side in (-1, 1):
        loop = [(.219, .916), (.357, .916), (.42, .849), (.395, .711), (.32, .613),
                (.199, .555), (.19, .611), (.284, .662), (.339, .739), (.349, .837),
                (.328, .861), (.219, .861)]
        p.profile(body, (x, -.33, z), [(side*u*h, v*h) for u, v in loop], .071*h)


def trophies():
    p = _Parts()
    for x in (-1.154, 1.154):
        for y in (-.055, -.59):
            p.box("ardoise", (x, y, 1.639), (.134, .11, 3.278), .019)
            p.box("nuit", (x, y, .085), (.142, .109, .17), .014)
    for z in (.255, 1.275, 2.274, 3.223):
        p.box("nuit", (0, -.325, z-.058), (2.45, .65, .116))
        p.box("bois", (0, -.325, z-.017), (2.45, .65, .042))
        for x in (-1.154, 1.154):
            p.pin("acier", x, -.638, z-.074, .024, .012)
    _cup(p, .49, 3.223, 1.177, "or")
    _cup(p, -.387, 3.223, .698, "or")
    _cup(p, -.884, 3.223, .515, "laiton")
    for row, height in enumerate((2.274, 1.275)):
        for i in range(4):
            _cup(p, -.836+i*.55, height, (.446, .578, .603, .494)[(i+row) % 4],
                 ("or", "laiton", "or", "or")[i])
    for x in (-.531, .531):
        p.box("bois", (x, -.318, .612), (.991, .54, .71), .026)
        p.box("pin", (x, -.32, 1.001), (1.014, .578, .068))
        p.box("papier", (x-.202, -.592, .661), (.39, .015, .225))
    p.finish("Palmares")


def cart():
    p = _Parts()
    for x in (-.631, .631):
        for y in (-.143, -.677):
            p.rod("gomme", (x, y+.05, .109), (x, y-.05, .109), .109, 12)
            p.pin("ardoise", x, y-.049, .109, .067, .015)
            p.box("nuit", (x, y-.066, .18), (.091, .022, .178), .019)
            p.pin("acier", x, y-.072, .109, .027, .014)
    p.box("carmin", (0, -.41, .488), (1.48, .705, .519), .036)
    p.box("nuit", (0, -.41, .252), (1.514, .789, .071), .017)
    p.box("gomme", (0, -.41, .737), (1.544, .813, .045))
    for i in range(2):
        z = .379+.21*i
        p.box("vermillon", (0, -.753, z), (1.367, .062, .192), .017)
        p.box("nuit", (0, -.787, z+.034), (1.196, .02, .056))
        p.box("acier", (0, -.803, z+.056), (1.196, .033, .031))
    # Bac creux, plis du bord supérieur, poignée gainée et douilles.
    p.box("carmin", (0, -.41, .769), (1.55, .82, .046))
    for y in (-.035, -.785):
        p.box("vermillon", (0, y, .851), (1.55, .064, .186), .012)
        p.box("laque", (0, y, .937), (1.55, .069, .017))
    for side in (-1, 1):
        p.box("vermillon", (side*.751, -.41, .851), (.048, .71, .186))
        p.box("laque", (side*.751, -.41, .937), (.048, .71, .017))
        p.box("ardoise", (side*.762, -.41, .768), (.026, .209, .111), .012)
        p.box("nuit", (side*.238, -.402, .912), (.081, .091, .285), .02)
    p.box("gomme", (0, -.402, 1.029), (.561, .103, .082), .025)
    for i in range(5):
        x = -.551+.112*i
        p.turned("acier", (x, -.202, .792), [(0, .046), (.19, .046), (.19, .03), (.135, .03)], 8)
    p.rod("nuit", (.228, -.54, .827), (.611, -.235, .86), .042)
    p.rod("jaune", (.446, -.366, .846), (.652, -.2, .863), .059)
    p.finish("Servante")
