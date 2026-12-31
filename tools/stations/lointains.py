"""Abris de la grande ville au port. Dimensions en mètres, chaussée vers -Y."""

from math import cos, pi, sin, tau

from kit import ball, beam, bench, board, box, cyl, glass, mesh, pendant, tube


def _loft(rings, color, end=None):
    """Relie des sections fermées orientées dans le sens de la progression."""
    n = len(rings[0])
    verts = [point for ring in rings for point in ring]
    offset = len(verts) - n
    faces = [tuple(reversed(range(n))), tuple(range(offset, len(verts)))]
    colors = [end or color] * 2
    for i in range(len(rings) - 1):
        for j in range(n):
            a, b = i * n + j, i * n + (j + 1) % n
            faces.append((a, b, b + n, a + n))
            colors.append(color(i, j) if callable(color) else color)
    mesh(verts, faces, colors)


def _prism(points, y, depth, color):
    """Prisme de profil XZ, face avant dans le sens trigonométrique."""
    _loft([[(x, y + delta, z) for x, z in points]
           for delta in (depth / 2, -depth / 2)], color)


def _radial(n):
    return [tau * i / n for i in range(n)]


def _plate(x, y, z, r, h, color):
    cyl((x, y, z), r, h, color, 16)


def city():
    teal, light, dark = '#0c636c', '#348b91', '#123e4d'
    chrome, glint = '#9babbc', '#e7e2cf'
    # Tôle galbée. Le profil de l'auvent devient celui de la paroi droite.
    path = [(-1.69, 2.64, 0, 1, -1.14, 1.14)]
    for i in range(10):
        a = i * pi / 18
        path.append((1.50 + .535 * sin(a), 2.105 + .535 * cos(a),
                     sin(a), cos(a), -1.14, 1.14))
    path.extend([(2.035, 1.86, 1, 0, -1.06, 1.14),
                 (2.035, .23, 1, 0, -.735, 1.14),
                 (2.035, 0, 1, 0, -.67, 1.14)])
    cap = [(-2.20 + .51 * (1 - cos(a)), 2.64, 0, 1,
            -.63 - .51 * sin(a), .63 + .51 * sin(a))
           for a in (pi * i / 14 for i in range(7))]
    sections = []
    for x, z, nx, nz, front, rear in cap + path:
        outline = [(front + .04, -.17), (rear - .04, -.17), (rear, -.13),
                   (rear, .12), (rear - .05, .17), (front + .05, .17),
                   (front, .12), (front, -.13)]
        sections.append([(x + nx * dz, y, z + nz * dz) for y, dz in outline])
    _loft(sections, lambda i, j: [dark, teal, teal, light, teal, light, teal, dark][j], teal)
    # Deux filets de carrosserie effilés et tube lumineux en sous-face.
    stripe = [(-1.22, 2.64, 0, 1, -1.14, 1.14),
              (-.89, 2.64, 0, 1, -1.14, 1.14)] + path[1:]
    for front_side in (True, False):
        for direction, shade in ((1, '#fff0c3'), (-1, '#eb4928')):
            ribbon = []
            for i, (x, z, nx, nz, front, rear) in enumerate(stripe):
                delta = (.005 if i in (0, len(stripe) - 1) else .045 if i == 1 else .058)
                dz = -.085 if i == 0 else .015
                lo = dz + min(0, direction * delta)
                hi = dz + max(0, direction * delta)
                y = front - .008 if front_side else rear + .008
                ribbon.append([(x + nx * h, y + d, z + nz * h)
                               for d, h in ((-.008, lo), (.008, lo), (.008, hi), (-.008, hi))])
            _loft(ribbon, shade)
    line = [(x - nx * .15, front + .007, z - nz * .15)
            for x, z, nx, nz, front, _ in cap + path[:-2]]
    for a, b in zip(line, line[1:]):
        tube(a, b, .021, '!#ffd774', 6)
    for x in (-1.88, .655, 1.83):
        cyl((x, .923, 1.24), .077, 2.48, chrome)
        _plate(x, .923, .04, .118, .08, glint)
        _plate(x, .923, 2.425, .106, .09, dark)
    box((.02, .97, .355), (3.77, .12, .70), teal, .03)
    glass([(-1.78, .93, .69), (.56, .93, .69), (.56, .93, 2.36), (-1.78, .93, 2.36)])
    for x in (-1.76, .535):
        for z in (.97, 2.23):
            box((x, .943, z), (.16, .08, .055), chrome)
            tube((x, .90, z), (x, .869, z), .045, glint, 8)
    box((1.29, .99, 1.23), (1.22, .145, 2.46), teal, .04)
    bench('#fc5327', chrome, x=-.59, w=2.40, style='city')
    board('#aea695', x=1.27, y=.86, z=1.41, w=.98, h=1.59)
    for z, r, h, color in [(2.445, .30, .061, dark), (2.414, .279, .041, '#d8a35a'),
                           (2.389, .24, .032, '!#ffca65'), (2.366, .18, .025, '!#ffe69f')]:
        _plate(-.49, -.20, z, r, h, color)


