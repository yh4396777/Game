"""py -3 tools/keeper_glb.py <export_keeper_motion 目录> <减面和烘焙目录>

将 keeper.bin、lei_2k.png 和同一批 standing.json 导出为独立 Lei.glb。
保留分件关节、背包、头发和步态的局部变换。依赖 numpy、scipy、Pillow。
"""
import argparse
import io
import json
from pathlib import Path
import struct

import numpy as np
from PIL import Image
from scipy.spatial.transform import Rotation


def read(path):
    with path.open("rb") as src:
        count, = struct.unpack("<I", src.read(4))
        for _ in range(count):
            node, n, k = struct.unpack("<III", src.read(12))
            channels = [np.fromfile(src, "<f4", n*d).reshape(n, d) for d in (3, 3, 2, 4, 2, 2)]
            faces = np.fromfile(src, "<i4", k).reshape(-1, 3)
            if faces.min() < 0 or faces.max() >= n:
                raise ValueError(f"Invalid indices on part {node}")
            # Godot 的前面为顺时针，glTF 为逆时针。两个坐标系都用右手系。
            yield node, (*channels, faces[:, ::-1])
        if src.read(1):
            raise ValueError("Unexpected data at the end of keeper.bin")


def atlas_orientation(png, geometry):
    pixels = np.asarray(Image.open(io.BytesIO(png)).convert("RGB"))
    if pixels.shape != (2048, 2048, 3):
        raise ValueError("Expected a 2048 x 2048 atlas")
    centers = np.vstack([uv[f].mean(1) for *_, uv, f in geometry.values()])
    if centers.min() < 0. or centers.max() >= 1.:
        raise ValueError("Triangle outside the atlas")
    x, y = (centers*2048).astype(int).T
    blank = [np.all(pixels[row, x] == 0, axis=1).mean() for row in (y, 2047-y)]
    if min(blank) > .05 or abs(blank[0]-blank[1]) < .05:
        raise ValueError(f"Atlas does not match mesh UVs ({blank})")
    print(f"Atlas samples without pigment: {min(blank):.2%}")
    return blank[1] < blank[0]


def curl(xyz, normal, tags, grip, faces):
    # GLB 不执行 anatomy.gdshaderinc。把行走时手指的微屈烘进手掌。
    def smooth(a, b, x):
        t = np.clip((x-a)/(b-a), 0., 1.)
        return t*t*(3.-2.*t)
    sign = 1 if tags[0, 0] < 6.5 else -1
    amount = grip[0 if sign == 1 else 1]
    thumb = smooth(.22, .9, tags[:, 1])
    wrist = smooth(8., 24., -xyz[:, 1])
    for pivot, weight in [((-31, -5*sign), 1.57*smooth(27., 35., -xyz[:, 1])),
                          ((-22, -3*sign), .66*wrist)]:
        angle = sign*amount*(1.-thumb)*weight
        c, s = np.cos(angle), np.sin(angle)
        for stream, origin in ((xyz, pivot), (normal, (0, 0))):
            y, z = (stream[:, 1:]-origin).T
            stream[:, 1] = c*y-s*z+origin[0]
            stream[:, 2] = s*y+c*z+origin[1]
    xyz += np.outer(thumb*wrist*amount, [7., 7.5, -9.*sign])
    # 关节两端的旋转权重不同，重算屈指后指缝内侧的切平面。
    a, b, c = xyz[faces].transpose(1, 0, 2)
    cross = np.cross(b-a, c-a)
    cross /= np.maximum(1.e-9, np.linalg.norm(cross, axis=1, keepdims=True))
    for _ in range(4):
        alignment = (cross*normal[faces].mean(1)).sum(1)
        mask = alignment < .02
        if not mask.any():
            return
        np.add.at(normal, faces[mask], ((.03-alignment[mask, None])*cross[mask])[:, None, :])
        normal /= np.linalg.norm(normal, axis=1, keepdims=True)


