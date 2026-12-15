"""Ekspor rig lentur God Limited/Exclusive (blender-god-hidup-allmaps/
make_god_hidup_all.py) -> GLB berengsel per varian 6 map x limited/
exclusive, cocok template existing DragonTemplate{map}_god_limited /
DragonTemplate{map}_god_exclusive (format bounds sama persis dengan
blender-v0039-dragons/bounds.json, kunci file sama d{map}_{rarity}_{part}).

  blender -b --python export_god_hidup.py -- all
  blender -b --python export_god_hidup.py -- <MAP 1-6> <limited|exclusive>

Bagian per varian (5 GLB): body (badan+leher+kepala+kaki+mahkota+halo+
permata orbit), wingL, wingR (membran+ lengan+jari), tail (tabung badan
dari pangkal ekor u=48/78 + duri/plat ekor + bintang/planet ujung),
jaw (rahang bawah + taring/gigi bawah + duri dagu, ikut berengsel).
TANPA avatar penunggang (av_*) dan tanpa percikan aura (spark*,
konvensi sama seperti ekspor 0.0.39: aura = efek terpisah di game).
Objek tersembunyi rig (hide() -> z=-60, mis. halo/permata berlebih
tier Limited) dan objek degenerat (cheekspike*2 yang tak pernah
di-pose) dibuang otomatis.

Pose netral hidup t=0.06: mid-upstroke (flap~0.66 dari maks ~1.0,
sayap V hidup tidak terlipat/terangkat penuh), gelombang spine dan
gait kaki tetap terbaca, rahang sedikit terbuka (jaw_open~0.20),
kepala menoleh halus. Bukan pose render t=0.13 yang sayapnya sudah
terangkat kuat -- engsel bahu di game berputar +-1.35 rad, jadi pose
bakar harus di tengah ayunan.

Skala: koordinat rig dikali EXPORT_K=0.848 agar bounds God Exclusive
span sayap (x) dan tinggi (z) cocok bounds God lama 0.0.39
(8.711 x 5.386); kedalaman (y) tumbuh ~9.4 karena badan dewasa
panjang (memang desain God Limited/Exclusive, bisa ditunggangi).
Field "scale" tetap 1.44 (limited) / 1.60 (exclusive) seperti
bounds.json lama, jadi builder dragon_template39() menormalisasi
dengan cara yang sama dan server ScaleTo 0.66/0.74 memberi rasio
tampil Limited:Exclusive ~0.867 (desain 2.1:2.4 = 0.875).
Skala relatif Limited 0.875x dari rig (SCALE) tetap terbakar.

Warna material di-bake ke vertex color COLOR_0 per-face (material GLB
tunggal putih): shader sisik (scale_mat) dan nebula sayap di-bake
prosedural deterministik (fbm -> ramp palet varian + speckle bintang),
sama pendekatan ekspor 0.0.39. Decimate collapse per objek dengan
budget per bagian, total <8k tri/varian. Membran sayap di-solidify
agar dua sisi terlihat di Roblox. Depan Blender -Y (wajah -Z Roblox
setelah flip upload, pola 0.0.35/0.0.39).

Hasil: glb/d{map}_god_{tier}_{part}.glb (60 file) + bounds.json
(12 varian). TIDAK upload, TIDAK publish.
"""
import bpy, bmesh, json, math, os, re, subprocess, sys
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
GLB_DIR = os.path.join(HERE, "glb")
BOUNDS_PATH = os.path.join(HERE, "bounds.json")
SRC_PATH = os.path.join(HERE, "..", "blender-god-hidup-allmaps",
                        "make_god_hidup_all.py")

POSE_T = 0.06
EXPORT_K = 0.848
TAIL_RING = 48          # ring spine pangkal ekor (ctrl idx 8 dari 14, PER=6)
PARTS = ["body", "wingL", "wingR", "tail", "jaw"]
BUDGET = {"body": 5000, "tail": 700}   # wing/jaw raw sudah kecil, tanpa decimate
SCALE_FIELD = {"limited": 1.44, "exclusive": 1.60}  # sama bounds.json 0.0.39

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]