def _snowflake(cx, y, z, radius):
    for a in _radial(6):
        def at(u, v):
            return cx + radius * (sin(a) * u + cos(a) * v), y, z + radius * (cos(a) * u - sin(a) * v)
        beam(at(0, 0), at(1, 0), radius * .17, .025, '#fff3d4')
        for s in (-1, 1):
            beam(at(.54, 0), at(.8, s * .26), radius * .135, .024, '#fff3d4')


def _ski(y):
    # La spatule dépasse vers l'extérieur du mur du chalet.
    sections = []
    for z, w, bend in [(0, .068, 0), (.81, .052, 0), (1.42, .068, 0),
                       (1.61, .070, .035), (1.69, .045, .078), (1.73, .009, .112)]:
        x = 2.103 - .092 * z + bend
        sections.append([(x + dx, y + dy, z) for dx, dy in
                         ((-.025, -w), (.025, -w), (.025, w), (-.025, w))])
    _loft(sections, '#d42639')
    for z in (.62, .83):
        box((2.156 - .092*z, y, z), (.106, .145, .062), '#515568', .012)
    box((2.065, y, .724), (.044, .073, .37), '#e6d9cd', .012, (0, -.092, 0))
    for z in (1.18, 1.30):
        box((2.13 - .092*z, y, z), (.012, .134, .042), '#fff3dc', 0, (.31, -.092, 0))


