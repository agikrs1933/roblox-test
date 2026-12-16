import bpy, math, random
from mathutils import Vector
random.seed(48)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.render.engine='BLENDER_EEVEE'
try: sc.render.engine='BLENDER_EEVEE'
except: sc.render.engine='BLENDER_EEVEE'
sc.render.resolution_x=1600; sc.render.resolution_y=900; sc.render.resolution_percentage=100
sc.eevee.taa_render_samples=32
try:
    sc.view_settings.view_transform='Standard'; sc.view_settings.look='None'
except: pass
world=bpy.data.worlds.new('W'); sc.world=world; world.use_nodes=True
bg=world.node_tree.nodes['Background']; bg.inputs[0].default_value=(0.2,0.6,1,1); bg.inputs[1].default_value=0.55

M={}
def mat(name,rgb,rough=.55,emit=0):
    if name in M: return M[name]
    m=bpy.data.materials.new(name); m.use_nodes=True
    b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=(*[(c/255)**2.2 for c in rgb],1)
    b.inputs['Roughness'].default_value=rough
    if emit:
        try:
            b.inputs['Emission Color'].default_value=(*[(c/255)**2.2 for c in rgb],1); b.inputs['Emission Strength'].default_value=emit
        except: pass
    M[name]=m; return m
def finish(o,m,smooth=True):
    if m: o.data.materials.append(m)
    if smooth:
        for p in o.data.polygons: p.use_smooth=True
    return o
def box(name,loc,scale,rgb,rot=(0,0,0),bev=0.12,emit=0):
    bpy.ops.mesh.primitive_cube_add(location=loc,rotation=rot); o=bpy.context.object; o.name=name; o.dimensions=scale
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if bev:
        mod=o.modifiers.new('b','BEVEL'); mod.width=bev; mod.segments=3
    return finish(o,mat(name+str(rgb),rgb,emit=emit),False)
def sph(name,loc,scale,rgb,rot=(0,0,0),emit=0):
    bpy.ops.mesh.primitive_uv_sphere_add(location=loc,rotation=rot,segments=32,ring_count=20); o=bpy.context.object; o.name=name; o.dimensions=scale
    return finish(o,mat(name+str(rgb),rgb,emit=emit))
def cyl(name,loc,r,h,rgb,rot=(0,0,0),emit=0):
    bpy.ops.mesh.primitive_cylinder_add(location=loc,rotation=rot,radius=r,depth=h,vertices=28); o=bpy.context.object; o.name=name
    return finish(o,mat(name+str(rgb),rgb,emit=emit))
def cone(name,loc,r,h,rgb,rot=(0,0,0),emit=0):
    bpy.ops.mesh.primitive_cone_add(location=loc,rotation=rot,radius1=r,radius2=0,depth=h,vertices=24); o=bpy.context.object; o.name=name
    return finish(o,mat(name+str(rgb),rgb,emit=emit))
def text(name,body,loc,size,rgb,rot=(math.radians(90),0,0),align='CENTER'):
    cu=bpy.data.curves.new(name,'FONT'); cu.body=body; cu.size=size; cu.align_x=align; cu.align_y='CENTER'; cu.extrude=.06; cu.bevel_depth=.02
    o=bpy.data.objects.new(name,cu); sc.collection.objects.link(o); o.location=loc; o.rotation_euler=rot
    cu.materials.append(mat(name+str(rgb),rgb,emit=.25)); return o
def sign(name,loc,w,h,body,board,tsize=.95):
    x,y,z=loc
    cyl(name+'post',(x,y,z-h/2-1.1),.28,2.6,(146,102,66))
    box(name,(x,y,z),(w,.45,h),board,bev=.35)
    box(name+'rim',(x,y+.22,z),(w+.35,.25,h+.35),(255,255,255),bev=.4)
    text(name+'txt',body,(x,y-.42,z),tsize,(255,255,255))

# ground base grass
box('grass',(0,25,-.6),(190,190,1.2),(95,205,115),bev=0)
# farming checker beyond arch (y>18)
for ix in range(-7,8):
    for iy in range(6):
        c=(150,232,160) if (ix+iy)%2==0 else (105,210,135)
        box(f'farm{ix}_{iy}',(ix*11,26+iy*11,.08),(10.7,10.7,.32),c,bev=.05)
