"""Check the saved scene and exported FBX in an isolated Blender process."""
import bpy, json, math
from pathlib import Path
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'assets'/'Pompeii_Island'
bpy.ops.wm.open_mainfile(filepath=str(OUT/'Pompeii_Island_Revision3.blend'))
source={o.name:dict(position=o.matrix_world.translation.copy(),dimensions=o.dimensions.copy(),
                   triangles=sum(len(p.vertices)-2 for p in o.data.polygons))
        for o in bpy.context.scene.objects if o.type=='MESH'}
units=bpy.context.scene.unit_settings.scale_length
assert all(math.isfinite(c) for o in bpy.context.scene.objects for c in o.matrix_world.translation)
required=[f'SPAWN_{side}_01' for side in 'ENWS']
required+=['EXTRACTION_Trigger','OBJECTIVE_ExtractionItem','SCALE_20_STUDS','VOLCANO_HollowRockShell',
           'CAVERN_LowerFloor','EXTRACTION_CentralPlatform','BOAT_A_Hull','BOAT_B_Hull']
required += ['POMPEII_REVISION_3']
assert all(name in source for name in required), str([name for name in required if name not in source])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system='METRIC'
bpy.context.scene.unit_settings.scale_length=units
bpy.ops.import_scene.fbx(filepath=str(OUT/'Pompeii_Island_Revision3.fbx'),use_custom_normals=True)
objects={o.name:o for o in bpy.context.scene.objects if o.type=='MESH'}
checks=[]
def check(name,condition,detail=''):
    checks.append(dict(check=name,passed=bool(condition),detail=detail))
check('All mesh names preserved',set(objects)==set(source),f'{len(source)} source / {len(objects)} imported')
check('Fewer than 180 upload meshes',len(objects)<180,str(len(objects)))
check('Exactly four spawn markers',sum(n.startswith('SPAWN_') for n in objects)==4)
check('One material per upload mesh',all(len(o.data.materials)==1 for o in objects.values()))
for name in required:
    check(name+' preserved',name in objects)
    if name in objects:
        delta=(objects[name].matrix_world.translation-source[name]['position']).length
        size_delta=(objects[name].dimensions-source[name]['dimensions']).length
        check(name+' transform preserved',delta<.01 and size_delta<.02,f'position delta {delta}, dimensions delta {size_delta}')
check('All imported meshes have UVs',all(o.data.uv_layers for o in objects.values()))
check('All imported meshes have vertex colors',all(o.data.color_attributes for o in objects.values()))
check('No mesh exceeds 10000 triangles',all(len(o.data.polygons)<10000 for o in objects.values()))
check('Embedded texture recovered',any(im.size[0]>=256 and im.size[1]>=256 for im in bpy.data.images))
check('Triangle count preserved',sum(len(o.data.polygons) for o in objects.values())==sum(s['triangles'] for s in source.values()))
report=dict(passed=all(c['passed'] for c in checks),checks=checks,fbx_bytes=(OUT/'Pompeii_Island_Revision3.fbx').stat().st_size,
            blend_bytes=(OUT/'Pompeii_Island_Revision3.blend').stat().st_size,mesh_count=len(objects))
(OUT/'Pompeii_ExportValidation.json').write_text(json.dumps(report,indent=2))
for c in checks:
    if not c['passed']:print('FAIL',c)
print('EXPORT VALIDATION',report['passed'],len(checks),'checks',flush=True)
assert report['passed'], 'FBX round trip failed'
