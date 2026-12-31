"""Abris des Collines au Pont. X vers la droite, -Y vers la route, Z vers le haut."""
from math import cos, sin, tau
from random import Random

from kit import box, beam, tube, ball, mesh, cyl, pendant, bench, board, glass


def _skin(nx, ny, surface, depth, face, under, edge):
    """Toiture pleine par bandes. La surface va de gauche à droite et d'avant en arrière."""
    vertices = [surface(i / nx, j / ny) for j in range(ny + 1) for i in range(nx + 1)]
    count = len(vertices)
    vertices.extend([(x, y, z - depth) for x, y, z in vertices])
    faces, paint = [], []
    for j in range(ny):
        for i in range(nx):
            a = j * (nx + 1) + i
            b, c, d = a + 1, a + nx + 2, a + nx + 1
            color = face(i, j) if callable(face) else face
            faces += [(a, b, c, d), (a + count, d + count, c + count, b + count)]
            paint += [color, under]
            for u, v, outer in [(a, b, j == 0), (b, c, i == nx - 1),
                                (c, d, j == ny - 1), (d, a, i == 0)]:
                if outer:
                    faces.append((u, u + count, v + count, v))
                    paint.append(edge or color)
    a, b, d = vertices[0], vertices[1], vertices[nx+1]
    if (b[0]-a[0])*(d[1]-a[1]) < (b[1]-a[1])*(d[0]-a[0]):
        faces = [f[::-1] for f in faces]
    mesh(vertices, faces, paint)


def _branch(points, radii, bark, sides=7):
    for i, (a, b) in enumerate(zip(points, points[1:])):
        tube(a, b, radii[i], bark, sides, radii[i + 1])


def _leaf(p, tip, half, color, accent):
    x, y, z = p
    dx, dy, dz = (end - start for start, end in zip(p, tip))
    mid = x + dx * .48, y + dy * .48, z + dz * .48
    a, b, c = mid
    size = max(.001, (dx * dx + dz * dz) ** .5)
    u, v = -half * dz / size, half * dx / size
    mesh([p, (a + u, b, c + v), tip, (a - u, b, c - v), (a, b - half * .65, c)],
         [(0, 4, 1), (1, 4, 2), (2, 4, 3), (3, 4, 0)], [color, color, accent, accent])