def snow():
    timber, oak, red = '#b96632', '#e0944c', '#b41d34'
    slate = ['#9a8181', '#827782', '#a28f89', '#bf9f86']
    # Murs de rondins posés sur des pierres décalées.
    for i in range(9):
        color = ['#ae572f', '#bd6b39', '#ce7b42', '#bd6231'][i % 4]
        z = .44 + i * .224
        box((0, .977, z), (3.80, .16, .226), color, .012)
        box((1.82, .167, z), (.16, 1.64, .226), color, .012)
    for row in range(2):
        for i in range(9):
            box((-1.68 + i*.422, .969, .087 + row*.168),
                (.426, .233, .172), slate[(i + 2*row) % 4], .021)
        for side in (-1, 1):
            for i in range(4):
                box((side*1.82, -.44 + .40*i, .087 + row*.168), (.22, .408, .172),
                    slate[(row + 3*i) % 4], .018)
    glass([(-1.83, -.56, .37), (-1.83, -.56, 2.21), (-1.83, .91, 2.21), (-1.83, .91, .37)])
    for side in (-1, 1):
        x = side*1.82
        for y in (-.622, .956):
            box((x, y, 1.36), (.206, .224, 2.14), oak, .018)
            box((x, y, .177), (.307, .315, .354), slate[0], .033)
            box((x, y, .354), (.32, .33, .072), slate[3], .014)
        box((x, .16, .406), (.223, 1.69, .109), timber, .013)
        box((x, .03, 2.275), (.217, 2.125, .202), timber, .012)
        beam((x, -.62, 1.86), (x - side*.46, -.62, 2.354), .124, .148, timber, .01)
    # Faîtage, pannes et couches de neige. Le bord ondulé suit les deux pans.
    box((0, -.631, 2.327), (3.783, .211, .167), oak, .015)
    _prism([(-2.1, 2.374), (2.1, 2.374), (0, 3.184)], -.918, .113, '#8e4227')
    _prism([(-2.1, 2.374), (2.1, 2.374), (0, 3.184)], 1.012, .112, timber)
    for i in range(-8, 9):
        h = .756 - abs(i)*.085
        box((.226*i, -.981, 2.387+h/2), (.213, .026, h), timber if i % 2 else '#a14f29')
    box((0, -1, 2.399), (4.11, .13, .112), oak, .009)
    _snowflake(0, -1.025, 2.733, .216)
    for s in (-1, 1):
        beam((0, 0, 3.165), (2.14*s, 0, 2.313), .127, 2.147, red, .012)
        for y in (-1.082, 1.082):
            beam((0, y, 3.179), (2.133*s, y, 2.31), .178, .095, '#d93045', .016)
        blanket = []
        for i in range(10):
            x = i*.238
            base = 3.209 - x*.399
            front = 1.14 + .056*sin(3*i + s)
            top = base + .222 + .041*sin(2*i) + .022*sin(s*i)
            if i == 9:
                top -= .054
            edge = base - .061 - .053*sin(2*i + s)
            cross = [(-front + .027, edge), (-.758, base - .011), (.84, base - .011),
                     (1.079, edge), (1.143, base + .071), (.922, top - .049),
                     (.307, top + .037), (-.382, top), (-front + .17, top - .06),
                     (-front, base + .061)]
            blanket.append([(x*s, y, z) for y, z in cross])
        _loft(blanket[::s], lambda i, j: ['#becaf4', '#d2daf4', '#d5d9fa', '#d7e5ff',
                                         '#e7eeff', '#fff9f8', '#edf5ff', '#f5f8ff',
                                         '#edf0ff', '#dce3ff'][j], '#e3e8ff')
        # Congère contre les pierres.
        for k in range(4):
            ball((s*(1.79+.08*k), -.515+.269*k, .098),
                 (.208, .23, .097), '#e6f4ff', 7)
    for y in (.16, .39):
        _ski(y)
    for x in (-1.347, .131):
        box((x, .779, 1.66), (.078, .249, .067), '#643d36', .009)
        pendant(x, .623, 1.684, .419, 'lantern', '#aa172b', .105)
    pendant(-.416, -.594, 2.314, .287, 'bell', '#583c32', .188)
    bench('#c2582e', '#894128', x=-.619, w=2.087)
    board('#673928', x=1.087, y=.843, h=1.403)


def canyon():
    # Deux piles profilées par l'érosion. Les strates de la corniche
    # se prolongent sur les retours du toit et ressortent en saillie.
    rock = ['#d57048', '#bd5142', '#ec8657', '#ffb670', '#c55748', '#924058', '#e87d53']
    for side in (-1, 1):
        rings = []
        for i in range(18):
            h = i * .147
            cx = side*(1.893 + .048*sin(2*h + side) + .043*sin(6*h))
            radius = .192 + .05*cos(2.24*h) + .028*(i == 0) + .023*cos(i*1.22)
            loop = []
            for j, a in enumerate(_radial(12)):
                # Superellipse : arêtes usées sur les deux faces de la pile.
                dx = cos(a) / max(.86, abs(cos(a)))
                dy = sin(a) / max(.91, abs(sin(a)))
                wobble = 0 if i == 0 else .058*sin(.84*i + a) + .021*sin(3*a + side)
                loop.append((cx + radius*dx, .198 + (.889+.027*sin(i+side))*dy, h+wobble))
            rings.append(loop)
        _loft(rings, lambda i, j: rock[(i + 2 * side) % len(rock)], rock[0])

    def vault(x):
        return 2.507 + .292*cos(x*1.31) + .061*sin(x*3.2-.141) - .054*x

    rings = []
    strata = [.0, .113, .264, .421, .645, .821, .915, 1.0]
    for i in range(23):
        x = i*.2-2.2
        base = vault(x)
        depth = .478 + .051*cos(x*3.1)
        ring = []
        for s in (1, -1):
            for t in strata[::s]:
                y = s*(1.016+.09*sin(2.6*x + t) + .074*sin(pi*t))
                z = base + depth*t + .045*sin(3*x+t*4+s)
                ring.append((x + .033*sin(t*4+s+i), y, z))
        rings.append(ring)
    # La coupe avance suivant +X. Deux séries de strates, séparées par
    # les faces supérieure et inférieure du surplomb.
    layers = rock + ['#ffb978'] + rock[::-1] + ['#923c38']
    _loft(rings, lambda i, j: layers[j], rock[1])
    for i in range(12):
        x, x2 = -.01 + (i-6)*.303, -.01 + (i-5)*.303
        beam((x, .097, vault(x)-.073), (x2, .097, vault(x2)-.073),
             .151, 1.69, ['#a1532a', '#b26a38', '#8d4526'][i % 3])
    for x in (-1.35, -.36, .719, 1.454):
        z = vault(x)-.155
        box((x, .115, z), (.108, 1.806, .141), '#744025', .011)
        for y in (-.744, .927):
            cyl((x, y, z-.073), .033, .022, '#386272', 8)
    for x in (-.948, .331):
        pendant(x, -.352, vault(x) - .124, .35, 'cage', '#714124', .119)
    box((0, .948, .246), (3.623, .205, .49), rock[1], .045)
    box((.969, .934, 1.347), (1.216, .237, 1.851), rock[0], .044)
    board('#384e54', x=1.006, y=.764, w=.95)
    bench('#df813e', '#306575', x=-.624, w=2.026)