def run_all():
    os.makedirs(GLB_DIR, exist_ok=True)
    for mapnum in range(1, 7):
        for tier in ("limited", "exclusive"):
            cmd = [bpy.app.binary_path, "-b", "--python",
                   os.path.abspath(__file__), "--", str(mapnum), tier]
            print("RUN", mapnum, tier, flush=True)
            r = subprocess.run(cmd, capture_output=True, text=True)
            for line in r.stdout.splitlines():
                if line.startswith(("DONE", "EXCLUDE")):
                    print(" ", line, flush=True)
            if r.returncode != 0:
                print(r.stdout[-3000:]); print(r.stderr[-3000:])
                raise SystemExit(f"GAGAL map{mapnum} {tier}")
    bounds = json.load(open(BOUNDS_PATH))
    print("SELESAI SEMUA", len(bounds), "varian")
    for k in sorted(bounds):
        e = bounds[k]
        print(k, "tris", e["tris"], "bounds_rbx", e["bounds_rbx"],
              {p: e["parts"][p]["tris"] for p in PARTS})


if argv[0] == "all":
    run_all()
    raise SystemExit(0)

MAPNUM = int(argv[0]); TIER = argv[1]
assert 1 <= MAPNUM <= 6 and TIER in ("limited", "exclusive")
RARITY = "god_" + TIER
VKEY = f"d{MAPNUM}_{RARITY}"
os.makedirs(GLB_DIR, exist_ok=True)

# --- muat rig sebagai modul (mode "export": tidak memicu render) ---
_saved_argv = sys.argv
sys.argv = ["blender", "--", "export", str(MAPNUM), TIER]
G = {"__file__": os.path.abspath(SRC_PATH), "__name__": "make_god_hidup_all"}
exec(compile(open(SRC_PATH).read(), "make_god_hidup_all.py", "exec"), G)
sys.argv = _saved_argv
parts, pose = G["parts"], G["pose"]
spine_pose, spine_at = G["spine_pose"], G["spine_at"]
RIG_SCALE = G["SCALE"]            # 1.0 exclusive, 0.875 limited (terbakar di Dyn.set)
EXCL = G["EXCL"]
BODY_C, ACCENT, BELLY_C = G["BODY_C"], G["ACCENT"], G["BELLY_C"]
NPTS, SIDES = G["NPTS"], G["SIDES"]

pose(POSE_T)
bpy.context.view_layer.update()

# ---------- klasifikasi bagian ----------
def classify(name):
    if name.startswith("av_") or name.startswith("spark"):
        return None                      # avatar penunggang / percikan aura
    if name in ("body", "belly"):
        return "split"                   # tabung kontinu dipotong di pangkal ekor
    if name == "jaw" or name == "chinspike" or \
            name.startswith(("fanglow", "toothlow")):
        return "jaw"
    for lab, part in (("L", "wingL"), ("R", "wingR")):
        if name in (f"membrane{lab}", f"wingarm{lab}", f"wingmuscle{lab}",
                    f"wingclaw{lab}", f"wingorn{lab}") or \
                re.fullmatch(rf"(finger|wingstar){lab}\d+", name):
            return part
    if name in ("tail_star", "planet", "planet_ring"):
        return "tail"
    m = re.fullmatch(r"plate(\d+)", name)
    if m:   # u = 0.16 + i*0.62/12; pangkal ekor u=0.615 -> i>=9 ekor
        return "tail" if int(m.group(1)) >= 9 else "body"
    m = re.fullmatch(r"spike(\d+)", name)
    if m:   # u = 0.05 + i*0.90/15; i>=10 -> u>=0.65 ekor
        return "tail" if int(m.group(1)) >= 10 else "body"
    m = re.fullmatch(r"orn(\d+)", name)
    if m:   # u = 0.28 + i*0.20; orn2 u=0.68 di ekor
        return "tail" if int(m.group(1)) >= 2 else "body"
    return "body"

def is_hidden(o):
    vs = [v.co for v in o.data.vertices]
    if all(v.z < -50 for v in vs):
        return True                      # Dyn.hide()
    span = [max(v[i] for v in vs) - min(v[i] for v in vs) for i in range(3)]
    return max(span) < 1e-6              # degenerat tak ter-pose (cheekspike*2)

groups = {p: [] for p in PARTS}
excluded = {"avatar": 0, "sparkles": 0, "hidden": 0}
split_src = {}
for name, dyn in parts.items():
    part = classify(name)
    if part is None:
        excluded["avatar" if name.startswith("av_") else "sparkles"] += 1
        continue
    if is_hidden(dyn.o):
        excluded["hidden"] += 1
        continue
    if part == "split":
        split_src[name] = dyn.o
    else:
        groups[part].append(dyn.o)
