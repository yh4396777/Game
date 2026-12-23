"""Render the travelling keeper from export_keeper_motion.gd in Blender 4.5.

Python 3.11 with bpy 4.5.9 and numpy 1.26.4, on a machine with a CPU.
    python tools/keeper_cycles.py --input build/keeper --out build/proof --still --portrait --movie
    python tools/keeper_cycles.py --input build/keeper --out build/clay --clay --bare --portrait --angle 65

The packed .blend always includes the entire local joint animation. The optional
movie preserves the numbered PNGs and uses ffmpeg on PATH for a looping preview.
"""
import argparse
from math import atan2, cos, radians, sin
from pathlib import Path
import json
import shutil
import subprocess
import time

import bpy
import numpy as np
from mathutils import Matrix, Vector


UP = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
ROT = np.array(UP.to_3x3(), np.float32).T
# UV2.x, shared with the game. The second component modulates wear.
MASKS = {1: "Jacket", 2: "Twill", 3: "Canvas", 4: "Leather", 5: "Metal", 6: "Hair", 7: "Print", 8: "Skin"}
HIDE = Path(__file__).resolve().parents[1]/"game/art/anatomy/oiled_hide.png"
FACE = HIDE.with_name("lei_front.png")
# Roughness, metallic, noise frequency in cycles/metre, surface relief in mm.
FINISH = {
    "Jacket": (.46, .0, 470, .30), "Twill": (.78, .0, 710, .24),
    "Canvas": (.64, .0, 540, .36), "Leather": (.43, .0, 370, .26),
    "Metal": (.34, .82, 720, .09), "Brass": (.30, .78, 410, .10),
    "Hair": (.48, .0, 1024, .17), "Skin": (.56, .0, 800, .064),
    "Eye": (.17, .0, 0, 0), "Glass": (.125, .08, 0, 0),
    "Knit": (.81, .0, 455, .42), "Felt": (.75, .0, 675, .32),
    "Jade": (.24, .05, 390, .08), "Palm": (.38, .70, 725, .17),
    "Print": (.77, .0, 520, .17),
}


