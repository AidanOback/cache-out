"""Rasterized player-clearance connectivity for the expanded two-storey map."""
import json, math, heapq
from pathlib import Path
from collections import deque
ROOT=Path(__file__).resolve().parents[1]; OUT=ROOT/'assets'
data=json.loads((OUT/'Backrooms_layout.json').read_text()); annex=data['annex']; report={}; walks={}; distances={}
for level in [0,16]:
    floor=set()
    for f in data['floors']:
        if f['level']!=level:continue
        a,b,c,d=f['rect']; floor.update((x,y) for x in range(int(a//2),int(c//2)) for y in range(int(b//2),int(d//2)))
    blocked=set()
    for s in data['solids']:
        x,y,z=s['position'];w,d,h=s['size']
        if z+h/2<=level+.25 or z-h/2>=level+5.4 or s.get('role')=='Walkable':continue
        a=math.radians(s.get('yaw',0)); ca=math.cos(a);sa=math.sin(a);rx=abs(ca)*w/2+abs(sa)*d/2+1.25;ry=abs(sa)*w/2+abs(ca)*d/2+1.25
        for ix in range(math.floor((x-rx-1)/2),math.ceil((x+rx-1)/2)+1):
            for iy in range(math.floor((y-ry-1)/2),math.ceil((y+ry-1)/2)+1):
                xx=ix*2+1-x;yy=iy*2+1-y
                if abs(xx*ca+yy*sa)<w/2+1.25 and abs(-xx*sa+yy*ca)<d/2+1.25:blocked.add((ix,iy))
    walk=floor-blocked; walks[level]=walk
    if level==0: goals=[p for p in walk if math.hypot(p[0]*2+3,p[1]*2+1)<7]
    else:goals=[min(walk,key=lambda p:math.hypot(p[0]*2+1-35,p[1]*2+1-40))]
    dist={p:0 for p in goals}; queue=[(0,p) for p in goals];heapq.heapify(queue)
    while queue:
        dd,p=heapq.heappop(queue)
        if dd!=dist[p]:continue
        for dx,dy in [(1,0),(-1,0),(0,1),(0,-1),(1,1),(1,-1),(-1,1),(-1,-1)]:
            q=(p[0]+dx,p[1]+dy)
            if q not in walk or (dx and dy and ((p[0]+dx,p[1]) not in walk or (p[0],p[1]+dy) not in walk)):continue
            nd=dd+2*math.hypot(dx,dy)
            if nd<dist.get(q,1e20):dist[q]=nd;heapq.heappush(queue,(nd,q))
    distances[level]=dist
    report[str(level)]={'floor_area_studs2':len(floor)*4,'free_samples':len(walk),'connected_samples':len(dist),'isolated_samples':len(walk)-len(dist),'connected_percent':round(len(dist)/len(walk)*100,2)}
room_checks=[]
for r in annex['rooms']:
    level=r['center'][2];a,b,c,d=r['bounds']
    inside=[p for p in walks[level] if a+1<p[0]*2+1<c-1 and b+1<p[1]*2+1<d-1];connected=[p for p in inside if p in distances[level]]
    room_checks.append({'room':r['name'],'reachable':bool(connected),'connected_free_percent':round(len(connected)/len(inside)*100,2) if inside else 0,'theme':r['theme'],'props':r['prop_count']})
spawn_checks=[]
for s in data['spawns']:
    x,y,z=s['position'];p=((x-1)//2,(y-1)//2);d=distances[0].get(p)
    spawn_checks.append({'name':s['name'],'distance':round(d,2) if d is not None else None,'walk_seconds':round(d/18,2) if d is not None else None})
stairs=[]
for s in annex['new_stairs']:
    x,y=s['x'],s['y0']; ends=[]
    for level,yy in [(0,y-4),(16,y+40)]:
        p=min(distances[level],key=lambda p:math.hypot(p[0]*2+1-x,p[1]*2+1-yy));gap=math.hypot(p[0]*2+1-x,p[1]*2+1-yy)
        ends.append({'level':level,'nearest_reachable_gap':round(gap,2),'reachable':gap<5})
    stairs.append({'name':s['name'],'ends':ends})
# Check the actual furniture bounds, including objects assigned to neighboring rooms.
intrusions=[]
for r in annex['rooms']:
    if r['theme'] not in {'empty','tiny_box'}:continue
    a,b,c,d=r['bounds'];level=r['center'][2]
    for s in data['solids']:
        if s.get('role')!='Furniture' or s.get('level')!=level:continue
        x,y,z=s['position'];w,h,zz=s['size']
        if x+w/2>a+.5 and x-w/2<c-.5 and y+h/2>b+.5 and y-h/2<d-.5 and z+zz/2>level and z-zz/2<level+15:
            intrusions.append({'room':r['name'],'prop':s['name']})
result={'levels':report,'rooms':room_checks,'all_rooms_reachable':all(r['reachable'] for r in room_checks),'spawns':spawn_checks,'spawn_spread_studs':round(max(s['distance'] for s in spawn_checks if s['distance'] is not None)-min(s['distance'] for s in spawn_checks if s['distance'] is not None),2),'stairs':stairs,'empty_room_intrusions':intrusions,'courtyard_preserved':annex['courtyard_preserved'],'note':'Two-stud grid, player radius 1.25, avatar clearance 5.4. Conservative furniture bounding boxes can create isolated pockets. Runtime movement and collision fidelity still require Studio tests.'}
(OUT/'Backrooms_expansion_validation.json').write_text(json.dumps(result,indent=2))
print(json.dumps({k:v for k,v in result.items() if k!='rooms'},indent=2))
print('Unreachable rooms:',[r['room'] for r in room_checks if not r['reachable']])

# Standalone vector floor plans make the two levels and scale readable.
from xml.sax.saxutils import escape
colors={'empty':'#c4c1a0','tiny_box':'#eac572','doors':'#b17472','pile':'#a78966','archive':'#95a8a0','cubicles':'#8c9faa','phased':'#b39abe'}
for level in [0,16]:
    svg=['<svg xmlns="http://www.w3.org/2000/svg" width="1440" height="1320" viewBox="-390 -344 780 715">','<rect x="-390" y="-344" width="780" height="715" fill="#171e20"/>']
    svg.append(f'<text x="-366" y="-316" fill="#efeadc" font-family="sans-serif" font-size="14">RECORDS ANNEX / LEVEL {"00" if level==0 else "01"}</text>')
    for f in data['floors']:
        if f['level']!=level:continue
        a,b,c,d=f['rect'];svg.append(f'<rect x="{a}" y="{-d}" width="{c-a}" height="{d-b}" fill="#646b61"/>')
    for r in annex['rooms']:
        if r['center'][2]!=level:continue
        a,b,c,d=r['bounds'];color=colors.get(r['theme'],'#b1ad87');label=r['name'].split(' / ')[0]
        svg.append(f'<rect x="{a}" y="{-d}" width="{c-a}" height="{d-b}" fill="{color}" fill-opacity=".7" stroke="#e5e2cb" stroke-width=".45"/>')
        svg.append(f'<text x="{a+3}" y="{-d+7}" fill="#fff7dc" font-family="sans-serif" font-size="5">{escape(label)}</text>')
    svg.append('<rect x="-40" y="-30" width="80" height="68" fill="#537754" stroke="#c8ddaa" stroke-width="1"/>')
    svg.append('<text x="-30" y="5" fill="#ffffdd" font-family="sans-serif" font-size="5">ITEM COURTYARD</text>')
    for s in annex['new_stairs']:
        x,y=s['x'],s['y0'];svg.append(f'<rect x="{x-6}" y="{-y-36}" width="12" height="36" fill="#d8b55b"/>')
    svg.append('<path d="M -356 330 h 80" stroke="#eee4ca" stroke-width="2"/><text x="-356" y="344" fill="#eee4ca" font-family="sans-serif" font-size="7">80 STUDS / ONE COURTYARD WIDTH</text>')
    svg.append('<text x="-356" y="362" fill="#c7c5b4" font-family="sans-serif" font-size="6">720 x 612 overall extent | 24-stud main halls | 20-stud upstairs halls | 16-stud links</text></svg>')
    (OUT/f'Backrooms_level_{level:02}_plan.svg').write_text('\n'.join(svg),encoding='utf-8')