# plaza checker deep (spawn area y -34..16)
for ix in range(-5,6):
    for iy in range(5):
        c=(255,214,150) if (ix+iy)%2==0 else (244,140,195)
        box(f'tile{ix}_{iy}',(ix*11,-28+iy*11,.16),(10.7,10.7,.34),c,bev=.06)
box('rim',(0,-8,-.05),(126,66,.35),(95,225,175),bev=.2)
# path spawn->arch->farming
box('path',(0,8,.38),(13,86,.3),(255,232,190),bev=.1)
for s in (-1,1): box(f'pathedge{s}',(7.1*s,8,.5),(1.1,86,.55),(255,80,170),emit=.7,bev=.2)
for i in range(7): # chevrons
    for s in (-1,1):
        box(f'chev{i}_{s}',(2.2*s,-24+i*11,.62),(5.4,.35,1.5),(255,170,40),rot=(0,0,math.radians(-32*s)),emit=.5,bev=.15)
# hills + rainbow + clouds
for i,(x,y,r,c) in enumerate([(-82,55,34,(105,205,125)),(82,55,36,(130,220,145)),(-88,-5,30,(120,215,140)),(88,-2,30,(100,200,120)),(0,105,48,(90,195,118))]):
    sph(f'hill{i}',(x,y,-r*.35),(r*2,r*1.4,r*1.15),c)
for i,c in enumerate([(255,90,90),(255,170,60),(255,230,80),(110,225,130),(90,190,255),(190,130,255)]):
    bpy.ops.mesh.primitive_torus_add(location=(0,78,2),major_radius=58-i*3.2,minor_radius=1.55,major_segments=64,minor_segments=10,rotation=(1.5708,0,0))
    o=bpy.context.object; o.name=f'rainbow{i}'; finish(o,mat(f'rb{i}',c,emit=.35))
for i,(x,y,z,s) in enumerate([(-55,70,34,1),(48,82,38,1.2),(0,95,44,.9),(-78,30,30,.8),(76,28,32,.85)]):
    for j,(dx,dz,r) in enumerate([(0,0,7),(-6,-1,5),(6,-1,5.5)]):
        sph(f'cloud{i}_{j}',(x+dx*s,y,z+dz*s),(r*2*s,r*1.2*s,r*1.1*s),(255,255,255))
# arch farming
for s in (-1,1):
    cyl(f'archpost{s}',(13*s,18,8),1.5,16,(255,150,195))
    sph(f'archball{s}',(13*s,18,16.8),(4.4,4.4,4.4),(255,205,70),emit=.3)
box('archbeam',(0,18,15.6),(30,2.4,3.4),(255,120,185),bev=.5)
sign('archsign',(0,16.4,11.6),21,4.6,'DRAGON MEADOW\nAREA FARMING',(236,64,170),1.55)
# fence farming sides
for s in (-1,1):
    for i in range(9):
        cyl(f'fence{s}_{i}',(17*s+ (38*s if i>3 else 0),18+i*7,1.6),.32,3.2,(255,255,255))
    box(f'fencerail{s}',(38*s,42,2.6),(44,.4,.7),(255,255,255),bev=.2)
# egg stand left
cyl('eggpodium',(-38,-2,1),7,2,(255,235,250)); cyl('eggpodium2',(-38,-2,2.3),5.4,1,(255,110,190))
sph('egg',(-38,-2,6.2),(6.4,6.4,8.2),(255,150,60))
for i in range(14):
    a=random.uniform(0,6.28); zz=random.uniform(3.6,8.6); rr=2.7*math.sin(math.acos(max(-1,min(1,(zz-6.2)/4.1))))
    sph(f'speck{i}',(-38+rr*math.cos(a),-2+rr*math.sin(a)-.4,zz),(.85,.85,.85),random.choice([(255,90,150),(120,230,170),(255,230,90)]))
