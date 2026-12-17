"""
PAWS & TRAPS - procedural texture generator (tileable PBR maps).

Produces albedo / normal / roughness (+ AO) maps used by the nature, ground,
road and cat shaders. Everything is seamless (spectral synthesis + wrapped
stamping) so the maps can tile without visible seams.

Requirements: Python 3.10+, numpy, opencv-python, Pillow.
Usage:  python tools/texture_gen/generate_textures.py
Output: assets/textures/** (PNG). Godot imports them with VRAM compression.

Normal maps use the OpenGL convention (green = +Y), which is what Godot expects.
"""
import os
import math
import numpy as np
import cv2
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "textures")


# ---------------------------------------------------------------- helpers
def save_rgb(path, arr):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    a = np.clip(arr * 255.0 + 0.5, 0, 255).astype(np.uint8)
    Image.fromarray(a, "RGB").save(path, optimize=True)
    print("wrote", os.path.relpath(path, ROOT), a.shape)


def save_gray(path, arr):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    a = np.clip(arr * 255.0 + 0.5, 0, 255).astype(np.uint8)
    Image.fromarray(a, "L").save(path, optimize=True)
    print("wrote", os.path.relpath(path, ROOT), a.shape)


def norm01(a):
    lo, hi = np.percentile(a, 0.5), np.percentile(a, 99.5)
    return np.clip((a - lo) / max(hi - lo, 1e-6), 0.0, 1.0)


def fbm(size, seed, beta=2.0, kmin=1.0, kmax=None):
    """Tileable fractal noise via spectral synthesis (power ~ 1/k^beta)."""
    r = np.random.default_rng(seed)
    wn = r.standard_normal((size, size))
    F = np.fft.fft2(wn)
    f = np.fft.fftfreq(size) * size
    k = np.sqrt(f[None, :] ** 2 + f[:, None] ** 2)
    k[0, 0] = 1.0
    amp = k ** (-beta / 2.0)
    amp[k < kmin] = 0.0
    if kmax is not None:
        amp *= np.exp(-((k / kmax) ** 2))
    out = np.real(np.fft.ifft2(F * amp))
    return norm01(out)


def blur_wrap(a, sigma):
    if sigma <= 0:
        return a
    p = int(sigma * 3) + 2
    if a.ndim == 2:
        pad = np.pad(a, p, mode="wrap")
    else:
        pad = np.pad(a, ((p, p), (p, p), (0, 0)), mode="wrap")
    b = cv2.GaussianBlur(pad.astype(np.float32), (0, 0), sigma)
    return b[p:-p, p:-p]


def worley(size, cells, seed, jitter=1.0):
    """Tileable Worley noise. Returns (F1, F2, cell_id) with distances in cell units."""
    r = np.random.default_rng(seed)
    pts = r.random((cells, cells, 2)) * jitter + (1.0 - jitter) * 0.5
    ids = r.random((cells, cells))
    ys, xs = np.mgrid[0:size, 0:size].astype(np.float32)
    gx = xs / size * cells
    gy = ys / size * cells
    cx = np.floor(gx).astype(int)
    cy = np.floor(gy).astype(int)
    f1 = np.full((size, size), 1e9, np.float32)
    f2 = np.full((size, size), 1e9, np.float32)
    cid = np.zeros((size, size), np.float32)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            nx = cx + ox
            ny = cy + oy
            wx = nx % cells
            wy = ny % cells
            px = nx + pts[wy, wx, 0]
            py = ny + pts[wy, wx, 1]
            d = np.sqrt((gx - px) ** 2 + (gy - py) ** 2)
            closer = d < f1
            f2 = np.where(closer, f1, np.minimum(f2, d))
            cid = np.where(closer, ids[wy, wx], cid)
            f1 = np.where(closer, d, f1)
    return f1, f2, cid


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5
    nx = -dx * strength
    ny = dy * strength  # OpenGL convention (image y is down)
    nz = np.ones_like(h)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack([nx / l * 0.5 + 0.5, ny / l * 0.5 + 0.5, nz / l * 0.5 + 0.5], axis=-1)


