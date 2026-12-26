"""Blender 5.1. Crée les sérigraphies et leur atlas à partir de la flotte.

Depuis la racine, blender -b --factory-startup -P tools/fleet/stickers.py.
Ajouter -- /chemin/apercu.png pour un tirage de contrôle sans réécrire les ressources.
"""

import json
from math import pi
from pathlib import Path
import sys

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[1]
OUT = PROJECT / "build" / "fleet"
OUT.mkdir(exist_ok=True, parents=True)
sys.path.insert(0, str(HERE))
sys.dont_write_bytecode = True
import sticker_art as art

FLEET = [item["id"] for item in json.loads((PROJECT/"tools/mesh_bake/fleet.json").read_text())
         if item["id"] != "alpin"]
ARGS = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
PREVIEW = Path(ARGS[0]) if ARGS else None
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def rgba(code):
    def linear(v):
        return v/12.92 if v <= .04045 else ((v+.055)/1.055)**2.4
    return tuple(linear(c/255) for c in bytes.fromhex(code)) + (1,)


def decal(name, layers):
    # La couleur est un attribut du sommet. Les morceaux qui se recouvrent
    # sont décalés d’un millimètre le long de la normale du flanc droit.
    verts, faces, colors, rects = [], [], [], []
    for color, poly in layers:
        signed = sum(x*poly[i-1][1]-y*poly[i-1][0] for i, (x, y) in enumerate(poly))
        if signed > 0:
            poly = poly[::-1]
        assert abs(signed) > .001, (name, poly)
        x, y = zip(*poly)
        a, b, c, d = min(x), min(y), max(x), max(y)
        depth = max((z+1 for z, u, v, w, h, col in rects if color != col and a<w and c>u and b<h and d>v), default=0)
        rects.append((depth, a, b, c, d, color))
        faces.append(list(range(len(verts), len(verts)+len(poly))))
        verts.extend((depth, x, y) for x, y in poly)
        colors.extend([rgba(color)] * len(poly))
    max_depth = max(d for d, x, y in verts)
    assert max_depth <= 15, (name, max_depth)
    # Repère du convertisseur : 2 m de large, 88 cm de haut, pivot centré.
    _, x, y = zip(*verts)
    cx, cy = (max(x)+min(x))/2, (max(y)+min(y))/2
    scale = min(2/(max(x)-min(x)), .88/(max(y)-min(y)))
    verts = [(d*.001, (x-cx)*scale, (y-cy)*scale) for d, x, y in verts]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    assert not mesh.validate(), name
    color = mesh.color_attributes.new(name="Col", type='FLOAT_COLOR', domain='POINT')
    color.data.foreach_set("color", [v for tint in colors for v in tint])
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    return obj


def thumbnail_material():
    # Aplats en émission pour des miniatures lisibles même à 48 pixels.
    mat = bpy.data.materials.new(name="Sérigraphie")
    nodes = mat.node_tree.nodes
    color = nodes.new("ShaderNodeVertexColor")
    color.layer_name = 'Col'
    emission = nodes.new("ShaderNodeEmission")
    mat.node_tree.links.new(color.outputs[0], emission.inputs[0])
    mat.node_tree.links.new(emission.outputs[0], nodes.get("Material Output").inputs[0])
    return mat


def original(model, center, material):
    # Le profil réel de la livrée constructeur occupe la première case.
    before = set(scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(PROJECT / "tools/mesh_bake/flotte" / (model+".glb")))
    group = set(scene.objects) - before
    meshes = [m for m in group if m.type == 'MESH']
    for obj in meshes:
        transform = obj.matrix_world.copy()
        obj.parent = None
        obj.matrix_world = transform
        obj.data.color_attributes.active_color.name = 'Col'
        obj.data.materials.clear()
        obj.data.materials.append(material)
        for f in obj.data.polygons:
            f.material_index = 0
    for other in group-set(meshes):
        bpy.data.objects.remove(other, do_unlink=True)
    corners = [m.matrix_world @ Vector(v) for m in meshes for v in m.bound_box]
    x, y, z = zip(*corners)
    pivot = Vector([(min(v)+max(v))/2 for v in (x, y, z)])
    scale = min(2/(max(y)-min(y)), .88/(max(z)-min(z)))
    for m in meshes:
        m.scale *= scale
        m.location = center+(m.location-pivot)*scale


def render_sheet(rows):
    tile = 2.19
    def cell(col, row):
        return Vector((0, (col-4.5)*tile, (8.5-row)*tile*112/256))

    mat = thumbnail_material()
    for i, (model, decals) in enumerate(rows.items()):
        original(model, cell(0, i), mat)
        for j, obj in enumerate(decals):
            obj.location = cell(j+1, i)
            obj.data.materials.append(mat)
    lens = bpy.data.cameras.new("Vignettes")
    lens.type = 'ORTHO'
    lens.ortho_scale = tile*10
    camera = bpy.data.objects.new("Planche", lens)
    scene.collection.objects.link(camera)
    camera.location.x = 6
    camera.rotation_euler = (pi/2, 0, pi/2)
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 4 if PREVIEW else 24
    scene.cycles.use_denoising = False
    scene.render.dither_intensity = 0
    scene.render.resolution_x = 256*10
    scene.render.resolution_y = 112*len(FLEET)
    scene.render.resolution_percentage = 50 if PREVIEW else 100
    scene.view_settings.view_transform = "Standard"
    scene.render.film_transparent = True
    scene.render.filepath = str(PREVIEW or PROJECT/"assets/fleet-stickers.png")
    bpy.ops.render.render(write_still=True)


def build():
    rows, names = {}, []
    for model in FLEET:
        art.DRAWINGS.clear()
        getattr(art, model)()
        assert len(art.DRAWINGS) == 9, model
        titles = ["Origine"] + [title for title, _ in art.DRAWINGS]
        names.append('\t"%s": %s,' % (model, json.dumps(titles, ensure_ascii=False)))
        rows[model] = [decal(f"{model}_s{i}", layers) for i, (_, layers) in enumerate(art.DRAWINGS, 1)]
    if not PREVIEW:
        bpy.ops.export_scene.gltf(filepath=str(OUT/"stickers.glb"), export_format="GLB",
                                  export_lights=False, export_animations=False, export_cameras=False,
                                  export_vertex_color="ACTIVE", export_yup=True)
        gd = 'extends RefCounted\n## Catalogue produit par tools/fleet/stickers.py.\nconst NAMES := {\n'
        (PROJECT/"view/sticker_names.gd").write_text(gd+"\n".join(names)+"\n}\n")
    render_sheet(rows)
    if not PREVIEW:
        scene.render.filepath = "//planche-autocollants.png"
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(OUT/"Autocollants.blend"), compress=True)


build()
