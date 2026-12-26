"""Blender 5.1, roues et sérigraphies de L’Alpin. Voir README.md."""
from math import cos, sin, tau, pi, hypot
from pathlib import Path
import bpy
import bmesh

ROOT = Path(__file__).resolve().parents[2]
TEMP = ROOT / "build" / "alpin"
TEMP.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def linear(hex_color):
    def channel(x):
        return x / 12.92 if x < .04045 else ((x + .055) / 1.055) ** 2.4
    return tuple(channel(i / 255) for i in bytes.fromhex(hex_color)) + (1,)


def disc(x, y, rx, ry=None, n=16, start=0):
    return [(x + rx * cos(start + i * tau/n), y + (ry or rx) * sin(start + i * tau/n))
            for i in range(n)]


def rotate(points, angle):
    return [(x * cos(angle) - y * sin(angle), x * sin(angle) + y * cos(angle)) for x, y in points]


def star(x, y, radius, inner, n):
    return [(x + cos(pi/2 + i * pi/n) * r, y + sin(pi/2 + i * pi/n) * r)
            for i, r in enumerate([radius, inner] * n)]


class Model:
    def __init__(self):
        self.vertices, self.faces, self.colors = [], [], []

    def face(self, points, color):
        start = len(self.vertices)
        self.faces.append(range(start, start + len(points)))
        self.vertices.extend(points)
        self.colors.extend([linear(color)] * len(points))

    def make(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        mesh.update()
        paint = mesh.color_attributes.new(name="Col", type='FLOAT_COLOR', domain='POINT')
        paint.data.foreach_set("color", [v for color in self.colors for v in color])
        obj = bpy.data.objects.new(name, mesh)
        scene.collection.objects.link(obj)
        return obj


INK, IRON, STEEL, WHITE = '18223b', '414f70', 'a4c5db', 'fff3d4'
BRASS, GOLD, RED, CYAN = 'c76c2b', 'ffc62e', 'fb382e', '26dfeb'


class Wheel(Model):
    # Axes de la roue droite. Le convertisseur dessine également le flanc gauche.
    def lathe(self, profile, n=20):
        for (x, r, _), (x2, r2, color) in zip(profile, profile[1:]):
            ring = [(x, y, z) for y, z in disc(0, 0, r, n=n)]
            next_ring = [(x2, y, z) for y, z in disc(0, 0, r2, n=n)]
            for i in range(n):
                poly = [ring[i-1], ring[i], next_ring[i], next_ring[i-1]]
                if not r:
                    poly.pop(0)
                if not r2:
                    poly.pop()
                self.face(poly, color)

    def extrusion(self, points, back, front, color, side):
        if sum(a[0]*b[1] - a[1]*b[0] for a, b in zip(points, points[1:] + points[:1])) < 0:
            points = points[::-1]
        self.face([(front, y, z) for y, z in points], color)
        for i, (y, z) in enumerate(points):
            u, v = points[i-1]
            self.face([(back, u, v), (back, y, z), (front, y, z), (front, u, v)], side)

    def cap(self, radius, base, height, paint, shade, n=12):
        self.lathe([(base, radius, None), (height-.012, radius, shade),
                    (height, radius-.014, paint), (height, 0, paint)], n)

    def bolts(self, count, radius, color, size=.018, depth=.195):
        for y, z in disc(0, 0, radius, n=count):
            self.extrusion(disc(y, z, size, n=6), depth-.021, depth, color, IRON)

    def build(self, i):
        # Rayon contractuel de 46 cm, la bande de roulement sert au calcul d’appui.
        rim = [0, .264, .33, .317, .337, .249, .307, .331, .32, .276][i]
        lip = [None, GOLD, STEEL, GOLD, CYAN, BRASS, WHITE, WHITE, GOLD, RED][i]
        self.lathe([(-.145, 0, None), (-.145, .407, '222330'), (-.093, .46, '262735'),
                    (.096, .46, '232331'), (.137, .407, '36384b'), (.14, rim, '282938'),
                    (.154, rim, '202130'), (.165, rim-.019, lip), (.165, rim-.03, lip),
                    (.12, rim-.036, IRON), (.12, 0, INK)])
        if i == 1:  # Flanc ivoire et enjoliveur bombé
            self.lathe([(.142, .397, None), (.15, .379, 'ffe7b5'), (.15, .297, WHITE),
                        (.14, .283, 'd89656'), (.136, .245, GOLD),
                        (.166, .21, '075663'), (.17, .157, '138591'),
                        (.205, .128, BRASS), (.218, .075, GOLD), (.221, 0, 'fff3af')])
        elif i == 2:
            self.cap(.245, .121, .139, RED, '9f2832')
            self.cap(.20, .14, .154, IRON, INK)
            for j in range(5):
                a = tau*j/5
                spoke = [(.064, -.048), (.301, -.075), (.301, .075), (.064, .048)]
                self.extrusion(rotate(spoke, a), .143, .182, 'dce5ed', STEEL)
                self.extrusion(rotate([(.134, 0), (.275, .027), (.275, -.027)], a),
                               .18, .185, IRON, INK)
            self.cap(.107, .163, .201, INK, IRON)
            self.bolts(5, .07, GOLD, depth=.209)
        elif i == 3:
            self.extrusion(star(0, 0, .303, .145, 5), .121, .181, GOLD, BRASS)
            self.extrusion(star(0, 0, .224, .104, 5), .182, .187, 'ffeb8f', GOLD)
            self.cap(.086, .188, .212, RED, BRASS, 10)
            for x, y in disc(0, 0, .222, n=5, start=-pi/2):
                self.extrusion(disc(x, y, .023, n=6), .121, .149, WHITE, IRON)
        elif i == 4:
            for j in range(10):
                blade = [(.046, -.015), (.182, -.103), (.27, -.122), (.303, -.005), (.161, -.019), (.061, .044)]
                self.extrusion(rotate(blade, tau*j/10), .127, .184, CYAN, '147bba')
            self.cap(.116, .165, .193, STEEL, IRON)
            self.cap(.074, .194, .209, INK, IRON)
        elif i == 5:
            for j in range(20):
                tread = [(.331, -.031), (.428, -.061), (.445, .024), (.355, .063)]
                self.extrusion(rotate(tread, tau*j/20), .106, .164, '414255', '252438')
            self.cap(.208, .125, .17, '8e5539', INK, 12)
            self.bolts(6, .164, WHITE, .03, .192)
            self.cap(.117, .169, .203, RED, '932738', 8)
            self.cap(.059, .204, .222, IRON, INK, 8)
        elif i == 6:
            self.cap(.281, .123, .145, 'db4776', 'ad2e67')
            for j in range(8):
                self.extrusion(rotate(disc(.165, 0, .104, .061, 10), tau*j/8), .146, .177, WHITE, 'ffadb6')
            self.cap(.108, .164, .206, GOLD, BRASS)
        elif i == 7:
            self.cap(.298, .121, .143, '265197', INK)
            for j in range(6):
                branch = [(.03, -.024), (.132, -.024), (.186, -.088), (.219, -.057),
                          (.189, -.024), (.277, -.024), (.309, 0)]
                branch += [(x, -y) for x, y in reversed(branch[:-1])]
                self.extrusion(rotate(branch, tau*j/6), .136, .178, 'b6faff', '24aedc')
            self.cap(.094, .171, .207, CYAN, STEEL, 6)
        elif i == 8:
            for j in range(12):
                blade = [(.105, -.033), (.302, -.119), (.167, .027), (.105, .021)]
                self.extrusion(rotate(blade, tau*j/12), .13, .179, 'ff9216', 'a84525')
            self.cap(.147, .126, .198, GOLD, BRASS)
            self.cap(.078, .198, .218, WHITE, 'ffcf65')
        elif i == 9:
            for j in range(20):
                for k, r in enumerate((.279, .338)):
                    if (k+j) % 2:
                        quad = [(x*cos(a), x*sin(a)) for x, a in
                                [(r, 0), (r+.06, 0), (r+.06, pi/10), (r, pi/10)]]
                        self.face([(.15, y, z) for y, z in rotate(quad, tau*j/20)], WHITE)
            self.cap(.219, .121, .163, '582249', INK)
            self.extrusion([(.021, .171), (.134, .171), (.032, .027), (.12, .027),
                            (-.096, -.181), (-.035, -.021), (-.13, -.021)], .165, .183, GOLD, BRASS)
        return self.make(f"Wheel{i}")


class Vinyl(Model):
    """Découpes sur le flanc droit, entre les passages de roue et sous le jonc jaune."""
    def shape(self, color, depth, points):
        if sum(a[0]*b[1] - a[1]*b[0] for a, b in zip(points, points[1:] + points[:1])) < 0:
            points = points[::-1]
        self.face([(1.188 + depth*.0012, x, 1.034 + y) for x, y in points], color)

    def ellipse(self, color, depth, x, y, rx, ry=None, n=16):
        self.shape(color, depth, disc(x, y, rx, ry, n))

    def pine(self, x, y, h, color, d):
        path = [(-.33, 0), (-.164, .34), (-.26, .34), (-.121, .63), (-.19, .63), (0, 1)]
        path += [(-u, v) for u, v in reversed(path[:-1])]
        self.shape(color, d, [(x + u*h, y + v*h) for u, v in path])

    def spark(self, x, y, color=WHITE, size=.073):
        self.shape(color, 7, star(x, y, size, size*.29, 4))

    def cloud(self, x, y, r):
        self.ellipse('80d7fe', 6, x, y-.032, r*1.9, r*.64)
        self.ellipse(WHITE, 7, x-.028, y, r*1.96, r*.56)
        self.ellipse(WHITE, 8, x, y+.037, r, r*.89)

    def build(self, i):
        if i == 1:  # Vague déferlante, soleil et écume
            self.ellipse('ff8029', 0, -.33, .09, .27, n=22)
            self.ellipse(GOLD, 1, -.33, .09, .208)
            self.shape(WHITE, 2, [(-.95, -.219), (-.466, -.151), (-.238, -.164), (-.02, .129),
                                  (.138, .268), (.32, .316), (.567, .28), (.723, .107),
                                  (.671, .006), (.531, .079), (.388, .04), (.382, -.063),
                                  (.578, -.147), (.963, -.04), (.683, -.254), (.31, -.34), (-.38, -.333)])
            self.shape('0065be', 3, [(-.93, -.231), (-.485, -.176), (-.235, -.193),
                                   (.076, .064), (.272, .184), (.496, .149),
                                   (.384, .046), (.368, -.072), (.58, -.202), (.921, -.068),
                                   (.61, -.321), (.022, -.393), (-.552, -.33)])
            self.shape('07dfdd', 4, [(-.789, -.289), (-.227, -.249), (.175, .073),
                                     (.064, -.136), (.232, -.25), (.544, -.283), (-.251, -.339)])
            for j, (x, y) in enumerate([(.789, .088), (.762, .238), (.52, -.031), (-.738, -.067)]):
                self.ellipse(WHITE, 6, x, y, .039 if j % 2 else .06, n=8)
        elif i == 2:
            self.ellipse(GOLD, 0, .29, .095, .296, n=20)
            self.shape('5edfd6', 1, [(-.951, -.275), (-.414, .178), (-.138, -.051),
                                    (.103, .155), (.324, -.043), (.715, .011), (.968, -.345), (-.68, -.357)])
            for j, (x, h) in enumerate([(-.668, .56), (-.386, .76), (-.091, .608),
                                        (.155, .432), (.606, .591), (.818, .328)]):
                self.pine(x, -.345, h, ['057979', '132f4c', '00aa82'][j % 3], 2+j)
            self.shape(WHITE, 9, [(-.998, -.34), (-.464, -.239), (.372, -.316),
                                  (.631, -.261), (.97, -.36), (.498, -.39), (-.75, -.387)])
        elif i == 3:
            self.ellipse('293369', 0, .008, -.035, .686, .419, 22)
            self.ellipse('fff59e', 1, .122, .089, .252, n=24)
            self.shape('3651ae', 2, [(-.873, -.122), (-.55, .082), (-.292, -.053),
                                     (-.225, .011), (-.031, -.126), (.407, .031),
                                     (.554, -.061), (.731, .042), (.916, -.124)])
            self.ellipse('178eca', 3, .022, -.189, .834, .156, 20)
            for j, length in enumerate((.276, .178, .118, .078)):
                self.ellipse(WHITE, 4, .105 + .021 * (-1)**j, -.094 - .067*j, length, .02, 8)
            self.pine(-.632, -.22, .499, INK, 5)
            self.pine(-.462, -.22, .326, INK, 6)
            self.spark(.47, .178)
            self.spark(-.261, .182, GOLD, .104)
            self.spark(.749, .216, WHITE, .059)
        elif i == 4:
            for j, color in enumerate([WHITE, GOLD, 'ff7926']):
                x, y = -.754 - .109*j, .256 - .163*j
                self.shape(color, 1, [(x, y), (.95-.18*j, y), (.785-.18*j, y-.132), (x, y-.112)])
            for j in range(5):
                for k in range(3):
                    x, y = -.68 + j*.133 - k*.049, .247 - k*.162
                    self.shape(INK if (j+k) % 2 else WHITE, 2,
                               [(x, y), (x+.133, y), (x+.084, y-.162), (x-.049, y-.162)])
            bolt = [(.08, .323), (.536, .323), (.207, .063), (.408, .063),
                    (-.182, -.277), (-.009, -.039), (-.245, -.039)]
            # Deux liserés réguliers autour des angles rentrants de l’éclair.
            normals = []
            for j, (x, y) in enumerate(bolt):
                dx, dy = x-bolt[j-1][0], y-bolt[j-1][1]
                length = hypot(dx, dy)
                normals.append((-dy/length, dx/length))
            for j, color in enumerate((INK, WHITE, 'ff9d02')):
                path = []
                for k, (x, y) in enumerate(bolt):
                    a, b = normals[k]
                    u, v = normals[(k+1) % len(bolt)]
                    distance = (.046-j*.023) / (1 + a*u + b*v)
                    path.append((x+(a+u)*distance, y+(b+v)*distance))
                self.shape(color, 3+j, path)
        elif i == 5:
            for j, sign in enumerate([-1, 1]):
                for k in range(3):
                    leaf = [(0, 0), (.504, .087), (.967-.12*k, .024), (.601, -.085)]
                    self.shape(['04595e', '30c99f', 'adf674'][k], k,
                               [(x*sign, y) for x, y in rotate(leaf, (k-1)*.349)])
            for j in range(8):
                leaf = [(0, 0), (.194, .092), (.397, 0), (.194, -.092)]
                self.shape('ffe2aa' if j % 2 else 'fffcec', 3+j,
                           rotate(leaf, j*pi/4))
            self.ellipse('db7327', 11, 0, 0, .16)
            for x, y in disc(0, 0, .086, n=5):
                self.ellipse('ffd82e', 12, x, y, .056, n=8)
            self.ellipse('fff6b8', 13, 0, 0, .054, n=8)
        elif i == 6:
            self.cloud(-.583, -.121, .194)
            self.cloud(.637, .074, .151)
            for j, color in enumerate([INK, 'ff7628', WHITE, RED]):
                outline = [(-.07, -.281), (-.079, -.173), (-.226, -.014), (-.282, .124),
                           (-.247, .263), (-.142, .36), (0, .384)]
                outline += [(-x, y) for x, y in reversed(outline[:-1])]
                self.shape(color, j, [(x*[1.064, 1, .683, .348][j], y) for x, y in outline])
            self.shape(INK, 4, [(-.127, -.206), (.103, -.206), (.104, -.255), (-.127, -.255)])
            self.shape(GOLD, 5, [(-.09, -.284), (.09, -.284), (.07, -.397), (-.07, -.397)])
            self.spark(-.67, .277, GOLD)
            self.spark(.546, -.297, GOLD)
        elif i == 7:
            self.shape('26234f', 0, [(-.957, -.361), (-.737, .154), (-.591, .269),
                                     (-.219, .173), (.373, .374), (.651, .268), (.937, -.342)])
            for k, color in enumerate(['7156ec', '20bafa', '39e6ba', 'c5f863']):
                wave = [(-.91, -.219), (-.548, .343), (-.176, .08), (.373, .271), (.972, .164),
                        (.364, .086), (-.226, -.089), (-.551, .091)]
                self.shape(color, 4-k, [(x, y+(k-2)*.08) for x, y in wave])
            for x, y in ((-.779, .173), (-.116, .281), (.722, -.062)):
                self.spark(x, y, WHITE, .08)
            for x, h in ((-.734, .322), (.523, .302), (.327, .221)):
                self.pine(x, -.351, h, INK, 7)
            self.shape(WHITE, 8, [(-.932, -.367), (-.294, -.266), (.162, -.341),
                                  (.632, -.24), (.94, -.358), (.532, -.39), (-.682, -.391)])
        elif i == 8:
            self.ellipse('0b7aa1', 0, 0, 0, .909, .333, 26)
            for sign in (-1, 1):
                def fish(c, d, pts):
                    self.shape(c, d, [(sign*x, sign*y) for x, y in pts])
                fish(GOLD, 1, [(-.179, .169), (-.397, .057), (-.581, .068),
                               (-.479, .208), (-.533, .353), (-.332, .316)])
                fish(GOLD, 2, [(-.091, .218), (.123, .409), (.322, .29), (.369, .19)])
                fish(WHITE, 3, [(-.357, .191), (-.072, .288), (.196, .308), (.397, .292),
                                (.625, .177), (.689, .066), (.602, .008), (.32, .031),
                                (.045, .12), (-.213, .125)])
                fish('fb5a19', 4, [(.35, .29), (.428, .273), (.625, .177), (.658, .096),
                                   (.467, .066), (.384, .137)])
                fish(RED, 4, [(-.084, .267), (.085, .292), (.143, .106), (.062, .117), (-.038, .141)])
                self.ellipse(INK, 5, .545*sign, .144*sign, .032, n=8)
                self.ellipse(CYAN, 6, .794*sign, .063*sign, .052, n=8)
        elif i == 9:
            for j, color in enumerate(['ff4938', 'ff9132', 'ffe046', '55d78b', '239beb', '8c54ce']):
                outer = disc(0, -.193, .719-j*.068, .588-j*.068, 32)
                inner = disc(0, -.193, .651-j*.068, .520-j*.068, 32)
                self.shape(color, j, outer[:17] + inner[16::-1])
            self.cloud(-.583, -.192, .189)
            self.cloud(.583, -.192, .189)
            self.spark(-.749, .234, GOLD, .118)
            self.spark(.687, .305, GOLD, .091)
        return self.make(f"Vinyl{i}")


def originals():
    # Deux miniatures du bus d'origine. On extrait les montagnes sans le panneau de tôle.
    bpy.ops.import_scene.gltf(filepath=str(ROOT / "tools/mesh_bake/flotte/alpin.glb"))
    body, rim = bpy.data.objects["Body"], bpy.data.objects["Wheel_FR"]
    for obj in list(scene.objects):
        if obj not in (body, rim):
            bpy.data.objects.remove(obj, do_unlink=True)
    b = bmesh.new()
    b.from_mesh(body.data)
    off = [f for f in b.faces if not all(v.co.x > 1.187 and abs(v.co.y) < 1 and
                                        .61 < v.co.z < 1.36 for v in f.verts)]
    bmesh.ops.delete(b, geom=off, context="FACES")
    b.to_mesh(body.data)
    b.free()
    for obj in (body, rim):
        obj.parent = None
        obj.data.color_attributes.active_color.name = "Col"
    return rim, body


def render_sheet(models, kind, tile, lift, path):
    camera = bpy.data.cameras.new("Vignettes")
    camera.type = 'ORTHO'
    camera.ortho_scale = tile * 5
    view = bpy.data.objects.new("Camera", camera)
    scene.collection.objects.link(view)
    view.location.x = 5
    view.rotation_euler = (pi/2, 0, pi/2)
    scene.camera = view
    scene.render.engine = "CYCLES"
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 32
    scene.render.dither_intensity = 0
    scene.cycles.use_denoising = False
    scene.render.resolution_x, scene.render.resolution_y = 5 * kind * 144, 2 * 144
    scene.view_settings.view_transform = "Standard"
    scene.render.film_transparent = True
    scene.render.filepath = str(ROOT / "assets" / path)
    # Couleurs à plat, pour conserver des vignettes lisibles à 48 pixels.
    mat = bpy.data.materials.new(name="Miniature")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    colors = nodes.new("ShaderNodeVertexColor")
    colors.layer_name = 'Col'
    emission = nodes.new("ShaderNodeEmission")
    mat.node_tree.links.new(colors.outputs[0], emission.inputs[0])
    mat.node_tree.links.new(emission.outputs[0], nodes.get("Material Output").inputs[0])
    for m in scene.objects:
        m.hide_render = m not in models and m != view
    for j, mesh in enumerate(models):
        mesh.location = (0, (j%5 - 2) * tile, (.5 - j//5) * tile/kind - lift)
        mesh.data.materials.clear()
        mesh.data.materials.append(mat)
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(view, do_unlink=True)


wheel, vinyl = originals()
wheels = [wheel] + [Wheel().build(i) for i in range(1, 10)]
stickers = [vinyl] + [Vinyl().build(i) for i in range(1, 10)]
bpy.ops.object.select_all(action="DESELECT")
for part in wheels[1:] + stickers[1:]:
    part.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(TEMP / "parts.glb"), export_format="GLB",
                          use_selection=True, export_animations=False, export_vertex_color="ACTIVE",
                          export_cameras=False, export_lights=False, export_yup=True)
render_sheet(wheels, 1, .997, 0, "alpin-wheels.png")
render_sheet(stickers, 2, 2.084, 1.034, "alpin-stickers.png")
for part in wheels:
    part.hide_render = False
    part.location.z += 2.354
scene.render.filepath = "//planche.png"
bpy.ops.wm.save_as_mainfile(filepath=str(TEMP / "Alpin.blend"), compress=True)