class Document:
    def __init__(self):
        self.data = bytearray()
        # Godot 重新载入 GLB 时会将以 Loop 结尾的动作设为循环播放。
        self.animation = dict(name="WalkLoop", channels=[], samplers=[])
        self.gltf = {
            "asset": {"version": "2.0", "generator": "Fog Harbor / keeper_glb.py"},
            "scene": 0, "scenes": [{"name": "Lei", "nodes": [0]}],
            "nodes": [], "meshes": [], "animations": [self.animation],
            "materials": [{"name": "Lei", "doubleSided": True, "pbrMetallicRoughness": {
                "baseColorTexture": {"index": 0}, "metallicFactor": 0., "roughnessFactor": .78}}],
            "textures": [{"source": 0, "sampler": 0}],
            "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071}],
            "bufferViews": [], "accessors": [],
        }

    def view(self, data, target=None):
        views = self.gltf["bufferViews"]
        item = dict(buffer=0, byteOffset=len(self.data), byteLength=len(data))
        if target:
            item["target"] = target
        views.append(item)
        self.data.extend(data)
        self.data.extend(bytes(-len(data) % 4))
        return len(views)-1

    def array(self, values, target=None, bounds=False):
        index = target == 34963
        wide = index and values.max() >= 65535
        data = np.asarray(values, ("<u4" if wide else "<u2") if index else "<f4")
        if not np.isfinite(data).all():
            raise ValueError("Non-finite accessor")
        values = data.reshape(len(data), -1)
        kind = {1: "SCALAR", 2: "VEC2", 3: "VEC3", 4: "VEC4"}[values.shape[1]]
        item = dict(bufferView=self.view(data.tobytes(), target), type=kind,
                    count=len(data), componentType=(5125 if wide else 5123) if index else 5126)
        if bounds:
            item.update(min=values.min(0).tolist(), max=values.max(0).tolist())
        self.gltf["accessors"].append(item)
        return len(self.gltf["accessors"])-1

    def motion(self, nodes, frames, fps):
        # 逐帧保留原矩阵的局部非均匀缩放。只将世界行进方向 -X 转到 glTF +Z。
        frames[:, 0, :3, :] = Rotation.from_euler("y", np.pi/2).as_matrix() @ frames[:, 0, :3, :]
        time = self.array(np.arange(len(frames)+1)/fps, bounds=True)
        for i, src in enumerate(nodes):
            item = {"name": src["name"]}
            if src["parent"] >= 0:
                self.gltf["nodes"][src["parent"]].setdefault("children", []).append(i)
            self.gltf["nodes"].append(item)
            matrix = frames[:, i, :3, :3]
            size = np.linalg.norm(matrix, axis=1)
            rotations = Rotation.from_matrix(matrix/size[:, None, :])
            if not np.allclose(matrix, rotations.as_matrix()*size[:, None, :], atol=1.e-6):
                raise ValueError(f"Shear on node {i}")
            q = rotations.as_quat()
            # q 和 -q 表示相同朝向。沿时间轴保持同一半球，最后一帧回到第一拍。
            for j in range(1, len(q)):
                if q[j] @ q[j-1] < 0.:
                    q[j] *= -1.
            for key, stream in (("translation", frames[:, i, :3, 3]),
                                ("rotation", q), ("scale", size)):
                item[key] = stream[0].tolist()
                if np.max(np.abs(stream-stream[0])) < 1.e-6:
                    continue
                output = self.array(np.vstack((stream, stream[0])))
                self.animation["channels"].append(dict(sampler=len(self.animation["samplers"]),
                                                       target=dict(node=i, path=key)))
                self.animation["samplers"].append(dict(input=time, output=output, interpolation="LINEAR"))

    def mesh(self, index, points, normals, uv, triangles):
        node = self.gltf["nodes"][index]
        node["mesh"] = len(self.gltf["meshes"])
        normals /= np.linalg.norm(normals, axis=1)[:, None]
        attrs = dict(POSITION=self.array(points, 34962, True), NORMAL=self.array(normals, 34962),
                     TEXCOORD_0=self.array(uv, 34962))
        primitive = dict(attributes=attrs, material=0, indices=self.array(triangles.ravel(), 34963))
        self.gltf["meshes"].append(dict(name=node["name"], primitives=[primitive]))

    def save(self, path, png):
        self.gltf["images"] = [dict(name="Lei 2K", bufferView=self.view(png), mimeType="image/png")]
        self.gltf["buffers"] = [dict(byteLength=len(self.data))]
        info = json.dumps(self.gltf, allow_nan=False, separators=(",", ":")).encode("utf-8")
        info += b" "*(-len(info) % 4)
        with path.with_suffix(".glb.tmp").open("wb") as out:
            out.write(struct.pack("<4sIII4s", b"glTF", 2, 28+len(info)+len(self.data), len(info), b"JSON"))
            out.write(info)
            out.write(struct.pack("<I4s", len(self.data), b"BIN\0"))
            out.write(self.data)
        path.with_suffix(".glb.tmp").replace(path)


def build(src, out):
    source = json.loads((src/"standing.json").read_text(encoding="utf8"))
    actor = source["actors"][0]
    frames = np.array(source["frames"], dtype=float)
    nodes = actor["nodes"]
    geometry = dict(read(out/"keeper.bin"))
    if set(geometry) != {i for i, n in enumerate(nodes) if "mesh" in n}:
        raise ValueError("Node layout differs from keeper.bin")
    if len(frames)/source["fps"] != 1.5:
        raise ValueError("Expected one 1.5 s walk cycle")
    png = (out/"lei_2k.png").read_bytes()
    flip = atlas_orientation(png, geometry)
    result = Document()
    result.motion(nodes, frames, source["fps"])
    for i, (xyz, n, tag, _, _, uv, faces) in geometry.items():
        if nodes[i]["name"] == "Palm":
            curl(xyz, n, tag, actor["grip"], faces)
        if flip:
            uv[:, 1] = 1.-uv[:, 1]
        result.mesh(i, xyz*source["unit"], n, uv, faces)
    result.save(out/"Lei.glb", png)
    print(f"Lei.glb: {len(nodes)} nodes, {len(geometry)} parts, "
          f"{sum(len(stream[-1]) for stream in geometry.values())} triangles, "
          f"{len(result.animation['channels'])} tracks, {len(frames)} frames + loop key")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("src", type=Path)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    build(args.src, args.out)
