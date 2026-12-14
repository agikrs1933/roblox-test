"""Naga 0.0.23: chibi IMUT garang secukupnya.
Kepala besar bulat, mata besar menyipit, pipi pink, tanduk melengkung
rapi, badan mungil, ekor melengkung, ciri map. Sayap utama = overlay
part di server agar bisa mengepak; mesh hanya pangkal sayap kecil.
Depan = -Y Blender -> wajah +Z di Roblox (yaw 180 di server).
argv: map_id out [render|back]
"""
import bpy, math, sys, json
from mathutils import Vector
argv = sys.argv[sys.argv.index("--") + 1:]
map_id = int(argv[0]); out = argv[1]
mode = argv[2] if len(argv) > 2 else ""
bpy.ops.wm.read_factory_settings(use_empty=True)
PALETTES = {
    1: ((0.30,0.78,0.34),(0.92,0.97,0.66),(0.16,0.60,0.26),(0.62,0.44,0.28),(1.0,0.55,0.72)),
    2: ((0.52,0.82,1.0),(0.94,0.98,1.0),(0.36,0.66,1.0),(0.82,0.90,1.0),(0.70,0.92,1.0)),
    3: ((0.97,0.42,0.16),(1.0,0.72,0.34),(0.78,0.22,0.10),(0.30,0.16,0.14),(1.0,0.68,0.18)),
    4: ((0.12,0.66,0.84),(0.72,0.94,0.96),(0.06,0.50,0.76),(0.16,0.52,0.68),(1.0,0.68,0.60)),
    5: ((1.0,0.84,0.48),(1.0,0.95,0.78),(0.98,0.72,0.36),(0.96,0.74,0.26),(1.0,0.88,0.42)),
    6: ((0.46,0.24,0.80),(0.66,0.44,0.92),(0.30,0.14,0.62),(0.34,0.18,0.58),(1.0,0.90,0.55)),
}
body_c, belly_c, wing_c, horn_c, accent_c = PALETTES[map_id]
def lin(c): return tuple(x ** 2.2 for x in c)
def mat(name, color, emit=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*lin(color), 1)
    b.inputs["Roughness"].default_value = 0.32
    if emit:
        b.inputs["Emission Color"].default_value = (*lin(color), 1)
        b.inputs["Emission Strength"].default_value = emit
    m["srgb"] = color
    return m
def shade(c, f): return tuple(min(1.0, x * f) for x in c)
BODY = mat("body", body_c); DARKER = mat("darker", shade(body_c, 0.72))
LIGHT = mat("light", tuple(c + (1-c)*0.35 for c in body_c))
BELLY = mat("belly", belly_c); WING = mat("wing", wing_c)
HORN = mat("horn", horn_c); ACCENT = mat("accent", accent_c, 0.7)
CREAM = mat("cream", (1.0, 0.97, 0.90)); DARK = mat("dark", (0.08,0.08,0.16))
EYE = mat("eye", (0.10,0.10,0.22), 0.4); WHITE = mat("white", (1,1,1))
CHEEK = mat("cheek", (1.0,0.62,0.72), 0.35)
def finish(o, material):
    bpy.ops.object.shade_smooth(); o.data.materials.append(material); return o
def sphere(loc, scale, material, rot=(0,0,0), detail=1):
    seg, rings = (22,16) if detail else (14,10)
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
        if ribbed: r *= 1 + 0.10*math.sin(t*math.pi*8)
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

# ---- Badan mungil bulat + perut ----
sphere((0, 0.30, 0.78), (0.62, 0.58, 0.60), BODY)
sphere((0, -0.08, 0.66), (0.44, 0.34, 0.46), BELLY)
for i in range(3):
    sphere((0, -0.30, 0.44 + i*0.30), (0.30, 0.10, 0.11), CREAM, detail=0)