print("EXCLUDE", VKEY, excluded, flush=True)

# ---------- potong tabung body/belly di ring pangkal ekor ----------
def split_tube(o, sides, body_name, tail_name):
    """Faces tube_faces(NPTS, sides): segmen ring i, sisi k.
    body = segmen < TAIL_RING, tail = segmen >= TAIL_RING.
    Ujung potongan ditutup fan agar tidak hollow saat ekor berputar."""
    verts = [tuple(v.co) for v in o.data.vertices]
    mat = o.data.materials[0] if o.data.materials else None
    out = {}
    for label, segs, cap_ring in (("body", range(0, TAIL_RING), TAIL_RING),
                                  ("tail", range(TAIL_RING, NPTS - 1), TAIL_RING)):
        faces, used = [], {}
        def remap(idx):
            if idx not in used:
                used[idx] = len(used)
            return used[idx]
        for i in segs:
            for k in range(sides):
                a, b = i * sides + k, i * sides + (k + 1) % sides
                faces.append((remap(a), remap(b), remap(b + sides), remap(a + sides)))
        # tutup ring potongan + ring ujung bebas (leher / ujung ekor)
        cap_rings = [cap_ring, 0 if label == "body" else NPTS - 1]
        new_verts = [None] * len(used)
        for old, new in used.items():
            new_verts[new] = verts[old]
        for ring in cap_rings:
            ring_idx = [ring * sides + k for k in range(sides)]
            c = tuple(sum(verts[i][j] for i in ring_idx) / sides for j in range(3))
            ci = len(new_verts); new_verts.append(c)
            for k in range(sides):
                faces.append((remap(ring_idx[k]), remap(ring_idx[(k + 1) % sides]), ci))
        me = bpy.data.meshes.new(body_name if label == "body" else tail_name)
        me.from_pydata(new_verts, [], faces); me.update()
        if mat:
            me.materials.append(mat)
        for p in me.polygons:
            p.use_smooth = True
        no = bpy.data.objects.new(me.name, me)
        bpy.context.collection.objects.link(no)
        out[label] = no
    bpy.data.objects.remove(o, do_unlink=True)
    return out

for src_name, sides in (("body", SIDES), ("belly", 12)):
    res = split_tube(split_src[src_name], sides,
                     src_name + "_tube", src_name + "_tail_tube")
    groups["body"].append(res["body"])
    groups["tail"].append(res["tail"])

# buang semua objek di luar grup (avatar, sparkles, hidden, kamera dll)
keep = {id(o) for objs in groups.values() for o in objs}
for o in list(bpy.data.objects):
    if id(o) not in keep:
        me = o.data if o.type == "MESH" else None
        bpy.data.objects.remove(o, do_unlink=True)
        if me is not None and me.users == 0:
            bpy.data.meshes.remove(me)

# ---------- engsel (koordinat rig belum ter-skala -> x RIG_SCALE x EXPORT_K) ----------
def scaled(v):
    return Vector(v) * (RIG_SCALE * EXPORT_K)

pts, radii, ph, bob = spine_pose(POSE_T)
hinges = {"body": Vector((0, 0, 0))}
outer_hinges = {}
for sd, part in ((-1, "wingL"), (1, "wingR")):
    pos, (sside, stan, sup), (rx, rz) = spine_at(pts, radii, 0.34)
    shoulder = pos + sside * (sd * rx * 0.85) + sup * (rz * 0.62)
    hinges[part] = scaled(shoulder)
    # siku: rumus sama seperti pose() sayap
    flap = math.sin(ph) + 0.30 * math.sin(2 * ph + 0.6)
    fold = max(0.0, -math.sin(ph - 0.5))
    elbow_ang = 0.55 + 0.85 * flap * 0.62
    elbow = (shoulder + sside * (sd * math.cos(elbow_ang) * (2.35 - fold * 0.35))
             + sup * (math.sin(elbow_ang) * (2.35 - fold * 0.35))
             + stan * (0.25 + fold * 0.55))
    outer_hinges[part] = scaled(elbow)

tail_u = TAIL_RING / (NPTS - 1)
hinges["tail"] = scaled(spine_at(pts, radii, tail_u)[0])
tail_hinges = [scaled(spine_at(pts, radii, u)[0]) for u in (tail_u, 0.78, 0.90)]