# gold egg smaller right of stand
cyl('goldpodium',(-25,4,1),4.6,2,(255,240,200)); sph('goldegg',(-25,4,5),(4.6,4.6,6),(255,205,60),emit=.25)
cone('crown',(-25,4,8.6),1.7,1.8,(255,180,40),emit=.4)
sign('eggsign',(-38,-11,4.6),15,4.2,'TELUR MAP 1\n300 Gold',(255,110,190),1.35)
# rebirth right
cyl('rebirthpad',(38,-2,.7),6.5,1.4,(60,230,220),emit=.45)
cyl('rebirthpillar',(38,5,6),1.2,12,(90,200,255),emit=.3)
sph('rebirthorb',(38,5,13),(4,4,4),(160,245,255),emit=.8)
sign('rebirthsign',(38,-11,4.6),15,4.2,'REBIRTH\n75.000 Gold',(40,170,220),1.35)
# statue left far (gold dragon on podium)
def dragon(name,loc,s,body,belly,wing,horn,rot_z=0,fly=0):
    x,y,z=loc; g=[]
    def L(dx,dy,dz):
        ca,sa=math.cos(rot_z),math.sin(rot_z); return (x+dx*ca-dy*sa,y+dx*sa+dy*ca,z+dz)
    sph(name+'body',L(0,0,0),(3.4*s,4.2*s,3.6*s),body,rot=(0,0,rot_z))
    sph(name+'belly',L(0,-1.15*s,-.25*s),(2.3*s,1.8*s,2.7*s),belly,rot=(0,0,rot_z))
    sph(name+'head',L(0,-1.7*s,2.15*s),(4.5*s,4.1*s,4.1*s),body,rot=(0,0,rot_z))
    sph(name+'snout',L(0,-3.35*s,1.65*s),(2.7*s,1.9*s,1.9*s),belly,rot=(0,0,rot_z))
    for sd in (-1,1):
        sph(name+f'eye{sd}',L(1.25*s*sd,-3.35*s,2.65*s),(1.05*s,.7*s,1.35*s),(35,30,55))
        sph(name+f'glint{sd}',L(1.05*s*sd,-3.75*s,3.05*s),(.38*s,.3*s,.38*s),(255,255,255),emit=.8)
        sph(name+f'cheek{sd}',L(1.95*s*sd,-3.1*s,1.75*s),(1.1*s,.55*s,.8*s),(255,150,190))
        cone(name+f'horn{sd}',L(1.45*s*sd,-1.2*s,4.5*s),.55*s,2.2*s,horn,rot=(math.radians(-18),math.radians(14*sd),rot_z))
        # wing flattened sphere angled up
        sph(name+f'wing{sd}',L(3.5*s*sd,.7*s,2.0*s+fly*s),(5.6*s,2.4*s,.55*s),wing,rot=(math.radians(12),math.radians(-24*sd),rot_z+math.radians(18*sd)))
        sph(name+f'foot{sd}',L(1.35*s*sd,-1.2*s,-2.0*s),(1.5*s,2.0*s,1.1*s),body)
    for i in range(4):
        sph(name+f'tail{i}',L(math.sin(i*.9)*.8*s,(2.2+i*1.15)*s,(-.6+i*.55)*s),((2.2-i*.4)*s,(2.2-i*.4)*s,(2.2-i*.4)*s),body)
    cone(name+'tailtip',L(math.sin(3.6)*.8*s,7.2*s,1.9*s),.8*s,1.8*s,wing,rot=(math.radians(70),0,rot_z))
    sph(name+'leaf',L(0,-1.5*s,4.55*s),(1.5*s,.8*s,1.9*s),(90,220,130),rot=(math.radians(25),0,rot_z))
