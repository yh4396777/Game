"""py -3 tools/keeper_lowpoly.py <export_keeper_motion 目录> <输出目录> [--detail]

保留 Godot 的部件局部坐标和着色分区。依赖 numpy、scipy、trimesh、
fast_simplification 和 xatlas。图集的所有岛共享 2048² 像素。
"""
import argparse
import json
from pathlib import Path
import struct

import fast_simplification
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter, gaussian_filter1d, map_coordinates
import trimesh
import xatlas

import keeper_face_shape


def read(folder, data, mesh):
    off, n, size = data["meshes"][mesh]
    body = np.fromfile(folder/"standing.bin", "<f4", 8*n, offset=off)
    return (body[:3*n].reshape(n, 3), body[3*n:6*n].reshape(n, 3), body[6*n:].reshape(n, 2),
            np.fromfile(folder/"colors.bin", "<f4", 4*n, offset=data["colors"][mesh]).reshape(n, 4),
            np.fromfile(folder/"uv2.bin", "<f4", 2*n, offset=data["uv2"][mesh]).reshape(n, 2),
            np.fromfile(folder/"standing.bin", "<i4", size, offset=off+32*n).reshape(-1, 3))


def select(part, faces):
    ids, compact = np.unique(np.asarray(faces, np.int32), return_inverse=True)
    return (*(stream[ids] for stream in part[:-1]), compact.reshape(-1, 3))


def join(parts):
    offsets = np.cumsum([0] + [len(p[0]) for p in parts[:-1]])
    return (*(np.vstack(streams) for streams in list(zip(*parts))[:-1]),
            np.vstack([p[-1]+off for p, off in zip(parts, offsets)]))


def components(part):
    faces = part[-1]
    a, b = faces.ravel(), faces[:, [1, 2, 0]].ravel()
    graph = coo_matrix((np.ones(len(a)), (a, b)), shape=(len(part[0]),)*2)
    count, groups = connected_components(graph, directed=False)
    ids = groups[faces[:, 0]]
    for i in range(count):
        yield faces[ids == i]


def reduce_surface(part, budget):
    x, normal, tag, color, uv, f = part
    p, faces = fast_simplification.simplify(x, f, target_count=budget, agg=7.)
    # 在原三角形上取重心坐标，衣褶法线、指节和下摆的变形权重随网格一起转移。
    src = x.astype(float)
    triangles = src[f]
    near = cKDTree(triangles.mean(1)).query(p, k=min(24, len(f)))[1]
    k = near.shape[1]
    q = trimesh.triangles.closest_point(triangles[near.ravel()], np.repeat(p, k, axis=0))
    q = q.reshape(len(p), k, 3)
    best = np.arange(len(p)), np.linalg.norm(q-p[:, None], axis=2).argmin(1)
    idx = f[near[best]]
    weights = trimesh.triangles.points_to_barycentric(src[idx], q[best])
    attrs = np.column_stack((normal, tag, color, uv))
    out = np.einsum("ij,ijk->ik", weights, attrs[idx])
    return p, out[:, :3], out[:, 3:5], out[:, 5:9], out[:, 9:], faces