# engsel rahang: titik awal tabung jaw H(0, 0.05, -0.22), frame kepala pose()
hpos, _, _ = spine_at(pts, radii, 0.0)
yaw = 0.16 * math.sin(ph * 0.5 - 0.7)
fwd = Vector((yaw, -1.0, 0.16 + 0.10 * math.sin(ph - 1.9))).normalized()
side = fwd.cross(Vector((0, 0, 1)))
if side.length < 0.05:
    side = Vector((1, 0, 0))
side.normalize()
if side.x < 0:
    side = -side
up = fwd.cross(side).normalized()
hinges["jaw"] = scaled(hpos + fwd * 0.05 + up * -0.22)

# ---------- skala ekspor + solidify membran ----------
for part in PARTS:
    for o in groups[part]:
        o.data.transform(Matrix.Scale(EXPORT_K, 4))
        o.data.update()

def apply_modifiers(o):
    dg = bpy.context.evaluated_depsgraph_get()
    eo = o.evaluated_get(dg)
    new_me = bpy.data.meshes.new_from_object(eo)
    old = o.data
    o.data = new_me
    o.modifiers.clear()
    if old.users == 0:
        bpy.data.meshes.remove(old)

for part in ("wingL", "wingR"):
    for o in groups[part]:
        if o.name.startswith("membrane"):
            mod = o.modifiers.new("solid", "SOLIDIFY")
            mod.thickness = 0.03; mod.offset = 0.0
            apply_modifiers(o)

# ---------- decimate per bagian (pola export_0039.py) ----------
def mesh_tris(me):
    return sum(len(p.vertices) - 2 for p in me.polygons)

def world_diag(o):
    vs = [v.co for v in o.data.vertices]
    mn = [min(v[i] for v in vs) for i in range(3)]
    mx = [max(v[i] for v in vs) for i in range(3)]
    return math.sqrt(sum((mx[i] - mn[i]) ** 2 for i in range(3)))

def decimate_part(objs, budget):
    info = [[o, mesh_tris(o.data), max(world_diag(o), 0.01) ** 1.15, 0]
            for o in objs]
    total = sum(i[1] for i in info)
    if total <= budget:
        return total
    fixed = {}
    for _ in range(12):
        free = [i for i in info if id(i[0]) not in fixed]
        if not free:
            break
        remain = budget - sum(fixed.values())
        wsum = sum(i[2] for i in free)
        changed = False
        for i in free:
            tgt = remain * i[2] / wsum if wsum else i[1]
            lo, hi = min(i[1], 18), min(i[1], 460)
            if tgt < lo:
                fixed[id(i[0])] = lo; changed = True
            elif tgt > hi:
                fixed[id(i[0])] = hi; changed = True
            i[3] = max(lo, min(hi, tgt))
        if not changed:
            break
    for o, t, _w, tgt in info:
        ratio = tgt / t if t else 1.0
        if ratio < 0.92 and t > 24:
            mod = o.modifiers.new("dec", "DECIMATE")
            mod.decimate_type = "COLLAPSE"
            mod.ratio = max(ratio, 0.02)
            mod.use_collapse_triangulate = True
            apply_modifiers(o)
    return sum(mesh_tris(o.data) for o in objs)

# weld verteks berhimpit (kutub sphere Dyn 16x10 dll) agar decimate
# collapse benar-benar mencapai rasio target; tanpa ini sphere
# mentok ~102 tri dan total varian >10k.
for part in PARTS:
    for o in groups[part]:
        bm = bmesh.new(); bm.from_mesh(o.data)
        bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=0.0005)
        bm.to_mesh(o.data); bm.free(); o.data.update()

for part, budget in BUDGET.items():
    decimate_part(groups[part], budget)
bpy.context.view_layer.update()

# ---------- bake warna -> vertex color COLOR_0 ----------
def lin(c):
    return tuple(max(0.0, min(1.0, x)) ** 2.2 for x in c)

def _hash3(ix, iy, iz):
    n = (ix * 374761393 + iy * 668265263 + iz * 1274126177) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFFFF) / 4294967296.0

