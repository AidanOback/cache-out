"""Ray-check all six stairs and the newly opened annex connections in the live scene."""
import bpy,json
from pathlib import Path
from mathutils import Vector
ROOT=Path('C:/Users/Aidan/Desktop/Cache Out');OUT=ROOT/'assets';data=json.loads((OUT/'Backrooms_layout.json').read_text());checks=[]
previous={c.name:c.hide_viewport for c in bpy.data.collections}
for c in bpy.data.collections:c.hide_viewport=False
bpy.context.view_layer.update();deps=bpy.context.evaluated_depsgraph_get()
def check(name,start,direction,distance):
    hit,loc,normal,idx,obj,mat=bpy.context.scene.ray_cast(deps,Vector(start),Vector(direction),distance=distance)
    checks.append({'name':name,'clear':not hit,'obstacle':obj.name if hit else None})
stairs=[('WEST',-58,12),('EAST',58,-56)]+[(s['name'],s['x'],s['y0']) for s in data['annex']['new_stairs']]
for name,x,y0 in stairs:
    for i in range(32):
        top=(i+1)*.5;y=y0+(i+.5)*1.125
        check(name+' overhead '+str(i+1),(x,y,top+.15),(0,0,1),5.5)
        check(name+' passage '+str(i+1),(x,y-.55,top+2),(0,1,0),1.1)
    for z in [18,21]:check(name+' upper landing '+str(z),(x,y0+35.5,z),(0,1,0),2)
for i,g in enumerate(data['annex']['openings']):
    mid=(g['start']+g['end'])/2
    for h in [2,3.8,5]:
        pos=(g['line']-2,mid,g['level']+h) if g['axis']=='Y' else (mid,g['line']-2,g['level']+h)
        direction=(1,0,0) if g['axis']=='Y' else (0,1,0);check('Annex gate '+str(i)+' height '+str(h),pos,direction,4)
for h in [18,19.8,21]:check('U02 repaired opening '+str(h),(128,-103,h),(1,0,0),8)
for c in bpy.data.collections:c.hide_viewport=previous[c.name]
result={'checks':len(checks),'failures':[c for c in checks if not c['clear']],'passed':all(c['clear'] for c in checks)}
(OUT/'Backrooms_expansion_clearance.json').write_text(json.dumps(result,indent=2));print(json.dumps(result))
