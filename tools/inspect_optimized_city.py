"""Inspect the optimized source without modifying it; fixtures use Roblox's Y-up coordinates."""
import bpy
import json
from pathlib import Path
from mathutils import Vector

root = Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath='C:/Users/Aidan/Desktop/PVP Game Assets/city1.fbx')
records = []
for obj in bpy.context.scene.objects:
    if obj.type != 'MESH':
        continue
    corners = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    corners = [Vector((c.x, c.z, -c.y)) for c in corners]
    low = [min(c[i] for c in corners) for i in range(3)]
    high = [max(c[i] for c in corners) for i in range(3)]
    records.append(dict(name=obj.name, center=[(a+b)/2 for a,b in zip(low,high)], size=[b-a for a,b in zip(low,high)]))
(root / 'tools/optimized-city-inspection.json').write_text(json.dumps(records, indent=2))
for r in records:
    if r['name'].startswith(('SPAWN', 'BASE', 'OBJECTIVE ITEM', 'EXTRACTION STAIRS')):
        print(r)
print('Optimized city meshes:', len(records))
