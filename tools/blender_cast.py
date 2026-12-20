"""Build editable standing studies of the visible in-game cast, in metres.

Run tools/export_cast.gd first, then Python 3.11 + bpy 4.5.9 + numpy 1.26.4.
Use --render for a Cycles proof and --check to reject palm intersections. This is a static inspection scene with the
game's joint hierarchy and surfaces, coloured studio clays and no source
dependencies. It is not an animated rig or a replacement for the game shaders.
"""
from pathlib import Path
from math import sin, radians
import sys
import json

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

OUT = Path(__file__).resolve().parents[1] / "build" / "anatomy"
CAST = json.loads((OUT / "standing.json").read_text(encoding="utf-8"))
UNIT = CAST["unit"]
BUF = (OUT / "standing.bin").read_bytes()
# Godot Y-up, right-handed to Blender Z-up, right-handed.
UP = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
ROT = np.array(UP.to_3x3(), np.float32).T
PITCH = radians(13.)
SPACING = 2.13/sin(PITCH)
COATS = ((.25, .104, .047), (.062, .075, .108), (.203, .043, .047),
         (.09, .082, .076), (.09, .143, .110), (.31, .229, .153),
         (.063, .085, .135), (.075, .135, .148), (.149, .119, .095))

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.unit_settings.length_unit = 'METERS'
scene["source"] = "Godot / keeper_3d.gd / idle"
scene["scope"] = "Visible geometry and joint hierarchies. Studio materials. No game shaders or animation clips."
scene["count"] = len(CAST["actors"])


def smooth(a, b, value):
    t = np.clip((value-a)/(b-a), 0, 1)
    return t*t*(3.-2.*t)


def bend(p, normal, tags, grip):
    """The two static joint flexions used in anatomy.gdshaderinc at rest."""
    side = 1. if tags[0, 0] == 6 else -1.
    hold = grip[0 if side > 0 else 1]
    thumb = smooth(.22, .9, tags[:, 1])
    wrist = smooth(8, 24, -p[:, 1])
    angle = side*hold*(1.-thumb)
    for pivot, phase in [((-31, -5*side), 1.57*smooth(27, 35, -p[:, 1])),
                         ((-22, -3*side), .66*wrist)]:
        a = np.cos(angle*phase)
        b = np.sin(angle*phase)
        for data, center in [(p, pivot), (normal, (0, 0))]:
            y, z = (data[:, 1:]-center).T
            data[:, 1] = a*y-b*z+center[0]
            data[:, 2] = b*y+a*z+center[1]
    p += np.outer(thumb*wrist*hold, [7., 7.5, -9.*side])


def form(index, actor):
    offset, nv, ni = CAST["meshes"][index]
    a = np.frombuffer(BUF, dtype="<f4", count=nv*8, offset=offset)
    v = a[:nv*3].reshape(-1, 3).copy()
    n = a[nv*3:nv*6].reshape(-1, 3).copy()
    uv = a[nv*6:].reshape(-1, 2)
    tri = np.frombuffer(BUF, dtype="<i4", count=ni, offset=offset+nv*32).reshape(-1, 3).copy()
    if uv[0, 0] in (6, 7):
        bend(v, n, uv, actor["grip"])
    _, strength, fit = actor["tailoring"]
    if strength and fit and 2. <= uv[0, 0] < 3.5:
        ease = (1.-smooth(.56, 1., uv[:, 1]))*fit
        v[:, 0] *= 1.+ease
        v[:, 2] *= 1.+ease*.5*(1.-smooth(37., 63., np.abs(v[:, 2])))
    # The runtime shader is double-sided. Align winding with exported
    # normals so inspected solids also shade correctly in Blender.
    x, y, z = v[tri].transpose(1, 0, 2)
    flip = np.sum(np.cross(y-x, z-x)*n[tri[:, 0]], axis=1) < 0.
    tri[flip] = tri[flip, ::-1]
    return (v @ ROT)*UNIT, n @ ROT, uv, tri


def dye(label, rgb):
    mat = bpy.data.materials.get(label)
    if mat is None:
        mat = bpy.data.materials.new(label)
        mat.diffuse_color = (*rgb, 1.)
        mat.roughness = .79
        mat.metallic = .5 if label == "Brass" else .0
    return mat


