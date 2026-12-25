"""Blender 5.1, en tâche de fond avec -P tools/cockpit/horizon.py [-- massif.blend].

Les deux chaînes sont des arcs en profondeur au-delà des tronçons de route.
Leurs teintes et la brume des vallées sont peintes dans les couleurs de sommets.
"""
import bpy
import sys
from math import sin, cos
from pathlib import Path
from random import Random

ROOT = Path(__file__).resolve().parents[2]
rng = Random(1977)
vertices, triangles, colors = [], [], []

# Azimut en radians et hauteur apparente au-dessus du point de fuite.
CRESTS = [
    (-1.9, .052), (-1.4, .103), (-1.12, .035), (-.94, .106), (-.90, .098),
    (-.83, .129), (-.68, .060), (-.61, .094), (-.53, .080), (-.43, .146),
    (-.38, .122), (-.35, .128), (-.18, .046), (-.12, .064), (-.08, .056),
    (-.02, .087), (.07, .054), (.12, .063), (.20, .033), (.35, .097),
    (.375, .089), (.43, .128), (.47, .119), (.55, .161), (.58, .154),
    (.64, .111), (.675, .119), (.78, .074), (.90, .087), (1.3, .035), (1.9, .071),
]


def linear(code):
    return [(int(code[i:i+2], 16) / 255.0) ** 2.2 for i in (0, 2, 4)]


def blend(a, b, weight):
    return tuple(x + (y - x) * weight for x, y in zip(a, b))


def face(a, b, c, pigment):
    start = len(vertices)
    for angle, elevation, radius in (a, b, c):
        vertices.append((radius * sin(angle), radius * cos(angle), radius * (elevation - .06)))
        mist = max(0, min(1, 1 - elevation / .096))
        colors.append((*blend(pigment, linear("bad0cb"), .74 * mist), 1.0))
    triangles.append((start, start + 1, start + 2))


def mountains(distance, near):
    # Quatre anneaux irréguliers forment le pied, les contreforts et la neige.
    prev = None
    for bearing, height in CRESTS:
        if near:
            bearing -= .096
            height *= rng.uniform(.26, .63)
        radius = distance * rng.uniform(.958, 1.042)
        ring = [(bearing, -.1, radius * .75),
                (bearing + rng.uniform(-.012, .012), height * rng.uniform(.28, .52), radius * .86),
                (bearing + rng.uniform(-.01, .01), height * rng.uniform(.74, .94), radius * .95),
                (bearing, height, radius)]
        if prev:
            sunward = height < prev[-1][1]
            for i in range(3):
                if i == 2 and not near and max(prev[-1][1], height) > .115:
                    shadow, sun = "8eb7dc", "fff0cf"
                elif near:
                    shadow, sun = "336389", "5f9cb0"
                else:
                    shadow, sun = "4985b6", "8cc6df"
                light = rng.uniform(.54, .93) if sunward else rng.uniform(.03, .31)
                shade = blend(linear(shadow), linear(sun), light)
                face(prev[i], ring[i], ring[i+1], shade)
                face(prev[i], ring[i+1], prev[i+1], blend(shade, linear(sun), rng.uniform(.1, .41)))
        prev = ring


bpy.ops.wm.read_factory_settings(use_empty=True)
mountains(920, False)
mountains(600, True)
mesh = bpy.data.meshes.new("Horizon")
mesh.from_pydata(vertices, [], triangles)
pigment = mesh.color_attributes.new(name="Brume", type="BYTE_COLOR", domain="POINT")
for vertex, color in zip(pigment.data, colors):
    vertex.color = color
obj = bpy.data.objects.new("Massif", mesh)
bpy.context.collection.objects.link(obj)
if "--" in sys.argv:
    bpy.ops.wm.save_as_mainfile(filepath=sys.argv[sys.argv.index("--") + 1])
bpy.ops.export_scene.gltf(filepath=str(ROOT / "assets/cockpit-horizon.glb"),
                          export_format="GLB", export_vertex_color="ACTIVE",
                          export_normals=False, export_texcoords=False, export_materials="NONE")
