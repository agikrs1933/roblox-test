"""
Hatch A Dragon Simulator - patch 0.0.53
Original low-poly cute-fantasy prop: Crystal Egg Shrine (with dragon perch bar).
- Single joined mesh, flat shading, vertex colours, one material.
- Exports GLB, renders a gameplay-ish PNG from the same mesh, writes bounds.json.
Run: blender -b --factory-startup -P build_shrine053.py
"""
import bpy
import bmesh
import json
import math
import os
import random
from mathutils import Vector

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
NAME = "CrystalEggShrine053"
GLB_PATH = os.path.join(OUT_DIR, "crystal-egg-shrine-053.glb")
PNG_PATH = os.path.join(OUT_DIR, "render-crystal-egg-shrine-053-gameplay.png")
BLEND_PATH = os.path.join(OUT_DIR, "crystal-egg-shrine-053.blend")
BOUNDS_PATH = os.path.join(OUT_DIR, "bounds.json")

# ---------------------------------------------------------------- scene reset
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# ---------------------------------------------------------------- colour util
def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

def hexcol(h):
    h = h.lstrip("#")
    rgb = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(srgb_to_linear(c) for c in rgb) + (1.0,)

PAL = {
    "lavender": hexcol("#8f7fe0"),
    "lavender_dk": hexcol("#6f5cc4"),
    "cream": hexcol("#ffe0ae"),
    "pink_soft": hexcol("#ffb3d6"),
    "pink": hexcol("#ff8fbf"),
    "coral": hexcol("#ff9d8a"),
    "gold": hexcol("#ffc94d"),
    "gold_dk": hexcol("#f0a832"),
    "mint": hexcol("#6fdcae"),
    "egg": hexcol("#ffd9ec"),
    "cyan": hexcol("#7fe3f0"),
    "purple": hexcol("#b388ff"),
    "violet": hexcol("#8a5cf6"),
    "leaf": hexcol("#5fce7e"),
    "leaf_dk": hexcol("#3da85e"),
    "wood": hexcol("#b07a4f"),
    "white": hexcol("#ffffff"),
}

