"""Read the supplied FBX without altering the source asset."""
import bpy
import json
import sys
from pathlib import Path
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
source = args[0] if args else 'C:/Users/Aidan/Desktop/PVP Game Assets/ShootingRangeNew_Roblox.fbx'
output = args[1] if len(args) > 1 else 'C:/Users/Aidan/Desktop/Cache Out/tools/new-range-inspection.json'
bpy.ops.import_scene.fbx(filepath=source)
records = []
for obj in bpy.context.scene.objects:
    if obj.type != 'MESH':
        continue
    corners = [obj.matrix_world @ Vector(p) for p in obj.bound_box]
    records.append({'name': obj.name, 'position': list(obj.matrix_world.translation),
                    'min': [min(v[i] for v in corners) for i in range(3)],
                    'max': [max(v[i] for v in corners) for i in range(3)],
                    'materials': [slot.material.name if slot.material else '' for slot in obj.material_slots]})
Path(output).write_text(json.dumps(records, indent=2))
print('Inspected', len(records), 'new range meshes')
