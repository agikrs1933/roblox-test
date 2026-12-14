"""Naga 0.0.22: proporsi naga sungguhan (bukan chibi tegak).
Badan horizontal, leher panjang, kepala moncong memanjang, rahang +
taring, tanduk menyapu ke belakang, sayap kelelawar besar, 4 kaki
bercakar, ekor panjang berujung spade, duri punggung.
Depan = -Y Blender (konvensi sama seperti 0.0.17).
Warna material di-bake ke COLOR_0, baseColorFactor putih.
argv: map_id out [render]
"""
import bpy, math, sys
from mathutils import Vector
argv = sys.argv[sys.argv.index("--") + 1:]
map_id = int(argv[0]); out = argv[1]
do_render = len(argv) > 2 and argv[2] == "render"
bpy.ops.wm.read_factory_settings(use_empty=True)
PALETTES = {
    1: ((0.16,0.62,0.20),(0.78,0.92,0.48),(0.10,0.45,0.16),(0.55,0.36,0.20),(1.0,0.45,0.65)),
    2: ((0.40,0.72,0.96),(0.88,0.96,1.0),(0.28,0.58,0.96),(0.72,0.84,0.96),(0.65,0.90,1.0)),
    3: ((0.92,0.30,0.07),(1.0,0.55,0.14),(0.62,0.14,0.05),(0.13,0.09,0.09),(1.0,0.62,0.10)),
    4: ((0.04,0.54,0.70),(0.55,0.86,0.92),(0.03,0.40,0.62),(0.08,0.42,0.58),(1.0,0.62,0.55)),
    5: ((0.97,0.78,0.42),(1.0,0.92,0.72),(0.95,0.66,0.30),(0.94,0.68,0.18),(1.0,0.85,0.35)),
    6: ((0.32,0.12,0.62),(0.48,0.22,0.78),(0.20,0.07,0.46),(0.20,0.07,0.42),(1.0,0.88,0.50)),
}
body_c, belly_c, wing_c, horn_c, accent_c = PALETTES[map_id]
def lin(c): return tuple(x ** 2.2 for x in c)
def mat(name, color, emit=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*lin(color), 1)
    b.inputs["Roughness"].default_value = 0.35
    if emit:
        b.inputs["Emission Color"].default_value = (*lin(color), 1)
        b.inputs["Emission Strength"].default_value = emit
    m["srgb"] = color
    return m
def shade(c, f): return tuple(min(1.0, x * f) for x in c)
BODY = mat("body", body_c); DARKER = mat("darker", shade(body_c, 0.68))
LIGHT = mat("light", tuple(c + (1-c)*0.28 for c in body_c))
BELLY = mat("belly", belly_c); WING = mat("wing", wing_c)
HORN = mat("horn", horn_c); ACCENT = mat("accent", accent_c, 0.7)
CREAM = mat("cream", (1.0, 0.97, 0.90)); DARK = mat("dark", (0.05,0.05,0.10))
EYE = mat("eye", (1.0, 0.55, 0.08), 1.2); WHITE = mat("white", (1,1,1))
def finish(o, material):
    bpy.ops.object.shade_smooth(); o.data.materials.append(material); return o
def sphere(loc, scale, material, rot=(0,0,0), detail=1):
    seg, rings = (20,14) if detail else (12,8)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings,
                                         location=loc, rotation=rot)
    o = bpy.context.object; o.scale = scale; return finish(o, material)
def cone(loc, radius, depth, material, rot=(0,0,0), verts=12):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius,
        radius2=0.02, depth=depth, location=loc, rotation=rot)
    return finish(bpy.context.object, material)
def torus(loc, major, minor, material, rot=(0,0,0)):
    bpy.ops.mesh.primitive_torus_add(major_segments=26, minor_segments=8,
        major_radius=major, minor_radius=minor, location=loc, rotation=rot)
    return finish(bpy.context.object, material)
