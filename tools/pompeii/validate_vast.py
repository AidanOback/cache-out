"""Validate the separate vast edition and round-trip its exported FBX."""
import bpy, json, math, sys
from pathlib import Path
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

ROOT=Path(__file__).resolve().parents[2];OUT=ROOT/'assets/Pompeii_Vast'
STEM='Pompeii_Vast'
if '--optimized' in sys.argv:OUT=ROOT/'assets/Pompeii_Vast_Optimized';STEM='Pompeii_Vast_Optimized'
manifest=json.loads((OUT/(STEM+'_Manifest.json')).read_text());checks=[]
def check(name,ok,detail=''):
    checks.append(dict(name=name,passed=bool(ok),detail=detail))
    if not ok:print('FAIL',name,detail,flush=True)
bpy.ops.wm.open_mainfile(filepath=str(OUT/(STEM+'.blend')))
source={o.name:dict(position=o.matrix_world.translation.copy(),dimensions=o.dimensions.copy(),
    triangles=sum(len(p.vertices)-2 for p in o.data.polygons)) for o in bpy.context.scene.objects if o.type=='MESH'}
units=bpy.context.scene.unit_settings.scale_length
check('Authored route centerlines clear',manifest['geometry_passed'])
check('Map width expanded by 2.5',manifest['width_multiplier']==2.5)
check('Exactly four spawns',sum(n.startswith('SPAWN_') for n in source)==4)
check('No decorative relic placeholder',not any('VisualPlaceholder' in n for n in source))
check('Every mesh dimension below 2048 authored studs',all(max(v['dimensions'])<2048 for v in source.values()))
check('All meshes within conservative 10000 triangle budget',all(v['triangles']<10000 for v in source.values()))
check('Exactly sixteen large natural cover spires',len(manifest['cover_spires'])==16)
for key in ('ascent_routes','descent_routes','exit_routes'):
    routes=manifest[key];reference=[Vector(p) for p in routes[0]['points']]
    for q,route in enumerate(routes):
        rotation=Matrix.Rotation(-q*math.pi/2,3,'Z')
        error=max((rotation@Vector(p)-r).length for p,r in zip(route['points'],reference))
        check(key+' '+route['name']+' rotational symmetry',error<.002,str(error))
verts=[];faces=[]
for o in bpy.context.scene.objects:
    if o.type!='MESH' or o.get('collision_role')!='solid':continue
    offset=len(verts);verts.extend(o.matrix_world@v.co for v in o.data.vertices)
    faces.extend(tuple(offset+i for i in f.vertices) for f in o.data.polygons)
geo=BVHTree.FromPolygons(verts,faces)
for key in ('ascent_routes','descent_routes','exit_routes'):
    for route in manifest[key]:
        pts=[Vector(p) for p in route['points']]
        for i,(p,q) in enumerate(zip(pts,pts[1:])):
            delta=q-p
            for height in (1.5,5):
                hit=geo.ray_cast(p+Vector((0,0,height)),delta.normalized(),delta.length-.02)
                check(f'{key} {route["name"]} segment {i} visual clearance {height}',hit[0] is None,str(hit[0]))
        for i in range(2,len(pts)-2,3):
            tangent=pts[i+1]-pts[i-1];side=Vector((-tangent.y,tangent.x,0)).normalized()
            for offset in (-2,0,2):
                p=pts[i]+side*offset
                hit=geo.ray_cast(p+Vector((0,0,.4)),Vector((0,0,1)),6.5)
                check(f'{key} {route["name"]} lane {i}/{offset} headroom',hit[0] is None,str(hit[0]))
                hit=geo.ray_cast(p+Vector((0,0,1.1)),Vector((0,0,-1)),2)
                check(f'{key} {route["name"]} lane {i}/{offset} floor',hit[0] is not None and abs(hit[0].z-p.z)<.8,str(hit[0]))
        if key=='descent_routes':
            p=pts[-1];p+= (pts[-1]-pts[-2]).normalized()*3
            hit=geo.ray_cast(p+Vector((0,0,1)),Vector((0,0,-1)),25)
            check(route['name']+' clear lower drop landing',hit[0] is not None and abs(hit[0].z-41)<.8,str(hit[0]))

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system='METRIC';bpy.context.scene.unit_settings.scale_length=units
bpy.ops.import_scene.fbx(filepath=str(OUT/(STEM+'.fbx')),use_custom_normals=True)
objects={o.name:o for o in bpy.context.scene.objects if o.type=='MESH'}
check('FBX preserves every mesh name',set(objects)==set(source),f'{len(source)} source / {len(objects)} imported')
check('FBX preserves all positions and dimensions',all(n in objects and
    (objects[n].matrix_world.translation-s['position']).length<.025 and
    (objects[n].dimensions-s['dimensions']).length<.04 for n,s in source.items()))
check('One material per imported mesh',all(len(o.data.materials)==1 for o in objects.values()))
check('Every mesh has texture UVs',all(o.data.uv_layers for o in objects.values()))
if manifest.get('vertex_colors',True):check('Every mesh has vertex colors',all(o.data.color_attributes for o in objects.values()))
check('Embedded palette texture recovered',any(im.size[0]>=256 and im.size[1]>=256 for im in bpy.data.images))
check('FBX triangle count preserved',sum(len(o.data.polygons) for o in objects.values())==sum(s['triangles'] for s in source.values()))
check('All vertices finite',all(math.isfinite(c) for o in objects.values() for v in o.data.vertices for c in v.co))
report=dict(passed=all(c['passed'] for c in checks),checks=checks,fbx_bytes=(OUT/(STEM+'.fbx')).stat().st_size,
    blend_bytes=(OUT/(STEM+'.blend')).stat().st_size,mesh_count=len(objects),triangles=manifest['triangles'],
    limitation='Geometry and FBX round trip checked in Blender. Roblox cloud import and character physics still require a Studio playtest.')
(OUT/(STEM+'_Validation.json')).write_text(json.dumps(report,indent=2))
print('VAST VALIDATION',report['passed'],len(checks),'checks',flush=True)
assert report['passed'],'Fix vast asset validation failures'
