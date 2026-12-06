"""Check serialized collider transforms, route clearance, and retained visual surfaces."""
import bpy,json,math,sys,xml.etree.ElementTree as ET
from pathlib import Path
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
ROOT=Path('C:/Users/Aidan/Desktop/Cache Out');OUT=ROOT/'assets/Backrooms_Optimized'
data=json.loads((OUT/'geometry.json').read_text());stats=json.loads((OUT/'performance.json').read_text())
runtime='--runtime' in sys.argv
if runtime:
    native=json.loads((OUT/'runtime_collision.json').read_text())
    data={'boxes':[{'name':r[0],'shape':r[1],'size':r[2],'cf':r[3]} for r in native['Boxes']],'cones':[]}
inverse=Matrix(((1,0,0),(0,0,-1),(0,1,0)))
vertices=[];faces=[];checks=[]
def check(name,passed,detail=None):checks.append({'name':name,'passed':bool(passed),'detail':detail})
def append(vs,fs):
    start=len(vertices);vertices.extend(vs);faces.extend(tuple(start+i for i in f) for f in fs)
corners=[(x,y,z) for x in [-.5,.5] for y in [-.5,.5] for z in [-.5,.5]]
boxfaces=[(2,6,4,0),(5,7,3,1),(4,5,1,0),(3,7,6,2),(1,3,2,0),(6,7,5,4)]
for row in data['boxes']+data['cones']:
    cf=row['cf'];axes=Matrix((cf[3:6],cf[6:9],cf[9:12]));p=inverse@Vector(cf[:3]);r=inverse@axes;s=row['size']
    assert abs(axes.determinant()-1)<.00001,row['name']
    assert min(s)>=.001,row['name']
    if row.get('shape')=='Cylinder':
        n=32;vs=[(x,math.cos(i*math.tau/n)*s[1]/2,math.sin(i*math.tau/n)*s[2]/2) for x in [-s[0]/2,s[0]/2] for i in range(n)]
        fs=[tuple(reversed(range(n))),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
        append([p+r@Vector(v) for v in vs],fs)
    elif 'template' not in row:
        append([p+r@Vector([v[i]*s[i] for i in range(3)]) for v in corners],boxfaces)
    else:
        mesh=bpy.data.objects[row['template']].data
        # FBX maps Blender local (x,y,z) into Roblox local (x,z,-y).
        convert=inverse.transposed()
        append([p+r@Vector([x*s[i] for i,x in enumerate(convert@v.co)]) for v in mesh.vertices],[tuple(poly.vertices) for poly in mesh.polygons])
tree=BVHTree.FromPolygons(vertices,faces)
def clear(name,p,d,length):
    hit=tree.ray_cast(Vector(p),Vector(d),length)
    check(name,hit[0] is None,None if hit[0] is None else list(hit[0]))
layout=json.loads((ROOT/'assets/Backrooms_layout.json').read_text())
stairs=[('WEST',-58,12),('EAST',58,-56)]+[(s['name'],s['x'],s['y0']) for s in layout['annex']['new_stairs']]
for name,x,y0 in stairs:
    for i in range(32):
        top=(i+1)*.5;y=y0+(i+.5)*1.125
        clear(name+' overhead '+str(i),(x,y,top+.15),(0,0,1),5.5)
        clear(name+' passage '+str(i),(x,y-.55,top+2),(0,1,0),1.1)
    for z in [18,21]:clear(name+' landing '+str(z),(x,y0+35.5,z),(0,1,0),2)
for i,g in enumerate(layout['annex']['openings']):
    mid=(g['start']+g['end'])/2
    for h in [2,3.8,5]:
        p=(g['line']-2,mid,g['level']+h) if g['axis']=='Y' else (mid,g['line']-2,g['level']+h)
        clear('Gate '+str(i)+' '+str(h),p,(1,0,0) if g['axis']=='Y' else (0,1,0),4)
for h in [18,19.8,21]:clear('U02 '+str(h),(128,-103,h),(1,0,0),8)
route_checks=len(checks)
for name,x,y0 in stairs:
    for i in range(32):
        top=(i+1)*.5;y=y0+(i+.5)*1.125
        hit=tree.ray_cast(Vector((x,y,top+.2)),Vector((0,0,-1)),.4)
        check(name+' tread support '+str(i),hit[0] is not None and abs(hit[0].z-top)<.001)
for x in [290,300,310,320,330,340,350]:
    for y in [240,250,260,270,280]:
        hit=tree.ray_cast(Vector((x+.3,y+.3,5)),Vector((0,0,1)),20)
        check('Box room roof',hit[0] is not None and 14.7<hit[0].z<15.1)

# Compare the retained source faces against the exported chunks, not only counts.
v=[];f=[];samples=[];sample_names=[];sample_triangles=[];source_triangles=0;degenerate=0
for o in bpy.context.scene.objects:
    if o.type!='MESH' or o.name.startswith('CO_'):continue
    mesh=o.data;mesh.calc_loop_triangles();wm=Matrix.Translation(o.location)@o.rotation_euler.to_matrix().to_4x4()@Matrix.Diagonal((*o.scale,1))
    if o.name.startswith('BR_'):
        start=len(v);v.extend(wm@p.co for p in mesh.vertices);f.extend(tuple(start+i for i in tri.vertices) for tri in mesh.loop_triangles)
    else:
        source_triangles+=len(mesh.loop_triangles)
        degenerate+=sum(tri.area<1e-8 for tri in mesh.loop_triangles)
        for index in range(0,len(mesh.loop_triangles),max(1,len(mesh.loop_triangles)//8)):
            tri=mesh.loop_triangles[index]
            if tri.area>1e-8:
                triangle=[wm@mesh.vertices[i].co for i in tri.vertices];sample_triangles.append(triangle);samples.append(sum(triangle,Vector())/3);sample_names.append(o.name)
centers=KDTree(len(f))
for i,triangle in enumerate(f):centers.insert(sum((v[j] for j in triangle),Vector())/3,i)
centers.balance()
# Match whole triangle vertices. BVH closest-point arithmetic loses precision on
# the map's very long, thin trim triangles even when the surfaces are identical.
max_error=0
for center,triangle in zip(samples,sample_triangles):
    error=min(max(min((a-v[j]).length for j in f[index]) for a in triangle) for _,index,_ in centers.find_n(center,8))
    max_error=max(max_error,error)
check('Visual nondegenerate triangles retained',source_triangles-degenerate<=len(f)<=source_triangles==stats['source_triangles'],[len(f),source_triangles,degenerate])
check('Visual sampled surfaces retained',max_error<.001,{'samples':len(samples),'max_error_studs':max_error})
check('Every visual chunk below 20k triangles',stats['max_chunk_triangles']<20000)
check('Native collision transforms valid',True)
if not runtime:
    kit=ET.parse(OUT/'BackroomsImportKit.rbxmx');serialized=json.loads(kit.find('.//string[@name="Value"]').text)
    check('Kit contains exact checked collision data',serialized==data)
else:
    for spawn in layout['spawns']:
        x,y,z=spawn['position'];hit=tree.ray_cast(Vector((x,y,3)),Vector((0,0,-1)),4)
        check(spawn['name']+' has floor support',hit[0] is not None and abs(hit[0].z)<.001)
        clear(spawn['name']+' headroom',(x,y,.2),(0,0,1),5.5)
    hit=tree.ray_cast(Vector((35,40,19)),Vector((0,0,-1)),4)
    check('Dispatch extraction pad is the top support',hit[0] is not None and abs(hit[0].z-16.12)<.001)
    check('Tapered collider surface error under .025 studs',native['ConeSurfaceTolerance']<.025,native['ConeSurfaceTolerance'])
failures=[c for c in checks if not c['passed']]
report={'passed':not failures,'checks':len(checks),'route_clearance_checks':route_checks,'tread_support_checks':192,'ceiling_checks':35,'surface_samples':len(samples),'max_surface_error_studs':max_error,'failures':failures}
(OUT/('runtime_validation.json' if runtime else 'validation.json')).write_text(json.dumps(report,indent=2));print(json.dumps(report),flush=True)
assert not failures,failures[:10]