def tube(points, r0, r1, material, ribbed=False, sides=12):
    pts = [Vector(p) for p in points]; curve = []
    ext = [pts[0]*2-pts[1]] + pts + [pts[-1]*2-pts[-2]]
    for i in range(len(pts)-1):
        for j in range(5):
            t = j/5
            curve.append(0.5*((2*ext[i+1]) + (-ext[i]+ext[i+2])*t
                + (2*ext[i]-5*ext[i+1]+4*ext[i+2]-ext[i+3])*t*t
                + (-ext[i]+3*ext[i+1]-3*ext[i+2]+ext[i+3])*t**3))
    curve.append(pts[-1]); verts, faces = [], []; n = len(curve)
    for i, p in enumerate(curve):
        t = i/(n-1)
        tangent = curve[min(i+1,n-1)] - curve[max(i-1,0)]; tangent.normalize()
        side = tangent.cross(Vector((0,0,1)))
        if side.length < 0.01: side = Vector((1,0,0))
        side.normalize(); up = side.cross(tangent)
        r = r0 + (r1-r0)*t
        if ribbed: r *= 1 + 0.12*math.sin(t*math.pi*9)
        for k in range(sides):
            a = k/sides*math.pi*2
            verts.append(tuple(p + (side*math.cos(a)+up*math.sin(a))*r))
    for i in range(n-1):
        for k in range(sides):
            a, b = i*sides+k, i*sides+(k+1)%sides
            faces.append((a,b,b+sides,a+sides))
    tip = len(verts); verts.append(tuple(curve[-1]))
    for k in range(sides):
        a = (n-1)*sides+k; faces.append((a,(n-1)*sides+(k+1)%sides,tip))
    mesh = bpy.data.meshes.new("tube"); mesh.from_pydata(verts,[],faces)
    mesh.update(); o = bpy.data.objects.new("tube", mesh)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    return finish(o, material)
def prism(outline, y0, y1, material):
    cx = sum(p[0] for p in outline)/len(outline)
    cz = sum(p[1] for p in outline)/len(outline)
    verts = [(x,y0,z) for x,z in outline] + [(cx,y0,cz)]
    verts += [(x,y1,z) for x,z in outline] + [(cx,y1,cz)]
    m = len(outline); faces = []
    for i in range(m):
        j = (i+1)%m
        faces.append((m,j,i)); faces.append((2*m+1,m+1+i,m+1+j))
        faces.append((i,j,m+1+j,m+1+i))
    mesh = bpy.data.meshes.new("prism"); mesh.from_pydata(verts,[],faces)
    mesh.update(); o = bpy.data.objects.new("prism", mesh)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    o.data.materials.append(material); return o

# ---- Badan horizontal + dada + perut bersisik ----
sphere((0, 0.35, 1.15), (0.78, 1.18, 0.68), BODY)
sphere((0, -0.55, 1.25), (0.72, 0.62, 0.66), BODY)
sphere((0, 0.05, 0.72), (0.60, 1.05, 0.42), BELLY)
for i in range(5):
    sphere((0, -0.75 + i*0.42, 0.52), (0.44, 0.20, 0.16),
           CREAM if map_id != 3 else ACCENT, detail=0)
# ---- Leher panjang melengkung ke kepala ----
tube([(0,-0.75,1.35),(0,-1.15,1.75),(0,-1.45,2.05),(0,-1.65,2.22)],
     0.46, 0.34, BODY)
for i in range(3):
    sphere((0, -1.02-i*0.28, 1.28+i*0.30), (0.34-i*0.04, 0.16, 0.20),
           BELLY, detail=0)
# ---- Kepala: tengkorak, moncong panjang, rahang ----
sphere((0,-1.72,2.28), (0.52,0.58,0.46), BODY)
sphere((0,-2.34,2.14), (0.33,0.62,0.30), LIGHT)          # moncong atas
sphere((0,-2.28,1.82), (0.30,0.56,0.18), LIGHT)          # rahang bawah
sphere((0,-2.80,2.04), (0.24,0.20,0.20), BODY, detail=0) # ujung hidung
for side in (-1,1):
    sphere((0.13*side,-2.92,2.14), (0.06,0.05,0.06), DARK, detail=0)
    # alis tulang garang miring + mata menyipit menyala
    sphere((0.38*side,-2.06,2.60), (0.30,0.17,0.10), DARKER,
           rot=(0,-0.55*side,0), detail=0)
    sphere((0.41*side,-2.12,2.42), (0.17,0.08,0.10), EYE,
           rot=(0,-0.45*side,0), detail=0)
    # taring atas besar + taring bawah
    cone((0.30*side,-2.55,1.80), 0.085, 0.44, CREAM, (math.pi,0,0.08*side), verts=10)
    cone((0.18*side,-2.68,1.86), 0.055, 0.26, CREAM, (math.pi,0,0), verts=8)
    cone((0.34*side,-2.30,1.98), 0.06, 0.30, CREAM, (0,0,-0.1*side), verts=8)
    # tanduk besar menyapu ke belakang berusuk
    tube([(0.40*side,-1.55,2.62),(0.58*side,-1.05,3.05),
          (0.66*side,-0.55,3.28),(0.60*side,-0.10,3.30)],
         0.20, 0.02, HORN, ribbed=True, sides=10)
    # sirip pipi/telinga berlekuk
    prism([(0.52*side,2.55),(0.95*side,2.62),(0.78*side,2.30),
           (0.98*side,2.08),(0.55*side,2.02)], -1.45, -1.30, WING)
