"""老雷头部塑形。坐标沿用 Skull，朝向 -X，Z=0 为正中矢状面。

输入及输出均为 Godot 顶点、法线、材质标记、顶点色、取色坐标和顺时针三角面。
依赖 numpy、scipy、trimesh 和 fast_simplification。
"""
import fast_simplification
import numpy as np
from scipy.sparse import coo_matrix, diags
from scipy.sparse.linalg import spsolve
from scipy.spatial import cKDTree
import trimesh


def _ramp(a, b, x):
    t = np.clip((x-a)/(b-a), 0., 1.)
    return t*t*(3.-2.*t)


def _shape(points):
    p = points.copy()
    x, y, z = points.T
    a = np.abs(z)
    front = _ramp(-12., -24., x)

    def field(width, height, at, level):
        return front*np.exp(-((a-at)/width)**2-((y-level)/height)**2)

    # 眉头稍抬，眉弓前突，下缘留出眼窝。眼睑围绕眼球中心扩张，
    # 避开鼻根。眼线、上睑折痕、下睑凸缘分别成形。
    p[:, 1] += .95*field(6., 3.6, 3., 39.9)
    p[:, 0] -= .78*field(6.8, 1.96, 9., 40.5-.024*(a-8.)**2)
    lid = _ramp(6.7, 3.3, abs(a-8.28))*_ramp(4., 1.1, abs(y-35.5))*front
    p[:, 2] += .092*(z-np.sign(z)*8.28)*lid
    p[:, 1] += .18*(y-35.5)*lid
    p[:, 0] += (.21*field(3.8, .48, 8.45, 37.8-.068*(a-8.)**2)
                -.23*field(3.6, .48, 8.45, 36.43-.063*(a-8.)**2)
                -.20*field(3.5, .68, 8.45, 33.3+.062*(a-8.)**2))

    # 颧弓接到颊脂垫，保留口角外的浅沟，不移动太阳穴及鬓角。
    p[:, 0] -= (.92*field(5.35, 3.3, 12.6, 26.1+.20*a)
                +1.05*field(4.8, 5.6, 11.4, 21.3)
                +.36*field(2.8, 3.6, 8., 19.))
    p[:, 2] += np.sign(z)*.57*field(4.3, 5.7, 14.5, 21.4)

    # 从眉间到鼻尖用连续的直鼻梁，鼻翼根部向内收，不挤合左右鼻孔。
    bridge = _ramp(25., 28., y)*_ramp(38., 35., y)*field(2.75, 12., 0., 31.)
    p[:, 0] += bridge*(-29.95+.544*(y-35.)-x)*.83*_ramp(-27., -29., x)
    p[:, 0] += .27*field(1.03, 1.28, 4.85, 24.1)-.31*field(2.8, 2.05, 0., 25.45)

    # 口裂两端从下垂拉回中性，保留人中与下唇的高光转折。
    line = 15.1-.021*a*a
    p[:, 1] += 1.20*field(3.6, 3.1, 7.4, 14.5)
    p[:, 1] -= .33*(y-line)*field(8.1, 1.32, 0., line)
    p[:, 0] -= .27*field(5.9, .88, 0., 13.8)+.39*field(2.6, 2.2, 7.3, 15.1)
    return p


