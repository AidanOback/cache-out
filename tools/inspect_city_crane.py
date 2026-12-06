import bpy
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath='C:/Users/Aidan/Desktop/PVP Game Assets/city1_before_optimization.fbx')
for obj in bpy.context.scene.objects:
    if obj.type != 'MESH' or not any(obj.name.startswith(s) for s in ['Crane tower chord','Crane boom chord','Crane slewing','Extraction stair rail']): continue
    points=[obj.matrix_world@Vector(v) for v in obj.bound_box]
    points=[Vector((-v.x,v.z,v.y)) for v in points]
    print(obj.name,'min',[round(min(v[i] for v in points),3) for i in range(3)],'max',[round(max(v[i] for v in points),3) for i in range(3)])
