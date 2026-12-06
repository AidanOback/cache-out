import bpy, json
from mathutils import Vector
from pathlib import Path
root = Path(__file__).resolve().parents[1]
assets = Path('C:/Users/Aidan/Desktop/PVP Game Assets')
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(assets/'city1_before_optimization.fbx'))
manifest = json.loads((assets/'city1_optimization_validation.json').read_text())['source_manifest']
rows = []
for group, names in manifest.items():
    if any(key in group for key in ('STREET', 'FLOOR 00', 'ROAD', 'FOUNDATION')):
        for name in names:
            o = bpy.data.objects.get(name)
            if o:
                points=[o.matrix_world@Vector(p) for p in o.bound_box]
                rows.append(dict(group=group, name=name, bounds=[(min(p[i] for p in points),max(p[i] for p in points)) for i in range(3)], vertices=len(o.data.vertices), polygons=len(o.data.polygons),
                    position=list(o.matrix_world.translation), materials=[(m.name,list(m.diffuse_color)) for m in o.data.materials]))
(root/'tools/city-cleanup-inspection.json').write_text(json.dumps(rows,indent=2))
