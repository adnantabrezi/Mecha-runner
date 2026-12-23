#!/usr/bin/env python3
"""Create a horizontally mirrored copy of a rigged GLB.

Mirrors the whole asset across X=0 (mesh vertices, normals, tangents, node
transforms, skin bind matrices and animation tracks) so it can be swapped in
for a 2D-style left/right turn without using a negative node scale (which
breaks normals/culling in Godot).

Usage: mirror_glb.py <input.glb> <output.glb>
"""
import json
import struct
import sys


class Accessor:
    def __init__(self, gltf, bin_chunk, index):
        self.gltf = gltf
        self.bin_chunk = bin_chunk
        self.index = index
        acc = gltf["accessors"][index]
        self.acc = acc
        self.count = acc["count"]
        self.type = acc["type"]
        self.component = acc["componentType"]
        self.components = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[self.type]
        self.component_size = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}[self.component]
        self.format = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}[self.component]
        bv = gltf["bufferViews"][acc["bufferView"]]
        self.stride = bv.get("byteStride", self.components * self.component_size)
        self.offset = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
        self.item_size = self.components * self.component_size

    def read(self, i):
        off = self.offset + i * self.stride
        return struct.unpack_from("<" + self.format * self.components, self.bin_chunk, off)

    def write(self, i, values):
        off = self.offset + i * self.stride
        struct.pack_into("<" + self.format * self.components, self.bin_chunk, off, *values)


def load_glb(path):
    data = open(path, "rb").read()
    magic, version, length = struct.unpack_from("<III", data, 0)
    assert magic == 0x46546C67, "not a GLB"
    off = 12
    gltf = None
    bin_chunk = None
    while off < length:
        chunk_len, chunk_type = struct.unpack_from("<II", data, off)
        off += 8
        chunk = data[off : off + chunk_len]
        off += chunk_len
        if chunk_type == 0x4E4F534A:
            gltf = json.loads(chunk)
        elif chunk_type == 0x004E4942:
            bin_chunk = bytearray(chunk)
    assert gltf is not None and bin_chunk is not None
    return gltf, bin_chunk


def save_glb(path, gltf, bin_chunk):
    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    json_bytes += b" " * ((4 - len(json_bytes) % 4) % 4)
    while len(bin_chunk) % 4:
        bin_chunk.append(0)
    total = 12 + 8 + len(json_bytes) + 8 + len(bin_chunk)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total))
        f.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
        f.write(json_bytes)
        f.write(struct.pack("<II", len(bin_chunk), 0x004E4942))
        f.write(bin_chunk)


def mirror_vec(values, flip_w=False):
    x, y, z = values[0], values[1], values[2]
    if len(values) == 4:
        w = values[3]
        return (x, -y, -z, -w) if flip_w else (x, -y, -z, w)
    return (-x, y, z)


def main():
    src, dst = sys.argv[1], sys.argv[2]
    gltf, bin_chunk = load_glb(src)

    pos_accessors = set()
    normal_accessors = set()
    tangent_accessors = set()
    index_accessors = set()
    for mesh in gltf.get("meshes", []):
        for prim in mesh.get("primitives", []):
            attrs = prim.get("attributes", {})
            if "POSITION" in attrs:
                pos_accessors.add(attrs["POSITION"])
            if "NORMAL" in attrs:
                normal_accessors.add(attrs["NORMAL"])
            if "TANGENT" in attrs:
                tangent_accessors.add(attrs["TANGENT"])
            if "indices" in prim:
                index_accessors.add(prim["indices"])
            for target in prim.get("targets", []):
                if "POSITION" in target:
                    pos_accessors.add(target["POSITION"])
                if "NORMAL" in target:
                    normal_accessors.add(target["NORMAL"])
                if "TANGENT" in target:
                    tangent_accessors.add(target["TANGENT"])

    for acc_index in pos_accessors:
        acc = Accessor(gltf, bin_chunk, acc_index)
        for i in range(acc.count):
            acc.write(i, (-acc.read(i)[0], acc.read(i)[1], acc.read(i)[2]))
        if "min" in acc.acc:
            mn, mx = acc.acc["min"], acc.acc["max"]
            acc.acc["min"] = [-mx[0], mn[1], mn[2]]
            acc.acc["max"] = [-mn[0], mx[1], mx[2]]

    for acc_index in normal_accessors:
        acc = Accessor(gltf, bin_chunk, acc_index)
        for i in range(acc.count):
            v = acc.read(i)
            acc.write(i, (-v[0], v[1], v[2]))

    for acc_index in tangent_accessors:
        acc = Accessor(gltf, bin_chunk, acc_index)
        for i in range(acc.count):
            v = acc.read(i)
            acc.write(i, (-v[0], v[1], v[2], -v[3]))

    for acc_index in index_accessors:
        acc = Accessor(gltf, bin_chunk, acc_index)
        idx = [acc.read(i)[0] for i in range(acc.count)]
        for i in range(0, len(idx) - 2, 3):
            idx[i + 1], idx[i + 2] = idx[i + 2], idx[i + 1]
        for i, value in enumerate(idx):
            acc.write(i, (value,))

    # Skin bind matrices: conjugate by diag(-1, 1, 1, 1).
    for skin in gltf.get("skins", []):
        if "inverseBindMatrices" not in skin:
            continue
        acc = Accessor(gltf, bin_chunk, skin["inverseBindMatrices"])
        for i in range(acc.count):
            m = list(acc.read(i))
            for row in range(4):
                for col in range(4):
                    if (row == 0) != (col == 0):
                        m[col * 4 + row] = -m[col * 4 + row]
            acc.write(i, m)

    # Node rest transforms.
    for node in gltf.get("nodes", []):
        if "matrix" in node:
            m = list(node["matrix"])
            for row in range(4):
                for col in range(4):
                    if (row == 0) != (col == 0):
                        m[col * 4 + row] = -m[col * 4 + row]
            node["matrix"] = m
        else:
            t = node.get("translation")
            if t:
                node["translation"] = [-t[0], t[1], t[2]]
            r = node.get("rotation")
            if r:
                node["rotation"] = [r[0], -r[1], -r[2], r[3]]

    # Animation tracks.
    seen = set()
    for anim in gltf.get("animations", []):
        for channel in anim.get("channels", []):
            target = channel["target"]
            path = target["path"]
            if path not in ("translation", "rotation"):
                continue
            sampler = anim["samplers"][channel["sampler"]]
            acc_index = sampler["output"]
            key = (acc_index, path)
            if key in seen:
                continue
            seen.add(key)
            acc = Accessor(gltf, bin_chunk, acc_index)
            for i in range(acc.count):
                v = acc.read(i)
                if path == "translation":
                    acc.write(i, (-v[0], v[1], v[2]))
                else:
                    acc.write(i, (v[0], -v[1], -v[2], v[3]))

    gltf["asset"]["generator"] = (gltf["asset"].get("generator", "") + " | X-mirrored").strip(" |")
    save_glb(dst, gltf, bin_chunk)
    print("wrote", dst)


if __name__ == "__main__":
    main()
