"""Découpes des flancs en centimètres, vues de droite. L’ordre fixe les calques."""

from math import cos, sin, tau, radians, hypot


INK, NIGHT, WHITE, SILVER = '162143', '332060', 'fff8df', '9db8d7'
SKY, CYAN, BLUE, SEA = '81eaff', '04d9ec', '246cec', '1644a2'
TEAL, MINT, GREEN, LEAF = '006b73', '27deb2', '328847', 'b1ef49'
GOLD, LEMON, AMBER, ORANGE = 'ffc022', 'fff373', 'e07720', 'ff6f1c'
RED, WINE, PINK, ROSE = 'f63438', 'a22547', 'ff4d9e', 'ffa4c3'
PLUM, PURPLE, LILAC, BROWN = '67339c', '8d57fe', 'cea5ff', '813c32'
DRAWINGS = []


def start(title):
    DRAWINGS.append((title, []))


def shape(color, points):
    DRAWINGS[-1][1].append((color, points))


def p(color, *xy):
    """Polygone donné par paires successives (x, y)."""
    shape(color, list(zip(xy[::2], xy[1::2], strict=True)))


def points(x, y, rx, ry, n, angle=0, turn=tau):
    return [(x+rx*cos(angle+turn*i/n), y+ry*sin(angle+turn*i/n)) for i in range(n)]


def e(color, x, y, rx, ry=None, n=14, angle=0):
    """Ellipse ou disque à n côtés."""
    shape(color, points(x, y, rx, ry or rx, n, radians(angle)))


def box(color, x, y, w, h, cut=0):
    a, b = w/2, h/2
    c = min(cut, a*.9, b*.9)
    if c:
        p(color, x-a+c, y-b, x+a-c, y-b, x+a, y-b+c, x+a, y+b-c,
          x+a-c, y+b, x-a+c, y+b, x-a, y+b-c, x-a, y-b+c)
    else:
        p(color, x-a, y-b, x+a, y-b, x+a, y+b, x-a, y+b)


def line(color, w, *xy):
    pts = list(zip(xy[::2], xy[1::2], strict=True))
    for (a, b), (x, y) in zip(pts, pts[1:]):
        k = w / (2*hypot(a-x, b-y))
        u, v = (b-y)*k, (x-a)*k
        p(color, a+u, b+v, a-u, b-v, x-u, y-v, x+u, y+v)


def arc(color, x, y, rx, ry, w, start=0, end=180, n=16):
    step = radians(end-start)
    def edge(a, b):
        return points(x, y, a, b, n, radians(start), step) + [(x+a*cos(radians(end)), y+b*sin(radians(end)))]
    shape(color, edge(rx, ry) + edge(rx-w, ry-w)[::-1])


def star(color, x, y, r, n=5, fraction=.48, angle=90):
    pts = points(x, y, r, r, n*2, radians(angle))
    shape(color, [(x+(a-x)*fraction, y+(b-y)*fraction) if i%2 else (a, b)
                  for i, (a, b) in enumerate(pts)])


def sparks(color=GOLD):
    for x, y, r in [(-65, 16, 15), (-85, -11, 7), (-55, -26, 9), (63, -9, 16), (79, 23, 9)]:
        star(color, x, y, r, 4, .28)


def bands(*colors):
    for i, c in enumerate(colors):
        y = (len(colors)-1-2*i)*9
        a = 96-i*13
        p(c, -a-4, y-8, a-10, y-8, a+4, y+8, -a+10, y+8)


def wings(a=GOLD, b=ORANGE):
    for s in (-1, 1):
        for i, c in enumerate((a, b, a)):
            y = 16-16*i
            p(c, s*14, y-14, s*(81-11*i), y, s*(97-11*i), y+17, s*18, y+3)


def crest(c=BLUE, edge=WHITE):
    for r, col in ((1, INK), (.92, edge), (.78, c)):
        shape(col, [(x*r, y*r) for x, y in [(-39, 30), (0, 43), (39, 30), (36, -10), (26, -28),
                                            (0, -43), (-26, -28), (-36, -10)]])


def medal(c=BLUE, edge=WHITE):
    e(INK, 0, 0, 43, n=22)
    e(edge, 0, 0, 39, n=22)
    e(c, 0, 0, 33, n=22)


def stars():
    for x, y, r in [(-72, 6, 7), (-49, 24, 5), (47, 11, 7), (82, -8, 5), (68, 23, 3), (-31, -22, 5)]:
        star(WHITE, x, y, r, 4, .3)


def night():
    p(NIGHT, -98, -20, -83, 8, -61, 32, -32, 41, 23, 35, 59, 39, 82, 18, 98, -22, 37, -34, -59, -31)
    stars()


def sea():
    p(SEA, -98, -17, -57, -11, -17, -20, 17, -12, 56, -17, 97, -10, 72, -31, 17, -40, -49, -35)
    p(CYAN, -98, -17, -56, -10, -14, -19, 18, -10, 56, -15, 97, -8, 73, -22, 18, -18, -17, -29, -56, -19)


def cloud(x, y, r, c=WHITE):
    e(c, x, y, 1.9*r, .63*r)
    e(c, x-r*.28, y+.45*r, r)


def pine(x, y, h, c=TEAL):
    edge = [(-.36, 0), (-.19, .33), (-.31, .33), (-.13, .63), (-.23, .63), (0, 1)]
    shape(c, [(x+h*a, y+h*b) for a, b in edge + [(-u, v) for u, v in reversed(edge[:-1])]])


def mountains():
    p(BLUE, -98, -26, -55, 36, -16, -3, 20, 43, 48, 13, 64, 28, 97, -25)
    p(SKY, -98, -26, -55, 36, -28, -26, 20, 43, 18, -26, 64, 28, 52, -26)
    p(WHITE, -72, 12, -55, 36, -31, 12, -52, 19, -59, 13, -63, 21)
    p(WHITE, 0, 17, 20, 43, 44, 17, 23, 24, 15, 12, 11, 22)


def leaf(color, x, y, u, v, r):
    dx, dy = u-x, v-y
    k = r/hypot(dx, dy)
    m, n = (x+u)/2, (y+v)/2
    p(color, x, y, m-dy*k, n+dx*k, u, v, m+dy*k, n-dx*k)


def flower(x, y, r, c, heart=GOLD, count=6):
    for a, b in points(x, y, r*.61, r*.61, count):
        e(c, a, b, r*.44, n=8)
    e(heart, x, y, r*.38, n=10)


def bolt(x=0, y=0, r=1, c=GOLD):
    shape(c, [(x+r*a, y+r*b) for a, b in [(-5, 31), (23, 31), (4, 6), (23, 6), (-16, -32),
                                         (-6, -5), (-23, -5)]])


def fire(x=0, y=0, r=1, c=RED):
    for scale, col in ((1, c), (.66, ORANGE), (.38, LEMON)):
        path=[(-19, -24), (-27, -9), (-26, 12), (-16, 3), (-13, 15), (-1, 37), (14, 10), (12, -1),
              (24, 10), (26, -12), (17, -25), (0, -31)]
        shape(col, [(x+r*a*scale, y+r*((b+31)*scale-31)) for a, b in path])