def smooth(a, b, value):
    t = np.clip((value-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


def band(value, center, width):
    return 1-smooth(.1, 1, np.abs(value-center)/width)


def mix(a, b, t):
    return a+(np.asarray(b)-a)*t[:, None]


def complexion(points, tags, features):
    """Bake the keeper's pigment regions from anatomy.gdshaderinc in joint space."""
    x, y, z = points.T
    z = np.abs(z)
    skin = np.array([.64, .399, .273])+features[2]*2.3*np.array([-.15, -.129, -.086])
    hair = np.array([.077, .061, .05])+features[1]*np.array([.393, .379, .36])
    slot, shade = tags.T
    front = 1-smooth(-24, -9, x)
    eye = front*band(z, 8.6, 9.1)*band(y, 35.9, 5)
    brow = front*band(z, 8.6, 9.1)*band(y, 39.6+.20*z-.012*z*z, 2)
    lips = front*band(z, 0, 10.4)*band(y, 15.9-.036*z, 2.9)
    nose = front*band(y, 23, 1.9)*band(z, 3.2, 2.3)
    cheeks = front*band(z, 12, 9)*band(y, 27, 8)
    crease = front*band(z, 7+(20-y)*.61, 1.6)*band(y, 18, 5)
    socket = front*band(z, 10, 6)*band(y, 31+.06*z, 1.1)
    tint = skin*(.89-.30*eye-.40*nose-.14*socket-.12*crease)[:, None]
    tint += cheeks[:, None]*[.047, -.014, -.009]
    tint = mix(tint, [.41, .139, .10], lips*.85)
    tint = mix(tint, hair*.39, brow)
    stubble = (1-smooth(13, 21+z*.52, y))*smooth(2, 7, y)*(1-smooth(-6, 3, x))
    moustache = front*band(y, 20.3-.24*z, 3.1)*band(z, 0, 12)
    beard = np.maximum(stubble, moustache)*features[0]*(1-lips)
    tint = mix(tint, hair*.225, beard)
    tint *= (1-.69*front*band(z, 0, 10.1)*band(y, 15.7+.04*z, 1.))[:, None]
    tint *= (.61+.39*smooth(-7, 13, y))[:, None]
    tint[slot == 6] = [.15, .207, .223]
    tint[slot == 7] = skin*.74
    for i, color in {9: [.057, .072, .093], 10: [.55, .31, .10], 11: [.08, .34, .25],
                     12: [.15, .081, .045], 14: [.046, .061, .065]}.items():
        tint[slot == i] = color
    panel = slot == 14
    fold = np.sin(.32*z+.043*y+np.sin(.1*y)*.46)
    tint[panel] *= (.93+.11*fold-.36*shade)[panel, None]
    return tint


def eye_coordinates(points, eyes):
    """Use the two actual eyeballs. Interpolate a vector before measuring radius."""
    coord = np.zeros_like(points)
    for side in (-1, 1):
        pick = eyes & (points[:, 2]*side > 0)
        if not pick.any():
            continue
        plane = points[pick][:, [2, 1]]
        low, high = plane.min(axis=0), plane.max(axis=0)
        coord[pick, :2] = (plane-.5*(low+high))/np.maximum(.5*(high-low), 1e-6)
        coord[pick, 1] -= .036
    return coord


def iris(node, link):
    eye = node('Attribute', -1440, 300)
    eye.attribute_name = "Eye vector"
    radius = node('VectorMath', -1220, 300)
    radius.operation = 'LENGTH'
    link(eye.outputs['Vector'], radius.inputs[0])
    ring = node('ValToRGB', -950, 550)
    ring.label = "Pupil, amber iris, limbal ring, sclera"
    falloff = ring.color_ramp
    falloff.elements.remove(falloff.elements[1])
    for distance, rgb in [
        (0., (.002, .0015, .001)), (.164, (.0025, .002, .002)),
        (.196, (.069, .027, .008)), (.288, (.044, .018, .007)),
        (.408, (.023, .009, .004)), (.451, (.010, .006, .003)),
        (.483, (.009, .005, .004)), (.515, (.46, .425, .37)),
        (.705, (.40, .34, .30)), (1., (.27, .19, .16)),
    ]:
        stop = falloff.elements.new(distance) if distance else falloff.elements[0]
        stop.color = (*rgb, 1.)
    link(radius.outputs['Value'], ring.inputs['Fac'])
    # Fibres radiate out from the pupil while the white is gently shaded.
    ray = node('VectorMath', -1220, -60)
    ray.operation = 'NORMALIZE'
    link(eye.outputs['Vector'], ray.inputs[0])
    grain = node('TexNoise', -950, -55)
    grain.inputs['Scale'].default_value = 23
    grain.inputs['Detail'].default_value = 2
    link(ray.outputs[0], grain.inputs['Vector'])
    strength = node('Math', -705, -75)
    strength.operation = 'LESS_THAN'
    strength.inputs[1].default_value = .484
    link(radius.outputs['Value'], strength.inputs[0])
    fibres = node('MixRGB', -310, 366)
    fibres.blend_type = 'OVERLAY'
    link(strength.outputs[0], fibres.inputs[0])
    link(ring.outputs[0], fibres.inputs[1])
    link(grain.outputs['Fac'], fibres.inputs[2])
    return fibres.outputs[0]


def comb(salt, points, tags, unit):
    """Interpolate the authored crown and follow the tapered tube guides in Salt."""
    # Older exports have disconnected whiskers and no 26 x 112 crown.
    cap = points[(tags[:, 0] == 6) & np.isclose(tags[:, 1], .35)]
    locks = points[(tags[:, 0] == 6) & np.isclose(tags[:, 1], .5)]
    if len(cap) != 26*112 or len(locks) % (9*5):
        return
    rng = np.random.default_rng(614)
    cap = cap.reshape(26, 112, 3)
    center = np.array([-1., 39., 0.])

    def normalize(v):
        return v/np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), .00001)

    # A lock follows a great circle over the head. Sample the existing shell
    # for its height, so tips stay near the scalp instead of pointing outwards.
    count = 5700
    t = np.linspace(0., 1., 9)[None, :]
    a = rng.uniform(-np.pi, np.pi, (count, 1))
    rim = np.arccos(normalize(cap[-1]-center)[:, 1])

    def column(angle):
        return ((angle+np.pi)*(112/(2*np.pi))) % 112

    def limit(angle):
        return np.interp(column(angle), np.arange(113), np.r_[rim, rim[0]])

    theta = rng.uniform(.05, 1., (count, 1))*limit(a)
    root = np.stack([-np.sin(theta)*np.cos(a), np.cos(theta), np.sin(theta)*np.sin(a)], axis=-1)
    flow = np.stack([np.ones_like(a), -.18-.46*np.maximum(0., root[:, :, 0]),
                     .36*np.tanh(np.sin(a)*4.)-.13], axis=-1)
    tangent = normalize(flow-root*np.sum(root*flow, axis=-1, keepdims=True))
    travel = t[:, :, None]*rng.uniform(.39, .93, (count, 1, 1))
    way = root*np.cos(travel)+tangent*np.sin(travel)
    azimuth = np.arctan2(way[:, :, 2], -way[:, :, 0])
    u = column(azimuth)
    v = np.clip(25*np.arccos(np.clip(way[:, :, 1], -1., 1.))/limit(azimuth), 0., 24.99)
    j, i = u.astype(int), v.astype(int)
    k = (j+1) % 112
    near = cap[i, j]+(u-j)[:, :, None]*(cap[i, k]-cap[i, j])
    far = cap[i+1, j]+(u-j)[:, :, None]*(cap[i+1, k]-cap[i+1, j])
    paths = near+(v-i)[:, :, None]*(far-near)
    height = -.20+np.sin(np.pi*t)*rng.uniform(.55, 2.35, (count, 1))+.43*t
    paths += normalize(paths-center)*height[:, :, None]
    if len(locks):
        rings = locks.reshape(-1, 9, 5, 3)
        middle = rings.mean(axis=2, keepdims=True)
        guides = middle+(rings-middle)*1.15
        paths = np.concatenate((paths, guides.transpose(0, 2, 1, 3).reshape(-1, 9, 3)))

    radius = rng.uniform(.000049, .000105, (len(paths), 1))*(1.-.92*t**2)
    fibres(salt, "Swept strands", paths, radius, unit)