# kaki mungil + cakar imut
for side in (-1, 1):
    sphere((0.44*side, 0.05, 0.22), (0.30, 0.40, 0.22), BODY)
    for dx in (-0.14, 0.02, 0.18):
        cone((0.44*side+dx, -0.34, 0.14), 0.055, 0.24, CREAM,
             (math.radians(100),0,0), verts=8)
    # lengan mungil
    tube([(0.52*side,-0.05,0.95),(0.78*side,-0.28,0.68),(0.84*side,-0.42,0.45)],
         0.16, 0.11, BODY, sides=10)
    sphere((0.84*side,-0.44,0.42),(0.15,0.15,0.14),LIGHT,detail=0)
    # pangkal sayap kecil (sayap besar overlay mengepak di server)
    prism([(0.42*side,1.28),(0.95*side,1.62),(0.88*side,1.05),(0.50*side,0.92)],
          0.52, 0.64, WING)
# duri punggung mungil membulat
for i, (y, z, s) in enumerate([(-0.05,1.42,0.20),(0.35,1.36,0.22),(0.72,1.22,0.18)]):
    cone((0,y,z), s*0.8, s*1.8, DARKER, (math.radians(24),0,0), verts=10)
# ---- Ekor melengkung ke atas + ujung hati/spade imut ----
tube([(0,0.82,0.72),(0.30,1.28,0.62),(0.62,1.52,0.92),(0.72,1.58,1.32)],
     0.24, 0.08, BODY)
prism([(0.72,1.78),(1.02,1.42),(0.74,1.20),(0.46,1.42)], 1.50, 1.66, ACCENT)

# ---- Kepala BESAR bulat ----
sphere((0,-0.62,1.78), (0.92, 0.84, 0.86), BODY)
sphere((0,-0.70,2.18), (0.78, 0.72, 0.52), LIGHT)      # dahi terang
# moncong mungil + hidung + mulut
sphere((0,-1.34,1.52), (0.46, 0.36, 0.34), LIGHT)
sphere((0,-1.62,1.66), (0.20, 0.14, 0.15), ACCENT, detail=0)
for side in (-1,1):
    sphere((0.09*side,-1.72,1.70),(0.045,0.04,0.045),DARK,detail=0)
    # taring mungil garang secukupnya
    cone((0.26*side,-1.52,1.28), 0.065, 0.30, CREAM, (math.pi,0,0.06*side), verts=10)
    # pipi pink imut
    sphere((0.68*side,-1.18,1.52),(0.26,0.14,0.20),CHEEK,detail=0)
    # mata BESAR menyipit: putih, pupil besar, kilau, alis miring
    sphere((0.42*side,-1.30,1.98),(0.30,0.16,0.36),WHITE)
    sphere((0.42*side,-1.44,1.96),(0.19,0.10,0.26),EYE)
    sphere((0.35*side,-1.52,2.10),(0.07,0.04,0.09),WHITE,detail=0)
    sphere((0.44*side,-1.34,2.38),(0.34,0.14,0.10),DARKER,
           rot=(0,-0.42*side,0), detail=0)
    # tanduk melengkung rapi ke belakang
    tube([(0.52*side,-0.55,2.48),(0.78*side,-0.18,2.86),
          (0.84*side,0.28,2.94),(0.72*side,0.66,2.78)],
         0.17, 0.03, HORN, ribbed=True, sides=10)
    # telinga/sirip imut
    prism([(0.82*side,2.18),(1.28*side,2.34),(1.10*side,1.92),(1.30*side,1.66),(0.84*side,1.62)],
          -0.52, -0.38, WING)
# jambul duri kecil di dahi
for i, dx in enumerate((-0.28, 0, 0.28)):
    cone((dx,-0.62,2.66 - abs(dx)*0.35), 0.11, 0.34, DARKER,
         (math.radians(16),0,-dx), verts=10)

# ---- Ciri khas map di kepala ----
if map_id == 1:
    tube([(0,-0.62,2.72),(0.05,-0.64,3.02),(0.16,-0.66,3.18)],0.055,0.035,
         mat("stem",(0.22,0.68,0.28)),sides=8)
    sphere((0.18,-0.66,3.30),(0.16,0.16,0.20),ACCENT,detail=0)
    for side in (-1,1):
        sphere((0.34*side,-0.64,2.96),(0.38,0.09,0.18),
               mat("leaf",(0.34,0.88,0.38),0.25),rot=(0,-0.55*side,0),detail=0)