def finish(mesh, actor, name, uv, tri):
    key = actor["id"]
    coat = COATS[int(actor["tailoring"][0])] if key != "vic" else (.255, .045, .028)
    skin = np.array((.47, .258, .154))*(1.-1.3*actor['features'][2])
    hair = np.array((.024, .017, .014))+actor["features"][1]*np.array((.27, .25, .22))
    wool = ("Coat "+key, coat)
    if name == "Glasses":
        # The keeper's removable lenses are a real disc and a thin rim.
        # Keep the lens clear rather than filling it with the frame metal.
        lens = dye("Lens", (.61, .69, .72))
        lens.use_nodes = True
        lens.node_tree.nodes.get("Principled BSDF").inputs["Alpha"].default_value = .17
        mesh.materials.append(lens)
        mesh.materials.append(dye("Frame", (.079, .063, .041)))
        mesh.polygons.foreach_set("material_index", (uv[tri[:, 0], 0] < 0.).astype(np.int32))
        return
    if name == "Skull":
        slots = uv[tri[:, 0], 0].astype(int)
        palette = {4: ("Skin "+key, skin), 5: ("Eyes", (.034, .022, .018)),
                   8: ("Hair "+key, hair), 9: ("Felt", (.029, .041, .062)),
                   10: ("Brass", (.47, .29, .094)), 11: ("Jade", (.043, .31, .227)),
                   12: ("Wool", (.119, .08, .039))}
        values, mi = np.unique(slots, return_inverse=True)
        for i in values:
            mesh.materials.append(dye(*palette[i]))
        mesh.polygons.foreach_set("material_index", mi.astype(np.int32))
        return
    if name == "Palm":
        swatch = ("Patina", (.086, .117, .123)) if key == "vic" and uv[0, 0] == 6 else ("Skin "+key, skin)
    elif name.startswith(("Leg", "Thigh")):
        swatch = ("Twill", (.086, .076, .061))
    elif name.startswith(("Boot", "Waistband")):
        swatch = ("Leather", (.047, .036, .029))
    elif name.startswith(("Basket", "Satchel")):
        swatch = ("Hide", (.207, .107, .04))
    elif name == "Spine.surface4":
        swatch = ("Shirt", (.038, .049, .056))
    elif name == "Layers":
        swatch = ("Collar "+key, np.array(coat)*1.24)
    elif uv[0, 0] < 0.:
        swatch = ("Brass", (.47, .29, .094))
    else:
        swatch = wool
    mesh.materials.append(dye(*swatch))


def part(actor, entry, name):
    xyz, normals, uv, tri = form(entry["mesh"], actor)
    geometry = bpy.data.meshes.new(name)
    # Individual meshes even for shared game meshes. Editing one actor's
    # boot, palm or sleeve never alters another actor in the standing study.
    geometry.from_pydata(xyz.tolist(), [], tri.tolist())
    geometry.polygons.foreach_set("use_smooth", np.ones(len(tri), dtype=np.bool_))
    geometry.update()
    geometry.normals_split_custom_set_from_vertices(normals.tolist())
    atlas = geometry.uv_layers.new(name="Godot raw UV and region")
    atlas.data.foreach_set("uv", uv[tri.ravel()].astype(np.float32).ravel())
    finish(geometry, actor, entry["name"], uv, tri)
    return geometry, xyz