def _basalt(x, y, radius, height, index):
    colors = ['#393751', '#49435b', '#473647', '#594559', '#322b40', '#4a4254']
    crown = ['#8c7180', '#63586e', '#716686', '#9e7a74']
    sections = []
    for z, k in ((0, 1), (height-.067, 1), (height, .864)):
        sections.append([(x+k*radius*cos(a), y+k*radius*sin(a),
                          z+(.032*cos(2*a+index) if z else 0)) for a in _radial(6)])
    _loft(sections, lambda i, j: colors[(j+index) % 6] if i == 0 else crown[(index+j) % 4],
          crown[index % 4])


def _sconce(x, y, z):
    box((x, y, z), (.186, .093, .414), '#251d2b', .02)
    box((x, y-.052, z), (.132, .105, .328), '!#ffbc52', .029)
    for h in (-.174, 0, .174):
        box((x, y-.107, z+h), (.161, .031, .025), '#70332c')
    for s in (-1, 1):
        box((x+s*.083, y-.096, z), (.027, .059, .364), '#643428')


def caldera():
    # Les prismes hexagonaux rappellent les orgues basaltiques. Un trait
    # de lumière orange suit le plissement de la plaque de couverture.
    for s in (-1, 1):
        xs = s*1.893
        for i, (y, h) in enumerate([(-.506, .601), (-.18, 1.57), (.149, 2.23),
                                    (.48, 2.512), (.812, 2.505)]):
            _basalt(xs, y, .21, h + (.272 if s == 1 else 0), i)
        for i, h in enumerate([.469, 1.08, .683, 1.851, .911]):
            _basalt(xs + s*.184, -.32 + .322*i, .167, h, i + 2)
        _basalt(s*1.662, -.221, .178, .813, 4)
        if s == -1:
            _sconce(xs, -.405, 1.191)
        box((xs, .222, 2.34), (.194, 1.766, .272), '#4f3544', .016)
        beam((xs, -.632, 2.155), (s*1.495, -.632, 2.578),
             .12, .108, '#bb5133', .009)
        for t in (.128, .861):
            x = xs - s*.398*t
            tube((x, -.701, 2.155+t*.423), (x, -.673, 2.155+t*.423), .043, '#702e26')
    # Le retour droit de la plaque est plus haut que le gauche.
    profile = [(-2.218, 2.505), (-.358, 2.743), (.394, 2.55),
               (1.648, 2.769), (2.16, 3.154)]
    sections, seam = [], []
    for i, (x, z) in enumerate(profile):
        depth = [1.052, 1.167, 1.174, 1.023, .941][i]
        sections.append([(x, -depth, z-.061), (x, 1.094, z-.061),
                         (x, 1.094, z+.073), (x, -depth, z+.073)])
        seam.append((x, -depth-.009, z-.001))
    roof = ['#494054', '#312e45', '#554556', '#706074']
    _loft(sections, lambda i, j: roof[i] if j == 2 else '#292536', '#242232')
    for a, b in zip(seam, seam[1:]):
        tube(a, b, .026, '!#ff720f', 6)
    for i, (x, _, z) in enumerate(seam[::4]):
        tube((x, seam[4*i][1], z), (x, 1.109, z), .025, '!#ff7218', 6)
    # Pilier dans le renfoncement supérieur, versant raide.
    _basalt(1.996, -.437, .181, 2.927, 3)
    _basalt(2.046, -.59, .134, 1.254, 0)
    _sconce(2.046, -.73, .918)
    _sconce(1.996, -.635, 2.039)
    for i in range(10):
        _basalt(-1.492+i*.321, .932, .197, .456 + .115*sin(i*2.7), i)
    box((1.093, .91, 1.365), (1.183, .175, 2.238), '#382c40', .026)
    board('#7b4a39', x=1.115, y=.777)
    bench('#ed8e44', '#833e32', x=-.623, w=2.115)
    box((-.299, -.211, 2.561), (.448, .434, .244), '#392c3f', .024)
    box((-.299, -.211, 2.412), (.427, .399, .133), '!#ffc252', .018)
    box((-.299, -.211, 2.349), (.476, .441, .023), '#95452f', .006)
    for x in (-.491, -.107, -.299):
        for y in (-.415, -.008):
            box((x, y, 2.423), (.019, .025, .142), '#713328')