def chin(skull, points, normals, slots, unit):
    # Select the turning plane under the chin. Cheeks, jaw corners and neck
    # are deliberately outside this patch. Anchor to the actual posed mesh.
    x, y, z = points.T
    roots = np.flatnonzero((slots == 4) & (x < -22.) & (abs(z) < 9.) &
                           (y > 1.) & (y < 6.) & (normals[:, 0] < -.35) &
                           (normals[:, 1] < -.10))
    if not len(roots):
        return
    rng = np.random.default_rng(414)
    pick = rng.choice(roots, min(len(roots), 94), replace=False)
    normal = normals[pick]
    tangent = np.column_stack((-normal[:, 1], normal[:, 0], rng.normal(0., .22, len(pick))))
    t = np.linspace(0., 1., 5)[None, :, None]
    length = rng.uniform(.42, .83, (len(pick), 1, 1))
    projected = tangent[:, None, :]*length*t
    bend = (-.025+.13*np.sin(t*2.18))*normal[:, None, :]
    paths = points[pick, None, :]+projected+bend
    radius = rng.uniform(.000033, .000054, (len(pick), 1))*(1.-.93*t[0, :, 0]**2)
    fibres(skull, "Chin | soft edge", paths, radius, unit)


def fibres(parent, name, paths, radius, unit):
    hair = bpy.data.hair_curves.new(name)
    hair.add_curves([paths.shape[1]]*len(paths))
    hair.attributes["position"].data.foreach_set("vector", ((paths @ ROT)*unit).astype('f4').ravel())
    hair.attributes.new("radius", 'FLOAT', 'POINT').data.foreach_set("value", radius.astype('f4').ravel())
    groom = bpy.data.objects.new(name, hair)
    parent.users_collection[0].objects.link(groom)
    groom.parent = parent
    if "Charcoal and silver" in bpy.data.materials:
        hair.materials.append(bpy.data.materials["Charcoal and silver"])
        return
    mat = bpy.data.materials.new("Charcoal and silver")
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.remove(tree.nodes.get('Principled BSDF'))
    strand = tree.nodes.new("ShaderNodeBsdfHairPrincipled")
    strand.location = (-240, 260)
    strand.inputs['Roughness'].default_value = .48
    random = tree.nodes.new("ShaderNodeHairInfo")
    random.location = (-800, 260)
    ramp = tree.nodes.new("ShaderNodeValToRGB")
    ramp.location = (-570, 260)
    ramp.color_ramp.elements[0].color = (.009, .008, .006, 1.)
    ramp.color_ramp.elements[1].color = (.106, .108, .114, 1.)
    ramp.color_ramp.elements.new(.84).color = (.031, .027, .024, 1.)
    tree.links.new(random.outputs["Random"], ramp.inputs[0])
    tree.links.new(ramp.outputs[0], strand.inputs["Color"])
    tree.links.new(strand.outputs[0], tree.nodes.get("Material Output").inputs[0])
    hair.materials.append(mat)


def fingers(points, normals, tags, grip):
    side = 1. if tags[0, 0] == 6 else -1.
    hold = grip[0 if side > 0 else 1]
    thumb = smooth(.22, .9, tags[:, 1])
    wrist = smooth(8, 24, -points[:, 1])
    for pivot, amount in [((-31, -5*side), 1.57*smooth(27, 35, -points[:, 1])),
                          ((-22, -3*side), .66*wrist)]:
        angle = side*hold*(1-thumb)*amount
        co, si = np.cos(angle), np.sin(angle)
        for data, center in [(points, pivot), (normals, (0, 0))]:
            a, b = (data[:, 1:]-center).T
            data[:, 1] = co*a-si*b+center[0]
            data[:, 2] = si*a+co*b+center[1]
    points += np.outer(thumb*wrist*hold, [7., 7.5, -9.*side])


def region(name, slot, mask):
    if name == "Auricle":
        return "Skin"
    if name == "Glasses":
        return "Metal" if slot < 0 else "Glass"
    if name == "Copper":
        return "Brass"
    if mask in MASKS:
        return MASKS[mask]
    if slot > 3.5:
        return {4: "Skin", 5: "Eye", 6: "Palm", 7: "Skin", 8: "Hair", 9: "Felt",
                10: "Brass", 11: "Jade", 12: "Knit", 14: "Knit"}.get(round(slot), "Knit")
    if slot < 0:
        return "Leather" if name.startswith("CanvasPack") else "Metal"
    if name.startswith(("Boot", "Waistband", "Satchel")):
        return "Leather"
    if name.startswith(("Leg", "Thigh")):
        return "Twill"
    if name.startswith("CanvasPack"):
        return "Canvas"
    return "Jacket"