def _vnoise(p):
    ix, iy, iz = math.floor(p[0]), math.floor(p[1]), math.floor(p[2])
    fx, fy, fz = p[0] - ix, p[1] - iy, p[2] - iz
    sx, sy, sz = fx*fx*(3-2*fx), fy*fy*(3-2*fy), fz*fz*(3-2*fz)
    def L(a, b, t): return a + (b - a) * t
    return L(L(L(_hash3(ix,iy,iz), _hash3(ix+1,iy,iz), sx),
               L(_hash3(ix,iy+1,iz), _hash3(ix+1,iy+1,iz), sx), sy),
             L(L(_hash3(ix,iy,iz+1), _hash3(ix+1,iy,iz+1), sx),
               L(_hash3(ix,iy+1,iz+1), _hash3(ix+1,iy+1,iz+1), sx), sy), sz)

def fbm(p):
    return (0.55 * _vnoise(p)
            + 0.30 * _vnoise((p[0]*2.13+5.2, p[1]*2.13+1.3, p[2]*2.13+2.8))
            + 0.15 * _vnoise((p[0]*4.41+9.1, p[1]*4.41+3.7, p[2]*4.41+6.4)))

def ramp(stops, t):
    t = max(0.0, min(1.0, t))
    for i in range(len(stops) - 1):
        p0, c0 = stops[i]; p1, c1 = stops[i + 1]
        if t <= p1 or i == len(stops) - 2:
            f = 0.0 if p1 == p0 else max(0.0, min(1.0, (t - p0) / (p1 - p0)))
            return tuple(c0[k] + (c1[k] - c0[k]) * f for k in range(3))
    return stops[-1][1]

def speckle(p, prob, seed):
    q = 9.0
    h = _hash3(int(round(p[0]*q)) + seed*101, int(round(p[1]*q)) - seed*57,
               int(round(p[2]*q)) + seed*31)
    return h < prob

SEED = MAPNUM * 13 + (7 if EXCL else 3)
SCALE_BASE = {"body": BODY_C,
              "darkm": tuple(x * 0.5 for x in BODY_C),
              "belly": BELLY_C}

def shader_color(mat_name, p):
    """Bake scale_mat / nebula_mat per-face (sRGB -> linear)."""
    if mat_name == "nebula":
        deep = tuple(x * 0.4 for x in BODY_C)
        bright = tuple(min(1.0, x * 1.3 + 0.1) for x in BODY_C)
        t = fbm((p[0]*0.55 + SEED, p[1]*0.55, p[2]*0.55 - SEED))
        tt = max(0.0, min(1.0, (t - 0.16) / 0.68))
        col = ramp([(0.0, deep), (0.35, BODY_C), (0.6, bright),
                    (0.82, ACCENT), (0.96, (1.0, 0.82, 0.45))], tt)
        if speckle(p, 0.05, SEED + 7):
            col = tuple(col[k] + ((1.0, 0.94, 0.8)[k] - col[k]) * 0.8
                        for k in range(3))
        return lin(col)
    base = SCALE_BASE[mat_name]
    dark = tuple(x * 0.40 for x in base)
    light = tuple(min(1.0, x * 1.30 + 0.06) for x in base)
    t = fbm((p[0]*1.35 + SEED*0.7, p[1]*1.35, p[2]*1.35 - SEED*0.3))
    tt = max(0.0, min(1.0, (t - 0.18) / 0.64))
    col = ramp([(0.0, dark), (0.35, base), (0.72, light), (0.95, ACCENT)], tt)
    return lin(col)

VC_MAT = None
def vc_material():
    global VC_MAT
    if VC_MAT is None:
        m = bpy.data.materials.new("vc_white"); m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (1, 1, 1, 1)
        b.inputs["Roughness"].default_value = 0.85
        VC_MAT = m
    return VC_MAT

def plain_color(material):
    if material and material.use_nodes and \
            "Principled BSDF" in material.node_tree.nodes:
        c = material.node_tree.nodes["Principled BSDF"] \
            .inputs["Base Color"].default_value
        return (c[0], c[1], c[2])       # sudah linear (lin() di rig)
    return (1.0, 1.0, 1.0)

