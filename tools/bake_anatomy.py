"""Fog Harbor cast. Blender 4.5 Python module + NumPy 1.26.

Setup using Python 3.11 with bpy==4.5.9, numpy==1.26.4.
Pass the path to the pinned MPFB data folder. Run with --proof to light
and render the turntable sheet with Cycles. Then import via
godot --headless --path game --script ../tools/import_anatomy.gd.
Only the resulting binary ArrayMesh resources ship in the game.
"""
from pathlib import Path
import sys
import gzip

import bpy
import bmesh
import numpy as np

SOURCE = "https://github.com/makehumancommunity/mpfb2/tree/232321450cb8f1090efb30dd70465c6749dc94d6"
DATA = Path(sys.argv[1])
OUT = Path(__file__).resolve().parents[1] / "build" / "anatomy"
OUT.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

# Individual measurements. Age blend, regional morph, jaw width, cheek
# width, nose, chin, hair, accessories. Left/right are rig-space directions.
CAST = {
    "vic":        ("m", .62, .44, 1.06, 1.03, 2.4, 1.3, "wind", "stubble"),
    "first":      ("m", .38, .86, 1.02, 1.02, 1.6, .8, "part", ""),
    "tao":        ("m", .92, .94, .96, 1.02, 1.4, .5, "news", "moustache"),
    "vendor":     ("m", .48, .57, 1.08, 1.08, .4, 1.3, "wool", "beard"),
    "porter":     ("m", .49, .76, 1.12, 1.06, .3, 1.8, "short", "stubble"),
    "john":       ("m", .94, .04, 1.06, .97, 2.8, 2.3, "silver", "moustache"),
    "bar":        ("f", .57, .92, .98, 1.08, -.8, .5, "bob", ""),
    "office":     ("m", .18, .91, .9, .95, .9, 1.2, "part", "glasses"),
    "broker":     ("m", .69, .82, .92, .94, 2.3, 2.2, "bald", "scar"),
    "engineer":   ("m", .89, .97, 1.14, 1.05, 1.9, 1.1, "crew", "glasses"),
    "collector":  ("f", .91, .81, .92, 1.06, -.5, .3, "chignon", "jade"),
    "dockworker": ("m", .40, .95, .94, .92, 1.7, .7, "curl", "stubble"),
    "notice":     ("f", .48, .83, .95, 1.03, -.4, 0., "peak", "stud"),
    "cen":        ("f", .15, .96, .91, .99, .1, .8, "pixie", "stud"),
    "liang":      ("m", .83, .76, 1.02, 1.02, 1.6, 1.4, "wool", "moustache"),
    "lan":        ("f", .25, .97, .89, 1.05, -.9, -.6, "bun", "stud"),
    "steward":    ("m", .99, .92, .93, .96, 1.5, .8, "bald", "goatee"),
    "baker":      ("f", .52, .87, 1.09, 1.12, -.8, .1, "curlbob", "jade"),
    "tailor":     ("f", .78, .91, .92, 1.03, .8, .8, "bun", "glasses"),
    "clerk":      ("m", .20, .91, .98, .95, .6, 1.4, "peak", ""),
    "keeper":     ("m", .68, .95, 1.16, 1.1, -.6, 1.2, "crew", "moustache"),
    "family":     ("f", .6, .91, .89, 1., .3, -.4, "wrap", "stud"),
    "dealer":     ("m", .95, .93, .98, .96, 2.4, .6, "silver", "beard"),
    "patrol1":    ("m", .37, .91, 1.12, 1.1, .6, 1.4, "crew", "scar"),
    "patrol2":    ("f", .2, .63, .91, 1., -.9, .1, "peak", "stud"),
    "xiaoman":    ("f", .04, .88, .91, 1.05, -.8, .1, "tail", ""),
    "announcer":  ("m", .45, .7, .95, 1.04, 1.7, 1.9, "quiff", "glasses"),
    "buyer":      ("m", .23, .84, 1.02, .98, 1.2, .9, "quiff", ""),
    "rain":       ("m", .62, .68, .96, 1.02, 1.6, 1.1, "news", "stubble")
}


