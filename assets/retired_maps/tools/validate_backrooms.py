"""Inspect saved geometry, route connectivity, stair thresholds, and clearance."""
import bpy, json, math, heapq
from pathlib import Path
from mathutils import Vector
ROOT=Path('C:/Users/Aidan/Desktop/Cache Out')
data=json.loads((ROOT/'assets/Backrooms_layout.json').read_text())
solids=data['solids']; ground=set()
for f in data['floors']:
    if f['level']!=0: continue
    x1,y1,x2,y2=f['rect']
    ground.update((x,y) for x in range(x1//2,x2//2) for y in range(y1//2,y2//2))
source=(ROOT/'tools/build_backrooms.py').read_text()
exec(source[source.index('def blocked(x,y):'):source.index('spawn_regions=')])
unreachable=sorted(walk-set(dist))
checks=[]
deps=bpy.context.evaluated_depsgraph_get()
if bpy.context.scene.get('CourtyardReferenceApplied'):
    for label,x,y,dx,dy in [('WEST',-42,-16,1,0),('EAST',42,12,-1,0),('SOUTH',14,-40,0,1),('NORTH',-16,32,0,-1)]:
        for z in [2,5]:
            hit,loc,normal,idx,obj,matrix=bpy.context.scene.ray_cast(deps,Vector((x,y,z)),Vector((dx,dy,0)),distance=4)
            checks.append({'name':'Courtyard '+label+' entry '+str(z),'clear':not hit,'obstacle':obj.name if hit else None})
    hit,loc,normal,idx,obj,matrix=bpy.context.scene.ray_cast(deps,Vector((0,-5,6)),Vector((0,0,1)),distance=70)
    checks.append({'name':'Courtyard 68-stud ceiling','clear':bool(hit and abs(loc.z-68)<.1),'obstacle':obj.name if hit else None})
# Cast across both upper thresholds at torso/head heights.
for label,x,y in [('WEST',-58,48),('EAST',58,-20)]:
    for z in [18,21]:
        hit,loc,normal,idx,obj,matrix=bpy.context.scene.ray_cast(deps,Vector((x,y-.5,z)),Vector((0,1,0)),distance=2)
        checks.append({'name':label+' upper threshold '+str(z),'clear':not hit,'obstacle':obj.name if hit else None})
for label,x,y0 in [('WEST',-58,12),('EAST',58,-56)]:
    for j in range(32):
        top=(j+1)*.5; y=y0+(j+.5)*1.125
        hit,loc,normal,idx,obj,matrix=bpy.context.scene.ray_cast(deps,Vector((x,y,top+.15)),Vector((0,0,1)),distance=5.5)
        checks.append({'name':label+' stair headroom '+str(j+1),'clear':not hit,'obstacle':obj.name if hit else None})
        hit,loc,normal,idx,obj,matrix=bpy.context.scene.ray_cast(deps,Vector((x,y-.55,top+2)),Vector((0,1,0)),distance=1.1)
        checks.append({'name':label+' stair passage '+str(j+1),'clear':not hit,'obstacle':obj.name if hit else None})
upper=set()
for f in data['floors']:
    if f['level']!=16: continue
    x1,y1,x2,y2=f['rect']; upper.update((x,y) for x in range(x1//2,x2//2) for y in range(y1//2,y2//2))
def blocked_upper(p):
    x,y=2*p[0]+1,2*p[1]+1
    for s in solids:
        if s['position'][2]-s['size'][2]/2>=21.5 or s['position'][2]+s['size'][2]/2<16.3: continue
        a=math.radians(-s['yaw']); dx=x-s['position'][0]; dy=y-s['position'][1]
        if abs(dx*math.cos(a)-dy*math.sin(a))<s['size'][0]/2+1.25 and abs(dx*math.sin(a)+dy*math.cos(a))<s['size'][1]/2+1.25: return True
    return False
uwalk={p for p in upper if not blocked_upper(p)}; target=min(uwalk,key=lambda p:math.hypot(2*p[0]+1-35,2*p[1]+1-40))
udist={target:0}; queue=[(0,target)]
while queue:
    d,p=heapq.heappop(queue)
    if d!=udist[p]: continue
    for dx,dy in [(1,0),(-1,0),(0,1),(0,-1),(1,1),(1,-1),(-1,1),(-1,-1)]:
        q=(p[0]+dx,p[1]+dy)
        if q not in uwalk or (dx and dy and ((p[0]+dx,p[1]) not in uwalk or (p[0],p[1]+dy) not in uwalk)): continue
        nd=d+2*math.hypot(dx,dy)
        if nd<udist.get(q,1e9): udist[q]=nd; heapq.heappush(queue,(nd,q))
extract_routes=[]
for label,x,base,landing in [('WEST',-58,9,51),('EAST',58,-59,-17)]:
    lower=min(dist,key=lambda p:math.hypot(2*p[0]+1-x,2*p[1]+1-base))
    higher=min(udist,key=lambda p:math.hypot(2*p[0]+1-x,2*p[1]+1-landing))
    assert math.hypot(2*higher[0]+1-x,2*higher[1]+1-landing)<3
    length=dist[lower]+math.hypot(36,16)+6+udist[higher]
    extract_routes.append({'via':label,'approximate_studs':round(length,2),'walking_seconds_at_18':round(length/18,2)})
result={'unreachable_ground_cells':unreachable,'unreachable_upper_cells':len(uwalk-set(udist)),'clearance_checks':len(checks),'failed_checks':[c for c in checks if not c['clear']],'extraction_routes':extract_routes,'spawn_route_spread_studs':data['validation']['spawn_distance_spread']}
(ROOT/'assets/Backrooms_validation.json').write_text(json.dumps(result,indent=2))
assert not result['failed_checks'] and not unreachable and not result['unreachable_upper_cells'], result
print(json.dumps(result))
