"""Inspect supplied FBXs in a separate background Blender session without saving them."""
import bpy
import json
from pathlib import Path
from mathutils import Vector

assets = Path('C:/Users/Aidan/Desktop/PVP Game Assets')
for name, path in [('shooting-range', assets / 'CacheOut_ShootingRange/CacheOut_ShootingRange.fbx'),
                   ('shooting-range-collision', assets / 'CacheOut_ShootingRange/CacheOut_ShootingRange_Collision.fbx')]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(path))
    result = []
    for obj in bpy.context.scene.objects:
        if obj.type != 'MESH':
            continue
        corners = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
        result.append({'name': obj.name, 'position': list(obj.matrix_world.translation),
                       'min': [min(v[i] for v in corners) for i in range(3)],
                       'max': [max(v[i] for v in corners) for i in range(3)],
                       'materials': [slot.material.name if slot.material else '' for slot in obj.material_slots]})
    Path(f'tools/{name}-inspection.json').write_text(json.dumps(result, indent=2))
    print(name, 'meshes:', len(result))
