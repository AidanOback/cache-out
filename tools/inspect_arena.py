"""Read the supplied FBX in a temporary Blender process; do not modify the asset."""
import bpy
import json
from pathlib import Path
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=r"C:\Users\Aidan\Desktop\Roblox Game Assets\roblox_arena_forest2.fbx")
objects = []
for obj in bpy.context.scene.objects:
    if obj.type != 'MESH':
        continue
    corners = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
    objects.append({"name": obj.name, "position": list(obj.matrix_world.translation),
                    "min": [min(v[i] for v in corners) for i in range(3)],
                    "max": [max(v[i] for v in corners) for i in range(3)]})
Path("tools/arena-inspection.json").write_text(json.dumps(objects, indent=2))
for obj in objects:
    if any(word in obj['name'].lower() for word in ['spawn', 'center', 'ground', 'floor', 'extract', 'objective', 'boundary']):
        print(json.dumps(obj))
print('MESH COUNT:', len(objects))
