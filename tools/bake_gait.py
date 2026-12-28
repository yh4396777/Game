"""Extract model-independent gait tracks from CMU subject 02 (NumPy, offline only)."""
from pathlib import Path
import argparse
import re
import numpy as np


def rotation(xyz):
    """ASF axis XYZ with column vectors, angles in degrees."""
    x, y, z = np.deg2rad(xyz)
    s, c, t, d, u, e = np.sin(x), np.cos(x), np.sin(y), np.cos(y), np.sin(z), np.cos(z)
    return np.array([[e*d, e*t*s-u*c, e*t*c+u*s], [u*d, u*t*s+e*c, u*t*c-e*s], [-t, d*s, d*c]])


def capture(folder, clip):
    skeleton = (folder / "02.asf").read_text(encoding="ascii")
    parents, bones = {}, {}
    for row in skeleton.split(":hierarchy")[1].splitlines():
        if len(row.split()) > 1:
            joint, *children = row.split()
            parents.update(dict.fromkeys(children, joint))
    for block in skeleton.split(":bonedata")[1].split(":hierarchy")[0].split("begin")[1:]:
        props = {a[0]: a[1:] for a in map(str.split, block.splitlines()) if a}
        axis = rotation(np.array(props["axis"][:3], float))
        bone = np.array(props["direction"], float) * float(props["length"][0])
        dofs = ["xyz".index(name[1]) for name in props.get("dof", [])]
        name = props["name"][0]
        bones[name] = parents[name], axis, bone, dofs

    data = (folder / f"02_{clip:02d}.amc").read_text(encoding="ascii")
    frames = []
    for frame in re.split(r"(?m)^\d+\s*$", data)[1:]:
        raw = {a[0]: np.array(a[1:], float) for a in map(str.split, frame.splitlines()) if a}
        angles = {"root": rotation(raw["root"][3:])}
        points = {"root": raw["root"][:3]}
        for name, (parent, axis, bone, dofs) in bones.items():
            xyz = np.zeros(3)
            if dofs:
                xyz[dofs] = raw[name]
            angles[name] = angles[parent] @ axis @ rotation(xyz) @ axis.T
            points[name] = points[parent] + angles[name] @ bone
        frames.append(points)
    return {name: np.stack([pose[name] for pose in frames]) for name in frames[0]}


def incline(p, parent, child, sign=1):
    v = (p[child] - p[parent]) * sign
    return np.arctan2(v[:, 2], v[:, 1])


def yaw(p, joint):
    v = p["l"+joint] - p["r"+joint]
    return np.arctan2(v[:, 2], v[:, 0])


def track(frames, values, periodic=True):
    # Low pass with a five-frame binomial kernel before reducing to 32 keys.
    smooth = np.convolve(values, [1/16, 4/16, 6/16, 4/16, 1/16], mode="same")
    keys = np.interp(frames, np.arange(len(values)), smooth)
    if periodic:
        keys -= np.linspace(0, keys[-1] - keys[0], len(keys))
        return keys[:-1]
    return keys


def cycle(p, start, end):
    frames = np.linspace(start, end, 33)
    lean = incline(p, "root", "thorax")
    values = [p["root"][:, 1], lean, yaw(p, "hipjoint"), yaw(p, "clavicle"),
              incline(p, "thorax", "head") - lean]
    for side in ("l", "r"):
        arm = incline(p, side+"clavicle", side+"humerus", -1)
        fore = incline(p, side+"humerus", side+"radius", -1)
        values.extend([arm - lean, fore - arm, p[side+"tibia"][:, 1]])
    keys = np.array([track(frames, data) for data in values])
    keys[0] = (keys[0] - keys[0].max()) * 14
    for row in (2, 3, 4):
        keys[row] -= keys[row].mean()
    for row in (7, 10):
        keys[row] -= keys[row].min()
        keys[row] /= keys[row].max()
    return keys.T


def balance(p, start, end):
    """Root travel relative to a constant-speed track, plus coronal and sagittal angles."""
    frames = np.linspace(start, end, 33)
    root = p["root"]
    scale = 421. / np.median(p["head"][:, 1] - p["ltibia"][:, 1])
    # Remove camera-space translation before sampling the residual pelvic arc.
    velocity = (root[end] - root[start]) / (end - start)
    residual = root - root[start] - np.outer(np.arange(len(root))-start, velocity)
    axis = p["lhipjoint"] - p["rhipjoint"]
    roll = np.arctan2(axis[:, 1], axis[:, 0])
    lean = incline(p, "root", "thorax")
    curves = [residual[:, 2]*scale, residual[:, 0]*scale, roll, lean]
    data = np.array([track(frames, values) for values in curves])
    data -= data.mean(axis=1, keepdims=True)
    # Pair opposite steps. Only lateral translation and roll change sign.
    return ((data + np.roll(data, 16, axis=1)*np.array([[1], [-1], [-1], [1]]))*.5).T


def stoop(p):
    frames = np.r_[np.linspace(24, 144, 17), np.linspace(144, 266, 17)[1:]]
    keys = [track(frames, arr, False) for arr in
            (incline(p, "root", "thorax"), -p["root"][:, 1])]
    for v in keys:
        v -= np.linspace(v[0], v[-1], len(v))
        v[:] = np.maximum(0, v / v.max())
    return np.array(keys).T


def bake(folder):
    out = ["extends RefCounted", "## CMU 02_01, 02_03, 02_06. Regenerate via tools/bake_gait.py.",
           "## pelvis height, torso pitch, hip/shoulder yaw, head pitch, then arm, elbow, ankle lift per side."]
    walk = capture(folder, 1)
    for name, keys in (("WALK", cycle(walk, 130, 262)),
                       ("BALANCE", balance(walk, 130, 262)),
                       ("RUN", cycle(capture(folder, 3), 50, 144)),
                       ("SCOOP", stoop(capture(folder, 6)))):
        out.append(f"const {name} := [")
        for row in keys:
            out.append("\t[" + ", ".join(f"{v:.5f}" for v in row) + "],")
        out.append("]")
    return "\n".join(out) + "\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, help="02.asf, 02_01.amc, 02_03.amc, 02_06.amc")
    root = Path(__file__).resolve().parents[1]
    result = root / "game/world/gait_keys.gd"
    result.write_bytes(bake(parser.parse_args().folder).encode("utf-8"))
