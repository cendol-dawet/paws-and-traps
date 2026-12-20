# Menyiapkan model kucing hitam untuk PAWS & TRAPS (jalankan dengan Blender 5.x):
#   blender -b --factory-startup --python tools/cat/prepare_black_cat.py -- <src.glb> <out.glb>
#
# Sumber: "Black Cat" oleh vinish.dev (https://vinish.dev/free-3d-models/cats), CC BY 4.0.
# Perubahan: icosphere sisa dihapus, kalung kain merah ditambahkan (dibentuk dengan raycast ke
# permukaan leher supaya menempel, bobot skin disalin dari badan), lalu diekspor ulang ke GLB.
# Skrip mencetak posisi soket lonceng dan kecepatan langkah tiap klip untuk cat_rig.gd.
import bpy, bmesh, math, sys
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SRC = argv[0] if len(argv) > 0 else r"d:\tmp\paws_assets\vinish\black-cat.glb"
OUT = argv[1] if len(argv) > 1 else r"assets/characters/cat/black_cat.glb"

COLLAR_T = 0.42          # posisi kalung di sepanjang leher (0 = Chest, 1 = Head)
COLLAR_HALF_W = 0.0062   # setengah lebar tali (m, skala asli model)
COLLAR_SINK = 0.0012     # tali sedikit menekan bulu
COLLAR_THICK = 0.0030
N_AROUND = 72
N_PROFILE = 12

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
for o in list(bpy.data.objects):
    if o.type == 'MESH' and o.name.startswith("Icosphere"):
        bpy.data.objects.remove(o, do_unlink=True)

arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
body = next(o for o in bpy.data.objects if o.type == 'MESH')
arm.data.pose_position = 'REST'
bpy.context.view_layer.update()

# ---------------------------------------------------------------- BVH permukaan bulu (pose rest)
dg = bpy.context.evaluated_depsgraph_get()
ev = body.evaluated_get(dg)
me = ev.to_mesh()
fur_idx = [i for i, m in enumerate(body.data.materials) if m and m.name == "Fur"]
verts = [body.matrix_world @ v.co for v in me.vertices]
polys = [tuple(p.vertices) for p in me.polygons if p.material_index in fur_idx]
bvh = BVHTree.FromPolygons(verts, polys)
ev.to_mesh_clear()

def bone_head(name):
    return arm.matrix_world @ arm.data.bones[name].head_local

chest = bone_head("Chest")
headp = bone_head("Head")
axis = (headp - chest).normalized()

def ring_radius(center, n, samples=24):
    up = Vector((0, 0, 1))
    side = n.cross(up).normalized()
    upv = side.cross(n).normalized()
    rs = []
    for k in range(samples):
        th = math.tau * k / samples
        d = side * math.cos(th) + upv * math.sin(th)
        hit = bvh.ray_cast(center, d, 0.2)
        if hit[0] is not None:
            rs.append((hit[0] - center).length)
    return sum(rs) / max(len(rs), 1), len(rs)

print("NECK PROFILE (t, mean radius, hits)")
for i in range(11):
    t = i / 10.0
    c = chest.lerp(headp, t)
    r, h = ring_radius(c, axis)
    print("  t=%.2f r=%.4f hits=%d" % (t, r, h))

center = chest.lerp(headp, COLLAR_T)
n = axis
up = Vector((0, 0, 1))
side = n.cross(up).normalized()
upv = side.cross(n).normalized()

# ---------------------------------------------------------------- kalung
bm = bmesh.new()
uv_layer = bm.loops.layers.uv.new("UVMap")
grid = []
radius_cache = {}
def surface_r(th, a):
    key = (round(th, 5), round(a, 5))
    if key in radius_cache:
        return radius_cache[key]
    d = side * math.cos(th) + upv * math.sin(th)
    o = center + n * a
    hit = bvh.ray_cast(o, d, 0.2)
    r = (hit[0] - o).length if hit[0] is not None else 0.04
    radius_cache[key] = r
    return r

# radius dihaluskan sedikit di sepanjang keliling (hindari tali bergelombang mengikuti helai)
raw = [[surface_r(math.tau * i / N_AROUND, a) for a in (-COLLAR_HALF_W, 0.0, COLLAR_HALF_W)] for i in range(N_AROUND)]
def smooth_r(i, col):
    acc = 0.0
    w = 0.0
    for k in range(-2, 3):
        ww = 1.0 / (1.0 + abs(k))
        acc += raw[(i + k) % N_AROUND][col] * ww
        w += ww
    return acc / w

arc = 0.0
prev = None
u_list = []
for i in range(N_AROUND + 1):
    ii = i % N_AROUND
    th = math.tau * ii / N_AROUND
    d = side * math.cos(th) + upv * math.sin(th)
    row = []
    for j in range(N_PROFILE):
        ph = math.tau * j / N_PROFILE
        c, s = math.cos(ph), math.sin(ph)
        a = COLLAR_HALF_W * math.copysign(abs(s) ** 0.35, s)
        f = (a / COLLAR_HALF_W + 1.0) * 0.5
        r0 = smooth_r(ii, 0) * (1.0 - f) + smooth_r(ii, 2) * f if f < 1.0 else smooth_r(ii, 2)
        rad = (COLLAR_THICK * 0.5) * math.copysign(abs(c) ** 0.45, c) + COLLAR_THICK * 0.5 - COLLAR_SINK
        p = center + n * a + d * (r0 + rad)
        row.append(p)
    if prev is not None:
        arc += (row[0] - prev).length
    prev = row[0]
    u_list.append(arc)
    grid.append(row)

