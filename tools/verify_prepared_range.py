"""Verify the exported earlier range's materials, triangle limits and source bounds."""
import bpy
import json
from pathlib import Path
from mathutils import Vector

root = Path(__file__).resolve().parents[1]
source = {entry['name']: entry for entry in json.loads((root / 'tools/new-range-inspection.json').read_text())}
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(root / 'assets/ShootingRangeNew_Prepared.fbx'))
records, bounds = [], {}
for obj in bpy.context.scene.objects:
    if obj.type != 'MESH':
        continue
    corners = [obj.matrix_world @ Vector(point) for point in obj.bound_box]
    low = [min(point[i] for point in corners) for i in range(3)]
    high = [max(point[i] for point in corners) for i in range(3)]
    used = {face.material_index for face in obj.data.polygons}
    assert len(used) == 1, (obj.name, 'mixed surface materials remain')
    obj.data.calc_loop_triangles()
    assert len(obj.data.loop_triangles) <= 20000, (obj.name, 'exceeds per-mesh triangle limit')
    name = obj.name.split('__')[0]
    assert name in source, (obj.name, 'unexpected source geometry')
    prior = bounds.setdefault(name, [low[:], high[:]])
    prior[0] = [min(a,b) for a,b in zip(prior[0],low)]
    prior[1] = [max(a,b) for a,b in zip(prior[1],high)]
    records.append({'name':obj.name, 'min':low, 'max':high, 'materials':[obj.material_slots[i].material.name for i in used]})
assert set(bounds) == set(source), 'a source mesh was lost during preparation'
for name, (low, high) in bounds.items():
    assert all(abs(a-b) < 0.005 for a,b in zip(low + high, source[name]['min'] + source[name]['max'])), (name, 'source bounds changed')
(root / 'tools/prepared-range-inspection.json').write_text(json.dumps(records, indent=2))
print(f'Verified {len(records)} exported meshes: single-material surfaces, triangle limits, all {len(source)} source bounds preserved.')