class Materials:
    def __init__(self):
        self.cache = {}

    def clay(self):
        if "Clay" not in self.cache:
            mat = bpy.data.materials.new("Clay")
            mat.use_nodes = True
            bsdf = mat.node_tree.nodes.get('Principled BSDF')
            bsdf.inputs["Base Color"].default_value = (.39, .39, .39, 1.)
            bsdf.inputs["Roughness"].default_value = .61
            bsdf.inputs["Specular IOR Level"].default_value = .24
            self.cache["Clay"] = mat
        return self.cache["Clay"]

    def get(self, kind, path):
        if (kind, path) in self.cache:
            return self.cache[kind, path]
        label = f"{kind} / {Path(path).stem if path else 'pigment'}"
        mat = bpy.data.materials.new(label)
        self.cache[kind, path] = mat
        mat.use_nodes = True
        tree = mat.node_tree
        tree.nodes.clear()
        link = tree.links.new

        def node(code, x, y):
            result = tree.nodes.new('ShaderNode'+code)
            result.location = x, y
            return result

        out = node('OutputMaterial', 410, 140)
        bsdf = node('BsdfPrincipled', 65, 140)
        rough, metal, freq, relief = FINISH[kind]
        bsdf.inputs['Metallic'].default_value = metal
        bsdf.inputs['Roughness'].default_value = rough
        bsdf.inputs['Specular IOR Level'].default_value = .35
        if kind in {"Felt", "Twill", "Canvas", "Knit", "Hair"}:
            bsdf.inputs['Sheen Weight'].default_value = .07
        if kind in {"Jacket", "Leather"}:
            bsdf.inputs['Coat Weight'].default_value = .10
            bsdf.inputs['Coat Roughness'].default_value = .37
        if kind == "Glass":
            bsdf.inputs['Coat Weight'].default_value = .26
            bsdf.inputs['Coat Roughness'].default_value = .091
            bsdf.inputs['Specular IOR Level'].default_value = .48
        elif kind == "Hair":
            bsdf.inputs['Anisotropic'].default_value = .46
            bsdf.inputs['Sheen Weight'].default_value = .035
        elif kind == "Skin":
            bsdf.inputs['Specular IOR Level'].default_value = .255
            bsdf.inputs['Subsurface Weight'].default_value = .13
            bsdf.inputs['Subsurface Scale'].default_value = .002
            bsdf.inputs['Subsurface Radius'].default_value = (1., .44, .24)
        elif kind == "Eye":
            bsdf.inputs['Coat Weight'].default_value = .55
            bsdf.inputs['Coat Roughness'].default_value = .059
            bsdf.inputs['IOR'].default_value = 1.376
        link(bsdf.outputs[0], out.inputs['Surface'])
        pigment = node('VertexColor', -780, 390)
        pigment.layer_name = "Pigment"
        color = pigment.outputs['Color']
        if kind == "Glass":
            bsdf.inputs['Base Color'].default_value = (.023, .010, .004, 1.)
        elif kind == "Eye":
            color = iris(node, link)
        elif path:
            tex = node('TexImage', -790, 110)
            tex.image = bpy.data.images.load(str(Path(path).resolve()), check_existing=True)
            tex.extension = 'EXTEND'
            tex.interpolation = 'Linear'
            if kind == "Skin":
                # Fade out the frontal projection on the underside of the jaw.
                # Alpha is the original per-vertex projection weight, not opacity.
                amount = node('VertexColor', -790, 635)
                amount.layer_name = "Godot COLOR"
                coords = node('TexCoord', -1630, 670)
                grain = node('TexNoise', -1410, 670)
                grain.inputs['Scale'].default_value = 81.
                grain.inputs['Detail'].default_value = 3.5
                link(coords.outputs['Object'], grain.inputs['Vector'])
                neck = node('MixRGB', -1060, 670)
                neck.label = "Underside of jaw"
                neck.inputs[1].default_value = (.237, .088, .054, 1.)
                neck.inputs[2].default_value = (.403, .185, .107, 1.)
                link(grain.outputs['Fac'], neck.inputs[0])
                blend = node('MixRGB', -345, 390)
                blend.label = "Throat to face"
                link(neck.outputs[0], blend.inputs[1])
                link(amount.outputs['Alpha'], blend.inputs[0])
                link(tex.outputs['Color'], blend.inputs[2])
                color = blend.outputs[0]
            else:
                multiply = node('MixRGB', -345, 390)
                multiply.blend_type = 'MULTIPLY'
                multiply.inputs[0].default_value = 1.
                link(color, multiply.inputs[1])
                link(tex.outputs['Color'], multiply.inputs[2])
                color = multiply.outputs[0]
        if relief:
            coords = node('TexCoord', -1060, -295)
            noise = node('TexNoise', -817, -295)
            noise.inputs['Scale'].default_value = freq
            noise.inputs['Detail'].default_value = 2.6
            noise.inputs['Roughness'].default_value = .65
            coord = coords.outputs['Object']
            if kind == "Hair":
                stretch = node('VectorMath', -1050, -610)
                stretch.operation = 'MULTIPLY'
                stretch.inputs[1].default_value = (.66, 1.85, .21)
                link(coord, stretch.inputs[0])
                coord = stretch.outputs[0]
                silk = node('MixRGB', -345, 390)
                silk.blend_type = 'OVERLAY'
                silk.inputs[0].default_value = .83
                link(color, silk.inputs[1])
                link(noise.outputs['Fac'], silk.inputs[2])
                color = silk.outputs[0]
            link(coord, noise.inputs['Vector'])
            bump = node('Bump', -250, -275)
            bump.inputs['Distance'].default_value = relief*.001
            bump.inputs['Strength'].default_value = .46
            relief_source = noise.outputs['Fac']
            # Local projection keeps the weave attached to the moving limb.
            # The baked swatch stores leather pores, oil and twill separately.
            if kind in {"Jacket", "Leather", "Twill", "Canvas", "Knit", "Print"} and HIDE.exists():
                scale = node('VectorMath', -1600, -170)
                scale.operation = 'SCALE'
                scale.inputs['Scale'].default_value = 5.8 if kind == "Knit" else 7.4
                link(coords.outputs['Object'], scale.inputs[0])
                detail = node('TexImage', -1370, 355)
                detail.image = bpy.data.images.load(str(HIDE), check_existing=True)
                detail.image.colorspace_settings.name = 'Non-Color'
                detail.projection, detail.projection_blend = 'BOX', .28
                link(scale.outputs[0], detail.inputs['Vector'])
                channels = node('SeparateColor', -1070, 280)
                link(detail.outputs[0], channels.inputs[0])
                relief_source = channels.outputs[0 if kind in {"Jacket", "Leather"} else 2]
                dye = node('Math', -765, 657)
                dye.operation = 'MULTIPLY_ADD'
                dye.inputs[1].default_value = .70
                dye.inputs[2].default_value = .65
                link(channels.outputs[1], dye.inputs[0])
                oil = node('MixRGB', -125, 665)
                oil.blend_type = 'MULTIPLY'
                oil.inputs[0].default_value = 1.
                link(color, oil.inputs[1])
                link(dye.outputs[0], oil.inputs[2])
                color = oil.outputs[0]
            link(relief_source, bump.inputs['Height'])
            link(bump.outputs[0], bsdf.inputs['Normal'])
            wear = node('Attribute', -760, -710)
            wear.attribute_name = "Wear"
            micro = node('Math', -535, -490)
            micro.operation = 'MULTIPLY_ADD'
            micro.inputs[1].default_value = .20
            micro.inputs[2].default_value = rough
            link(noise.outputs['Fac'], micro.inputs[0])
            variation = node('Math', -269, -555)
            variation.operation = 'MULTIPLY_ADD'
            variation.inputs[1].default_value = -.20
            link(wear.outputs['Fac'], variation.inputs[0])
            link(micro.outputs[0], variation.inputs[2])
            link(variation.outputs[0], bsdf.inputs['Roughness'])
        if kind != "Glass":
            link(color, bsdf.inputs['Base Color'])
        if kind == "Print":
            link(color, bsdf.inputs['Emission Color'])
            bsdf.inputs['Emission Strength'].default_value = .115
        return mat


