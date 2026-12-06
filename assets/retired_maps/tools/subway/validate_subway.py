"""Check exported geometry, walking routes, spawn protection and actual native collider shapes."""
import bpy,bmesh,json,math,collections
from pathlib import Path
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
OUT=Path(__file__).resolve().parents[2]/'assets/Abandoned_Subway'
manifest=json.loads((OUT/'Abandoned_Subway_Manifest.json').read_text());data=json.loads((OUT/'Abandoned_Subway_Collision.json').read_text())
checks=[]
def check(name,ok,detail=''):
    checks.append(dict(name=name,passed=bool(ok),detail=detail))
    if not ok:print('FAIL',name,detail,flush=True)
inverse=Matrix(((1,0,0),(0,0,-1),(0,1,0)));vs=[];fs=[];owners=[]
for name,shape,size,cf in data['Boxes']:
    axes=Matrix((cf[3:6],cf[6:9],cf[9:12]));p=inverse@Vector(cf[:3]);rot=inverse@axes
    check(name+' valid native transform',abs(axes.determinant()-1)<.0002 and all(.025<=s<2048 for s in size))
    x,y,z=[v/2 for v in size]
    if shape=='Wedge':
        vv=[(-x,-y,-z),(x,-y,-z),(-x,-y,z),(x,-y,z),(-x,y,z),(x,y,z)]
        ff=[(0,2,3,1),(2,4,5,3),(0,1,5,4),(0,4,2),(1,3,5)]
    else:
        vv=[(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),(-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)]
        ff=[(0,3,2,1),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)]
    offset=len(vs);vs.extend(p+rot@Vector(v) for v in vv);fs.extend(tuple(offset+i for i in f) for f in ff);owners.extend([name]*len(ff))
geo=BVHTree.FromPolygons(vs,fs)
def describe(hit):return str(hit[0])+' '+(owners[hit[2]] if hit[2] is not None else '')
for route in manifest['routes']:
    pts=[Vector(p) for p in route['points']]
    for segment,(a,b) in enumerate(zip(pts,pts[1:])):
        delta=b-a;side=Vector((-delta.y,delta.x,0)).normalized();count=math.ceil(delta.length/2)
        for offset in (-2,0,2):
            for j in range(count+1):
                p=a.lerp(b,j/count)+side*offset
                hit=geo.ray_cast(p+Vector((0,0,1.2)),Vector((0,0,-1)),2)
                check(f'{route["name"]}/{segment}/{j}/{offset} floor',hit[0] is not None and abs(hit[0].z-p.z)<.8,describe(hit))
                hit=geo.ray_cast(p+Vector((0,0,1)),Vector((0,0,1)),6)
                check(f'{route["name"]}/{segment}/{j}/{offset} headroom',hit[0] is None,describe(hit))
            for height in (1.2,3,5.5):
                hit=geo.ray_cast(a+side*offset+Vector((0,0,height)),delta.normalized(),delta.length)
                check(f'{route["name"]}/{segment}/{offset}/{height} continuous corridor',hit[0] is None,describe(hit))
spawns=[Vector(p) for p in manifest['spawns']]
check('All four spawns share the objective upper storey',len(spawns)==4 and all(abs(p.z-32.1)<.01 for p in spawns) and manifest['objective'][2]>32)
for i,a in enumerate(spawns):
    for j,b in enumerate(spawns[i+1:],i+1):
        delta=b-a;hit=geo.ray_cast(a+Vector((0,0,4)),delta.normalized(),delta.length)
        check(f'Spawn {i} to {j} direct fire blocked',hit[0] is not None,describe(hit))
for x,y,z in manifest['doors']:
    for dx in (-3,0,3):
        for height in (2,5.5,8):
            hit=geo.ray_cast(Vector((x+dx,y+(-3 if y<0 else 3),z+height)),Vector((0,1 if y<0 else -1,0)),6)
            check(f'Train door {x}/{y}/{dx}/{height} open',hit[0] is None,describe(hit))
for x in (-14,0,14):
    hit=geo.ray_cast(Vector((x,0,7)),Vector((0,0,-1)),6)
    check(f'Extraction uses middle car floor {x}',hit[2] is not None and owners[hit[2]]=='SUBWAY_ExtractionTrainFloor',describe(hit))
for stair in manifest['stairs']:
    for t in (.2,.5,.8):
        z=2+30*t;y=stair['sign']*(40+64*t)
        hit=geo.ray_cast(Vector((stair['x']-15,y,max(1,z/2))),Vector((1,0,0)),10)
        check(f'{stair["name"]}/{t} staircase underside closed',hit[0] is not None,describe(hit))

