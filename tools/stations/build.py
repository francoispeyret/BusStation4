"""Construire les sources .blend modifiables et les GLB à convertir dans Godot."""
from math import radians
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Euler, Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
import kit
import campagne
import lointains

OUT = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
GLB = OUT / "GLB"
GLB.mkdir(parents=True, exist_ok=True)
MODELS = [
    campagne.hills, campagne.flowers, campagne.village, campagne.forest,
    campagne.mesa, campagne.desert, campagne.beach, campagne.bridge,
    lointains.city, lointains.snow, lointains.canyon, lointains.caldera,
    lointains.geode, lointains.salines, lointains.savanna, lointains.harbor,
]


def material(key):
    kind = {"!": "Light", "~": "Glass"}.get(key[0], "Paint")
    rgb = key.split("#")[-1]
    name = kind + "_" + rgb
    existing = bpy.data.materials.get(name)
    if existing is not None:
        return existing
    mat = bpy.data.materials.new(name)
    if not mat.use_nodes:
        mat.use_nodes = True
    values = [v / 255 for v in bytes.fromhex(rgb)]
    linear = [v/12.92 if v <= .04045 else ((v+.055)/1.055)**2.4 for v in values]
    rgba = (*linear, .24 if kind == "Glass" else 1)
    mat.diffuse_color = rgba
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = .72
    if kind == "Light":
        bsdf.inputs["Emission Color"].default_value = rgba
        bsdf.inputs["Emission Strength"].default_value = .85
    elif kind == "Glass":
        bsdf.inputs["Alpha"].default_value = .24
        mat.surface_render_method = 'BLENDED'
    return mat


def assemble(name, parts):
    vertices, faces, colors = [], [], []
    for points, polygons, pigments in parts:
        offset = len(vertices)
        vertices.extend(points)
        faces.extend([i + offset for i in f] for f in polygons)
        colors.extend(pigments)
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    palette = dict.fromkeys(colors)
    for i, key in enumerate(palette):
        palette[key] = i
        data.materials.append(material(key))
    for poly, col in zip(data.polygons, colors, strict=True):
        poly.material_index = palette[col]
    # Les biseaux, couronnes et peaux extrudées gardent des arêtes franches.
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.dissolve_degenerate(bm, dist=.00001, edges=list(bm.edges))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(data)
    bm.free()
    data.validate(verbose=True)
    data.update()
    return bpy.data.objects.new(name, data)


def export(collection, name):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in collection.objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(GLB / (name + ".glb")), use_selection=True,
                              export_format="GLB", export_yup=True, export_animations=False,
                              export_texcoords=False, export_normals=True, export_cameras=False,
                              export_lights=False, export_apply=True)
    vertices = [v.co for obj in collection.objects for v in obj.data.vertices]
    tris = sum(len(obj.data.loop_triangles) for obj in collection.objects)
    bounds = [(round(min(v[i] for v in vertices), 3),
               round(max(v[i] for v in vertices), 3)) for i in range(3)]
    print("Station", name, tris, bounds)


def label_material():
    text = bpy.data.curves.new("BUS", type="FONT")
    text.body = "BUS"
    text.size = .401
    text.offset = .012
    text.align_x = "CENTER"
    text.align_y = "CENTER"
    text.materials.append(material("!#fff0c8"))
    return text


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.view_settings.view_transform = "Standard"
    scene.unit_settings.system = "METRIC"
    bpy.context.preferences.filepaths.save_version = 0
    kit.sign()
    post = assemble("Mât • BUS", kit.parts["Poteau"])
    source = bpy.data.collections.new("Signal")
    scene.collection.children.link(source)
    source.objects.link(post)
    export(source, "sign")
    letters = label_material()
    for i, model in enumerate(MODELS):
        kit.parts.clear()
        model()
        name = f"{i+1:02d} • {model.__name__}"
        collection = bpy.data.collections.new(name)
        scene.collection.children.link(collection)
        for group, parts in kit.parts.items():
            collection.objects.link(assemble(group + " • " + model.__name__, parts))
        export(collection, model.__name__)
        mast = post.copy()
        mast.location = (-2.85, -.46, 0)
        collection.objects.link(mast)
        text = bpy.data.objects.new("BUS", letters)
        text.location = mast.location + Vector((0, -.085, 2.59))
        text.rotation_euler.x = radians(90)
        collection.objects.link(text)
        root = bpy.data.objects.new(name, None)
        root.empty_display_size = .25
        for obj in collection.objects:
            obj.parent = root
        collection.objects.link(root)
        root.location = ((i % 4 - 1.5)*7.0, (i//4 - 1.5)*6.0, 0)
    bpy.data.objects.remove(post, do_unlink=True)
    bpy.data.collections.remove(source)
    bpy.ops.object.select_all(action="DESELECT")
    sun = bpy.data.lights.new("Fin de journée", "SUN")
    sun.energy = 3.2
    sun.angle = .12
    light = bpy.data.objects.new("Soleil", sun)
    light.rotation_euler = Euler((.74, -.51, .33))
    scene.collection.objects.link(light)
    scene.world = bpy.data.worlds.new("Ciel")
    scene.world.color = (.35,.43,.58)
    cam = bpy.data.objects.new("Vue d’ensemble", bpy.data.cameras.new("Stations"))
    scene.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 35
    cam.location = (6,-38,24)
    cam.rotation_euler = (Vector((-.5,0,1.3))-cam.location).to_track_quat("-Z","Y").to_euler()
    scene.camera = cam
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            space = area.spaces.active
            space.overlay.show_overlays = False
            space.shading.color_type = "MATERIAL"
            space.shading.show_cavity = True
            space.shading.show_specular_highlight = False
            view = space.region_3d
            view.view_rotation = cam.rotation_euler.to_quaternion()
            view.view_location = (-.5, 0, 1.38)
            view.view_distance = 23.5
            view.view_perspective = "ORTHO"
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "Stations.blend"), compress=True)


if __name__ == "__main__":
    main()
