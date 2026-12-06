"""Regression checks for sealed ascent undersides and cave-floor wall seams."""
import bpy,bmesh,json,math
from pathlib import Path
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree

OUT=Path(__file__).resolve().parents[2]/'assets/Pompeii_Vast_Optimized'
manifest=json.loads((OUT/'Pompeii_Vast_Optimized_Manifest.json').read_text())
bpy.ops.wm.open_mainfile(filepath=str(OUT/'Pompeii_Vast_Optimized_Editable.blend'))
checks=[]
def check(name,ok,detail=''):
    checks.append(dict(name=name,passed=bool(ok),detail=detail))
    if not ok:print('FAIL',name,detail,flush=True)
def tree(objects):
    vs=[];fs=[]
    for o in objects:
        offset=len(vs);vs.extend(o.matrix_world@v.co for v in o.data.vertices)
        fs.extend(tuple(offset+i for i in f.vertices) for f in o.data.polygons)
    return BVHTree.FromPolygons(vs,fs)

sealed=[o for o in bpy.context.scene.objects if o.get('sealed_underpass') or o.get('sealed_cave_floor')]
check('Exactly four closed banks and eight sealed cave floors',len(sealed)==12)
for o in sealed:
    bm=bmesh.new();bm.from_mesh(o.data)
    check(o.name+' watertight',all(e.is_manifold for e in bm.edges))
    bm.free()
for key,prefix,suffix,edge in [('descent_routes','CAVE_','_NaturalDescent',11.8),('exit_routes','ESCAPE_','_RockFloor',12.8)]:
    for route in manifest[key]:
        geo=tree([bpy.data.objects[prefix+route['name']+suffix]])
        pts=[Vector(p) for p in route['points']]
        for i,(a,b) in enumerate(zip(pts,pts[1:])):
            delta=b-a;side=Vector((-delta.y,delta.x,0)).normalized()
            width=5 if key=='descent_routes' and i==0 else edge
            for fraction in (.05,.25,.5,.75,.95):
                for offset in (-width,0,width):
                    p=a.lerp(b,fraction)+side*offset
                    hit=geo.ray_cast(p+Vector((0,0,1.1)),Vector((0,0,-1)),2)
                    check(f'{key}/{route["name"]}/{i}/{fraction}/{offset} continuous floor to wall',
                          hit[0] is not None and abs(hit[0].z-p.z)<.8,str(hit[0]))
geo=tree([o for o in sealed if o.get('sealed_underpass')])
for probe in manifest['underpath_probes']:
    hit=geo.ray_cast(Vector(probe['start']),Vector(probe['direction']),probe['distance'])
    check(probe['name']+' underpath sealed',hit[0] is not None,str(hit[0]))
shell=bpy.data.objects['VOLCANO_HollowRockShell'];bm=bmesh.new();bm.from_mesh(shell.data)
check('Volcano shell watertight around fitted tunnel openings',all(e.is_manifold for e in bm.edges));bm.free()
geo=tree([shell])
for q,label in enumerate('ENWS'):
    rot=Matrix.Rotation(q*math.pi/2,3,'Z')
    for height in (44,47,50):
        hit=geo.ray_cast(rot@Vector((290,17,height)),rot@Vector((-1,0,0)),90)
        check(label+' unused rectangular exit gap closed at '+str(height),hit[0] is not None,str(hit[0]))
report=dict(passed=all(c['passed'] for c in checks),checks=checks,
    scope='Closed mesh topology; densely sampled cave floor strips to the wall joints; blocked access below all four ascent paths.')
(OUT/'Pompeii_Vast_SealsValidation.json').write_text(json.dumps(report,indent=2))
print('SEALS VALIDATION',report['passed'],len(checks),'checks',flush=True)
assert report['passed'],'Fix floor or underpath seal failures'
