"""0.0.18: naga/minion tegak 3D tidak gepeng + ringan.
- Putar 180 derajat yaw: wajah GLB +Z -> -Z (konvensi depan Roblox),
  sebelumnya naga/minion menghadap berlawanan arah gerak (terlihat
  punggung/samping tipis di screenshot pemilik).
- Naga: kedalaman x1.55, lebar x0.92 (badan tebal 3D).
- Minion: lebar x0.78, kedalaman x1.25, tinggi x1.08 (tegak proporsional).
- Decimate agresif tanpa merusak siluet.
Sumber: GLB putih+COLOR_0 hasil bake 0.0.16 (warna tidak ganda)."""
import bpy, math, os, sys
ROOT = os.path.expanduser("~/workspace/roblox/hatch-a-dragon-simulator")
OUT = os.path.join(ROOT, "blender-v0018")
os.makedirs(OUT, exist_ok=True)
JOBS = []
for i in range(1, 7):
    JOBS.append((f"dragon{i}", f"{ROOT}/blender-dragons/v0017/dragon{i}.glb",
                 (0.92, 1.55, 1.0), 0.35))
JOBS.append(("minion", f"{ROOT}/blender-props/optimized/minion_decimated.glb",
             (0.78, 1.25, 1.08), 0.55))
JOBS.append(("minion_elite",
             f"{ROOT}/blender-props/optimized/minion_elite_decimated.glb",
             (0.78, 1.25, 1.08), 0.50))

for name, src, scale, ratio in JOBS:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    bpy.ops.object.select_all(action='SELECT')
    # reshape + putar wajah ke -Z Roblox (yaw 180 di Blender)
    for o in bpy.context.selected_objects:
        o.scale = (o.scale.x * scale[0], o.scale.y * scale[1],
                   o.scale.z * scale[2])
        o.location = (o.location.x * scale[0], o.location.y * scale[1],
                      o.location.z * scale[2])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bpy.ops.transform.rotate(value=math.pi, orient_axis='Z')
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    for m in bpy.data.materials:
        if m.use_nodes:
            for n in m.node_tree.nodes:
                if n.type == 'BSDF_PRINCIPLED':
                    n.inputs[0].default_value = (1, 1, 1, 1)
    tris = 0
    for o in list(bpy.context.scene.objects):
        if o.type != 'MESH':
            continue
        o.data = o.data.copy()
        mod = o.modifiers.new("dec", 'DECIMATE')
        mod.ratio = ratio
        bpy.ops.object.select_all(action='DESELECT')
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        try:
            bpy.ops.object.modifier_apply(modifier=mod.name)
        except Exception as e:
            print("decimate gagal", name, o.name, e)
        tris += sum(len(p.vertices) - 2 for p in o.data.polygons)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"),
                              export_texcoords=False)
    print("DONE", name, "tris~", tris)
print("ALL DONE")