def read_obj():
    vertices, faces, groups = [], [], {}
    with (DATA / "3dobjs/base.obj").open(encoding="utf-8") as file:
        for line in file:
            field = line.split()
            if not field:
                continue
            if field[0] == "v":
                vertices.append([float(s) for s in field[1:4]])
            if field[0] == "g":
                name = field[1]
                groups[name] = set()
            if field[0] == "f":
                indices = [int(s.split("/")[0])-1 for s in field[1:]]
                groups[name].update(indices)
                if name == "body":
                    faces.append(indices)
    return np.array(vertices), np.array(faces), groups


BASE, FACES, GROUPS = read_obj()


def sample(sex, age, east):
    result = BASE.copy()
    for region, x in [("asian", east), ("caucasian", 1-east)]:
        for name, y in [("young", 1-age), ("old", age)]:
            target = DATA / "targets/macrodetails" / f"{region}-{sex}-{name}.target.gz"
            with gzip.open(target) as file:
                delta = np.loadtxt(file)
            result[delta[:, 0].astype(int)] += delta[:, 1:4] * x * y
    return result


def normalized(a):
    return a / np.maximum(1e-10, np.linalg.norm(a, axis=-1, keepdims=True))


def joint(p, name):
    return p[list(GROUPS["joint-l-" + name])].mean(0)


