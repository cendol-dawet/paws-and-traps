"""
Pack a .gltf (+ .bin) into a single .glb, optionally stripping embedded images.

The KayKit / Quaternius models are re-materialised at runtime by
scripts/visual/nature_kit.gd (one shared palette + shaders), so their original
texture references are removed to keep the repo small. UVs, normals and
material *names* are preserved because the shaders/material library rely on them.

Usage: python gltf_to_glb.py <src.gltf> <dst.glb> [--keep-images]
"""
import json
import os
import struct
import sys


def pack(src, dst, keep_images=False):
    with open(src, "r", encoding="utf-8") as f:
        g = json.load(f)
    base = os.path.dirname(src)
    if len(g.get("buffers", [])) != 1:
        raise RuntimeError("expected exactly one buffer: " + src)
    with open(os.path.join(base, g["buffers"][0]["uri"]), "rb") as f:
        bin_data = f.read()
    if not keep_images:
        for m in g.get("materials", []):
            pbr = m.get("pbrMetallicRoughness", {})
            pbr.pop("baseColorTexture", None)
            pbr.pop("metallicRoughnessTexture", None)
            m.pop("normalTexture", None)
            m.pop("occlusionTexture", None)
            m.pop("emissiveTexture", None)
        for k in ("images", "textures", "samplers"):
            g.pop(k, None)
    g["buffers"][0].pop("uri", None)
    g["buffers"][0]["byteLength"] = len(bin_data)
    g.setdefault("asset", {})["generator"] = "paws-and-traps gltf_to_glb.py"
    js = json.dumps(g, separators=(",", ":")).encode("utf-8")
    js += b" " * ((4 - len(js) % 4) % 4)
    bin_pad = bin_data + b"\x00" * ((4 - len(bin_data) % 4) % 4)
    total = 12 + 8 + len(js) + 8 + len(bin_pad)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    with open(dst, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, total))
        f.write(struct.pack("<I4s", len(js), b"JSON"))
        f.write(js)
        f.write(struct.pack("<I4s", len(bin_pad), b"BIN\x00"))
        f.write(bin_pad)


if __name__ == "__main__":
    pack(sys.argv[1], sys.argv[2], "--keep-images" in sys.argv)
    print("packed", sys.argv[2])