def _crystal(x, y, h, dx, dy):
    shades = ['!#56cedd', '#155497', '#0777bd', '#65dfea', '#50b8ea', '#6fffff']
    loops = []
    for z, rad in [(0, .156), (.738, .127), (1, .011)]:
        loops.append([(x + z*dx + rad*h*cos(a), y + z*dy + rad*h*sin(a), z*h)
                      for a in _radial(6)])
    _loft(loops, lambda i, j: shades[(j + i) % 6], '#a3f7ff')


def geode():
    # Coupe de taille émeraude : une ceinture facettée entre table et culasse.
    perimeter = [(-1.776, -1.15), (-.857, -1.15), (.506, -1.15),
                 (1.755, -1.15), (2.205, -.657), (2.205, .535),
                 (1.782, 1.146), (.51, 1.146), (-.794, 1.146), (-1.669, 1.146),
                 (-2.217, .606), (-2.217, -.476)]
    n = len(perimeter)
    rings = []
    for t, (k, h) in enumerate(((.853, 2.498), (.999, 2.639), (1, 2.827), (.754, 3.261))):
        rings.extend([(x*k, y*k, h + x*.051 + .055*sin(i*2.35+t)) for i, (x, y) in enumerate(perimeter)])
    faces = [tuple(reversed(range(n))), tuple(range(3*n, 4*n))]
    colors = ['#7e42b5', '#d999fa']
    palette = [
        ['#a545ca', '#9750d7', '#ab6bd6', '#723ad1', '#7145b4'],
        ['#da93fa', '#bc73ec', '#a457de', '#8434c3', '#ecaeff'],
        ['#8c48d8', '#b063f2', '#d586fc', '#8841b9', '#b580f2'],
    ]
    for j in range(3):
        for i in range(n):
            a, b = j*n+i, j*n+(i+1) % n
            faces += [(a, b, b+n), (a, b+n, a+n)]
            colors += [palette[j][(i+j) % 5], palette[j][(i*3+j+2) % 5]]
    mesh(rings, faces, colors)
    brass = '#da8d32'
    for s in (-1, 1):
        for y in (-.432, .817):
            x = s*1.74
            _plate(x, y, .036, .168, .072, '#a35b2b')
            _plate(x, y, .081, .142, .024, '#fde084')
            for a in _radial(6):
                cyl((x+.108*cos(a), y+.108*sin(a), .109), .018, .034, '#744129', 6)
            tube((x, y, .081), (x, y, 1.89), .111, brass, 8, .069)
            for u in (-1, 1):
                target = x + s*u*.281
                top = 2.536 + target*.051 + .052*u
                tube((x, y, 1.69), (target, y, top), .084, brass, 8, .054)
                _plate(target, y, top-.068, .084, .073, '#ffbe49')
        _crystal(s*1.967, -.301, .647, s*.104, .096)
        _crystal(s*2.016, -.176, .34, s*.169, -.028)
        _crystal(s*1.973, -.445, .433, -s*.124, -.063)
        for k in range(4):
            ball((s*(1.847+.077*k), -.485+.081*k, .067), (.107, .135, .064), '#654488', 6)
    for x, length, radius in ((-1.11, .439, .115), (-.523, .616, .198), (.092, .511, .143)):
        pendant(x, -.144, 2.548+x*.051, length, 'crystal', brass, radius)
    # Deux suspentes fixent le cadre au même cristal que les lanternes.
    for x in (.732, 1.437):
        cyl((x, .749, 2.319), .023, .587, brass)
    board(brass, x=1.09, y=.742, z=1.429, h=1.377)
    bench('#823556', '#df993a', x=-.581, w=2.042, style='arms')


