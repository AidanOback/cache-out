"""Find near-coplanar faces belonging to different objects before optimization."""
import bpy,json,collections,sys
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
root=Path(__file__).resolve().parents[2];out=root/'assets/Pompeii_Vast'
stem='Pompeii_Vast'
if '--optimized' in sys.argv:out=root/'assets/Pompeii_Vast_Optimized';stem='Pompeii_Vast_Optimized'
bpy.ops.wm.open_mainfile(filepath=str(out/(stem+'_Editable.blend')))
verts=[];faces=[];owners=[];samples=[]
for o in bpy.context.scene.objects:
    if o.type!='MESH' or o.get('collision_role')=='marker':continue
    offset=len(verts);transform=o.matrix_world.copy();verts.extend(transform@v.co for v in o.data.vertices)
    normals=transform.to_3x3().inverted().transposed()
    for p in o.data.polygons:
        faces.append(tuple(offset+i for i in p.vertices));owners.append(o.name)
        if p.area>1:
            samples.append((len(faces)-1,transform@p.center,(normals@p.normal).normalized()))
tree=BVHTree.FromPolygons(verts,faces);pairs=collections.Counter();examples={}
for index,p,n in samples:
    for hit,normal,other,distance in tree.find_nearest_range(p,.018):
        if other==index or owners[other]==owners[index] or normal.dot(n)<.9999:continue
        key=tuple(sorted((owners[other],owners[index])))
        pairs[key]+=1;examples[key]=list(p)
report=[dict(objects=k,samples=count,position=examples[k]) for k,count in pairs.most_common()]
filename='Coplanar_Audit_After.json' if '--optimized' in sys.argv else 'Coplanar_Audit_Before.json'
(out/filename).write_text(json.dumps(dict(passed=not report,near_coplanar_pairs=len(report),sampled_faces=len(samples),
    proximity_studs=.018,pairs=report,scope='Sampled face centers across different source objects; this does not prove every possible camera angle is artifact-free.'),indent=2))
print('COPLANAR PAIRS',len(report),flush=True)
for row in report[:65]:print(row,flush=True)