# One shared material driven purely by vertex colours.
mat = bpy.data.materials.new("VertexColorFlat")
mat.use_nodes = True
nt = mat.node_tree
bsdf = nt.nodes["Principled BSDF"]
vcol = nt.nodes.new("ShaderNodeVertexColor")
vcol.layer_name = "Col"
nt.links.new(vcol.outputs["Color"], bsdf.inputs["Base Color"])
if "Emission Color" in bsdf.inputs:
    nt.links.new(vcol.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 0.05
bsdf.inputs["Roughness"].default_value = 0.55
bsdf.inputs["Metallic"].default_value = 0.0

prop_objects = []

def colorize(obj, color, face_color_fn=None):
    """Flat shading + CORNER-domain vertex colours (crisp per-face facets)."""
    mesh = obj.data
    for poly in mesh.polygons:
        poly.use_smooth = False
    if mesh.color_attributes.get("Col"):
        mesh.color_attributes.remove(mesh.color_attributes["Col"])
    attr = mesh.color_attributes.new(name="Col", type="FLOAT_COLOR", domain="CORNER")
    for poly in mesh.polygons:
        c = face_color_fn(poly) if face_color_fn else color
        for li in poly.loop_indices:
            attr.data[li].color = c
    mesh.materials.clear()
    mesh.materials.append(mat)
    return obj

def finish(obj, color, face_color_fn=None):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    obj.select_set(False)
    colorize(obj, color, face_color_fn)
    prop_objects.append(obj)
    return obj

def add_cylinder(name, radius, depth, loc, color, vertices=10, rot=(0, 0, 0), scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth,
                                        location=loc, rotation=rot)
    o = bpy.context.active_object; o.name = name; o.scale = scale
    return finish(o, color)

def add_cone(name, r1, r2, depth, loc, color, vertices=6, rot=(0, 0, 0), scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=r1, radius2=r2, depth=depth,
                                    location=loc, rotation=rot)
    o = bpy.context.active_object; o.name = name; o.scale = scale
    return finish(o, color)

def add_box(name, size, loc, color, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    o = bpy.context.active_object; o.name = name
    o.dimensions = size
    return finish(o, color)

def add_torus(name, major, minor, loc, color, major_seg=14, minor_seg=6, rot=(0, 0, 0), scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_torus_add(major_segments=major_seg, minor_segments=minor_seg,
                                     major_radius=major, minor_radius=minor,
                                     location=loc, rotation=rot)
    o = bpy.context.active_object; o.name = name; o.scale = scale
    return finish(o, color)

def add_octa(name, loc, scale, color, rot=(0, 0, 0)):
    """8-tri gem / orb / flower bud."""
    verts = [(0, 0, 1), (0, 0, -1), (1, 0, 0), (0, 1, 0), (-1, 0, 0), (0, -1, 0)]
    faces = [(0, 2, 3), (0, 3, 4), (0, 4, 5), (0, 5, 2),
             (1, 3, 2), (1, 4, 3), (1, 5, 4), (1, 2, 5)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces); mesh.update()
    o = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(o)
    o.location = loc; o.scale = scale; o.rotation_euler = rot
    return finish(o, color)

def add_arch(name, center, radius, tube, color, arc_seg=14, tube_seg=6):
    """Half-torus tube in the XZ plane (opening downward), built directly."""
    verts, faces = [], []
    for i in range(arc_seg + 1):
        a = math.pi * i / arc_seg              # 0..pi, from +X over +Z to -X
        cx = center[0] + radius * math.cos(a)
        cz = center[2] + radius * math.sin(a)
        # ring plane spanned by radial dir (cos a, 0, sin a) and Y
        for j in range(tube_seg):
            b = 2 * math.pi * j / tube_seg
            rx, rz = math.cos(a), math.sin(a)
            verts.append((cx + tube * math.cos(b) * rx,
                          center[1] + tube * math.sin(b),
                          cz + tube * math.cos(b) * rz))
    for i in range(arc_seg):
        for j in range(tube_seg):
            j2 = (j + 1) % tube_seg
            faces.append((i * tube_seg + j, (i + 1) * tube_seg + j,
                          (i + 1) * tube_seg + j2, i * tube_seg + j2))
    # end caps (fans)
    faces.append(tuple(range(tube_seg - 1, -1, -1)))
    base = arc_seg * tube_seg
    faces.append(tuple(base + j for j in range(tube_seg)))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces); mesh.update()
    o = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(o)
    return finish(o, color)

D = math.radians

# ---------------------------------------------------------------- pedestal
add_cylinder("BaseBottom", 2.40, 0.45, (0, 0, 0.225), PAL["lavender"], vertices=12)
add_cylinder("BaseMid",    1.95, 0.40, (0, 0, 0.65),  PAL["cream"],    vertices=12)
add_cylinder("BaseTop",    1.55, 0.35, (0, 0, 1.025), PAL["pink_soft"], vertices=12)
# gold trim ring on the bottom tier
add_torus("BaseTrim", 2.38, 0.07, (0, 0, 0.46), PAL["gold"], major_seg=18, minor_seg=5)
# checker tiles echoing the Map 1 plaza (purple / cream), on the top tier
for i in range(12):
    a = 2 * math.pi * i / 12
    add_box(f"Tile{i}", (0.46, 0.30, 0.07),
            (1.22 * math.cos(a), 1.22 * math.sin(a), 1.235),
            PAL["lavender_dk"] if i % 2 == 0 else PAL["pink"],
            rot=(0, 0, a + math.pi / 2))
# front steps (-Y is the front)
add_box("StepLow",  (1.5, 0.55, 0.24), (0, -2.42, 0.12), PAL["lavender"])
add_box("StepHigh", (1.2, 0.45, 0.24), (0, -2.18, 0.36), PAL["pink"])

# ---------------------------------------------------------------- nest + egg
add_torus("Nest", 0.92, 0.24, (0, 0, 1.38), PAL["coral"], major_seg=14, minor_seg=6)
add_torus("NestBand", 1.08, 0.09, (0, 0, 1.30), PAL["gold"], major_seg=16, minor_seg=5)

rng = random.Random(53053)
spot_palette = [PAL["pink"], PAL["purple"], PAL["gold"], PAL["cyan"]]
# Pre-roll one random value per face index so speckles are stable/crisp.
bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=11, radius=0.82,
                                     location=(0, 0, 2.28))
egg = bpy.context.active_object
egg.name = "Egg"
egg.scale = (1.0, 1.0, 1.28)
rolls = [rng.random() for _ in range(len(egg.data.polygons))]
def egg_face_color(poly):
    r = rolls[poly.index]
    cz = poly.center.z  # local, pre-transform-apply: -0.82..0.82
    if r < 0.24 and -0.62 < cz < 0.62:
        return spot_palette[int(r * 1000) % len(spot_palette)]
    if cz < -0.55:
        return PAL["mint"]
    return PAL["egg"]
finish(egg, PAL["egg"], face_color_fn=egg_face_color)

# little gold crown on the egg (tilted), 3 spikes + gem
tilt = (D(16), D(-10), 0)
add_torus("CrownBand", 0.30, 0.09, (0.10, -0.05, 3.34), PAL["gold"],
          major_seg=12, minor_seg=5, rot=tilt)
for i, dx in enumerate((-0.24, 0.0, 0.24)):
    h = 0.34 if i == 1 else 0.26
    add_cone(f"CrownSpike{i}", 0.10, 0.0, h,
             (0.10 + dx, -0.05 - abs(dx) * 0.35, 3.34 + h / 2 + 0.05),
             PAL["gold"], vertices=6, rot=(D(10), D(-8), 0))
add_octa("CrownGem", (0.10, -0.36, 3.36), (0.10, 0.07, 0.14), PAL["pink"])

# ---------------------------------------------------------------- crystals
# Back arc of tall crystals behind the egg (+Y), tilted outward.
crystals = [
    # x,    y,    height, radius, colour,      tilt_x, tilt_y
    (-1.70, 0.90, 2.55, 0.40, PAL["violet"],  D(-14), D(16)),
    (-0.95, 1.10, 3.30, 0.46, PAL["purple"],  D(-12), D(7)),
    ( 0.00, 1.22, 3.80, 0.50, PAL["pink"],    D(-10), D(0)),
    ( 0.95, 1.10, 3.30, 0.46, PAL["cyan"],    D(-12), D(-7)),
    ( 1.70, 0.90, 2.55, 0.40, PAL["violet"],  D(-14), D(-16)),
    # small front-side crystals
    (-1.85, -0.75, 1.05, 0.24, PAL["cyan"],   D(10), D(14)),
    ( 1.85, -0.75, 1.05, 0.24, PAL["pink"],   D(10), D(-14)),
    (-1.45, -1.25, 0.70, 0.18, PAL["purple"], D(12), D(10)),
    ( 1.45, -1.25, 0.70, 0.18, PAL["cyan"],   D(12), D(-10)),
]
for i, (x, y, h, r, c, tx, ty) in enumerate(crystals):
    base_z = 0.85 if abs(y) > 0.5 and y > 0 else 0.45
    add_cone(f"Crystal{i}", r, 0.02, h, (x, y, base_z + h / 2), c,
             vertices=6, rot=(tx, ty, D(15 * i)))
    # stubby shard at its foot
    add_cone(f"Shard{i}", r * 0.55, 0.01, h * 0.38,
             (x * 1.13, y - 0.18, base_z + h * 0.19), c,
             vertices=6, rot=(tx * 1.6, ty * 1.6, D(30 * i)))

# ---------------------------------------------------------------- arch + perch
for side in (-1, 1):
    x = 1.85 * side
    add_cylinder(f"Pillar{side}", 0.19, 3.30, (x, 0.55, 2.30), PAL["cream"], vertices=8)
    add_cylinder(f"PillarFoot{side}", 0.30, 0.28, (x, 0.55, 0.79), PAL["lavender"], vertices=8)
    for k, z in enumerate((1.45, 2.45, 3.45)):
        add_cylinder(f"PillarBand{side}_{k}", 0.24, 0.15, (x, 0.55, z),
                     PAL["gold"] if k != 1 else PAL["pink"], vertices=8)
    add_octa(f"PillarOrb{side}", (x, 0.55, 4.12), (0.20, 0.20, 0.26), PAL["gold"])
add_arch("Arch", (0, 0.55, 3.95), 1.85, 0.17, PAL["pink"])
add_arch("ArchTrim", (0, 0.55, 3.95), 2.02, 0.07, PAL["gold"], arc_seg=14, tube_seg=5)
# dragon perch bar between the pillars, behind/above the egg
add_cylinder("PerchBar", 0.09, 3.70, (0, 0.55, 3.62), PAL["wood"],
             vertices=8, rot=(0, D(90), 0))
for side in (-1, 1):
    add_octa(f"PerchEnd{side}", (1.72 * side, 0.55, 3.62), (0.15, 0.15, 0.19), PAL["gold"])
# hanging gem from the arch crown
add_cylinder("GemString", 0.025, 0.42, (0, 0.55, 5.62), PAL["gold_dk"], vertices=6)
add_octa("HangingGem", (0, 0.55, 5.16), (0.27, 0.17, 0.40), PAL["cyan"])
add_octa("HangingGemCore", (0, 0.42, 5.16), (0.13, 0.08, 0.20), PAL["white"])

# ---------------------------------------------------------------- greenery / cute details
for i in range(8):  # leaves around the nest
    a = 2 * math.pi * i / 8 + 0.2
    add_cone(f"Leaf{i}", 0.21, 0.0, 0.85,
             (1.24 * math.cos(a), 1.24 * math.sin(a), 1.50),
             PAL["leaf"] if i % 2 == 0 else PAL["leaf_dk"],
             vertices=6, rot=(D(58) * math.sin(a) * -1, D(58) * math.cos(a), 0),
             scale=(1.0, 0.45, 1.0))
flower_cols = [PAL["pink"], PAL["gold"], PAL["cyan"], PAL["purple"], PAL["coral"]]
for i, a_deg in enumerate((-55, -28, 0, 28, 55)):  # flower buds along the front rim
    a = D(a_deg - 90)
    x, y = 2.02 * math.cos(a), 2.02 * math.sin(a)
    add_cylinder(f"Stem{i}", 0.035, 0.34, (x, y, 0.62), PAL["leaf_dk"], vertices=6)
    add_octa(f"Flower{i}", (x, y, 0.92), (0.16, 0.16, 0.20), flower_cols[i])
for side in (-1, 1):  # mushrooms
    x, y = 2.15 * side, -1.45
    add_cylinder(f"MushStem{side}", 0.11, 0.34, (x, y, 0.17), PAL["cream"], vertices=7)
    add_cone(f"MushCap{side}", 0.30, 0.05, 0.30, (x, y, 0.49), PAL["pink"], vertices=8)
    add_octa(f"MushDot{side}", (x + 0.12 * side, y - 0.14, 0.56), (0.06, 0.06, 0.05), PAL["white"])

# ---------------------------------------------------------------- join into ONE mesh
bpy.ops.object.select_all(action="DESELECT")
for o in prop_objects:
    o.select_set(True)
bpy.context.view_layer.objects.active = prop_objects[0]
bpy.ops.object.join()
prop = bpy.context.active_object
prop.name = NAME
prop.data.name = NAME
# origin at ground centre (0,0,0)
bpy.context.scene.cursor.location = (0, 0, 0)
bpy.ops.object.origin_set(type="ORIGIN_CURSOR", center="MEDIAN")

mesh = prop.data
mesh.calc_loop_triangles()
tris = len(mesh.loop_triangles)
verts_world = [prop.matrix_world @ v.co for v in mesh.vertices]
mins = [min(v[i] for v in verts_world) for i in range(3)]
maxs = [max(v[i] for v in verts_world) for i in range(3)]
dims = [maxs[i] - mins[i] for i in range(3)]
print(f"[shrine053] tris={tris} verts={len(mesh.vertices)} "
      f"bounds=({dims[0]:.3f}, {dims[1]:.3f}, {dims[2]:.3f}) "
      f"min={mins} max={maxs}")
assert tris < 3000, f"triangle budget exceeded: {tris}"

# ---------------------------------------------------------------- render setup (ground/camera NOT exported)
bpy.ops.mesh.primitive_circle_add(vertices=24, radius=16.0, fill_type="NGON",
                                  location=(0, 0, -0.01))
ground = bpy.context.active_object
ground.name = "RenderGround"
gmat = bpy.data.materials.new("GroundMint")
gmat.use_nodes = True
gmat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = \
    hexcol("#93dfae")
gmat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.9
ground.data.materials.append(gmat)

world = bpy.data.worlds.new("World")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = hexcol("#cfeaff")
world.node_tree.nodes["Background"].inputs[1].default_value = 0.45

bpy.ops.object.light_add(type="SUN", location=(6, -4, 10),
                         rotation=(D(48), D(18), D(35)))
sun = bpy.context.active_object
sun.data.energy = 2.4
sun.data.angle = D(8)
bpy.ops.object.light_add(type="POINT", location=(-5, -6, 5))
fill = bpy.context.active_object
fill.data.energy = 70
fill.data.color = (1.0, 0.9, 0.95)

# Gameplay-ish camera: third-person, slightly above, front three-quarter.
bpy.ops.object.camera_add(location=(6.1, -8.4, 5.4))
cam = bpy.context.active_object
target = Vector((0, 0, 2.45))
direction = target - cam.location
cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
cam.data.lens = 38
scene.camera = cam

scene.render.engine = "CYCLES"  # VM tanpa libEGL; Eevee abort
scene.cycles.samples = 24
scene.cycles.device = "CPU"
scene.cycles.use_denoising = True
scene.render.resolution_x = 1024
scene.render.resolution_y = 1024
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.filepath = PNG_PATH
scene.view_settings.view_transform = "Standard"
bpy.ops.render.render(write_still=True)
print(f"[shrine053] rendered -> {PNG_PATH}")

# ---------------------------------------------------------------- export GLB (prop only)
bpy.ops.object.select_all(action="DESELECT")
prop.select_set(True)
bpy.context.view_layer.objects.active = prop
bpy.ops.export_scene.gltf(
    filepath=GLB_PATH,
    export_format="GLB",
    use_selection=True,
    export_apply=True,
    export_yup=True,
    export_vertex_color="ACTIVE",
)
print(f"[shrine053] exported -> {GLB_PATH}")

bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)

