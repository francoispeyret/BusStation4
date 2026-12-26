"""Blender 5.1 • blender -b --factory-startup --python tools/hangar/build.py"""
import random
import sys
from pathlib import Path
from math import cos, sin, tau, radians

import bpy
import bmesh
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.dont_write_bytecode = True
import turntable

bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(43)
materials = {}
batches = {}
transform = Matrix.Identity(4)
section = 'Structure'


def paint(code):
    if code not in materials:
        mat = bpy.data.materials.new('Pigment_' + code)
        mat.use_nodes = True
        shader = mat.node_tree.nodes.get('Principled BSDF')
        rgb = tuple((v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4)
                    for v in (int(code[i:i+2], 16) / 255 for i in (0, 2, 4)))
        mat.diffuse_color = (*rgb, 1)
        shader.inputs['Base Color'].default_value = mat.diffuse_color
        shader.inputs['Roughness'].default_value = .64
        materials[code] = mat
    return materials[code]


def geometry(verts, faces, color, bevel=0):
    dest = batches.setdefault(section, ([], [], []))
    points, loops, paints = dest
    first = len(points)
    if bevel:
        bm = bmesh.new()
        vi = [bm.verts.new(p) for p in verts]
        for face in faces:
            bm.faces.new([vi[n] for n in face])
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, clamp_overlap=True)
        bm.verts.index_update()
        verts = [v.co.copy() for v in bm.verts]
        faces = [[v.index for v in face.verts] for face in bm.faces]
        bm.free()
    points.extend(transform @ Vector(p) for p in verts)
    loops.extend(tuple(first+i for i in f) for f in faces)
    paints.extend([paint(color)] * len(faces))


def prism(contour, y, depth, color, bevel=0):
    count = len(contour)
    pts = [(x, y + d, z) for d in (-depth/2, depth/2) for x, z in contour]
    faces = [list(range(count)), list(reversed(range(count, 2*count)))]
    for i in range(count):
        j = (i+1) % count
        faces.append((j, i, i+count, j+count))
    geometry(pts, faces, color, bevel)


def box(x, y, z, w, d, h, color, bevel=0):
    prism([(x+a*w/2, z+b*h/2) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))], y, d, color, bevel)


def rod(a, b, r, color, top=None, n=12):
    a, b = Vector(a), Vector(b)
    rot = (b-a).to_track_quat('Z', 'Y')
    pts = [p + rot @ Vector((rad*cos(i*tau/n), rad*sin(i*tau/n), 0))
           for p,rad in ((a,r),(b,top if top is not None else r)) for i in range(n)]
    faces = [(i, (i+1)%n, (i+1)%n+n, i+n) for i in range(n)]
    geometry(pts, faces + [list(reversed(range(n))), list(range(n, 2*n))], color)


def pole(x, y, z, r, h, color, top=None, n=12):
    rod((x,y,z), (x,y,z+h), r, color, top, n)


def frame(x=0, y=0, z=0, angle=0):
    global transform
    transform = Matrix.Translation(Vector((x,y,z))) @ Matrix.Rotation(angle, 4, 'Z')


STEEL, EDGE, BLACK, SILVER = '424362', '606080', '202036', 'a4a0b0'
RUST, HONEY, WOOD, GOLD = '884535', 'e49a56', 'a16346', 'ffc14c'