def salines():
    blue, pale, coral = '#324977', '#fdf7df', '#f06462'
    # Les trois pans jointifs dessinent les meules de sel.
    for i in range(3):
        x = (i - 1)*1.463
        color = ['#fff0ed', '#fbd4d9', '#ecb1c6', '#ffecce', '#fbebdf']
        points = [(x+dx, y, 2.55) for dx, y in
                  ((-.7315, -1.118), (.7315, -1.118), (.7315, 1.118), (-.7315, 1.118))]
        mesh(points+[(x, .004, 3.271)],
             [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)], color)
        for corner in points:
            tube(corner, (x, .004, 3.271), .022, pale, 5)
    box((0, 0, 2.495), (4.442, 2.278, .129), coral, .019)
    box((0, 0, 2.418), (4.392, 2.231, .052), pale, .009)
    for j in range(9):
        box(((j-4)*.502, .013, 2.348), (.097, 2.092, .108), blue)
    for y in (-.658, .979):
        box((0, y, 2.311), (3.987, .186, .133), '#495e8f', .012)
        for s in (-1, 1):
            box((s*1.896, y, 1.184), (.159, .167, 2.368), blue, .009)
            box((s*1.896, y, .084), (.193, .202, .168), '#8298c2', .009)
            beam((s*1.896, y, 1.926), (s*1.473, y, 2.309), .094, .135, '#536d9a')
    # Bardage indigo et croix blanche sur l'extrémité exposée à la mer.
    for s in (-1, 1):
        h = 2.318 if s == 1 else .641
        for i in range(10):
            color = [blue, '#445884', '#375988'][i % 3]
            box((s*1.896, -.499+i*.146, h/2), (.107, .147, h), color, .006)
        for z in (.099, .661, 2.233):
            box((s*1.912, .16, z), (.146, 1.58, .094), pale if s == 1 else '#5972a1')
        box((s*1.973, .16, .706), (.035, 1.49, .081), pale)
        for j in (-1, 1):
            beam((s*(1.980+j*.015), .16+j*.704, .688),
                 (s*(1.980+j*.015), .16-j*.704, 2.233), .107, .062, pale, .005)
    for i in range(23):
        x = -1.741 + i*.158
        h = .668 if i < 15 else 2.316
        box((x, .997, h/2), (.158, .098, h), [blue, '#456293', '#374c78'][i % 3], .006)
    box((0, .995, .665), (3.798, .139, .069), '#5873aa', .008)
    box((.562, .962, 1.512), (.103, .177, 1.737), blue)
    for x in (-1.21, 1.018):
        pendant(x, -.433, 2.406, .381, 'cube', coral, .137)
    box((0, -.06, 2.287), (.381, .261, .119), '#b05d3e', .029)
    ball((0, -.06, 2.237), (.162, .106, .084), '!#ffe079')
    board(coral, x=1.219, y=.909, h=1.452)
    bench('#f7e5cd', '#f06e5c', x=-.597, w=2.149)


def _thatch(r, h, top_radius, top_z, phase):
    # Deux épaisseurs de chaume nervuré : le bord varie comme une frange.
    colors = ['#d68725', '#ebb544', '#ffcd5b', '#eda73a', '#d99932', '#e19c31']
    rings = []
    for tier, (k, z) in enumerate(((r*.932, h-.026), (r, h), (r*.94, h+.066),
                                   (top_radius, top_z))):
        ring = []
        for i, a in enumerate(_radial(72)):
            wave = sin(9*a + phase)*.022 + sin(3*a + phase)*.041 + sin(i*31.7)*.021
            noise = sin(4.93*i+phase)
            radius = k + .029*noise
            ring.append((radius*cos(a), .531*radius*sin(a),
                         z + wave*(1 if tier < 3 else .22) - (i % 2)*.027))
        rings.append(ring)
    _loft(rings, lambda i, j: '#aa611e' if i == 0 else colors[(j*5+i) % 6], '#814118')


