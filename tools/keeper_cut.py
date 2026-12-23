"""Blender 4.5.9. Fit the keeper's travelling kit over the existing movable pattern.

Input is export_keeper_motion.gd with FOG_KEEPER_BASE=1. Output goes to
import_keeper_cut.gd. The game's normalised UVs, joint pivots and skinning
tags remain in the game's coordinate space, including on the rolled edges.
"""
from pathlib import Path
import math
import struct
import json
import sys
from random import Random

import bpy
import numpy as np
from mathutils import Vector

src, out = map(Path, sys.argv[1:3])
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
data = json.loads((src / "standing.json").read_text(encoding="utf-8"))
nodes = data["actors"][0]["nodes"]
buf = (src / "standing.bin").read_bytes()
color_buf = (src / "colors.bin").read_bytes()
cut = {}
rng = Random(1788)


def read(mesh):
    off, n, k = data["meshes"][mesh]
    channels = np.frombuffer(buf, "<f", n*8, off)
    return (channels[:3*n].reshape(n, 3), channels[3*n:6*n].reshape(n, 3),
            channels[6*n:].reshape(n, 2),
            np.frombuffer(color_buf, "<f", n*4, data["colors"][mesh]).reshape(n, 4))


def record(name, v, normal, uv, paint, style, faces):
    arrays = [np.asarray(a, dtype="<f") for a in (v, normal, uv, paint, style)]
    idx = np.array(faces, dtype="<i").reshape(-1, 3)
    assert all(len(a) == len(v) and np.isfinite(a).all() for a in arrays)
    assert idx.min() >= 0 and idx.max() < len(v)
    # Godot uses clockwise front faces.
    p, q, r = arrays[0][idx].transpose(1, 0, 2)
    flip = ((np.cross(q-p, r-p)*arrays[1][idx[:, 0]]).sum(axis=1) > 0)
    idx[flip] = idx[flip, ::-1]
    cut[name] = [*arrays, idx]


def ring_cut(name, number, kind, cols):
    v, normal, uv, rgba = read(number)
    rows = len(v)//cols
    assert rows*cols == len(v)
    quads = []
    for row in range(rows-1):
        for j in range(cols):
            i, k = row*cols+j, row*cols+(j+1)%cols
            quads.append((i, i+cols, k+cols, k))
    quads += [tuple(range(cols)), tuple(reversed(range(len(v)-cols, len(v))))]
    surface = bpy.data.meshes.new(name)
    surface.from_pydata(v.tolist(), [], quads)
    surface.update()
    for key, values in (("uv", uv), ("paint", rgba), ("outward", normal)):
        attr = surface.attributes.new(key, 'FLOAT_COLOR', 'POINT')
        pad = np.zeros((len(values), 4), np.float32)
        pad[:, :values.shape[1]] = values
        attr.data.foreach_set("color", pad.ravel())
    obj = bpy.data.objects.new(name, surface)
    bpy.context.collection.objects.link(obj)
    mod = obj.modifiers.new("Softened hide", "SUBSURF")
    mod.levels = 1
    mesh = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    def column(key, n):
        tmp = np.empty((len(mesh.vertices), 4), np.float32)
        mesh.attributes[key].data.foreach_get("color", tmp.ravel())
        return tmp[:, :n]
    pos = np.array([p.co[:] for p in mesh.vertices])
    old = column("outward", 3)
    x, y, z = pos.T.copy()
    a = np.arctan2(z, x-(x.max()+x.min())*.5)
    side = -1 if "-" in name else 1
    phase = np.sin(a*2. + .4*side)
    def ridge(mid, width, power):
        q = (y-mid)/width
        return power*(1.-1.55*q*q)*np.exp(-q*q)
    # Wide gravity folds resolve at street scale. Always die out at joint caps.
    if name == "Spine":
        relief = (ridge(19+z*.21, 5, 2.1) + ridge(32-z*.12, 4.4, 1.4)
                  + ridge(88+9*phase, 5, 1.7) + ridge(54+x*.32, 6, 1.6)*np.sin(a)**2)
        relief += np.sin(7*a + y*.018)*.82
        seam = np.abs(y-84-x*.22-6*phase)
    elif name == "Pelvis":
        relief = ridge(7+3*phase, 4., 1.7) + ridge(-12+6*phase, 4., 1.2)
        seam = np.abs(y+18-1.8*phase)
    elif name.startswith("Arm"):
        relief = (ridge(-54+z*.36, 3.8, 1.85) + ridge(-64-z*.23, 3, 1.6)
                  + ridge(-40-x*.35, 5, .9) + ridge(-15+3*phase, 4, 1.1))
        seam = np.abs(y+19+2*phase)
    elif name.startswith("Sleeve"):
        relief = ridge(-19-z*.47, 4, 1.6)+ridge(-29+x*.3, 3.5, 1.5)
        seam = np.abs(y+50+2*phase)
    elif kind == 2:
        f = -80 if name.startswith("Thigh") else -59
        relief = ridge(f+7*phase, 4, 1.8)+ridge(f-11-4*phase, 4.6, 1.7)+ridge(-18+x*.33, 4, 1.2)
        seam = np.abs(x+2+2*phase)
    else:
        relief = ridge(-15+x*.16, 2., 1.35)+ridge(-39-z*.26, 3., .72)
        seam = np.abs(y+15-x*.16)
    ridge_mask = np.exp(-np.square(seam/1.22))
    relief += ridge_mask*.84
    envelope = np.clip(np.minimum(y-y.min(), y.max()-y)/11, 0, 1)
    pos += old * (envelope*relief)[:, None]
    if name.startswith("Arm"):
        # Fill the sleeve head and turn the seam underneath the shoulder
        # rather than resting a sphere on the seam.
        joint = np.exp(-((y+4.)/15.)**2)
        pos[:,1] += joint*(3.1-1.1*side*z/18.)
        pos[:,2] -= joint*side*3.4
        pos[:,0] *= 1.+.07*joint
    mesh.vertices.foreach_set("co", np.ascontiguousarray(pos, np.float32).ravel())
    mesh.update()
    mesh.calc_loop_triangles()
    n = np.array([p.normal[:] for p in mesh.vertices])
    n[(n*old).sum(axis=1) < 0] *= -1
    normals = .79*n + .21*old
    normals /= np.maximum(.00001, np.linalg.norm(normals, axis=1))[:, None]
    # Baked cavity and abrasion, stronger at the rolled welts.
    coat = np.clip(.45+.12*relief*envelope+.27*ridge_mask+.046*np.sin(.41*y+1.8*a), .09, .98)
    wear = np.column_stack((np.full(len(pos), kind), coat))
    record(name, pos, normals, column("uv", 2), column("paint", 4), wear,
           [t.vertices[:] for t in mesh.loop_triangles])