def bake(name, batches):
    # Build all layers in one Blender mesh, keep point data at the joints.
    # Slots 4..7 are anatomy, 8 hair, 9 felt, 10 metal, 11 jade, 12 cloth.
    xyz, uv, faces = [], [], []
    offset = 0
    for points, quads, kind, aux in batches:
        used, indices = np.unique(quads.reshape(-1), return_inverse=True)
        xyz.append(points[used])
        uv.append(np.column_stack((np.full(len(used), kind), aux[used])))
        faces.append(indices.reshape(-1, 4)+offset)
        offset += len(used)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(np.vstack(xyz).tolist(), [], np.vstack(faces).tolist())
    attrib = mesh.attributes.new("region", "FLOAT_VECTOR", "POINT")
    coords = np.column_stack([np.vstack(uv), np.zeros(offset)]).astype(np.float32)
    attrib.data.foreach_set("vector", coords.ravel())
    bm = bmesh.new()
    bm.from_mesh(mesh)
    key = bm.verts.layers.float_vector["region"]
    # Relax cheek and mouth edge loops very lightly. Preserve lid contacts
    # and the exact knuckles and seam rings used by the gripping rig.
    smooth = [v for v in bm.verts if v[key].x == 4 and 9 < v.co.y < 33 and v.co.x > -24]
    if smooth:
        bmesh.ops.smooth_vert(bm, verts=smooth, factor=.28,
                              use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bmesh.ops.triangulate(bm, faces=list(bm.faces), quad_method="BEAUTY")
    for polygon in bm.faces:
        polygon.smooth = True
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    assert not mesh.validate(verbose=True), name
    count = len(mesh.vertices)
    p = np.empty((count, 3), dtype="<f4")
    normals = np.empty_like(p)
    labels = np.empty_like(p)
    tri = np.empty((len(mesh.polygons), 3), dtype="<i4")
    mesh.vertices.foreach_get("co", p.ravel())
    mesh.vertices.foreach_get("normal", normals.ravel())
    mesh.attributes["region"].data.foreach_get("vector", labels.ravel())
    mesh.polygons.foreach_get("vertices", tri.ravel())
    assert np.all(np.isfinite(p)) and np.all(np.linalg.norm(normals, axis=1) > .9)
    with (OUT / (name+".bin")).open("wb") as out:
        np.array([count, tri.size], dtype="<u4").tofile(out)
        p.tofile(out)
        normals.tofile(out)
        labels[:, :2].tofile(out)
        tri[:, ::-1].astype("<u4").tofile(out)
    if "--proof" in sys.argv and name in CAST:
        proof_model(name, mesh, labels, tri)
    else:
        bpy.data.meshes.remove(mesh)


def grid(batches, points, slot, shade=.5):
    vertices, quad = surface(points)
    batches.append((vertices, quad, slot, np.broadcast_to(shade, points.shape[:2]).ravel()))


def curve(batches, path, radius, shade, slot=8, sides=6, resolution=9):
    # Volume follows a cubic guide. Each strand tapers right back into
    # the groom at its root. Mesh normals are recalculated in Blender.
    v = np.array(path, float)
    u = np.linspace(0, 1, resolution)[:, None]
    s = 1-u
    b = s**3*v[0] + 3*u*s**2*v[1] + 3*u**2*s*v[2] + u**3*v[3]
    tangent = normalized(np.gradient(b, axis=0))
    axis = np.eye(3)[np.argmin(np.abs(tangent).max(axis=0))]
    normal = normalized(np.cross(tangent, axis))
    across = np.cross(tangent, normal)
    theta = np.arange(sides)*np.pi*2/sides
    r = np.interp(u, np.linspace(0, 1, len(radius)), radius)
    section = np.cos(theta)[:, None]*normal[:, None] + np.sin(theta)[:, None]*across[:, None]
    grid(batches, b[:, None]+r[:, None]*section, slot, shade+.17*np.cos(theta))


def oval(batches, center, size, slot, shade):
    phase, a = np.mgrid[.01:np.pi-.01:11j, 0:2*np.pi:21j]
    phase, a = phase[:, :-1], a[:, :-1]
    unit = np.stack((np.sin(phase)*np.cos(a), np.cos(phase), np.sin(phase)*np.sin(a)), axis=-1)
    grid(batches, center+unit*size, slot, shade)


def groom(batches, q, face, name, cut, addon):
    rng = np.random.default_rng(list(CAST).index(name)+4001)
    female = CAST[name][0] == "f"
    curls = cut in {"curl", "wind", "bob", "silver", "curlbob", "chignon"}
    short = cut in {"crew", "short"}
    hat = cut in {"peak", "news", "wool", "wrap"}
    bald = cut == "bald"
    # Fit a continuous scalp to each actual skull, accounting for age and
    # cheek depth. The edge rolls under the skin to bury the hairline seam.
    cranial = q[np.unique(face)]
    cranial = cranial[(cranial[:, 1] > 15) & (abs(cranial[:, 2]) < 21.)]
    center = np.array([-1., 39., 0.])
    ray = normalized(cranial-center)
    rad = np.linalg.norm(cranial-center, axis=1)
    layers, sides = 15, 64
    v = np.linspace(0, 1, layers)[:, None]
    a = np.arange(sides)*np.pi*2/sides
    c, s = np.cos(a), np.sin(a)
    end = 1.57-.51*c+.18*np.sin(2*a)**2+.065*np.cos(6*a)
    end += .04*np.cos(5*a+.7) + .07*np.sin(a)
    if short:
        end -= .11
    if cut == "silver":
        end -= .22*np.maximum(0, c)
    if cut in {"bob", "curlbob", "chignon"}:
        end += .36*(1-np.maximum(0, c))
    if bald:
        end -= .95*np.clip(c+.3, 0, 1)
    phi = .008+v*end
    direction = np.stack([-np.sin(phi)*c, np.cos(phi), np.sin(phi)*s], axis=-1)
    neighbors = direction.reshape(-1, 3) @ ray.T
    k = np.argpartition(neighbors, -4, axis=1)[:, -4:]
    shell = rad[k].mean(1).reshape(layers, sides)
    shell = (.5*shell+.25*np.roll(shell, 1, 1)+.25*np.roll(shell, -1, 1))
    lift = .75 if short or bald else (3.5 if curls else 2.5)
    ridge = np.sin(17*a-5*v)+.36*np.cos(13*a+4*v)
    shell += lift*(1.05-v*.50+.16*ridge)
    shell[-1] -= 3.8
    points = center+direction*shell[..., None]
    if not bald:
        grid(batches, points, 8, .2+.28*ridge)
    if not short and not bald and cut != "wool":
        # Comb temple strands over the ear and tuck them behind it.
        for side in (-1, 1):
            for i in range(10):
                h = i/9
                start = [-17+4*h, 61-17*h, side*(13+5*h)]
                end = [20-6*h, 23-3*h-6.*h*(cut=="wind"), side*(6+2*h)]
                path = [start, [-5, 62-16*h, side*(23+4*h)],
                        [29, 51-22*h, side*(15+6*h)], end]
                curve(batches, np.array(path)+rng.normal(0, .85, (4, 3)),
                      [.6, 2.4 if curls else 1.8, 1.6, .055], rng.uniform(.05, .85))
    if not hat and not short and not bald:
        # Broad crests and narrower flyaways, combed off-center.
        for i in range(20):
            t = (i-9.5)/9.5
            skew = 4. if cut != "part" else -3.
            lift = 4 if curls or cut == "quiff" else 0
            path = [[-25+13*t*t, 49-11*t*t, t*18],
                    [-31+14*t*t, 77-20*t*t+lift, t*22+skew],
                    [7+4*t*t, 75-15*t*t, t*20-skew],
                    [25-9*t*t, 41-9*t*t, t*15]]
            curve(batches, np.array(path)+rng.normal(0, 1.4, (4, 3)),
                  [.1, 2.85, 3., 1.8, .14], rng.uniform(-.16, 1.), resolution=12)
        count = {"pixie":17, "wind":12, "curl":21, "silver":2, "tail":7, "part":3}.get(cut, 9 if curls else 4)
        for i in range(count):
            side = [-1, 1][i%2]
            t = rng.uniform(.14, .93)*side
            y = 30 if abs(t) > .8 else 38
            x = -29+13*t*t
            path = [[-7, 64, 15*t], [-23, 70, 15*t+4],
                    [x-4, 55, 21*t], [x, rng.uniform(y, 49) if cut in {"wind", "pixie", "curl"} else rng.uniform(45, 55), 20*t+side]]
            curve(batches, path, [.6, 2., 1., .05], rng.uniform(.05, .93))
    if cut in {"bun", "chignon", "peak", "wrap"} and female:
        pos = np.array([30, 20 if cut != "chignon" else 33, 0])
        oval(batches, pos, [13, 12, 13.5], 8, .2)
        for s in range(11):
            z = (s-5)*2
            curve(batches, pos+np.array([[-9, 5, z], [11, 21, z], [22, -7, z], [-2, -12, z]]),
                  [1., 2., 2., .3], rng.uniform(.23, .9))
    if cut in {"bob", "curlbob", "tail", "silver"}:
        for i in range(25):
            k = (i-12)/12
            outward = 8 if cut == "tail" else 0
            fall = -18 if cut == "tail" else (13 if cut == "silver" else 1)
            p = [[20-17*k*k, 44, 19*k], [32+outward-29*k*k, 33, 29*k],
                 [37+outward-20*k*k, 17, 22*k], [17+outward-11*k*k, fall, 13*k]]
            curve(batches, np.array(p)+rng.normal(0, 1.9, (4, 3)), [.8, 4., 3., .3], rng.uniform(.1, 1.))
    if cut in {"wind", "curl", "silver", "part", "pixie", "quiff"}:
        # Slim wisps interrupt the silhouette without using alpha-tested cards.
        for side in [-1, 1]:
            for j in range(14):
                start = np.array([-12., 61., 14.])
                p = np.array([start, [-4, 52, 24], [24, 52, 22], [27, 23, 8]], dtype=float)
                skew = rng.uniform(-1, 1)
                p[:, 1] += 7*skew
                p[:, 2] -= skew*2.3
                p[-1, 0] += rng.uniform(-5, 3)
                p[-1, 1] += rng.uniform(-8, 4)
                p[:, 2] *= side
                curve(batches, p, [.15, .52, .64, .05], rng.uniform(.6, 1.75), sides=4)
    if hat:
        cap(batches, cut)
    if addon in {"glasses", "goatee"}:
        frames(batches)
    if addon in {"jade", "stud"}:
        for side in [-1, 1]:
            oval(batches, [1, 25, 21*side], [2.5]*3, 11 if addon == "jade" else 10, .96)
    if name == "vic":
        for side in [-1, 1]:
            # Grey clumps at the temple and an uneven nape on the keeper.
            for j in range(8):
                path = [[-11, 51, 17], [-10, 50, 23], [-8, 40, 23], [-5, 33, 20]]
                path = (np.array(path)+rng.normal(0, 1.8, (4, 3)))*[1, 1, side]
                curve(batches, path, [.15, .93, .64, .05], rng.uniform(.68, 2.0), sides=5)
                path = np.array([[18, 52, 10], [27, 41, 11], [24, 27, 14], [22, 17, 8]])
                path = (path+rng.normal(0, 2.1, (4, 3)))*[1, 1, side]
                curve(batches, path, [.1, 1.43, 1.03, .06], rng.uniform(.1, 1.4), sides=5)
    if addon in {"moustache", "beard", "goatee"}:
        for side in [-1, 1]:
            for i in range(6):
                path = [[-24, 21, 1], [-32, 20, 4], [-30, 19, 8], [-23, 17-i*.4, 10]]
                curve(batches, (np.array(path)+rng.normal(0, .64, (4, 3)))*[1, 1, side],
                      [.4, 1.6, 1.2, .13], rng.uniform(.12, 1.))
        if addon != "moustache":
            for i in range(14):
                z = (i-6.5)*1.31
                path = [[-22, 12, z], [-29, 8, z], [-27, 2, z*.84], [-22, -6, z*.41]]
                curve(batches, np.array(path)+rng.normal(0, 1.2, (4, 3)),
                      [.3, 1.8, 1.4, .07], rng.uniform(.1, 1.))


def cap(batches, cut):
    # A rolled lower edge, crown, band and, for uniform caps, a curved visor.
    a = np.linspace(0, 2*np.pi, 49)[:-1]
    fabric = 9 if cut == "peak" else 12
    rise = 5 if cut == "peak" else (8 if cut == "wool" else 0)
    profile = [(42, .90), (43, 1.07), (48, 1.04), (49, 1.03), (52, 1.08),
               (55, 1.09), (60, 1.01), (66, .83), (70, .58), (73, .27), (74, .01)]
    rows = []
    for y, radius in profile:
        height = (y-43)/31
        x = -32*radius*np.cos(a) + (4 if cut == "wool" else -7)*height
        z = 24*radius*np.sin(a)
        y = y+rise*height + (3.6*np.cos(a)-1.7*np.sin(a))*(1-height)
        rows.append(np.stack([x, y, z], axis=1))
    grid(batches, np.array(rows), fabric, np.array([.4, .6, .45, .75, .9, .6, .7, .9, 1, .9, .7])[:, None])
    if cut in {"peak", "news"}:
        t = np.linspace(-1, 1, 19)
        rim = []
        for width, h in [(0., 2.), (1., .8), (1., -.3), (.0, -.7)]:
            x = -32+(13*t*t)-width*(12-11*t*t)
            rim.append(np.stack([x, 46+h-3*t*t-1.6*width, 21*t], axis=1))
        grid(batches, np.array(rim).transpose(1, 0, 2), 9, .16)
        oval(batches, [-36, 54, 0], [1.4, 3.4, 3], 10, .9)


def frames(batches):
    for sign in [-1, 1]:
        for i in range(4):
            t = np.linspace(i*np.pi/2, (i+1)*np.pi/2, 4)
            arc = np.stack([-30+2.2*np.cos(t), 36.4+7.2*np.sin(t),
                            sign*(10.2+8.5*np.cos(t))], axis=1)
            arc[[1,2]] += .184*(2*arc[[1,2]]-arc[[0,3]]-arc[[2,1]])
            curve(batches, arc, [.52], .73, 10, resolution=7)
        curve(batches, [[-28, 37, 18*sign], [-22, 37, 21*sign],
                        [-14, 39, 22*sign], [3, 38, 22*sign]], [.58], .63, 10)
    curve(batches, [[-32, 38, -2], [-33, 40, -1], [-33, 40, 1], [-32, 38, 2]], [.61], .85, 10)


def proof_model(name, mesh, attrs, triangles):
    """Blender clay study. Game materials and movement are checked in Godot."""
    scene = bpy.context.scene
    palette = {4: (.51, .285, .17), 5: (.04, .03, .02), 6: (.42, .29, .17),
               7: (.42, .29, .17), 8: (.03, .02, .016), 9: (.024, .032, .04),
               10: (.48, .32, .13), 11: (.02, .31, .24), 12: (.115, .07, .04)}
    for kind, color in palette.items():
        if kind == 8 and name in {"john", "engineer", "collector", "dealer", "steward"}:
            color = (.19, .16, .145)
        material = bpy.data.materials.new(name=f"{name}_{kind}")
        material.diffuse_color = (*color, 1)
        mesh.materials.append(material)
    mesh.polygons.foreach_set("material_index", (attrs[triangles[:, 0], 0]-4).astype(np.int32))
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    i = list(CAST).index(name)
    obj.location = ((i%6-2.5)*98, (2-i//6)*98-34, 0)
    obj.rotation_euler.y = .68


def render():
    scene = bpy.context.scene
    cam = bpy.data.cameras.new("Contact sheet")
    cam.type = "ORTHO"
    cam.ortho_scale = 588.
    camera = bpy.data.objects.new("Proof camera", cam)
    scene.collection.objects.link(camera)
    camera.location = (0, 0, 760)
    scene.camera = camera
    for i, (point, color, strength) in enumerate([
        ((-360, 640, 540), (1., .82, .67), 10600000),
        ((360, 150, -380), (.49, .75, 1.), 8800000)
    ]):
        light = bpy.data.lights.new(f"Source {i}", "AREA")
        light.energy = strength
        light.color = color
        light.size = 475.
        obj = bpy.data.objects.new(light.name, light)
        scene.collection.objects.link(obj)
        obj.location = point
        obj.rotation_euler = obj.location.to_track_quat("Z", "Y").to_euler()
    scene.world = bpy.data.worlds.new("Studio")
    scene.world.color = (.08, .10, .13)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 5
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 5
    scene.cycles.max_bounces = 1
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1440
    scene.render.resolution_y = 1200
    scene.render.resolution_percentage = 100
    scene.render.filepath = str(OUT / "blender-proof.png")
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "cast.blend"), compress=True)
    bpy.ops.render.render(write_still=True)


def surface(points):
    rows, cols, _ = points.shape
    row, col = np.indices((rows-1, cols))
    i, j = row*cols+col, row*cols+(col+1)%cols
    return points.reshape(-1, 3), np.stack([i, j, j+cols, i+cols], axis=-1).reshape(-1, 4)


def head(name, sex, age, east, jaw, cheek, bridge, chin, cut, addon):
    p = sample('female' if sex == 'f' else 'male', age, east)
    eye = joint(p, "eye")
    # Retain the jawline and the first few rings of the neck. Match the
    # temple to the hinged frame, leaving the base of the neck on the spine.
    scale = 31.0 / (p[list(GROUPS["body"]), 1].max() - eye[1])
    q = np.column_stack(((eye[2]-.82-p[:, 2])*scale, (p[:, 1]-eye[1])*scale+35.6, p[:, 0]*scale))
    keep = (q[FACES, 1].min(axis=1) > -1.8) & (np.abs(q[FACES, 2]).max(axis=1) < 26)
    face = FACES[keep]
    # Cut the base along a level ring hidden under the collar.
    edge_count = {}
    for quad in face:
        for a, b in zip(quad, [*quad[1:], quad[0]]):
            edge = tuple(sorted((a, b)))
            edge_count[edge] = edge_count.get(edge, 0)+1
    # Extrude the existing edge loop to the inside of the shirt. Rotating
    # the head then turns the visible neck with it, eliminating the hard
    # intersection between two skins beneath the jaw.
    edges = np.array([(a, b) for (a, b), count in edge_count.items()
                      if count == 1 and max(q[a, 1], q[b, 1]) < 4], dtype=int)
    ring = np.unique(edges)
    for u in range(3):
        neighbors = {i: [] for i in ring}
        for a, b in edges:
            neighbors[a].append(q[b])
            neighbors[b].append(q[a])
        q[ring] = .4*q[ring] + .6*np.array([np.mean(neighbors[i], axis=0) for i in ring])
    q[ring, 1] = -.85
    x0 = q[ring, 0]-3.5
    azimuth = np.arctan2(q[ring, 2], x0)
    for depth, radius, offset in [(5, 15.8, 4.), (13, 17., 4.8), (26, 16., 5.4)]:
        attachment = np.column_stack((offset + radius*np.cos(azimuth),
                                      -depth+.6*np.sin(azimuth),
                                      radius*.94*np.sin(azimuth)))
        row = np.arange(len(q), len(q)+len(ring))
        scaffold = {old: new for old, new in zip(ring, row)}
        below = np.array([[scaffold[a], scaffold[b]] for a, b in edges])
        face = np.vstack([face, np.column_stack([edges, below[:, ::-1]])])
        ring, edges = row, below
        q = np.vstack([q, attachment])

    # Slightly exaggerate the nose bridge and inset under the lower lip at play scale.
    x, y, z = q.T
    front = np.clip((-x-12)/14., 0, 1)
    z *= 1 + (jaw-1)*np.clip((29-y)/15., 0, 1) + (cheek-1)*np.exp(-((y-27)/7)**2)
    x -= front*(bridge*.69*np.exp(-((y-26)/4.8)**2-(z/5)**2)+chin*np.exp(-((y-8)/6.)**2))
    batches = [(q, face, 4, np.zeros(len(q)))]
    # Sclera and iris use the true eyeball centres, not marks on the cheeks.
    t, a = np.mgrid[.001:np.pi-.001:15j, 0:2*np.pi:25j]
    a, t = a[:, :-1], t[:, :-1]
    for side in (-1, 1):
        center = q[list(GROUPS["helper-l-eye"])].mean(0)*[1, 1, side]
        r = scale*.158
        ball, poly = surface(center+r*np.stack([-np.cos(t), np.sin(t)*np.sin(a), np.sin(t)*np.cos(a)], axis=-1))
        batches.append((ball, poly, 5, np.linalg.norm((ball-center)[:, 1:], axis=1)))
    groom(batches, q, face, name, cut, addon)
    bake(name, batches)


def hands():
    p = sample("male", .43, .53)
    origin = joint(p, "hand")
    up = normalized(origin-joint(p, "finger-3-1"))
    outer = normalized(np.cross(joint(p, "finger-5-1")-joint(p, "finger-2-1"), up))
    width = np.cross(up, outer)
    q = (p-origin) @ np.array([width, up, outer]).T * 24.
    keep = (p[FACES, 0].min(axis=1)>3.75) & (q[FACES, 1].max(axis=1)<8.)
    hand = FACES[keep]
    # Relax the spread of the index and little fingers. A continuous mask
    # separates thumb opposition from knuckle flexion when grasping a prop.
    thumb = np.clip((-q[:, 0]-8.5)*.18, 0, 1)
    q[:, 0] *= .94-.21*np.clip((-q[:, 1]-22.)/16., 0, 1)
    # In the rig the nose points along -X, so +Z is the actor's left.
    bake("left", [(q, hand, 6, thumb)])
    bake("right", [(q*[1, 1, -1], hand[:, ::-1], 7, thumb)])


for identity, profile in CAST.items():
    head(identity, *profile)
hands()
(OUT / "list.txt").write_text("\n".join([*CAST, "left", "right"]), encoding="ascii")
if "--proof" in sys.argv:
    render()
