"""
Set Godot import settings for the generated / bundled textures:
VRAM compression (BPTC/S3TC on desktop), mipmaps, normal-map flag for *_normal maps,
alpha-test coverage preservation for alpha-cut foliage. Run after Godot created the .import
files once, then re-run `godot --headless --import`.
"""
import os
import re

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
DIRS = [os.path.join(ROOT, "assets", "textures"), os.path.join(ROOT, "assets", "nature", "quaternius", "textures")]
ALPHA = {"Leaves.png", "Flowers.png", "Grass.png", "Leaves_NormalTree_C.png"}


def setp(text, key, value):
    pat = re.compile(r"^" + re.escape(key) + r"=.*$", re.M)
    if pat.search(text):
        return pat.sub(key + "=" + value, text)
    return text.replace("[params]\n", "[params]\n" + key + "=" + value + "\n")


for d in DIRS:
    for dirpath, _, files in os.walk(d):
        for f in files:
            if not f.endswith(".png.import"):
                continue
            p = os.path.join(dirpath, f)
            name = f[:-7]
            with open(p, "r", encoding="utf-8") as fh:
                t = fh.read()
            t = setp(t, "compress/mode", "2")
            t = setp(t, "mipmaps/generate", "true")
            t = setp(t, "detect_3d/compress_to", "0")
            is_normal = name.endswith("_normal.png")
            t = setp(t, "compress/normal_map", "1" if is_normal else "2")
            if name.endswith("_rough.png") or name == "fur_strands.png":
                t = setp(t, "compress/high_quality", "false")
            if name in ALPHA:
                t = setp(t, "mipmaps/preserve_alpha_test_coverage", "true")
                t = setp(t, "mipmaps/alpha_test_threshold", "0.45")
            if name in ("fur_strands.png", "fur_normal.png", "collar_weave.png", "collar_normal.png"):
                t = setp(t, "compress/high_quality", "true")
            with open(p, "w", encoding="utf-8", newline="\n") as fh:
                fh.write(t)
            print("updated", os.path.relpath(p, ROOT))