def curve_loop(item):
    if not item.animation_data:
        return
    for curve in item.animation_data.action.fcurves:
        for key in curve.keyframe_points:
            key.interpolation = 'LINEAR'


def animate(obj, matrices):
    obj.rotation_mode = 'QUATERNION'
    last = None
    for frame, matrix in enumerate(matrices, 1):
        loc, q, size = matrix.decompose()
        if last and last.dot(q) < 0:
            q.negate()
        obj.location, obj.rotation_quaternion, obj.scale = loc, q, size
        last = q
        if len(matrices) > 1:
            for key in ('location', 'rotation_quaternion', 'scale'):
                obj.keyframe_insert(data_path=key, frame=frame)
    curve_loop(obj)


class Keeper:
    def __init__(self, folder, strands, clay):
        data = json.loads((folder/'standing.json').read_text(encoding='utf-8'))
        self.data = data
        self.person = data["actors"][0]
        self.nodes = self.person["nodes"]
        self.frames = data["frames"]
        self.geometry = (folder/'standing.bin').read_bytes()
        self.colors = (folder/'colors.bin').read_bytes()
        self.masks = (folder/'uv2.bin').read_bytes() if "uv2" in data else None
        self.materials = Materials()
        self.clay = clay
        self.strands = strands and not clay

    def surface(self, row, obj):
        mesh, name, index = obj.data, row["name"], row["mesh"]
        offset, nv, ni = self.data["meshes"][index]
        source = np.frombuffer(self.geometry, '<f4', nv*8, offset)
        p = source[:nv*3].reshape(-1, 3).copy()
        normals = source[nv*3:nv*6].reshape(-1, 3).copy()
        uv = source[nv*6:].reshape(-1, 2)
        tri = np.frombuffer(self.geometry, '<i4', ni, offset+nv*32).reshape(-1, 3).copy()
        colors = np.frombuffer(self.colors, '<f4', nv*4, self.data["colors"][index]).reshape(-1, 4)
        tags = np.zeros((nv, 2), 'f4') if self.masks is None else np.frombuffer(
            self.masks, '<f4', nv*2, self.data["uv2"][index]).reshape(-1, 2)
        if name == "Palm":
            fingers(p, normals, uv, self.person["grip"])
        if name == "Salt" and self.strands:
            comb(obj, p, tags, self.data["unit"])
        a, b, c = p[tri].transpose(1, 0, 2)
        flip = np.sum(np.cross(b-a, c-a)*normals[tri[:, 0]], axis=1) < 0
        tri[flip] = tri[flip, ::-1]
        verts = (p @ ROT)*self.data["unit"]
        mesh.from_pydata(verts.tolist(), [], tri.tolist())
        mesh.polygons.foreach_set("use_smooth", np.ones(len(tri), dtype=bool))
        mesh.update()
        mesh.normals_split_custom_set_from_vertices((normals @ ROT).tolist())
        loops = tri.ravel()
        # Skull reserves UV for anatomical slots and UV2 for the face atlas.
        # For every other mesh UV2 still holds material and wear information.
        has_face = name == "Skull" and tags[uv[:, 0] == 4].any()
        if has_face and self.strands:
            chin(obj, p, normals, uv[:, 0], self.data["unit"])
        atlas = (tags if has_face else uv).copy()
        atlas[:, 1] = 1.-atlas[:, 1]
        for key, values in [("Atlas", atlas), ("Godot UV", uv), ("Godot UV2", tags)]:
            layer = mesh.uv_layers.new(name=key)
            layer.data.foreach_set("uv", values[loops].ravel())
        mesh.uv_layers["Atlas"].active_render = True
        mask = np.zeros(nv, int) if name == "Skull" else np.rint(tags[:, 0]).astype(int)
        wear = np.where(mask, np.clip(tags[:, 1], 0, 1), .5).astype('f4')
        mesh.attributes.new("Wear", 'FLOAT', 'POINT').data.foreach_set("value", wear)
        pigment = colors.copy()
        anatomy = uv[:, 0] > 3.5
        handpaint = anatomy & ~np.isin(uv[:, 0], [5, 8])
        if has_face:
            handpaint &= uv[:, 0] != 4
        if handpaint.any():
            pigment[handpaint, :3] *= complexion(p[handpaint], uv[handpaint], self.person["features"])
        eyes = uv[:, 0] == 5
        if eyes.any():
            iris_uv = eye_coordinates(p, eyes)
            mesh.attributes.new("Eye vector", 'FLOAT_VECTOR', 'POINT').data.foreach_set("vector", iris_uv.ravel())
        hair = uv[:, 0] == 8
        if hair.any():
            tuft = np.clip(uv[hair, 1], 0., 1.)
            pigment[hair, :3] = np.array([.022, .020, .018])*(.7+.85*tuft[:, None])
        pigment[:, :3] *= (.84+.32*wear[:, None])
        if name == "Auricle":
            # Keep the author's shaded folds, bringing the rim near the jaw tone.
            pigment[:, :3] *= (.81, .83, .84)
        pigment[(uv[:, 0] < 0) & (mask == 7), :3] *= 1.15
        pigment[:, 3] = 1.
        for key, values in [("Godot COLOR", colors), ("Pigment", pigment)]:
            layer = mesh.color_attributes.new(name=key, type='FLOAT_COLOR', domain='POINT')
            layer.data.foreach_set("color", values.ravel())
        if self.clay:
            mesh.materials.append(self.materials.clay())
        else:
            slots, faces = {}, []
            for i in tri[:, 0]:
                u = uv[i, 0]
                kind = region(name, u, mask[i])
                texture = row["texture"] if 0 <= u <= 3.5 else ""
                if has_face and kind == "Skin":
                    texture = str(FACE)
                if (kind, texture) not in slots:
                    slots[kind, texture] = len(mesh.materials)
                    mesh.materials.append(self.materials.get(kind, texture))
                faces.append(slots[kind, texture])
            mesh.polygons.foreach_set("material_index", np.asarray(faces, dtype='i4'))
        # Only finish receives the animated hem parameter in keeper_3d.gd.
        hem = smooth(.65, 1., colors[:, 3])*(~anatomy)
        if row["material"] == "finish" and hem.any() and len(self.frames) > 1:
            obj.shape_key_add(name="Basis")
            shift = obj.shape_key_add(name="Hem")
            delta = np.column_stack((-hem*p[:, 2]*.23, np.zeros(nv), hem*2.3))
            shift.data.foreach_set("co", (verts+(delta @ ROT)*self.data["unit"]).astype('f4').ravel())
            shift.slider_min = -1.
            for frame, value in enumerate(self.data["step_phase"], 1):
                shift.value = value
                shift.keyframe_insert(data_path="value", frame=frame)
            curve_loop(mesh.shape_keys)
        return verts

    def build(self, scene, bare):
        cast = collection(scene, "Keeper | travelling gear")
        objects, absolute = [], []
        floor, high = float("inf"), -float("inf")
        for i, row in enumerate(self.nodes):
            name, parent = row["name"], row["parent"]
            mesh = bpy.data.meshes.new(name) if "mesh" in row else None
            obj = bpy.data.objects.new(name, mesh)
            cast.objects.link(obj)
            obj["source_node"] = name
            if parent >= 0:
                obj.parent = objects[parent]
            if bare and (name in {"Glasses", "Copper"} or (obj.parent and obj.parent.hide_viewport)):
                obj.hide_render = obj.hide_viewport = True
            local = [UP @ Matrix(frame[i]) @ UP.transposed() for frame in self.frames]
            animate(obj, local)
            objects.append(obj)
            world = local if parent < 0 else [a @ b for a, b in zip(absolute[parent], local)]
            absolute.append(world)
            if mesh is None:
                obj.empty_display_size = .021
                obj.hide_render = True
                continue
            obj["source_material"] = row["material"]
            vertices = self.surface(row, obj)
            for matrix in world:
                z = np.array(matrix[2])
                levels = vertices @ z[:3]+z[3]
                floor, high = min(floor, levels.min()), max(high, levels.max())
        if not 1.4 < high-floor < 2.30:
            raise ValueError(f"Unexpected silhouette height {high-floor:.3f} metres")
        objects[0]["stride_m"] = self.person["stride_m"]
        return floor, high