# Audit separate source object surfaces for coincident faces, and source floor mesh topology.
bpy.ops.wm.open_mainfile(filepath=str(OUT/'Abandoned_Subway_Editable.blend'))
verts=[];faces=[];names=[];samples=[]
for o in bpy.context.scene.objects:
    if o.type!='MESH' or o.get('marker'):continue
    if 'Floor' in o.name or o.name.startswith(('Platform_N','Platform_S','LowerTrackBed')):
        bm=bmesh.new();bm.from_mesh(o.data);check(o.name+' closed floor mesh',all(e.is_manifold for e in bm.edges));bm.free()
    offset=len(verts);verts.extend(o.matrix_world@v.co for v in o.data.vertices)
    normal=o.matrix_world.to_3x3().inverted().transposed()
    for p in o.data.polygons:
        faces.append(tuple(offset+i for i in p.vertices));names.append(o.name)
        if p.area>.2:samples.append((len(faces)-1,o.matrix_world@p.center,(normal@p.normal).normalized()))
tree=BVHTree.FromPolygons(verts,faces);overlap=collections.Counter()
for route in manifest['routes']:
    pts=[Vector(p) for p in route['points']]
    for segment,(a,b) in enumerate(zip(pts,pts[1:])):
        delta=b-a;side=Vector((-delta.y,delta.x,0)).normalized()
        for offset in (-2,0,2):
            for height in (1.2,5.5):
                hit=tree.ray_cast(a+side*offset+Vector((0,0,height)),delta.normalized(),delta.length)
                check(f'{route["name"]}/{segment}/{offset}/{height} visible route clearance',hit[0] is None,
                    names[hit[2]] if hit[2] is not None else '')
for index,p,n in samples:
    for point,normal,other,distance in tree.find_nearest_range(p,.018):
        if names[other]==names[index] or normal.dot(n)<.9999:continue
        overlap[tuple(sorted((names[other],names[index])))]+=1
audit=dict(sampled_faces=len(samples),pairs=[dict(objects=k,samples=v) for k,v in overlap.most_common()])
(OUT/'Coplanar_Audit.json').write_text(json.dumps(audit,indent=2))
check('No sampled near-coplanar object overlaps',not overlap,str(list(overlap.items())[:20]))

# FBX import round trip catches missing geometry, transforms, UV and budget violations.
bpy.ops.wm.open_mainfile(filepath=str(OUT/'Abandoned_Subway.blend'))
source={o.name:(o.matrix_world.translation.copy(),o.dimensions.copy(),sum(len(p.vertices)-2 for p in o.data.polygons)) for o in bpy.context.scene.objects if o.type=='MESH'}
check('Import uses fewer than 220 spatial meshes',len(source)<220)
check('All meshes below 10000 triangles',all(s[2]<10000 for s in source.values()))
check('All mesh dimensions below 2048',all(max(s[1])<2048 for s in source.values()))
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.scene.unit_settings.system='METRIC';bpy.context.scene.unit_settings.scale_length=.28
bpy.ops.import_scene.fbx(filepath=str(OUT/'Abandoned_Subway.fbx'))
objects={o.name:o for o in bpy.context.scene.objects if o.type=='MESH'}
check('FBX preserves every mesh',set(source)==set(objects))
check('FBX transforms preserved',all(n in objects and (objects[n].matrix_world.translation-s[0]).length<.025 and (objects[n].dimensions-s[1]).length<.04 for n,s in source.items()))
check('FBX triangles preserved',sum(len(o.data.polygons) for o in objects.values())==sum(s[2] for s in source.values()))
check('All gameplay markers preserved',all(n in objects for n in manifest['markers']))
check('Exactly four spawn anchors',sum(n.startswith('SUBWAY_SPAWN_') for n in objects)==4)
check('One material and texture UVs per mesh',all(len(o.data.materials)==1 and o.data.uv_layers for o in objects.values()))
check('Embedded 1024 atlas preserved',any(im.size[0]==1024 for im in bpy.data.images))
report=dict(passed=all(c['passed'] for c in checks),checks=checks,fbx_bytes=(OUT/'Abandoned_Subway.fbx').stat().st_size,
    mesh_count=len(source),triangles=manifest['triangles'],native_colliders=len(data['Boxes']),
    limitation='Authored geometry and native collision tested in Blender. Roblox character movement, import service and device performance require Studio playtesting.')
(OUT/'Validation.json').write_text(json.dumps(report,indent=2))
print('SUBWAY VALIDATION',report['passed'],len(checks),'checks',flush=True)
assert report['passed'],'Fix subway validation failures'
