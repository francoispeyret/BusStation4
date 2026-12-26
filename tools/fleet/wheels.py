"""Roues de la flotte. Depuis la racine lancer blender -b --factory-startup -P tools/fleet/wheels.py."""
import json
from functools import cache
from math import cos, sin, tau, pi
from pathlib import Path

import bpy

ROOT = Path(__file__).resolve().parents[2]
MODELS = ROOT / "tools/mesh_bake"
OUT = ROOT / "build/fleet"
OUT.mkdir(exist_ok=True, parents=True)
FLEET = json.loads((MODELS / "fleet.json").read_text())[1:]
INK, IRON, STEEL, WHITE = '18223b', '414f70', '9db8d0', 'fff3d4'
GOLD, SKY, RED = 'ffc62e', '73ecff', 'f83646'
SPECTRUM = ('ff4f8d', 'ff9132', 'ffe046', '55d78b', '239beb', '9964ff')

# La couleur du voile, les deux accents et le fond rappellent la livrée du bus.
# Chaque dessin indique son profil, le nombre de bras ou de dents et la finition
# du pneu. La première case des dix reprend le GLB original, même pour le Dragster.
SERIES = {
    "lagon": ("0dd2b2 ff7965 fff4ca 095870", [
        ("Bouée", "float", 4, "white"), ("Hibiscus", "petals", 5, "ring"),
        ("Alizé", "prop", 3, "slim"), ("Étoile de mer", "star", 5, "pearl"),
        ("Longboard", "board", 3, "white"), ("Écume", "bubbles", 8, "wide"),
        ("Gouvernail", "helm", 8, "ring"), ("Nautile", "curl", 5, "slim"),
        ("Vague", "surf", 1, "white"),
    ]),
    "ecolier": ("ffbf22 f43b45 fff2b4 244266", [
        ("Récré", "pencils", 6, "ring"), ("Compas", "wire", 7, "white"),
        ("Bon point", "badge", 5, "wide"), ("Moulinet", "pinwheel", 4, "slim"),
        ("Préau", "blocks", 6, "pearl"), ("Sonnette", "bell", 2, "white"),
        ("Marelle", "checks", 16, "wide"), ("Toupie", "curl", 3, "ring"),
        ("Passage", "bars", 5, "dots"),
    ]),
    "nocturne": ("39cafa 9779ff ffe69d 271f5c", [
        ("Minuit", "moon", 3, "slim"), ("Polaris", "compass", 4, "ring"),
        ("Astre", "orbit", 3, "wide"), ("Aube", "sunset", 6, "white"),
        ("Voie lactée", "swirl", 7, "pearl"), ("Comète", "tails", 4, "slim"),
        ("Nébuleuse", "petals", 9, "ring"), ("Éclipse", "segments", 5, "wide"),
        ("Dernier car", "clock", 12, "dots"),
    ]),
    "imperiale": ("e42945 ffd66c fff2c5 203361", [
        ("Couronne", "crown", 3, "white"), ("Piccadilly", "flag", 4, "ring"),
        ("Régence", "wire", 12, "slim"), ("Rose anglaise", "rosette", 5, "pearl"),
        ("Palais", "royal", 6, "wide"), ("Westminster", "clock", 3, "white"),
        ("Majesté", "rays", 12, "dots"), ("Tamise", "prop", 6, "ring"),
        ("Diamant", "jewel", 8, "wide"),
    ]),
    "belvedere": ("16c4b8 ff654c ffce61 0d556b", [
        ("Panorama", "peaks", 2, "white"), ("Grand tour", "compass", 8, "slim"),
        ("Croisière", "helm", 6, "wide"), ("Escapade", "lobes", 5, "ring"),
        ("Horizon", "sunset", 4, "pearl"), ("Promenade", "wire", 9, "white"),
        ("Postale", "tails", 6, "dots"), ("Brise", "fan", 8, "wide"),
        ("Balcon", "arch", 6, "slim"),
    ]),
    "lilas": ("f86a93 ffc16a fff3c8 57316e", [
        ("Floraison", "rosette", 7, "white"), ("Carillon", "bell", 4, "ring"),
        ("Belle Époque", "arch", 9, "pearl"), ("Bouton d’or", "petals", 8, "slim"),
        ("Dentelle", "wire", 11, "white"), ("Pivoine", "curl", 7, "wide"),
        ("Vitrail", "royal", 8, "slim"), ("Jardin", "lobes", 4, "ring"),
        ("Glycine", "bubbles", 6, "pearl"),
    ]),
    "bivouac": ("ff9046 c0e775 ffe1aa 315549", [
        ("Camp de base", "tent", 3, "grip"), ("Boussole", "compass", 6, "dots"),
        ("Sous-bois", "pine", 1, "mud"), ("Raid", "hex", 5, "grip"),
        ("Plateau", "peaks", 3, "ring"), ("Plein nord", "needle", 4, "wide"),
        ("Corde", "rope", 14, "grip"), ("Piste", "rally", 6, "mud"),
        ("Braise", "flame", 1, "dots"),
    ]),
    "solaire": ("04dbc2 ffbd18 c0fffa 135587", [
        ("Photosphère", "rays", 10, "slim"), ("Cellules", "honey", 6, "ring"),
        ("Flux", "orbit", 2, "wide"), ("Photon", "energy", 3, "slim"),
        ("Hélios", "flare", 12, "dots"), ("Pulsar", "pulse", 2, "ring"),
        ("Solstice", "fan", 11, "white"), ("Courant", "bolt", 1, "wide"),
        ("Prisme", "jewel", 6, "pearl"),
    ]),
    "mistral": ("ff5d52 92eee4 fff2c9 983150", [
        ("Croisette", "dome", 3, "white"), ("Ailerons", "wing", 3, "slim"),
        ("Tourbillon", "prop", 5, "ring"), ("Riviera", "surf", 2, "pearl"),
        ("Corniche", "wire", 8, "white"), ("Cyclone", "swirl", 9, "wide"),
        ("Océane", "board", 2, "ring"), ("Éventail", "arch", 5, "white"),
        ("Rafale", "fan", 6, "slim"),
    ]),
    "bloc": ("ffbd33 d35233 fff0c1 45374c", [
        ("Engrenage", "gear", 8, "mud"), ("Écrou", "hex", 6, "grip"),
        ("Chantier", "bars", 4, "dots"), ("Rivets", "rivets", 8, "mud"),
        ("Tenailles", "claws", 3, "wide"), ("Forge", "flame", 2, "grip"),
        ("Coffrage", "blocks", 4, "ring"), ("Herse", "spikes", 8, "mud"),
        ("Marteau", "piston", 5, "grip"),
    ]),
    "mue": ("36c8ae ed7953 ffc66c 126673", [
        ("Écailles", "lobes", 7, "grip"), ("Laiton", "rivets", 6, "dots"),
        ("Engrenage", "gear", 11, "wide"), ("Accouplement", "chain", 6, "mud"),
        ("Spirale", "curl", 6, "ring"), ("Poulie", "rope", 10, "grip"),
        ("Rotule", "hex", 8, "slim"), ("Récup’", "blocks", 7, "mud"),
        ("Vapeur", "piston", 3, "white"),
    ]),
    "dragon": ("14db98 ff6437 ffd554 194748", [
        ("Œil de jade", "eye", 1, "ring"), ("Serres", "claws", 4, "grip"),
        ("Brasier", "flame", 3, "wide"), ("Épines", "spikes", 6, "slim"),
        ("Écailles", "rosette", 8, "mud"), ("Croc", "fang", 5, "ring"),
        ("Souffle", "swirl", 6, "wide"), ("Ailes", "wing", 4, "dots"),
        ("Dragon d’or", "tails", 3, "pearl"),
    ]),
    "licorne": ("ff78ae 95ebff fff3b9 7855bf", [
        ("Magie", "star", 4, "pearl"), ("Arc-en-ciel", "rainbow", 6, "white"),
        ("Quartz", "jewel", 5, "ring"), ("Coton", "bubbles", 7, "wide"),
        ("Féerie", "petals", 6, "slim"), ("Galop", "wing", 5, "pearl"),
        ("Diadème", "crown", 5, "white"), ("Sucette", "pinwheel", 8, "slim"),
        ("Poussière", "orbit", 4, "ring"),
    ]),
    "neon": ("fc4bc2 43fbe4 ffec75 512885", [
        ("Boule disco", "disco", 8, "slim"), ("Égaliseur", "equalizer", 7, "ring"),
        ("Laser", "rays", 9, "wide"), ("Piste", "checks", 12, "white"),
        ("Vinyle", "record", 3, "slim"), ("Spectre", "pinwheel", 6, "ring"),
        ("Basses", "pulse", 3, "pearl"), ("Stroboscope", "segments", 8, "wide"),
        ("Nuit fluo", "energy", 4, "slim"),
    ]),
    "dragster": ("ff582c ffbd26 fff2ca 8c2145", [
        ("Chicane", "checks", 20, "race"), ("Sprint", "rally", 5, "ring"),
        ("Turbo", "fan", 9, "race"), ("Podium", "badge", 6, "slim"),
        ("Plein gaz", "bolt", 2, "wide"), ("Bitume", "tails", 5, "race"),
        ("Départ", "bars", 3, "ring"), ("Vortex", "swirl", 5, "slim"),
        ("V8", "piston", 8, "race"),
    ]),
    "militaire": ("98bb55 fdcc65 fff1bd 285a53", [
        ("Étoile", "badge", 5, "mud"), ("Chenilles", "chain", 8, "grip"),
        ("Barda", "rivets", 5, "wide"), ("Cap", "needle", 8, "mud"),
        ("Blindage", "hex", 7, "grip"), ("Galons", "stripes", 3, "dots"),
        ("Manœuvre", "gear", 6, "ring"), ("Treuil", "rope", 12, "mud"),
        ("Tout-terrain", "rally", 4, "grip"),
    ]),
    "crs": ("4175ff ee3653 d0edff 182947", [
        ("Écusson", "shield", 1, "wide"), ("Patrouille", "segments", 4, "ring"),
        ("Balise", "pulse", 1, "slim"), ("Escorte", "stripes", 2, "grip"),
        ("Radar", "radar", 3, "dots"), ("Barrage", "blocks", 8, "wide"),
        ("Intervention", "rally", 8, "ring"), ("Autoroute", "arrow", 2, "race"),
        ("Signal", "energy", 6, "slim"),
    ]),
    "pompier": ("ff4035 ffbe32 e6fcff 773141", [
        ("Secours", "rescue", 4, "ring"), ("Lance", "hose", 4, "wide"),
        ("Échelle", "ladder", 5, "dots"), ("Alerte", "segments", 6, "grip"),
        ("Gyrophare", "flare", 8, "slim"), ("Citerne", "float", 6, "white"),
        ("Borne", "hex", 4, "wide"), ("Priorité", "arrow", 3, "race"),
        ("Casque", "shield", 2, "pearl"),
    ]),
}