def collection(scene, name):
    group = bpy.data.collections.new(name)
    scene.collection.children.link(group)
    return group


def studio(scene, floor, high, clay):
    stage = collection(scene, "Studio | fog blue")

    def aim(obj, pos, target):
        stage.objects.link(obj)
        obj.location = pos
        obj.rotation_euler = (Vector(target)-Vector(pos)).to_track_quat('-Z', 'Y').to_euler()
        return obj

    def camera(name, pos, target, span):
        cam = bpy.data.cameras.new(name)
        cam.type = 'ORTHO'
        cam.ortho_scale = span
        return aim(bpy.data.objects.new(name, cam), pos, target)

    def light(name, pos, target, color, watts, width, height):
        lamp = bpy.data.lights.new(name, 'AREA')
        lamp.shape = 'RECTANGLE'
        lamp.size, lamp.size_y = width, height
        lamp.color, lamp.energy = color, watts
        return aim(bpy.data.objects.new(name, lamp), pos, target)

    # A continuous sweep behind the floor, with real shadow and light falloff.
    wall = [(-9, 0), (1.4, 0)]
    for i in range(1, 17):
        angle = radians(i*90/16)
        wall.append((1.4+1.6*sin(angle), 1.6*(1.-cos(angle))))
    wall.append((3., 7.))
    vertices = [(.55*d+.835*w, .835*d-.55*w, floor+z) for d, z in wall for w in (-8., 8.)]
    sweep = bpy.data.meshes.new("Cyclorama")
    sweep.from_pydata(vertices, [], [(i, i+1, i+3, i+2) for i in range(0, len(vertices)-2, 2)])
    for face in sweep.polygons:
        face.use_smooth = True
    sweep.update()
    mat = bpy.data.materials.new("Graphite" if clay else "Deep petrol")
    mat.use_nodes = True
    surface = mat.node_tree.nodes.get('Principled BSDF')
    surface.inputs['Base Color'].default_value = (.015, .015, .015, 1.) if clay else (.006, .014, .018, 1.)
    surface.inputs['Roughness'].default_value = .86
    surface.inputs['Specular IOR Level'].default_value = .10
    sweep.materials.append(mat)
    stage.objects.link(bpy.data.objects.new("Cyclorama", sweep))
    scene.world = bpy.data.worlds.new("Night fill")
    if clay:
        scene.world.color = (.034, .034, .034)
        white = (1., 1., 1.)
        light("Clay | rake", (-2.23, .53, 2.75), (0, 0, 1.28), white, 142, .33, 1.8)
        light("Clay | fill", (-.28, -2.3, 1.85), (0, 0, .94), white, 24, 2.1, 2.4)
        light("Clay | contour", (1.62, .32, 2.26), (0, 0, 1.2), white, 72, .23, 1.6)
        light("Cove | mist", (.90, 1.49, 1.18), (1.38, 2.61, 1.55), white, 24, 1., 1.)
    else:
        scene.world.color = (.029, .042, .061)
        light("Softbox | pearl", (-2.45, -.50, 3.1), (0, 0, 1.16), (1., .807, .638), 169, 1.65, 2.2)
        light("Cloth | return", (-1.51, -.5, .88), (0, 0, 1.62), (1., .86, .77), 11, 1.62, .98)
        light("Bounce | sky", (.40, -2.6, 1.75), (0, 0, 1.1), (.62, .81, 1.), 44, 1.5, 2.2)
        light("Edge | sea glass", (1.46, .71, 2.29), (0, 0, 1.2), (.30, .86, 1.), 95, .48, 1.7)
        light("Hair | brass", (-.32, .98, 2.9), (0, 0, 1.49), (1., .70, .48), 29, .68, 1.12)
        light("Cove | mist", (.90, 1.49, 1.18), (1.38, 2.61, 1.55), (.58, .88, 1.), 47, .97, .9)
        # Narrow studio cards leave a moving reflection in the smoke lenses.
        light("Window | near", (-2.06, -.81, 1.79), (-.1, 0, 1.52), (.68, .85, 1.), 1.1, .17, .84)
        light("Window | far", (-1.66, 1.39, 1.64), (-.1, 0, 1.52), (1., .84, .62), .65, .13, .68)
    center = (floor+high)*.5-.024
    full = camera("Full length", (-3.1, -5.4, 1.35), (0., 0., center), (high-floor)*1.18)
    portrait = camera("Portrait", (-4.8, -4.5, 1.72), (-.038, 0., high-.30), .737)
    camera("Front", (-5.7, -1.76, 1.22), (0., 0., center), (high-floor)*1.18)
    camera("Profile", (1.76, -5.7, 1.22), (0., 0., center), (high-floor)*1.18)
    return full, portrait


