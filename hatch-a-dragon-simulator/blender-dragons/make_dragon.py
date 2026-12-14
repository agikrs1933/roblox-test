"""Naga Hatch A Dragon 0.0.17: dibangun ulang mendekati render desain
pengguna (references/naga.webp): badan tegak chibi, kepala lebar besar,
tanduk besar melengkung berusuk, alis raksasa miring garang, mata
menyipit hitam tebal, moncong lebar + taring jelas, sayap kelelawar
berlekuk lebar, sisik perut, cakar, ciri khas tiap map, warna pekat.

argv: map_id out_name [render]
Depan model = -Y (sama seperti versi lama agar orientasi in-game tetap).
Export GLB: warna material di-bake ke COLOR_0 (linear) dan
baseColorFactor diputihkan -> tidak ada perkalian warna ganda.
Geometri hemat: sphere 20x14, bagian kecil 12x8, tube 10x12.
"""
import bpy, math, sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
map_id = int(argv[0]); out = argv[1]
do_render = len(argv) > 2 and argv[2] == "render"
bpy.ops.wm.read_factory_settings(use_empty=True)

PALETTES = {
    1: ((0.15, 0.60, 0.18), (0.70, 0.87, 0.42), (0.08, 0.42, 0.14),
        (0.55, 0.36, 0.20), (1.0, 0.45, 0.65)),
    2: ((0.42, 0.72, 0.95), (0.85, 0.95, 1.0), (0.30, 0.60, 0.95),
        (0.72, 0.84, 0.96), (0.65, 0.90, 1.0)),
    3: ((0.90, 0.30, 0.07), (1.0, 0.52, 0.12), (0.62, 0.14, 0.05),
        (0.13, 0.09, 0.09), (1.0, 0.62, 0.10)),
    4: ((0.04, 0.53, 0.69), (0.52, 0.84, 0.90), (0.03, 0.40, 0.62),
        (0.08, 0.42, 0.58), (1.0, 0.62, 0.55)),
    5: ((0.97, 0.78, 0.42), (1.0, 0.92, 0.72), (0.95, 0.68, 0.32),
        (0.94, 0.68, 0.18), (1.0, 0.85, 0.35)),
    6: ((0.30, 0.11, 0.60), (0.44, 0.19, 0.74), (0.20, 0.07, 0.46),
        (0.20, 0.07, 0.42), (1.0, 0.88, 0.50)),
}
body_c, belly_c, wing_c, horn_c, accent_c = PALETTES[map_id]


def srgb_to_lin(c):
    return tuple(x ** 2.2 for x in c)


def mat(name, color, emit=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    lin = srgb_to_lin(color)
    b.inputs["Base Color"].default_value = (*lin, 1)
    b.inputs["Roughness"].default_value = 0.38
    if emit:
        b.inputs["Emission Color"].default_value = (*lin, 1)
        b.inputs["Emission Strength"].default_value = emit
    m["srgb"] = color
    return m


def shade(color, f):
    return tuple(min(1.0, c * f) for c in color)


BODY = mat("body", body_c)
DARKER = mat("darker", shade(body_c, 0.72))
LIGHT = mat("light", tuple(c + (1 - c) * 0.30 for c in body_c))
BELLY = mat("belly", belly_c)
WING = mat("wing", wing_c)
HORN = mat("horn", horn_c)
ACCENT = mat("accent", accent_c, 0.55)
CREAM = mat("cream", (1.0, 0.97, 0.90))
DARK = mat("dark", (0.05, 0.05, 0.10))
WHITE = mat("white", (1.0, 1.0, 1.0))


def finish(o, material):
    bpy.ops.object.shade_smooth()
    o.data.materials.append(material)
    return o


def sphere(loc, scale, material, rot=(0, 0, 0), detail=1):
    seg, rings = (20, 14) if detail else (12, 8)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings,
                                         location=loc, rotation=rot)
    o = bpy.context.object; o.scale = scale
    return finish(o, material)


def cone(loc, radius, depth, material, rot=(0, 0, 0), verts=14):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius,
                                    radius2=0.02, depth=depth,
                                    location=loc, rotation=rot)
    return finish(bpy.context.object, material)


def torus(loc, major, minor, material, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_segments=28, minor_segments=8,
                                     major_radius=major, minor_radius=minor,
                                     location=loc, rotation=rot)
    return finish(bpy.context.object, material)


