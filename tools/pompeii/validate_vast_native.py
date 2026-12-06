"""Validate the collision geometry generated for Roblox, including doors and whole walking lanes."""
import bpy,bmesh,json,math,sys
from pathlib import Path
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
ROOT=Path(__file__).resolve().parents[2];OUT=ROOT/'assets/Pompeii_Vast_Optimized'
runtime='--runtime' in sys.argv
data=json.loads((OUT/('Pompeii_Vast_Optimized_RuntimeCollision.json' if runtime else 'Pompeii_Vast_Optimized_Collision.json')).read_text())
manifest=json.loads((OUT/'Pompeii_Vast_Optimized_Manifest.json').read_text())
bpy.ops.wm.open_mainfile(filepath=str(OUT/'Pompeii_Vast_Optimized.blend'))
inverse=Matrix(((1,0,0),(0,0,-1),(0,1,0)));verts=[];faces=[];owners=[];checks=[]
def add(vs,fs,name):
    offset=len(verts);verts.extend(vs);faces.extend(tuple(offset+i for i in f) for f in fs);owners.extend([name]*len(fs))
def check(name,ok,detail=''):
    checks.append(dict(name=name,passed=bool(ok),detail=detail))
    if not ok:print('FAIL',name,detail,flush=True)
for name,shape,size,cf in data['Boxes']:
    axes=Matrix((cf[3:6],cf[6:9],cf[9:12]));p=inverse@Vector(cf[:3]);rot=inverse@axes
    check(name+' valid collider transform',abs(axes.determinant()-1)<.0002 and all(.025<=s<=2048 for s in size))
    if shape=='Block':
        x,y,z=[v/2 for v in size];vs=[(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),(-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)]
        fs=[(0,3,2,1),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)]
    elif shape=='Wedge':
        x,y,z=[v/2 for v in size]
        vs=[(-x,-y,-z),(x,-y,-z),(-x,-y,z),(x,-y,z),(-x,y,z),(x,y,z)]
        fs=[(0,2,3,1),(2,4,5,3),(0,1,5,4),(0,4,2),(1,3,5)]
    elif shape=='Ball':
        n,m=12,8
        vs=[(math.sin(j*math.pi/m)*math.cos(i*math.tau/n)*size[0]/2,math.cos(j*math.pi/m)*size[1]/2,
            math.sin(j*math.pi/m)*math.sin(i*math.tau/n)*size[2]/2) for j in range(m+1) for i in range(n)]
        fs=[(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for j in range(m) for i in range(n)]
    else:
        n=128 if max(size)>500 else 32
        vs=[(x,math.cos(i*math.tau/n)*size[1]/2,math.sin(i*math.tau/n)*size[2]/2) for x in (-size[0]/2,size[0]/2) for i in range(n)]
        fs=[tuple(reversed(range(n))),tuple(range(n,n*2))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    add([p+rot@Vector(v) for v in vs],fs,name)
for name in data['Precise']+data['Hulls']:
    o=bpy.data.objects[name]
    if name in data['Hulls']:
        bm=bmesh.new()
        for v in o.data.vertices:bm.verts.new(o.matrix_world@v.co)
        bmesh.ops.convex_hull(bm,input=list(bm.verts));bm.verts.ensure_lookup_table();bm.verts.index_update()
        add([v.co.copy() for v in bm.verts],[tuple(v.index for v in f.verts) for f in bm.faces],name);bm.free()
    else:add([o.matrix_world@v.co for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons],name)
geo=BVHTree.FromPolygons(verts,faces)
floor_geo=BVHTree.FromPolygons(verts,[f for f,n in zip(faces,owners) if n.startswith(('descent_routes_','exit_routes_'))])
def describe(hit):return str(hit[0])+' '+(owners[hit[2]] if hit[2] is not None else '')
for key in ('ascent_routes','descent_routes','exit_routes'):
    for route in manifest[key]:
        pts=[Vector(p) for p in route['points']]
        for i in range(1,len(pts)-1,2):
            t=pts[i+1]-pts[i-1];side=Vector((-t.y,t.x,0)).normalized()
            for offset in (-2,0,2):
                p=pts[i]+side*offset;hit=geo.ray_cast(p+Vector((0,0,1.1)),Vector((0,0,-1)),2)
                check(f'{key}/{route["name"]}/{i}/{offset} floor',hit[0] is not None and abs(hit[0].z-p.z)<.8,describe(hit))
                hit=geo.ray_cast(p+Vector((0,0,.3)),Vector((0,0,1)),6.5)
                check(f'{key}/{route["name"]}/{i}/{offset} headroom',hit[0] is None,describe(hit))
        for i,(p,q) in enumerate(zip(pts,pts[1:])):
            for height in (1.5,5):
                delta=q-p;hit=geo.ray_cast(p+Vector((0,0,height)),delta.normalized(),delta.length-.02)
                check(f'{key}/{route["name"]}/{i} continuous passage {height}',hit[0] is None,describe(hit))
        if key=='descent_routes':
            p=pts[-1]+(pts[-1]-pts[-2]).normalized()*3;hit=geo.ray_cast(p+Vector((0,0,1)),Vector((0,0,-1)),25)
            check(route['name']+' safe one-way landing',hit[0] is not None and abs(hit[0].z-41)<.8,describe(hit))
if manifest.get('route_seals'):
    for probe in manifest['underpath_probes']:
        hit=geo.ray_cast(Vector(probe['start']),Vector(probe['direction']),probe['distance'])
        check(probe['name']+' underpath collision sealed',hit[0] is not None,describe(hit))
    for key,edge in (('descent_routes',11.8),('exit_routes',12.8)):
        for route in manifest[key]:
            pts=[Vector(p) for p in route['points']]
            for i,(a,b) in enumerate(zip(pts,pts[1:])):
                delta=b-a;side=Vector((-delta.y,delta.x,0)).normalized()
                width=5 if key=='descent_routes' and i==0 else edge
                for fraction in (.05,.25,.5,.75,.95):
                    for offset in (-width,width):
                        p=a.lerp(b,fraction)+side*offset
                        # Isolate the floor slabs: the wall's sloping foot can legitimately be higher.
                        hit=floor_geo.ray_cast(p+Vector((0,0,1.1)),Vector((0,0,-1)),2)
                        check(f'{key}/{route["name"]}/{i}/{fraction}/{offset} wall seam support',
                            hit[0] is not None and abs(hit[0].z-p.z)<.8,str(hit[0]))
for building in manifest['building_entrances']:
    p,q=[Vector(v) for v in building['points']];delta=q-p
    for height in (2,5.5):
        hit=geo.ray_cast(p+Vector((0,0,height)),delta.normalized(),delta.length)
        check(building['name']+' clear doors '+str(height),hit[0] is None,describe(hit))
for label in 'ENWS':
    p=bpy.data.objects['SPAWN_'+label+'_01'].location.copy();p.z=8
    hit=geo.ray_cast(p+Vector((0,0,.5)),Vector((0,0,1)),7)
    check(label+' spawn headroom',hit[0] is None,describe(hit))
    hit=geo.ray_cast(p+Vector((0,0,1)),Vector((0,0,-1)),2)
    check(label+' spawn floor',hit[0] is not None and abs(hit[0].z-8)<.3,describe(hit))
report=dict(passed=all(c['passed'] for c in checks),checks=checks,native_colliders=len(data['Boxes']),
    limitation='Native primitives verified; actual character behavior still requires Roblox Studio.' if runtime else 'Native primitives verified. Precise/Hull mesh collision is approximated by authored geometry; engine-generated collision and actual character behavior still require Roblox Studio.')
(OUT/('RuntimeValidation.json' if runtime else 'Pompeii_Vast_NativeValidation.json')).write_text(json.dumps(report,indent=2))
print('NATIVE VALIDATION',report['passed'],len(checks),'checks',flush=True)
assert report['passed'],'Fix collision clearance failures'