def boot(part):
    # 保留鞋底全部 24 个采样点、前后两条 34 点纵剖面及脚尖滚动时换用的支点。
    # 用两条纵线上的下一行号决定推进哪一边，避免留下 T 形接缝。
    assert len(part[0]) == 34*24
    columns = []
    for i in range(24):
        rows = range(34) if i in (0, 12) else [0, 8, 15, 19, 23, 27, 31, 33]
        columns.append([j*24+i for j in rows])
    faces = []
    for left, right in zip(columns, columns[1:]+columns[:1]):
        i = j = 0
        while i+1 < len(left) or j+1 < len(right):
            if j+1 == len(right) or (i+1 < len(left) and left[i+1]//24 <= right[j+1]//24):
                faces.append([left[i], left[i+1], right[j]])
                i += 1
            else:
                faces.append([left[i], right[j+1], right[j]])
                j += 1
    faces.extend(part[-1][-44:])
    low = select(part, faces)
    angles = np.linspace(-.30, 1.10, 4097)
    axes = np.stack([np.sin(angles), np.cos(angles)])
    assert np.array_equal((part[0][:, :2] @ axes).min(0), (low[0][:, :2] @ axes).min(0))
    return low


def fittings(part, sides):
    # 表壳、义臂及弹夹都由车削件组合。沿周向抽样，盖面与侧边共用相同轮廓。
    segments = part[-1].reshape(-1, 4, 3)
    boundaries = np.flatnonzero(np.diff(segments[:, 2, 0]))+1
    out = []
    for ring in np.split(segments, boundaries):
        for s, t in zip(ring[::len(ring)//sides], np.roll(ring[::len(ring)//sides], -1, axis=0)):
            a, b = s[0, :2]
            c, d = t[0, :2]
            out.extend([[a, b, d], [d, c, a]])
            for side in (2, 3):
                out.append([s[side, 0], s[side, 1], t[side, 1]])
    return select(part, out)


def glasses(part):
    out = []
    for side in np.split(part[-1], 2):
        lens = side[:216].reshape(72, 3, 3)[::3]
        for s, t in zip(lens, np.roll(lens, -1, axis=0)):
            out.extend([[s[0, 0], s[0, 1], t[0, 1]], [s[1, 0], t[1, 0], s[1, 2]],
                        [s[1, 2], t[1, 0], t[1, 2]]])
        for wire in side[216:].reshape(4, 12, 2, 3):
            for s, t in zip(wire[::2], np.roll(wire[::2], -1, axis=0)):
                a, b = s[0, :2]
                c, d = t[0, :2]
                out.extend([[a, b, d], [d, c, a]])
    return select(part, out)


def hair(part):
    # 保留发帽。按发束宽度、覆盖范围与离额高度挑出主发束，鬓角和刘海各自留样。
    sections = list(components(part))
    scalp = reduce_surface(select(part, sections[0]), 520)
    locks = []
    points = part[0]
    for begin, end, count in ((1, 147, 11), (147, 546, 21), (546, 570, 4), (570, 954, 6)):
        group = [np.unique(f).reshape(-1, 5) for f in sections[begin:end]]
        p = points[np.stack(group)]
        center = p.mean(axis=2)
        strength = np.linalg.norm(p-center[:, :, None], axis=3).mean(axis=(1, 2))
        score = strength.copy()
        for _ in range(count):
            i = score.argmax()
            dist = np.linalg.norm(center[:, len(center[i])//2]-center[i, len(center[i])//2], axis=1)
            score = np.minimum(score, strength*np.minimum(1., dist/10.))
            rings = group[i][[0, len(group[i])//2, -1]][:, [0, 2, 3]]
            for a, b in zip(rings, rings[1:]):
                for j in range(3):
                    k = (j+1)%3
                    locks.extend([[b[k], a[k], a[j]], [a[j], b[j], b[k]]])
    return join([scalp, select(part, locks)])


def comb(part):
    # 原版的 953 缕独立细线在缩小时会切出黑色折线。以贴着额角、鬓角和
    # 后颈的发帽为底，沿梳理方向把发束直接塑在同一张连续的曲面上。
    columns, rows = 160, 38
    scalp = part[0][:26*112].reshape(26, 112, 3).astype(float)
    scalp = gaussian_filter(scalp, (.56, 1.75, 0.), mode=("nearest", "wrap", "nearest"))
    scalp[0] = scalp[0].mean(0)
    t, u = np.meshgrid(np.arange(1, rows+1)/rows, np.arange(columns)/columns, indexing="ij")
    wrap = np.pad(scalp, ((0, 0), (3, 3), (0, 0)), mode="wrap")
    p = np.stack([map_coordinates(a, [25*t, 112*u+3.], mode="nearest")
                  for a in wrap.transpose(2, 0, 1)], axis=-1)
    a = (u-.5)*np.pi*2.
    front = .5+.5*np.cos(a)
    # 大束从左额角斜向右后方，短发顺耳廓向下。冠顶和根部淡出凹槽。
    parting = a+.72*(1.-t)*front+.13*np.sin(t*5.+a)+.038*np.sin(a*3.+t*7.)
    crest = 19.*parting+1.15*np.sin(4.*parting)+.6*np.cos(8.*parting+2.*t)
    groove = np.cos(crest)
    broad = .68*np.sin(7.*parting+.9)+.41*np.cos(11.*parting-3.*t)
    fade = np.sin(np.pi*t)**.63
    lift = fade*(1.08+.82*front+.075*groove+.34*broad)
    ray = p-[-1., 39., 0.]
    p += ray/np.linalg.norm(ray, axis=2, keepdims=True)*lift[..., None]
    p[:, :, 2] += 1.7*fade*front
    p[:, :, 1] += .52*fade*front*np.sin(6.*a-2.*t)
    x = np.vstack((scalp[0, 0], p.reshape(-1, 3)))
    # 发际线和耳上保留两鬓霜色，明暗跟随相同的旋向。
    temple = np.exp(-((np.abs(a)-1.37)/.49)**2)*t**3
    shade = .174+fade*(.036*groove+.026*broad)+.123*temple
    shade += .038*np.sin(2.*crest+np.sin(3.*a))*t
    color = np.empty((len(x), 4))
    color[:, :3] = np.r_[.174, shade.ravel()][:, None]*[1.02, .985, .955]
    color[:, 3] = 0.
    ring = np.arange(1, len(x)).reshape(rows, columns)
    after = np.roll(ring, -1, axis=1)
    f = np.vstack((np.column_stack((np.zeros(columns, int), ring[0], after[0])),
                   np.stack([ring[:-1], ring[1:], after[1:]], axis=2).reshape(-1, 3),
                   np.stack([ring[:-1], after[1:], after[:-1]], axis=2).reshape(-1, 3)))
    n = np.asarray(trimesh.Trimesh(x, f, process=False).vertex_normals)
    if n[0, 1] < 0:
        n = -n
    return x, n, np.tile([-1., 0.], (len(x), 1)), color, np.tile([6., .35], (len(x), 1)), f


HAIR_SHAPE = 312, 22, 5


def hair_cards(scalp):
    # 刘海、两鬓及冠顶各有一组梳理路径。把冠顶展成极坐标圆盘，越过
    # 头顶的长发也能取连续切向，避免绕着极点回旋。
    rng = np.random.default_rng(2145)
    count, rows, cols = HAIR_SHAPE
    progress = np.linspace(0., 1., rows)[None, :, None]
    cross = np.linspace(-1., 1., cols)[None, None, :]
    source = scalp[0][1:].reshape(38, 160, 3)
    side = (2*(np.arange(count)%2)-1)[:, None, None]
    lead = np.arange(count)[:, None, None] < 108
    crown = np.arange(count)[:, None, None] >= 232

    def noise(a, b):
        return rng.uniform(a, b, (count, 1, 1))

    def unit(v):
        return v / np.maximum(1e-9, np.linalg.norm(v, axis=-1, keepdims=True))

    def smooth(v):
        extended = np.pad(v, ((0, 0), (9, 9), (0, 0)), mode="reflect", reflect_type="odd")
        return gaussian_filter1d(extended, 2.55, axis=1)[:, 9:-9]

    start = .08+side*np.where(lead, noise(-.045, 1.47), noise(.05, 2.95))
    line = np.where(lead, noise(.82, .995), noise(.41, .82))
    front = np.clip(1.-np.abs(start)/1.98, 0., 1.)
    end = np.clip(line+noise(.27, .47)*(1.-2.5*front), .18, .984)
    arc = np.sin(progress*np.pi)
    sweep = np.minimum(noise(.71, 1.24), 3.2-np.abs(start))
    angle = start+side*(progress*sweep-.078*arc*sweep)
    t = line+(end-line)*progress-arc*noise(.05, .11)
    # 展开半径随头顶到发际线的距离变化，保持越过发旋时的间距。
    dx = noise(.22, .48)*(1.-progress)-noise(.24, .59)*progress
    dz = .035+side*(noise(.005, .26)*(1.-progress)+noise(.02, .42)*progress+.045*arc)
    angle = np.where(crown, np.arctan2(dz, dx), angle)
    t = np.where(crown, np.hypot(dx, dz)/(1.-.5*np.cos(angle)), t)
    q = (angle[..., 0]/(2*np.pi)+.5)*160.
    idx = [np.clip(t[..., 0]*38.-1., 0., 37.), (q % 160)+3.]
    src = np.pad(source, ((0, 0), (3, 3), (0, 0)), mode="wrap")
    curve = smooth(np.stack([map_coordinates(channel, idx, mode="nearest")
                             for channel in src.transpose(2, 0, 1)], axis=-1))
    # 只从发帽取中心轨迹。沿光顺后的曲线铺设横截面，根梢埋进底层，
    # 不让发帽上的细小明暗沟槽影响发束的轮廓和高光。
    ray = unit((curve-[-1., 39., 0.])/[29.**2, 32.**2, 23.**2])
    lift = noise(1., 1.94)*(.67+.53*np.where(crown, 1., front))*arc-.4*(1.-arc)**2
    curve = smooth(curve+ray*lift)
    segments = unit(np.diff(curve, axis=1))
    turns = np.sum(segments[:, 1:]*segments[:, :-1], axis=-1)
    assert turns.min() > np.cos(np.deg2rad(15.)), "发束出现尖折"
    tangent = unit(np.gradient(curve, axis=1))
    across = unit(np.cross(ray, tangent))
    normal = unit(np.cross(tangent, across))
    taper = .045+.82*arc+.46*(1.-progress)**2
    width = noise(.56, 1.26)*taper
    p = (curve[:, :, None]+across[:, :, None]*(width*cross)[..., None]
         -normal[:, :, None]*(.24*width*cross**2)[..., None])
    n = unit((.4*ray+.6*normal)[:, :, None]+.27*across[:, :, None]*cross[..., None])
    silver = np.where(crown, .0, np.exp(-((np.abs(start)-1.34)/.6)**2)*line**2)
    shade = .155+noise(.0, .175)**1.25+.12*silver
    tone = shade*(1.-.20*cross**2+.06*arc+noise(-.09, .09)*cross)
    color = np.column_stack((tone.ravel()[:, None]*[1.01, .99, .975], np.zeros(tone.size)))
    points = np.arange(tone.size).reshape(count, rows, cols)[:, :-1, :-1].ravel()
    f = np.vstack((np.column_stack((points, points+cols, points+cols+1)),
                   np.column_stack((points, points+cols+1, points+1))))
    p, n = p.reshape(-1, 3), n.reshape(-1, 3)
    a, b, c = p[f].transpose(1, 0, 2)
    assert (np.sum(np.cross(b-a, c-a)*n[f].mean(1), axis=1) > 0.).all(), "发束截面翻折"
    return p, n, np.tile([-1., 0.], (tone.size, 1)), color, np.tile([6., .35], (tone.size, 1)), f


def auricle(part):
    # 用原耳廓的全部采样点。耳轮和耳甲腔距离很近，法线只在有共边的
    # 一圈邻点之间平均，不跨空隙，保留耳轮翻卷及两侧的独立轮廓。
    x, n, u, c, b, f = part
    i, j = f.ravel(), f[:, [1, 2, 0]].ravel()
    edges = coo_matrix((np.ones(len(i)), (i, j)), shape=(len(n),)*2)
    edges = (edges + edges.T).tocsr()
    degree = np.asarray(edges.sum(axis=1))
    for _ in range(2):
        n = .55*n + .45*((edges @ n)/degree)
        n /= np.linalg.norm(n, axis=1, keepdims=True)
    return x, n, u, c, b, f


def align_normals(part):
    # 腰头封口及腰带端盖有少数顶点的法线与所有邻面相反。仅在原有索引
    # 上校正方向，不按空间位置合并顶点，以免抹掉端盖与侧边的硬边。
    x, n, u, c, b, f = part
    a, v, w = x[f].transpose(1, 0, 2)
    outward = np.cross(w-a, v-a)
    dots = np.sum(outward[:, None]*n[f], axis=2)
    flip = np.unique(f[dots < 0.])
    assert not np.isin(f[dots > 0.], flip).any()
    n = n.copy()
    n[flip] *= -1.
    assert (np.sum(outward*n[f].mean(axis=1), axis=1) > 0.).all()
    return x, n, u, c, b, f


def detail_mesh(name, part):
    if name == "Skull":
        return keeper_face_shape.sculpt(*part, detail=True)
    if name == "Salt":
        return comb(part)
    if name == "Auricle":
        return auricle(part)
    if name.startswith("Boot") or name in {"Glasses", "Copper", "Mend", "Waistband", "Palm",
                                          "Pelvis.surface6", "Sleeve-1.surface2", "Sleeve1.surface2"}:
        return part
    # 将面数优先给领口的卷边和手指，金属饰件保留硬边的两套法线。
    budgets = {
        "Layers": {3040: 2410, 2016: 1660, 960: 634, 768: 600, 476: 156},
        "Straps": {5700: 1700, 476: 230}, "CarryLoop": {1600: 650, 476: 160},
        "Concert": {7600: 2600, 256: 142, 40: 32},
    }
    if name in budgets:
        return join([reduce_surface(select(part, f), budgets[name][len(f)])
                     for f in components(part) if len(f) in budgets[name]])
    budget = {"Spine": 9600, "Arm": 4050, "Sleeve": 3750, "Pelvis": 5200,
              "Leg": 4620, "Thigh": 3510, "CanvasPack": 2350, "Satchel": 2350}
    return reduce_surface(part, budget[name.split(".")[0].rstrip("-1")])


def simplify(name, part):
    if name == "Skull":
        return keeper_face_shape.sculpt(*part)
    if name.startswith("Boot"):
        return boot(part)
    if name == "Glasses":
        return glasses(part)
    if name == "Salt":
        return hair(part)
    if name == "Waistband":
        return part
    if name.endswith(".surface2") and name.startswith("Sleeve"):
        return fittings(part, 8)
    if name == "Pelvis.surface6":
        return fittings(part, 4)
    # 铜丝、覆层及包带分件减面。细小针脚不单独占用 UV 岛。
    budgets = {
        "Layers": {3040: 120, 2016: 66, 960: 38, 768: 56, 476: 10},
        "Straps": {5700: 138, 476: 18}, "CarryLoop": {1600: 54, 476: 14},
        "Concert": {7600: 150, 256: 14}, "Copper": {144: 20}, "Auricle": {9464: 150},
    }
    if name in budgets:
        return join([reduce_surface(select(part, f), budgets[name][len(f)])
                     for f in components(part) if len(f) in budgets[name]])
    if name == "Mend":
        # 交替保留凸起的补线，让两侧仍可见粗针脚。
        return join([reduce_surface(select(part, f), 6) for f in list(components(part))[::2]])
    budget = {"Spine": 760, "Arm": 340, "Sleeve": 342, "Palm": 480, "Pelvis": 520,
              "Leg": 370, "Thigh": 380, "CanvasPack": 240, "Satchel": 240}
    return reduce_surface(part, budget[name.split(".")[0].rstrip("-1")])


def orient(x, n, faces):
    # 按几何位置判断邻接，而不合并硬边两侧的法线、贴图与材质。相邻面沿
    # 共用边反向遍历，整块的朝向再由原法线决定，避开褶皱处的单面误翻。
    _, first, ids = np.unique(x.round(5), axis=0, return_index=True, return_inverse=True)
    mesh = trimesh.Trimesh(x[first], ids[faces], process=False)
    if not mesh.is_winding_consistent:
        trimesh.repair.fix_winding(mesh)
        reverse = mesh.faces[:, 0] != ids[faces[:, 0]]
        faces[reverse] = faces[reverse, ::-1]
    a, p, q = x[faces].transpose(1, 0, 2)
    weight = (np.cross(p-a, q-a)*n[faces].mean(1)).sum(1)
    edges = mesh.face_adjacency
    graph = coo_matrix((np.ones(len(edges)), edges.T), shape=(len(faces),)*2)
    groups = connected_components(graph, directed=False)[1]
    reverse = np.bincount(groups, weights=weight)[groups] > 0
    faces[reverse] = faces[reverse, ::-1]
    weld = ids[faces]
    all_edges = weld[:, [0, 1, 1, 2, 2, 0]].reshape(-1, 2)
    assert np.unique(all_edges, axis=0).shape[0] == len(all_edges), "相邻面绕序冲突"
    return faces


def clean(part):
    x, n, u, c, b, f = part
    length = np.linalg.norm(n, axis=1)
    assert (length > 1e-7).all()
    n = n/length[:, None]
    a, p, q = x[f].transpose(1, 0, 2)
    cross = np.cross(p-a, q-a)
    keep = np.linalg.norm(cross, axis=1) > 1e-7
    unique = np.unique(np.sort(f, axis=1), axis=0, return_index=True)[1]
    keep &= np.isin(np.arange(len(f)), unique)
    assert keep.any()
    return select((x, n, u, c, b, f), orient(x, n, f[keep]))


def uv_intersections(triangles):
    # 包围盒扫描后，再用六条边的法向做分离轴检测。允许共享边和顶点，
    # 同一个 UV 岛内部折叠也要报错，否则眼睑和袖口的暗部会重复采色。
    tris = np.asarray(triangles, float)*2048.
    lo, hi = tris.min(1), tris.max(1)
    order = np.argsort(lo[:, 0])
    stops = np.searchsorted(lo[order, 0], hi[order, 0])
    pairs, issues = [], []
    for i, end in enumerate(stops):
        a, b = order[i], order[i+1:end]
        hits = b[(lo[b, 1] < hi[a, 1]) & (hi[b, 1] > lo[a, 1])]
        pairs.extend((a, j) for j in hits)
    if not pairs:
        return issues
    for start in range(0, len(pairs), 20000):
        block = np.asarray(pairs[start:start+20000])
        a, b = tris[block.T]
        edges = np.concatenate((a-np.roll(a, 1, axis=1), b-np.roll(b, 1, axis=1)), axis=1)
        axes = edges[:, :, [1, 0]]*[1., -1.]
        u, v = (np.einsum("ijk,ilk->ijl", pair, axes) for pair in (a, b))
        overlap = np.minimum(u.max(1), v.max(1))-np.maximum(u.min(1), v.min(1))
        bad = block[(overlap > 1e-8).all(1)]
        issues.extend(bad)
    return issues


def check_uv(triangles):
    issues = uv_intersections(triangles)
    if issues:
        raise ValueError(f"UV 三角形重叠 {issues[:4]}")


def strip_uv(part, name):
    # 头发和胡茬都有固定的生长方向，按根至梢的距离直接铺开。相邻贴片
    # 的有效像素之间始终隔开八个纹素，避免缩放时颜色渗入相邻的发束。
    if name == "Salt":
        count, rows, cols = HAIR_SHAPE
        start, across, width, height = 1596, 156, 13, 46
    else:
        count, rows, cols = 4000, 4, 2
        start, across, width, height = 1688, 170, 12, 15
    assert len(part[0]) == count*rows*cols
    k, v, u = np.indices((count, rows, cols))
    x = (2048-across*width)/2.+(k%across)*width+4.+u*(width-8.)/(cols-1)
    y = start+(k//across)*height+4.+v*(height-8.)/(rows-1)
    return np.column_stack((x.ravel(), y.ravel()))/2048.


def unpack(part, layout, detail, offset):
    src, indices, uv = layout
    assert len(indices) == len(part[-1]) and np.isfinite(uv).all()
    assert uv.min() >= 0. and uv.max() <= 1.
    f = indices[:, ::-1].astype(np.int32)
    if not detail:
        uv = (uv*(2048.-12.)+6.)/2048.
    else:
        uv = (uv*[2036., 1536.]+6.)/2048.
        # 个别高曲率凹面在参数化时向岛内回折。把冲突最多的面重新展开
        # 到预留的窄条，其余的面及几何法线保持原样。
        issues = np.asarray(uv_intersections(uv[f]))
        while len(issues):
            i = np.bincount(issues.ravel()).argmax()
            issues = issues[~(issues == i).any(axis=1)]
            if offset >= 48:
                raise ValueError("需重新分配局部展开区域")
            src = np.r_[src, src[f[i]]]
            f[i] = len(uv)+np.arange(3)
            patch = np.array([[7., 7.], [34., 7.], [7., 40.]])+[42*offset, 1548]
            uv = np.vstack((uv, patch/2048.))
            offset += 1
    return (*(channel[src] for channel in part[:-1]), uv, f), offset


def build(folder, out, detail=False):
    data = json.loads((folder/"standing.json").read_text(encoding="utf8"))
    nodes = data["actors"][0]["nodes"]
    atlas = xatlas.Atlas()
    parts = {}
    cards = {}
    body = 0
    for i, entry in enumerate(nodes):
        if "mesh" not in entry:
            continue
        name = entry["name"]
        source = read(folder, data, entry["mesh"])
        part = detail_mesh(name, source) if detail else simplify(name, source)
        if detail and name == "Skull":
            beard = part[2][:, 0] == 8.
            mask = beard[part[-1]].all(axis=1)
            cards[i] = clean(select(part, part[-1][mask]))
            part = select(part, part[-1][~mask])
        if detail and name == "Salt":
            cards[i] = clean(hair_cards(part))
        part = clean(part)
        if detail and name in {"Pelvis.surface2", "Waistband"}:
            part = align_normals(part)
        x, n, u, c, b, f = part
        assert all(np.isfinite(stream).all() for stream in part)
        parts[i] = part
        count = len(f)+(len(cards[i][-1]) if i in cards else 0)
        if name != "Skull":
            body += count
        print(i, name, count, flush=True)
        # 只在展开时调整密度，图集不会改变 Godot 里的关节尺度。
        scale = {"Skull": 2.3, "Salt": 1.4, "Auricle": 1.7, "Palm": 1.45,
                 "Glasses": 2., "CanvasPack.surface0": 1.6}.get(name, 1.)
        if detail:
            scale = {"Skull": 4.1, "Salt": 1.9, "Auricle": 2.65}.get(name, scale)
        atlas.add_mesh(np.asarray(x*scale, np.float32), np.asarray(f[:, ::-1], np.uint32),
                       np.asarray(n, np.float32))
    total = sum(len(p[-1]) for p in [*parts.values(), *cards.values()])
    print("Body:", body, "Total:", total, flush=True)
    if detail:
        assert 100000 <= total < 225000
    else:
        assert 10400 <= body <= 10750 and total <= 15000
    options = xatlas.PackOptions()
    options.resolution = 2048
    options.padding = 8 if detail else 7
    chart = xatlas.ChartOptions()
    chart.normal_deviation_weight = 2.5
    atlas.generate(chart, options)
    print("Atlas:", atlas.width, atlas.height, atlas.chart_count, atlas.utilization)
    assert atlas.atlas_count == 1
    assert options.padding*min(2036./atlas.width, (1536. if detail else 2036.)/atlas.height) >= 4.
    packed = {}
    offset = 0
    for j, (i, part) in enumerate(parts.items()):
        packed[i], offset = unpack(part, atlas[j], detail, offset)
        name = nodes[i]["name"]
        if i in cards:
            card = cards[i]
            packed[i] = join([packed[i], (*card[:-1], strip_uv(card, name), card[-1])])
        tex, idx = packed[i][-2:]
        a, b, c = tex[idx].transpose(1, 0, 2)
        signed = (b[:, 0]-a[:, 0])*(c[:, 1]-a[:, 1])-(c[:, 0]-a[:, 0])*(b[:, 1]-a[:, 1])
        assert (np.abs(signed) > 0.).all(), "UV 面退化"
        if detail and name == "Skull":
            area = np.abs(signed[:len(part[-1])]).sum()*2048**2*.5
            print(f"Skull: {area:.0f} texels", flush=True)
            assert area >= 450000
    print("Repacked:", offset, flush=True)
    check_uv(np.vstack([part[-2].astype("<f4")[part[-1]] for part in packed.values()]))
    out.mkdir(exist_ok=True, parents=True)
    dest = out/"keeper.bin"
    with dest.with_suffix(".tmp").open("wb") as stream:
        stream.write(struct.pack("<I", len(parts)))
        for node, part in packed.items():
            stream.write(struct.pack("<III", node, len(part[0]), part[-1].size))
            for channel in part[:-1]:
                stream.write(np.asarray(channel, "<f4").tobytes())
            stream.write(np.asarray(part[-1], "<i4").tobytes())
    dest.with_suffix(".tmp").replace(dest)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--detail", action="store_true", help="提升脸部贴图密度及全身网格精度")
    args = parser.parse_args()
    build(args.source, args.out, args.detail)
