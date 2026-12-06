import bpy,json,collections
from pathlib import Path
rows=[]
for c in bpy.data.collections:
    objects=[o for o in c.objects if o.type=='MESH']
    rows.append({'collection':c.name,'objects':len(objects),'vertices':sum(len(o.data.vertices) for o in objects),'triangles':sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in objects)})
result={'file':bpy.data.filepath,'collections':rows,'roles':dict(collections.Counter(o.get('CollisionRole','none') for o in bpy.context.scene.objects if o.type=='MESH')),'prop_types':dict(collections.Counter(o.get('PropType') for o in bpy.context.scene.objects if o.get('PropType'))),'examples':[{'name':o.name,'type':o.type,'props':dict(o.items()),'materials':[m.name if m else None for m in o.data.materials]} for o in bpy.context.scene.objects if o.type=='MESH'][:12]}
Path('C:/Users/Aidan/Desktop/Cache Out/tools/backrooms-performance-before.json').write_text(json.dumps(result,indent=2))