def angle_view(scene, full, close, degrees):
    # Use the selected frame's actual head axes, including the slight nod.
    # Hold the rig still during playback so the walking bob remains visible.
    skull = scene.objects["Skull"].matrix_world
    angle = radians(degrees)
    axis = skull.to_quaternion() @ Vector((-cos(angle), -sin(angle), 0.))
    target = skull.translation+Vector((0., 0., .061))
    center = Vector((0., 0., .86))
    for cam, focus in [(full, center), (close, target)]:
        cam.location = focus+axis*6.
        cam.rotation_euler = (-axis).to_track_quat('-Z', 'Y').to_euler()
    close.data.ortho_scale = .506
    # Keep the sweep behind the subject even at profile and reverse angles.
    turn = Matrix.Rotation(atan2(-axis.y, -axis.x)-atan2(.835, .55), 4, 'Z')
    for item in scene.objects:
        if item.name in ("Cyclorama", "Cove | mist") or item.name.startswith("Clay |"):
            item.matrix_world = turn @ item.matrix_world
    scene["face_angle_degrees"] = degrees


def build(args):
    source = Keeper(args.input, not args.no_strands, args.clay)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = 'METRIC'
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = args.samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 2
    scene.render.threads_mode = 'FIXED'
    scene.render.threads = args.threads
    scene.render.fps = source.data["fps"]
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGB'
    scene.render.resolution_percentage = 100
    scene.render.resolution_x = round(args.size*.4)*2
    scene.render.resolution_y = args.size
    scene.frame_start, scene.frame_end = 1, len(source.frames)
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.look = 'AgX - Medium High Contrast'
    scene["source"] = "Godot / keeper_3d.gd"
    scene["pose"] = "walk" if len(source.frames) > 1 else "idle"
    full, close = studio(scene, *source.build(scene, args.bare), args.clay)
    scene.camera = full
    scene.frame_set(min(args.frame, scene.frame_end))
    if args.angle is not None:
        angle_view(scene, full, close, args.angle)
    scene.render.filepath = "//frames/walk-"
    for image in bpy.data.images:
        if image.source == 'FILE' and not image.packed_file:
            image.pack()
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == 'VIEW_3D':
                view = area.spaces.active
                view.region_3d.view_perspective = 'CAMERA'
                view.overlay.show_overlays = False
                view.shading.type = 'MATERIAL'
    bpy.context.view_layer.update()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(args.out/'keeper.blend'), compress=True, relative_remap=False)
    return scene, full, close


