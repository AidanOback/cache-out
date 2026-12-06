import bpy, bmesh
from pathlib import Path
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath='C:/Users/Aidan/Desktop/PVP Game Assets/ShootingRangeNew_Roblox_WideStairs.fbx')
for obj in bpy.context.scene.objects:
    name = obj.name.lower()
    if obj.type != 'MESH' or not any(key in name for key in ['deck','canopy','shell','fascia','rail']): continue
    if 'wide_step' in name: continue
    obj.data.calc_loop_triangles()
    up = sum(1 for f in obj.data.polygons if (obj.matrix_world.to_3x3() @ f.normal).z > .99)
    print(obj.name, 'triangles', len(obj.data.loop_triangles), 'top faces', up)