def _portrait(points):
    """近景版保留眼睑与唇缘的内外表面。下巴向下颌角圆滑过渡。"""
    p = _shape(points)
    x, y, z = p.T.copy()
    a = np.abs(z)
    front = _ramp(-15., -25., x)

    def field(at, level, width, height):
        return front*np.exp(-((a-at)/width)**2-((y-level)/height)**2)

    # 上睑沿角膜转折，保留清楚的睑缘。下睑包住眼球底部，收淡过深的眼袋。
    arc = (a-8.3)**2
    p[:, 1] += (.32*field(8.3, 36.15-.065*arc, 4.55, 1.03)
                +.21*field(8.3, 33.62+.068*arc, 4.45, .91))
    p[:, 0] += (.14*field(8.3, 36.85-.063*arc, 4.8, .91)
                -.19*field(8.3, 33.91+.055*arc, 4.4, .57)
                +.11*field(8.3, 32.1+.054*arc, 5., 1.27))

    # 轻合两唇。上唇弓、下唇珠与口角分开过渡，收去尖锐的侧面折角。
    line = 15.1+.18*_ramp(4., 8., a)
    p[:, 1] -= .35*(y-line)*field(0., line, 8.4, 1.5)
    p[:, 1] -= .29*field(7., 15.4, 2.7, 2.5)
    p[:, 0] += (.24*field(0., 16.7, 5.2, 1.3)+.27*field(0., 13.8, 5., 1.14)
                -.33*field(0., 15.15, 6.7, .55))
    # 下颏最前点后收并向两侧分散，颏下曲线圆润地接入颈部，保留唇下沟。
    p[:, 0] += (1.05*field(0., 6.28, 5.8, 2.52)
                -.43*field(2.6, 9.64, 5.8, 1.94)
                -.36*field(8.3, 8.9, 5., 3.1))
    p[:, 1] -= .53*field(3.4, 4.8, 6.2, 2.55)*_ramp(-32., -28., x)
    p[:, 2] += np.sign(z)*.35*field(6.2, 7.2, 3.9, 3.6)
    return p


def _fair(p, faces):
    """光顺耳根覆盖的旧耳廓及下颏，在嘴唇、鼻翼和眼睑处停止。"""
    a, b = faces.ravel(), faces[:, [1, 2, 0]].ravel()
    edges = coo_matrix((np.ones(len(a)), (a, b)), shape=(len(p),)*2)
    edges = (edges+edges.T).tocsr()
    edges.data[:] = 1.
    degree = np.asarray(edges.sum(axis=1))
    # 耳廓已独立制作，原头壳仍有挤向内侧的多层折面。固定接缝的外圈，
    # 在圈内求平滑曲面，防止耳屏后方的折面反向。
    x, y, z = p.T.copy()
    patch = (np.abs(x) < 6.) & (y > 19.) & (y < 41.) & (z > 15.)
    lap = diags(degree[:, 0])-edges
    q = spsolve(lap[patch][:, patch], edges[patch][:, ~patch] @ p[~patch])
    blend = _ramp(6., 3., abs(x[patch]))*_ramp(19., 24., y[patch])*_ramp(41., 35., y[patch])
    q[:, 2] += .32*(17.8-q[:, 2])*blend
    p[patch] = q
    jaw = _ramp(13., 8., y)*_ramp(0., 4., y)*_ramp(-18., -27., x)
    # 只平滑顶点在法线方向的起伏，保留低密度面片与中线上的采样位置。
    normal = trimesh.Trimesh(p, faces, process=False).vertex_normals
    for _ in range(4):
        delta = edges @ p/degree-p
        diff = np.sum(delta*normal, axis=1)
        p += (.33*jaw*diff)[:, None]*normal
        p[z == 0., 2] = 0.
    return p


def _transfer(source, faces, attrs, sample):
    """按原面片重心坐标回采肖像、眨眼和皮肤混合数据，避免近邻量化。"""
    # 由最近顶点找相邻三角形。即使在上眼睑，候选也包含原来的褶皱面。
    mesh = trimesh.Trimesh(source, faces, process=False)
    nearby = cKDTree(source).query(sample, k=6)[1]
    candidates = mesh.vertex_faces[nearby].reshape(len(sample), -1)
    n, k = candidates.shape
    tri = source[faces[candidates.ravel()]]
    delta = trimesh.triangles.closest_point(tri, np.repeat(sample, k, axis=0))
    delta = delta.reshape(n, k, 3)
    dist = np.linalg.norm(delta-sample[:, None], axis=-1)
    dist[candidates < 0] = np.inf
    hit = np.arange(n), dist.argmin(axis=1)
    ids = faces[candidates[hit]]
    bary = trimesh.triangles.points_to_barycentric(source[ids], delta[hit])
    return np.einsum('ij,ijk->ik', bary, attrs[ids])