cyl('statuepodium',(-52,14,1.2),6,2.4,(245,235,215)); cyl('statuegold',(-52,14,2.8),4.8,1.1,(255,200,70),emit=.25)
dragon('statue',(-52,14,6.4),1.05,(255,205,80),(255,240,190),(255,180,60),(255,150,40),rot_z=math.radians(28))
sign('statuesign',(-52,5,4.2),13,3.8,'Map 1\nDragon Meadow',(255,120,185),1.15)
# welcome sign left spawn
sign('welcome',(-24,-24,4.6),17,4.4,'Hatch A Dragon\nVersi 0.0.48',(124,77,255),1.35)
# trees chunky
def tree(x,y,s,pink=False):
    cyl(f'trunk{x}_{y}',(x,y,5*s),1.5*s,10*s,(160,105,70))
    cols=[(255,175,215),(95,215,130),(120,230,150)] if pink else [(95,215,130),(80,205,115),(255,175,215)]
    for j,(dx,dz,r) in enumerate([(0,13,8),(-5,10.5,5.6),(5,11,6)]):
        sph(f'can{x}_{y}_{j}',(x+dx*s,y,dz*s),(r*2*s,r*1.7*s,r*1.55*s),cols[j%3])
    for i in range(7):
        sph(f'fruit{x}_{i}',(x+random.uniform(-6,6)*s,y-random.uniform(4,7)*s,random.uniform(9,14)*s),(1.15*s,1.15*s,1.15*s),random.choice([(255,90,120),(255,200,70),(255,150,220)]))
tree(-62,-18,1.25,True); tree(60,-14,1.05); tree(-58,34,.95); tree(64,30,1.2,True); tree(-34,-34,.8); tree(44,-32,.75,True)
# flowers + grass tufts plaza edges (few large)
for i in range(36):
    x=random.choice([random.uniform(-58,-44),random.uniform(44,58)]); y=random.uniform(-32,14)
    cyl(f'stem{i}',(x,y,.8),.14,1.6,(70,190,100))
    sph(f'flower{i}',(x,y,1.9),(1.25,1.25,1.25),random.choice([(255,110,180),(255,210,80),(190,140,255),(255,255,255)]))
# minion blobs in farming (distant, cute)
for i,(x,y,c) in enumerate([(-28,38,(120,230,150)),(24,44,(255,170,120)),(-12,58,(170,220,255)),(34,62,(255,150,200)),(8,34,(190,255,170))]):
    sph(f'minion{i}',(x,y,2.6),(4.6,4.2,5.2),c)
    for sd in (-1,1): sph(f'meye{i}_{sd}',(x+1.1*sd,y-2.05,3.4),(.8,.5,1),(35,30,55))
    cone(f'mhorn{i}',(x,y,6),.8,1.8,(255,240,200))
# avatar blocky center foreground + flying dragons
box('avlegL',(-1.1,-27,1.6),(1.7,1.7,3.2),(70,110,255)); box('avlegR',(1.1,-27,1.6),(1.7,1.7,3.2),(70,110,255))
box('avbody',(0,-27,5.1),(4.2,2.2,3.8),(255,110,170))
box('avarmL',(-3,-27,5.1),(1.5,1.5,3.6),(255,210,170)); box('avarmR',(3,-27,5.1),(1.5,1.5,3.6),(255,210,170))
box('avhead',(0,-27,8.6),(3.6,3.4,3.4),(255,215,175))
box('avhair',(0,-26.8,10.5),(3.9,3.6,1.1),(90,60,45))
dragon('fly1',(-11,-19,9.5),.72,(90,215,130),(230,255,220),(70,190,110),(255,150,60),rot_z=math.radians(-8),fly=.7)
dragon('fly2',(11,-17,11),.6,(255,150,200),(255,235,245),(240,110,180),(255,220,90),rot_z=math.radians(10),fly=-.4)
dragon('fly3',(17,-25,7.5),.5,(120,200,255),(235,250,255),(90,170,245),(255,240,180),rot_z=math.radians(18),fly=.5)
# sun + camera gameplay angle behind avatar
bpy.ops.object.light_add(type='SUN',location=(35,-40,70)); sun=bpy.context.object; sun.data.energy=2.4; sun.rotation_euler=(math.radians(48),math.radians(18),math.radians(-25))
bpy.ops.object.camera_add(location=(0,-82,37)); cam=bpy.context.object; sc.camera=cam
target=Vector((0,14,3)); d=target-Vector(cam.location); cam.rotation_euler=d.to_track_quat('-Z','Y').to_euler(); cam.data.lens=27
sc.render.filepath='/home/hatch/workspace/roblox/hatch-a-dragon-simulator/blender-plaza048/render-target-plaza-map1-gameplay.png'
bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath='/home/hatch/workspace/roblox/hatch-a-dragon-simulator/blender-plaza048/plaza-map1-target.blend')
print('RENDER DONE')