for part in PARTS:
    for o in groups[part]:
        me = o.data
        mat_name = me.materials[0].name if me.materials else ""
        is_shader = mat_name in SCALE_BASE or mat_name == "nebula"
        base = None if is_shader else plain_color(
            me.materials[0] if me.materials else None)
        for attr in list(me.color_attributes):
            me.color_attributes.remove(attr)
        attr = me.color_attributes.new(name="Color", type="FLOAT_COLOR",
                                       domain="CORNER")
        for poly in me.polygons:
            col = shader_color(mat_name, poly.center) if is_shader else base
            rgba = (col[0], col[1], col[2], 1.0)
            for li in poly.loop_indices:
                attr.data[li].color = rgba
        me.color_attributes.active_color = attr
        me.materials.clear()
        me.materials.append(vc_material())

# ---------- bounds (format blender-v0039-dragons/bounds.json) ----------
def bounds_of(objs):
    mn = [1e9] * 3; mx = [-1e9] * 3
    for o in objs:
        for v in o.data.vertices:
            for i in range(3):
                mn[i] = min(mn[i], v.co[i]); mx[i] = max(mx[i], v.co[i])
    return mn, mx

def r3(v):
    return [round(float(x), 3) for x in v]

all_objs = [o for part in PARTS for o in groups[part]]
mn, mx = bounds_of(all_objs)
center = [(mn[i] + mx[i]) / 2 for i in range(3)]
entry = {
    "map": MAPNUM, "rarity": RARITY, "scale": SCALE_FIELD[TIER],
    "template": f"DragonTemplate{MAPNUM}_{RARITY}",
    "center_blender": r3(center),
    "min_blender": r3(mn), "max_blender": r3(mx),
    "bounds_rbx": r3([mx[0]-mn[0], mx[2]-mn[2], mx[1]-mn[1]]),
    "tris": sum(mesh_tris(o.data) for o in all_objs),
    "jaw_chin_added": False,
    "pose_t": POSE_T, "export_k": EXPORT_K,
    "source_rig": "blender-god-hidup-allmaps/make_god_hidup_all.py",
    "excluded_objects": excluded,
    "parts": {},
}
assert entry["tris"] < 8000, f"tri {entry['tris']} >= 8000"
for part in PARTS:
    objs = groups[part]
    pmn, pmx = bounds_of(objs)
    pctr = [(pmn[i] + pmx[i]) / 2 for i in range(3)]
    h = hinges[part]
    rel_part = [h[i] - pctr[i] for i in range(3)]
    rel_dragon = [h[i] - center[i] for i in range(3)]
    pinfo = {
        "bounds_rbx": r3([pmx[0]-pmn[0], pmx[2]-pmn[2], pmx[1]-pmn[1]]),
        "tris": sum(mesh_tris(o.data) for o in objs),
        "objects": len(objs),
        "center_blender": r3(pctr),
        "pos_rbx_rel_dragon_center": r3([pctr[0]-center[0],
                                         pctr[2]-center[2],
                                         pctr[1]-center[1]]),
        "hinge_blender": r3(h),
        "hinge_rbx_rel_part_center": r3([rel_part[0], rel_part[2], rel_part[1]]),
        "hinge_rbx_rel_dragon_center": r3([rel_dragon[0], rel_dragon[2],
                                           rel_dragon[1]]),
    }
    if part in outer_hinges:
        oh = outer_hinges[part]
        pinfo["outer_hinge_blender"] = r3(oh)
        pinfo["outer_hinge_rbx_rel_dragon_center"] = r3(
            [oh[0]-center[0], oh[2]-center[2], oh[1]-center[1]])
    if part == "tail":
        pinfo["segment_hinges_blender"] = [r3(t) for t in tail_hinges]
    entry["parts"][part] = pinfo

for part in PARTS:
    bpy.ops.object.select_all(action="DESELECT")
    for o in groups[part]:
        o.select_set(True)
    bpy.context.view_layer.objects.active = groups[part][0]
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(GLB_DIR, f"{VKEY}_{part}.glb"),
        use_selection=True, export_texcoords=False,
        export_normals=True, export_colors=True,
        export_yup=True, export_apply=False)

all_bounds = {}
if os.path.exists(BOUNDS_PATH):
    all_bounds = json.load(open(BOUNDS_PATH))
all_bounds[VKEY] = entry
with open(BOUNDS_PATH, "w") as f:
    json.dump(all_bounds, f, indent=2, sort_keys=True)
print("DONE", VKEY, "tris", entry["tris"],
      {p: entry["parts"][p]["tris"] for p in PARTS},
      "bounds_rbx", entry["bounds_rbx"], flush=True)