def _weld(points, faces, mask, radius):
    """焊合切面极短的边和眼球两极原有的小孔，不能跨过嘴唇或眼睑。"""
    near = np.flatnonzero(mask)
    pairs = near[cKDTree(points[near]).query_pairs(radius, output_type='ndarray')]
    idx = np.arange(len(points))
    for a, b in pairs:
        if idx[a] != idx[b]:
            idx[idx == idx[b]] = idx[a]
    _, inv = np.unique(idx, return_inverse=True)
    v = np.column_stack([np.bincount(inv, a) for a in points.T])/np.bincount(inv)[:, None]
    v[np.unique(inv[points[:, 2] == 0]), 2] = 0.
    remap = inv[faces]
    return v, remap[np.all(remap != np.roll(remap, 1, axis=1), axis=1)]


def _half(source, faces, budget, skin):
    # 适当压缩被头发覆盖的后脑在简化器里的尺度，将面数优先分给五官。
    p = source.copy()
    if skin:
        p[:, 0] -= .45*np.maximum(0., p[:, 0]+16.)
    else:
        p, faces = _weld(p, faces, np.abs(p[:, 0]+23.1) > 4.44, .015)
    p, faces = fast_simplification.simplify(p, faces, target_count=budget, agg=5.)
    if skin:
        p[:, 0] += (.45/.55)*np.maximum(0., p[:, 0]+16.)
        p, faces, _ = trimesh.intersections.slice_faces_plane(p, faces, [0, 0, 1], [0, 0, 0])
        p[np.abs(p[:, 2]) < 1e-7, 2] = 0.
        p, faces = _weld(p, faces, p[:, 2] < .04, .09)
        faces = faces[(p[faces, 2] > 0).any(axis=1)]
    mesh = trimesh.Trimesh(p, faces)
    trimesh.repair.fix_winding(mesh)
    # trimesh 法线使用逆时针约定。朝外定向后仅在最终输出时反转。
    if mesh.volume < 0:
        mesh.invert()
    return mesh.vertices.copy(), mesh.faces.copy()


def _pair(p, f, attr):
    p[np.abs(p[:, 2]) < 1e-7, 2] = 0.
    side = p[:, 2] > 0.
    mirror = np.arange(len(p))
    mirror[side] = len(p)+np.arange(side.sum())
    other = attr[side].copy()
    other[:, -2] = 1.-other[:, -2]
    attr[~side, -2] = .5
    return (np.vstack((p, p[side]*[1., 1., -1.])),
            np.vstack((f, mirror[f[:, ::-1]])), np.vstack((attr, other)))


def _unit(v):
    return v/np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1.e-12)