def lagon():
    start("Cocotiers")
    e(ORANGE, 19, 6, 34, n=20)
    e(GOLD, 19, 6, 28, n=20)
    sea()
    e(LEMON, -19, -19, 55, 9)
    for x, h in [(-31, 56), (-2, 42)]:
        p(BROWN, x, -19, x+9, -19, x-2, h-37, x-9, h-22, x-14, h-22)
        for dx, dy in [(-39, -17), (-34, 10), (11, 19), (38, 2), (27, -21)]:
            leaf(TEAL if dy<0 else MINT, x-11, h-22, x-11+dx, h-22+dy, 8)

    start("Régate")
    e(GOLD, -42, 7, 27)
    cloud(59, 20, 14)
    p(INK, -67, -7, 68, -7, 43, -26, -43, -26)
    p(RED, -3, 42, -3, -3, -63, -3)
    p(WHITE, 2, 39, 53, -3, 2, -3)
    p(SKY, 8, 24, 8, -3, 42, -3)
    sea()

    start("Longboards")
    for j, c in enumerate((PINK, CYAN, GOLD)):
        y = 26-26*j
        x = 10-10*j
        e(INK, x, y, 83, 13, n=20)
        e(c, x, y, 79, 10, n=20)
        box(WHITE, x, y, 133, 4)
        for b in (-1, 1):
            p(INK, x+b*38-4, y-9, x+b*38+5, y-9, x+b*38-4, y+10, x+b*38-13, y+10)

    start("Poisson-clown")
    for x, y, r in [(70, 26, 10), (89, 1, 6), (-73, -24, 8)]:
        e(CYAN, x, y, r)
        e(SKY, x-2, y+2, r*.46)
    p(INK, -32, 2, -89, 33, -81, -31)
    p(RED, -36, 1, -81, 23, -75, -23)
    p(INK, -32, 22, -14, 42, 18, 32, 28, 15)
    p(ORANGE, -26, 22, -13, 36, 17, 26, 26, 15)
    e(INK, 1, -3, 63, 33)
    e(ORANGE, 1, -3, 59, 29)
    for x, h in [(-35, 22), (11, 29)]:
        p(WHITE, x-6, -4-h, x+6, -4-h, x-2, 2, x+7, -2+h, x-6, -2+h, x-15, 2)
    e(INK, 36, 3, 7)
    e(WHITE, 34, 5, 3)

    start("Tourteau")
    for s in (-1, 1):
        for j in range(3):
            line(WINE, 5, s*26, -10-j*5, s*(66-j*9), -8-j*9, s*(72-j*9), -19-j*9)
        line(RED, 10, s*24, -8, s*55, 5, s*66, 19)
        p(ORANGE, s*50, 8, s*53, 37, s*68, 18, s*87, 38, s*88, 14, s*75, 6)
    e(RED, 0, -10, 49, 26)
    for x in (-19, 19):
        e(WHITE, x, 11, 14)
        e(INK, x, 11, 7)
    arc(INK, 0, -7, 15, 14, 4, 190, 350)

    start("Corail")
    e(SEA, 0, -27, 96, 12)
    for x, h, c in [(-70, 44, MINT), (58, 55, ROSE), (-36, 70, RED), (20, 61, ORANGE)]:
        line(c, 10, x, -28, x, -30+h)
        for s in (-1, 1):
            line(c, 8, x, -14, x+s*14, 0, x+s*14, h-40)
    star(LEMON, -3, -18, 24)
    star(GOLD, 73, -18, 16)

    start("Tortue verte")
    for s in (-1, 1):
        p(MINT, -26, s*14, -50, s*40, -4, s*37, 24, s*15)
        leaf(TEAL, -43, s*7, -84, s*27, 12)
    e(MINT, 54, 0, 31, 16)
    e(INK, 67, 4, 4)
    e(TEAL, -4, 0, 57, 29)
    for i, c in enumerate((LEAF, GREEN, LEAF)):
        e(c, -34+i*30, 0, 16, 22 if i==1 else 17, n=6)

    start("Dauphin")
    e(LEMON, 23, 4, 35)
    p(SEA, -64, -14, -51, 9, -21, 23, -32, 39, -7, 36, 8, 25, 40, 22, 55, 12, 75, 5, 59, -3,
      21, -1, 8, -18, -4, -1, -38, -8, -65, -29, -95, -16, -84, 2)
    p(SKY, -68, -25, -33, -2, 15, 8, 61, 1, 48, -4, 24, -3, 6, -13, -6, -4, -38, -10)
    e(INK, 39, 12, 4)
    sea()

    start("Perle")
    for s in (-1, 1):
        for j in range(3):
            leaf(CYAN, 0, -27, s*(96-10*j), -21+19*j, 10)
    for j, (x, y) in enumerate(points(0, -29, 55, 65, 6, 0, tau/2)):
        line(ROSE if j%2 else PINK, 23, 0, -29, x, y)
        e(ROSE if j%2 else PINK, x, y, 12)
    e(PLUM, 0, -20, 49, 17)
    e(WHITE, 0, -7, 23)
    e(SKY, -7, 0, 9)
    star(LEMON, 21, 11, 14, 4, .25)


def ecolier():
    start("Crayons")
    for j, c in enumerate((RED, GOLD, BLUE)):
        y = 28-28*j
        x = (-7, 10, -10)[j]
        box(c, x-11, y, 142, 24)
        box(WHITE, x-11, y+6, 142, 4)
        box(SILVER, x-64, y, 9, 24)
        p('ffcd8b', x+60, y+12, x+85, y, x+60, y-12)
        p(INK, x+74, y+6, x+85, y, x+74, y-6)

    start("Origami")
    for x, y in [(-83, -12), (-61, 2), (-39, 6)]:
        line(CYAN, 6, x-8, y-4, x+8, y+1)
    p(WHITE, -28, 15, 97, 41, 38, -39, 19, -22, -9, -38, 0, -6)
    p(BLUE, -9, -38, 0, -6, 97, 41, 15, -18)
    p(SKY, 15, -18, 97, 41, 38, -39)

    start("Bibliothèque")
    for j, c in enumerate((SEA, RED, TEAL, GOLD)):
        x, y = (-12, 10, -1, -21)[j], -30+j*20
        box(c, x, y, 145, 20, 6)
        box(WHITE, x+9, y, 125, 10)
    p(PINK, 12, 15, 24, 15, 24, -14, 18, -8, 12, -14)

    start("Géométrie")
    box(GOLD, 0, -21, 184, 32, 5)
    for i in range(-8, 9):
        box(INK, i*10, -12, 4, 19 if i%2==0 else 10)
    p(SEA, -69, -6, -37, 41, 25, -6)
    p(SKY, -44, 2, -33, 21, -8, 2)
    arc(RED, 44, -4, 45, 43, 14)

    start("Récréation")
    bands(TEAL, MINT)
    line(BROWN, 8, -4, 15, 4, 40)
    leaf(LEAF, 2, 26, 37, 42, 10)
    for x in (-13, 13):
        e(RED, x, -8, 27, 32)
    e(ROSE, -20, 4, 7, 10)
    star(LEMON, 53, 24, 13, 4, .32)

    start("Chimie")
    for x, c in [(-59, CYAN), (0, MINT), (59, PINK)]:
        p(WHITE, x-12, 31, x+12, 31, x+12, 7, x+28, -33, x+22, -40, x-22, -40, x-28, -33, x-12, 7)
        box(SILVER, x, 30, 36, 9)
        p(c, x-11, -4, x+11, -4, x+23, -33, x-23, -33)
        for u, v in [(8, -14), (-6, -24)]:
            e(WHITE, x+u, v, 4)
    for x, y in [(-36, 10), (28, 19), (-32, 34)]:
        e(LEMON, x, y, 7)

    start("Au tableau")
    box(AMBER, 0, 0, 174, 79, 6)
    box(TEAL, 0, 0, 161, 67)
    line(WHITE, 8, -64, 10, -51, 20, -51, -20)
    box(WHITE, -14, 0, 30, 7)
    box(WHITE, -14, 0, 7, 30)
    for y in (-7, 7):
        box(WHITE, 21, y, 22, 6)
    line(GOLD, 7, 43, 10, 49, 20, 63, 18, 64, 7, 44, -17, 69, -17)

    start("Décollage")
    p(ORANGE, -30, 10, -92, 2, -71, -9, -97, -26, -19, -13)
    p(GOLD, -20, 2, -69, -16, -16, -10)
    p(RED, -35, 7, -54, 35, -13, 28, 21, -6, -11, -40, -49, -39, -31, -11)
    p(WHITE, -45, 15, 35, 27, 87, 18, 39, -6, -40, -15)
    p(RED, 35, 27, 87, 18, 39, -6)
    e(SEA, 12, 10, 13)
    e(CYAN, 9, 13, 6)

    start("Solfège")
    for i in range(5):
        line(WHITE, 3, -95, -32+i*12, -28, -36+i*12, 32, -17+i*12, 95, -24+i*12)
    for x, y, c in [(-71, -16, RED), (-20, -26, GOLD), (23, -4, BLUE), (66, -16, PINK)]:
        e(c, x, y, 17, 11)
        line(c, 7, x+13, y, x+13, y+41, x+29, y+31)