def building():
    global section
    # Bardage, soubassement et poteaux en I. Les retours encadrent la verrière.
    for i in range(20):
        box(0, 6.65, i*.46+.22, 38, .4, .46, random.choice(['494660','54506b','494965']))
    box(0,6.35,.27,38,.22,.54,STEEL)
    box(0,6.29,5.1,38,.25,.32,STEEL)
    for i in range(-5, 6):
        x = i * 4.35 + 2.3
        box(x, 6.12, 4.6, .24, .45, 9.2, STEEL)
        box(x, 5.88, 4.6, .36, .07, 9.2, EDGE, .015)
        box(x, 6, .54, .52, .48, 1.08, '34324c', .045)
        rod((x,5.74,5.24), (x-2.95,5.74,8.34), .145, STEEL, n=4)
        box(x, 0, 7.6, .34, 20, .45, STEEL)
        box(x, 0, 7.34, .55, 20, .09, EDGE)
        rod((x,5.85,4.87),(x,3.8,7.24),.135, STEEL, n=4)
    for i in [-2,-1,0,1,2]:
        x = i * 4.35 + 2.3
        rod((x,4.0,6.65),(x,.39,5.92),.171, STEEL, n=4)
        rod((x,4.0,6.65),(x,4.0,5.98),.134, STEEL, n=4)
    for y, h, slope in [(4.1, 7.24, .12), (.2, 6.61, -.11), (-3.58, 6.5, .15)]:
        frame(0, y, h, slope)
        box(0,0,0,36,.48,.36,STEEL)
        box(0,0,-.21,36,.53,.065,EDGE)
    frame()
    box(0, 0, 9.4, 38, 25, .2, STEEL)
    section = 'Canopy'
    box(0,6.35,7.13,38,.03,3.86,'a7b9ff')
    section = 'Trusses'
    for i in range(-20,21):
        box(.13+1.0875*i,6.24,7.18,.073,.12,3.99, STEEL)
    for h in (6.2,7.35,8.5):
        box(0,6.21,h,38,.1,.071,STEEL)
    # Passerelle et tuyauteries au-dessus du poste des clés.
    box(8.9,5.47,5.2,13.3,1.66,.25,STEEL,.03)
    box(8.9,4.62,5.26,13.3,.09,.13,EDGE)
    for i in range(10):
        box(2.36+1.65*i,4.69,5.69,.06,.06,.95, RUST)
    for z in [5.66,6.16]:
        rod((2.3,4.69,z),(16,4.69,z),.045,WOOD)
    for z in [4.74,4.9]:
        rod((-16,5.78,z),(-1.35,5.78,z),.075,RUST)
        for i in range(8):
            box(-1.62-1.6*i,5.78,z,.09,.19,.19,BLACK,.025)
    # Dalles, puis rails de la fosse de visite.
    section = 'Corner'
    frame(7.05, 4.25, 0, radians(-19))
    box(2.4,.15,2.38,9.37,.37,4.76,'45405c')
    for j in range(10):
        box(2.4,-.067,.257+.49*j,9.37,.05,.48,random.choice(['55516e','4d4961','514b60']))
    for x in [-2.26, 2.26, 6.65]:
        box(x,0,2.56,.215,.41,5.12,STEEL)
        box(x,0,.4,.29,.49,.8,BLACK)
    box(2.4,0,4.93,9.37,.405,.165,EDGE)
    frame()
    section = 'Tiles'
    for i in range(-12,13):
        for j in range(-7,5):
            box(i*1.6,j*1.6,-.057,1.6,1.6,.1,random.choice(['736777','756a7a','706579','716579','7b6e80']))
    # Le tablier mobile est dessiné dans son propre repère.
    section = 'Pit'
    frame(*turntable.CENTER, angle=turntable.AXIS)
    turntable.fixed(geometry, pole)
    section = 'Turntable'
    frame(angle=turntable.AXIS)
    turntable.deck(geometry, pole)
    frame()


LAMPS = [(-7.3,4.45,5.03),(-2.87,-.57,5.09),(2.32,.42,5.13),(7.22,3.68,5.01)]


def lamps():
    global section
    # Une seule lampe, centrée sur la masse de l’abat-jour. Le jeu la suspend
    # au bout d’un câble souple dans le garage comme dans le hangar.
    frame(0, 0, -.18)
    section = 'Shade'
    pole(0,0,.31,.165,.22,'382a3a',.121)
    pole(0,0,0,.58,.23,'ae6341',.39,16)
    pole(0,0,.23,.39,.117,'744346',.16,16)
    pole(0,0,-.027,.593,.042,'d98746',.584,16)
    section = 'Bulb'
    pole(0,0,-.04,.567,.015,'fff39c', n=16)
    pole(0,0,-.135,.124,.095,'fffbea',.205)
    pole(0,0,-.16,.06,.027,'fffbea',.124)
    frame()
    section = 'Cords'
    for x,y,z in LAMPS:
        pole(x,y,z+.51,.034,9.35-z-.51, BLACK)