def _woven_post(x, y):
    cyl((x, y, .091), .182, .182, '#dbad80', 8, .169)
    cyl((x, y, 1.276), .124, 2.288, '#ae4822', 10)
    for z in (.502, 1.924):
        cyl((x, y, z), .133, .22, '#431e2a', 10)
        for h in (-.144, .144):
            cyl((x, y, z+h), .141, .045, '#421c26', 10)
            cyl((x, y, z+h*.792), .136, .013, '#e78b32', 10)
        for i, a in enumerate(_radial(10)):
            pts = [(x+.135*cos(a+d), y+.135*sin(a+d), z+u)
                   for d, u in [(0, -.093), (tau/10, -.093), (pi/10, .088)]]
            mesh(pts, [(0, 1, 2)], '#ffe5ae' if i % 2 else '#e59556')


def savanna():
    bark = '#964228'
    _thatch(2.195, 2.403, 1.363, 2.85, .2)
    _thatch(1.776, 2.762, .246, 3.175, .71)
    cyl((0, 0, 3.225), .293, .152, '#a13330', 14, .089)
    cyl((0, 0, 3.299), .115, .052, '#762527', 12)
    cyl((0, 0, 3.395), .095, .152, '#c75223', 8, .011)
    # Poutres rayonnantes et tronc fourchu derrière le banc.
    for a in _radial(16):
        tube((0, 0, 2.624), (2.065*cos(a), 1.085*sin(a), 2.358), .066, bark, 7, .042)
    for s in (-1, 1):
        _woven_post(1.625*s, -.582)
        for u in (-1, 1):
            tube((s*1.625, -.582, 2.075), (s*1.625+.287*u, -.506, 2.403),
                 .057, bark, 6, .042)
        tube((-.172, .931, 1.125), (-.172+s*.386, .885, 1.763), .214, bark, 8, .169)
        tube((-.172+s*.386, .885, 1.698), (-.185+s*1.241, .264, 2.39),
             .181, '#a84a26', 7, .108)
        tube((-.172+s*.386, .885, 1.698), (-.145+s*.396, .298, 2.521),
             .137, bark, 7, .082)
    cyl((-.172, .921, .66), .277, 1.32, bark, 9, .18)
    box((0, .963, .179), (3.29, .271, .358), '#9f6140', .041)
    for i in range(13):
        y = -.418 + .107*i
        tube((1.688, y, 0), (1.699, y, 1.118+.071*cos(i*4.38)), .054,
             ['#c97e2f', '#df9239', '#ecb249'][i % 3], 6)
    for z in (.19, .883):
        for x in (1.638, 1.759):
            tube((x, -.418, z), (x, .908, z), .032, '#9e5728')
    for x in (.608, 1.404):
        cyl((x, .876, 1.252), .047, 2.395, bark)
    # La suspension suit l'axe du toit et non celui de l'assise.
    cyl((0, -.114, 2.496), .069, .331, '#65261a')
    pendant(0, -.114, 2.405, .468, 'basket', '#783013', .266)
    bench('#be522a', '#813620', x=-.571, y=.344, w=1.987, style='curved')
    board('#833421', x=1.036, y=.784, w=.923)