def cavity_ao(h, sigma, strength):
    b = blur_wrap(h, sigma)
    return np.clip(1.0 - (b - h) * strength, 0.0, 1.0)


def lerp(a, b, t):
    return a + (b - a) * t


def ramp(t, stops):
    """stops: list of (pos, (r,g,b)). t: HxW in [0,1]."""
    t = np.clip(t, 0.0, 1.0)
    out = np.zeros(t.shape + (3,), np.float32)
    pos = [s[0] for s in stops]
    cols = [np.array(s[1], np.float32) for s in stops]
    for i in range(len(stops) - 1):
        a, b = pos[i], pos[i + 1]
        m = (t >= a) & (t <= b)
        lt = ((t - a) / max(b - a, 1e-6))[..., None]
        out = np.where(m[..., None], cols[i] + (cols[i + 1] - cols[i]) * lt, out)
    out = np.where((t < pos[0])[..., None], cols[0], out)
    out = np.where((t > pos[-1])[..., None], cols[-1], out)
    return out


def paste_wrapped(canvas, sprite, mask, x0, y0, mode="over"):
    """Paste sprite (h,w[,c]) onto canvas with wrap-around at (x0,y0) top-left."""
    S = canvas.shape[0]
    h, w = mask.shape
    rows = (np.arange(h) + y0) % S
    cols = (np.arange(w) + x0) % S
    region = canvas[np.ix_(rows, cols)]
    m = mask if sprite.ndim == 2 else mask[..., None]
    if mode == "over":
        new = region * (1.0 - m) + sprite * m
    elif mode == "max":
        new = np.maximum(region, sprite * m)
    elif mode == "add":
        new = region + sprite * m
    canvas[np.ix_(rows, cols)] = new


def rotate_sprite(img, angle_deg, scale=1.0):
    h, w = img.shape[:2]
    diag = int(math.ceil(math.hypot(h, w) * scale)) + 2
    M = cv2.getRotationMatrix2D((w / 2.0, h / 2.0), angle_deg, scale)
    M[0, 2] += (diag - w) / 2.0
    M[1, 2] += (diag - h) / 2.0
    return cv2.warpAffine(img.astype(np.float32), M, (diag, diag), flags=cv2.INTER_LINEAR,
                          borderMode=cv2.BORDER_CONSTANT, borderValue=0)


# ---------------------------------------------------------------- leaf sprite
def leaf_sprite(length, width, tip_power=0.9, seed=0):
    """Returns (height, mask, vein) of a single leaf pointing up (-y)."""
    L = int(length)
    W = int(width)
    ys, xs = np.mgrid[0:L, 0:W].astype(np.float32)
    u = 1.0 - ys / (L - 1)  # 0 at stem (bottom), 1 at tip
    v = (xs - (W - 1) / 2.0) / ((W - 1) / 2.0)
    prof = np.sin(np.clip(u, 0, 1) * math.pi) ** tip_power
    prof *= np.where(u < 0.55, 1.0, 1.0 - (u - 0.55) * 0.55)
    inside = np.abs(v) < prof * 0.98
    rel = np.where(prof > 1e-3, np.abs(v) / np.maximum(prof, 1e-3), 2.0)
    dome = np.sqrt(np.clip(1.0 - rel ** 2, 0.0, 1.0))
    midrib = np.exp(-(v / 0.07) ** 2)
    side = 0.5 + 0.5 * np.sin((u * 7.5 - np.abs(v) * 3.2) * math.pi * 2.0)
    side = (side ** 6) * (1.0 - rel) * 0.8
    vein = np.clip(midrib + side, 0.0, 1.0)
    height = dome * (0.55 + 0.45 * u ** 0.5) - midrib * 0.22 - side * 0.08
    mask = inside.astype(np.float32)
    mask = cv2.GaussianBlur(mask, (0, 0), 0.6)
    return np.clip(height, 0, 1) * mask, mask, vein * mask