def shelves():
    global section
    section = 'Bays'
    for x in [2.4,5.9,-11.3,-7.2]:
        for y in (4.96,5.7):
            box(x,y,2.17,.094,.1,4.34,EDGE,.012)
        for i in range(13):
            box(x,4.90,.3+i*.3,.044,.018,.095,BLACK)
    for x,w in [(4.15,3.57),(-9.25,4.2)]:
        for i in range(4):
            z = .31+i*1.18
            box(x,5.33,z,w,.88,.12,STEEL)
            box(x,4.885,z,w,.11,.14,'b46535',.013)
    for x,z,w,h in [(2.95,1.56,.86,.43),(4.1,1.56,1.22,.64),(5.15,1.56,.72,.62),
                    (3.15,2.74,1.2,.43),(3.1,3.18,1.1,.35),(-8.2,1.56,1.25,.84),(-9.45,1.56,1.17,.52)]:
        box(x,5.39,z+h/2,w,.78,h,random.choice(['965f49','a1775b','625367']),.021)
        box(x,4.99,z+h*.5,.17,.028,h,'cc9973')
        box(x-w*.24,4.99,z+h*.37,.2,.031,.13,'e3c69d')
    for i in range(3):
        for x in [3.38,4.5,-8.32]:
            pole(x,5.4,.38+i*.317,.505,.31,BLACK,n=18)
            for j in range(3):
                pole(x,5.4,.42+i*.317+j*.088,.516,.06,'363447',n=18)
    for i in range(5):
        x = 4.09+i*.365
        color = ['ae4141','536782','9f5d40','58685c','bf6737'][i]
        pole(x,5.23,2.74,.168,.42,color)
        pole(x,5.23,3.16,.179,.023,SILVER)
        box(x,5.064,2.965,.16,.03,.127,'e9c990')
    # Escabeau de métal.
    frame(5.18,4.09,0,-.17)
    for s in [-1,1]:
        rod((s*.395,-.53,0),(s*.395,.41,2.05),.053,EDGE,n=6)
        rod((s*.395,.69,0),(s*.395,.41,2.05),.041,STEEL,n=6)
    for j in range(6):
        box(0,-.39+j*.15,.31+j*.328,.84,.127,.072,WOOD if j==5 else EDGE,.018)
    frame()


def clutter():
    global section, transform
    section = 'Crates'
    # Le couloir de manœuvre occupe tout le premier plan.
    for x,y in [(-6.19,3.54),(-7.52,3.83),(-8.98,3.96)]:
        frame(x,y,0,random.uniform(-.6,.6))
        box(0,0,.4,1.05,.88,.8,WOOD,.013)
        for side in (-1,1):
            box(0,.44*side,.803,1.07,.05,.11,HONEY)
            box(.51*side,0,.83,.06,.89,.16,'b57a51')
        box(0,-.445,.37,.45,.011,.25,'edbe8e')
    frame(-7.52,3.83,.88)
    pole(0,0,0,.39,.63,'934035',.64)
    pole(0,0,.54,.686,.165,'bd5c3c')
    pole(0,0,.71,.62,.02,BLACK)
    for i in range(25):
        a = i*2.4
        reach = random.uniform(.42,1.5)
        height = 2.73-reach+random.uniform(-.6,.43)
        frame(-7.52,3.83,1.58,a)
        geometry([(0,0,0),(reach*.51,-.21,height*.71),(reach,0,height),
                  (reach*.51,.21,height*.71),(reach*.48,0,height*.76)],
                 [(0,1,4),(1,2,4),(2,3,4),(3,0,4),(0,3,2,1)],
                 random.choice(['365e54','5c8449','40705b','6f914e']))
    section = 'Oil'
    frame(7.65,2.32)
    transform @= Matrix.Scale(.83, 4)
    pole(0,0,.023,.55,1.42,'af2834',n=16)
    for z in [.07,.53,1.02,1.42]:
        pole(0,0,z,.585,.061,'d53c36',n=16)
    pole(0,0,1.48,.526,.01,'842d3a',n=16)
    pole(.21,.21,1.49,.082,.054,EDGE)
    frame(7.87,1.48,0,-.33)
    box(0,0,.078,.86,.86,.15,'dc3927',.054)
    for i in range(5):
        pole(0,0,.149+i*.201,.364-i*.06,.201,'ff5524' if i%2==0 else 'fff6d8',.304-i*.06,10)
    frame(6.29,2.19)
    for i in range(4):
        a = i*.5*tau+.36
        rod((0,0,.47),(.39*sin(a),.39*cos(a),.074),.06,BLACK)
        pole(.39*sin(a),.39*cos(a),0,.072,.16,BLACK)
    pole(0,0,.18,.085,.71,STEEL)
    pole(0,0,.77,.398,.062,BLACK)
    pole(0,0,.83,.42,.099,HONEY,.397)
    frame()