def _porthole(side):
    # Paroi percée d'un véritable hublot à bride et boulons en laiton.
    y0, z0 = .238, 1.431
    n = 16
    angles = [a + pi/4 for a in _radial(n)]
    x = 1.962*side
    blue = '#153f89'
    def point(u, r, face):
        return x+side*face, y0+r*cos(u), z0+r*sin(u)

    def square(u):
        return .544 / max(abs(cos(u)), abs(sin(u)))

    for i, a in enumerate(angles):
        b = angles[(i+1) % n]
        wall, rim = [], []
        for u in (a, b):
            wall.append([point(u, r, d) for r, d in
                         ((.344, -.064), (.344, .064), (square(u), .064), (square(u), -.064))])
            rim.append([point(u, r, d) for r, d in
                        ((.315, -.094), (.314, .105), (.335, .118), (.403, .118),
                         (.447, .087), (.447, -.072), (.384, -.099))])
        _loft(wall[::side], blue)
        _loft(rim[::side], lambda k, j: ['#874315', '#fdf097', '#b5761c', '#ffc646',
                                       '#95531f', '#985122', '#f8ae39'][j], '#a86c24')
        if i % 2:
            tube(point(a, .376, .098), point(a, .376, .151), .031, '#fbda79', 6)
    for z, h in ((.4435, .887), (2.192, .434)):
        box((x, y0, z), (.13, 1.09, h), blue)
    for y in (-.46, .891):
        box((x, y, 1.209), (.136, .307, 2.418), blue)
    for i in range(9):
        y = -.532+.182*i
        if abs(y-y0) < .479:
            for z, h in ((.469, .938), (2.158, .513)):
                box((x+side*.061, y, z), (.057, .082, h), '#275099')
        else:
            box((x+side*.061, y, 1.213), (.057, .082, 2.405), '#275099')


def harbor():
    blue, red, orange = '#1b4285', '#c12524', '#f66f1d'
    yellow, black = '#ffbd1d', '#161f31'
    _porthole(-1)
    _porthole(1)
    box((0, .991, 1.22), (3.85, .132, 2.402), blue)
    for i in range(23):
        x = -.169*i + 1.859
        for direction in (-1, 1):
            box((x, .991+direction*.066, 1.226), (.086, .06, 2.37), '#275394')
    # Cadres du conteneur, coins jaunes et montant à chevrons.
    box((0, .246, 2.432), (4.132, 1.798, .158), blue, .021)
    for i in range(12):
        box((i*.335-1.843, .246, 2.52), (.173, 1.645, .047), '#35589a')
    for s in (-1, 1):
        x = 1.974*s
        for y in (-.591, .996):
            box((x, y, 1.225), (.192, .197, 2.452), red if y < 0 else blue, .012)
            for z in (.097, 2.441):
                box((x, y, z), (.247, .24, .194), yellow, .02)
                box((x+s*.127, y, z), (.019, .064, .102), black, .008)
                box((x, y-.122, z), (.079, .013, .111), black, .005)
        box((x, -.697, .377), (.193, .032, .355), yellow, .005)
        for z in (.26, .40):
            beam((x-.093, -.72, z-.048), (x+.093, -.72, z+.056), .058, .022, black)
        beam((x, -.576, 1.766), (x-s*.408, -.576, 2.242), .104, .16, red)
        # Chaque potence a deux bras, un axe, deux rondelles et un câble tendu.
        stem, elbow, head = (s*1.839, -.388, 2.479), (s*1.802, -.483, 2.791), (s*1.572, -.757, 3.029)
        for a, b in ((stem, elbow), (elbow, head)):
            beam(a, b, .16, .139, red, .012)
        for u, v, w in (elbow, head):
            tube((u-.092, v, w), (u+.092, v, w), .119, red, 10)
            tube((u-.102, v, w), (u+.102, v, w), .059, '#713a36', 8)
            tube((u-.116, v, w), (u+.116, v, w), .029, '#f18850', 8)
        for dx in (-.037, .037):
            tube((head[0]+dx, head[1], head[2]), (s*1.386+dx, -1.087, 2.334),
                 .017, '#787f8a', 6)
        box((s*1.386, -1.091, 2.328), (.152, .124, .142), '#685955', .013)
        pendant(s*.982, -.589, 2.212, .344, 'cage', '#914927', .164)
    box((0, -.807, 2.279), (3.864, .718, .127), orange, .012)
    box((0, -1.144, 2.252), (3.93, .081, .173), '#ff8732', .012)
    for i in range(13):
        box(((i-6)*.286, -.826, 2.187), (.039, .613, .065), '#c34a18')
    box((0, .897, .091), (3.908, .167, .182), '#183057')
    board('#452f28', x=1.165, y=.849)
    bench('#df853b', blue, x=-.636, w=2.277)
