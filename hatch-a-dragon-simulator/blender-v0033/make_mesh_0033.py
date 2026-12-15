"""Mesh 0.0.33 Hatch A Dragon Simulator (target render-target-rebuild).

Naga chibi CHUNKY: kepala besar bulat, mata besar berkilau, pipi pink,
tanduk emas kecil, sayap LEBAR berlapis di mesh, badan gemuk, kaki pendek.
6 varian map: 1 daun, 2 es, 3 api, 4 laut, 5 langit, 6 galaksi (paling
besar/garang + mahkota emas + sayap galaxy berbintang). Map makin tinggi
sayap/tanduk makin besar & alis makin garang (rarity di server = skala).
Minion ORISINAL: makhluk tunas/blob chunky mata besar alis garang, daun di
kepala, badan bulat, kaki pendek -- BUKAN karakter film (tanpa kuning/
overall/kacamata). minion_elite = varian ungu + ikat kepala emas + kristal.
Vertex color, ringan (<8k tri/model). Depan = -Y Blender (konvensi lama:
upload membalik Z, wajah jadi +Z di Roblox; JANGAN diubah).
argv: <dragon1..6|minion|minion_elite> <out_prefix> [render]
"""
import bpy, math, sys, json
from mathutils import Vector
argv = sys.argv[sys.argv.index("--") + 1:]
kind = argv[0]; out = argv[1]
mode = argv[2] if len(argv) > 2 else ""
bpy.ops.wm.read_factory_settings(use_empty=True)

def lin(c): return tuple(x ** 2.2 for x in c)
def mat(name, color, emit=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*lin(color), 1)
    b.inputs["Roughness"].default_value = 0.30
    if emit:
        b.inputs["Emission Color"].default_value = (*lin(color), 1)
        b.inputs["Emission Strength"].default_value = emit
    m["srgb"] = color
    return m
def shade(c, f): return tuple(min(1.0, x * f) for x in c)
def lighten(c, f): return tuple(x + (1 - x) * f for x in c)

CREAM = mat("cream", (1.0, 0.96, 0.86)); DARK = mat("dark", (0.10, 0.09, 0.18))
EYE = mat("eye", (0.12, 0.10, 0.26), 0.35); WHITE = mat("white", (1, 1, 1))
CHEEK = mat("cheek", (1.0, 0.60, 0.70), 0.35)
GOLD = mat("gold", (1.0, 0.78, 0.22), 0.45)
GOLD_D = mat("gold_d", (0.92, 0.62, 0.12), 0.3)

def finish(o, material):
    bpy.ops.object.shade_smooth(); o.data.materials.append(material); return o
def sphere(loc, scale, material, rot=(0, 0, 0), detail=1):
    seg, rings = (12, 9) if detail else (10, 7)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings,
                                         location=loc, rotation=rot)
    o = bpy.context.object; o.scale = scale; return finish(o, material)
def cone(loc, radius, depth, material, rot=(0, 0, 0), verts=8):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius,
        radius2=0.015, depth=depth, location=loc, rotation=rot)
    return finish(bpy.context.object, material)
def torus(loc, major, minor, material, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_segments=20, minor_segments=6,
        major_radius=major, minor_radius=minor, location=loc, rotation=rot)
    return finish(bpy.context.object, material)
