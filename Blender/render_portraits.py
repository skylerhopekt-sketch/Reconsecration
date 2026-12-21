"""Render the physical salvage and gear meshes exported by export_portraits.gd.
Blender 4.3. Use the absolute path to the scratch folder after --.
"""
import json
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector
import numpy as np


argv = sys.argv[sys.argv.index('--') + 1:]
source = Path(argv[0])
dest = Path(__file__).resolve().parent.parent / 'assets'
models = json.loads((source / 'models.json').read_text())
buffer = (source / 'models.bin').read_bytes()
preview = '--preview' in argv
columns = 9
pixels = 96 if preview else 192

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 8 if preview else 64
scene.cycles.use_denoising = False
scene.cycles.max_bounces = 3
scene.cycles.diffuse_bounces = 1
scene.cycles.sample_clamp_indirect = 3
scene.render.film_transparent = True
scene.render.resolution_x = columns * pixels
scene.render.resolution_y = 8 * pixels
scene.render.resolution_percentage = 100
scene.view_settings.view_transform = 'AgX'
scene.view_settings.look = 'AgX - Medium High Contrast'
scene.view_settings.exposure = -.08
scene.world = bpy.data.worlds.new('Studio')
scene.world.use_nodes = True
scene.world.node_tree.nodes['Background'].inputs[0].default_value = (.49, .55, .71, 1)
scene.world.node_tree.nodes['Background'].inputs[1].default_value = .84


def add(name, data):
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    return obj


camera = add('Orthographic', bpy.data.cameras.new('Catalogue'))
camera.data.type = 'ORTHO'
camera.data.ortho_scale = columns
camera.location = (0, 0, 12)
scene.camera = camera
for name, center, energy, color, size in [
    ('Window', (-5, 7, 10), 2350, (1, .83, .64), 7),
    ('Fill', (8, 3, 7), 1280, (.75, .87, 1), 8),
    ('Edge', (0, 8, -5), 2850, (1, .86, .65), 6),
    ('Bounce', (-4, -8, 3), 700, (1, .74, .53), 6),
]:
    light = add(name, bpy.data.lights.new(name, 'AREA'))
    light.data.energy = energy
    light.data.size = size
    light.data.color = color
    light.location = center
    light.rotation_euler = (-light.location).to_track_quat('-Z', 'Y').to_euler()


def read(s, key, cols):
    return np.frombuffer(buffer, dtype='<f4', count=int(s['count']) * cols,
                         offset=int(s[key])).reshape((-1, cols))


def material(name, s, has_color, grade):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    bs = tree.nodes['Principled BSDF']
    bs.inputs['Metallic'].default_value = s['metal']
    bs.inputs['Roughness'].default_value = s['rough']
    shader = s['shader']
    tint = np.array(s['albedo'][:3])
    tint = np.where(tint < .04045, tint / 12.92, ((tint + .055) / 1.055)**2.4)
    tex = None
    if s['texture'] and Path(s['texture']).exists():
        node = tree.nodes.new('ShaderNodeTexImage')
        node.image = bpy.data.images.load(s['texture'], check_existing=True)
        tex = node.outputs[0]
    color = tree.nodes.new('ShaderNodeVertexColor').outputs[0] if has_color else None
    if tex and (color or min(tint) < .98):
        mul = tree.nodes.new('ShaderNodeMixRGB')
        mul.blend_type = 'MULTIPLY'
        mul.inputs[0].default_value = 1
        tree.links.new(tex, mul.inputs[1])
        if color:
            tree.links.new(color, mul.inputs[2])
        else:
            mul.inputs[2].default_value = (*tint, 1)
        tex = mul.outputs[0]
    if shader == 'glass':
        tint = (.34, .10, .014)
        bs.inputs['Alpha'].default_value = .38
        bs.inputs['Roughness'].default_value = .19
        bs.inputs['Emission Color'].default_value = (1, .29, .012, 1)
        bs.inputs['Emission Strength'].default_value = .8 if name == 'lamp' else 0
        tex = color = None
    if shader == 'gear':
        bs.inputs['Metallic'].default_value = .78 if grade == 3 else .015
        bs.inputs['Roughness'].default_value = [.81, .49, .92, .31, .87, 1][grade]
        if grade == 5:
            bs.inputs['Emission Color'].default_value = (1, .42, .026, 1)
            bs.inputs['Emission Strength'].default_value = 9
    if shader == 'film':
        bs.inputs['Roughness'].default_value = .38
    if color or tex:
        tree.links.new(tex or color, bs.inputs['Base Color'])
    else:
        bs.inputs['Base Color'].default_value = (*tint, 1)
    return mat


