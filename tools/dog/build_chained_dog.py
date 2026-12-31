# Membangun model anjing rantai (Zone 1) untuk PAWS & TRAPS dengan Blender (CPU, tanpa sumber luar):
#   blender -b --factory-startup --python tools/dog/build_chained_dog.py -- assets/characters/dog/chained_dog.glb [preview.png]
#
# Bentuk dari primitif elipsoid yang dilebur (voxel remesh) lalu dihaluskan dan didesimasi,
# sehingga siluet organik tanpa sambungan primitif. Warna bulu disimpan sebagai vertex color
# (tan kampung, pelana gelap, dada/moncong/kaki putih, telinga cokelat tua, hidung hitam).
# Tiap bagian = objek terpisah dengan origin di sendinya (Torso, Head, Jaw, EarL/R, Tail, Leg*),
# dianimasikan prosedural di scripts/traps/chained_dog_trap.gd. Sumbu Blender: +Y depan, +Z atas
# (glTF: depan = -Z Godot). Skrip mencetak posisi mata untuk dipasang di Godot.
import bpy, bmesh, math, sys
from mathutils import Vector, Matrix, Euler

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if len(argv) > 0 else "assets/characters/dog/chained_dog.glb"
PREVIEW = argv[1] if len(argv) > 1 else ""

bpy.ops.wm.read_factory_settings(use_empty=True)

TAN = (0.62, 0.40, 0.19)
SADDLE = (0.36, 0.21, 0.10)
WHITE = (0.86, 0.82, 0.74)
EAR = (0.30, 0.17, 0.08)
NOSE = (0.035, 0.03, 0.03)
MOUTH = (0.42, 0.13, 0.13)


def ell(name, c, r, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=1.0, location=c)
    o = bpy.context.active_object
    o.name = name
    o.scale = r
    o.rotation_euler = Euler([math.radians(a) for a in rot])
    return o


def seg(name, a, b, ra, rb, steps=10):
    """Rantai elipsoid dari a ke b (tungkai/ekor) dengan jari-jari meruncing."""
    a = Vector(a); b = Vector(b)
    out = []
    for i in range(steps + 1):
        t = i / steps
        p = a.lerp(b, t)
        r = ra + (rb - ra) * t
        out.append(ell(name, p, (r, r, r)))
    return out


def build(name, parts, origin, voxel, target_tris, smooth_iter=6):
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(parts) > 1:
        bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    m = o.modifiers.new("remesh", 'REMESH')
    m.mode = 'VOXEL'
    m.voxel_size = voxel
    m.use_smooth_shade = True
    bpy.ops.object.modifier_apply(modifier="remesh")
    s = o.modifiers.new("smooth", 'SMOOTH')
    s.factor = 0.6
    s.iterations = smooth_iter
    bpy.ops.object.modifier_apply(modifier="smooth")
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if tris > target_tris:
        d = o.modifiers.new("dec", 'DECIMATE')
        d.ratio = target_tris / tris
        bpy.ops.object.modifier_apply(modifier="dec")
    bpy.ops.object.shade_smooth()
    # origin di sendi
    bpy.context.scene.cursor.location = Vector(origin)
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    return o


