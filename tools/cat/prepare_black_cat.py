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
# ---------------------------------------------------------------- bentuk anggora berisi
# Model asli kucing pendek ramping. Vertex digeser di pose rest (bobot skin tetap), dibaurkan
# per tulang lewat bobot skin: badan lebih lebar & perut berisi, surai leher dan dada mengembang,
# kepala sedikit lebih besar dengan pipi, kaki lebih tebal, ekor plume besar.
CHUBBY = True
SX_TORSO = 1.50        # lebar badan (skala dari garis tengah)
SZ_TORSO_UP = 1.07     # punggung
SZ_TORSO_DN = 1.24     # perut / dada bawah
HEAD_S = 1.16          # kepala (seragam, poros di pangkal kepala)
# tebal bulu tambahan sepanjang normal (m, skala asli model; bahu asli 24 cm)
FLUFF = {
    "Neck1": 0.017, "Neck2": 0.014, "Chest": 0.008, "Spine": 0.006, "Hips": 0.012,
    "Head": 0.002, "Jaw": 0.0,
    "Tail1": 0.011, "Tail2": 0.019, "Tail3": 0.025, "Tail4": 0.028, "Tail5": 0.026, "Tail6": 0.020,
    "Upper": 0.014, "Lower": 0.011, "Pastern": 0.010, "Paw": 0.0075,
}
RUFF_PUSH = 0.014      # dada berbulu ke depan-bawah
CHEEK_PUSH = 0.007     # pipi & surai rahang ke samping
SMOOTH_ITERS = 10