@cache
def linear(color):
    def convert(t):
        return t / 12.92 if t < .04045 else ((t + .055) / 1.055) ** 2.4
    return tuple(convert(v / 255) for v in bytes.fromhex(color)) + (1.0,)


def polar(r, a):
    return r * cos(a), r * sin(a)


def ring(n, shift=0.0):
    return [shift + i*tau/n for i in range(n)]


def oval(x, y, rx, ry=None, n=12, shift=0.0):
    return [(x+rx*cos(a), y+(ry or rx)*sin(a)) for a in ring(n, shift)]


def turn(points, a):
    return [(x*cos(a)-y*sin(a), x*sin(a)+y*cos(a)) for x, y in points]


def spark(n, radius, inside, shift=pi/2):
    return [polar(radius if not j % 2 else inside, a) for j, a in enumerate(ring(2*n, shift))]


def rect(x, y, w, h):
    return [(x-w, y-h), (x+w, y-h), (x+w, y+h), (x-w, y+h)]


class Wheel:
    """Le pneu est en mètres. Le dessin dans le voile est exprimé en rayons de jante."""
    def __init__(self, colors, tire, index):
        self.vertices, self.faces, self.colors = [], [], []
        self.paint, self.accent, self.light, self.deep = colors.split()
        self.rim = {
            "white": .238, "pearl": .259, "mud": .237, "grip": .256, "dots": .277,
            "race": .304, "slim": .319, "wide": .308, "ring": .29,
        }[tire]
        self.rim += (index % 3 - 1)*.007
        self.tire(tire, index)

    def face(self, points, color):
        start = len(self.vertices)
        self.vertices.extend(points)
        self.faces.append(range(start, start+len(points)))
        self.colors.extend([linear(color)] * len(points))

    def lathe(self, profile, n=16):
        # Profil parcouru depuis la face intérieure du moyeu jusqu’à l’extérieur.
        for (x, r, _), (xx, rr, color) in zip(profile, profile[1:]):
            lhs = [(x, *polar(r, a)) for a in ring(n)]
            rhs = [(xx, *polar(rr, a)) for a in ring(n)]
            for j in range(n):
                poly = [lhs[j-1], lhs[j], rhs[j], rhs[j-1]]
                if not r:
                    poly.pop(0)
                if not rr:
                    poly.pop()
                self.face(poly, color)

    def tire(self, tire, index):
        r = self.rim
        n = 20 if tire in ("slim", "race", "ring", "wide") else 16
        trim = (self.light, self.paint, self.accent)[index % 3]
        self.lathe([(-.145, 0, None), (-.145, .407, '222330'), (-.093, .46, '262735'),
                    (.096, .46, '21202f'), (.137, .407, '34374d'), (.14, r+.037, '29293a'),
                    (.155, r+.024, IRON), (.161, r+.007, trim), (.12, r, INK),
                    (.12, 0, self.deep if index % 2 else INK)], n)
        if tire in ("white", "pearl", "ring"):
            width = {"white": .072, "pearl": .041, "ring": .014}[tire]
            color = {'white': WHITE, 'pearl': self.light, 'ring': self.paint}[tire]
            self.lathe([(.142, .391, None), (.147, .38, color), (.147, .38-width, color)], n)
        if tire in ("grip", "mud", "race", "dots"):
            for j, a in enumerate(ring(n)):
                if tire == "dots":
                    self.poly(oval(1.295, 0, .057, n=6), self.light if j%2 else trim, 3, a)
                elif tire == "race":
                    if j % 5 < 3:
                        self.poly([(.35/r,-.024/r), (.397/r,-.047/r), (.397/r,.025/r),
                                   (.35/r,.048/r)], self.light if j % 5 else self.paint, 2, a)
                elif tire == "mud":
                    self.poly([(.29/r,-.034/r), (.39/r,-.067/r), (.44/r,-.011/r),
                               (.428/r,.056/r), (.394/r,.009/r), (.29/r,.038/r)], '494558', 3, a)
                else:
                    self.poly([(x/r,y/r) for x,y in rect(.385, 0, .054, .05)],
                              '41465d' if j % 2 else '37374d', 2, a)

    def poly(self, points, color, depth=2, angle=0, flat=False):
        if angle:
            points = turn(points, angle)
        if sum(a[0]*b[1]-a[1]*b[0] for a, b in zip(points, points[1:]+points[:1])) < 0:
            points = points[::-1]
        x = .132 + .01*depth
        top = [(x, u*self.rim, v*self.rim) for u, v in points]
        self.face(top, color)
        if not flat:
            bottom = [(.119, u, v) for _, u, v in top]
            for i in range(len(top)):
                self.face([bottom[i-1], bottom[i], top[i], top[i-1]], IRON)

    def disk(self, r, color, depth=1, n=16):
        self.poly(oval(0, 0, r, n=n, shift=pi/2), color, depth)

    def band(self, high, low, color, depth=2, n=16):
        x = .132 + .01*depth
        self.lathe([(.122, self.rim*high, None), (x, self.rim*high, IRON),
                    (x, self.rim*low, color), (.122, self.rim*low, INK)], n)

    def dots(self, count, r, size, color, depth=3, shift=0, n=6):
        for a in ring(count, shift):
            self.poly(oval(*polar(r, a), size, n=n, shift=a), color, depth)

    def hub(self, r=.29, color=None, n=10):
        self.disk(r, color or self.accent, 6, n)
        self.disk(r*.53, self.light, 7, n)

    def radial(self, shape, color, n, depth=2, shift=pi/2):
        for a in ring(n, shift):
            self.poly(shape, color, depth, a)

    def mesh(self, name):
        data = bpy.data.meshes.new(name)
        data.from_pydata(self.vertices, [], self.faces)
        data.update()
        attr = data.color_attributes.new(name="Col", type='FLOAT_COLOR', domain='POINT')
        attr.data.foreach_set("color", [v for color in self.colors for v in color])
        obj = bpy.data.objects.new(name, data)
        bpy.context.scene.collection.objects.link(obj)
        return obj

    def draw(self, motif, n):
        p, a, l, d = self.paint, self.accent, self.light, self.deep
        piece, disk = self.poly, self.disk

        def arms(shape, color, depth=2, shift=pi/2):
            self.radial(shape, color, n, depth, shift)

        if motif == "float":
            self.band(.95, .53, l, 1)
            arms([(.47,-.15), (.95,-.22), (.95,.22), (.47,.15)], a, 3)
            self.hub(.34, p)
        elif motif in ("petals", "rosette"):
            disk(.948, p)
            w = 1.4/n
            arms(oval(.55, 0, .403, w, 10), l if motif == "petals" else a)
            if motif == "rosette":
                arms(oval(.39, 0, .31, w*.71, 8), l, 3, pi/n+pi/2)
            self.hub(.245, a if motif == "petals" else p)
        elif motif == "prop":
            disk(.92, d)
            arm = [(.06,.029), (.52,-.30), (.757,-.33), (.93,-.117),
                   (.911,.191), (.709,.29), (.457,.158), (.042,.125)]
            arms(arm, l)
            arms([(.57,-.262), (.758,-.301), (.921,-.114), (.858,-.051), (.645,-.152)], p, 3)
            self.hub(.245)
        elif motif in ("star", "badge", "compass"):
            if motif == "badge":
                self.band(.954, .838, a)
                piece(spark(n, .793, .361), l, 3)
                for angle in ring(n, pi/2+pi/n):
                    piece(oval(*polar(.649, angle), .061, n=6), p, 4)
            elif motif == "star":
                disk(.945, p)
                piece(spark(n, .947, .341), l, 3)
                piece(spark(n, .613, .236), a, 4)
                self.hub(.165, d)
            else:
                self.band(.796, .722, a)
                piece(spark(n, .944, .32), l, 3)
                arms([(0,0), (.944,0), polar(.32, pi/n)], p, 4)
                self.hub(.209)
        elif motif in ("board", "pencils"):
            if motif == "board":
                for j, angle in enumerate(ring(n)):
                    piece(oval(.38, 0, .566, .18, 12), [p, a, l][j], 1+j, angle)
                    piece(rect(.599,0,.29,.036), l if j != 2 else p, 4, angle)
            else:
                for j, angle in enumerate(ring(n, pi/2)):
                    piece(rect(.482, 0, .234, .123), (*SPECTRUM[1:],RED)[j], 2, angle)
                    piece(rect(.398, 0, .039, .124), l, 3, angle)
                arms([(.712,-.123), (.964,0), (.712,.123)], l, 3)
                arms([(.84,-.06), (.964,0), (.84,.06)], IRON, 4)
            self.hub(.28, a, 6)
        elif motif == "bubbles":
            self.dots(n, .723, .199, l, 2, n=9)
            self.dots(n, .723, .118, p, 3, n=8)
            self.hub(.419, a)
        elif motif == "helm":
            self.band(.775, .628, l)
            arms(rect(.524,0,.398,.047), a, 3)
            self.dots(n, .848, .09, p, 4)
            self.hub(.26)
        elif motif in ("curl", "swirl", "tails", "fan"):
            sweep = tau/n
            if motif == "curl":
                shape = [polar(.169+.149*j, j*.211) for j in range(6)]
                shape += [polar(.169+.149*j, j*.211+sweep*.61) for j in range(5,-1,-1)]
            elif motif == "swirl":
                shape = [(.056,-.017), (.617,-.433), (.919,-.297),
                         polar(.969, sweep*.53-.315), (.595,-.184), (.238,.054)]
            elif motif == "tails":
                shape = [(.094,-.017), (.365,-.301), (.738,-.382), (.896,-.108),
                         (.747,.081), (.509,-.125), (.287,-.127)]
                self.dots(n, .773, .159, l, 3, -.228+pi/2, 8)
            else:
                shape = [(.197,-.037), (.617,-.276), (.875,-.381), (.98,.043), (.75,.014), (.177,.08)]
            for j, angle in enumerate(ring(n, pi/2)):
                piece(shape, a if j%2 else p, 2+j%2, angle)
            self.hub(.211 if motif != "fan" else .318, d)
        elif motif == "wire":
            for j, angle in enumerate(ring(n)):
                for sign in (-1, 1):
                    shape = [(.128,-.023), (.876,-.401), (.929,-.327), (.163,.061)]
                    piece([(x,y*sign) for x,y in shape], l if sign==1 else p, 3+sign, angle)
            self.hub(.254)
        elif motif == "pinwheel":
            for j, angle in enumerate(ring(n)):
                color = SPECTRUM[j%6] if n != 4 else (p, l, a, SKY)[j]
                piece([(0,0), (.944,0), polar(.76, tau/n*.65), polar(.378, tau/n)], color, 2, angle)
            self.hub(.165, d)
        elif motif in ("blocks", "hex", "rivets"):
            if motif == "blocks":
                disk(.917, d, 1)
                arms(rect(.698,0,.213,.171), l)
                self.dots(n, .703, .094, p, 3, pi/2)
                self.hub(.387, a, n)
            elif motif == "hex":
                disk(.876, p, 1, n)
                self.dots(n, .673, .109, l, 2, pi/2)
                disk(.459, d, 3, 6)
                disk(.342, a, 4, 6)
                disk(.184, IRON, 5, 6)
            else:
                self.band(.947, .689, p)
                self.dots(n, .808, .097, l, 3)
                self.dots(n, .563, .107, IRON, 4, pi/n)
                self.hub(.392, a, n)
        elif motif in ("checks", "segments"):
            if motif == "checks":
                disk(.982, INK)
                for row in range(2):
                    for j, angle in enumerate(ring(n)):
                        color = l if n != 12 else SPECTRUM[j%6]
                        if (j+row) % 2:
                            span = tau/n
                            piece([polar(.5+.237*row, 0), polar(.737+.237*row, 0),
                                   polar(.737+.237*row, span), polar(.5+.237*row, span)], color, 2, angle)
                self.hub(.441, p, 12)
            else:
                for j, angle in enumerate(ring(n)):
                    shape = [polar(.916, tau/n*k*.2) for k in range(5)]
                    shape += [polar(.499, tau/n*k*.2) for k in range(4,-1,-1)]
                    piece(shape, p if j%2 else a, 2, angle)
                self.hub(.338, d, n)
        elif motif in ("bars", "stripes", "arrow"):
            if motif == "bars":
                disk(.945, p, 1, 8)
                for j in range(n):
                    h = 1.22*(j/(n-1)-.5)
                    piece(rect(0,h,.778-.378*abs(h),.345/n), l if j%2 else INK, 2, .747)
            else:
                disk(.95, d if motif == "arrow" else p)
                for j in range(n):
                    y = 1.1*(j/n-.5)
                    shape = [(-.596,y+.093), (0,y+.391), (.596,y+.093), (.596,y-.156),
                             (0,y+.147), (-.596,y-.156)]
                    piece(shape, a if j % 2 else l, 2, pi/2 if motif=="arrow" else 0)
        elif motif == "orbit":
            for j in range(n):
                angle = .46 + j*pi/n
                path = oval(0,0,.923,.396,n=20)
                for k, point in enumerate(path):
                    r = .827
                    piece([point, path[k-1], (path[k-1][0]*r, path[k-1][1]*r),
                           (point[0]*r,point[1]*r)], l if j%2 else p, j+1, angle, flat=True)
                piece(oval(.919,0,.092,n=8), a, 5, angle)
            self.hub(.23, a)
        elif motif in ("rays", "flare", "spikes"):
            if motif == "rays":
                arms([(.229,-.045), (.934,-.098), (.934,.098), (.229,.045)], l)
                self.hub(.408, p)
            elif motif == "flare":
                piece(spark(n, .966, .531), a)
                disk(.523, p, 3)
                disk(.376, l, 4)
            else:
                arms([(.349,-.132), (.956, 0), (.349,.132)], l)
                self.band(.499,.362,p,3)
                self.hub(.284, a, 6)
        elif motif in ("jewel", "royal"):
            if motif == "jewel":
                polygon = oval(0, 0, .916, n=n, shift=pi/2)
                for j, point in enumerate(polygon):
                    piece([(0,0),point,polygon[j-1]], (p,l,a,d)[j%4], 1, flat=True)
                disk(.49, l, 2, n)
                disk(.346, p, 3, n)
            else:
                arms([(.137,0), (.498,-.172), (.891,0), (.498,.172)], l)
                arms([(.321,0), (.498,-.093), (.742,0), (.498,.093)], p, 3)
                self.dots(n, .737, .09, a, 3, pi/n+pi/2)
                self.hub(.251)
        elif motif in ("lobes", "arch", "gear", "chain"):
            if motif == "lobes":
                self.dots(n, .641, .314, p, 1, n=10)
                self.dots(n, .672, .184, l, 2, n=10)
                disk(.508, a, 3)
                self.hub(.326, d)
            elif motif == "arch":
                disk(.906, p)
                shape = oval(.621, 0, .286, 1.24/n, 10)
                arms(shape, d, 2)
                self.dots(n, .611, .077, l, 3, pi/2)
                self.hub(.296)
            elif motif == "gear":
                disk(.762, l)
                arms(rect(.784,0,.157,1.023/n), l, 2)
                disk(.594, INK, 3, n)
                self.dots(n, .47, .061, a, 4)
                self.hub(.314, p, 6)
            else:
                arms(oval(.639,0,.243,.291,8), l)
                arms(oval(.639,0,.109,.177,8), d, 3)
                self.dots(n, .633, .093, a, 4, pi/n+pi/2)
                self.hub(.276, p)
        elif motif in ("claws", "fang", "wing"):
            if motif == "wing":
                shape = [(.196,-.139), (.451,-.312), (.774,-.367), (.904,.14), (.73,.018),
                         (.662,.173), (.521,.078), (.438,.258)]
            elif motif == "claws":
                shape = [(.919,-.231), (.706,.386), (.513,.332), (.173,.017),
                         (.489,.122), (.556,-.114)]
            else:
                shape = [(.949,-.213), (.939,.176), (.621,.109), (.267,-.176), (.62,-.06)]
            arms(shape, l)
            if motif != "fang":
                arms([(.602,-.042), (.748,-.248), (.772,-.042)], a, 3)
            self.hub(.259, p)
        elif motif in ("rope", "rally", "piston"):
            if motif == "rope":
                arms([(.587,.06), (.718,-.187), (.928,-.187), (.807,.087)], l)
                disk(.53, p, 3)
                self.dots(n//2,.401,.067,a,4)
                self.hub(.228, d)
            elif motif == "rally":
                disk(.813, a, 1)
                disk(.62, INK, 2)
                arms([(.155,-.139), (.936,-.154), (.936,.154), (.155,.139)], l, 3)
                arms([(.313,0), (.857,-.066), (.857,.066)], d, 4)
                self.hub(.29, p)
            else:
                arms(rect(.526,0,.362,.084), STEEL)
                arms(rect(.749,0,.148,.198), p, 3)
                arms(rect(.821,0,.044,.208), l, 4)
                self.hub(.328, a, n*2)
        else:
            self.medallion(motif, n)

    def medallion(self, motif, n):
        p, a, l, d = self.paint, self.accent, self.light, self.deep
        piece, disk = self.poly, self.disk
        if motif == "surf":
            disk(.884, p)
            piece(oval(-.395,.35,.291), a, 2)
            piece([(-.935,-.153), (-.451,-.28), (-.117,-.219), (.072,.324),
                   (.341,.549), (.617,.517), (.863,.236), (.721,.33),
                   (.483,.297), (.363,.022), (.548,-.206), (.827,-.318),
                   (.311,-.721), (-.226,-.801), (-.719,-.524)], l, 3)
            piece([(-.873,-.278), (-.236,-.416), (.109,-.211), (.211,.172),
                   (.231,-.124), (.624,-.397), (.083,-.678), (-.469,-.598)], d, 4)
            for x, y in ((.81,.033), (.593,.085)):
                piece(oval(x,y,.072,n=6), l, 4)
        elif motif == "bell":
            disk(.927, d if n == 4 else p)
            piece(oval(0,.543,.164), l, 2)
            piece(oval(0,-.485,.182), a, 2)
            piece([(-.679,-.474), (-.429,-.153), (-.398,.246), (-.231,.472),
                   (0,.546), (.231,.472), (.398,.246), (.429,-.153), (.679,-.474)],
                  a if n == 4 else INK, 3)
            piece(rect(0,-.375,.618,.068), l, 4)
            piece(oval(-.232,.177,.066,.148,8), l, 4)
        elif motif in ("clock", "radar"):
            disk(.933, l if motif == "clock" else p)
            disk(.829, d, 2, 20)
            if motif == "clock":
                self.radial(rect(.691,0,.088,.048), l, 12, 3)
                for angle, length in [(2.46,.57), (pi/2 if n==12 else 0,.486)]:
                    piece(rect(length/2,0,length/2,.055), a, 4, angle)
                self.hub(.133, p)
            else:
                piece([(0,0), (.797,0), (.689,.395), (.395,.689), (0,.797)], p, 3)
                self.band(.617,.559,l,4)
                self.band(.316,.265,l,4)
                for angle in (0,pi/2):
                    piece(rect(0,0,.799,.022), l, 5, angle)
                piece(oval(.338,.387,.093,n=8), a, 6)
        elif motif in ("crown", "flag"):
            disk(.941, d if n in (3,4) else p)
            if motif == "crown":
                fill = a if n==3 else l
                top = [((j/(n-1)-.5)*1.264, .411+.172*(j == n//2)) for j in range(n)]
                crown = []
                for x,y in top:
                    crown.extend([(x,y), (x+.632/(n-1),.05)])
                    piece(oval(x,y,.08,n=8), fill, 3)
                piece(crown[:-1]+[(.477,-.291),(-.477,-.291)], fill)
                piece(rect(0,-.412,.482,.075), fill, 3)
                piece(oval(0,-.063,.139,.178,n=4), p if n==3 else a, 4)
            else:
                for j, angle in enumerate((pi*.25, pi*.75, 0, pi*.5)):
                    piece(rect(0,0,.894,.133 if j<2 else .207), l, 2+j//2*2, angle)
                    piece(rect(0,0,.894,.048 if j<2 else .105), p, 3+j//2*2, angle)
                self.hub(.155, a)
        elif motif in ("peaks", "tent", "pine"):
            disk(.925, d if motif=="pine" else p)
            piece(oval(-.351,.313,.283), a, 2)
            if motif == "peaks":
                for i in range(n):
                    x = (2*i/(n-1)-1)*.321
                    y = .126 if not i%2 else .528
                    piece([(x-.443,-.446), (x,y), (x+.443,-.446)],
                          INK if i%2 else d, 3+i)
                    piece([(x-.162,y-(y+.446)*.367), (x,y), (x+.162,y-(y+.446)*.367)], l, 6)
            elif motif == "tent":
                piece([(-.749,-.362), (-.028,.537), (.747,-.38)], l, 3)
                piece([(-.367,-.375), (-.028,.537), (.311,-.375)], d, 4)
                piece([(-.028,.537), (.32,-.38), (.763,-.38)], a, 4)
                piece(rect(0,-.441,.732,.062), l, 5)
            else:
                path = [(-.617,-.455), (-.316,-.035), (-.481,-.035),
                        (-.198,.307), (-.354,.307), (0,.79)]
                piece(rect(0,-.419,.092,.29), l, 2)
                piece(path+[(-x,y) for x,y in path[-2::-1]], p, 3)
                piece([(0,-.455),*path], l, 4)
        elif motif == "sunset":
            disk(.94, a)
            disk(.749, l, 2)
            for j in range(n):
                y = .122 - j*.879/n
                w = (.774-y*y)**.5
                piece(rect(0,y,w,.331/n), p if not j%2 else d, 3)
        elif motif == "needle":
            self.radial(rect(.838,0,.127,.067), l, n)
            self.band(.703,.648,p,3)
            piece([(-.276,0),(.276,0),(0,.876)], a, 4, -.414)
            piece([(-.276,0),(.276,0),(0,-.876)], l, 4, -.414)
            self.hub(.172, d, 6)
        elif motif == "flame":
            disk(.928, d)
            flame = [(-.061,.907), (.117,.144), (.398,.456), (.634,-.071),
                     (.503,-.493), (.094,-.767), (-.334,-.665), (-.641,-.317),
                     (-.584,.253), (-.351,.04), (-.386,.399)]
            for j,color in enumerate((RED,GOLD,l)):
                piece([(x*(1-j*.293), y*(1-j*.331)-j*.196) for x,y in flame],
                      color, j+2, (n-2)*.247)
        elif motif in ("energy", "bolt"):
            if motif == "bolt":
                disk(.927, p)
                for j, color in enumerate([INK, a]):
                    bolt = [(.064,.767),(.509,.767),(.067,.119),(.479,.119),
                            (-.44,-.796),(-.173,-.152),(-.517,-.152)]
                    for side in range(n):
                        offset = (side-(n-1)*.5)*.546
                        piece([(x*(1-.201*j)/n+offset, y*(1-.169*j)) for x,y in bolt],color,2+j)
            else:
                self.radial([(.872,-.18), (.945,.093), (.608,.068), (.654,.242),
                             (.205,.01), (.448,-.019), (.346,-.138)], l, n, 2)
                self.hub(.23,a,n*2)
        elif motif == "pulse":
            disk(.96,d)
            for i in range(n):
                self.band(.892-i*.211,.817-i*.211, p if i%2 else a, i+2)
            piece([(-.897,0),(-.441,0),(-.193,.626),(.136,-.192),(.339,.254),
                   (.543,.01),(.914,.01),(.914,-.123),(.492,-.123),(.394,-.035),
                   (.113,-.598),(-.185,.144),(-.327,-.119),(-.897,-.119)], l,6)
        elif motif == "honey":
            self.dots(6,.608,.342,l,2,n=6,shift=pi/2)
            self.dots(6,.608,.267,p,3,n=6,shift=pi/2)
            disk(.306,a,4,6)
        elif motif == "dome":
            r = self.rim
            self.lathe([(.121,r,None),(.171,r*.89,STEEL),(.181,r*.79,l),(.183,r*.54,p),
                        (.206,r*.428,a),(.219,r*.197,WHITE),(.222,0,STEEL)])
        elif motif == "eye":
            disk(.898,d)
            eye = [(-.938,0),(-.51,.415),(0,.536),(.51,.415),
                   (.938,0),(.51,-.415),(0,-.536),(-.51,-.415)]
            piece(eye,l,2)
            disk(.47,p,3)
            piece(oval(0,0,.179,.448,n=4),INK,4)
            piece(oval(-.148,.17,.104,n=8),l,5)
        elif motif == "moon":
            disk(.949,d)
            piece(oval(-.081,0,.697,n=20),l,2)
            piece(oval(.191,.168,.569,n=20),d,3)
            for x,y,r in [(.356,.177,.231),(.581,.493,.117),(.484,-.425,.128)]:
                piece([(x+u,y+v) for u,v in spark(4,r,r*.34)], p, 4)
        elif motif == "rainbow":
            for j,color in enumerate(SPECTRUM):
                arc = oval(0,-.218,.9-j*.096,n=20)[:11]
                piece(arc,color,1+j)
            piece(oval(0,-.218,.33,n=20)[:11], d,7)
            for sign in (-1,1):
                piece(oval(sign*.56,-.228,.33,.138),WHITE,8)
                piece(oval(sign*.612,-.127,.18,.158),WHITE,9)
        elif motif in ("disco", "equalizer", "record"):
            disk(.941,INK)
            if motif == "disco":
                for u in range(-3,4):
                    for v in range(-3,4):
                        if u*u+v*v <= 11:
                            piece(rect(u*.235,v*.235,.108,.108),
                                  SPECTRUM[(u+v)%6] if (v+u)%5 else WHITE,2)
            elif motif == "equalizer":
                for i,h in enumerate((2,4,5,3,7,4,2)):
                    for j in range(h):
                        piece(rect((i-3)*.215,(j-(h-1)*.5)*.216,.081,.082),
                              SPECTRUM[(i+2)%6],2)
            else:
                for j,color in enumerate((d,IRON,d)):
                    self.band(.898-j*.152,.829-j*.152,color,2)
                disk(.429,p,3)
                disk(.183,a,4)
                disk(.07,INK,5)
                for angle in (.485, pi+.485):
                    piece([(.482,0),(.88,-.093),(.849,.201),(.47,.093)],l,3,angle)
        elif motif == "shield":
            disk(.959,d)
            shield = [(-.651,.429),(0,.792),(.651,.429),(.527,-.243),
                      (.329,-.519),(0,-.785),(-.329,-.519),(-.527,-.243)]
            piece(shield,l)
            piece([(x*.822,y*.822) for x,y in shield],p,3)
            if n==1:
                piece(spark(5,.401,.193),l,4)
            else:
                for angle in (0,pi/2):
                    piece(rect(0,0,.36,.101),a,4,angle)
        elif motif == "rescue":
            disk(.928,p)
            self.radial([(.094,-.127),(.641,-.372),(.767,0),(.641,.372),(.094,.127)],l,4,2)
            self.hub(.326,a,8)
        elif motif == "hose":
            disk(.931,l)
            self.band(.884,.672,p)
            self.band(.544,.353,p,3)
            self.hub(.269,d)
            piece([(-.09,.47),(.646,.324),(.66,.68),(-.089,.659)],a,4,-.636)
            piece(rect(.559,.49,.063,.193),INK,5,-.636)
        elif motif == "ladder":
            disk(.933,p)
            for sign in (-1,1):
                piece(rect(sign*.369,0,.073,.762),a,2,-.634)
            for j in range(n):
                piece(rect(0,(j-2)*.289,.358,.055),l,3,-.634)
        else:
            raise ValueError(motif)


def original(spec):
    """La miniature d’origine est la roue avant droite issue du même GLB que le jeu."""
    axle = next(w for w in spec["wheels"] if w["x"] > 0 and w["front"])
    bpy.ops.import_scene.gltf(filepath=str(MODELS / "flotte" / (spec["id"]+".glb")))
    imported = list(bpy.context.selected_objects)
    wheel = next(item for item in imported if item.type=="MESH" and "wheel" in item.name.lower()
                 and abs(item.location.x-axle["x"])<.001 and abs(item.location.y-axle["z"])<.001)
    for obj in imported:
        if obj != wheel:
            bpy.data.objects.remove(obj, do_unlink=True)
    wheel.data.color_attributes.active_color.name = "Col"
    wheel.scale = (.46/axle["radius"],)*3
    wheel.name = spec["id"]+"_w0"
    return wheel


def thumbnails(models):
    scene = bpy.context.scene
    camera = bpy.data.cameras.new("Vignettes")
    camera.type = 'ORTHO'
    camera.ortho_scale = len(FLEET)
    scene.camera = view = bpy.data.objects.new("Camera", camera)
    scene.collection.objects.link(view)
    view.location.x = 5
    view.rotation_euler = (pi/2, 0, pi/2)
    scene.render.engine = "CYCLES"
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 24
    scene.cycles.use_denoising = False
    scene.render.resolution_x, scene.render.resolution_y = 10*144, len(FLEET)*144
    scene.render.dither_intensity = 0
    scene.view_settings.view_transform = "Standard"
    scene.render.film_transparent = True
    scene.render.filepath = str(ROOT / "assets/fleet-wheels.png")
    mat = bpy.data.materials.new(name="Miniature")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    colors = nodes.new("ShaderNodeVertexColor")
    colors.layer_name = 'Col'
    emission = nodes.new("ShaderNodeEmission")
    mat.node_tree.links.new(colors.outputs[0], emission.inputs[0])
    mat.node_tree.links.new(emission.outputs[0], nodes.get("Material Output").inputs[0])
    for j,obj in enumerate(models):
        obj.location = (0, j%10-4.5, (len(FLEET)-1)/2-j//10)
        obj.data.materials.clear()
        obj.data.materials.append(mat)
    bpy.ops.render.render(write_still=True)
    scene.render.filepath = "//Roues.png"
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            area.spaces.active.region_3d.view_perspective = "CAMERA"
            area.spaces.active.shading.color_type = "VERTEX"
            area.spaces.active.overlay.show_overlays = False
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "Roues.blend"), compress=True)


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    fleet = [spec["id"] for spec in FLEET]
    assert fleet == list(SERIES)
    names = ['extends RefCounted', '## Généré par tools/fleet/wheels.py, dans l’ordre des colonnes de la planche.',
             'const NAMES := {']
    parts = []
    shapes = set()
    for key in fleet:
        colors, choices = SERIES[key]
        assert len(choices) == 9
        labels = ["Origine"] + [row[0] for row in choices]
        names.append(f'\t"{key}": {json.dumps(labels, ensure_ascii=False)},')
        for i, (_, motif, count, profile) in enumerate(choices, 1):
            wheel = Wheel(colors, profile, i)
            wheel.draw(motif, count)
            # Le montage de la suspension dans Godot se sert des deux bords du pneu.
            shape = frozenset(wheel.vertices)
            radii = [round((y*y+z*z)**.5, 6) for _, y, z in shape]
            assert max(radii) == .46 and radii.count(.46) >= 32, (key, motif)
            assert shape not in shapes, (key, motif)
            shapes.add(shape)
            parts.append(wheel.mesh(f"{key}_w{i}"))
    bpy.ops.export_scene.gltf(filepath=str(OUT / "wheels.glb"), export_format="GLB",
                              export_animations=False, export_vertex_color="ACTIVE",
                              export_cameras=False, export_lights=False, export_yup=True)
    models = []
    for j,spec in enumerate(FLEET):
        models.append(original(spec))
        models.extend(parts[j*9:j*9+9])
    (ROOT/"view/wheel_names.gd").write_text("\n".join(names+["}", ""]))
    thumbnails(models)


if __name__ == "__main__":
    build()