def tube(points, r0, r1, material, ribbed=False, sides=12):
    pts = [Vector(p) for p in points]
    curve = []
    ext = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
    for i in range(len(pts) - 1):
        for j in range(5):
            t = j / 5
            p = 0.5 * ((2 * ext[i + 1]) + (-ext[i] + ext[i + 2]) * t
                       + (2 * ext[i] - 5 * ext[i + 1] + 4 * ext[i + 2]
                          - ext[i + 3]) * t * t
                       + (-ext[i] + 3 * ext[i + 1] - 3 * ext[i + 2]
                          + ext[i + 3]) * t ** 3)
            curve.append(p)
    curve.append(pts[-1])
    verts, faces = [], []
    n = len(curve)
    for i, p in enumerate(curve):
        t = i / (n - 1)
        tangent = (curve[min(i + 1, n - 1)] - curve[max(i - 1, 0)])
        tangent.normalize()
        side = tangent.cross(Vector((0, 1, 0)))
        if side.length < 0.01:
            side = Vector((1, 0, 0))
        side.normalize()
        up = side.cross(tangent)
        r = r0 + (r1 - r0) * t
        if ribbed:
            r *= 1 + 0.13 * math.sin(t * math.pi * 9)
        for k in range(sides):
            a = k / sides * math.pi * 2
            verts.append(tuple(p + (side * math.cos(a)
                                    + up * math.sin(a)) * r))
    for i in range(n - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides
            faces.append((a, b, b + sides, a + sides))
    tip = len(verts); verts.append(tuple(curve[-1]))
    for k in range(sides):
        a = (n - 1) * sides + k
        faces.append((a, (n - 1) * sides + (k + 1) % sides, tip))
    mesh = bpy.data.meshes.new("tube")
    mesh.from_pydata(verts, [], faces); mesh.update()
    o = bpy.data.objects.new("tube", mesh)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    return finish(o, material)


def prism(outline, y0, y1, material):
    cx = sum(p[0] for p in outline) / len(outline)
    cz = sum(p[1] for p in outline) / len(outline)
    verts = [(x, y0, z) for x, z in outline] + [(cx, y0, cz)]
    verts += [(x, y1, z) for x, z in outline] + [(cx, y1, cz)]
    m = len(outline); faces = []
    for i in range(m):
        j = (i + 1) % m
        faces.append((m, j, i))
        faces.append((2 * m + 1, m + 1 + i, m + 1 + j))
        faces.append((i, j, m + 1 + j, m + 1 + i))
    mesh = bpy.data.meshes.new("prism")
    mesh.from_pydata(verts, [], faces); mesh.update()
    o = bpy.data.objects.new("prism", mesh)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    o.data.materials.append(material)
    return o


sphere((0, 0.05, 0.92), (0.80, 0.66, 0.92), BODY)
sphere((0, -0.40, 0.82), (0.54, 0.34, 0.74), BELLY)
for i in range(3):
    sphere((0, -0.68, 0.48 + i * 0.36), (0.42 - i * 0.04, 0.13, 0.17),
           CREAM if map_id != 3 else ACCENT, detail=0)
sphere((0, 0, 1.62), (0.72, 0.60, 0.45), BODY)

sphere((0, -0.02, 2.18), (1.04, 0.84, 0.80), BODY)
sphere((0, -0.30, 1.80), (0.84, 0.62, 0.48), BODY)
sphere((0, -0.66, 1.86), (0.68, 0.32, 0.38), LIGHT)
sphere((0, -0.62, 1.58), (0.50, 0.34, 0.26), LIGHT)
for side in (-1, 1):
    sphere((0.22 * side, -0.94, 2.02), (0.07, 0.06, 0.07), DARK, detail=0)
    sphere((0.44 * side, -0.72, 2.52), (0.46, 0.22, 0.24), DARKER,
           rot=(0, -0.50 * side, 0))
    sphere((0.48 * side, -0.80, 2.32), (0.32, 0.09, 0.085), DARK,
           rot=(0, -0.38 * side, 0), detail=0)
    cone((0.36 * side, -0.92, 1.52), 0.11, 0.46, CREAM,
         (math.pi, 0, 0.10 * side))
    cone((0.13 * side, -0.98, 1.56), 0.06, 0.24, CREAM,
         (math.pi, 0, 0), verts=10)
torus((0, -0.82, 1.70), 0.34, 0.04, DARK, (math.radians(90), 0, 0))

for side in (-1, 1):
    tube([(0.56 * side, 0.10, 2.60), (0.82 * side, 0.16, 3.30),
          (0.90 * side, 0.26, 3.85), (0.80 * side, 0.38, 4.28)],
         0.31, 0.03, HORN, ribbed=True)
    prism([(0.92 * side, 2.42), (1.42 * side, 2.30), (1.18 * side, 2.05),
           (1.38 * side, 1.82), (0.95 * side, 1.78)], 0.02, 0.20, LIGHT)
    prism([(0.50 * side, 2.00), (1.55 * side, 2.28), (2.18 * side, 2.02),
           (1.82 * side, 1.42), (2.02 * side, 0.98), (1.48 * side, 1.02),
           (1.58 * side, 0.50), (1.02 * side, 0.72), (0.92 * side, 0.30),
           (0.52 * side, 0.85)], 0.48, 0.66, WING)
    tube([(0.52 * side, 0.52, 1.98), (1.30 * side, 0.52, 2.20),
          (2.14 * side, 0.52, 2.02)], 0.13, 0.06, DARKER)
    tube([(1.30 * side, 0.54, 2.16), (1.70 * side, 0.54, 1.55),
          (1.98 * side, 0.54, 1.02)], 0.07, 0.04, DARKER, sides=8)
    tube([(1.05 * side, 0.54, 2.05), (1.30 * side, 0.54, 1.30),
          (1.54 * side, 0.54, 0.55)], 0.07, 0.04, DARKER, sides=8)
    sphere((0.84 * side, -0.28, 1.02), (0.30, 0.30, 0.46), BODY,
           rot=(0, 0.25 * side, 0))
    sphere((0.80 * side, -0.48, 0.62), (0.27, 0.27, 0.24), BODY, detail=0)
    for dx in (-0.15, 0, 0.15):
        cone((0.80 * side + dx, -0.72, 0.52), 0.055, 0.22, CREAM,
             (math.radians(115), 0, 0), verts=8)
    sphere((0.50 * side, -0.10, 0.42), (0.40, 0.42, 0.44), BODY)
    sphere((0.52 * side, -0.42, 0.20), (0.42, 0.54, 0.24), BODY)
    for dx in (-0.22, 0, 0.22):
        cone((0.52 * side + dx, -0.92, 0.14), 0.085, 0.34, CREAM,
             (math.radians(102), 0, 0), verts=10)

for i, (z, y, s) in enumerate([(2.92, 0.18, 0.30), (2.55, 0.55, 0.26),
                               (2.05, 0.72, 0.24), (1.50, 0.74, 0.22),
                               (1.00, 0.72, 0.20)]):
    cone((0, y, z), s * 0.75, s * 2.1, DARKER, (math.radians(24), 0, 0))
tube([(0, 0.55, 0.55), (0.75, 0.85, 0.42), (1.35, 0.75, 0.55),
      (1.62, 0.45, 0.95)], 0.30, 0.10, BODY)
cone((1.66, 0.40, 1.12), 0.20, 0.55, DARKER, (math.radians(-35), 0, 0))

if map_id == 1:
    tube([(0, -0.05, 2.88), (0.05, -0.08, 3.18), (0.16, -0.10, 3.38)],
         0.07, 0.05, mat("stem", (0.20, 0.65, 0.25)), sides=8)
    sphere((0.18, -0.10, 3.52), (0.20, 0.20, 0.26), ACCENT, detail=0)
    for side in (-1, 1):
        sphere((0.34 * side, -0.12, 3.06), (0.40, 0.10, 0.20),
               mat("leaf", (0.30, 0.85, 0.35), 0.15),
               rot=(0, -0.55 * side, 0), detail=0)
        for k in range(3):
            torus(((0.70 + k * 0.10) * side, 0.14 + k * 0.05,
                   3.02 + k * 0.34), 0.30 - k * 0.05, 0.045,
                  mat("vine", (0.22, 0.70, 0.28)), (0.25, 0.35 * side, 0))
    for i in range(6):
        ang = math.radians(-70 + i * 28)
        sphere((math.sin(ang) * 0.72, -0.52 - math.cos(ang) * 0.18,
                1.48 - abs(i - 2.5) * 0.05), (0.15, 0.12, 0.15),
               ACCENT if i % 2 else mat("leaf2", (0.30, 0.85, 0.35)),
               detail=0)
elif map_id == 2:
    ice = mat("ice", (0.62, 0.88, 1.0), 0.65)
    for dx, h, tilt in [(-0.52, 0.85, 0.35), (-0.26, 1.25, 0.16),
                        (0, 1.55, 0), (0.26, 1.25, -0.16),
                        (0.52, 0.85, -0.35)]:
        cone((dx, 0.02, 2.95 + h / 2 - abs(dx) * 0.25), 0.21, h, ice,
             (0, tilt, 0), verts=6)
    for side in (-1, 1):
        sphere((0.92 * side, -0.45, 2.05), (0.17, 0.10, 0.17), ice,
               detail=0)
elif map_id == 3:
    flame = mat("flame", (1.0, 0.42, 0.08), 1.5)
    flame2 = mat("flame2", (1.0, 0.75, 0.15), 1.8)
    for dx, h, tilt in [(-0.34, 0.95, 0.30), (0, 1.45, 0),
                        (0.34, 0.95, -0.30)]:
        cone((dx, 0.05, 3.05 + h / 2), 0.27, h, flame,
             (math.radians(-8), tilt, 0), verts=10)
    cone((0, -0.02, 3.35), 0.18, 0.95, flame2,
         (math.radians(-8), 0, 0), verts=10)
    for side in (-1, 1):
        sphere((0.78 * side, -0.30, 1.38), (0.16, 0.13, 0.16), ACCENT,
               detail=0)
elif map_id == 4:
    wave = mat("wave", (0.35, 0.82, 1.0), 0.45)
    tube([(-0.30, 0.0, 2.85), (-0.05, -0.05, 3.45), (0.42, -0.08, 3.62),
          (0.62, -0.10, 3.30)], 0.30, 0.13, wave)
    sphere((0.60, -0.12, 3.24), (0.24, 0.20, 0.24), WHITE, detail=0)
    sphere((-0.86, -0.42, 2.42), (0.24, 0.12, 0.28),
           mat("shell", (1.0, 0.88, 0.75)), detail=0)
    for dx in (0.78, 0.95):
        sphere((dx, -0.35, 2.30 + (dx - 0.78) * 0.8), (0.13, 0.11, 0.18),
               ACCENT, detail=0)
elif map_id == 5:
    torus((0, 0.05, 3.72), 0.58, 0.085, ACCENT)
    for dx, dz, s in [(-0.42, 2.98, 0.34), (0, 3.14, 0.42),
                      (0.42, 2.98, 0.34), (-0.20, 3.28, 0.32),
                      (0.22, 3.28, 0.32)]:
        sphere((dx, -0.05, dz), (s, s * 0.85, s * 0.8), WHITE, detail=0)
    for i in range(9):
        ang = math.radians(-95 + i * 24)
        sphere((math.sin(ang) * 0.80, -0.30 - math.cos(ang) * 0.38,
                1.42), (0.30, 0.28, 0.28), WHITE, detail=0)
elif map_id == 6:
    star = mat("star", (1.0, 0.90, 0.50), 1.6)
    for (x, y, z, s) in [(-0.85, -0.55, 2.55, 0.20), (0.88, -0.50, 2.30, 0.16),
                         (-0.55, -0.78, 0.95, 0.15), (0.62, -0.72, 0.55, 0.18),
                         (0.30, -0.85, 1.25, 0.12)]:
        cone((x, y, z), s, s * 2.6, star, (math.radians(-90), 0, 0),
             verts=4)
        cone((x, y, z), s, s * 2.6, star,
             (math.radians(-90), 0, math.radians(90)), verts=4)
    torus((0, -0.72, 0.82), 0.34, 0.09,
          mat("swirl", (0.85, 0.45, 1.0), 0.8), (math.radians(90), 0, 0))
    torus((0, -0.74, 0.82), 0.18, 0.07, star, (math.radians(90), 0, 0))

if do_render:
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
    bpy.context.object.data.materials.append(mat("ground", (0.82, 0.90, 0.85)))
    bpy.ops.object.camera_add(location=(3.4, -8.2, 3.2))
    cam = bpy.context.object
    cam.rotation_euler = (Vector((0, 0, 2.0)) - cam.location) \
        .to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    bpy.ops.object.light_add(type="SUN", location=(5, -4, 9))
    bpy.context.object.data.energy = 3.2
    bpy.ops.object.light_add(type="SUN", location=(-6, -3, 5))
    bpy.context.object.data.energy = 1.2
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 800; scene.render.resolution_y = 800
    scene.world = bpy.data.worlds.new("W"); scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = \
        (0.90, 0.94, 1, 1)
    scene.render.filepath = out + ".png"
    bpy.ops.render.render(write_still=True)
    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT") or o.name.startswith("Plane"):
            bpy.data.objects.remove(o, do_unlink=True)

for o in bpy.data.objects:
    if o.type != "MESH" or not o.data.materials:
        continue
    m = o.data.materials[0]
    lin = srgb_to_lin(m["srgb"]) if "srgb" in m else (1, 1, 1)
    attr = o.data.color_attributes.new(name="Color", type="FLOAT_COLOR",
                                       domain="CORNER")
    for item in attr.data:
        item.color = (*lin, 1.0)
    o.data.color_attributes.active_color = attr
for m in bpy.data.materials:
    if m.use_nodes and "Principled BSDF" in m.node_tree.nodes:
        m.node_tree.nodes["Principled BSDF"].inputs["Base Color"] \
            .default_value = (1, 1, 1, 1)

bpy.ops.wm.save_as_mainfile(filepath=out + ".blend")
bpy.ops.export_scene.gltf(filepath=out + ".glb", export_texcoords=False)
print("DONE", out)