def paint(o, fn):
    me = o.data
    attr = me.color_attributes.new("Col", 'FLOAT_COLOR', 'POINT')
    mw = o.matrix_world
    for v in me.vertices:
        p = mw @ v.co
        c = fn(p)
        attr.data[v.index].color = (c[0], c[1], c[2], 1.0)


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def sstep(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ badan
torso_parts = [
    ell("t", (0, 0.17, 0.42), (0.150, 0.170, 0.175)),           # dada dalam
    ell("t", (0, 0.20, 0.36), (0.120, 0.120, 0.100)),           # dada bawah (brisket)
    ell("t", (0, -0.04, 0.45), (0.135, 0.230, 0.125)),          # pinggang/perut naik
    ell("t", (0, -0.25, 0.46), (0.140, 0.140, 0.140)),          # pinggul
    ell("t", (0, 0.29, 0.55), (0.105, 0.110, 0.130), (-35, 0, 0)),  # leher
    ell("t", (0, 0.33, 0.62), (0.085, 0.085, 0.090)),           # pangkal kepala
    ell("t", (0.085, 0.16, 0.40), (0.06, 0.09, 0.12)),           # bahu
    ell("t", (-0.085, 0.16, 0.40), (0.06, 0.09, 0.12)),
]
torso = build("Torso", torso_parts, (0, 0, 0.42), 0.011, 2600)


def torso_col(p):
    c = TAN
    # pelana gelap di punggung
    c = mix(c, SADDLE, sstep(0.50, 0.58, p.z) * sstep(0.30, 0.18, p.y) * sstep(-0.36, -0.22, p.y))
    # dada & leher bawah putih
    w = sstep(0.12, 0.22, p.y) * sstep(0.50, 0.40, p.z) * sstep(0.10, 0.05, abs(p.x))
    w = max(w, sstep(0.24, 0.30, p.y) * sstep(0.60, 0.52, p.z) * sstep(0.08, 0.04, abs(p.x)))
    # perut bawah terang
    w = max(w, 0.6 * sstep(0.36, 0.31, p.z) * sstep(0.10, 0.04, abs(p.x)))
    return mix(c, WHITE, w)


paint(torso, torso_col)

# ------------------------------------------------------------------ kepala
head_parts = [
    ell("h", (0, 0.42, 0.70), (0.112, 0.120, 0.105)),           # tengkorak
    ell("h", (0, 0.40, 0.735), (0.090, 0.090, 0.075)),          # dahi atas
    ell("h", (0, 0.540, 0.668), (0.064, 0.095, 0.056)),         # moncong
    ell("h", (0, 0.592, 0.672), (0.050, 0.052, 0.046)),         # ujung moncong
    ell("h", (0.058, 0.47, 0.665), (0.050, 0.060, 0.050)),      # pipi
    ell("h", (-0.058, 0.47, 0.665), (0.050, 0.060, 0.050)),
    ell("h", (0.040, 0.505, 0.735), (0.032, 0.030, 0.022)),     # tonjolan alis
    ell("h", (-0.040, 0.505, 0.735), (0.032, 0.030, 0.022)),
    ell("h", (0, 0.636, 0.686), (0.028, 0.022, 0.021)),         # hidung
]
head = build("Head", head_parts, (0, 0.36, 0.64), 0.0065, 2400, 5)
NOSE_C = Vector((0, 0.636, 0.690))


def head_col(p):
    c = TAN
    c = mix(c, SADDLE, 0.55 * sstep(0.76, 0.80, p.z) * sstep(0.50, 0.42, p.y))
    # moncong bawah & bibir putih
    w = sstep(0.46, 0.53, p.y) * sstep(0.675, 0.645, p.z)
    w = max(w, sstep(0.52, 0.58, p.y) * sstep(0.70, 0.68, p.z) * 0.75)
    # garis tengah dahi (blaze) tipis
    w = max(w, 0.8 * sstep(0.018, 0.006, abs(p.x)) * sstep(0.46, 0.52, p.y) * sstep(0.66, 0.70, p.z))
    c = mix(c, WHITE, w)
    n = (p - NOSE_C).length
    return mix(c, NOSE, sstep(0.034, 0.024, n))


paint(head, head_col)

# ------------------------------------------------------------------ rahang
jaw_parts = [
    ell("j", (0, 0.535, 0.625), (0.044, 0.075, 0.020)),
    ell("j", (0, 0.49, 0.628), (0.050, 0.040, 0.024)),
]
jaw = build("Jaw", jaw_parts, (0, 0.47, 0.635), 0.005, 700, 4)
paint(jaw, lambda p: mix(WHITE, MOUTH, sstep(0.623, 0.640, p.z)))

# ------------------------------------------------------------------ telinga (model tegak; terkulai = rotasi di Godot)
ears = []
for sx, nm in [(1, "EarL"), (-1, "EarR")]:
    parts = [
        ell("e", (0.072 * sx, 0.398, 0.800), (0.058, 0.022, 0.046), (-12, 22 * sx, 0)),
        ell("e", (0.084 * sx, 0.400, 0.845), (0.040, 0.017, 0.040), (-12, 18 * sx, 0)),
        ell("e", (0.094 * sx, 0.402, 0.878), (0.020, 0.011, 0.022)),
    ]
    e = build(nm, parts, (0.062 * sx, 0.40, 0.775), 0.0045, 500, 3)
    paint(e, lambda p: mix(EAR, (0.55, 0.36, 0.28), sstep(0.004, 0.0, p.y - 0.380) * 0.0))
    ears.append(e)

# ------------------------------------------------------------------ ekor
tail_parts = seg("tl", (0, -0.38, 0.52), (0, -0.50, 0.66), 0.038, 0.026, 12) + \
    seg("tl", (0, -0.50, 0.66), (0, -0.53, 0.78), 0.026, 0.016, 10)
tail = build("Tail", tail_parts, (0, -0.37, 0.51), 0.007, 700, 8)
paint(tail, lambda p: mix(TAN, WHITE, sstep(0.72, 0.77, p.z)))

# ------------------------------------------------------------------ kaki
legs = []
for sx, nm in [(1, "LegFL"), (-1, "LegFR")]:
    x = 0.088 * sx
    parts = [ell("lf", (x, 0.165, 0.34), (0.050, 0.060, 0.090))] + \
        seg("lf", (x, 0.17, 0.27), (x, 0.185, 0.07), 0.038, 0.030, 14) + \
        [ell("lf", (x, 0.205, 0.028), (0.036, 0.052, 0.028))]
    lg = build(nm, parts, (x, 0.165, 0.40), 0.0065, 700, 8)
    paint(lg, lambda p: mix(TAN, WHITE, sstep(0.13, 0.08, p.z)))
    legs.append(lg)
for sx, nm in [(1, "LegBL"), (-1, "LegBR")]:
    x = 0.090 * sx
    parts = [ell("lb", (x, -0.24, 0.36), (0.058, 0.095, 0.115), (-15, 0, 0))] + \
        seg("lb", (x, -0.29, 0.27), (x, -0.335, 0.13), 0.040, 0.030, 10) + \
        seg("lb", (x, -0.335, 0.13), (x, -0.315, 0.05), 0.030, 0.028, 6) + \
        [ell("lb", (x, -0.295, 0.028), (0.036, 0.052, 0.028))]
    lg = build(nm, parts, (x, -0.25, 0.42), 0.0065, 800, 8)
    paint(lg, lambda p: mix(TAN, WHITE, sstep(0.11, 0.06, p.z)))
    legs.append(lg)

# ------------------------------------------------------------------ posisi mata (permukaan kepala)
deps = bpy.context.evaluated_depsgraph_get()
for sx in (1, -1):
    org = Vector((0.050 * sx, 0.9, 0.722))
    hit, loc, nrm, idx = head.ray_cast(head.matrix_world.inverted() @ org, Vector((0, -1, 0)))
    if hit:
        w = head.matrix_world @ loc
        print("EYE %+.0f %.4f %.4f %.4f" % (sx, w.x, w.y, w.z))

tot = 0
for o in bpy.data.objects:
    if o.type == 'MESH':
        t = sum(len(p.vertices) - 2 for p in o.data.polygons)
        tot += t
        print("PART %-6s tris=%5d origin=(%.3f, %.3f, %.3f)" % (o.name, t, *o.location))
print("TOTAL_TRIS", tot)

# material tunggal: vertex color jadi albedo (Godot mengganti dengan material bulu)
mat = bpy.data.materials.new("DogFur")
mat.use_nodes = True
bsdf = mat.node_tree.nodes["Principled BSDF"]
vc = mat.node_tree.nodes.new("ShaderNodeVertexColor")
vc.layer_name = "Col"
mat.node_tree.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.85
for o in bpy.data.objects:
    if o.type == 'MESH':
        o.data.materials.clear()
        o.data.materials.append(mat)

import os
os.makedirs(os.path.dirname(os.path.abspath(OUT)), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_colors=True,
                          export_normals=True, export_texcoords=False, export_materials='EXPORT',
                          export_apply=True, export_yup=True)
print("WROTE", OUT)

if PREVIEW:
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_WORKBENCH'
    sc.display.shading.color_type = 'VERTEX'
    sc.display.shading.light = 'STUDIO'
    sc.render.resolution_x = 900
    sc.render.resolution_y = 600
    cam_d = bpy.data.cameras.new("c")
    cam_d.lens = 50
    cam = bpy.data.objects.new("c", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    for i, (pos, tgt) in enumerate([((1.6, 1.3, 0.75), (0, 0.05, 0.42)), ((1.9, -0.05, 0.5), (0, 0.05, 0.42)),
                                    ((0.25, 1.6, 0.72), (0, 0.3, 0.55))]):
        cam.location = pos
        d = Vector(tgt) - Vector(pos)
        cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = PREVIEW.replace(".png", "_%d.png" % i)
        bpy.ops.render.render(write_still=True)