bounds = {
    "name": NAME,
    "patch": "0.0.53",
    "description": "Original low-poly cute-fantasy crystal egg shrine with dragon perch bar; single joined mesh, flat shading, vertex colours, one material.",
    "units": "Blender units (approx. Roblox studs); origin at ground centre, front facing -Y in Blender / +Z after glTF Y-up export",
    "bounds": {"x": round(dims[0], 4), "y": round(dims[1], 4), "z": round(dims[2], 4)},
    "bounds_blender_xyz": {"x": round(dims[0], 4), "y": round(dims[1], 4), "z": round(dims[2], 4)},
    "min_blender": {"x": round(mins[0], 4), "y": round(mins[1], 4), "z": round(mins[2], 4)},
    "max_blender": {"x": round(maxs[0], 4), "y": round(maxs[1], 4), "z": round(maxs[2], 4)},
    "bounds_glb_yup_xyz": {"x": round(dims[0], 4), "y": round(dims[2], 4), "z": round(dims[1], 4)},
    "triangles": tris,
    "tris": tris,
    "vertices": len(mesh.vertices),
    "objects": 1,
    "materials": 1,
    "vertex_colors": True,
    "flat_shading": True,
    "files": {
        "glb": os.path.basename(GLB_PATH),
        "render_png": os.path.basename(PNG_PATH),
        "blend": os.path.basename(BLEND_PATH),
        "build_script": os.path.basename(__file__),
    },
}
with open(BOUNDS_PATH, "w") as f:
    json.dump(bounds, f, indent=2)
print(f"[shrine053] bounds -> {BOUNDS_PATH}")
print(json.dumps(bounds, indent=2))