# ---------------------------------------------------------------- textures
def gen_leaf_canopy(S=1024, seed=11):
    """Dense canopy of overlapping leaves (tinted by shader palette)."""
    rng = np.random.default_rng(seed)
    alb = np.zeros((S, S, 3), np.float32)
    hgt = np.zeros((S, S), np.float32)
    vein_map = np.zeros((S, S), np.float32)
    # dark under-layer
    base_n = fbm(S, seed + 1, beta=2.2)
    alb[:] = ramp(base_n, [(0.0, (0.10, 0.20, 0.07)), (1.0, (0.18, 0.30, 0.10))])
    sprites = []
    for i in range(10):
        L = rng.integers(70, 110)
        Wd = int(L * rng.uniform(0.42, 0.58))
        sprites.append(leaf_sprite(L, Wd, tip_power=rng.uniform(0.7, 1.1), seed=i))
    n_leaves = 2600
    cluster_n = fbm(S, seed + 7, beta=2.6)
    for i in range(n_leaves):
        hs, ms, vs = sprites[rng.integers(0, len(sprites))]
        ang = rng.uniform(0, 360)
        sc = rng.uniform(0.55, 1.05)
        layer = i / n_leaves  # later leaves = top layer (lighter)
        hr = rotate_sprite(hs, ang, sc)
        mr = rotate_sprite(ms, ang, sc)
        vr = rotate_sprite(vs, ang, sc)
        x0 = int(rng.integers(0, S))
        y0 = int(rng.integers(0, S))
        cl = cluster_n[y0 % S, x0 % S]
        # leaf colour: yellow-green to blue-green, brighter on upper layers
        hue = rng.uniform(-1, 1)
        lum = 0.55 + 0.55 * layer + rng.uniform(-0.12, 0.12) + (cl - 0.5) * 0.3
        base = np.array([0.30 + 0.10 * hue, 0.52 + 0.04 * hue, 0.16 - 0.04 * hue], np.float32) * lum
        tip_light = np.array([0.08, 0.07, 0.0], np.float32)
        col = base[None, None, :] + tip_light[None, None, :] * hr[..., None] \
            + np.array([0.06, 0.07, 0.02], np.float32)[None, None, :] * vr[..., None]
        paste_wrapped(alb, col, mr, x0, y0, "over")
        paste_wrapped(hgt, hr * (0.5 + 0.5 * layer), mr, x0, y0, "over")
        paste_wrapped(vein_map, vr, mr, x0, y0, "over")
    ao = cavity_ao(hgt, 10, 2.2) * cavity_ao(hgt, 3, 1.4)
    alb = alb * (0.55 + 0.45 * ao[..., None])
    nrm = normal_from_height(blur_wrap(hgt, 0.8), 9.0)
    rough = np.clip(0.62 + 0.25 * (1.0 - hgt) - 0.1 * vein_map, 0, 1)
    d = os.path.join(OUT, "nature")
    save_rgb(os.path.join(d, "leaf_canopy_albedo.png"), alb)
    save_rgb(os.path.join(d, "leaf_canopy_normal.png"), nrm)
    save_gray(os.path.join(d, "leaf_canopy_rough.png"), rough)
    save_gray(os.path.join(d, "leaf_canopy_ao.png"), ao)


