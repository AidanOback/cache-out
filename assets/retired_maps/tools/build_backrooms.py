"""Author the live Backrooms Blender scene. One Blender unit = one Roblox stud."""
import bpy, math, random, json, heapq
from pathlib import Path
from mathutils import Vector

ROOT = Path('C:/Users/Aidan/Desktop/Cache Out')
OUT = ROOT / 'assets'
scene = bpy.context.scene
assert Path(bpy.data.filepath).name == 'Backrooms.blend', 'Open the intended Backrooms file first.'
assert not scene.get('CourtyardReferenceApplied'), 'This file has the courtyard reference revision. Edit it in place; do not rebuild the old office hall over it.'
backup = OUT / 'Backrooms_before_build.blend'
if not backup.exists():
    bpy.ops.wm.save_as_mainfile(filepath=str(backup), copy=True)
for obj in list(scene.objects):
    bpy.data.objects.remove(obj, do_unlink=True)
for col in list(bpy.data.collections):
    if col.users == 0 or col.name == 'Collection' or col.name[:2] in {'01','02','03','04','05','06','07','08','09','10'}:
        bpy.data.collections.remove(col)

def collection(name):
    c = bpy.data.collections.new(name); scene.collection.children.link(c); return c
C = {k: collection(k) for k in ['01 Ground structure', '02 Panelwork', '03 Tactical cover', '04 Upper extraction', '05 Ceiling - toggle for cutaway', '06 Fluorescents', '07 Office details', '08 Wayfinding', '09 Gameplay markers', '10 Cameras']}
def material(name, color, noise=0, emission=0):
    m = bpy.data.materials.new(name); m.diffuse_color = (*color,1); m.use_nodes=True
    n=m.node_tree.nodes; p=n.get('Principled BSDF'); p.inputs['Base Color'].default_value=(*color,1); p.inputs['Roughness'].default_value=.82
    if noise:
        tex=n.new('ShaderNodeTexNoise'); tex.inputs['Scale'].default_value=noise; tex.inputs['Detail'].default_value=2
        bump=n.new('ShaderNodeBump'); bump.inputs['Strength'].default_value=.17; bump.inputs['Distance'].default_value=.06
        m.node_tree.links.new(tex.outputs['Fac'],bump.inputs['Height']); m.node_tree.links.new(bump.outputs['Normal'],p.inputs['Normal'])
    if emission:
        p.inputs['Emission Color'].default_value=(*color,1); p.inputs['Emission Strength'].default_value=emission
    return m
M={
 'wall':material('Warm chalk - painted gypsum',(.66,.635,.53),28),
 'panel':material('Yellowed office panels',(.73,.70,.60),42),
 'trim':material('Putty aluminum',(.30,.32,.29)),
 'dark':material('Charcoal hardware',(.055,.067,.064)),
 'floor':material('Worn sand vinyl',(.37,.355,.29),55),
 'floor2':material('Replacement vinyl',(.43,.414,.34),48),
 'carpet':material('Archive carpet',(.24,.275,.25),85),
 'ceiling':material('Acoustic ceiling',(.61,.60,.53),70),
 'amber':material('Records ochre',(.59,.36,.09)),
 'blue':material('Services desaturated blue',(.16,.33,.38)),
 'green':material('Dispatch green',(.22,.38,.29)),
 'red':material('Accounts oxblood',(.42,.20,.16)),
 'lamp':material('Fluorescent warm white',(.92,1,.72),emission=5),
 'cyan':material('Extraction indicator',(.22,.83,.68),emission=2),
 'white':material('Sign lettering',(.88,.87,.75)),
}
solids=[]; floors=[]; rng=random.Random(84021)
verts=[(-.5,-.5,-.5),(-.5,-.5,.5),(-.5,.5,-.5),(-.5,.5,.5),(.5,-.5,-.5),(.5,-.5,.5),(.5,.5,-.5),(.5,.5,.5)]
faces=[(0,4,6,2),(1,3,7,5),(0,1,5,4),(2,6,7,3),(0,2,3,1),(4,5,7,6)]
def box(name, pos, size, mat='wall', group='01 Ground structure', yaw=0, solid=False):
    mesh=bpy.data.meshes.new(name); mesh.from_pydata([(x*size[0],y*size[1],z*size[2]) for x,y,z in verts],[],faces); mesh.materials.append(M[mat])
    o=bpy.data.objects.new(name,mesh); C[group].objects.link(o); o.location=pos; o.rotation_euler.z=math.radians(yaw)
    o['CollisionRole']='Solid' if solid else 'Visual'; o['RobloxStudsPerUnit']=1
    if solid: solids.append({'name':name,'position':list(pos),'size':list(size),'yaw':yaw})
    return o