class Detail:
    def __init__(self):
        self.v, self.col, self.kind, self.indices = [], [], [], []

    def cord(self, path, widths, rgb, kind=4, count=6):
        path = [Vector(p) for p in path]
        ring = None
        for i, p in enumerate(path):
            tangent = (path[min(i+1, len(path)-1)]-path[max(0, i-1)]).normalized()
            if ring is None:
                ring = tangent.orthogonal().normalized()
            ring = (ring-ring.dot(tangent)*tangent).normalized()
            second = tangent.cross(ring)
            start = len(self.v)
            for j in range(count):
                a = j*math.tau/count
                self.v.append(tuple(p+float(widths[i])*(ring*math.cos(a)+second*math.sin(a))))
                self.col.append((*rgb, 0))
                self.kind.append([kind, .5])
                if i:
                    l, r = start+j, start+(j+1)%count
                    self.indices.extend(((l-count, r-count, r), (r, l, l-count)))

    def save(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.v, [], self.indices)
        mesh.update()
        normal = [p.normal[:] for p in mesh.vertices]
        record(name, self.v, normal, [(-1, 0)]*len(self.v), self.col, self.kind, self.indices)


def whiskers():
    head = next(n for n in nodes if n["name"] == "Skull")
    import keeper_portrait
    idx = head["mesh"]
    off, n, count = data["meshes"][idx]
    tris = np.frombuffer(buf, "<i", count, off+n*32).reshape(-1,3)
    skin = keeper_portrait.sculpt(read,record,idx,tris)
    keeper_portrait.ears(record)
    keeper_portrait.hair(Detail,read,idx,skin)
    # Item 'shades' explicitly mentions the keeper's own left temple repair.
    repair = Detail()
    for i in range(4):
        x = -14+i*1.24
        z = 18+(x+27)*5/31
        a = np.linspace(0., math.tau, 13)
        repair.cord([(x+.42*math.sin(t), 39+1.2*math.cos(t), z+1.1*math.sin(t)) for t in a],
                    [.53]*len(a), (.57, .29, .11), 5)
    repair.save("Copper")


