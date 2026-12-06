import bpy,json
from collections import Counter
from mathutils import Matrix,Vector
source=Counter();target=Counter();owners={}
for o in bpy.context.scene.objects:
    if o.type!='MESH' or o.name.startswith('CO_'):continue
    wm=Matrix.Translation(o.location)@o.rotation_euler.to_matrix().to_4x4()@Matrix.Diagonal((*o.scale,1));o.data.calc_loop_triangles()
    for t in o.data.loop_triangles:
        key=tuple(sorted(tuple(round(x,3) for x in wm@o.data.vertices[i].co) for i in t.vertices))
        if o.name.startswith('BR_'):target[key]+=1
        else:source[key]+=1;owners[key]=o.name
missing=source-target
print(json.dumps({'missing':sum(missing.values()),'extra':sum((target-source).values()),'objects':Counter(owners[k] for k in missing),'examples':[(owners[k],k,n) for k,n in list(missing.items())[:20]]}),flush=True)