def text(name, body, pos, size=1.3, mat='white', rotation=(90,0,0)):
    d=bpy.data.curves.new(name,'FONT'); d.body=body; d.size=size; d.extrude=.006; d.space_character=1.12
    o=bpy.data.objects.new(name,d); C['08 Wayfinding'].objects.link(o); o.location=pos; o.rotation_euler=tuple(math.radians(v) for v in rotation); d.materials.append(M[mat]); return o
def rect(cells,x1,y1,x2,y2):
    for x in range(int(x1//2),int(x2//2)):
        for y in range(int(y1//2),int(y2//2)): cells.add((x,y))
def passage(cells,a,b,width=12):
    rect(cells,min(a[0],b[0])-width/2,min(a[1],b[1])-width/2,max(a[0],b[0])+width/2,max(a[1],b[1])+width/2)
ground=set(); rect(ground,-40,-38,40,38)
routes=[ [(-40,-16),(-58,-16),(-58,-40),(-74,-40)], [(-16,38),(-16,54),(-40,54),(-40,70)], [(40,12),(58,12),(58,-20),(74,-20)], [(14,-38),(14,-54),(42,-54),(42,-70)] ]
for route in routes:
    for a,b in zip(route,route[1:]): passage(ground,a,b)
for a,b in [((-74,-70),(74,-70)),((74,-70),(74,70)),((74,70),(-74,70)),((-74,70),(-74,-70)),((-74,12),(-58,12)),((42,-54),(58,-54))]: passage(ground,a,b)
# Irregular rooms interrupt repetition, without becoming compulsory dead ends.
for r in [(-80,-52,-62,-30),(-50,52,-30,76),(62,-32,80,-8),(30,-76,52,-60),(-28,44,-6,62),(46,0,64,26),(-64,-36,-48,-10),(6,-62,30,-44),(-66,6,-50,20),(50,-70,66,-46),(-64,12,-52,48)]: rect(ground,*r)
upper=set(); rect(upper,-64,50,64,62); rect(upper,52,-20,64,62); rect(upper,18,30,52,50); rect(upper,30,48,42,54); rect(upper,50,34,56,46); rect(upper,-64,48,-52,54)

def merged_rows(cells):
    remaining=set(cells)
    while remaining:
        x,y=min(remaining,key=lambda v:(v[1],v[0])); end=x
        while (end+1,y) in remaining: end+=1
        top=y
        while all((i,top+1) in remaining for i in range(x,end+1)): top+=1
        for i in range(x,end+1):
            for j in range(y,top+1): remaining.remove((i,j))
        yield (2*x,2*y,2*(end+1),2*(top+1))
def build_level(cells,z,group,prefix):
    for i,(x1,y1,x2,y2) in enumerate(merged_rows(cells)):
        o=box(f'{prefix} floor slab {i}',((x1+x2)/2,(y1+y2)/2,z-.35),(x2-x1,y2-y1,.7),'floor',group,solid=True); o['CollisionRole']='Walkable'
        floors.append({'level':z,'rect':[x1,y1,x2,y2]})
    boundaries={}
    for x,y in cells:
        for dx,dy in [(1,0),(-1,0),(0,1),(0,-1)]:
            if (x+dx,y+dy) in cells: continue
            axis='Y' if dx else 'X'; line=2*(x+(dx>0)) if dx else 2*(y+(dy>0)); start=2*y if dx else 2*x
            boundaries.setdefault((axis,line,dx,dy),[]).append(start)
    for (axis,line,dx,dy),starts in boundaries.items():
        starts.sort(); runs=[]; a=last=starts[0]
        for t in starts[1:]:
            if t>last+2: runs.append((a,last+2)); a=t
            last=t
        runs.append((a,last+2))
        if prefix=='L00' and axis=='X' and -56<line<-20:
            clipped=[]
            for a,b in runs:
                if b<=52 or a>=64: clipped.append((a,b))
                else:
                    if a<52: clipped.append((a,52))
                    if b>64: clipped.append((64,b))
            runs=clipped
        for a,b in runs:
            if prefix=='L01' and axis=='X' and ((line==48 and a==-64 and b==-52) or (line==-20 and a==52 and b==64)):
                continue  # Open upper stair thresholds, with no header at player height.
            length=b-a; pos=(line,(a+b)/2,z+7.5) if dx else ((a+b)/2,line,z+7.5); size=(.65,length,15) if dx else (length,.65,15)
            box(f'{prefix} wall {axis} {line} {a}',pos,size,'wall',group,solid=True)
            for h,thick,mat in [(.35,.7,'trim'),(3.8,.12,'trim'),(14.6,.22,'trim')]:
                p=(line-dx*.37,(a+b)/2,z+h) if dx else ((a+b)/2,line-dy*.37,z+h)
                sz=(.1,length,thick) if dx else (length,.1,thick)
                box(f'{prefix} continuous reveal',p,sz,mat,'02 Panelwork')
            count=max(1,round(length/4))
            for j in range(count):
                mid=a+(j+.5)*length/count
                p=(line-dx*.36,mid,z+8.9) if dx else (mid,line-dy*.36,z+8.9)
                sz=(.08,length/count-.12,10.3) if dx else (length/count-.12,.08,10.3)
                box(f'{prefix} repetitive panel',p,sz,'panel','02 Panelwork')
build_level(ground,0,'01 Ground structure','L00')
build_level(upper,16,'04 Upper extraction','L01')

# Batched vinyl quads keep the repeating floor economical.
for cells,z,prefix in [(ground,0,'Ground'),(upper,16,'Upper')]:
    vv=[]; ff=[]; mi=[]
    for x,y in sorted(cells):
        k=len(vv); gap=.018; vv.extend([(2*x+gap,2*y+gap,z+.015),(2*x+2-gap,2*y+gap,z+.015),(2*x+2-gap,2*y+2-gap,z+.015),(2*x+gap,2*y+2-gap,z+.015)])
        ff.append((k,k+1,k+2,k+3)); mi.append(1 if rng.random()<.16 else 0)
    mesh=bpy.data.meshes.new(prefix+' vinyl tiles'); mesh.from_pydata(vv,[],ff)
    for m in ['floor','floor2']: mesh.materials.append(M[m])
    for p,i in zip(mesh.polygons,mi): p.material_index=i
    ob=bpy.data.objects.new(prefix+' mismatched vinyl tiles',mesh); C['02 Panelwork'].objects.link(ob)

# Broken ring of cover. High screens interrupt cross-map fire; low pieces allow peeks.
cover=[(-23,-17,13,2,6,-7),(-26,9,2,15,10,0),(-12,23,17,2,6,6),(14,20,2,14,11,-8),(25,3,13,2,6,0),(18,-20,2,13,9,9),(-3,-24,12,2,5,0),(-6,7,9,2,5,-12)]
for i,(x,y,w,d,h,ang) in enumerate(cover):
    box(f'Cover {i+1:02} offset partition',(x,y,h/2),(w,d,h),'wall','03 Tactical cover',ang,True)
    box('Partition aluminum cap',(x,y,h+.08),(w+.12,d+.12,.16),'trim','03 Tactical cover',ang)
for i,(x,y) in enumerate([(-30,-28),(-29,26),(29,26),(29,-27),(-8,-9),(8,10)]):
    box(f'Structural column {i+1}',(x,y,7.5),(2.2,2.2,15),'wall','03 Tactical cover',solid=True)
    box('Column protective plinth',(x,y,.7),(2.5,2.5,1.4),'trim','03 Tactical cover',solid=True)
    box('Column number plate',(x,y-1.13,8),(1.6,.08,1.3),'dark','08 Wayfinding')
    text('Column number',f'{i+1:02}',(x-.59,y-1.19,7.65),.8)

for x,y,ang in [(-19,-28,0),(-31,18,90),(26,16,0),(7,28,0),(29,-14,90),(-50,55,0)]:
    box('Steel office cabinet',(x,y,2.3),(6,2.6,4.6),'green','03 Tactical cover',ang,True)
    for h in [1,2.1,3.3]:
        # Cosmetic fronts follow the cabinet rotation.
        a=math.radians(ang)
        def local(xx,yy): return (x+xx*math.cos(a)-yy*math.sin(a),y+xx*math.sin(a)+yy*math.cos(a))
        px,py=local(0,-1.33); box('Drawer seam',(px,py,h),(5.8,.035,.06),'dark','07 Office details',ang)
        px,py=local(0,-1.39); box('Recessed pull',(px,py,h+.45),(1.1,.09,.14),'trim','07 Office details',ang)

# Two enclosed stair approaches, with continuous solid guards and 0.5-stud risers.
for label,x,y0 in [('WEST',-58,12),('EAST',58,-56)]:
    for j in range(32):
        top=(j+1)*.5
        box(f'{label} stair {j+1:02}',(x,y0+(j+.5)*1.125,top/2),(10,1.125,top),'wall','04 Upper extraction',solid=True)
        box('Stair nosing',(x,y0+(j+1)*1.125-.06,top+.012),(10,.12,.025),'amber','07 Office details')
    for side in [-1,1]:
        # Full-height sidewalls prevent jump shortcuts from the combat hall.
        box(label+' stairwell wall',(x+side*5.65,y0+18,15.5),(.7,36,31),'wall','04 Upper extraction',solid=True)
        a=Vector((x+side*4.9,y0,3.3)); b=Vector((a.x,y0+36,19.3)); delta=b-a
        o=box(label+' handrail',(a+b)/2,(.14,.14,delta.length),'trim','07 Office details'); o.rotation_euler=delta.to_track_quat('Z','Y').to_euler()
    text(label+' stairs label','DISPATCH / 01',(x-4,y0+1,.04),.85,'amber',(0,0,0))

# The objective is immediate to recognize, yet exposed from several cover pockets.
box('Item island plinth',(-2,0,.35),(7,7,.7),'dark','03 Tactical cover',solid=True)
box('Contested records pedestal',(-2,0,1.55),(3,2.4,2.4),'amber','03 Tactical cover',solid=True)
box('Extract item case',(-2,0,3.05),(2.8,1.8,.6),'dark','07 Office details')
for x in [-3,-1]: box('Case latch',(x,-.93,3.08),(.2,.09,.28),'amber','07 Office details')
for x,y,w,d in [(-2,-4,9,.16),(-2,4,9,.16),(-6.5,0,.16,8),(2.5,0,.16,8)]: box('Item amber perimeter',(x,y,.04),(w,d,.04),'amber','08 Wayfinding')
text('Objective floor label','RECORDS / 00',(-7,-7,.05),1.2,'amber',(0,0,0))
box('Extraction inset pad',(35,40,16.06),(12,10,.12),'green','04 Upper extraction')
for x,y,w,d in [(35,35,12,.15),(35,45,12,.15),(29,40,.15,10),(41,40,.15,10)]: box('Extraction luminous edge',(x,y,16.15),(w,d,.06),'cyan','08 Wayfinding')
box('Dispatch terminal',(20,42,19),(2,5,6),'dark','04 Upper extraction',solid=True)
for x,y,w,d in [(24,50,12,.7),(46,50,12,.7),(52,33,.7,6),(52,47,.7,6)]:
    box('Dispatch controlled entrance wall',(x,y,23.5),(w,d,15),'wall','04 Upper extraction',solid=True)
box('Dispatch interior partial cover',(44,43,18.5),(6,1,5),'wall','04 Upper extraction',solid=True)
box('Dispatch north doorway header',(35,50,28.5),(10,.7,5),'wall','04 Upper extraction',solid=True)
box('Dispatch mounted signboard',(35,49.53,28),(25,.16,3.2),'dark','08 Wayfinding')
box('Terminal screen',(21.04,42,20),(.06,3.5,2),'cyan','07 Office details')
text('Dispatch wall sign','01 / DISPATCH',(24,49.42,27.2),1.7)
text('Extraction floor label','EXTRACTION',(29,38,16.17),1,'white',(0,0,0))
# Off-kilter door in a shallow, visible recess; decorative door cannot be mistaken for a route.
box('Impossible door recess',(-37,29,6),(.12,6,12),'dark','07 Office details')
door=box('Sealed door tilted in its own frame',(-36.83,29,5.1),(.18,4.7,9.5),'green','07 Office details'); door.rotation_euler.x=math.radians(9)
text('Sealed door floor warning','SEALED',(-36,26,.04),.8,'amber',(0,0,90))
for x,y,ang,color,label in [(-38,-16,90,'amber','A / RECORDS'),(-16,36,0,'blue','B / SERVICES'),(38,12,-90,'green','C / DISPATCH'),(14,-36,180,'red','D / ACCOUNTS')]:
    # Color bars and floor legends mark each hub entrance without blocking it.
    box('Entrance threshold '+label,(x,y,.04),(10,.32,.08),color,'08 Wayfinding',ang)
    text('Entrance legend '+label,label,(x-3,y-2,.07),.9,color,(0,0,ang))

# Roofs remain separate for editing. Stair volumes need full double-height headroom.
roof_ground={p for p in ground if not (-64<=2*p[0]<-52 and 12<=2*p[1]<50) and not (52<=2*p[0]<64 and -56<=2*p[1]<-20)}
for cells,z in [(roof_ground,15.25),(upper,31.25)]:
    for i,(x1,y1,x2,y2) in enumerate(merged_rows(cells)):
        box('Acoustic ceiling slab',((x1+x2)/2,(y1+y2)/2,z),(x2-x1,y2-y1,.4),'ceiling','05 Ceiling - toggle for cutaway')
for x,y in [(-58,30),(58,-38)]: box('Stairwell roof',(x,y,31.25),(12,36,.4),'ceiling','05 Ceiling - toggle for cutaway')
for x in range(-40,41,4): box('Suspended ceiling grid',(x,0,15.015),(.045,76,.055),'trim','05 Ceiling - toggle for cutaway')
for y in range(-38,39,4): box('Suspended ceiling cross grid',(0,y,15.015),(80,.045,.055),'trim','05 Ceiling - toggle for cutaway')
def lamp(x,y,z,angle=0,energy=700):
    box('Fluorescent metal tray',(x,y,z),(1.35,7,.22),'dark','06 Fluorescents',angle)
    for offset in [-.34,.34]:
        a=math.radians(angle); box('Twin fluorescent diffuser',(x+offset*math.cos(a),y+offset*math.sin(a),z-.16),(.22,6.4,.13),'lamp','06 Fluorescents',angle)
    d=bpy.data.lights.new('Fluorescent pool','AREA'); d.energy=energy; d.shape='RECTANGLE'; d.size=5.5; d.size_y=1.2; d.color=(1,.94,.73)
    o=bpy.data.objects.new('Fluorescent pool',d); C['06 Fluorescents'].objects.link(o); o.location=(x,y,z-.3); o.rotation_euler.z=math.radians(angle)
for x in [-32,-16,0,16,32]:
    for y in [-28,-10,8,26]: lamp(x+(1.7 if y==8 else 0),y,14.65,4 if (x==0 and y==8) else 0,950)
for x,y in [(-58,-34),(-53,-16),(-74,-62),(-74,-8),(-74,36),(-64,70),(-40,70),(-16,70),(12,70),(42,70),(74,60),(74,36),(74,10),(74,-20),(74,-48),(60,-70),(32,-70),(4,-70),(-26,-70),(-52,-70),(-16,52),(-38,54),(58,12),(58,-10),(14,-54),(40,-54)]: lamp(x,y,14.6,90,600)
for x,y in [(-58,52),(-36,56),(-12,56),(12,56),(36,56),(58,52),(58,28),(58,4),(58,-16),(29,40),(45,40),(-58,30),(58,-38)]: lamp(x,y,30.6,90,800)
# Suspended ducts reinforce the office scale, high above all player routes.
for x in [-36,36]:
    box('Return air duct',(x,0,13.8),(2.8,66,1.15),'trim','07 Office details')
    for y in range(-30,31,6): box('Duct collar',(x,y,13.8),(2.96,.12,1.28),'dark','07 Office details')

# Clearance-aware floor navigation (radius 1.25 studs), with diagonal corner checks.
def blocked(x,y):
    for s in solids:
        if s['position'][2]-s['size'][2]/2>=5 or s['position'][2]+s['size'][2]/2<.3: continue
        if s['name'].startswith('L00 floor') or (s['name'].startswith(('WEST stair ','EAST stair ')) and s['name'][-2:].isdigit()): continue
        a=math.radians(-s['yaw']); dx=x-s['position'][0]; dy=y-s['position'][1]
        xx=dx*math.cos(a)-dy*math.sin(a); yy=dx*math.sin(a)+dy*math.cos(a)
        if abs(xx)<s['size'][0]/2+1.25 and abs(yy)<s['size'][1]/2+1.25: return True
    return False
walk={p for p in ground if not blocked(p[0]*2+1,p[1]*2+1)}
goals=[p for p in walk if math.hypot(p[0]*2+3,p[1]*2+1)<7]
dist={p:0 for p in goals}; queue=[(0,p) for p in goals]; heapq.heapify(queue)
while queue:
    d,p=heapq.heappop(queue)
    if d!=dist[p]: continue
    for dx,dy in [(1,0),(-1,0),(0,1),(0,-1),(1,1),(1,-1),(-1,1),(-1,-1)]:
        q=(p[0]+dx,p[1]+dy)
        if q not in walk or (dx and dy and ((p[0]+dx,p[1]) not in walk or (p[0],p[1]+dy) not in walk)): continue
        nd=d+2*math.hypot(dx,dy)
        if nd<dist.get(q,1e9): dist[q]=nd; heapq.heappush(queue,(nd,q))
spawn_regions=[(-79,-51,-65,-31),(-49,62,-31,75),(65,-31,79,-9),(31,-75,51,-63)]
spawns=[]
for i,(x1,y1,x2,y2) in enumerate(spawn_regions):
    candidates=[p for p in dist if x1<=p[0]*2+1<=x2 and y1<=p[1]*2+1<=y2]
    assert candidates, ('Unreachable spawn region',i)
    p=min(candidates,key=lambda p:abs(dist[p]-90)); x,y=p[0]*2+1,p[1]*2+1
    spawns.append({'name':f'SPAWN_{i+1:02}','position':[x,y,3],'distance_to_item_approach':round(dist[p],2),'walk_seconds_at_18':round(dist[p]/18,2)})
    box('Spawn entry mat',(x,y,.06),(5,5,.12),['amber','blue','green','red'][i],'08 Wayfinding')
    text('Spawn floor designation',f'ENTRY / {i+1:02}',(x-2.2,y-1,.14),.62,'white',(0,0,0))
def marker(name,pos,role):
    o=bpy.data.objects.new(name,None); C['09 Gameplay markers'].objects.link(o); o.location=pos; o.empty_display_type='CUBE'; o.empty_display_size=2; o['Role']=role; o['ServerAuthoritative']=True
for s in spawns: marker(s['name'],s['position'],'PlayerSpawn')
marker('OBJECTIVE_Records',(-2,0,3.5),'ExtractItem'); marker('EXTRACT_Dispatch',(35,40,19),'ExtractionZone')
assert max(s['distance_to_item_approach'] for s in spawns)-min(s['distance_to_item_approach'] for s in spawns)<6, spawns

def camera(name,pos,target,lens=24,ortho=None):
    d=bpy.data.cameras.new(name); o=bpy.data.objects.new(name,d); C['10 Cameras'].objects.link(o); o.location=pos; o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler(); d.lens=lens; d.clip_end=1200
    if ortho: d.type='ORTHO'; d.ortho_scale=ortho
    return o
overview=camera('CAM_01 Architectural cutaway',(178,-210,220),(0,0,4),ortho=242)
camera('CAM_02 Combat hall',(-33,-3,5.2),(9,4,6),22)
camera('CAM_03 Dispatch',(45,33,21.2),(25,46,22),20)
camera('CAM_04 Floor plan',(0,0,280),(0,0,0),ortho=188)
scene.camera=overview; scene.render.engine='CYCLES'; scene.cycles.samples=32; scene.cycles.use_denoising=True
scene.render.resolution_x=1600; scene.render.resolution_y=1300; scene.render.resolution_percentage=100
scene.world.use_nodes=True; scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.19,.21,.24,1); scene.world.node_tree.nodes['Background'].inputs[1].default_value=.3
scene.view_settings.view_transform='AgX'; scene.unit_settings.system='NONE'
scene['Map']='CACHE OUT / RECORDS ANNEX'; scene['Scale']='1 Blender unit = 1 Roblox stud'; scene['Flow']='L00 contested records -> perimeter -> either stairwell -> L01 dispatch'
scene['Note']='Markers are authoring metadata. Roblox server logic must bind objectives after import.'
# Open the live file in a readable cutaway; render scripts restore ceilings for interiors.
C['05 Ceiling - toggle for cutaway'].hide_viewport=True
for a in bpy.context.screen.areas:
    if a.type=='VIEW_3D':
        a.spaces.active.region_3d.view_distance=215; a.spaces.active.region_3d.view_location=(0,0,0); a.spaces.active.region_3d.view_rotation=overview.rotation_euler.to_quaternion(); a.spaces.active.clip_end=1500
        a.spaces.active.shading.type='MATERIAL'; a.spaces.active.overlay.show_extras=False
bpy.ops.object.select_all(action='DESELECT')
manifest={'map':'Records Annex','studs_per_unit':1,'spawns':spawns,'objective':[-2,0,3.5],'extraction':[35,40,19],'floors':floors,'solids':solids,'validation':{'spawn_distance_spread':round(max(s['distance_to_item_approach'] for s in spawns)-min(s['distance_to_item_approach'] for s in spawns),2),'navigation_radius':1.25,'stair_riser':.5,'stair_tread':1.125,'stair_clear_width':10,'upper_floor':16,'ground_clear_height':15,'unreachable_walk_cells':len(walk-set(dist)),'note':'Geometric travel estimates; movement exploits and four-player fairness require Roblox playtesting.'}}
(OUT/'Backrooms_layout.json').write_text(json.dumps(manifest,indent=2))
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Backrooms.blend'))
result={'saved':bpy.data.filepath,'objects':len(scene.objects),'spawns':spawns,'validation':manifest['validation']}
