"""Validate the actual generated helper's native transforms and critical movement surfaces."""
import bpy, json, re, math
from pathlib import Path
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
OUT=Path(__file__).resolve().parents[2]/'assets/Pompeii_Island'
data=json.loads((OUT/'Pompeii_NativeGeometry.json').read_text())
native,precise=data['Boxes'],data['Precise']
bpy.ops.wm.open_mainfile(filepath=str(OUT/'Pompeii_Island_Revision3.blend'))
inverse=Matrix(((1,0,0),(0,0,-1),(0,1,0)))
verts=[];faces=[];checks=[]
def check(name,condition,detail=''):
    checks.append(dict(check=name,passed=bool(condition),detail=detail))
    if not condition:print('FAIL',name,detail,flush=True)
def add(vs,fs):
    offset=len(verts);verts.extend(vs);faces.extend(tuple(i+offset for i in f) for f in fs)
bad_rotations=[]
for name,shape,size,cf in native:
    axes=Matrix((cf[3:6],cf[6:9],cf[9:12]));p=inverse@Vector(cf[:3]);rot=inverse@axes
    if abs(axes.determinant()-1)>.0001:bad_rotations.append(name)
    if shape=='Block':
        x,y,z=[v/2 for v in size]
        vs=[(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),(-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)]
        fs=[(0,3,2,1),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)]
    elif shape=='Wedge':
        x,y,z=[v/2 for v in size]
        vs=[(-x,-y,-z),(-x,-y,z),(-x,y,z),(x,-y,-z),(x,-y,z),(x,y,z)]
        fs=[(0,2,1),(3,4,5),(0,1,4,3),(1,2,5,4),(2,0,3,5)]
    elif shape=='Ball':
        n=12;m=8
        vs=[(math.sin(j*math.pi/m)*math.cos(i*math.tau/n)*size[0]/2,
             math.cos(j*math.pi/m)*size[1]/2,math.sin(j*math.pi/m)*math.sin(i*math.tau/n)*size[2]/2) for j in range(m+1) for i in range(n)]
        fs=[(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for j in range(m) for i in range(n)]
    else:
        n=48
        vs=[(x,math.cos(i*math.tau/n)*size[1]/2,math.sin(i*math.tau/n)*size[2]/2)
            for x in (-size[0]/2,size[0]/2) for i in range(n)]
        fs=[tuple(reversed(range(n))),tuple(range(n,n*2))]
        fs.extend((i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n))
    add([p+rot@Vector(v) for v in vs],fs)
for name in precise:
    o=bpy.data.objects[name]
    add([o.matrix_world@v.co for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons])
geo=BVHTree.FromPolygons(verts,faces)
check('Native transforms are proper rotations',not bad_rotations,str(bad_rotations))
check('Native collider dimensions valid',all(all(.025<=s<=2048 for s in row[2]) for row in native))
manifest=json.loads((OUT/'Pompeii_Manifest.json').read_text())
def walkpoint(name,p):
    p=Vector(p)
    hit=geo.ray_cast(p+Vector((0,0,1.5)),Vector((0,0,-1)),3)
    check(name+' support',hit[0] is not None and abs(hit[0].z-p.z)<.8,str(hit[0]))
    hit=geo.ray_cast(p+Vector((0,0,.25)),Vector((0,0,1)),7)
    check(name+' headroom',hit[0] is None,str(hit[0]))
for spawn in manifest['spawns']:walkpoint(spawn['name'],spawn['position'])
for route in manifest['ascent_routes']:
    for i in range(2,79,4):walkpoint('Ascent '+route['name']+' '+str(i),route['points'][i])
for route in manifest['descent_routes']:
    for i in range(1,len(route['points'])-1,2):walkpoint('Inner cave '+route['name']+' '+str(i),route['points'][i])
    angle='ENWS'.index(route['name'])*math.pi/2
    rotated=[Matrix.Rotation(-angle,3,'Z')@Vector(p) for p in route['points']]
    baseline=manifest['descent_routes'][0]['points']
    check('Identical rotated descent '+route['name'],all((p-Vector(b)).length<.0001 for p,b in zip(rotated,baseline)))
    end=Vector(route['points'][-1]);endangle=math.atan2(end.y,end.x)
    beyond=Vector((26.5*math.cos(endangle+.12),26.5*math.sin(endangle+.12),45))
    hit=geo.ray_cast(beyond,Vector((0,0,-1)),30)
    check('One-way descent drop '+route['name'],hit[0] is not None and abs(hit[0].z-28)<.5 and 46-hit[0].z>=17.5,str(hit[0]))
for q,label in enumerate('ENWS'):
    a=q*math.pi/2
    for r in (34,44,54,64,74,84,91,108,118):walkpoint('Grotto '+label+' '+str(r),(r*math.cos(a),r*math.sin(a),28))
    direction=Vector((math.cos(a),math.sin(a),0))
    hit=geo.ray_cast(direction*33+Vector((0,0,32)),direction,87)
    check(label+' grotto has no blocking end wall',hit[0] is None,str(hit[0]))
    hit=geo.ray_cast(direction*123+Vector((0,0,27)),Vector((0,0,-1)),30)
    check(label+' exit drops to outside ground',hit[0] is not None and hit[0].z<10,str(hit[0]))
report=dict(passed=all(c['passed'] for c in checks),native_parts=len(native),precise_meshes=len(precise),checks=checks)
(OUT/'Pompeii_CollisionValidation.json').write_text(json.dumps(report,indent=2))
print('COLLISION VALIDATION',report['passed'],len(checks),'checks',flush=True)
assert report['passed'], 'Generated collision does not preserve critical routes'
