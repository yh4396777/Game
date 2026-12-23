"""Bake a seamless relief swatch with Blender Cycles. No external source images."""
import bpy
from math import tau
from pathlib import Path

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 2
scene.cycles.bake_type = 'EMIT'
bpy.ops.mesh.primitive_plane_add()
mat = bpy.data.materials.new('Oiled hide / cracks, dye, twill')
mat.use_nodes = True
bpy.context.object.data.materials.append(mat)
nodes, links = mat.node_tree.nodes, mat.node_tree.links
nodes.clear()


def node(kind, *args):
    n = nodes.new('ShaderNode'+kind)
    for i, arg in enumerate(args):
        if isinstance(arg, (int, float)):
            n.inputs[i].default_value = arg
        else:
            links.new(arg, n.inputs[i])
    return n


def math(op, *v):
    n = node('Math', *v)
    n.operation = op
    return n.outputs[0]


# UV on a torus keeps the join continuous in both derivatives.
uv = node('SeparateXYZ', node('TexCoord').outputs['UV'])
u, v = [math('MULTIPLY', uv.outputs[i], tau) for i in (0, 1)]
xyzw = [math(op, a) for a in (u, v) for op in ('SINE', 'COSINE')]
vector = node('CombineXYZ', *xyzw[:3]).outputs[0]


def texture(kind, scale):
    tex = node(kind)
    if kind == 'TexVoronoi':
        tex.voronoi_dimensions = '4D'
        tex.feature = 'DISTANCE_TO_EDGE'
    else:
        tex.noise_dimensions = '4D'
        tex.inputs['Detail'].default_value = 4.
        tex.inputs['Roughness'].default_value = .6
    links.new(vector, tex.inputs['Vector'])
    links.new(xyzw[3], tex.inputs['W'])
    tex.inputs['Scale'].default_value = scale
    return tex.outputs[0]


grain = texture('TexVoronoi', 12.)
dye = texture('TexNoise', 1.5)
a, b = math('MULTIPLY', u, 64.), math('MULTIPLY', v, 64.)
weft = math('MULTIPLY', math('SINE', a), math('SINE', math('ADD', b, math('MULTIPLY', u, 16.))))
rgb = node('CombineXYZ', math('MULTIPLY', grain, 2.4), dye,
           math('ADD', .5, math('MULTIPLY', .48, weft)))
node('OutputMaterial', node('Emission', rgb.outputs[0]).outputs[0])
target = node('TexImage')
img = bpy.data.images.new('Field leather', 512, 512, alpha=False)
img.colorspace_settings.name = 'Non-Color'
target.image = img
nodes.active = target
bpy.ops.object.bake(type='EMIT', margin=0)
img.filepath_raw = str(Path(__file__).resolve().parents[1]/'game/art/anatomy/oiled_hide.png')
img.file_format = 'PNG'
img.save()
print(img.filepath_raw)