def gen_grass_ground(S=1024, seed=21):
    """Top-down lawn: dense blade strokes over soil, clover and tiny flowers."""
    rng = np.random.default_rng(seed)
    soil_n = fbm(S, seed, beta=2.0)
    alb = ramp(soil_n, [(0.0, (0.16, 0.20, 0.08)), (0.6, (0.22, 0.25, 0.10)), (1.0, (0.30, 0.26, 0.14))])
    hgt = np.zeros((S, S), np.float32) + soil_n * 0.1
    patch = fbm(S, seed + 3, beta=2.8)  # dry / lush areas
    dry = fbm(S, seed + 5, beta=2.4)
    # blade sprites (thin tapered strokes)
    blades = []
    for i in range(8):
        L = int(rng.integers(26, 46))
        Wd = 5
        ys, xs = np.mgrid[0:L, 0:Wd].astype(np.float32)
        u = 1.0 - ys / (L - 1)
        v = (xs - (Wd - 1) / 2) / ((Wd - 1) / 2)
        prof = (1.0 - u) ** 0.6 * 0.95 + 0.05
        m = (np.abs(v) < prof).astype(np.float32)
        m = cv2.GaussianBlur(m, (0, 0), 0.5)
        h = (0.4 + 0.6 * u) * m
        blades.append((h, m, u * m))
    n = 52000
    for i in range(n):
        h, m, uu = blades[rng.integers(0, len(blades))]
        x0 = int(rng.integers(0, S))
        y0 = int(rng.integers(0, S))
        ang = rng.normal(0, 55) + 90 * (rng.random() < 0.3)
        hr = rotate_sprite(h, ang, rng.uniform(0.6, 1.1))
        mr = rotate_sprite(m, ang, rng.uniform(0.6, 1.1)) if False else rotate_sprite(m, ang, 1.0)
        ur = rotate_sprite(uu, ang, 1.0)
        if hr.shape != mr.shape:
            mr = cv2.resize(mr, (hr.shape[1], hr.shape[0]))
            ur = cv2.resize(ur, (hr.shape[1], hr.shape[0]))
        p = patch[y0, x0]
        dr = dry[y0, x0]
        layer = i / n
        g = rng.uniform(-1, 1)
        lum = 0.62 + 0.5 * layer + rng.uniform(-0.1, 0.1)
        col = np.array([0.24 + 0.06 * g + 0.16 * max(dr - 0.6, 0) * 2.0,
                        0.46 + 0.05 * g + 0.06 * p,
                        0.11 - 0.03 * g], np.float32) * lum
        tip = np.array([0.10, 0.08, 0.0], np.float32)
        c = col[None, None, :] + tip[None, None, :] * ur[..., None]
        paste_wrapped(alb, c, mr, x0, y0, "over")
        paste_wrapped(hgt, hr * (0.3 + 0.7 * layer), mr, x0, y0, "over")
    # clover leaves (small 3-lobed blobs) in a few patches
    clover_mask = fbm(S, seed + 9, beta=3.0) > 0.72
    cys, cxs = np.nonzero(clover_mask[::8, ::8])
    for k in range(min(len(cys), 900)):
        j = rng.integers(0, len(cys))
        cy, cx = int(cys[j] * 8 + rng.integers(0, 8)), int(cxs[j] * 8 + rng.integers(0, 8))
        r = int(rng.integers(5, 8))
        spr = np.zeros((r * 4, r * 4), np.float32)
        for a in (90, 210, 330):
            ox = int(r * 2 + math.cos(math.radians(a + rng.uniform(-10, 10))) * r * 0.9)
            oy = int(r * 2 - math.sin(math.radians(a)) * r * 0.9)
            cv2.circle(spr, (ox, oy), r, 1.0, -1, cv2.LINE_AA)
        hs = blur_wrap(spr, 1.5) * spr
        col = np.array([0.20, 0.45, 0.13], np.float32) * rng.uniform(0.9, 1.2)
        paste_wrapped(alb, np.broadcast_to(col, spr.shape + (3,)) * (0.8 + 0.3 * hs[..., None]), spr, cx, cy, "over")
        paste_wrapped(hgt, hs * 0.9, spr, cx, cy, "over")
    ao = cavity_ao(hgt, 6, 2.0)
    alb = alb * (0.6 + 0.4 * ao[..., None])
    nrm = normal_from_height(blur_wrap(hgt, 0.6), 6.0)
    rough = np.clip(0.78 + 0.18 * (1 - hgt), 0, 1)
    d = os.path.join(OUT, "ground")
    save_rgb(os.path.join(d, "grass_ground_albedo.png"), alb)
    save_rgb(os.path.join(d, "grass_ground_normal.png"), nrm)
    save_gray(os.path.join(d, "grass_ground_rough.png"), rough)