def keyring():
    global section
    section = 'Board'
    box(0,0,0,4.14,.18,3.56,'874a30',.05)
    for i in range(7):
        box((i-3)*.559,-.094,0,.556,.046,3.27,random.choice(['c27a49','bf7848','b87145']),.009)
    for s in [-1,1]:
        box(s*2.01,-.1,0,.154,.146,3.55,HONEY,.017)
        box(0,-.1,s*1.70,3.9,.146,.15,HONEY,.017)
        for j in [-1,1]:
            rod((s*2.01,-.17,j*1.66),(s*2.01,-.201,j*1.66),.045,BLACK,n=6)
    box(0,-.16,-1.23,3.73,.14,.59,'24384a',.06)
    for row in [1.328,.12]:
        for i in range(4):
            x = (i-1.5)*.939
            rod((x,-.12,row),(x,-.34,row),.046,BLACK)
            rod((x,-.34,row),(x,-.4,row),.068,HONEY)
    # Trousseau centré sur l’axe du crochet. Le plastique de la coque est teinté en jeu.
    section = 'Key'
    points = [(.128*cos(tau*i/16),-.006,-.079+.128*sin(tau*i/16)) for i in range(16)]
    for i in range(16):
        rod(points[i-1],points[i],.023,SILVER,n=6)
    prism([(-.105,-.63),(-.104,-.981),(-.014,-1.066),(.071,-1.02),
           (.074,-.958),(.026,-.923),(.107,-.872),(.055,-.83),(.11,-.784),(.11,-.63)],
          0,.079,'e2d9c4',.01)
    box(-.056,-.045,-.856,.026,.008,.284,'847981')
    def casing(w, h, y, d, color):
        r = .083
        outline = [(-w+r,-h),(w-r,-h),(w,-h+r),(w,h-r),(w-r,h),(-w+r,h),(-w,h-r),(-w,-h+r)]
        prism([(x,z-.412) for x,z in outline],y,d,color,.016)
    casing(.294,.309,.008,.182,'272236')
    section = 'Fob'
    casing(.265,.28,-.109,.082,'ffffff')
    section = 'Emblem'
    box(0,-.161,-.395,.285,.032,.277,'ffe8a6',.033)
    for s in [-1,1]:
        box(s*.089,-.158,-.544,.047,.03,.059,'ffe8a6',.009)
        rod((s*.084,-.174,-.471),(s*.084,-.186,-.471),.023,BLACK,n=8)
    box(0,-.176,-.363,.222,.019,.126,BLACK,.014)
    section = 'Lock'
    box(0,-.165,-.465,.267,.037,.199,'ffe6b7',.025)
    for i in range(10):
        rod((.094*cos(i*.314),-.163,-.36+.116*sin(i*.314)),
            (.094*cos((i+1)*.314),-.163,-.36+.116*sin((i+1)*.314)),.026,'ffe6b7',n=6)
    rod((0,-.179,-.458),(0,-.19,-.458),.036,BLACK,n=8)
    box(0,-.186,-.492,.034,.01,.063,BLACK)


def furniture():
    import workbench
    for build,x,y,angle in [(workbench.bench,-3.73,5.63,.04),
                            (workbench.trophies,.66,5.95,0), (workbench.cart,-3.68,3.88,-.36)]:
        old = set(bpy.context.scene.objects)
        build()
        for obj in set(bpy.context.scene.objects) - old:
            obj.matrix_world = Matrix.Translation((x,y,0)) @ Matrix.Rotation(angle,4,'Z') @ obj.matrix_world