elif map_id == 2:
    ice = mat("ice",(0.66,0.90,1.0),0.8)
    for dx,h,tilt in [(-0.34,0.62,0.32),(0,0.92,0),(0.34,0.62,-0.32)]:
        cone((dx,-0.55,2.62+h/2),0.15,h,ice,(0,tilt,0),verts=6)
elif map_id == 3:
    flame = mat("flame",(1.0,0.44,0.10),1.6); flame2 = mat("flame2",(1.0,0.80,0.18),1.9)
    for dx,h,tilt in [(-0.28,0.50,0.28),(0,0.78,0),(0.28,0.50,-0.28)]:
        cone((dx,-0.55,2.60+h/2),0.15,h,flame,(math.radians(-10),tilt,0),verts=10)
    cone((0,-0.55,2.92),0.09,0.48,flame2,(math.radians(-10),0,0),verts=10)
elif map_id == 4:
    wave = mat("wave",(0.38,0.84,1.0),0.55)
    tube([(-0.26,-0.58,2.58),(0.04,-0.62,3.08),(0.46,-0.64,3.20),(0.64,-0.66,2.90)],
         0.22,0.09,wave,sides=10)
    sphere((0.62,-0.66,2.86),(0.19,0.16,0.19),WHITE,detail=0)
elif map_id == 5:
    torus((0,-0.62,3.30),0.44,0.07,ACCENT)
    for dx,dz,s in [(-0.36,2.72,0.27),(0,2.86,0.33),(0.36,2.72,0.27)]:
        sphere((dx,-0.62,dz),(s,s*0.85,s*0.8),WHITE,detail=0)
else:
    star = mat("star",(1.0,0.90,0.50),1.7)
    for (x,y,z,s) in [(-0.72,-1.05,2.62,0.15),(0.74,-0.95,2.44,0.12),
                      (-0.58,0.05,1.30,0.12),(0.60,0.55,1.20,0.14)]:
        cone((x,y,z),s,s*2.6,star,(math.radians(-90),0,0),verts=4)
        cone((x,y,z),s,s*2.6,star,(math.radians(-90),0,math.radians(90)),verts=4)

if mode in ("render", "back"):
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0,0,0))
    bpy.context.object.data.materials.append(mat("ground",(0.84,0.92,0.86)))
    cam_loc = (3.4, 7.8, 3.6) if mode == "back" else (4.2,-7.4,3.2)
    bpy.ops.object.camera_add(location=cam_loc)
    cam = bpy.context.object
    cam.rotation_euler = (Vector((0,0,1.5))-cam.location).to_track_quat("-Z","Y").to_euler()
    bpy.context.scene.camera = cam
    bpy.ops.object.light_add(type="SUN", location=(5,-4,9))
    bpy.context.object.data.energy = 3.2
    bpy.ops.object.light_add(type="SUN", location=(-6,4,6))
    bpy.context.object.data.energy = 1.4
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 800; scene.render.resolution_y = 800
    scene.world = bpy.data.worlds.new("W"); scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.92,0.95,1,1)
    scene.render.filepath = out + (".back.png" if mode == "back" else ".png")
    bpy.ops.render.render(write_still=True)
    for o in list(bpy.data.objects):
        if o.type in ("CAMERA","LIGHT") or o.name.startswith("Plane"):
            bpy.data.objects.remove(o, do_unlink=True)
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
mins=[1e9]*3; maxs=[-1e9]*3; tris=0
for o in bpy.data.objects:
    if o.type!="MESH": continue
    tris += sum(len(p.vertices)-2 for p in o.data.polygons)
    for c in o.bound_box:
        w = o.matrix_world @ Vector(c)
        for i in range(3):
            mins[i]=min(mins[i],w[i]); maxs[i]=max(maxs[i],w[i])
# Roblox bounds: x=Blender x, y=Blender z, z=Blender y
print("BOUNDS_RBX", json.dumps([round(maxs[0]-mins[0],3),
      round(maxs[2]-mins[2],3), round(maxs[1]-mins[1],3)]), "TRIS", tris)
print("CENTER_BLENDER", json.dumps([round((maxs[i]+mins[i])/2,3) for i in range(3)]))
bpy.ops.wm.save_as_mainfile(filepath=out + ".blend")
bpy.ops.export_scene.gltf(filepath=out + ".glb", export_texcoords=False)
print("DONE", out)