def nocturne():
    start("Minuit")
    e(GOLD, 27, 9, 33)
    for i, h in enumerate((31, 54, 32, 75, 47, 37, 27, 54, 39)):
        x=-80+i*20
        box((SEA, NIGHT, BLUE)[i%3], x, h/2-36, 22, h)
        for j in range((h-6)//12):
            box(LEMON, x, -23+j*12, 9, 5)
    box(INK, 0, -33, 186, 10)

    start("Croissant")
    night()
    arc(GOLD, 2, 3, 36, 36, 15, 42, 315)
    star(LEMON, 15, 6, 16)
    cloud(32, -22, 19, SKY)
    cloud(-51, -15, 14, LILAC)

    start("Comète")
    for j, c in enumerate((PURPLE, PINK, ORANGE, GOLD)):
        y = -40+j*12
        p(c, -92+j*11, y, 47, 1, 44, 21, -81+j*8, y+13)
    e(WHITE, 45, 10, 30)
    star(GOLD, 44, 10, 26)
    star(LEMON, 82, -23, 10, 4, .3)
    star(WHITE, -49, 19, 15, 4, .3)

    start("Chouette")
    wings(PLUM, LILAC)
    p(NIGHT, -46, 42, 0, 26, 46, 42, 39, -13, 18, -37, -18, -37, -39, -13)
    for s in (-1, 1):
        e(LEMON, s*19, 6, 19)
        e(INK, s*19, 6, 10)
        e(WHITE, s*19-3, 10, 4)
    p(ORANGE, -10, -11, 10, -11, 0, -26)

    start("Saturne")
    sparks(SKY)
    e(PINK, 0, 0, 39, n=20)
    p(ROSE, -37, 11, 26, 28, 37, 14, -38, -1)
    arc(GOLD, 0, 3, 88, 22, 8, 157, 383)
    p(WHITE, -80, -19, -42, -23, 30, -21, -32, -14)

    start("Grande Ourse")
    night()
    path = [-78, -11, -52, 10, -27, 9, -4, 24, 18, -5, 59, -19, 76, 15, -4, 24]
    line(CYAN, 3, *path)
    for x, y in zip(path[::2], path[1::2]):
        star(LEMON, x, y, 12, 4, .37)

    start("Observatoire")
    night()
    line(SILVER, 6, -29, -38, -1, -4, 25, -38)
    line(BLUE, 21, -45, -18, 37, 24)
    line(WHITE, 33, 12, 11, 46, 28)
    line(CYAN, 38, 43, 26, 53, 31)
    e(GOLD, -3, -5, 10)

    start("Noctule")
    e(LEMON, 0, 4, 37)
    for s in (-1, 1):
        p(PLUM, 0, 5, s*39, 30, s*93, 20, s*64, 3, s*61, -19, s*39, -9, s*27, -27, 0, -20)
        p(INK, 0, 5, s*38, 24, s*80, 19, s*54, 4, s*49, -8, s*33, -1, s*22, -20, 0, -11)
    p(INK, -23, 35, 0, 13, 23, 35, 21, -9, 0, -40, -21, -9)
    for x in (-9, 9):
        e(RED, x, 5, 4)

    start("Rêverie")
    night()
    e(LILAC, -3, -23, 90, 16)
    e(PLUM, -12, -8, 49, 24)
    p(PLUM, 4, 31, 27, 12, 54, 30, 62, -7, 42, -25, 19, -25, 2, -8)
    for x in (20, 43):
        arc(LEMON, x, 0, 9, 8, 4, 180, 360, n=6)
    p(ROSE, 25, -9, 36, -9, 31, -15)
    arc(PLUM, -49, -1, 33, 23, 11, 147, 340)


def clock(x, y, r):
    e(INK, x, y, r, n=16)
    e(WHITE, x, y, .81*r, n=16)
    line(INK, r*.18, x, y+r*.59, x, y, x+r*.41, y-r*.25)


def imperiale():
    start("Couronnement")
    wings(RED, WINE)
    p(GOLD, -51, 25, -20, 3, 0, 33, 20, 3, 51, 25, 35, -30, -35, -30)
    box(AMBER, 0, -24, 74, 13, 3)
    for x in (-49, 0, 49):
        e(LEMON, x, 29 if not x else 25, 8)
    e(RED, 0, -5, 11, n=6)

    start("Tower Bridge")
    sea()
    arc(SKY, 0, 18, 86, 24, 6, 180, 360)
    box(WHITE, 0, -9, 184, 10)
    box(SKY, 0, 13, 105, 6)
    for x in (-48, 48):
        box(GOLD, x, -3, 26, 51)
        p(INK, x-16, 20, x, 41, x+16, 20)
        box(SEA, x, -4, 11, 37, 5)

    start("Big Ben")
    e(ORANGE, 6, 1, 38)
    box(AMBER, 0, -23, 169, 25)
    for x in range(-75, 76, 15):
        box(INK, x, -24, 7, 19, 3)
        p(AMBER, x-9, -11, x, -1, x+9, -11)
    box(GOLD, -22, -6, 32, 60)
    p(INK, -41, 21, -22, 44, -3, 21)
    clock(-22, 8, 16)

    start("Union")
    box(SEA, 0, 0, 169, 80, 6)
    for s in (-1, 1):
        line(WHITE, 14, -81, s*34, 81, s*-34)
        line(RED, 6, -81, s*34, 81, s*-34)
    for w, c in [(24, WHITE), (14, RED)]:
        box(c, 0, 0, w, 80)
        box(c, 0, 0, 169, w)

    start("Thé royal")
    sparks(LEMON)
    e(RED, 0, -29, 81, 10)
    e(WHITE, 41, -2, 25, 17)
    e(WINE, 41, -2, 16, 10)
    p(WHITE, -49, 14, 44, 14, 26, -28, -30, -28)
    e(BROWN, -2, 12, 43, 6)
    flower(-8, -9, 12, PINK)
    for x in (-19, 12):
        line(SKY, 5, x, 21, x-6, 29, x, 40)

    start("La garde")
    bands(SEA, WHITE, RED)
    for x in (-51, 0, 51):
        box(RED, x, -25, 39, 28, 5)
        line(WHITE, 5, x+15, -12, x-14, -37)
        box('ffaa69', x, -8, 28, 24, 6)
        box(INK, x, 19, 41, 43, 13)
        for s in (-1, 1):
            box(INK, x+6*s, -7, 4, 6)
        box(GOLD, x, 5, 39, 5)

    start("Rose Tudor")
    for s in (-1, 1):
        for j in (-1, 0, 1):
            leaf(TEAL if j else MINT, 0, 0, s*(93-abs(j)*21), j*27, 12)
    flower(0, 0, 41, RED, count=5)
    flower(0, 0, 25, WHITE, count=5)

    start("Bruine")
    for x in range(-84, 85, 27):
        for y in (-19, 16):
            line(SKY, 6, x, y, x-9, y-16)
    line(INK, 6, 0, 13, 0, -30, -9, -39, -20, -31)
    for k, c in enumerate((RED, ROSE, WINE)):
        shape(c, points(0, 0, 68-k*21, 39, 17, 0, tau*.53)[:17])

    start("Corgi")
    wings(SEA, RED)
    p(AMBER, -52, 37, -12, 23, 12, 23, 52, 37, 44, -13, 26, -32, 0, -39, -26, -32, -44, -13)
    p(WHITE, -37, -21, -9, -7, 0, 23, 9, -7, 37, -21, 16, -38, -16, -38)
    for s in (-1, 1):
        e(INK, s*22, 1, 6)
        p(ROSE, s*44, 29, s*42, 8, s*28, 18)
    e(INK, 0, -16, 11, 7)
    e(PINK, 0, -30, 6, 8)


def belvedere():
    start("Haute route")
    mountains()
    for x, h in [(-73, 35), (-48, 52), (62, 36)]:
        pine(x, -39, h)
    p(WHITE, -37, -41, 18, -30, 4, -21, 31, -13, 15, -21, 51, -28, 23, -41)

    start("Jumelles")
    wings(TEAL, MINT)
    box(INK, 0, 9, 92, 37, 8)
    for x in (-34, 34):
        e(INK, x, -8, 32)
        e(SILVER, x, -8, 26)
        e(SEA, x, -8, 21)
        e(SKY, x-5, 0, 9)
    e(GOLD, 0, 9, 8)

    start("Téléphérique")
    for x in (-63, 61):
        pine(x, -39, 45)
    line(INK, 5, -96, 4, 91, 42)
    line(INK, 8, 7, 26, 0, 8)
    box(RED, 0, -13, 70, 53, 10)
    for x in (-16, 16):
        box(SKY, x, -7, 26, 22, 4)
    box(WHITE, 0, -25, 67, 6)

    start("Cascade")
    e(TEAL, 0, -7, 88, 30)
    for x, h in [(-65, 58), (-43, 72), (40, 62), (61, 48)]:
        pine(x, -31, h, GREEN)
    p(INK, -86, -20, -42, 25, 30, 31, 87, -23)
    p(CYAN, -36, -29, -24, 24, 20, 29, 34, -23)
    for x in (-17, 9):
        line(WHITE, 6, x, 26, x-6, -23)
    for x in (-29, 18):
        cloud(x, -31, 20)

    start("Objectif")
    sparks(SKY)
    box(INK, 0, 0, 125, 62, 7)
    box(INK, 0, 28, 58, 25, 9)
    box(SILVER, 0, 15, 124, 18)
    box(RED, 43, 16, 19, 10)
    for r, c in [(39, INK), (33, WHITE), (28, BLUE), (22, SEA)]:
        e(c, 0, -3, r)
    e(SKY, -6, 5, 11)

    start("Aigle royal")
    e(GOLD, 0, 2, 38)
    for s in (-1, 1):
        p(INK, 0, 0, s*36, 30, s*98, 37, s*68, 13, s*83, 12, s*44, -8, s*27, -6, s*14, -21, 0, -18)
    p(BROWN, -21, -36, 0, 17, 21, -36)
    e(WHITE, 0, 3, 14)
    p(AMBER, -6, 0, 6, 0, 0, -11)

    start("Aube")
    for j in range(7):
        a, b = points(0, -24, 70, 64, 14)[j]
        leaf(GOLD, 0, -24, a, b, 10)
    e(ORANGE, 0, -19, 38)
    p(TEAL, -98, 8, -56, -2, 7, -24, 71, 7, 96, -22, 19, -39, -83, -29)
    p(MINT, -93, -12, -12, -25, 58, -16, 16, -35, -48, -32)

    start("Refuge")
    mountains()
    box(BROWN, 0, -18, 84, 38)
    p(WINE, -56, -5, 0, 29, 55, -5)
    line(WHITE, 7, -52, -2, 0, 31, 52, -2)
    for x in (-25, 25):
        box(GOLD, x, -19, 14, 14)
    box(INK, 0, -24, 16, 26)
    pine(-66, -36, 55)

    start("Boussole")
    wings(TEAL, LEAF)
    medal(INK, GOLD)
    star(WHITE, 0, 0, 32, 8, .27)
    p(RED, -9, 4, 18, 32, 7, -3)
    p(SKY, 7, -3, -18, -32, -9, 4)


def lilas():
    start("Lilas")
    for s in (-1, 1):
        for j in range(3):
            leaf([TEAL, GREEN, MINT][j], 0, -26, s*(95-13*j), 18*j-21, 13)
    for x, y in [(-38, -7), (30, -10), (21, 16), (-18, 20), (0, -11)]:
        flower(x, y, 21, LILAC if y<0 else PURPLE)

    start("Papillon")
    for s in (-1, 1):
        p(PLUM, 0, -3, s*40, 35, s*86, 40, s*77, 5, s*48, -7, s*61, -24, s*43, -40, 0, -15)
        p(PINK, 0, -3, s*41, 27, s*76, 34, s*63, 9, s*32, -3)
        e(LILAC, s*34, -18, 16, 11)
        e(WHITE, s*55, 17, 6)
    e(INK, 0, 0, 9, 31)
    line(INK, 4, -19, 38, 0, 17, 19, 38)

    start("Butinage")
    for x in (-72, 72):
        flower(x, -4, 23, ROSE)
    for x in (-16, 16):
        e(SKY, x, 20, 14, 20)
    e(INK, 0, -8, 43, 24)
    for x in (-19, 6):
        box(GOLD, x, -8, 14, 40, 4)
    e(WHITE, 29, -5, 6)

    start("Tulipes")
    for j, x in enumerate(range(-72, 73, 36)):
        y = 16+9*(j%2)
        line(TEAL, 5, x, -36, x, y)
        leaf(MINT, x, -32, x+19, -9, 7)
        p([RED, PINK, GOLD, PLUM, ROSE][j], x-16, y+14, x-6, y+5, x, y+18, x+6, y+5,
          x+16, y+14, x+15, y-10, x, y-22, x-15, y-10)

    start("Art déco")
    for i, c in enumerate((INK, TEAL, GOLD, INK, LEAF)):
        r=96-i*14
        p(c, -r, 8, 0, 43-i*9, r, 8, 0, -42+i*9)
    star(GOLD, 0, 0, 29, 4, .28)

    start("Carillon")
    wings(PURPLE, ROSE)
    e(AMBER, 0, -25, 15)
    e(GOLD, 0, 30, 11)
    p(GOLD, -43, -26, -28, -4, -27, 13, -13, 28, 13, 28, 27, 13, 28, -4, 43, -26)
    box(AMBER, 0, -22, 80, 7)
    line(LEMON, 6, -18, -6, -16, 12, -9, 17)

    start("Chat fleuri")
    for x in (-61, 61):
        flower(x, 5, 27, PINK)
    p(NIGHT, -34, 41, -10, 21, 10, 21, 34, 41, 43, -13, 24, -34, -24, -34, -43, -13)
    for s in (-1, 1):
        e(LEAF, 16*s, 2, 8, 10)
        e(INK, 16*s, 2, 3, 8)
        line(WHITE, 4, s*22, -19, s*62, -27)
    p(ROSE, -8, -10, 8, -10, 0, -18)

    start("Réverbères")
    night()
    for x in (-56, 0, 56):
        line(INK, 7, x, -36, x, 10)
        p(GOLD, x-11, -9, x+11, -9, x+16, 16, x-16, 16)
        p(INK, x-22, 15, x, 36, x+22, 15)
        box(LEMON, x, 5, 13, 19)

    start("Libellule")
    for s in (-1, 1):
        for j, c in [(-1, TEAL), (1, CYAN)]:
            leaf(c, 0, 6, 97*s, 32*j, 18)
            leaf(WHITE, 5*s, 7, 78*s, 26*j, 6)
    e(NIGHT, 0, -5, 8, 36)
    e(PLUM, 0, 24, 14)
    for x in (-7, 7):
        e(MINT, x, 26, 5)


def bivouac():
    start("Sous la tente")
    for x, h in [(-67, 66), (-42, 52), (68, 70)]:
        pine(x, -35, h)
    p(ORANGE, -59, -34, -12, 32, 27, 27, 69, -34)
    p(GOLD, -59, -34, -12, 32, 31, -34)
    p(INK, -42, -34, -12, 14, 13, -34)

    start("Feu de camp")
    for x in (-74, 74):
        pine(x, -37, 61)
    for s in (-1, 1):
        line(BROWN, 13, -44, -31+s*9, 44, -31-s*9)
    fire(0, 7, .98)
    for x in (-40, 38):
        star(GOLD, x, 25, 11, 4, .34)

    start("Gourde")
    wings(GREEN, LEAF)
    box(INK, 0, 31, 35, 20, 5)
    box(TEAL, 0, -7, 67, 66, 17)
    box(WHITE, 0, -7, 65, 28)
    p(CYAN, 0, 12, 12, -7, 9, -16, -8, -16, -12, -7)

    start("Canoë")
    e(GOLD, 30, 12, 31)
    for s in (-1, 1):
        line(INK, 6, -45*s, -24, 46*s, 39)
        leaf(AMBER, 21*s, 21, 55*s, 41, 10)
    p(RED, -95, 2, -29, -11, 29, -11, 95, 2, 55, -28, -55, -28)
    sea()

    start("Grizzli")
    for s in (-1, 1):
        pine(s*65, -38, 65, TEAL)
        e(BROWN, s*31, 24, 17)
        e(AMBER, s*31, 24, 10)
    e(BROWN, 0, -4, 43, 36, n=10)
    for x in (-18, 18):
        e(INK, x, 4, 6)
    e(AMBER, 0, -17, 20, 15)
    e(INK, 0, -12, 11, 8)

    start("Lanterne")
    night()
    arc(WHITE, 0, 16, 21, 24, 5)
    box(ORANGE, 0, -5, 50, 45, 7)
    e(LEMON, 0, -6, 15, 20)
    for y in (-31, 19):
        box(RED, 0, y, 63, 15, 5)
    box(INK, 0, 28, 35, 9)

    start("Randonnée")
    for s in (-1, 1):
        line(AMBER, 6, s*78, -36, s*49, 35)
        line(BROWN, 13, s*55, 15, s*47, 36)
    box(GREEN, 0, -6, 76, 67, 12)
    box(LEAF, 0, 26, 86, 24, 8)
    box(AMBER, 0, -17, 52, 29, 7)
    for x in (-21, 21):
        box(INK, x, 20, 9, 34)

    start("Grand canyon")
    e(GOLD, 1, 1, 39)
    for s in (-1, 1):
        p(ORANGE, s*98, -32, s*84, 26, s*51, 33, s*40, -4, s*26, -7, s*14, -34)
        p(WINE, s*84, 26, s*78, -33, s*26, -33, s*49, -22, s*51, -2)
    p(TEAL, -62, -41, 13, -27, -14, -13, 48, -25, 9, -37, 53, -41)

    start("Bûcheron")
    pine(0, -34, 76)
    for s in (-1, 1):
        line(BROWN, 11, s*60, -36, s*-62, 34)
        p(SILVER, s*39, 20, s*62, 34, s*92, 16, s*73, -11)
        line(WHITE, 7, s*90, 14, s*75, -8)


def solaire():
    start("Photopiles")
    e(GOLD, 47, 18, 23)
    box(INK, -10, -20, 11, 40)
    p(WHITE, -87, -23, -58, 30, 68, 30, 39, -23)
    for i in range(5):
        for j in range(2):
            x, y = -78+i*24+12*j, -18+j*22
            p(SEA if i%2 else BLUE, x, y, x+21, y, x+31, y+19, x+10, y+19)

    start("Hélios")
    wings(ORANGE, GOLD)
    star(ORANGE, 0, 0, 43, 12, .66)
    e(GOLD, 0, 0, 28)
    e(LEMON, -7, 7, 13)

    start("Éoliennes")
    for x, y in [(-55, 4), (1, 19), (58, 2)]:
        line(TEAL, 6, x, -30, x, y)
        for a, b in points(x, y, 31, 31, 3, radians(60)):
            leaf(SKY, x, y, a, b, 6)
        e(INK, x, y, 6)
    p(GREEN, -94, -24, -39, -17, 39, -31, 97, -15, 66, -39, -64, -39)

    start("Courant vert")
    line(TEAL, 10, -97, -16, -69, 17, -43, -15, -18, -9)
    for y in (-15, 15):
        box(SILVER, 64, y, 62, 11, 4)
    box(MINT, 17, 0, 79, 69, 21)
    box(TEAL, 49, 0, 14, 77, 5)
    bolt(10, 0, .8, LEMON)

    start("Jeune pousse")
    e(GOLD, 24, 3, 33)
    leaf(TEAL, 0, -15, -82, 28, 21)
    leaf(LEAF, -1, -17, 82, 41, 23)
    line(GREEN, 7, 0, -27, 0, -12, 56, 22)
    e(TEAL, 0, -30, 96, 10)

    start("Pleine charge")
    box(INK, 81, 0, 26, 34, 6)
    box(WHITE, -8, 0, 164, 76, 11)
    box(INK, -8, 0, 154, 65, 6)
    for i, c in enumerate((TEAL, GREEN, MINT, LEAF)):
        box(c, -62+i*36, 0, 29, 53, 4)
    bolt(-8, 0, 1.08, LEMON)

    start("Tournesols")
    for x, r in [(-60, 28), (58, 27), (0, 40)]:
        star(ORANGE, x, 0, r, 12, .62)
        star(GOLD, x, 0, r*.91, 12, .63, 75)
        e(BROWN, x, 0, r*.45, n=10)
        e(AMBER, x+4, 3, r*.22, n=8)

    start("Satellite")
    night()
    line(WHITE, 6, -85, -19, 85, 21)
    for x in (-52, 52):
        box(BLUE, x, x/4, 54, 30)
        for i in (-1, 0, 1):
            box(CYAN, x+i*16, x/4, 10, 26)
    box(GOLD, 0, 0, 38, 47, 6)
    arc(WHITE, 0, 34, 27, 22, 13, 180, 360)
    e(RED, 0, 35, 6)

    start("Planète")
    for s in (-1, 1):
        for i in range(3):
            leaf(MINT if i%2 else LEAF, 0, -29, (99-i*14)*s, -11+i*23, 10)
    e(SEA, 0, 0, 42, n=20)
    p(MINT, -39, 9, -25, 33, 1, 39, 12, 23, -3, 15, 2, -1, -21, -8, -24, 7)
    p(LEAF, 4, 0, 26, 14, 40, 9, 38, -8, 17, -26, 4, -35, -6, -12)


def mistral():
    start("Phare")
    night()
    p(LEMON, 0, 17, -91, -5, -60, 28)
    p(RED, -19, -24, -11, 16, 11, 16, 19, -24)
    p(WHITE, -16, -8, 14, 4, 16, -7, -19, -20)
    box(GOLD, 0, 18, 26, 12)
    p(RED, -22, 24, 0, 39, 22, 24)
    sea()

    start("Goélands")
    e(ORANGE, 13, 6, 36)
    for x, y, r in [(-33, 7, 1), (54, 22, .62), (36, -21, .89)]:
        shape(WHITE, [(x+r*a, y+r*b) for a, b in [(-67, 15), (-29, 21), (0, 1), (24, 17), (58, 13),
                                                 (26, 7), (0, -18), (-33, 7)]])

    start("Voiles latines")
    for x, h, c in [(-54, 53, RED), (53, 44, ORANGE), (0, 68, WHITE)]:
        p(c, x-26, -11, x+12, h-24, x+18, -11)
        p(SEA, x+13, h-27, x+32, -11, x+22, -11)
        p(INK, x-33, -15, x+36, -15, x+19, -29, x-21, -29)
    arc(CYAN, 0, -12, 94, 25, 9, 180, 360)

    start("Lavande")
    e(GOLD, 37, 14, 26)
    for x in (-80, 67):
        e(TEAL, x, -11, 9, 25)
    for j in range(5):
        p(PURPLE if j%2 else LILAC, -100+j*40, -39, -41+j*16, 4, -28+j*16, 4, -63+j*40, -39)

    start("Olivier")
    for s in (-1, 1):
        line(TEAL, 6, s*-6, -35, s*53, -7, s*89, 30)
        for x, y in [(15, -26), (38, -12), (64, 3)]:
            leaf(LEAF, s*x, y, s*(x-3), y+38, 10)
            leaf(GREEN, s*x, y, s*(x+34), y-6, 9)
            e(INK, s*(x+3), y+10, 7, 10)

    start("Cerf-volant")
    cloud(63, -20, 15)
    cloud(-61, 15, 18)
    line(WHITE, 5, 16, -20, -22, -9, -48, -36, -88, -21)
    for x, y in [(-21, -9), (-52, -32)]:
        p(PINK, x-10, y-12, x+11, y, x-9, y+10)
    p(RED, 41, 42, 73, 9, 13, -21, 0, 21)
    p(GOLD, 41, 42, 25, 14, 0, 21)
    p(BLUE, 13, -21, 25, 14, 73, 9)

    start("Vieux moulin")
    e(GOLD, 34, 6, 32)
    e(GREEN, 0, -26, 94, 14)
    p(WHITE, -23, 10, 4, 10, 17, -33, -37, -33)
    p(RED, -34, 11, -11, 33, 14, 11)
    for x, y in points(-10, 11, 61, 32, 4, .65):
        line(BROWN, 8, -10, 11, x, y)
    e(INK, -10, 11, 8)

    start("Ancre")
    for c in (-1, 1):
        line(WHITE, 9, 0, -36, 46*c, -19, 71*c, 6)
        p(WHITE, 49*c, 4, 81*c, 17, 76*c, -14)
    line(WHITE, 11, 0, 24, 0, -35)
    box(GOLD, 0, 7, 72, 8)
    e(WHITE, 0, 26, 16)
    e(SEA, 0, 26, 8)

    start("Ballons")
    cloud(27, 4, 27)
    for x, y, r, c in [(-65, 8, 21, RED), (66, 4, 26, BLUE), (-11, 11, 30, ORANGE)]:
        e(c, x, y, r, n=10)
        e(LEMON, x, y, r*.44, r, n=10)
        box(BROWN, x, y-r-10, r*.6, 12, 2)


def tire(x, y, r):
    e(INK, x, y, r, n=12)
    e(SILVER, x, y, r*.6, n=10)
    e(SEA, x, y, r*.29, n=8)


def hazard():
    box(INK, 0, 0, 185, 69, 9)
    for x in range(-73, 69, 29):
        p(GOLD, x-15, -31, x-1, -31, x+27, 31, x+13, 31)


def bloc():
    start("Cubes")
    for x, y in [(-60, -8), (60, -8), (0, 9)]:
        e(AMBER, x, y, 34, n=6, angle=30)
        p(LEMON, x-30, y+17, x, y+34, x+30, y+17, x, y)
        p(ORANGE, x, y, x+30, y+17, x+30, y-17, x, y-34)

    start("Bouteur")
    box(GOLD, -23, -4, 102, 41, 8)
    box(AMBER, -36, 21, 49, 36)
    box(SKY, -31, 23, 29, 25)
    box(INK, -36, 40, 66, 8)
    line(GOLD, 10, 13, -15, 69, -15)
    p(ORANGE, 54, 16, 76, 15, 67, -14, 91, -33, 54, -33)
    box(INK, -22, -24, 124, 33, 15)
    for x in (-62, -21, 19):
        tire(x, -24, 17)

    start("Grue")
    line(AMBER, 8, -40, -36, -40, 40, 70, 21)
    box(GOLD, -40, -4, 21, 72)
    box(LEMON, 0, 23, 182, 12)
    line(INK, 5, 52, 21, 52, -9)
    box(ORANGE, 52, -18, 53, 26)
    box(INK, -40, -33, 62, 11)

    start("Chantier")
    hazard()
    e(INK, 0, 0, 43)
    arc(ORANGE, 0, -16, 34, 42, 27)
    box(GOLD, 0, 9, 15, 44, 5)
    box(LEMON, 0, -17, 78, 11, 4)

    start("Poutrelles")
    box(AMBER, 0, 0, 192, 42)
    for x in range(-80, 85, 32):
        e(INK, x, 0, 9, n=8)
    for y in (-25, 25):
        box(SILVER, 0, y, 199, 10)
    for x in (-45, 45):
        box(RED, x, 0, 14, 79, 3)

    start("Bétonnière")
    box(INK, 0, -18, 154, 13)
    box(GOLD, 49, 2, 57, 51, 7)
    box(SKY, 56, 12, 31, 21)
    p(SILVER, -91, 28, -52, 42, 8, 17, -4, -12, -56, -10)
    line(RED, 14, -43, 37, -61, -6)
    line(RED, 14, -14, 25, -31, -10)
    for x in (-56, -24, 57):
        tire(x, -26, 14)

    start("Maçonnerie")
    for j in range(3):
        for i in range(4-j%2):
            box((RED, ORANGE, AMBER)[(i+j)%3], i*44-66+j%2*22, 26*j-26, 41, 23, 3)

    start("Balises")
    for x, y in [(-64, -14), (62, -14), (0, 0)]:
        p(ORANGE, x-31, y-27, x-6, y+38, x+6, y+38, x+31, y-27)
        p(WHITE, x-21, y-4, x-15, y+12, x+15, y+12, x+21, y-4)
        box(RED, x, y-29, 71, 11, 3)

    start("Pelleteuse")
    box(INK, -31, -29, 112, 25, 11)
    box(GOLD, -34, -6, 106, 22)
    box(ORANGE, -26, 16, 47, 38)
    box(SKY, -21, 18, 26, 24)
    line(GOLD, 16, -7, 4, 44, 37, 77, -11)
    p(INK, 82, -5, 89, -27, 79, -39, 44, -34, 62, -24, 67, -7)
    for x in (-66, -32, 4):
        e(AMBER, x, -29, 9, n=8)


def mue():
    start("Chenille")
    spine = [(-76+i*24, v) for i, v in enumerate((0, 13, 9, -7, -13, 0, 13))]
    for x, y in spine:
        line(TEAL, 6, x, y-9, x-8, y-25)
    for i, (x, y) in enumerate(spine):
        e(LEAF if i%2 else MINT, x, y, 18)
    for x, y in spine:
        e(TEAL, x-4, y, 6)
    e(GREEN, 66, 12, 25)
    for x in (56, 76):
        e(WHITE, x, 18, 8)
        e(INK, x, 18, 4)

    start("Couleuvre")
    path = (-94, 0, -66, 23, -34, 18, -6, -22, 27, -25, 59, 12)
    line(TEAL, 32, *path)
    line(LEAF, 17, *path)
    e(GREEN, 63, 12, 27, 19)
    e(LEMON, 69, 17, 7)
    line(RED, 4, 85, 11, 98, 11)
    for x, y in [(-66, 22), (-26, 6), (15, -23)]:
        e(ORANGE, x, y, 8, n=4)

    start("Écailles")
    for j in range(3):
        for i in range(6-j%2):
            x, y = (i+j%2*.5)*30-75, -16+j*22
            p((TEAL, MINT, LEAF)[j], x-15, y+9, x+15, y+9, x+15, y-4, x, y-26, x-15, y-4)
            p(WHITE, x-9, y-4, x, y-17, x+5, y-10, x, y-11)

    start("Chrysalides")
    line(GREEN, 8, -96, 25, -20, 32, 89, 23)
    for x, c in [(-57, TEAL), (-3, MINT), (49, GOLD)]:
        line(TEAL, 5, x, 26, x, 13)
        p(c, x, 22, x+18, 5, x+15, -17, x, -41, x-14, -16, x-18, 5)
        p(LEMON, x-17, 5, x, -4, x+17, 5, x+13, -7, x, -14, x-13, -7)

    start("Paon")
    feathers = points(0, -29, 72, 57, 14)[0:8]
    for x, y in feathers:
        leaf(TEAL, 0, -38, x*1.25, y+8, 28)
    for x, y in feathers:
        e(MINT, x, y, 14)
        e(SEA, x, y, 8)
        e(GOLD, x+3, y, 4)
    e(BLUE, 0, -11, 15, 28)
    e(SEA, 1, 16, 13)
    p(ORANGE, 9, 16, 23, 11, 9, 8)

    start("Gecko")
    for s in (-1, 1):
        for j in (-1, 1):
            line(LEAF, 8, 7+21*s, 0, 9+s*31, 22*j, 8+s*22, j*33)
            e(MINT, 8+s*22, j*33, 7, n=6)
    line(GREEN, 10, -16, 0, -60, -17, -87, 0, -76, 27, -54, 19)
    e(GREEN, 6, 0, 40, 17)
    e(LEAF, 57, 0, 29, 19, n=7)
    for y in (-10, 10):
        e(INK, 64, y, 6)
    for x in (-17, 0, 17):
        e(GOLD, x, 0, 5)

    start("Plumes")
    for i, c in enumerate((PINK, CYAN, PURPLE)):
        x=-43+i*44
        p(c, x-33, -25, x-28, 8, x+13, 30, x+54, 37, x+34, 8, x+7, -7, x+12, -1)
        line(LEMON, 4, x-52, -37, x+32, 23)

    start("Mille-pattes")
    spine = [(x, 12*sin(x*.047)) for x in range(-65, 76, 23)]
    for x, y in spine:
        for s in (-1, 1):
            line(PLUM, 5, x, y, x-9, y+s*22, x-18, y+s*22)
    for x, y in spine:
        e(ORANGE, x, y, 16, n=8)
    for x, y in spine:
        e(GOLD, x, y, 10, n=8)
    e(WINE, 77, -3, 19)
    e(WHITE, 82, 3, 7)
    e(INK, 83, 4, 4)

    start("Sphinx")
    night()
    for s in (-1, 1):
        p(LILAC, 0, 0, s*21, 28, s*93, 22, s*69, -5, s*39, -9, s*24, -34, 0, -16)
        p(PURPLE, 0, 2, s*19, 20, s*72, 18, s*34, -4, s*22, -20)
        e(GOLD, s*35, 9, 10)
        e(WINE, s*35, 9, 6)
    e(ORANGE, 0, 0, 9, 31)


def archway(c, t):
    for x in (-60, 0, 60):
        h = 68 if x else 83
        box(c, x, -34+h/2-9, 43, h-18)
        p(t, x-28, h-52, x, h-26, x+28, h-52)
        box(LEMON, x, h-66, 12, 17, 5)
    box(c, 0, -24, 133, 30)
    box(INK, 0, -24, 24, 31, 9)


def dragon():
    start("Vouivre")
    p(RED, -94, 32, -32, 23, -49, 39, 11, 29, 38, 10, 76, 2, 91, -18, 24, -19, 52, -34, -10, -39, -51, -7, -83, -1, -50, 8)
    p(GOLD, -66, 42, -7, 31, 22, 9, -17, 13)
    p(WINE, -35, -5, 18, -12, 80, -13, 19, -21, 38, -30, -24, -21)
    p(LEMON, -14, 8, 20, 1, 5, -5)
    e(INK, 62, -4, 4)
    p(WHITE, 38, -11, 52, -11, 42, -24)

    start("Brasier")
    for x in (-61, 61):
        fire(x, -6, .83)
    fire(0, 0, 1.22)

    start("Fête des lanternes")
    line(INK, 5, -97, 40, 0, 26, 97, 40)
    for x in (-60, 0, 60):
        y = 6 if x else -4
        box(GOLD, x, y-26, 15, 31)
        e(WINE, x, y, 28, 29)
        e(RED, x, y, 17, 29)
        for d in (-26, 26):
            box(GOLD, x, y+d, 36, 7)
        e(LEMON, x, y, 14, n=4)

    start("Forteresse")
    e(ORANGE, -26, 5, 39)
    archway(PLUM, WINE)

    start("Œuf de lave")
    sparks(ORANGE)
    e(WINE, 0, -32, 76, 10)
    p(ORANGE, 0, 42, 19, 29, 33, -7, 26, -32, 0, -40, -27, -32, -33, -7, -19, 29)
    p(GOLD, -32, -7, -12, 18, 0, 4, 19, 20, 33, -7, 12, -26, -11, -7)
    line(WINE, 6, 0, 42, -7, 13, 9, -3, -5, -38)

    start("Excalibur")
    sparks(SKY)
    p(SILVER, -39, -21, -28, 3, 75, 31, 97, 27, 79, 8)
    p(WHITE, -34, -7, 97, 27, 75, 31, -28, 3)
    line(BROWN, 12, -81, -27, -36, -12)
    line(GOLD, 10, -45, 15, -26, -37)
    e(GOLD, -80, -26, 12, n=8)
    e(RED, -36, -12, 8)

    start("Torii")
    e(ORANGE, 0, 0, 37)
    for s in (-1, 1):
        line(RED, 13, 39*s, 26, 48*s, -39)
    box(RED, 0, 7, 130, 9)
    p(RED, -85, 41, 0, 30, 85, 41, 67, 20, -67, 20)
    line(INK, 6, -85, 41, 0, 33, 85, 41)

    start("Trésor")
    for x in (-78, 78):
        e(GOLD, x, -23, 18)
        e(AMBER, x, -23, 11)
        star(LEMON, x, 16, 11, 4, .34)
    box(BROWN, 0, -4, 108, 68, 12)
    box(INK, 0, -2, 111, 10)
    for x in (-36, 36):
        box(AMBER, x, -4, 13, 67)
    box(GOLD, 0, -7, 31, 25, 5)
    e(INK, 0, -7, 7)

    start("Ailes de feu")
    for s in (-1, 1):
        p(WINE, 0, -6, s*26, 33, s*96, 41, s*72, 13, s*87, -12, s*44, -8, s*55, -37, s*25, -19, 0, -31)
        p(RED, 0, -9, s*32, 26, s*78, 33, s*59, 12, s*69, -3, s*34, 4, s*41, -23)
        line(ORANGE, 6, 0, -12, s*32, 26, s*42, -15)
    fire(0, 0, .7)


def heart(c, x, y, r):
    for s in (-1, 1):
        e(c, x+s*r*.45, y+r*.25, r*.56, n=12)
    p(c, x-r*.96, y+r*.06, x, y-r, x+r*.96, y+r*.06)


def licorne():
    start("Crinière")
    sparks(SKY)
    p(PURPLE, -57, -32, -39, -6, -35, 16, -3, 33, 16, -2, 4, -32)
    p(PINK, -39, -33, -17, 8, -26, 19, 9, 29, 20, -16, 6, -39)
    p(GOLD, 19, 20, 62, 41, 35, 10)
    p(WHITE, -19, 42, 5, 24, 28, 24, 61, -8, 53, -23, 26, -19, 9, -7, 11, -39, -20, -39, -10, 7)
    e(INK, 20, 6, 5)
    e(ROSE, 47, -10, 7)

    start("Arc pastel")
    for j, c in enumerate((PINK, ROSE, LEMON, MINT, SKY, LILAC)):
        arc(c, 0, -26, 76-j*8, 68-j*8, 8)
    for x in (-68, 68):
        cloud(x, -27, 15)

    start("Confiserie")
    for x, c in [(-62, PINK), (0, PURPLE), (62, CYAN)]:
        line(WHITE, 7, x, -39, x, 5)
        e(c, x, 12, 26, n=18)
        for a, b in points(x, 12, 25, 25, 5):
            leaf(WHITE, x, 12, a, b, 6)
        e(LEMON, x, 12, 7)

    start("Féerie")
    sparks(PINK)
    line(LILAC, 10, -63, -29, 35, 11)
    line(PURPLE, 16, -72, -33, -33, -17)
    star(WHITE, 42, 12, 33)
    star(GOLD, 42, 12, 24)
    star(LEMON, -8, 30, 14, 4, .29)

    start("Cœur ailé")
    wings(WHITE, SKY)
    heart(WINE, 0, 1, 43)
    heart(PINK, 0, 5, 36)
    star(WHITE, -15, 18, 12, 4, .27)

    start("Nuage rose")
    sparks(LILAC)
    cloud(0, -8, 32, ROSE)
    for x in (-19, 19):
        arc(PLUM, x, 1, 9, 9, 4, 180, 360)
        e(PINK, x*1.5, -12, 7, 4)
    heart(RED, 0, -13, 7)

    start("Cristaux")
    for x, c, t in [(-61, LILAC, PLUM), (58, MINT, TEAL), (0, ROSE, PINK)]:
        e(t, x, 0, 33, 41 if not x else 30, n=6, angle=90)
        p(c, x, 0, x, 39 if not x else 30, x+28, 17, x+28, -16, x, -35)
        p(WHITE, x-28, 17, x, 31, x, 0)
    star(LEMON, 42, 24, 10, 4, .31)

    start("Forêt enchantée")
    e(LEMON, 14, 4, 33)
    for x, h, c in [(-73, 50, LILAC), (-40, 77, PURPLE), (29, 47, PINK), (64, 72, LILAC)]:
        pine(x, -38, h, c)
    star(WHITE, 3, 28, 14, 4, .34)
    cloud(-9, -32, 21)

    start("Carrosse")
    sparks(GOLD)
    p(AMBER, -74, -22, -71, -14, 74, -14, 71, -22)
    e(PINK, 0, 5, 48, 30)
    e(WHITE, 0, 6, 24, 26)
    e(SKY, 0, 9, 18, 18)
    star(GOLD, 0, 35, 12)
    for x in (-43, 43):
        e(GOLD, x, -22, 19)
        e(PLUM, x, -22, 14)
        star(LEMON, x, -22, 13, 6, .27)


def neon():
    start("Cassette")
    box(NIGHT, 0, 0, 147, 83, 10)
    box(PINK, 0, 5, 129, 56, 6)
    box(LEMON, 0, 19, 128, 10)
    box(INK, 0, 0, 106, 28, 12)
    box(CYAN, 0, 0, 27, 11)
    for x in (-37, 37):
        e(WHITE, x, 0, 14)
        star(PLUM, x, 0, 10, 6, .47)
    p(PURPLE, -43, -40, -30, -24, 30, -24, 43, -40)

    start("Vinyle")
    bands(CYAN, PINK, PURPLE)
    e(INK, 0, 0, 43, n=24)
    for s in (-1, 1):
        p(PLUM, s*11, 0, s*31, s*27, s*41, s*7)
        p(BLUE, s*11, 0, s*39, s*15, s*41, s*7)
    e(GOLD, 0, 0, 17)
    e(INK, 0, 0, 6)

    start("Casque")
    for x in range(-90, 91, 12):
        box(CYAN, x, 0, 6, 36+24*sin(x*.13), 2)
    arc(INK, 0, -6, 57, 49, 12)
    for x in (-52, 52):
        box(PINK, x, -16, 34, 45, 11)
        box(PURPLE, x*.74, -16, 14, 50, 5)

    start("Stéréo")
    box(INK, 0, 0, 180, 79, 9)
    for x in (-52, 52):
        for r, c in [(30, PURPLE), (23, NIGHT), (14, CYAN)]:
            e(c, x, 0, r)
    for j, c in enumerate((PINK, CYAN, GOLD)):
        box(c, 0, 21-j*20, 24, 10)

    start("Clavier")
    p(PINK, -99, -25, -72, 35, 98, 35, 74, -25)
    for i in range(10):
        x=-77+i*16
        p(WHITE, x, -30, x+14, -30, x+5, 17, x-9, 17)
    for i in (0, 1, 3, 4, 5, 7, 8):
        x=-67+i*16
        p(INK, x, 16, x+9, 16, x+14, -14, x+5, -14)

    start("Disco")
    sparks(PINK)
    e(NIGHT, 0, 0, 43, n=20)
    for x in range(-28, 29, 14):
        for y in range(-28, 29, 14):
            if hypot(x, y)<35:
                box((CYAN, BLUE, PINK, PURPLE, LILAC)[(x+y*2)%5], x, y, 12, 12)
    star(WHITE, 17, 17, 21, 4, .27)

    start("Synthwave")
    e(ORANGE, 0, 0, 42, n=22)
    for j, c in enumerate((PINK, PURPLE, NIGHT)):
        box(c, 0, -6-j*12, 84-9*j, 9)
    for s in (-1, 1):
        p(NIGHT, s*98, -25, s*60, 14, s*38, -5, s*31, 2, 0, -28, s*35, -40)
        line(CYAN, 4, s*96, -25, s*60, 15, s*38, -4, s*31, 2, 0, -28)

    start("Égaliseur")
    for i, h in enumerate((3, 5, 7, 4, 2, 6, 8, 7, 3, 5, 7, 4, 2)):
        for y in range(h):
            box((PURPLE, BLUE, CYAN, MINT, GOLD, ORANGE, PINK, RED)[y], 15*i-90, 10*y-35, 12, 8)

    start("Lunettes")
    box(INK, 0, 13, 195, 14, 6)
    for s in (-1, 1):
        p(PINK, s*4, 24, s*94, 24, s*76, -27, s*24, -27)
        p(NIGHT, s*17, 15, s*82, 15, s*68, -18, s*31, -18)
        for i in range(3):
            box((ORANGE, PINK, PURPLE)[i], s*49, 8-10*i, 56-9*i, 6)
        star(WHITE, s*68, 18, 13, 4, .26)


def checker(x, y, nx, ny, w):
    for i in range(nx):
        for j in range(ny):
            box(WHITE if (i+j)%2 else INK, x+i*w, y+j*w, w, w)


def helmet(c):
    e(INK, 0, 6, 37, 35)
    e(c, 0, 7, 33, 31)
    p(c, -33, 1, -29, -32, 45, -32, 39, 2)
    p(INK, -9, 16, 43, 12, 39, -6, 0, -9)
    p(SKY, 0, 11, 37, 9, 22, 4)
    line(WHITE, 6, -25, -14, 31, -16)


def dragster():
    start("Damier")
    bands(RED, ORANGE, GOLD)
    for i in range(10):
        for j in range(4):
            x, y = -90+i*17+3*j, -37+j*18+5*sin(i)
            p(INK if (i+j)%2 else WHITE, x, y, x+17, y, x+20, y+18, x+3, y+18)

    start("Numéro 07")
    bands(RED, WHITE, RED)
    p(INK, -49, -39, -25, 39, 57, 39, 33, -39)
    box(WHITE, -11, 0, 29, 54, 9)
    box(INK, -11, 0, 11, 34, 3)
    line(GOLD, 11, 10, 22, 37, 22, 15, -26)

    start("Plein gaz")
    for j, c in enumerate((RED, ORANGE, LEMON)):
        k=1-j*.26
        shape(c, [(95+(x-95)*k, y*k) for x, y in [(-95, 8), (-29, 21), (-44, 37), (12, 23),
             (0, 39), (62, 28), (91, 14), (97, -6), (75, -27), (-22, -39), (1, -19), (-76, -28), (-42, -6)]])

    start("Pistons")
    checker(-87, -13, 14, 3, 13)
    for s in (-1, 1):
        line(INK, 19, s*36, -32, -s*44, 23)
        line(SILVER, 10, s*36, -32, -s*44, 23)
        line(INK, 33, s*35, 18, s*54, 31)
        line(WHITE, 30, s*38, 20, s*51, 29)

    start("Roue ailée")
    wings(WHITE, GOLD)
    tire(0, 0, 42)
    for x, y in points(0, 0, 18, 18, 6):
        e(INK, x, y, 5)

    start("Turbo")
    bands(ORANGE, RED)
    medal(INK, SILVER)
    for x, y in points(0, 0, 31, 31, 8):
        p(CYAN, 0, 0, x, y, .50*x-.61*y, .50*y+.61*x)
    e(WHITE, 0, 0, 10)

    start("Voltage")
    for i, c in enumerate((ORANGE, GOLD, WHITE)):
        bolt(i*55-55, 0, 1.3, c)

    start("Champion")
    checker(-81, -8, 10, 2, 18)
    p(GOLD, -32, 35, 32, 35, 25, 4, 7, -6, 7, -23, 27, -31, 27, -36, -27, -36, -27, -31, -7, -23, -7, -6, -25, 4)
    for s in (-1, 1):
        line(AMBER, 8, 30*s, 26, 47*s, 23, 42*s, 8, 19*s, 0)
    star(WHITE, 0, 16, 14)

    start("Grand Prix")
    bands(INK, RED, WHITE)
    helmet(ORANGE)


def militaire():
    start("Camouflage")
    box(GREEN, 0, 0, 183, 76, 10)
    for i in range(6):
        x = i*28-77
        y = 12*(-1)**i
        p((INK, '77804c', 'b6b265')[i%3], x-15, y-13, x-7, y+15, x+19, y+23, x+26, y-3, x+11, y-7, x+4, y-22)

    start("Escadrille")
    wings('a8af70', TEAL)
    medal(TEAL, LEMON)
    star(WHITE, 0, 0, 28)

    start("Parachutage")
    cloud(-62, 0, 18)
    cloud(62, 16, 17)
    for x in (-41, 0, 41):
        line(WHITE, 4, x, 10, 0, -25)
    for j, c in enumerate((GREEN, LEAF, TEAL)):
        arc(c, 0, 8, 48-j*14, 34-j*2, 15-j*3)
    box(AMBER, 0, -30, 37, 21, 3)

    start("Ravitaillement")
    for i, c in enumerate((TEAL, GREEN, AMBER)):
        x=i*59-59
        box(INK, x+13, 32, 20, 12)
        box(c, x, -3, 54, 65, 6)
        for s in (-1, 1):
            line(LEMON, 5, x-17, s*20-3, x+17, -20*s-3)

    start("Radar")
    bands(TEAL, GREEN)
    for r, c in [(43, INK), (37, LEAF), (32, TEAL), (24, LEAF), (19, TEAL)]:
        e(c, 0, 0, r, n=18)
    p(MINT, 0, 0, 31, 8, 17, 29)
    e(LEMON, -13, 6, 6)
    e(RED, 23, -14, 6)

    start("Galons")
    for i, c in enumerate((TEAL, GOLD, WHITE)):
        y=36-21*i
        p(c, -82, y, 0, y-23, 82, y, 82, y-14, 0, y-37, -82, y-14)

    start("Voltige")
    for j, c in enumerate((BLUE, WHITE, RED)):
        y = 15-j*14
        p(c, -96, y, -96, y-11, 4, 2)
    p(TEAL, -48, 20, -28, 20, -8, 9, 24, 9, -14, 39, 17, 39, 59, 9, 90, 5, 96, 0, 90, -5,
      59, -9, 17, -39, -14, -39, 24, -9, -8, -9, -28, -20, -48, -20, -34, 0)
    e(SKY, 60, 0, 19, 6)

    start("Insigne")
    for s in (-1, 1):
        line(GOLD, 5, 28*s, -28, 75*s, 12)
        for j in range(3):
            x, y=42+j*14, -21+j*13
            leaf(LEAF, x*s, y, (x+25)*s, y+6, 7)
            leaf(GREEN, x*s, y, (x-4)*s, y+26, 7)
    crest(TEAL, GOLD)
    star(WHITE, 0, 0, 23)

    start("Chasseurs alpins")
    mountains()
    for x in (-76, -52, 60):
        pine(x, -39, 51, GREEN)
    line(GOLD, 7, -23, -35, 26, 28)
    line(GOLD, 7, 23, -35, -26, 28)
    e(TEAL, 0, 0, 22)
    star(WHITE, 0, 0, 17)


def beacon(x, c, shine):
    p(c, x-31, -24, x-24, 20, x-12, 31, x+12, 31, x+24, 20, x+31, -24)
    box(shine, x-7, 4, 12, 39, 5)
    box(INK, x, -27, 74, 14, 4)
    for s in (-1, 1):
        for j in range(2):
            line(shine, 6, x+s*32, 7+11*j, x+s*44, 10+19*j)


def crs():
    start("Protection")
    bands(BLUE, WHITE, RED)
    crest(SEA)
    p(WHITE, 0, 26, 17, 6, 9, 10, 20, -7, 4, -3, 4, -21, -4, -21, -4, -3, -20, -7, -9, 10, -17, 6)

    start("Gyrophares")
    beacon(-49, BLUE, SKY)
    beacon(49, RED, ROSE)

    start("Mégaphone")
    for x in (43, 72):
        arc(SKY, x, 0, 21, 34, 8, -70, 70)
    box(INK, -40, -20, 17, 39, 4)
    box(SEA, -59, 2, 47, 37, 6)
    p(WHITE, -53, 18, 24, 39, 24, -37, -53, -13)
    box(RED, 21, 2, 12, 79, 6)

    start("Barrage")
    for x in (-65, 65):
        box(INK, x, -5, 13, 66)
        e(GOLD, x, 27, 13)
        e(LEMON, x, 27, 6)
    box(WHITE, 0, -6, 183, 34, 4)
    for x in range(-75, 65, 35):
        p(RED, x, -23, x+16, -23, x+34, 11, x+18, 11)

    start("Radio")
    for s in (-1, 1):
        for x in (36, 57):
            arc(CYAN, x*s, 0, 31, 34, 7, 180*(s<0)-63, 180*(s<0)+63)
    box(INK, -16, 26, 9, 36)
    box(INK, 0, -6, 63, 69, 7)
    box(MINT, 0, 8, 46, 16, 3)
    for y in (-10, -20, -30):
        box(SILVER, 0, y, 35, 5)

    start("Brigade canine")
    bands(BLUE, CYAN, WHITE)
    e(INK, 0, -18, 31, 22)
    for x in (-36, -13, 13, 36):
        e(INK, x, 22 if abs(x)<15 else 9, 10, 15)

    start("Képi")
    wings(SEA, BLUE)
    p(INK, -44, -16, -53, 27, 48, 27, 42, -16, 68, -31, -30, -24)
    box(SEA, 0, 30, 106, 13, 5)
    box(GOLD, 0, -5, 89, 8)
    star(WHITE, 0, 11, 13)

    start("Cocarde")
    for j, c in enumerate((BLUE, WHITE, RED)):
        y=24-j*23
        line(c, 16, -89, y-6, -37, y+5, 37, y-6, 89, y+5)
    for r, c in [(42, INK), (38, RED), (28, WHITE), (16, BLUE)]:
        e(c, 0, 0, r, n=20)

    start("Patrouille")
    box(BLUE, 0, 31, 41, 13)
    p(WHITE, -95, -20, -85, 8, -51, 12, -32, 29, 30, 29, 56, 8, 93, -1, 96, -22)
    p(SKY, -39, 8, -28, 23, 26, 23, 44, 8)
    box(SEA, 0, -8, 179, 12)
    box(RED, 0, -8, 33, 12)
    for x in (-55, 55):
        tire(x, -19, 18)


def pompier():
    start("Feu sacré")
    wings(GOLD, RED)
    crest(WINE, GOLD)
    fire(0, 0, .78)

    start("Borne")
    for s in (-1, 1):
        line(CYAN, 7, s*28, 0, s*64, 17, s*92, 6)
        line(SKY, 5, s*39, -5, s*62, -4, s*87, -23)
    box(RED, 0, -4, 45, 68)
    box(WINE, 0, -34, 61, 13)
    e(RED, 0, 25, 24, 14)
    box(WINE, 0, 18, 62, 8)
    box(AMBER, 0, -2, 67, 15)
    e(GOLD, 0, -2, 14, n=8)

    start("Grande échelle")
    for s in (-1, 1):
        y=s*17
        line(RED, 10, -92, -20+y, 91, 20+y)
    for x in range(-79, 80, 20):
        line(SILVER, 8, x+4, x*.22-15, x-4, x*.22+15)

    start("Casque de feu")
    bands(WINE, GOLD, RED)
    helmet(GOLD)
    box(WINE, -17, 22, 12, 24, 4)
    box(AMBER, -42, -23, 76, 11, 5)

    start("Extincteur")
    e(WHITE, 59, 15, 37, 16)
    cloud(54, -2, 21)
    line(INK, 7, -46, 24, -16, 30, 9, 13)
    p(INK, 2, 14, 21, 23, 21, -4, 1, 7)
    box(INK, -52, 32, 48, 10)
    box(RED, -48, -8, 49, 60, 8)
    box(WHITE, -48, -9, 47, 27)
    fire(-48, -9, .35)

    start("Lance à eau")
    for j, c in enumerate((BLUE, CYAN, SKY)):
        y=16-16*j
        p(c, -5, 0, 42, 18+y, 84, 20+y, 98, 8+y, 56, 9+y, 26, 2+y)
    line(RED, 18, -98, -29, -72, -23, -43, -2)
    line(INK, 23, -61, -19, -22, -5)
    line(SILVER, 14, -32, -9, -3, 2)
    e(WHITE, 57, -31, 6)

    start("Dalmatien")
    bands(RED, WHITE, WINE)
    for s in (-1, 1):
        e(INK, s*43, 4, 21, 31)
    e(WHITE, 0, 0, 45, 40)
    e(INK, -19, 9, 16)
    e(WHITE, -18, 9, 6)
    e(INK, 19, 9, 7)
    e(INK, 0, -11, 12, 9)
    e(RED, 0, -26, 7, 9)

    start("Bombardier d’eau")
    p(GOLD, -94, 32, -67, 32, -60, 18, 51, 18, 85, 6, 72, -6, -71, -6)
    p(RED, -67, 34, -93, 34, -93, 0, -68, 2)
    p(SKY, 48, 14, 73, 4, 48, 4)
    p(ORANGE, -37, 37, -12, 37, 21, 8, 4, 8, -31, -16, -51, -16, -11, 7)
    for i in range(6):
        x=-6+15*i
        leaf(CYAN, x, -8, x-18, -41+8*(i%2), 6)

    start("Caserne")
    box(RED, 0, -11, 178, 54)
    box(WINE, 0, 15, 189, 12)
    for x in (-57, 0, 57):
        box(INK, x, -18, 44, 42, 7)
        for y in (-8, -18, -28):
            box(SILVER, x, y, 34, 6)
    box(RED, 0, 25, 60, 34, 5)
    star(LEMON, 0, 23, 17, 6, .58)