def export():
    for name,(verts,faces,paints) in batches.items():
        data = bpy.data.meshes.new(name)
        data.from_pydata(verts, [], faces)
        mapping = {}
        for f,mat in zip(data.polygons,paints):
            if mat not in mapping:
                mapping[mat] = len(mapping)
                data.materials.append(mat)
            f.material_index = mapping[mat]
        obj = bpy.data.objects.new(name, data)
        bpy.context.scene.collection.objects.link(obj)
    bpy.data.objects['Turntable'].location = turntable.CENTER
    board = bpy.data.objects['Board']
    board.location = (6.95, 3.93, 2.95)
    board.rotation_euler.z = radians(-19)
    for name in ('hangar', 'pendant'):
        for obj in bpy.context.scene.objects:
            pendant = obj.name in ('Shade', 'Bulb')
            obj.select_set(obj.name != 'Cords' and pendant == (name == 'pendant'))
        bpy.ops.export_scene.gltf(filepath=str(HERE.parents[1] / 'assets' / (name + '.glb')),
                                 export_format='GLB', use_selection=True, export_yup=True,
                                 export_animations=False, export_cameras=False,
                                 export_texcoords=False, export_tangents=False)


def save_project():
    # Dans la scène de travail, disposer les huit clés comme sur un profil neuf.
    # Le GLB de jeu conserve un seul modèle, dupliqué et teinté par Godot.
    scene = bpy.context.scene
    board = bpy.data.objects['Board']
    for i,angle in enumerate([6,-7,4,-3,-6,3,7,-4]):
        hook = bpy.data.objects.new('Crochet %02d' % (i+1), None)
        scene.collection.objects.link(hook)
        hook.parent = board
        hook.location = ((i%4-1.5)*.939, -.283, 1.328-(i//4)*1.208)
        hook.rotation_euler.y = radians(-angle)
        for label in ('Key','Fob','Emblem' if i < 4 else 'Lock'):
            obj = bpy.data.objects[label].copy()
            scene.collection.objects.link(obj)
            obj.parent = hook
            if label == 'Fob':
                obj.material_slots[0].link = 'OBJECT'
                obj.material_slots[0].material = paint(
                    ['da3643','168ea9','ffa826','7347a6'][i] if i < 4 else '344159')
    for label in ('Key','Fob','Emblem','Lock'):
        bpy.data.objects[label].hide_set(True)
        bpy.data.objects[label].hide_render = True
    for i,(x,y,z) in enumerate(LAMPS):
        for label in ('Shade', 'Bulb'):
            obj = bpy.data.objects[label]
            if i:
                obj = obj.copy()
                scene.collection.objects.link(obj)
            obj.location = (x,y,z+.18)
        light = bpy.data.lights.new('Suspension', 'SPOT')
        light.color = (1, .54, .23)
        light.shadow_soft_size = .32
        light.energy = 1200
        light.spot_size = radians(106)
        source = bpy.data.objects.new('Suspension', light)
        source.location = (x,y,z-.18)
        scene.collection.objects.link(source)
    scene.world = bpy.data.worlds.new('Heure bleue')
    scene.world.color = (.14,.16,.29)
    cam = bpy.data.cameras.new('Hangar')
    cam.sensor_fit = 'VERTICAL'
    cam.lens = cam.sensor_height / (2 * sin(radians(18)) / cos(radians(18)))
    scene.camera = bpy.data.objects.new('Cadre',cam)
    scene.collection.objects.link(scene.camera)
    scene.camera.location = (0,-13.4,4.2)
    scene.camera.rotation_euler.x = radians(82.4)
    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            area.spaces.active.region_3d.view_perspective = 'CAMERA'
            area.spaces.active.shading.color_type = 'MATERIAL'
            area.spaces.active.overlay.show_overlays = False
    output = HERE.parents[1] / 'build' / 'hangar'
    output.mkdir(exist_ok=True, parents=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(output / 'Hangar.blend'),compress=True)


building()
lamps()
shelves()
clutter()
keyring()
furniture()
export()
save_project()