def gen_dirt(S=512, seed=31):
    rng = np.random.default_rng(seed)
    n1 = fbm(S, seed, beta=2.2)
    n2 = fbm(S, seed + 1, beta=1.2, kmin=8)
    f1, f2, cid = worley(S, 22, seed + 2)
    pebble = np.clip(1.0 - f1 / 0.42, 0, 1) ** 0.7 * (cid > 0.55)
    f1b, _, cidb = worley(S, 64, seed + 3)
    grit = np.clip(1.0 - f1b / 0.35, 0, 1) * (cidb > 0.4)
    hgt = n1 * 0.35 + n2 * 0.15 + pebble * 0.6 + grit * 0.25
    alb = ramp(n1 * 0.7 + n2 * 0.3, [(0.0, (0.26, 0.18, 0.11)), (0.5, (0.38, 0.27, 0.16)), (1.0, (0.48, 0.36, 0.22))])
    pc = ramp(cid, [(0.0, (0.42, 0.38, 0.33)), (1.0, (0.58, 0.52, 0.44))])
    alb = lerp(alb, pc, (pebble > 0.05)[..., None] * 0.85)
    alb = alb * (0.85 + 0.25 * grit[..., None])
    ao = cavity_ao(hgt, 4, 2.5)
    alb *= (0.65 + 0.35 * ao[..., None])
    d = os.path.join(OUT, "ground")
    save_rgb(os.path.join(d, "dirt_albedo.png"), alb)
    save_rgb(os.path.join(d, "dirt_normal.png"), normal_from_height(hgt, 5.0))
    save_gray(os.path.join(d, "dirt_rough.png"), np.clip(0.9 - pebble * 0.2, 0, 1))


def gen_asphalt(S=1024, seed=41):
    rng = np.random.default_rng(seed)
    low = fbm(S, seed, beta=2.6)
    mid = fbm(S, seed + 1, beta=1.6, kmin=4)
    # aggregate stones at two scales
    f1, f2, cid = worley(S, 90, seed + 2)
    stone = np.clip(1.0 - f1 / 0.48, 0, 1) ** 0.6
    f1s, _, cids = worley(S, 200, seed + 3)
    fine = np.clip(1.0 - f1s / 0.45, 0, 1)
    hgt = 0.45 * stone + 0.2 * fine + 0.15 * mid + 0.1 * low
    base = ramp(low * 0.6 + mid * 0.4, [(0.0, (0.15, 0.15, 0.155)), (1.0, (0.24, 0.235, 0.23))])
    stone_col = ramp(cid, [(0.0, (0.18, 0.18, 0.18)), (0.5, (0.30, 0.29, 0.28)), (1.0, (0.44, 0.42, 0.39))])
    alb = lerp(base, stone_col, (stone * (cid > 0.35))[..., None] * 0.8)
    alb = alb * (0.88 + 0.22 * fine[..., None] * (cids[..., None] > 0.6))
    # cracks: worley edges masked by noise
    cf1, cf2, _ = worley(S, 5, seed + 4)
    edge = np.clip(1.0 - (cf2 - cf1) / 0.035, 0, 1)
    wob = fbm(S, seed + 5, beta=2.0)
    crack_mask = (fbm(S, seed + 6, beta=3.0) > 0.62).astype(np.float32)
    crack_mask = blur_wrap(crack_mask, 6)
    crack = edge * crack_mask * (wob > 0.35)
    alb = alb * (1.0 - 0.55 * crack[..., None])
    hgt = hgt - crack * 0.6
    # stains / tar patches
    stain = np.clip((fbm(S, seed + 7, beta=3.0) - 0.55) * 3.0, 0, 1)
    alb = alb * (1.0 - 0.18 * stain[..., None])
    ao = cavity_ao(hgt, 3, 2.0)
    alb *= (0.7 + 0.3 * ao[..., None])
    rough = np.clip(0.9 - 0.15 * stone * (cid > 0.6) - 0.12 * stain, 0, 1)
    d = os.path.join(OUT, "street")
    save_rgb(os.path.join(d, "asphalt_albedo.png"), alb)
    save_rgb(os.path.join(d, "asphalt_normal.png"), normal_from_height(blur_wrap(hgt, 0.7), 7.0))
    save_gray(os.path.join(d, "asphalt_rough.png"), rough)