def _roots(p, n, uv, f, rng, count):
    """按真实皮肤面积布置须根。筛掉脸内壁、鼻子、嘴唇和脖子。"""
    tri = p[f]
    a, b, c = tri.transpose(1, 0, 2)
    area = np.linalg.norm(np.cross(b-a, c-a), axis=1)
    valid = ((tri[:, :, 2].min(1) >= 0.) & (tri[:, :, 0].min(1) < -5.)
             & (tri[:, :, 1].max(1) > 1.) & (tri[:, :, 1].min(1) < 41.))
    area *= valid
    ids = f[rng.choice(len(f), size=64000, p=area/area.sum())]
    bary = rng.dirichlet(np.ones(3), len(ids))

    def sample(src):
        return np.einsum("ij,ijk->ik", bary, src[ids])

    roots, normal = sample(p), _unit(sample(n))
    x, y, z = roots.T
    # 口髭从人中两侧向嘴角逐渐展开。下唇两旁留出皮肤，唇下小撮与颏须相连。
    moustache = (_ramp(16.55, 17.45, y)*_ramp(21.15, 20.1, y+.21*z)
                 *_ramp(8.1, 6.3, z)*_ramp(-27.8, -29., x))
    chin = (_ramp(13.1, 11.6, y+1.24*np.exp(-((z-5.)/2.2)**2))
            *_ramp(11.2, 8.2, z)*_ramp(-23., -27., x))
    # 下颌向耳垂收窄。沿颧骨下缘缓慢淡出，鬓角只长到耳前。
    corner = _ramp(6.65, 9.8, z)
    upper = 15.9+.72*(z-8.)+.21*np.maximum(0., x+23.)
    cheek = corner*_ramp(upper+2., upper-1.25, y)
    sideburn = (_ramp(-19., -12., x)*_ramp(-5.7, -9.5, x)
                *_ramp(39., 34., y)*_ramp(16., 18., z))
    edge = 3.+.55*np.maximum(0., x+26.)
    jaw = np.maximum(cheek, sideburn)*_ramp(edge-.4, edge+1.7, y)*_ramp(-4., -7.5, x)
    weight = np.maximum.reduce((jaw, chin*1.25, moustache*1.63))
    outward = _unit(np.column_stack((x-3., -.42*np.maximum(0., 12.-y), z)))
    weight *= _ramp(.41, .77, (normal*outward).sum(1))*_ramp(1.55, 4., y)
    # 先按密度抽样，再剔除距离过近的须根，防止多束完全重合。
    candidates = rng.choice(len(ids), count*3, replace=False, p=weight/weight.sum())
    nearby = cKDTree(roots[candidates]).query_ball_point(roots[candidates], r=.27)
    keep = np.ones(len(candidates), bool)
    for i, group in enumerate(nearby):
        if keep[i]:
            keep[group] = False
            keep[i] = True
    chosen = candidates[keep][:count]
    if len(chosen) != count:
        raise ValueError("Not enough space for beard roots")
    return roots[chosen], normal[chosen], sample(uv)[chosen], moustache[chosen] > .01