def chubby_reshape():
    bones = arm.data.bones
    mw = body.matrix_world
    mwi = mw.inverted()
    m3 = mw.to_3x3()
    H = lambda n: arm.matrix_world @ bones[n].head_local
    gidx = {g.index: g.name for g in body.vertex_groups}
    me = body.data
    nv = len(me.vertices)
    mat_names = [m.name if m else "" for m in me.materials]
    vmat = [""] * nv
    for p in me.polygons:
        for vi in p.vertices:
            vmat[vi] = mat_names[p.material_index]
    pos = [mw @ v.co for v in me.vertices]
    # normal dihaluskan lintas seam (verteks kembar di posisi sama dirata-rata)
    weld = {}
    for i in range(nv):
        weld.setdefault((round(pos[i].x, 5), round(pos[i].y, 5), round(pos[i].z, 5)), []).append(i)
    nrm = [(m3 @ v.normal) for v in me.vertices]
    for ids in weld.values():
        if len(ids) > 1:
            s = Vector((0, 0, 0))
            for i in ids:
                s += nrm[i]
            for i in ids:
                nrm[i] = s
    nrm = [n.normalized() if n.length > 1e-9 else Vector((0, 0, 1)) for n in nrm]
    # hanya bulu hitam (vertex color gelap) yang ditebalkan; mulut & dalam telinga tetap
    coat = [True] * nv
    ca = me.color_attributes.get("Color")
    if ca is not None:
        if ca.domain == 'POINT':
            for i in range(nv):
                c = ca.data[i].color
                coat[i] = max(c[0], c[1], c[2]) < 0.06
        else:
            for lp in me.loops:
                c = ca.data[lp.index].color
                if max(c[0], c[1], c[2]) >= 0.06:
                    coat[lp.vertex_index] = False
    eye_z = [pos[i].z for i in range(nv) if vmat[i] == "Eye_Gold"]
    eye_bottom = min(eye_z) if eye_z else H("Head").z - 0.01
    torso_names = {"Root", "Hips", "Spine", "Chest"}
    wts = []
    for v in me.vertices:
        ws = {gidx[g.group]: g.weight for g in v.groups}
        tot = sum(ws.values())
        wts.append({k: w / tot for k, w in ws.items()} if tot > 1e-6 else {})
    bins = {}
    for i in range(nv):
        if vmat[i] == "Fur" and sum(wts[i].get(n, 0.0) for n in torso_names) > 0.8:
            b = int(round(pos[i].y / 0.01))
            lo, hi = bins.get(b, (9.0, -9.0))
            bins[b] = (min(lo, pos[i].z), max(hi, pos[i].z))
    def zc(y):
        b = int(round(y / 0.01))
        acc, n = 0.0, 0
        for k in range(b - 2, b + 3):
            if k in bins:
                acc += (bins[k][0] + bins[k][1]) * 0.5
                n += 1
        return acc / n if n else 0.19
    hp = H("Head")
    leg_x = {}
    for n in bones.keys():
        if n.startswith("Front_") or n.startswith("Hind_"):
            leg_x[n] = H(n.split("_")[0] + "_Upper_" + n[-1]).x
    rigid = [Vector((0, 0, 0)) for _ in range(nv)]
    fluff = [Vector((0, 0, 0)) for _ in range(nv)]
    for i in range(nv):
        ws = wts[i]
        if not ws:
            continue
        p = pos[i]
        fur = vmat[i] == "Fur"
        d = Vector((0, 0, 0))
        amt = 0.0
        for name, w in ws.items():
            q = p.copy()
            if name in torso_names:
                c = zc(p.y)
                q.x = p.x * SX_TORSO
                q.z = c + (p.z - c) * (SZ_TORSO_UP if p.z > c else SZ_TORSO_DN)
            elif name in ("Neck1", "Neck2"):
                q.x = p.x * (1.0 + (SX_TORSO - 1.0) * 0.6)
            elif name in ("Head", "Jaw", "Ear_L", "Ear_R"):
                q = hp + (p - hp) * HEAD_S
            elif name in leg_x:
                q.x += leg_x[name] * (SX_TORSO - 1.0) * 0.85
            d += (q - p) * w
            key = name.split("_")[1] if name in leg_x else name
            amt += FLUFF.get(key, 0.0) * w
        rigid[i] = d
        if fur and coat[i]:
            n = nrm[i]
            off = n * amt
            wn = ws.get("Chest", 0.0) * 0.7 + ws.get("Neck1", 0.0) + ws.get("Neck2", 0.0)
            front = max(0.0, n.dot(Vector((0, -0.7, -0.71)).normalized()))
            off += n * RUFF_PUSH * min(1.0, wn) * front
            # pipi/rahang: bulu ke samping di bawah mata
            wh = ws.get("Head", 0.0) + ws.get("Jaw", 0.0) + ws.get("Neck2", 0.0) * 0.5
            below = max(0.0, min(1.0, (eye_bottom + 0.002 - p.z) / 0.014))
            side = min(1.0, max(0.0, (abs(p.x) - 0.010) / 0.010))
            off += n * CHEEK_PUSH * wh * below * abs(n.x) * side
            fluff[i] = off
    # haluskan medan geser bulu di sepanjang tepi mesh bulu
    adj = [[] for _ in range(nv)]
    for e in me.edges:
        a, b = e.vertices
        if vmat[a] == "Fur" and vmat[b] == "Fur":
            adj[a].append(b)
            adj[b].append(a)
    for _ in range(SMOOTH_ITERS):
        nf = fluff[:]
        for i in range(nv):
            if adj[i]:
                s = Vector((0, 0, 0))
                for j in adj[i]:
                    s += fluff[j]
                nf[i] = fluff[i] * 0.5 + (s / len(adj[i])) * 0.5
        fluff = nf
        for ids in weld.values():
            if len(ids) > 1:
                s = Vector((0, 0, 0))
                for k in ids:
                    s += fluff[k]
                s /= len(ids)
                for k in ids:
                    fluff[k] = s
    for i, v in enumerate(me.vertices):
        q = pos[i] + rigid[i] + fluff[i]
        if pos[i].z < 0.004:
            q.z = min(q.z, pos[i].z + 0.001)   # telapak tetap menapak
        v.co = mwi @ q
    me.update()
    try:
        bpy.context.view_layer.objects.active = body
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    except Exception as e:
        print("normals clear skip:", e)
    print("CHUBBY verts:", nv, "eye_bottom=%.4f" % eye_bottom, "dims:", tuple(round(x, 3) for x in body.dimensions))


if CHUBBY:
    chubby_reshape()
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