def gen_paving(S=1024, seed=51, slabs=4):
    """Concrete sidewalk slabs (slabs x slabs per tile) with joints and wear."""
    rng = np.random.default_rng(seed)
    ys, xs = np.mgrid[0:S, 0:S].astype(np.float32)
    cell = S / slabs
    lx = (xs % cell) / cell
    ly = (ys % cell) / cell
    ix = (xs // cell).astype(int)
    iy = (ys // cell).astype(int)
    tone = rng.random((slabs, slabs))[iy, ix]
    tilt = (rng.random((slabs, slabs, 2)) - 0.5)[iy, ix]
    edge_d = np.minimum(np.minimum(lx, 1 - lx), np.minimum(ly, 1 - ly)) * cell
    wobble = fbm(S, seed + 1, beta=2.0) * 4.0
    joint = np.clip(1.0 - (edge_d - wobble * 0.4) / 7.0, 0, 1)
    bevel = np.clip((edge_d - 4.0) / 14.0, 0, 1)
    grain = fbm(S, seed + 2, beta=1.0, kmin=20)
    pores_f1, _, pid = worley(S, 160, seed + 3)
    pores = np.clip(1.0 - pores_f1 / 0.25, 0, 1) * (pid > 0.8)
    low = fbm(S, seed + 4, beta=2.6)
    hgt = bevel * 0.6 + grain * 0.12 - pores * 0.2 + (tilt[..., 0] * lx + tilt[..., 1] * ly) * 0.08
    base = ramp(tone * 0.5 + low * 0.5, [(0.0, (0.58, 0.55, 0.50)), (1.0, (0.70, 0.67, 0.61))])
    alb = base * (0.9 + 0.18 * grain[..., None]) * (1.0 - 0.35 * pores[..., None])
    alb = lerp(alb, np.array([0.30, 0.28, 0.25], np.float32), joint[..., None] * 0.85)
    dirt = np.clip((fbm(S, seed + 5, beta=2.8) - 0.5) * 2.0, 0, 1) * (1 - bevel * 0.6)
    alb = alb * (1.0 - 0.12 * dirt[..., None])
    ao = cavity_ao(hgt, 5, 2.0)
    alb *= (0.75 + 0.25 * ao[..., None])
    d = os.path.join(OUT, "street")
    save_rgb(os.path.join(d, "paving_albedo.png"), alb)
    save_rgb(os.path.join(d, "paving_normal.png"), normal_from_height(blur_wrap(hgt, 0.8), 6.0))
    save_gray(os.path.join(d, "paving_rough.png"), np.clip(0.82 + 0.12 * joint - 0.05 * grain, 0, 1))


def gen_rock(S=1024, seed=61):
    """Stylised faceted stone with grain, cracks and lichen specks."""
    rng = np.random.default_rng(seed)
    f1, f2, cid = worley(S, 7, seed)
    facet = np.clip((f2 - f1) * 1.6, 0, 1)
    g1, g2, gid = worley(S, 23, seed + 1)
    facet2 = np.clip((g2 - g1) * 1.8, 0, 1)
    grain = fbm(S, seed + 2, beta=1.3, kmin=10)
    low = fbm(S, seed + 3, beta=2.4)
    crack = np.clip(1.0 - (f2 - f1) / 0.04, 0, 1) * (fbm(S, seed + 4, beta=2.0) > 0.4)
    hgt = facet * 0.45 + facet2 * 0.25 + grain * 0.2 + low * 0.1 - crack * 0.35
    tone = cid * 0.5 + gid * 0.25 + low * 0.25
    alb = ramp(tone, [(0.0, (0.40, 0.39, 0.37)), (0.5, (0.53, 0.51, 0.48)), (1.0, (0.64, 0.61, 0.56))])
    alb = alb * (0.82 + 0.3 * grain[..., None])
    lf1, _, lid = worley(S, 48, seed + 5)
    lichen = np.clip(1.0 - lf1 / 0.5, 0, 1) * (lid > 0.88) * (fbm(S, seed + 6, beta=2.6) > 0.55)
    alb = lerp(alb, np.array([0.62, 0.60, 0.42], np.float32), lichen[..., None] * 0.6)
    ao = cavity_ao(hgt, 8, 2.2)
    alb *= (0.62 + 0.38 * ao[..., None])
    d = os.path.join(OUT, "nature")
    save_rgb(os.path.join(d, "rock_albedo.png"), alb)
    save_rgb(os.path.join(d, "rock_normal.png"), normal_from_height(blur_wrap(hgt, 1.0), 8.0))
    save_gray(os.path.join(d, "rock_rough.png"), np.clip(0.78 + 0.18 * (1 - hgt) - lichen * 0.1, 0, 1))


def gen_fur(S=1024, seed=71):
    """Directional fur strands along +V (down the image). Grayscale strand map + normal."""
    rng = np.random.default_rng(seed)
    hgt = np.zeros((S, S), np.float32)
    shade = np.zeros((S, S), np.float32) + 0.35
    flow = fbm(S, seed + 1, beta=3.0)  # slight direction variation
    n = 26000
    for i in range(n):
        L = int(rng.integers(28, 60))
        Wd = 3
        ys, xs = np.mgrid[0:L, 0:Wd].astype(np.float32)
        u = ys / (L - 1)
        v = (xs - 1) / 1.0
        m = (np.abs(v) <= (1.0 - u * 0.7)).astype(np.float32)
        m = cv2.GaussianBlur(m, (0, 0), 0.45)
        h = (1.0 - u * 0.6) * m
        x0 = int(rng.integers(0, S))
        y0 = int(rng.integers(0, S))
        ang = (flow[y0, x0] - 0.5) * 50.0 + rng.normal(0, 7)
        hr = rotate_sprite(h, ang)
        mr = rotate_sprite(m, ang)
        lum = rng.uniform(0.0, 1.0) * (0.4 + 0.6 * i / n)
        paste_wrapped(shade, np.full(hr.shape, lum, np.float32), mr, x0, y0, "over")
        paste_wrapped(hgt, hr * (0.4 + 0.6 * i / n), mr, x0, y0, "over")
    ao = cavity_ao(hgt, 3, 2.0)
    strand = np.clip(shade * 0.75 + hgt * 0.25, 0, 1) * (0.6 + 0.4 * ao)
    d = os.path.join(OUT, "characters")
    save_gray(os.path.join(d, "fur_strands.png"), strand)
    save_rgb(os.path.join(d, "fur_normal.png"), normal_from_height(blur_wrap(hgt, 0.5), 5.0))


def gen_fabric(S=512, seed=81):
    """Woven collar strap (grayscale weave + normal) - tinted red in shader/material."""
    ys, xs = np.mgrid[0:S, 0:S].astype(np.float32)
    k = 2 * math.pi * 48 / S
    warp = 0.5 + 0.5 * np.sin(xs * k)
    weft = 0.5 + 0.5 * np.sin(ys * k)
    checker = (np.floor(xs * 48 / S) + np.floor(ys * 48 / S)) % 2
    weave = np.where(checker > 0, warp ** 0.6, weft ** 0.6)
    fuzz = fbm(S, seed, beta=1.0, kmin=30)
    hgt = weave * 0.8 + fuzz * 0.2
    # stitch lines near both edges of strap (v ~ 0.18 and 0.82)
    vv = ys / S
    stitch_row = (np.abs(vv - 0.16) < 0.012) | (np.abs(vv - 0.84) < 0.012)
    dash = ((xs * 24 / S) % 1.0) < 0.6
    stitch = (stitch_row & dash).astype(np.float32)
    stitch = blur_wrap(stitch, 0.8)
    tone = np.clip(0.55 + 0.35 * weave + 0.1 * fuzz, 0, 1)
    rgb = np.stack([tone, tone, tone], -1)
    rgb = lerp(rgb, np.array([1.6, 1.25, 1.0], np.float32) * 0.62, stitch[..., None])
    d = os.path.join(OUT, "characters")
    save_rgb(os.path.join(d, "collar_weave.png"), np.clip(rgb, 0, 1))
    save_rgb(os.path.join(d, "collar_normal.png"), normal_from_height(hgt + stitch * 0.8, 3.0))


def gen_macro_noise(S=512, seed=91):
    r = fbm(S, seed, beta=2.8)
    g = fbm(S, seed + 1, beta=2.0, kmin=3)
    f1, f2, cid = worley(S, 12, seed + 2)
    b = cid
    d = os.path.join(OUT, "common")
    save_rgb(os.path.join(d, "macro_noise.png"), np.stack([r, g, b], -1))


def gen_hedge_leaves(S=1024, seed=111):
    """Smaller, denser box-hedge leaves (privet/boxwood look)."""
    rng = np.random.default_rng(seed)
    alb = np.zeros((S, S, 3), np.float32)
    alb[:] = np.array([0.07, 0.13, 0.05], np.float32)
    hgt = np.zeros((S, S), np.float32)
    sprites = [leaf_sprite(int(rng.integers(34, 52)), int(rng.integers(20, 28)), 0.8, i) for i in range(8)]
    n = 9000
    tone_n = fbm(S, seed + 1, beta=2.4)
    for i in range(n):
        hs, ms, vs = sprites[rng.integers(0, len(sprites))]
        ang = rng.uniform(0, 360)
        sc = rng.uniform(0.7, 1.15)
        hr = rotate_sprite(hs, ang, sc)
        mr = rotate_sprite(ms, ang, sc)
        vr = rotate_sprite(vs, ang, sc)
        x0, y0 = int(rng.integers(0, S)), int(rng.integers(0, S))
        layer = i / n
        g = rng.uniform(-1, 1)
        lum = 0.5 + 0.6 * layer + (tone_n[y0, x0] - 0.5) * 0.35 + rng.uniform(-0.08, 0.08)
        base = np.array([0.24 + 0.05 * g, 0.46 + 0.03 * g, 0.14 - 0.03 * g], np.float32) * lum
        col = base[None, None, :] * (0.85 + 0.25 * hr[..., None]) + np.array([0.04, 0.05, 0.01], np.float32) * vr[..., None]
        paste_wrapped(alb, col, mr, x0, y0, "over")
        paste_wrapped(hgt, hr * (0.4 + 0.6 * layer), mr, x0, y0, "over")
    ao = cavity_ao(hgt, 8, 2.4) * cavity_ao(hgt, 2.5, 1.2)
    alb *= (0.5 + 0.5 * ao[..., None])
    d = os.path.join(OUT, "nature")
    save_rgb(os.path.join(d, "hedge_albedo.png"), alb)
    save_rgb(os.path.join(d, "hedge_normal.png"), normal_from_height(blur_wrap(hgt, 0.7), 8.0))
    save_gray(os.path.join(d, "hedge_ao.png"), ao)


def import_quaternius_bark():
    """Downscale Quaternius CC0 bark (2048) to 1024 for the shared bark material."""
    src = os.environ.get("QUAT_TEX", r"d:\tmp\paws_assets\quaternius\Textures")
    d = os.path.join(OUT, "nature")
    for name, out in (("Bark_NormalTree.png", "bark_albedo.png"), ("Bark_NormalTree_Normal.png", "bark_normal.png")):
        p = os.path.join(src, name)
        if not os.path.exists(p):
            print("skip (missing):", p)
            continue
        im = Image.open(p).convert("RGB").resize((1024, 1024), Image.LANCZOS)
        im.save(os.path.join(d, out), optimize=True)
        print("wrote", out)


if __name__ == "__main__":
    import sys
    only = set(sys.argv[1:])

    def want(n):
        return not only or n in only

    if want("macro"): gen_macro_noise()
    if want("leaf"): gen_leaf_canopy()
    if want("hedge"): gen_hedge_leaves()
    if want("grass"): gen_grass_ground()
    if want("dirt"): gen_dirt()
    if want("asphalt"): gen_asphalt()
    if want("paving"): gen_paving()
    if want("rock"): gen_rock()
    if want("fur"): gen_fur()
    if want("fabric"): gen_fabric()
    if want("bark"): import_quaternius_bark()