# gigi kecil sepanjang moncong
for i in range(3):
    for side in (-1,1):
        cone((0.34*side,-2.15-i*0.22,1.88), 0.04, 0.18, CREAM,
             (math.pi,0,0), verts=6)
# ---- Sayap kelelawar besar + jari sayap ----
for side in (-1,1):
    prism([(0.45*side,1.95),(1.55*side,2.85),(2.85*side,3.05),
           (2.30*side,2.05),(2.75*side,1.45),(1.85*side,1.55),
           (1.95*side,0.85),(1.15*side,1.15),(0.55*side,1.05)],
          0.42, 0.56, WING)
    tube([(0.45*side,0.48,1.95),(1.55*side,0.48,2.85),(2.85*side,0.48,3.05)],
         0.13, 0.04, DARKER, sides=8)
    tube([(1.55*side,0.50,2.85),(2.05*side,0.50,2.05),(2.72*side,0.50,1.48)],
         0.06, 0.03, DARKER, sides=6)
    tube([(1.15*side,0.50,2.45),(1.55*side,0.50,1.60),(1.92*side,0.50,0.88)],
         0.06, 0.03, DARKER, sides=6)
    cone((2.88*side,0.48,3.08), 0.09, 0.34, HORN,
         (0,0,-1.2*side), verts=8)
# ---- 4 kaki bercakar ----
for side in (-1,1):
    for fy, big in ((-0.62, 0.34), (0.95, 0.42)):
        sphere((0.62*side, fy, 0.78), (big, big, 0.52), BODY)
        sphere((0.66*side, fy-0.12, 0.30), (0.30, 0.42, 0.24), BODY, detail=0)
        for dx in (-0.18, 0, 0.18):
            cone((0.66*side+dx, fy-0.52, 0.18), 0.07, 0.34, CREAM,
                 (math.radians(105),0,0), verts=8)
# ---- Duri punggung dari leher ke ekor ----
for i, (y, z, s) in enumerate([(-1.35,2.62,0.30),(-0.85,2.10,0.34),
        (-0.30,1.95,0.36),(0.30,1.92,0.34),(0.90,1.85,0.30),
        (1.45,1.62,0.25),(1.95,1.38,0.20)]):
    cone((0,y,z), s*0.62, s*2.0, DARKER, (math.radians(28),0,0), verts=8)
# ---- Ekor panjang melengkung + ujung spade ----
tube([(0,1.30,1.05),(0.25,1.95,0.85),(0.65,2.45,0.95),(0.85,2.80,1.35)],
     0.34, 0.09, BODY)
prism([(0.85,1.95),(1.18,1.45),(0.88,1.18),(0.55,1.45)], 2.72, 2.88, DARKER)
# ---- Ciri khas map ----
if map_id == 1:
    tube([(0,-1.70,2.72),(0.06,-1.72,3.02),(0.18,-1.74,3.20)],0.06,0.04,
         mat("stem",(0.20,0.65,0.25)),sides=8)
    sphere((0.20,-1.74,3.34),(0.17,0.17,0.22),ACCENT,detail=0)
    for side in (-1,1):
        sphere((0.34*side,-1.72,2.94),(0.38,0.09,0.18),
               mat("leaf",(0.30,0.85,0.35),0.2),rot=(0,-0.55*side,0),detail=0)
elif map_id == 2:
    ice = mat("ice",(0.62,0.88,1.0),0.8)
    for dx,h,tilt in [(-0.34,0.70,0.35),(0,1.05,0),(0.34,0.70,-0.35)]:
        cone((dx,-1.55,2.78+h/2),0.16,h,ice,(0,tilt,0),verts=6)