def patches():
    # The rain flap is stitched to the bag, so it moves with both carried instances.
    seam = Detail()
    for side in (-1, 1):
        for i in range(8):
            x = -8.+i*3.
            def edge(t):
                return (t, -15.+.16*t, 1.+side*(18.45-.017*(t-4.)**2))
            seam.cord([edge(x), edge(x+1.), edge(x+2.)], [.13, .53, .23], (.46,.335,.17))
    seam.save("Mend")


def concert_tee():
    # A faded single with a broken waveform, pressed into a pleated jersey.
    # Front faces negative X. The entire mark shares the same curved surface.
    ys = [-11, 4, 26, 50, 74, 91, 108, 118, 125]
    front = [-46,-47,-46,-47,-48,-46,-41,-32,-22]
    widths = [18,19,21,23,24,21,19,16,12]

    def point(y, z):
        x = np.interp(y, ys, front) + .014*z*z
        fold = .69*math.sin(.41*z-y*.043)+.32*math.sin(.71*z+.048*y)
        tuck = math.sin(.47*y-.2*z)*math.exp(-((y-16)/21)**2)
        return [x+fold+1.4*tuck, y, z]

    v, colors, faces, mat = [], [], [], []
    for j, y in enumerate(np.linspace(-11, 125, 101)):
        w = np.interp(y, ys, widths)
        for i, z in enumerate(np.linspace(-w, w, 39)):
            idx = len(v)
            v.append(point(y, z))
            shade = (.67+.32*math.sin(math.pi*i/38))*(.72+.28*min(1., max(0., y)/35))
            col = np.array([.067,.083,.09])
            colors.append((*col*shade, 0.))
            mat.append([7, .51+rng.uniform(-.17,.17)])
            if j and i:
                faces.extend([(idx-40,idx-39,idx),(idx-40,idx,idx-1)])
    # A curved silkscreen with a worn outline rather than a raster stair-step.
    def mark(p, color):
        y, z = p
        x = point(y,z)[0]-.26
        v.append([x,y,z])
        colors.append((*[c*rng.uniform(.84,1.) for c in color],0.))
        mat.append([7,.6])
    def band(steps, section, color):
        for j,t in enumerate(np.linspace(0.,1.,steps+1)):
            idx = len(v)
            a,b = section(t)
            mark(a,color)
            mark(b,color)
            if j:
                faces.extend([(idx-2,idx-1,idx),(idx,idx-1,idx+1)])
    ivory = (.62,.49,.315)
    oxide = (.45,.085,.039)
    for r,w,t0,t1 in [(17.5,.85,.15,6.17),(15.7,.22,.16,4.7),(15.7,.22,4.82,6.15),(12.,1.8,0.,6.28),(9.,.31,0.,6.28)]:
        def arc(t):
            a = t0+(t1-t0)*t
            return [(73+rad*math.cos(a),rad*math.sin(a)) for rad in (r,r-w)]
        band(128,arc,ivory if r>13 else oxide)
    for j,height in enumerate([2.,3.,5.,6.8,3.9,7.3,4.,2.,1.6]):
        def wave(t):
            h = 73+height*(2*t-1.)
            x = 1.45*(j-4)+(h-73)*.22
            return [(h,x-.44),(h,x+.44)]
        band(20,wave,ivory)
    mesh = bpy.data.meshes.new("Concert")
    mesh.from_pydata(v, [], faces)
    mesh.update()
    record("Concert", v, [p.normal[:] for p in mesh.vertices], [(-1,0)]*len(v), colors, mat, faces)


concert_tee()
for node in nodes:
    if "mesh" not in node or node["material"] != "finish" or node["name"] in ("Layers", "Waistband"):
        continue
    part = nodes[node["parent"]]["name"]
    if part == "CanvasPack": continue
    kind = 3 if part == "Satchel" else 2 if part.startswith(("Leg","Thigh")) else 1
    ring_cut(part, node["mesh"], kind, 32 if part in ("Spine","Pelvis") else 24)
whiskers()
patches()
with (out / "cut.bin").open("wb") as target:
    target.write(struct.pack("<I", len(cut)))
    for name, (*parts, faces) in cut.items():
        target.write(struct.pack("<24sII", name.encode(), len(parts[0]), faces.size))
        for a in parts+[faces]:
            target.write(a.tobytes())
        print(name, len(parts[0]), len(faces))
