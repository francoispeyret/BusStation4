"""Pont tournant encastré. Dans Blender, le tablier pivote autour de son axe Z."""
from math import cos, sin, tau

CENTER = (.72, 0, 0)
AXIS = -.55
STEEL, EDGE, BLACK, SILVER = '424362', '606080', '202036', 'a4a0b0'
BRASS, GOLD = 'b86f37', 'ffc14c'
STEPS = 96


def polar(r, a, z):
    return r*cos(a), r*sin(a), z


def band(geometry, inner, outer, low, high, color, start=0, end=tau, steps=STEPS):
    """Profil de révolution du chanfrein intérieur au chanfrein extérieur."""
    points = [polar(r, start+(end-start)*i/steps, z)
              for i in range(steps+1) for r,z in [(inner,low), (outer,high)]]
    geometry(points, [(i,i+1,i+3,i+2) for i in range(0,2*steps,2)], color)


def tracks(geometry, moving):
    # Couper les deux moitiés des grilles au cercle, même sur les petits barreaux.
    # Les rails conservent leurs cotes et l'ouverture jaune sur l'allée.
    radius = 3.21 if moving else 3.89
    limit = radius*cos(tau/(2*STEPS))
    # Commencer par les quatre axes pour réduire le nombre de découpes des longs rails.
    angles = [(i+.5)*tau/STEPS for i in range(STEPS)]
    normals = [(cos(a),sin(a)) for a in sorted(angles, key=lambda a: a % (tau/4))]

    def plate(x, y, w, d, z, color):
        def draw(path):
            n = len(path)
            points = [(a,b,c) for c in (.009 if moving else -.007,z) for a,b in path]
            faces = [(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
            geometry(points, faces + [range(n,2*n)], color)

        poly = [(x+sx*w/2,y+sy*d/2) for sx,sy in ((-1,-1),(1,-1),(1,1),(-1,1))]
        if max(a*a+b*b for a,b in poly) <= limit**2:
            if moving:
                draw(poly)
            return
        if max(0,abs(x)-w/2)**2 + max(0,abs(y)-d/2)**2 > radius**2:
            if not moving:
                draw(poly)
            return
        # À chaque facette du cercle, isoler la partie fixe à l’extérieur.
        # Le polygone restant à la fin appartient au plateau mobile.
        for nx,ny in normals:
            inside, outside = [], []
            ax,ay = poly[-1]
            u = ax*nx+ay*ny-limit
            for bx,by in poly:
                v = bx*nx+by*ny-limit
                if u*v < 0:
                    cut = (ax+(bx-ax)*u/(u-v), ay+(by-ay)*u/(u-v))
                    inside.append(cut)
                    outside.append(cut)
                (inside if v <= 0 else outside).append((bx,by))
                ax,ay,u = bx,by,v
            if not moving and len(outside) >= 3:
                draw(outside)
            if len(inside) < 3:
                return
            poly = inside
        if moving:
            draw(poly)

    plate(0,.71,4.14,9.84,.016,'383347')
    plate(0,.71,1.79,9.79,.022,'191627')
    for j in range(-6,7):
        plate(0,.71+j*.748,1.74,.728,.033,'41384d' if j%3 else '373548')
    for s in (-1,1):
        plate(s*2.15,.71,.16,10.05,.024,GOLD)
        plate(s*1.77,-4.27,.91,.14,.026,GOLD)
        for j in range(3):
            plate(s*2.15,-4.67-j*.54,.13,.29,.017,'e29a42')
        for x in [.9,1.86,2.035]:
            plate(x*s,.71,.052,9.8,.052,EDGE)
        for j in range(-8,9):
            y = .71+j*.572
            plate(1.38*s,y,.86,.54,.046,'4e465b')
            for n in range(5):
                plate(1.38*s,y-.19+n*.095,.66,.048,.05,'272435')
        for j in range(16):
            plate(1.94*s,j*.62-3.94,.12,.19,.024,'e29a42')
    plate(0,5.69,4.44,.14,.026,GOLD)


def fixed(geometry, pole):
    tracks(geometry, False)
    # Gorge en retrait et engrenage apparent, bordés d'un anneau de protection.
    band(geometry,3.407,3.62,-.003,-.003,BLACK)
    for i in range(64):
        a = i*tau/64
        points = [polar(r,a+t,z) for r,z,d in [(3.46,.008,.024),(3.50,.033,.026),
                                               (3.62,.033,.029),(3.62,-.002,.029),
                                               (3.46,-.002,.024)] for t in (-d,d)]
        geometry(points,[(i,i+2,i+3,i+1) for i in range(0,8,2)] + [(8,6,4,2,0),(1,3,5,7,9)], BRASS)
    band(geometry,3.62,3.65,-.003,.045,SILVER)
    band(geometry,3.65,3.82,.045,.045,STEEL)
    band(geometry,3.82,3.89,.045,.009,EDGE)
    for i in range(24):
        a = tau*i/24
        band(geometry,3.67,3.79,.048,.048,GOLD,a+.04,a+tau/24-.04,4)
        pole(*polar(3.724,a,.045),.055,.004,BLACK,n=8)
        pole(*polar(3.724,a,.049),.036,.003,SILVER,n=6)


def deck(geometry, pole):
    pole(0,0,-.006,3.406,.015,BLACK,n=STEPS)
    tracks(geometry, True)
    band(geometry,3.21,3.24,.009,.038,SILVER)
    band(geometry,3.24,3.32,.038,.038,BRASS)
    band(geometry,3.32,3.38,.038,.038,GOLD)
    band(geometry,3.38,3.406,.038,.009,STEEL)
    # Plaques de visite latérales, rivetées et marquées dans le sens de rotation.
    for a in (0,tau/2):
        for i in range(-2,3):
            phi = a+i*.28
            edges = [phi+j*.045 for j in range(-3,4)]
            points = [polar(r,t,.018) for t in edges for r in (2.26/abs(cos(t)),3.16)]
            geometry(points,[(j,j+1,j+3,j+2) for j in range(0,12,2)],STEEL if i%2 else '4e465b')
            for t in (phi-.079,phi+.079):
                pole(*polar(3.06,t,.018),.048,.01,SILVER,n=6)
        for s in (-1,1):
            arrow = [(2.60,.026),(2.77,.026),(2.77,.19),(2.92,.19),
                     (2.685,.325),(2.44,.19),(2.60,.19)]
            geometry([polar(r,a+s*t,.022) for r,t in arrow],
                     [range(7) if s>0 else range(6,-1,-1)],GOLD)