def tube(points, r0, r1, material, ribbed=False, sides=8):
    pts = [Vector(p) for p in points]; curve = []
    ext = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
    for i in range(len(pts) - 1):
        for j in range(5):
            t = j / 5
            curve.append(0.5 * ((2 * ext[i + 1]) + (-ext[i] + ext[i + 2]) * t
                + (2 * ext[i] - 5 * ext[i + 1] + 4 * ext[i + 2] - ext[i + 3]) * t * t
                + (-ext[i] + 3 * ext[i + 1] - 3 * ext[i + 2] + ext[i + 3]) * t ** 3))
    curve.append(pts[-1]); verts, faces = [], []; n = len(curve)
    for i, p in enumerate(curve):
        t = i / (n - 1)
        tangent = curve[min(i + 1, n - 1)] - curve[max(i - 1, 0)]; tangent.normalize()
        side = tangent.cross(Vector((0, 0, 1)))
        if side.length < 0.01: side = Vector((1, 0, 0))
        side.normalize(); up = side.cross(tangent)
        r = r0 + (r1 - r0) * t
        if ribbed: r *= 1 + 0.10 * math.sin(t * math.pi * 8)
        for k in range(sides):
            a = k / sides * math.pi * 2
            verts.append(tuple(p + (side * math.cos(a) + up * math.sin(a)) * r))
    for i in range(n - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides
            faces.append((a, b, b + sides, a + sides))
    tip = len(verts); verts.append(tuple(curve[-1]))
    for k in range(sides):
        a = (n - 1) * sides + k; faces.append((a, (n - 1) * sides + (k + 1) % sides, tip))
    mesh = bpy.data.meshes.new("tube"); mesh.from_pydata(verts, [], faces)
    mesh.update(); o = bpy.data.objects.new("tube", mesh)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    return finish(o, material)
def prism(outline, y0, y1, material):
    """Outline (x,z) diekstrusi sepanjang Y (tebal depan-belakang)."""
    cx = sum(p[0] for p in outline) / len(outline)
    cz = sum(p[1] for p in outline) / len(outline)
    verts = [(x, y0, z) for x, z in outline] + [(cx, y0, cz)]
    verts += [(x, y1, z) for x, z in outline] + [(cx, y1, cz)]
    m = len(outline); faces = []
    for i in range(m):
        j = (i + 1) % m
        faces.append((m, j, i)); faces.append((2 * m + 1, m + 1 + i, m + 1 + j))
        faces.append((i, j, m + 1 + j, m + 1 + i))
    mesh = bpy.data.meshes.new("prism"); mesh.from_pydata(verts, [], faces)
    mesh.update(); o = bpy.data.objects.new("prism", mesh)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    o.data.materials.append(material); return o

def big_eye(side, x, y, z, s=1.0, brow_mat=None, brow_tilt=0.35):
    """Mata besar berkilau: putih, pupil besar, 2 kilau, alis."""
    sphere((x * side, y, z), (0.30 * s, 0.15 * s, 0.37 * s), WHITE)
    sphere((x * side, y - 0.13 * s, z - 0.02 * s), (0.185 * s, 0.09 * s, 0.26 * s), EYE)
    sphere(((x - 0.07) * side, y - 0.20 * s, z + 0.13 * s), (0.075 * s, 0.035 * s, 0.10 * s), WHITE, detail=0)
    sphere(((x + 0.08) * side, y - 0.20 * s, z - 0.12 * s), (0.04 * s, 0.03 * s, 0.05 * s), WHITE, detail=0)
    if brow_mat is not None:
        sphere(((x + 0.02) * side, y + 0.02 * s, z + 0.42 * s),
               (0.34 * s, 0.13 * s, 0.10 * s), brow_mat,
               rot=(0, -brow_tilt * side, 0), detail=0)

# ================= NAGA =================
# body, belly, wing_outer, wing_inner, accent
PALETTES = {
    1: ((0.34, 0.80, 0.36), (0.94, 0.97, 0.70), (0.18, 0.62, 0.28), (0.55, 0.90, 0.50), (1.0, 0.55, 0.72)),
    2: ((0.55, 0.83, 1.0), (0.95, 0.98, 1.0), (0.38, 0.68, 1.0), (0.78, 0.92, 1.0), (0.70, 0.92, 1.0)),
    3: ((0.97, 0.44, 0.17), (1.0, 0.74, 0.36), (0.80, 0.24, 0.11), (1.0, 0.62, 0.22), (1.0, 0.70, 0.18)),
    4: ((0.14, 0.68, 0.85), (0.74, 0.94, 0.96), (0.07, 0.52, 0.78), (0.40, 0.85, 0.92), (1.0, 0.68, 0.60)),
    5: ((1.0, 0.85, 0.50), (1.0, 0.96, 0.80), (0.98, 0.74, 0.38), (1.0, 0.92, 0.72), (1.0, 0.88, 0.42)),
    6: ((0.24, 0.20, 0.62), (0.98, 0.82, 0.45), (0.13, 0.12, 0.45), (0.38, 0.26, 0.78), (1.0, 0.90, 0.55)),
}

def build_dragon(map_id):
    body_c, belly_c, wing_c, wing_in_c, accent_c = PALETTES[map_id]
    BODY = mat("body", body_c); DARKER = mat("darker", shade(body_c, 0.70))
    LIGHT = mat("light", lighten(body_c, 0.38))
    BELLY = mat("belly", belly_c)
    WING = mat("wing", wing_c, 0.25 if map_id == 6 else 0.0)
    WING_IN = mat("wing_in", wing_in_c, 0.35 if map_id == 6 else 0.08)
    ACCENT = mat("accent", accent_c, 0.7)
    grow = 1.0 + (map_id - 1) * 0.045          # map tinggi = lebih besar
    wing_span = 1.78 + (map_id - 1) * 0.10   # sayap LEBAR, map6 terlebar
    brow_tilt = 0.22 + map_id * 0.045          # makin garang

    # ---- Sayap lebar berlapis (di belakang badan, y>0) ----
    for side in (-1, 1):
        w = wing_span
        outline = [(0.34 * side, 1.55), (0.95 * side, 2.30), (w * side, 2.95),
                   ((w - 0.12) * side, 2.05), ((w - 0.55) * side, 2.18),
                   ((w - 0.72) * side, 1.55), ((w - 1.05) * side, 1.72),
                   (0.85 * side, 1.15), (0.40 * side, 1.05)]
        prism(outline, 0.42, 0.56, WING)
        inner = [(x * 0.86, z - 0.16) for x, z in outline[1:]]
        prism([(0.42 * side, 1.42)] + inner, 0.30, 0.40, WING_IN)
        # tulang sayap + cakar emas di ujung atas
        tube([(0.38 * side, 0.48, 1.45), (0.95 * side, 0.48, 2.28),
              ((w - 0.05) * side, 0.48, 2.90)], 0.11, 0.05, DARKER, sides=8)
        cone(((w + 0.02) * side, 0.48, 3.02), 0.07, 0.30, GOLD,
             (0, -0.5 * side, 0), verts=8)
        if map_id == 6:  # bintang galaxy di membran sayap
            star = mat("star", (1.0, 0.92, 0.60), 1.6)
            for (fx, fz, s) in [(0.55, 2.45, 0.10), (0.78, 2.10, 0.13),
                                (0.62, 1.75, 0.08), (0.88, 2.55, 0.09),
                                (0.45, 2.05, 0.07)]:
                cx = w * fx * side
                prism([(cx, fz + s * 1.6), (cx + s * side, fz),
                       (cx, fz - s * 1.6), (cx - s * side, fz)], 0.30, 0.37, star)

    # ---- Badan CHUNKY gemuk + perut beruas ----
    sphere((0, 0.28, 0.82), (0.72, 0.64, 0.68), BODY)
    sphere((0, -0.10, 0.70), (0.50, 0.36, 0.52), BELLY)
    for i in range(3):
        sphere((0, -0.34, 0.46 + i * 0.32), (0.34, 0.10, 0.12), CREAM, detail=0)
    for side in (-1, 1):
        # kaki pendek gemuk + cakar
        sphere((0.50 * side, 0.02, 0.24), (0.34, 0.44, 0.26), BODY)
        sphere((0.52 * side, -0.30, 0.16), (0.30, 0.28, 0.18), LIGHT, detail=0)
        for dx in (-0.16, 0.0, 0.16):
            cone((0.52 * side + dx, -0.56, 0.13), 0.06, 0.24, CREAM,
                 (math.radians(100), 0, 0), verts=8)
        # lengan chunky + tangan
        tube([(0.58 * side, -0.02, 1.02), (0.88 * side, -0.26, 0.74),
              (0.94 * side, -0.40, 0.50)], 0.19, 0.13, BODY, sides=8)
        sphere((0.94 * side, -0.42, 0.46), (0.17, 0.17, 0.16), LIGHT, detail=0)
    # duri punggung membulat (emas untuk map 6)
    spike = GOLD if map_id == 6 else DARKER
    for (y, z, s) in [(-0.02, 1.50, 0.22), (0.38, 1.44, 0.24), (0.74, 1.28, 0.20)]:
        cone((0, y, z), s * 0.8, s * 1.9, spike, (math.radians(24), 0, 0), verts=10)
    # ---- Ekor melengkung + ujung spade/bintang ----
    tube([(0, 0.86, 0.74), (0.34, 1.34, 0.62), (0.70, 1.58, 0.96),
          (0.80, 1.64, 1.40)], 0.27, 0.09, BODY)
    prism([(0.80, 1.90), (1.14, 1.50), (0.82, 1.26), (0.50, 1.50)], 1.56, 1.72, ACCENT)

    # ---- Kepala BESAR bulat chunky ----
    sphere((0, -0.64, 1.86), (0.98, 0.88, 0.90), BODY)
    sphere((0, -0.72, 2.28), (0.82, 0.74, 0.54), LIGHT)
    sphere((0, -1.40, 1.58), (0.50, 0.38, 0.36), LIGHT)      # moncong
    sphere((0, -1.70, 1.72), (0.15, 0.11, 0.12), ACCENT, detail=0)  # hidung
    sphere((0, -1.66, 1.36), (0.19, 0.09, 0.07), DARK, detail=0)    # mulut
    for side in (-1, 1):
        sphere((0.10 * side, -1.80, 1.76), (0.045, 0.04, 0.045), DARK, detail=0)
        cone((0.28 * side, -1.58, 1.30), 0.07, 0.32, CREAM,
             (math.pi, 0, 0.06 * side), verts=10)             # taring
        sphere((0.72 * side, -1.24, 1.58), (0.28, 0.14, 0.21), CHEEK, detail=0)
        big_eye(side, 0.45, -1.36, 2.06, 1.05, DARKER, brow_tilt)
        # tanduk EMAS kecil melengkung
        hs = 0.85 + map_id * 0.06
        tube([(0.54 * side, -0.56, 2.58), (0.80 * side, -0.22, 2.58 + 0.34 * hs),
              (0.86 * side, 0.20, 2.62 + 0.40 * hs), (0.74 * side, 0.56, 2.56 + 0.30 * hs)],
             0.16, 0.03, GOLD, ribbed=True, sides=8)
        # sirip telinga
        prism([(0.86 * side, 2.26), (1.36 * side, 2.44), (1.16 * side, 2.00),
               (1.38 * side, 1.72), (0.88 * side, 1.68)], -0.54, -0.40, WING_IN)
    for dx in (-0.30, 0, 0.30):  # jambul dahi
        cone((dx, -0.64, 2.76 - abs(dx) * 0.35), 0.11, 0.36, DARKER,
             (math.radians(16), 0, -dx), verts=10)

    # ---- Ciri khas map ----
    if map_id == 1:  # daun + bunga
        tube([(0, -0.64, 2.82), (0.05, -0.66, 3.14), (0.16, -0.68, 3.30)],
             0.055, 0.035, mat("stem", (0.22, 0.68, 0.28)), sides=8)
        for a in range(5):
            ang = a / 5 * math.pi * 2
            sphere((0.18 + math.cos(ang) * 0.15, -0.72, 3.42 + math.sin(ang) * 0.15),
                   (0.11, 0.06, 0.11), ACCENT, detail=0)
        sphere((0.18, -0.76, 3.42), (0.09, 0.06, 0.09), GOLD, detail=0)
        for side in (-1, 1):
            sphere((0.38 * side, -0.66, 3.06), (0.42, 0.09, 0.19),
                   mat("leaf", (0.34, 0.90, 0.40), 0.25), rot=(0, -0.55 * side, 0), detail=0)
    elif map_id == 2:  # mahkota kristal es
        ice = mat("ice", (0.68, 0.92, 1.0), 0.9)
        for dx, h, tilt in [(-0.36, 0.66, 0.32), (0, 0.98, 0), (0.36, 0.66, -0.32)]:
            cone((dx, -0.56, 2.72 + h / 2), 0.16, h, ice, (0, tilt, 0), verts=6)
    elif map_id == 3:  # jambul api
        flame = mat("flame", (1.0, 0.44, 0.10), 1.6)
        flame2 = mat("flame2", (1.0, 0.82, 0.20), 1.9)
        for dx, h, tilt in [(-0.30, 0.54, 0.28), (0, 0.84, 0), (0.30, 0.54, -0.28)]:
            cone((dx, -0.56, 2.70 + h / 2), 0.16, h, flame,
                 (math.radians(-10), tilt, 0), verts=10)
        cone((0, -0.56, 3.04), 0.09, 0.52, flame2, (math.radians(-10), 0, 0), verts=10)
    elif map_id == 4:  # ombak + buih
        wave = mat("wave", (0.40, 0.86, 1.0), 0.55)
        tube([(-0.28, -0.60, 2.68), (0.04, -0.64, 3.20), (0.50, -0.66, 3.32),
              (0.68, -0.68, 3.00)], 0.23, 0.09, wave, sides=8)
        sphere((0.66, -0.68, 2.96), (0.20, 0.17, 0.20), WHITE, detail=0)
        for (x, z, s) in [(-0.62, 2.78, 0.12), (0.30, 3.30, 0.10)]:
            sphere((x, -0.70, z), (s, s, s), mat("bubble", (0.75, 0.95, 1.0), 0.6), detail=0)
    elif map_id == 5:  # halo + awan
        torus((0, -0.64, 3.44), 0.46, 0.075, GOLD)
        for dx, dz, s in [(-0.38, 2.84, 0.29), (0, 2.98, 0.35), (0.38, 2.84, 0.29)]:
            sphere((dx, -0.64, dz), (s, s * 0.85, s * 0.8), WHITE, detail=0)
    else:  # 6 galaksi: mahkota emas + bintang
        torus((0, -0.64, 2.86), 0.52, 0.10, GOLD, rot=(math.radians(8), 0, 0))
        for a in range(5):
            ang = a / 5 * math.pi * 2
            x, y = math.cos(ang) * 0.52, -0.64 + math.sin(ang) * 0.52
            cone((x, y, 3.12), 0.11, 0.42, GOLD, verts=8)
            sphere((x, y, 3.36), (0.07, 0.07, 0.07), ACCENT, detail=0)
        star = mat("star2", (1.0, 0.90, 0.50), 1.7)
        for (x, y, z, s) in [(-0.78, -1.10, 2.70, 0.15), (0.80, -1.00, 2.52, 0.12),
                             (-0.62, 0.02, 1.34, 0.12), (0.64, 0.58, 1.24, 0.14)]:
            cone((x, y, z), s, s * 2.6, star, (math.radians(-90), 0, 0), verts=4)
            cone((x, y, z), s, s * 2.6, star,
                 (math.radians(-90), 0, math.radians(90)), verts=4)

# ================= MINION TUNAS (orisinal) =================
def build_minion(elite=False):
    if elite:
        body_c, belly_c = (0.52, 0.38, 0.82), (0.88, 0.80, 1.0)
        leaf_c, foot_c = (0.30, 0.85, 0.55), (0.30, 0.20, 0.48)
    else:
        body_c, belly_c = (0.42, 0.82, 0.55), (0.95, 0.97, 0.78)
        leaf_c, foot_c = (0.22, 0.72, 0.32), (0.45, 0.32, 0.22)
    BODY = mat("body", body_c); DARKER = mat("darker", shade(body_c, 0.68))
    LIGHT = mat("light", lighten(body_c, 0.35))
    BELLY = mat("belly", belly_c); LEAF = mat("leaf", leaf_c, 0.2)
    FOOT = mat("foot", foot_c)
    s = 1.12 if elite else 1.0

    # badan blob bulat chunky (satu badan+kepala menyatu, tunas)
    sphere((0, 0, 1.05 * s), (0.95 * s, 0.82 * s, 1.02 * s), BODY)
    sphere((0, -0.18 * s, 1.55 * s), (0.78 * s, 0.66 * s, 0.55 * s), LIGHT)
    sphere((0, -0.52 * s, 0.72 * s), (0.58 * s, 0.34 * s, 0.62 * s), BELLY)
    # bintik tunas di badan
    for (x, y, z, r) in [(-0.72, -0.42, 1.30, 0.13), (0.78, -0.30, 0.95, 0.11),
                         (-0.60, -0.55, 0.62, 0.10)]:
        sphere((x * s, y * s, z * s), (r * s, r * 0.5 * s, r * s), DARKER, detail=0)
    for side in (-1, 1):
        # kaki pendek + sepatu akar coklat/ungu
        sphere((0.44 * side * s, -0.05 * s, 0.22 * s), (0.30 * s, 0.34 * s, 0.24 * s), BODY)
        sphere((0.46 * side * s, -0.34 * s, 0.14 * s), (0.32 * s, 0.36 * s, 0.17 * s), FOOT, detail=0)
        # lengan pendek mengepal garang
        tube([(0.82 * side * s, -0.05 * s, 1.10 * s), (1.14 * side * s, -0.22 * s, 0.82 * s),
              (1.18 * side * s, -0.34 * s, 0.58 * s)], 0.20 * s, 0.15 * s, BODY, sides=8)
        sphere((1.18 * side * s, -0.36 * s, 0.52 * s), (0.21 * s, 0.21 * s, 0.20 * s), LIGHT, detail=0)
        # pipi pink + mata besar alis GARANG
        sphere((0.66 * side * s, -0.68 * s, 1.18 * s), (0.24 * s, 0.12 * s, 0.18 * s), CHEEK, detail=0)
        big_eye(side, 0.38 * s, -0.72 * s, 1.52 * s, 1.12 * s, DARK, 0.55)
    # mulut geram + taring
    sphere((0, -0.78 * s, 0.98 * s), (0.34 * s, 0.14 * s, 0.20 * s), DARK, detail=0)
    for dx in (-0.20, -0.07, 0.07, 0.20):
        cone((dx * s, -0.86 * s, 1.06 * s), 0.05 * s, 0.18 * s, CREAM,
             (math.pi, 0, 0), verts=8)
    cone((0, -0.84 * s, 0.86 * s), 0.06 * s, 0.20 * s, CREAM, (0, 0, 0), verts=8)
    # hidung tunas mungil
    sphere((0, -0.84 * s, 1.28 * s), (0.11 * s, 0.09 * s, 0.10 * s), DARKER, detail=0)
    # ---- daun tunas di kepala ----
    tube([(0, 0, 2.02 * s), (0.04 * s, -0.02 * s, 2.34 * s),
          (0.12 * s, -0.04 * s, 2.52 * s)], 0.07 * s, 0.045 * s,
         mat("stem", (0.30, 0.62, 0.28)), sides=8)
    for side in (-1, 1):
        sphere((0.42 * side * s, -0.04 * s, 2.62 * s), (0.48 * s, 0.10 * s, 0.22 * s),
               LEAF, rot=(0, -0.60 * side, 0), detail=0)
        sphere((0.30 * side * s, 0.10 * s, 2.44 * s), (0.36 * s, 0.09 * s, 0.17 * s),
               mat("leaf2", lighten(leaf_c, 0.25), 0.2), rot=(0.5, -0.9 * side, 0), detail=0)
    sphere((0.14 * s, -0.04 * s, 2.78 * s), (0.16 * s, 0.09 * s, 0.30 * s),
           LEAF, rot=(0, -0.25, 0), detail=0)
    if elite:
        # ikat kepala emas + kristal dahi + daun lebih garang
        torus((0, 0, 1.90 * s), 0.72 * s, 0.11 * s, GOLD, rot=(math.radians(6), 0, 0))
        cone((0, -0.80 * s, 2.02 * s), 0.14 * s, 0.40 * s,
             mat("crystal", (0.55, 0.95, 1.0), 1.2), (math.radians(-18), 0, 0), verts=6)
        for side in (-1, 1):
            cone((0.88 * side * s, 0.05 * s, 1.92 * s), 0.13 * s, 0.48 * s,
                 GOLD_D, (0, -0.7 * side, 0), verts=8)

if kind.startswith("dragon"):
    build_dragon(int(kind[-1]))
elif kind == "minion":
    build_minion(False)
elif kind == "minion_elite":
    build_minion(True)
else:
    raise SystemExit(f"kind tidak dikenal: {kind}")

if mode == "render":
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
    bpy.context.object.data.materials.append(mat("ground", (0.84, 0.92, 0.86)))
    bpy.ops.object.camera_add(location=(4.6, -8.2, 3.4))
    cam = bpy.context.object
    cam.rotation_euler = (Vector((0, 0, 1.5)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    bpy.ops.object.light_add(type="SUN", location=(5, -4, 9))
    bpy.context.object.data.energy = 3.2
    bpy.ops.object.light_add(type="SUN", location=(-6, 4, 6))
    bpy.context.object.data.energy = 1.4
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"  # VM tanpa libEGL; Eevee abort
    scene.cycles.samples = 16
    scene.cycles.device = "CPU"
    scene.cycles.use_denoising = False
    scene.render.resolution_x = 800; scene.render.resolution_y = 800
    scene.world = bpy.data.worlds.new("W"); scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.92, 0.95, 1, 1)
    scene.render.filepath = out + ".png"
    bpy.ops.render.render(write_still=True)
    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT") or o.name.startswith("Plane"):
            bpy.data.objects.remove(o, do_unlink=True)

# vertex color dari material (pola v0023)
for o in bpy.data.objects:
    if o.type != "MESH" or not o.data.materials: continue
    m = o.data.materials[0]
    c = lin(m["srgb"]) if "srgb" in m else (1, 1, 1)
    attr = o.data.color_attributes.new(name="Color", type="FLOAT_COLOR", domain="CORNER")
    for item in attr.data: item.color = (*c, 1.0)
    o.data.color_attributes.active_color = attr
for m in bpy.data.materials:
    if m.use_nodes and "Principled BSDF" in m.node_tree.nodes:
        m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (1, 1, 1, 1)
mins = [1e9] * 3; maxs = [-1e9] * 3; tris = 0
for o in bpy.data.objects:
    if o.type != "MESH": continue
    tris += sum(len(p.vertices) - 2 for p in o.data.polygons)
    for c in o.bound_box:
        w = o.matrix_world @ Vector(c)
        for i in range(3):
            mins[i] = min(mins[i], w[i]); maxs[i] = max(maxs[i], w[i])
# Roblox bounds: x=Blender x, y=Blender z, z=Blender y
print("BOUNDS_RBX", json.dumps([round(maxs[0] - mins[0], 3),
      round(maxs[2] - mins[2], 3), round(maxs[1] - mins[1], 3)]), "TRIS", tris)
print("CENTER_BLENDER", json.dumps([round((maxs[i] + mins[i]) / 2, 3) for i in range(3)]))
print("MIN_BLENDER", json.dumps([round(v, 3) for v in mins]))
bpy.ops.wm.save_as_mainfile(filepath=out + ".blend")
bpy.ops.export_scene.gltf(filepath=out + ".glb", export_texcoords=False)
print("DONE", out)