bv = [[bm.verts.new(p) for p in row] for row in grid[:N_AROUND]]
for i in range(N_AROUND):
    i2 = (i + 1) % N_AROUND
    for j in range(N_PROFILE):
        j2 = (j + 1) % N_PROFILE
        f = bm.faces.new((bv[i][j], bv[i2][j], bv[i2][j2], bv[i][j2]))
        for loop, (ri, pj) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
            loop[uv_layer].uv = (u_list[ri] / 0.04, pj / N_PROFILE)
bm.normal_update()
collar_me = bpy.data.meshes.new("Collar")
bm.to_mesh(collar_me)
bm.free()
# arah muka keluar
cbm = bmesh.new(); cbm.from_mesh(collar_me)
bmesh.ops.recalc_face_normals(cbm, faces=cbm.faces)
cbm.to_mesh(collar_me); cbm.free()
for p in collar_me.polygons:
    p.use_smooth = True
mat = bpy.data.materials.new("Collar")
mat.diffuse_color = (0.8, 0.05, 0.05, 1.0)
collar_me.materials.append(mat)
collar = bpy.data.objects.new("Collar", collar_me)
bpy.context.scene.collection.objects.link(collar)
collar.parent = arm
collar.matrix_parent_inverse = arm.matrix_world.inverted()

# bobot skin disalin dari badan (titik terdekat) supaya kalung ikut deformasi leher
bpy.context.view_layer.objects.active = collar
dt = collar.modifiers.new("dt", 'DATA_TRANSFER')
dt.object = body
dt.use_vert_data = True
dt.data_types_verts = {'VGROUP_WEIGHTS'}
dt.vert_mapping = 'POLYINTERP_NEAREST'
dt.layers_vgroup_select_src = 'ALL'
dt.layers_vgroup_select_dst = 'NAME'
bpy.ops.object.datalayout_transfer(modifier="dt")
bpy.ops.object.modifier_apply(modifier="dt")
am = collar.modifiers.new("Armature", 'ARMATURE')
am.object = arm

# ---------------------------------------------------------------- soket lonceng (depan-bawah kalung)
best = None
for i in range(N_AROUND):
    th = math.tau * i / N_AROUND
    d = side * math.cos(th) + upv * math.sin(th)
    score = d.z - 0.6 * d.y      # bawah (-Z) dan depan (-Y)
    if best is None or score < best[0]:
        best = (score, i, d)
_, bi, bd = best
sock = center + bd * (smooth_r(bi, 1) + COLLAR_THICK - COLLAR_SINK)
def to_godot(v):
    return Vector((v.x, v.z, -v.y))
neck_bone = "Neck1"
nb = arm.data.bones[neck_bone]
print("COLLAR center(blender)=", tuple(round(x, 4) for x in center), "axis=", tuple(round(x, 4) for x in n))
print("BELL_SOCKET godot_model_space=", tuple(round(x, 5) for x in to_godot(sock)), "dir=", tuple(round(x, 4) for x in to_godot(bd)))

# ---------------------------------------------------------------- analisis klip
arm.data.pose_position = 'POSE'
scene = bpy.context.scene
fps = scene.render.fps / scene.render.fps_base
print("FPS", fps)
if arm.animation_data is None:
    arm.animation_data_create()
for act in bpy.data.actions:
    arm.animation_data.action = act
    if hasattr(arm.animation_data, "action_slot") and act.slots:
        arm.animation_data.action_slot = act.slots[0]
    f0, f1 = act.frame_range
    steps = 48
    samples = []
    for k in range(steps + 1):
        fr = f0 + (f1 - f0) * k / steps
        scene.frame_set(int(math.floor(fr)), subframe=fr - math.floor(fr))
        pf = arm.matrix_world @ arm.pose.bones["Front_Paw_L"].head
        ph = arm.matrix_world @ arm.pose.bones["Hind_Paw_L"].head
        samples.append((fr, pf.copy(), ph.copy()))
    dur = (f1 - f0) / fps
    # kecepatan tanah: laju mundur kaki depan saat paling rendah (fase menapak)
    zs = sorted(s[1].z for s in samples)
    zthr = zs[len(zs) // 3]
    sp = []
    for k in range(steps):
        a, b = samples[k], samples[k + 1]
        if a[1].z <= zthr and b[1].z <= zthr:
            sp.append(abs(b[1].y - a[1].y) / ((b[0] - a[0]) / fps))
    sp.sort()
    ground = sp[len(sp) // 2] if sp else 0.0
    spread = max(samples, key=lambda s: (s[1] - s[2]).length)
    print("CLIP %-6s dur=%.3fs ground_speed=%.3f m/s  max_spread_t=%.3fs spread=%.3f" % (act.name, dur, ground, (spread[0] - f0) / fps, (spread[1] - spread[2]).length))
arm.animation_data.action = None
scene.frame_set(0)
arm.data.pose_position = 'POSE'

bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animations=True,
    export_animation_mode='ACTIONS', export_skins=True, export_yup=True, export_apply=False,
    export_force_sampling=True, export_frame_range=False)
print("EXPORTED", OUT)