def assemble(index, actor):
    key = actor["id"]
    tag = f"{index+1:02d} {key}"
    collection = bpy.data.collections.new(tag)
    scene.collection.children.link(collection)
    origin = bpy.data.objects.new(tag, None)
    collection.objects.link(origin)
    origin.empty_display_size = .1
    origin["identity"] = key
    origin["stance"] = "idle"
    objects, transforms = [], []
    low, high, faces = 1e6, -1e6, 0
    for component in actor["nodes"]:
        wire = component["name"]
        # Preserve the original names in a property for quick rig lookup.
        name = tag+" / "+wire
        parent = component["parent"]
        matrix = UP @ Matrix(component["matrix"]) @ UP.transposed()
        absolute = matrix if parent < 0 else transforms[parent] @ matrix
        shapes = None
        if "mesh" in component:
            shapes, vertices = part(actor, component, name)
            row = np.array(absolute[2])
            levels = vertices @ row[:3] + row[3]
            low = min(low, levels.min())
            high = max(high, levels.max())
            faces += len(shapes.polygons)
        obj = bpy.data.objects.new(name, shapes)
        collection.objects.link(obj)
        obj["source_node"] = wire
        obj.parent = origin if parent < 0 else objects[parent]
        obj.matrix_local = matrix
        if shapes is None:
            obj.empty_display_size = .025
            obj.hide_render = True
        objects.append(obj)
        transforms.append(absolute)
    origin.location = ((index%6-2.5)*1.54, (2-index//6)*SPACING, -low)
    origin.rotation_euler.z = radians(40.)
    origin["height_including_headwear"] = float(high-low)
    origin["triangle_count"] = faces
    assert 1.4 < high-low < 2.15, (key, low, high)
    return origin


def inspection():
    """Compare saved pose geometry, including bevels and posed fingertips."""
    contacts = {}
    def collider(obj):
        return BVHTree.FromPolygons([obj.matrix_world @ v.co for v in obj.data.vertices],
                                    [p.vertices[:] for p in obj.data.polygons], all_triangles=True)
    for collection in scene.collection.children:
        if collection.name == "Studio":
            continue
        surfaces = [obj for obj in collection.objects if obj.type == "MESH"]
        names = [obj["source_node"] for obj in surfaces]
        assert names.count("Skull") == 1 and names.count("Palm") == 2
        assert all(s.data.users == 1 for s in surfaces)
        hem = [collider(obj) for obj in surfaces if obj["source_node"] in {"Hem", "Pelvis.surface2"}
               or obj["source_node"].startswith("Thigh")]
        assert len(hem) == 3
        low = min((obj.matrix_world @ v.co).z for obj in surfaces for v in obj.data.vertices)
        assert abs(low) < 1.e-5, (collection.name, low)
        for obj in surfaces:
            if obj["source_node"] != "Palm":
                continue
            hand = collider(obj)
            intersections = sum(len(hand.overlap(body)) for body in hem)
            if intersections:
                contacts[obj.name] = intersections
    print("Palm/hem or palm/thigh intersections:", contacts)
    if "--check" in sys.argv and contacts:
        raise ValueError("Check arm angle and rebake; palm crosses hem or thigh")


def studio():
    stage = bpy.data.collections.new("Studio")
    scene.collection.children.link(stage)
    floor = bpy.data.meshes.new("Floor")
    floor.from_pydata([(-40,-60,0), (40,-60,0), (40,60,0), (-40,60,0)], [], [[0,1,2,3]])
    floor.materials.append(dye("Floor", (.072, .094, .108)))
    stage.objects.link(bpy.data.objects.new("Floor", floor))
    cam = bpy.data.cameras.new("Inspection")
    cam.type = "ORTHO"
    cam.ortho_scale = 11.2
    camera = bpy.data.objects.new("Studio camera", cam)
    stage.objects.link(camera)
    target = Vector((0, 0, .90))
    camera.location = (0, -52., .9+52.*np.tan(PITCH))
    camera.rotation_euler = (target-camera.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = camera
    for name, aim, tint, energy in [
            ("Window", (-.45, -.7, .8), (1., .87, .72), 2.6),
            ("Edge", (.85, .55, .6), (.64, .82, 1.), 2.1)]:
        lamp = bpy.data.lights.new(name, "SUN")
        lamp.energy, lamp.color, lamp.angle = energy, tint, .39
        obj = bpy.data.objects.new(name, lamp)
        obj.rotation_euler = Vector(aim).to_track_quat("Z", "Y").to_euler()
        stage.objects.link(obj)
    scene.world = bpy.data.worlds.new("Ambient")
    scene.world.color = (.29, .32, .36)
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 5
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 1
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 6
    scene.render.resolution_x = 1860
    scene.render.resolution_y = 2100
    scene.render.resolution_percentage = 100
    scene.render.filepath = "//standing-proof.png"
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                view = area.spaces.active
                view.region_3d.view_perspective = "CAMERA"
                view.region_3d.view_camera_zoom = 0.
                view.overlay.show_overlays = False
                view.shading.color_type = 'MATERIAL'


roots = [assemble(i, person) for i, person in enumerate(CAST["actors"])]
studio()
bpy.context.view_layer.update()
inspection()
bpy.context.preferences.filepaths.save_version = 0
print(f"{len(roots)} cast members, {sum(obj['triangle_count'] for obj in roots)} triangles")
bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "standing.blend"), compress=True)
if "--render" in sys.argv:
    bpy.ops.render.render(write_still=True)