def render(args, scene, full, close):
    def still(cam, filename):
        scene.camera = cam
        scene.render.filepath = str(args.out/filename)
        started = time.monotonic()
        bpy.ops.render.render(write_still=True)
        print(f"{filename} in {time.monotonic()-started:.2f}s", flush=True)

    if args.still and not args.movie:
        still(full, "keeper.png")
    if args.portrait:
        still(close, "portrait.png")
    if not args.movie:
        return
    dst = args.out/'frames'
    dst.mkdir(exist_ok=True)
    for frame in range(1, scene.frame_end+1):
        scene.frame_set(frame)
        still(full, f"frames/walk-{frame:04d}.png")
    if args.still:
        pick = min(args.frame, scene.frame_end)
        shutil.copyfile(dst/f"walk-{pick:04d}.png", args.out/'keeper.png')
    exe = shutil.which("ffmpeg")
    if not exe or scene.frame_end == 1:
        print("Wrote PNG sequence only.")
        return
    subprocess.run([exe, "-hide_banner", "-loglevel", "error", "-y",
                    "-framerate", str(scene.render.fps), "-start_number", "1",
                    "-i", str(dst/"walk-%04d.png"), "-vf",
                    f"loop=loop=2:size={scene.frame_end}:start=0,format=yuv420p",
                    "-frames:v", str(scene.frame_end*3), "-c:v", "libx264", "-crf", "16",
                    "-movflags", "+faststart", str(args.out/"walk.mp4")], check=True)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--input", required=True, type=Path)
    cli.add_argument("--out", required=True, type=Path)
    cli.add_argument("--still", action="store_true", help="Full length keeper.png")
    cli.add_argument("--portrait", action="store_true", help="Close-up portrait.png")
    cli.add_argument("--bare", action="store_true", help="Hide spectacles and their fittings")
    cli.add_argument("--clay", action="store_true", help="Untinted geometry and original normals under grazing light")
    cli.add_argument("--no-strands", action="store_true", help="Use only the original in-game hair geometry")
    cli.add_argument("--angle", type=float, help="Angle to the face at --frame, 0 front, 90 profile")
    cli.add_argument("--movie", action="store_true", help="PNG sequence and three-loop MP4")
    cli.add_argument("--frame", type=int, default=1, help="One-based still frame")
    cli.add_argument("--size", type=int, default=1080, help="Even output height, width is 4:5")
    cli.add_argument("--samples", type=int, default=24)
    cli.add_argument("--threads", type=int, default=6)
    args = cli.parse_args()
    if args.size < 64 or args.size%2 or min(args.samples, args.frame, args.threads) < 1:
        cli.error("Use a positive frame, thread and sample count and an even height >= 64.")
    args.out = args.out.resolve()
    if args.out == args.input.resolve():
        cli.error("Keep exports and render outputs in separate directories.")
    args.out.mkdir(parents=True, exist_ok=True)
    render(args, *build(args))


if __name__ == "__main__":
    main()