elif map_id == 3:
    flame = mat("flame",(1.0,0.42,0.08),1.6); flame2 = mat("flame2",(1.0,0.78,0.15),1.9)
    for dx,h,tilt in [(-0.28,0.55,0.30),(0,0.85,0),(0.28,0.55,-0.30)]:
        cone((dx,-1.52,2.72+h/2),0.16,h,flame,(math.radians(-10),tilt,0),verts=10)
    cone((0,-1.52,3.02),0.10,0.55,flame2,(math.radians(-10),0,0),verts=10)
elif map_id == 4:
    wave = mat("wave",(0.35,0.82,1.0),0.55)
    tube([(-0.25,-1.55,2.70),(0.05,-1.60,3.25),(0.48,-1.62,3.38),(0.68,-1.64,3.05)],
         0.24,0.10,wave,sides=10)
    sphere((0.66,-1.64,3.00),(0.20,0.17,0.20),WHITE,detail=0)
elif map_id == 5:
    torus((0,-1.62,3.42),0.46,0.07,ACCENT)
    for dx,dz,s in [(-0.36,2.82,0.28),(0,2.96,0.34),(0.36,2.82,0.28)]:
        sphere((dx,-1.62,dz),(s,s*0.85,s*0.8),WHITE,detail=0)
else:
    star = mat("star",(1.0,0.90,0.50),1.7)
    for (x,y,z,s) in [(-0.70,-2.0,2.75,0.16),(0.72,-1.9,2.55,0.13),
                      (-0.55,-0.6,1.55,0.13),(0.58,0.7,1.45,0.15)]:
        cone((x,y,z),s,s*2.6,star,(math.radians(-90),0,0),verts=4)
        cone((x,y,z),s,s*2.6,star,(math.radians(-90),0,math.radians(90)),verts=4)

if do_render:
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0,0,0))
    bpy.context.object.data.materials.append(mat("ground",(0.82,0.90,0.85)))
    bpy.ops.object.camera_add(location=(4.6,-7.6,3.4))
    cam = bpy.context.object
    cam.rotation_euler = (Vector((0,0,1.5))-cam.location).to_track_quat("-Z","Y").to_euler()
    bpy.context.scene.camera = cam
    bpy.ops.object.light_add(type="SUN", location=(5,-4,9))
    bpy.context.object.data.energy = 3.2
    bpy.ops.object.light_add(type="SUN", location=(-6,-3,5))
    bpy.context.object.data.energy = 1.2
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 800; scene.render.resolution_y = 800
    scene.world = bpy.data.worlds.new("W"); scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.90,0.94,1,1)
    scene.render.filepath = out + ".png"
    bpy.ops.render.render(write_still=True)
    for o in list(bpy.data.objects):
        if o.type in ("CAMERA","LIGHT") or o.name.startswith("Plane"):
            bpy.data.objects.remove(o, do_unlink=True)
# bake warna ke COLOR_0, base putih
for o in bpy.data.objects:
    if o.type != "MESH" or not o.data.materials: continue
    m = o.data.materials[0]
    c = lin(m["srgb"]) if "srgb" in m else (1,1,1)
    attr = o.data.color_attributes.new(name="Color", type="FLOAT_COLOR", domain="CORNER")
    for item in attr.data: item.color = (*c, 1.0)
    o.data.color_attributes.active_color = attr
for m in bpy.data.materials:
    if m.use_nodes and "Principled BSDF" in m.node_tree.nodes:
        m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (1,1,1,1)
# bounds + tris
import json
mins=[1e9]*3; maxs=[-1e9]*3; tris=0
for o in bpy.data.objects:
    if o.type!="MESH": continue
    tris += sum(len(p.vertices)-2 for p in o.data.polygons)
    for c in o.bound_box:
        w = o.matrix_world @ Vector(c)
        for i in range(3):
            mins[i]=min(mins[i],w[i]); maxs[i]=max(maxs[i],w[i])
print("BOUNDS", json.dumps([round(maxs[i]-mins[i],3) for i in range(3)]), "TRIS", tris)
bpy.ops.wm.save_as_mainfile(filepath=out + ".blend")
bpy.ops.export_scene.gltf(filepath=out + ".glb", export_texcoords=False)
print("DONE", out)