def _beard(points, normals, attr, faces):
    """每片四对顶点，根部嵌进皮肤，两侧共享同一梳理方向与明暗。"""
    rng = np.random.default_rng(1937)
    count = 2000
    root, n, color_uv, lip = _roots(points, normals, attr[:, -2:], faces, rng, count)
    x, y, z = root.T
    temple = _ramp(-22., -11., x)
    chin = _ramp(13., 6., y)*_ramp(-23., -28., x)
    # 脸颊向前下方收拢，口髭向外梳，颏下沿着下颌的回弧逐渐转向。
    across = _unit(np.column_stack((n[:, 2], np.zeros(count), -n[:, 0])))
    down = np.cross(across, n)
    flow = -.48*_ramp(6., 14., z)+.24*temple+.12*chin
    flow[lip] = .36+.66*_ramp(.25, 4., z[lip])
    flow += rng.normal(0., .106, count)+.08*np.sin(.69*x+.95*z+.42*y)
    tangent = _unit(down+flow[:, None]*across)
    width_axis = np.cross(n, tangent)
    roll = rng.uniform(-.55, .55, count)
    width_axis = np.cos(roll[:, None])*width_axis+np.sin(roll[:, None])*n
    length = rng.uniform(1.50, 2.85, count)+.54*chin+.28*temple
    length[lip] = np.minimum(length[lip], (y[lip]-15.7)*1.22)
    width = rng.uniform(.26, .49, count)
    lift = rng.uniform(.34, .88, count)+.29*chin
    lift[lip] *= .84
    curl = rng.normal(.0, .123, count)
    # 根、中、梢的横向弯曲不等，面片整体从皮肤抬起，末端再轻轻回落。
    t = np.array([0., .32, .69, 1.])
    push = lift[:, None]*[0., .68, 1., .91]+[-.055, 0., 0., 0.]
    center = (root[:, None]+(length[:, None]*t)[:, :, None]*tangent[:, None]
              +push[:, :, None]*n[:, None]+(curl[:, None]*t*t)[:, :, None]*width_axis[:, None])
    span = .5*width[:, None]*[.73, 1., .74, .085]
    edge = span[:, :, None]*width_axis[:, None]
    v = np.stack((center-edge, center+edge), axis=2).reshape(-1, 3)
    # 法线兼顾毛流和皮肤大面，近景时两侧的柔和明暗给出圆弧。
    strand = _unit(np.gradient(center, axis=1))
    surface = _unit(np.cross(strand, width_axis[:, None]))
    mid = .65*surface+.35*n[:, None]
    edge = .16*width_axis[:, None]
    smooth = _unit(np.stack((mid-edge, mid+edge), axis=2).reshape(-1, 3))
    dye = rng.uniform(.60, 1., count)
    tag = np.tile(np.repeat(t, 2), count)
    paint = np.repeat(dye, 8)
    uv = np.repeat(color_uv, 8, axis=0)
    values = np.column_stack((np.full(len(v), 8.), tag, paint, paint, paint,
                              np.zeros(len(v)), uv))
    # 面片可能伸过正中线，按整片镜像。发根的取色轴也跟着翻转。
    strip = np.array([[0, 2, 1], [1, 2, 3], [2, 4, 3], [3, 4, 5], [4, 6, 5], [5, 6, 7]])
    idx = (np.arange(count)[:, None, None]*8+strip).reshape(-1, 3)
    other = values.copy()
    other[:, -2] = 1.-other[:, -2]
    return (np.vstack((points, v, v*[1., 1., -1.])),
            np.vstack((normals, smooth, smooth*[1., 1., -1.])),
            np.vstack((attr, values, other)),
            np.vstack((faces, len(points)+idx, len(points)+len(v)+idx[:, ::-1])))


def sculpt(xyz, normals, tags, rgba, uv2, faces, detail=False):
    """保留独立眼球和原始着色分区。近景版包含约两万面头部及两万四千面胡须。"""
    pieces = []
    for skin in (True, False):
        keep = (tags[:, 0] == 4) if skin else ((tags[:, 0] == 5) & (xyz[:, 2] > 0))
        src = np.asarray(xyz[keep], dtype=np.float64)
        idx = (np.cumsum(keep)-1)[faces[keep[faces].all(axis=1)]]
        attrs = np.column_stack((tags[keep], rgba[keep], uv2[keep]))
        if skin:
            src = _portrait(src) if detail else _shape(src)
        else:
            # 与眼睑同步放宽角膜，其前极仍在上睑后方。
            center = .5*(src.min(axis=0)+src.max(axis=0))
            src = center+(src-center)*[1., 1.09, 1.092]
            if detail:
                src[:, 1] -= .45
        budget = (18200 if skin else 1200) if detail else (3110 if skin else 228)
        p, f = _half(src, idx, budget, skin)
        attr = _transfer(src, idx, attrs, p)
        if detail and skin:
            p = _fair(p, f)
        pieces.append(_pair(p, f, attr))
    (head, h, skin), (eyes, e, eye) = pieces
    v = np.vstack((head, eyes))
    f = np.vstack((h, e+len(head)))
    attr = np.vstack((skin, eye))
    n = trimesh.Trimesh(v, f, process=False).vertex_normals
    low, high = (15000, 24000) if detail else (3450, 4050)
    if not low <= len(f) <= high or not np.isfinite(attr).all():
        raise ValueError(f"Skull geometry or UV error ({len(f)} triangles)")
    if detail:
        v, n, attr, f = _beard(v, n, attr, f)
    return (*(np.ascontiguousarray(a, np.float32) for a in
              (v, n, attr[:, :2], attr[:, 2:6], attr[:, 6:])),
            np.ascontiguousarray(f[:, ::-1], np.int32))