def hills():
    oak, pale, nut = "#b06a31", "#d79242", "#864320"
    # Deux couches suivent la même arche, le gazon déborde de la charpente.
    def arch(x):
        return 3.11 - .50 * (x / 2.2) ** 2

    _skin(16, 5, lambda u, v: (4.38*u-2.19, 2.30*v-1.15, arch(4.38*u-2.19)),
          .14, oak, "#bf7739", pale)
    _skin(16, 6, lambda u, v: (4.46*u-2.23, 2.38*v-1.19, arch(4.46*u-2.23)+.107),
          .13, lambda i, j: ("#779331", "#90aa36", "#799f32", "#91ad40")[(i+i//2+j*3) % 4],
          "#425322", "#618328")
    for y in (-.68, .06, .87):
        _skin(12, 1, lambda u, v: (4.1*u-2.05, y+.14*v-.07, arch(4.1*u-2.05)-.112),
              .136, nut, nut, oak)
    for s in (-1, 1):
        x = 1.86 * s
        colors = ("#938581", "#b8a797", "#928b85", "#ad9987", "#897f80")
        for j in range(4):
            cut = [-.78, -.21, .42, 1.08] if j % 2 else [-.78, -.52, .12, .78, 1.08]
            for i, (ya, yb) in enumerate(zip(cut, cut[1:])):
                box((x, (ya+yb)/2, .098+j*.191), (.38-.021*j, yb-ya-.005, .195),
                    colors[(i+2*j+s) % 5], .026)
        box((x, .15, .81), (.41, 1.89, .125), "#cfc1a6", .028)
        for y in (-.62, .87):
            box((x, y, 1.745), (.19, .19, 1.81), oak, .012)
            beam((x, y, 1.99), (s*1.24, y, 2.71), .145, .15, pale, .009)
            tube((x, y-.09, 2.30), (x, y-.115, 2.30), .032, nut, 6)
        box((x, .01, 2.531), (.21, 2.28, .155), nut, .012)
    for z in (.52, 1.03):
        box((0, .96, z), (3.77, .09, .11), oak, .008)
    for x in (-1.12, -.18, .66, 1.62):
        box((x, .925, .58), (.12, .125, 1.16), "#91552b", .012)
    bench("#d78937", nut, style="curved")
    board("#64391d", y=.80, legs=True)
    for x in (-.76, .59):
        pendant(x, -.40, arch(x)-.138, .48, "bell", "#d68726", .201)
    # Touffes et marguerites clairsemées sur le bord du toit.
    rng = Random(317)
    for i in range(81):
        x = rng.uniform(-2.10, 2.10)
        y = rng.uniform(-1.06, 1.06) if i % 2 else -1.05
        z = arch(x)+.09
        for offset in (-.05, 0, .05):
            h = rng.uniform(.085, .235)
            _leaf((x, y, z), (x+offset+.046, y+.01, z+h), .018, "#a9c53d", "#668724")
        if i % 6 == 0:
            ball((x, y-.046, z+.114), (.055, .029, .05), "#fff0bc", 5)
            ball((x, y-.071, z+.119), .021, "#ffb72a", 5)


def flowers():
    stem, tip, rail = "#326347", "#7d9e3c", "#25524a"
    # Chaque pétale est une coque d'émail avec une lèvre et un revers doré.
    tones = ("#e0443e", "#ff7352", "#fc4d41", "#e43c38", "#fc7050")
    for k in range(5):
        def petal(u, v):
            fold = sin(tau*.5*u)
            x = -.89*2 + k*.89 + (u-.5)*.926
            y = (2*v-1) * (.93 + .25*fold)
            z = 2.94 - .33*(x/2.24)**2 + .204*fold + .142*sin(v*tau*.5)
            return x, y, z + .016 * (k % 2)
        _skin(7, 5, petal, .09, tones[k], "#ffa541", "#ff8965")
    for s in (-1, 1):
        for y in (-.58, .86):
            x = s*1.77
            box((x, y, .045), (.26, .26, .09), rail, .018)
            cyl((x, y, .17), .094, .20, rail, 8, .064)
            cyl((x, y, 1.26), .068, 2.20, stem, 8)
            _branch([(x, y, 1.37), (1.63*s, y, 2.06), (1.28*s, y, 2.50),
                     (.73*s, y, 2.77), (.15*s, y, 2.91)],
                    [.07, .069, .058, .047, .036], stem)
            _branch([(x, y, 2.04), (1.93*s, y, 2.48), (2.12*s, y, 2.72)],
                    [.068, .059, .044], stem)
            tube((x, y, 2.3), (x, y, 2.95), .071, rail, 8, .042)
            _leaf((1.60*s, y, 2.10), (1.08*s, y-.09, 2.31), .112, tip, "#498136")
            _leaf((1.78*s, y, 1.96), (2.12*s, y-.09, 2.24), .102, "#408239", "#8daa32")
    cyl((0, -.19, 3.122), .131, .226, "#cd7e28")
    for r, z, h, color in ((.41, 3.013, .106, "#dc7124"), (.34, 2.92, .134, "#ffbd35")):
        cyl((0, -.19, z), r, h, color, 12, r*1.12)
    for x in (-.265, 0, .265):
        pendant(x, -.17, 2.886, .35 if x == 0 else .30, "globe", "#b6711e", .138 if x else .166)
    bench("#e5a450", rail, style="arms")
    board(rail, x=1.145, legs=True)


def _geraniums(s):
    x = s*2.00
    box((x, .26, .93), (.33, 1.05, .253), "#a34827", .022)
    box((x, .26, 1.062), (.36, 1.10, .061), "#d47540", .01)
    for i in range(5):
        y = -.153+.196*i
        ball((x, y, 1.132), (.164, .162, .135), "#568439" if i % 2 else "#3c6526", 5)
        ball((x+.036*s, y, 1.23+.085*cos(i*4.8)), (.108, .111, .10), "#ef4830" if i % 2 else "#cb2732", 5)


def _village_tiles():
    # Petits reliefs canal sur les quatre versants du toit en croupe.
    def ridge(side, t, v, h):
        half = (2.21 if side < 2 else 1.18) - v*1.13
        near = (1.18 if side < 2 else 2.21) - v*1.13
        x, y = t*half, near*(-1 if side % 2 == 0 else 1)
        return (x, y, h) if side < 2 else (y, x, h)
    for side in range(4):
        count = 15 if side < 2 else 7
        for row in range(4):
            def tile(u, v):
                t = (row+v)/4
                z = 2.534+.572*t + .05*sin((u*count % 1)*tau*.5) - .036*v
                return ridge(side, 2*u-1, t, z)
            palette = ("#d56741", "#cd4c32", "#b34630", "#d65832")
            _skin(count*2, 1, tile, .067,
                  lambda i, j: palette[(i//2+row*3) % 4], "#883426", "#eb7342")
    for s in (-1, 1):
        for f in (-1, 1):
            tube((s*2.18, f*1.155, 2.505), (s*1.08, f*.05, 3.113), .059, "#d76542", 7)
    tube((-1.12, 0, 3.114), (1.12, 0, 3.114), .093, "#cc5137", 9)


def village():
    oak, chestnut, stucco = "#a65a30", "#69331f", "#ffcf84"
    _village_tiles()
    box((0, 0, 2.42), (4.35, 2.29, .135), chestnut, .015)
    for i in range(14):
        box((-2.03+.31*i, 0, 2.348), (.106, 2.34, .116), oak)
    box((0, .956, 1.23), (3.83, .123, 2.31), stucco)
    for s in (-1, 1):
        x = s*1.859
        box((x, .142, 1.21), (.125, 1.66, 2.36), stucco)
        box((x, .142, .235), (.234, 1.72, .47), "#9c8576")
        for y in (-.659, .921):
            box((x, y, .219), (.263, .277, .438), "#bc9a79", .015)
            box((x, y, 1.386), (.163, .166, 1.95), oak, .009)
            beam((x, y, 1.83), (1.415*s, y, 2.33), .115, .138, oak)
        box((x+s*.083, .123, 1.47), (.059, .548, .775), chestnut)
        box((x+s*.115, .123, 1.47), (.025, .48, .68), "#586174")
        box((x+s*.127, .123, 1.47), (.024, .061, .68), oak)
        box((x+s*.127, .123, 1.47), (.024, .49, .063), oak)
        _geraniums(s)
    box((0, .896, .263), (3.55, .176, .526), "#977662")
    for i in range(9):
        box(((i-4)*.391, .771, .278), (.38, .108, .46),
            ("#af9279", "#c5a684", "#997f6b")[i % 3], .018)
    box((0, .806, .54), (3.61, .21, .096), chestnut, .009)
    box((0, .836, 2.269), (3.72, .112, .155), chestnut)
    for x in (-1.694, .46, 1.70):
        box((x, .828, 1.44), (.134, .135, 1.8), oak)
    beam((.451, .833, 1.585), (-.174, .833, 2.268), .11, .13, oak)
    box((-.548, .793, 1.574), (.614, .15, .519), chestnut, .013)
    box((-.548, .702, 1.574), (.52, .063, .434), "#605676")
    box((-.548, .66, 1.574), (.042, .046, .434), oak)
    box((-.548, .66, 1.574), (.52, .046, .042), oak)
    box((-.548, .658, 1.29), (.677, .177, .087), "#d3b88f", .009)
    bench("#bb7238", chestnut, x=-.545, y=.285, w=2.14, style="arms")
    board(chestnut, x=1.101, y=.705, w=.913, h=1.24)
    pendant(0, -.435, 2.353, .25, "bell", chestnut, .181)
    for x in (-1.44, .477):
        beam((x, .845, 2.063), (x, .579, 2.063), .046, .051, "#3d2823")
        pendant(x, .567, 2.085, .394, "lantern", "#3d2823", .116)
    # Horloge du faîte et deux aiguilles en relief.
    for y, r, depth, color in [(-.648, .288, .769, "#9d3e23"), (-1.042, .264, .094, "#d9904e"),
                               (-1.101, .234, .038, "#ffedb9")]:
        tube((0, y-depth*.5, 2.889), (0, y+depth*.5, 2.889), r, color, 24)
    for k in range(12):
        a = tau*k/12
        box((.197*sin(a), -1.127, 2.889+.197*cos(a)), (.012, .012, .041), "#312833", rot=(0, a, 0))
    for angle, length in ((-1.02, .129), (1.03, .181)):
        tube((0, -1.145, 2.889), (sin(angle)*length, -1.145, 2.889+cos(angle)*length), .014, "#281f24", 6)
    ball((0, -1.159, 2.889), .028, "#472a25", 7)
    ball((0, -.948, 3.195), .046, "#c47538", 7)


def _fir_roof():
    for k, (low, high, width, reach, color) in enumerate((
        (2.43, 2.967, 2.212, 1.195, ("#204f43", "#245d47", "#357548")),
        (2.733, 3.193, 1.824, .974, ("#337648", "#245e40", "#3b7c49")),
        (2.972, 3.502, 1.353, .806, ("#418450", "#498943", "#317444")),
    )):
        for face in range(4):
            count = 11 if face < 2 else 6
            def tile(u, v):
                falloff = (.73 if k == 0 else .84 if k == 1 else .982)
                shrink = 1 - falloff*v
                ridge = abs(2*u-1)*.056
                curl = .157*abs(2*u-1)**5 * (1-v)
                z = low+(high-low)*v**1.66 + curl + ridge*(1-v)
                z += .023*sin((u*count % 1)*tau*.5)*(1-v)
                x, y = (u*2-1)*shrink, shrink*(1 if face % 2 else -1)
                return (x*width, y*reach, z) if face < 2 else (y*width, x*reach, z)
            _skin(count*2, 4, tile, .067,
                  lambda i, j: color[(i//2+k) % 3], "#213e30", "#397044")
    box((0, 0, 3.48), (.072, .043, .048), "#629e51", .01)


def forest():
    bark = "#814223"
    _fir_roof()
    for x in (-1.815, 1.815):
        s = 1 if x > 0 else -1
        for y in (-.483, .814):
            _branch([(x, y, .05), (x+.058*s, y, .365), (x, y, 1.32),
                     (x-.036*s, y, 1.815), (x+.143*s, y, 2.483)],
                    [.255, .174, .128, .144, .093], bark, 8)
            _branch([(x-.014*s, y, 1.644), (1.406*s, y, 2.215),
                     (.969*s, y, 2.403), (.01*s, y, 2.534)],
                    [.127, .104, .094, .066], "#a05c2d", 8)
            tube((1.315*s, y, 2.201), (1.425*s, y, 2.583), .072, bark, 7, .042)
            for i in range(5):
                a = tau*i/5
                tube((x, y, .476), (x+.334*cos(a), y+.234*sin(a), .056),
                     .106, "#664327", 6, .055)
            for i in range(3):
                ball((x+.145*cos(i*2), y+.131*sin(i*2), .121), (.165, .14, .121), "#698638", 5)
        for i in range(3):
            px, py = s*(1.71+.137*i), -.753+.06*(i%2)
            h = (.143, .251, .168)[i]
            cyl((px, py, h*.44), .205*h, h*.88, "#ffe3b4", 6, .154*h)
            ball((px, py, h), (.564*h, .551*h, h*.375), "#e2482d", 7)
            for a in range(3):
                ball((px+.337*h*cos(2.1*a), py+.347*h*sin(2.1*a), h*1.25), h*.078, "#ffefd4", 5)
    box((0, .883, .745), (3.77, .12, .127), bark)
    bench("#b66932", bark, w=2.124, style="rustic")
    board("#62351d", x=1.111, y=.764, w=.865, legs=True)
    for x in (-.733, .499):
        pendant(x, -.48, 2.488, .385, "acorn", "#784225", .151)


def _tiles(z):
    # Le motif en escalier s'inscrit en relief devant la frise turquoise.
    box((-.54, .747, z), (2.31, .038, .146), "#167073")
    for i in range(5):
        x = -.54 + (i-2)*.455
        for j in range(3):
            box((x, .719, z-.048+j*.048), (.353-.092*j, .021, .049),
                "#ffe49a" if j else "#efa955")


def _succulents(s):
    x, y = 1.856*s, -.623
    for i, (dx, dy, z, size) in enumerate(((0, .026, .266, .219), (.131, .012, .443, .178),
                                           (-.124, -.073, .288, .135), (.018, -.047, .556, .147))):
        px, py = x+s*dx, y+dy
        ball((px, py, z), (size*.74, size*.46, size*1.21),
             ("#668f45", "#85a545", "#61873b", "#9cad47")[i], 8)
        if i:
            ball((px, py, z+size*1.22), (.071, .066, .056), "#eb4880", 6)
        for j in range(3):
            ball((px, py-size*.414, z+size*(j-1)*.52), .012, "#eada89", 4)
    for i in range(8):
        a = i*tau/8
        _leaf((x+.145*s, -.701, .015),
              (x+s*(.137+.238*cos(a)), -.697+.194*sin(a), .158+.183*(i % 3)),
              .072, "#7ca780", "#467669")


def mesa():
    adobe, terra, cream = "#c46641", "#ab4e31", "#ffe4b4"
    box((0, -.006, 2.503), (4.288, 2.245, .308), cream, .044)
    box((0, -.006, 2.694), (4.358, 2.315, .167), "#cd5137", .047)
    box((0, 0, 2.789), (4.13, 2.09, .044), "#cf8057", .01)
    for i in range(6):
        x = (i-2.5)*.696
        tube((x, -1.199, 2.526), (x, 1.191, 2.526), .098, "#6e3827", 10)
        tube((x, -1.207, 2.526), (x, -1.191, 2.526), .075, "#a05934", 10)
    for s in (-1, 1):
        x = 1.812*s
        # Façades en gradins, la pente rappelle les buttes de la Mésa.
        box((x, .401, 1.196), (.381, 1.332, 2.392), adobe, .064)
        for i in range(3):
            h = 1.74-.529*i
            box((x+.017*s*i, -.283-.113*i, h/2), (.416+.092*i, .356, h),
                ("#cd6f46", "#d37647", "#dd8151")[i], .054)
        box((x, -.308, 1.915), (.239, .115, .396), "#814227", .018)
        cyl((x, -.353, 1.917), .115, .32, "!#ffd571", 10)
        for z in (1.746, 2.091):
            cyl((x, -.353, z), .132, .055, "#ad622e", 10)
        for a in range(6):
            cyl((x+.113*cos(tau*a/6), -.353+.113*sin(tau*a/6), 1.921),
                .013, .337, "#883626", 6)
        _succulents(s)
    box((0, .93, .586), (3.4, .305, 1.172), adobe, .025)
    box((0, .943, 2.213), (3.462, .303, .35), terra, .024)
    box((1.136, .937, 1.51), (1.19, .319, 1.781), adobe, .027)
    box((-.54, .736, 1.16), (2.34, .191, .078), terra, .014)
    for z in (1.034, 2.117):
        _tiles(z)
    bench("#17837c", "#843f2d", y=.261, w=2.125)
    board("#70402c", x=1.135, y=.70)
    pendant(-.362, -.38, 2.373, .235, "bell", "#844327", .194)


def _embroider(x, y, z, size, color):
    # Galon tissé à main levée sur les pare-vent.
    p = [(x+size*cos(i*tau/4), y, z+.65*size*sin(i*tau/4)) for i in range(5)]
    for i in range(4):
        beam(p[i], p[i+1], size*.151, .016, color)


def desert():
    teak, cloth, ink, brass = "#975431", "#f7ca87", "#393464", "#d59236"

    def sail(u, v):
        arch = (1-u)**3 * (1-.28*v)**2
        height = 2.623 + .789*arch + .129*u**4 + .041*cos(v*tau)
        return 4.208*u-2.104, (2*v-1)*(1.143-.143*sin(u*tau*.5)), height
    _skin(16, 8, sail, .046, cloth, "#e99b47", "#ad5926")
    # Une bande indigo et ses deux filets d'ocre suivent la courbe exacte de la toile.
    for back in (False, True):
        for a, b, color in ((0, .016, "#e4a048"), (.016, .068, ink), (.068, .081, "#c86b2e")):
            def hem(u, v):
                t = a+(b-a)*v
                x, y, z = sail(u, 1-t if back else t)
                return x, y, z+.016
            _skin(16, 1, hem, .016, color, color, color)
        for i in range(24):
            u = (i+.5)/24
            x, y, z = sail(u, .042 if not back else .958)
            ball((x, y, z+.025), (.049, .033, .023), "#ffba55", 4)
    for s in (-1, 1):
        x = s*1.844
        for y in (-.632, .884):
            z = sail(0 if s < 0 else 1, .2 if y < 0 else .88)[2]
            # Mât de rive et liens en corde.
            cyl((x, y, (z-.095)/2), .125, z-.095, teak, 8, .088)
            cyl((x, y, .122), .165, .244, "#743d28", 8, .14)
            cyl((x, y, z-.084), .122, .192, "#71402d", 8, .103)
            cyl((x, y, z+.06), .102, .126, "#d38441", 8, .018)
            for cuff in (.26, 2.136, z-.185):
                for i in range(3):
                    cyl((x, y, cuff+i*.038), .136, .036,
                        "#da9e4a" if i % 2 == 0 else "#fac56f", 9)
            _embroider(x, y-.119, 1.544, .084, brass)
            _embroider(x, y-.119, 1.707, .084, brass)
            # Poutres de rive et cordage de chaque coin.
            f = -1 if y < 0 else 1
            corner = sail(0 if s < 0 else 1, 0 if y < 0 else 1)
            tube((x, y, 2.19), (corner[0], corner[1], corner[2]-.033), .033, "#ddb15f")
            beam((x, y, 2.012), (1.453*s, y, 2.448), .097, .097, teak, .008)
        box((x, 0, 2.461), (.129, 2.186, .134), teak, .013)
    for y in (-.631, .888):
        box((0, y, 2.46), (3.937, .129, .133), teak, .011)
    box((0, 0, 2.46), (.139, 2.067, .163), teak)
    box((0, .91, 1.012), (3.591, .064, 1.911), ink)
    for z in (.274, 1.235, 1.693, 1.915):
        box((0, .87, z), (3.618, .02, .032), "#de9043")
    for i in range(6):
        x = (i-3)*.51
        _embroider(x, .861, 1.473, .218, "#d68d40")
        _embroider(x, .855, 1.473, .117, "#f7c96d")
    for i in range(15):
        box((.235*(i-7), .871, 1.809), (.047, .029, .047), "#ffca62", rot=(0, tau/8, 0))
    bench("#b66a36", ink, w=2.153, style="cushion")
    board("#8e5029", x=1.13, y=.771, legs=True)
    for x in (-1.32, 1.224):
        pendant(x, -.622, 2.48, .403, "lantern", "#a85719", .143)
    pendant(0, -.263, 2.44, .229, "bell", "#b5631f", .194)


def _lifebuoy(side):
    # Anneau de sauvetage sur le flanc, cousu par quatre bandes de toile blanche.
    vertices, faces, colors = [], [], []
    for i in range(24):
        a = i*tau/24
        for j in range(7):
            b = j*tau/7
            radius = .326 + .082*cos(b)
            vertices.append((side*(2.004+.082*sin(b)), .051+radius*cos(a), 1.362+radius*sin(a)))
        for j in range(7):
            k, t = i*7, (i+1) % 24 * 7
            f = (k+j, t+j, t+(j+1) % 7, k+(j+1) % 7)
            faces.append(f if side > 0 else f[::-1])
            colors.append("#fff1d2" if i % 6 in (0, 5) else "#ee572a")
    mesh(vertices, faces, colors)
    for s in (-1, 1):
        tube((1.995*side, 0, 1.852), (2.015*side, s*.246, 1.662), .018, "#9d6135", 6)
    tube((1.871*side, 0, 1.855), (2.016*side, 0, 1.855), .036, "#70402d", 6)


def _float(x, y, z, tint):
    tube((x, y, 2.579), (x, y, z+.112), .018, "#885127", 6)
    ball((x, y, z), .137, tint, 9)
    for i in range(4):
        a = tau*i/4
        p = x+.145*cos(a), y+.145*sin(a), z
        for t in (-1, 1):
            tube((x, y, z+t*.187), p, .013, "#ad6c2b", 5)
    cyl((x, y, z-.164), .035, .043, "#ac6627", 6)


def beach():
    sky, white, coral = "#80b5cb", "#fff4df", "#e55947"

    def wave(u):
        return 2.78 + .166*sin(1.49*tau*u) - .087*cos(2.24*tau*u)
    _skin(30, 5, lambda u, v: (4.39*u-2.195, 2.237*v-1.128, wave(u)+.092*sin(v*tau*.5)),
          .089, lambda i, j: white if (i // 3) % 2 else "#2db9b6", "#fff2ce", white)
    for s in (-1, 1):
        for y in (-.644, .892):
            x = 1.825*s
            h = wave(.5+x/4.39)
            box((x, y, .122), (.234, .242, .244), white, .017)
            box((x, y, h/2+.065), (.143, .166, h-.137), sky, .014)
            beam((x, y, 2.052), (x-.453*s, y, 2.51), .118, .132, "#dcefe5", .009)
        _lifebuoy(s)
    for y in (-.646, .068, .89):
        _skin(30, 1, lambda u, v: (4.29*u-2.145, y+.119*(v-.5),
                                  wave((4.29*u+.05)/4.39)-.018), .109, white, sky, sky)
    # Feston blanc découpé en bord d'auvent.
    for i in range(10):
        verts = []
        for j in range(7):
            u = (i+j/6)/10
            px, pz = 4.39*u-2.195, wave(u)
            verts += [(px, -1.139, pz), (px, -1.139, pz-.085-.093*sin(tau*j/12))]
        mesh(verts, [(j, j+1, j+3, j+2) for j in range(0, 12, 2)], white)
    colors = ("#f0d7bc", "#ffe4c7", "#f7e5d5")
    for j in range(12):
        z = .1+j*.2
        box((0, .957, z), (3.647, .103, .202), colors[j % 3], .006)
        for s in (-1, 1):
            box((1.824*s, .12, z), (.108, 1.514, .202), colors[(j+1) % 3], .006)
    for s in (-1, 1):
        box((1.82*s, .113, 2.433), (.132, 1.68, .156), sky, .006)
        box((1.82*s, .113, .09), (.152, 1.68, .162), sky, .009)
    bench(coral, "#b44837", x=-.505, y=.344, style="arms")
    board("#91522a", x=1.168, y=.826, legs=True)
    pendant(-.272, -.648, wave(.438)-.087, .365, "cage", "#87552d", .183)
    tube((-1.216, -.575, 2.547), (-1.216, -.575, 2.947), .024, "#784523")
    tube((-1.544, -.575, 2.547), (-1.544, -.575, 2.836), .024, "#784523")
    _float(-1.217, -.576, 2.128, "!#ffbf5b")
    _float(-1.544, -.576, 2.295, "#38cdc7")


def bridge():
    bridge_steel, patina, cream = "#24536a", "#317b80", "#ffedc4"
    for s in (-1, 1):
        x = s*1.862
        for f, y in enumerate((-.582, .929)):
            box((x, y, .14), (.276, .302, .28), bridge_steel, .019)
            box((x, y, 1.771), (.174, .184, 3.296), patina, .013)
            box((x, y, 3.326), (.229, .241, .103), bridge_steel, .007)
            # Pyramide rouge des têtes de pylône.
            box((x, y, 3.394), (.224, .226, .044), "#de4827", .007)
            mesh([(x-.112, y-.112, 3.412), (x+.112, y-.112, 3.412),
                  (x+.112, y+.112, 3.412), (x-.112, y+.112, 3.412), (x, y, 3.542)],
                 [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], "#ff6235")
            for z in (.14, 3.154):
                tube((x, y-.182, z), (x, y, z), .054, "#c69660", 8)
            box((x, y, 2.504), (.242, .241, .193), bridge_steel, .009)
        for z in (.271, 2.426, 3.139):
            box((x, .172, z), (.133, 1.514, .118), bridge_steel, .007)
        for direction in (-1, 1):
            beam((x+.021*direction, -.58, 1.307+direction*1.048),
                 (x+.021*direction, .929, 1.307-direction*1.048), .089, .071, bridge_steel)
        tube((x-.095, .171, 1.307), (x+.095, .171, 1.307), .113, patina, 6)
        for t in (-1, 1):
            tube((x+.085*t, .171, 1.307), (x+.116*t, .171, 1.307), .04, "#d7a563", 6)

    for y in (-.689, .83):
        # Câble parabolique continu et suspentes de la verrière.
        previous = None
        for i in range(17):
            t = (i-8)/8
            x, z = t*1.862, 2.787+.374*t*t
            p = (x, y, z)
            if previous:
                tube(previous, p, .031, "#89634e", 8)
            if i % 2 == 0 and i not in (0, 16):
                tube((x, y, 2.533), p, .018, "#779496", 6)
                cyl((x, y, z-.011), .044, .079, "#d4a36a", 7)
                cyl((x, y, 2.58), .049, .092, "#5b6971", 7)
            previous = p
    for y in (-1.101, 1.112):
        box((0, y, 2.498), (4.296, .13, .14), patina, .012)
        for k in range(9):
            x = (k-4)*.499
            tube((x, y-.076, 2.514), (x, y+.076, 2.514), .035, "#e4c487", 6)
    for i in range(9):
        x = (i-4)*.521
        box((x, 0, 2.498), (.083, 2.183, .091), "#3c7182", .006)
        if i < 8:
            glass([(x, -1.081, 2.516), (x+.521, -1.081, 2.516),
                   (x+.521, 1.11, 2.516), (x, 1.11, 2.516)])
    for i in range(4):
        x = (i-2)*.91
        glass([(x, .941, .224), (x+.91, .941, .224),
               (x+.91, .941, 2.4), (x, .941, 2.4)])
        if i > 0:
            box((x, .94, 1.316), (.026, .035, 2.175), "#659da8")
        for z in (.566, 1.991):
            box((x, .935, z), (.081, .069, .081), "#cc995c", .007)
    for z in (.224, 2.403):
        box((0, .935, z), (3.692, .084, .092), bridge_steel)
    box((0, -.711, 2.393), (3.42, .143, .176), bridge_steel, .008)
    tube((-1.566, -.773, 2.337), (1.566, -.773, 2.337), .056, "!#ffdc84", 10)
    for x in (-1.573, 1.573):
        tube((x-.043, -.773, 2.337), (x+.043, -.773, 2.337), .082, cream, 8)
    bench("#dc9844", bridge_steel, y=.328, w=2.17)
    board(bridge_steel, x=1.144, y=.804, legs=True)
