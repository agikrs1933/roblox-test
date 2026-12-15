import bpy, math, random
from mathutils import Vector
random.seed(46)
# clear
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete()
for coll in (bpy.data.meshes, bpy.data.materials, bpy.data.cameras, bpy.data.lights):
    pass
def mat(name, rgb, emit=0):
    m=bpy.data.materials.new(name); m.use_nodes=True
    bsdf=m.node_tree.nodes['Principled BSDF']
    bsdf.inputs['Base Color'].default_value=(*[c/255 for c in rgb],1)
    bsdf.inputs['Roughness'].default_value=0.85
    if emit:
        bsdf.inputs['Emission Color'].default_value=(*[c/255 for c in rgb],1)
        bsdf.inputs['Emission Strength'].default_value=emit
    return m
def box(name, loc, scale, material, rotz=0):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=(0,0,rotz))
    o=bpy.context.object; o.name=name; o.dimensions=scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.data.materials.append(material); return o
def ball(name, loc, scale, material):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, location=loc)
    o=bpy.context.object; o.name=name; o.dimensions=scale
    bpy.ops.object.shade_smooth(); o.data.materials.append(material); return o
def cone(name, loc, r1, r2, depth, material, rot=(0,0,0)):
    bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    o=bpy.context.object; o.name=name; bpy.ops.object.shade_smooth()
    o.data.materials.append(material); return o
def cyl(name, loc, r, depth, material, rot=(0,0,0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=r, depth=depth, location=loc, rotation=rot)
    o=bpy.context.object; o.name=name; bpy.ops.object.shade_smooth()
    o.data.materials.append(material); return o

THEMES=[
 dict(name='Map1 Meadow', tileA=(150,232,160), tileB=(118,216,143), ground=(95,200,110), trunk=(150,100,64), leaf=(70,200,105), leaf2=(255,170,210), grass=(60,190,90), accent=(255,120,185)),
 dict(name='Map2 Frost', tileA=(225,246,255), tileB=(175,225,250), ground=(200,235,255), trunk=(110,85,70), leaf=(120,210,235), leaf2=(255,255,255), grass=(170,230,245), accent=(90,190,245)),
 dict(name='Map3 Inferno', tileA=(120,78,70), tileB=(165,95,72), ground=(140,90,78), trunk=(70,50,45), leaf=(90,60,55), leaf2=(255,140,60), grass=(255,160,70), accent=(255,110,50)),
 dict(name='Map4 Tides', tileA=(250,235,195), tileB=(170,240,235), ground=(240,225,180), trunk=(255,150,180), leaf=(70,205,200), leaf2=(255,150,185), grass=(60,200,160), accent=(70,200,235)),
 dict(name='Map5 Sky', tileA=(255,244,224), tileB=(255,215,235), ground=(245,240,230), trunk=(200,160,110), leaf=(255,255,255), leaf2=(255,205,120), grass=(255,220,160), accent=(250,190,70)),
 dict(name='Map6 Stellar', tileA=(120,100,200), tileB=(85,68,160), ground=(100,84,175), trunk=(90,70,140), leaf=(150,110,240), leaf2=(255,220,130), grass=(175,140,255), accent=(200,160,255)),
]
for idx,t in enumerate(THEMES):
    ox=(idx%3)*26; oy=-(idx//3)*26
    mA,mB,mG=mat(t['name']+'A',t['tileA']),mat(t['name']+'B',t['tileB']),mat(t['name']+'G',t['ground'])
    mTr,mL,mL2,mGr,mAc=[mat(t['name']+k,t[k]) for k in ('trunk','leaf','leaf2','grass','accent')]
    box('ground',(ox,oy,-0.35),(24,24,0.7),mG)
    for ix in range(4):
        for iy in range(4):
            box('tile',(ox-8.25+ix*5.5, oy-8.25+iy*5.5, 0.06),(5.5,5.5,0.12), mA if (ix+iy)%2==0 else mB)
    # big asymmetric tree left-back
    tx,ty=ox-7.5,oy+6.5
    cyl('trunk',(tx,ty,3.2),0.85,6.4,mTr,rot=(0.06,0.10,0))
    cyl('branch',(tx+1.6,ty,5.6),0.38,4.2,mTr,rot=(0,1.05,0))
    ball('canopy',(tx,ty,8.6),(8.6,8.6,6.4),mL)
    ball('canopy2',(tx-2.8,ty+1.2,7.0),(5.6,5.6,4.4),mL2)
    ball('canopy3',(tx+3.0,ty-0.8,7.4),(6.0,6.0,4.6),mL)
    for i in range(7):  # fruit / sparkle dots
        a=random.uniform(0,6.28); ball('dot',(tx+3.6*math.cos(a),ty+3.6*math.sin(a),random.uniform(6.6,9.6)),(0.65,0.65,0.65),mAc)
    # smaller tree right
    tx2,ty2=ox+8.6,oy+7.8
    cyl('trunk2',(tx2,ty2,2.2),0.55,4.4,mTr,rot=(-0.05,-0.08,0))
    cone('pine',(tx2,ty2,6.4),2.9,0.25,6.2,mL)
    cone('pine2',(tx2,ty2,8.6),1.9,0.15,4.2,mL2)
    # grass tufts scattered asymmetric front
    for i in range(16):
        gx=ox+random.uniform(-10.5,10.5); gy=oy+random.uniform(-10.5,3.5)
        h=random.uniform(0.9,1.9)
        cone('grass',(gx,gy,h/2),0.34,0.02,h,mGr,rot=(random.uniform(-.18,.18),random.uniform(-.18,.18),0))
        if i%4==0: ball('flower',(gx+0.4,gy+0.3,0.55),(0.55,0.55,0.55),mAc)
    # ground patches (flat discs)
    for i,(dx,dy,r) in enumerate([(-8,-7,3.4),(7.5,-4,2.7),(2,-9.5,3.0)]):
        cyl('patch',(ox+dx,oy+dy,0.16),r,0.22,mGr if i%2==0 else mL2)
    # label
    bpy.ops.object.text_add(location=(ox-10.5,oy-12.6,0.2), rotation=(math.radians(90),0,0))
    txt=bpy.context.object; txt.data.body=t['name']; txt.data.size=1.55
    txt.data.materials.append(mat(t['name']+'txt',(40,40,70)))

# camera + light + world
bpy.ops.object.camera_add(location=(26,-78,62), rotation=(math.radians(50),0,0))
bpy.context.scene.camera=bpy.context.object
bpy.context.object.data.lens=38
bpy.ops.object.light_add(type='SUN', location=(10,-20,60), rotation=(math.radians(48),0,math.radians(25)))
bpy.context.object.data.energy=3.2
w=bpy.data.worlds['World']; w.use_nodes=True
w.node_tree.nodes['Background'].inputs[0].default_value=(0.75,0.87,1,1)
w.node_tree.nodes['Background'].inputs[1].default_value=0.75
sc=bpy.context.scene
sc.render.engine='CYCLES'
sc.cycles.samples=12
sc.view_settings.view_transform='Standard'
sc.view_settings.look='None'
sc.cycles.device='CPU'
sc.render.resolution_x=1400; sc.render.resolution_y=1050
sc.render.filepath='/home/hatch/workspace/roblox/hatch-a-dragon-simulator/blender-nature046/contact-sheet-nature046.png'
bpy.ops.render.render(write_still=True)
print('RENDER OK')