# Orientation is chosen in Godot's coordinates, with +Y up. The camera looks
# along -Z and the geometry stays in this coordinate frame for the render.
def view(name):
    pitch, yaw, roll = 31, -22, 0
    if name in ['lamp', 'lamp_off', 'survey', 'warden', 'Candle', 'FlowerVase', 'Sack']:
        pitch, yaw = 12, -20
    if name.startswith('bag'):
        pitch, yaw = 20, -20
    if name.startswith('broom'):
        pitch, yaw, roll = -18, 9, 12
    if name in ['Spectacles', 'SheetMusic', 'key', 'IronStrap', 'Nest', 'Handwheel', 'Gear',
                'PocketBook', 'OldBook', 'Newspaper', 'BellRope', 'DeskPapers', 'Wrench']:
        pitch, yaw = 60, 26
    if name in ['pane', 'tile', 'rail', 'Lumber', 'Metal', 'Glass', 'Stone']:
        pitch, yaw = 56, -23
    if name == 'SheetMusic':
        pitch, yaw, roll = 10, 162, -14
    if name in ['SleepingMat', 'CardboardMat']:
        pitch, yaw = 54, 31
    if name == 'roll':
        roll = -28
    if name == 'robot':
        pitch, yaw = 30, 153
    if name == 'key':
        pitch, yaw = 72, -35
    rx, ry, rz = np.radians((pitch, yaw, roll))
    return np.array(Matrix.Rotation(rz, 3, 'Z') @ Matrix.Rotation(rx, 3, 'X')
                    @ Matrix.Rotation(ry, 3, 'Y'), dtype='f')


def build(name, s, points, rotation):
    mesh = bpy.data.meshes.new(name)
    if s['indices'] < 0:
        idx = np.arange(len(points), dtype='<i4')
    else:
        idx = np.frombuffer(buffer, dtype='<i4', count=int(s['length']), offset=int(s['indices']))
    # Godot orders front faces clockwise.
    idx = idx.reshape(-1, 3)[:, ::-1].flatten()
    mesh.vertices.add(len(points))
    mesh.vertices.foreach_set('co', np.asarray(points, dtype='f').flatten())
    mesh.loops.add(len(idx))
    mesh.loops.foreach_set('vertex_index', idx)
    mesh.polygons.add(len(idx) // 3)
    mesh.polygons.foreach_set('loop_start', np.arange(0, len(idx), 3, dtype='i'))
    mesh.update()
    if s['normals'] >= 0:
        normals = read(s, 'normals', 3) @ rotation.T
        mesh.polygons.foreach_set('use_smooth', np.ones(len(idx)//3, dtype=bool))
        mesh.normals_split_custom_set_from_vertices(normals)
    if s['uv'] >= 0:
        uv = read(s, 'uv', 2)[idx]
        uv[:, 1] = 1 - uv[:, 1]
        mesh.uv_layers.new().data.foreach_set('uv', uv.flatten())
    has_color = s['colors'] >= 0 and name != 'key'
    if has_color:
        colors = read(s, 'colors', 4)
        attr = mesh.color_attributes.new(name='Pigment', type='FLOAT_COLOR', domain='POINT')
        attr.data.foreach_set('color', colors.flatten())
    if s['shader'] == 'gear' and s['uv2'] >= 0:
        grades = np.clip(read(s, 'uv2', 2)[idx[::3], 0].round().astype('i'), 0, 5)
        for i in range(6):
            mesh.materials.append(material(name, s, has_color, i))
        mesh.polygons.foreach_set('material_index', grades)
    else:
        mesh.materials.append(material(name, s, has_color, 0))
    add(name, mesh)


names = sorted(models)
assert len(names) <= columns * 8
for i, name in enumerate(names):
    surfaces = models[name]
    rotation = view(name)
    points = [read(s, 'vertices', 3) @ rotation.T for s in surfaces]
    all_points = np.vstack(points)
    lo, hi = all_points.min(0), all_points.max(0)
    pivot = (lo + hi) / 2
    scale = .918 / max((hi - lo)[:2])
    center = np.array([i % columns - 4, 3.5 - i // columns, 0])
    for s, coords in zip(surfaces, points):
        build(name, s, (coords - pivot) * scale + center, rotation)

scene.render.image_settings.file_format = 'PNG' if preview else 'WEBP'
scene.render.image_settings.quality = 96
scene.render.image_settings.color_mode = 'RGBA'
scene.render.filepath = str(source / 'preview.png' if preview else dest / 'portraits.webp')
bpy.ops.render.render(write_still=True)
if not preview:
    (dest / 'portraits.json').write_text(json.dumps(names, indent=2) + '\n')
