import bpy,json
from pathlib import Path
from mathutils import Vector
states={c.name:c.hide_viewport for c in bpy.data.collections}
for c in bpy.data.collections:c.hide_viewport=False
bpy.context.view_layer.update();dg=bpy.context.evaluated_depsgraph_get();rows=[]
for x in [290,300,310,320,330,340,350]:
    for y in [240,250,260,270,280]:
        hit,p,n,i,o,m=bpy.context.scene.ray_cast(dg,Vector((x+.3,y+.3,5)),Vector((0,0,1)),distance=40)
        rows.append({'point':[x,y],'hit':o.name if hit else None,'z':round(p.z,3) if hit else None})
for c in bpy.data.collections:c.hide_viewport=states[c.name]
failures=[r for r in rows if r['z'] is None or not 14.7<r['z']<15.1]
result={'checks':len(rows),'failures':failures,'rays':rows}
Path('C:/Users/Aidan/Desktop/Cache Out/assets/Backrooms_ceiling_coverage.json').write_text(json.dumps(result,indent=2))
assert not failures,failures
