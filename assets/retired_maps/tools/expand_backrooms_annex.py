"""Expand the live Backrooms scene while preserving the approved courtyard geometry."""
import bpy, math, json, random, sys, hashlib
from pathlib import Path
from mathutils import Vector, Matrix
ROOT=Path('C:/Users/Aidan/Desktop/Cache Out'); OUT=ROOT/'assets'
sys.path.insert(0,str(ROOT/'tools'))
import backrooms_expansion_layout as layout
from backrooms_furniture import Furniture
scene=bpy.context.scene
assert Path(bpy.data.filepath).name=='Backrooms.blend' and scene.get('CourtyardReferenceApplied')
assert not scene.get('AnnexExpansionApplied'), 'Expansion already exists; edit it instead of rebuilding.'
backup=OUT/'Backrooms_before_expansion.blend'
if not backup.exists(): bpy.ops.wm.save_as_mainfile(filepath=str(backup),copy=True)
data=json.loads((OUT/'Backrooms_layout.json').read_text())
(OUT/'Backrooms_before_expansion_layout.json').write_text(json.dumps(data,indent=2))
def courtyard_hash():
    items=[]
    for name in ['11 Courtyard facades','12 Courtyard ground','13 Courtyard light']:
        for o in bpy.data.collections[name].objects:
            items.append((o.name,tuple(o.location),tuple(o.rotation_euler),tuple(o.scale),[tuple(v.co) for v in o.data.vertices] if o.type=='MESH' else []))
    return hashlib.sha256(repr(sorted(items)).encode()).hexdigest()
before_hash=courtyard_hash(); rng=random.Random(929206)
def col(name):
    c=bpy.data.collections.new(name); scene.collection.children.link(c); return c
C={k:col(k) for k in ['20 Annex ground structure','21 Annex upper structure','22 Annex ground ceilings','23 Annex upper ceilings','24 Annex ground furniture','25 Annex upper furniture','26 Annex fixtures','27 Annex signs','28 Annex ground trim','29 Annex upper trim']}
def material(name,color,noise=0):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True; p=m.node_tree.nodes.get('Principled BSDF'); p.inputs['Base Color'].default_value=(*color,1); p.inputs['Roughness'].default_value=.82
    if noise:
        t=m.node_tree.nodes.new('ShaderNodeTexNoise'); t.inputs['Scale'].default_value=noise; t.inputs['Detail'].default_value=2
        b=m.node_tree.nodes.new('ShaderNodeBump'); b.inputs['Strength'].default_value=.19; b.inputs['Distance'].default_value=.045; m.node_tree.links.new(t.outputs['Fac'],b.inputs['Height']); m.node_tree.links.new(b.outputs['Normal'],p.inputs['Normal'])
    return m
M={
 'wall':material('Annex / nicotine wallpaper',(.56,.465,.245),35),
 'wall2':material('Annex / faded wallpaper',(.62,.54,.33),30),
 'floor':material('Annex / damp beige carpet',(.29,.265,.15),95),
 'ceiling':material('Annex / acoustic fiber',(.51,.485,.36),65),
 'trim':material('Annex / brown dado',(.18,.105,.052)),
 'metal':material('Annex / black iron',(.032,.035,.03)),
 'wood':material('Annex / dark walnut',(.205,.092,.033),18),
 'wood_light':material('Annex / aged oak',(.34,.175,.061),24),
 'fabric':material('Annex / faded upholstery',(.42,.345,.20),70),
 'paper':material('Annex / aged paper',(.59,.535,.37)),
 'shade':material('Annex / linen lampshade',(.73,.67,.48),50),
 'door':material('Annex / ordinary wooden doors',(.34,.24,.12),22),
 'brass':material('Annex / brass handles',(.43,.32,.1)),
 'cardboard':material('Annex / cardboard',(.36,.24,.11),45),
 'tape':material('Annex / packing tape',(.50,.38,.17)),
 'panel':material('Annex / cubicle cloth',(.275,.30,.25),60),
 'screen':material('Annex / dead monitor',(.02,.04,.035)),
 'red':material('Annex / misplaced traffic sign',(.37,.045,.02)),
 'white':material('Annex / off white lettering',(.79,.77,.61)),
 'lamp':material('Annex / fluorescent diffuser',(.88,.94,.69)),
}
M['lamp'].node_tree.nodes['Principled BSDF'].inputs['Emission Color'].default_value=(.88,.94,.69,1); M['lamp'].node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value=3
corners=[(-.5,-.5,-.5),(-.5,-.5,.5),(-.5,.5,-.5),(-.5,.5,.5),(.5,-.5,-.5),(.5,-.5,.5),(.5,.5,-.5),(.5,.5,.5)]
faces=[(2,6,4,0),(5,7,3,1),(4,5,1,0),(3,7,6,2),(1,3,2,0),(6,7,5,4)]
trim_batches={0:([],[],[]),16:([],[],[])}
def box(name,pos,size,mat='wall',group='20 Annex ground structure',solid=False,role='Solid'):
    mesh=bpy.data.meshes.new(name); mesh.from_pydata([(x*size[0],y*size[1],z*size[2]) for x,y,z in corners],[],faces); mesh.materials.append(M[mat])
    o=bpy.data.objects.new(name,mesh); C[group].objects.link(o); o.location=pos; o['CollisionRole']=role if solid else 'Visual'
    if solid: data['solids'].append({'name':o.name,'position':list(pos),'size':list(size),'yaw':0,'role':role})
    return o
def trim(pos,size,z,mat='trim'):
    vv,ff,mi=trim_batches[z]; k=len(vv); vv.extend([(pos[0]+x*size[0],pos[1]+y*size[1],pos[2]+zz*size[2]) for x,y,zz in corners]); ff.extend([tuple(k+i for i in f) for f in faces]); mi.extend([list(M).index(mat)]*6)
def floor_cells(level):
    cells=set()
    for f in data['floors']:
        if f['level']==level: layout.rect(cells,f['rect'])
    return cells
old={z:floor_cells(z) for z in [0,16]}; new={}; combined={}; rooms=[]; corridors={}
for z in [0,16]:
    cells,rr,cc=layout.generate(z); new[z]=cells-old[z]; combined[z]=cells|old[z]; rooms.extend(rr); corridors[z]=cc

# Carve openings through existing perimeter walls wherever the new floor connects.
openings=[]; removed=set()
for z,prefix in [(0,'L00 wall'),(16,'L01 wall')]:
    for s in list(data['solids']):
        if not s['name'].startswith(prefix): continue
        o=bpy.data.objects.get(s['name'])
        if not o: continue
        x,y,_=s['position']; w,d,h=s['size']; vertical=w<d; line=round(x if vertical else y); center=y if vertical else x; length=d if vertical else w
        a=round(center-length/2); b=round(center+length/2); segments=[]; cut=[]
        for t in range(a,b,2):
            cellpairs=[((line//2-1,t//2),(line//2,t//2))] if vertical else [((t//2,line//2-1),(t//2,line//2))]
            p,q=cellpairs[0]; is_open=p in combined[z] and q in combined[z] and (p in new[z] or q in new[z])
            (cut if is_open else segments).append(t)
        if not cut: continue
        removed.add(o.name); bpy.data.objects.remove(o,do_unlink=True)
        def runs(values):
            if not values:return []
            rr=[]; aa=last=values[0]
            for t in values[1:]:
                if t!=last+2: rr.append((aa,last+2)); aa=t
                last=t
            rr.append((aa,last+2));return rr
        for aa,bb in runs(segments):
            box('Retained perimeter wall', (line,(aa+bb)/2,z+7.5) if vertical else ((aa+bb)/2,line,z+7.5),(.65,bb-aa,15) if vertical else (bb-aa,.65,15),group='20 Annex ground structure' if z==0 else '21 Annex upper structure',solid=True)
        for aa,bb in runs(cut): openings.append({'level':z,'axis':'Y' if vertical else 'X','line':line,'start':aa,'end':bb})
for o in list(bpy.data.collections['02 Panelwork'].objects):
    for opening in openings:
        z=opening['level']; vertical=opening['axis']=='Y'; axis=o.location.x if vertical else o.location.y; along=o.location.y if vertical else o.location.x
        if z<=o.location.z<z+15 and abs(axis-opening['line'])<.6 and opening['start']-.1<=along<=opening['end']+.1:
            removed.add(o.name); bpy.data.objects.remove(o,do_unlink=True);break
data['solids']=[s for s in data['solids'] if s['name'] not in removed]

for z in [0,16]:
    group='20 Annex ground structure' if z==0 else '21 Annex upper structure'; roofgroup='22 Annex ground ceilings' if z==0 else '23 Annex upper ceilings'
    for i,(x1,y1,x2,y2) in enumerate(layout.merged_rects(new[z])):
        box(f'Annex L{z:02} floor {i}',((x1+x2)/2,(y1+y2)/2,z-.35),(x2-x1,y2-y1,.7),'floor',group,True,'Walkable'); data['floors'].append({'level':z,'rect':[x1,y1,x2,y2]})
    edges={}
    for x,y in new[z]:
        for dx,dy in [(1,0),(-1,0),(0,1),(0,-1)]:
            if (x+dx,y+dy) in combined[z]: continue
            axis='Y' if dx else 'X'; line=2*(x+(dx>0)) if dx else 2*(y+(dy>0)); start=2*y if dx else 2*x
            # Upstairs stair landings open directly onto the last riser.
            if z==16 and axis=='X' and any(line==sy+36 and sx-6<=start<sx+6 for _,sx,sy in layout.STAIRS): continue
            edges.setdefault((axis,line),[]).append(start)
    for (axis,line),starts in edges.items():
        starts.sort(); rr=[]; a=last=starts[0]
        for t in starts[1:]:
            if t>last+2: rr.append((a,last+2));a=t
            last=t
        rr.append((a,last+2))
        for a,b in rr:
            vert=axis=='Y'; pos=(line,(a+b)/2,z+7.5) if vert else ((a+b)/2,line,z+7.5); size=(.7,b-a,15) if vert else (b-a,.7,15)
            box(f'Annex boundary L{z} {axis} {line} {a}',pos,size,'wall2' if rng.random()<.2 else 'wall',group,True)
            for height,thick in [(.25,.5),(3.5,.18),(14.8,.16)]:
                trim((pos[0],pos[1],z+height),(.83,b-a,thick) if vert else (b-a,.83,thick),z)
            for t in range(a+8,b,8): trim((line,t,z+8) if vert else (t,line,z+8),(.73,.055,13) if vert else (.055,.73,13),z,'wall2')
    ceiling_cells=set(new[z])
    if z==0:
        ceiling_cells={p for p in ceiling_cells if not any(sx-6<=2*p[0]<sx+6 and sy<=2*p[1]<sy+36 for _,sx,sy in layout.STAIRS)}
    for i,(x1,y1,x2,y2) in enumerate(layout.merged_rects(ceiling_cells)):
        box(f'Annex L{z:02} ceiling {i}',((x1+x2)/2,(y1+y2)/2,z+15.25),(x2-x1,y2-y1,.4),'ceiling',roofgroup)
        # Grid rails form a single mesh per level rather than thousands of objects.
        for x in range(int(x1)+6,int(x2),6): trim((x,(y1+y2)/2,z+15.025),(.04,y2-y1,.055),z,'metal')
        for y in range(int(y1)+6,int(y2),6): trim(((x1+x2)/2,y,z+15.025),(x2-x1,.04,.055),z,'metal')
    # Repeat fixtures at an architectural scale, with deliberate omissions and offsets.
    for x in range(-348,350,24):
        for y in range(-300,302,24):
            if not all((int((x+dx)//2),int((y+dy)//2)) in ceiling_cells for dx,dy in [(-3,-3),(3,3)]): continue
            box('Annex recessed fluorescent frame',(x,y,z+14.88),(7.4,3.4,.18),'metal','26 Annex fixtures')
            box('Annex recessed fluorescent panel',(x,y,z+14.75),(7,3,.1),'lamp','26 Annex fixtures')
            light=bpy.data.lights.new('Annex fluorescent pool','AREA'); light.energy=1050; light.shape='RECTANGLE';light.size=6.8;light.size_y=2.9;light.color=(1,.91,.63)
            o=bpy.data.objects.new(light.name,light); C['26 Annex fixtures'].objects.link(o);o.location=(x,y,z+14.5);o['AnnexLevel']=z

# Four additional stairs connect the extensive upstairs loops.
for name,x,y0 in layout.STAIRS:
    for j in range(32):
        h=(j+1)*.5
        box(f'{name} step {j+1:02}',(x,y0+(j+.5)*1.125,h/2),(12,1.125,h),'wall','20 Annex ground structure',True,'Stair')
        trim((x,y0+(j+1)*1.125-.05,h+.018),(12,.1,.035),0,'trim')
    for sign in [-1,1]: box(name+' stairwell side',(x+sign*6.4,y0+18,15.5),(.65,36,31),'wall','20 Annex ground structure',True)
    box(name+' stairwell ceiling',(x,y0+18,31.25),(13.5,36,.4),'ceiling','23 Annex upper ceilings')

furniture={z:Furniture(M,C['24 Annex ground furniture' if z==0 else '25 Annex upper furniture']) for z in [0,16]}
props=[]; protected=[r for r in rooms if r['theme'] in {'empty','tiny_box'}]
def corridor_distance(x,y,z):
    best=1e9
    for a,b in corridors[z]:
        xx=max(min(a[0],b[0]),min(x,max(a[0],b[0]))); yy=max(min(a[1],b[1]),min(y,max(a[1],b[1])))
        best=min(best,math.hypot(x-xx,y-yy))
    return best
def place(room,kind,x,y,angle=0,tilt=(0,0),lift=0,anomaly=None,force=False):
    z=room['center'][2]
    if not force:
        if corridor_distance(x,y,z)<12: return None
        if any(abs(x-sx)<17 and sy-12<y<sy+48 for _,sx,sy in layout.STAIRS): return None
        for r in protected:
            a,b,c,d=r['bounds']
            if r is not room and r['center'][2]==z and a-6<x<c+6 and b-6<y<d+6:return None
    o=furniture[z].place(room['name']+' | '+kind,kind,(x,y,z+lift),(tilt[0],tilt[1],angle));o['Room']=room['name'];o['AnnexLevel']=z
    if anomaly:o['Anomaly']=anomaly
    # World AABB is a conservative collision envelope for validating clearance.
    frame=Matrix.Translation(o.location)@o.rotation_euler.to_matrix().to_4x4()
    points=[frame@Vector(v) for v in o.bound_box]; lo=[min(p[i] for p in points) for i in range(3)];hi=[max(p[i] for p in points) for i in range(3)]
    if kind!='box':data['solids'].append({'name':o.name,'position':[(a+b)/2 for a,b in zip(lo,hi)],'size':[b-a for a,b in zip(lo,hi)],'yaw':0,'role':'Furniture','level':z})
    props.append({'name':o.name,'room':room['name'],'kind':kind,'position':list(o.location),'rotation':list(o.rotation_euler),'anomaly':anomaly})
    return o
for room in rooms:
    kind=room['theme'];cx,cy,z=room['center'];w,d,_=room['size'];a,b,c,e=room['bounds']
    if kind=='empty':continue
    if kind=='tiny_box':place(room,'box',cx,cy,force=True);continue
    if kind in {'lonely_chair','lonely_table'}:place(room,'chair' if kind=='lonely_chair' else 'table',cx+5,cy-3,17,force=True);continue
    if kind=='doors':
        # Ordinary paneled doors form impossible intersections; the primary corridor stays clear.
        for j in range(64):
            x=rng.uniform(a+6,c-6);y=rng.uniform(b+6,e-6)
            tilt=rng.choice([(0,0),(0,65),(75,0),(30,35),(90,0),(15,110)])
            lift=rng.choice([-.7,0,1.5,5,11.5,14])
            place(room,'door',x,y,rng.randrange(360),tilt,lift,'Intersecting doors')
        for j in range(12):
            x=a+.1 if j%2==0 else c-.1;y=b+8+(j//2)*(d-16)/5
            place(room,'door',x,y,90,(15*(j%3),45),3 if j%3 else 10,'Door phased into wall')
    elif kind=='pile':
        for j in range(68):
            x=cx+rng.uniform(-w*.34,w*.34);y=cy+rng.uniform(-d*.34,d*.34)
            place(room,rng.choice(['cabinet','wardrobe','desk','table','armchair','shelf','sofa','lamp']),x,y,rng.randrange(360),(rng.choice([0,0,0,25,65,90]),rng.choice([0,0,-30,35])),rng.choice([0,0,0,2,4,6]),'Furniture accumulation')
    elif kind=='phased':
        for j in range(32):
            x=rng.uniform(a+4,c-4);y=rng.uniform(b+4,e-4)
            if j<12:x=a+.4 if j%2 else c-.4
            place(room,rng.choice(['wardrobe','cabinet','desk','chair','shelf','sofa']),x,y,rng.randrange(360),(rng.choice([0,25,70,90]),rng.choice([0,-30,45])),rng.choice([-2,0,3,12]),'Wall / floor / ceiling intersection')
    else:
        species={'waiting':['sofa','armchair','table','lamp'],'archive':['cabinet','shelf','wardrobe','crate'],'chairs':['chair','armchair'],'desks':['desk','chair','cabinet'],'cubicles':['cubicle','chair'],'meeting':['table','chair','lamp']}[kind]
        spacing=9 if kind in {'chairs','archive'} else 12
        for xx in range(int(a)+7,int(c)-5,spacing):
            for yy in range(int(b)+7,int(e)-5,spacing):
                if rng.random()>.82:continue
                orientation=rng.choice([0,0,0,90,180,270])
                place(room,rng.choice(species),xx+rng.uniform(-.9,.9),yy+rng.uniform(-.9,.9),orientation, (0,25) if rng.random()<.07 else (0,0))

# Sparse hallway anomalies: never placed in the empty or one-box rooms.
for z in [0,16]:
    for i,(x,y) in enumerate([(-120,22),(132,146),(244,-110),(-286,-86),(100,-206),(-180,254)]):
        pseudo={'name':f'Corridor anomaly {z}-{i}','center':[x,y,z]}
        place(pseudo,'wardrobe' if i%2 else 'chair',x,y,35,(0,70),8,'Partly embedded in a wall')

# Reversed stop sign, echoing the supplied corridor reference.
signcenter=(-124,-24,0)
box('Misplaced STOP sign pole',(-133,-24,5),(.18,.18,10),'metal','27 Annex signs')
sv=[]
for yy in [-.10,.10]:
    for j in range(8):
        ang=(j+.5)*math.tau/8;sv.append((-133+2.25*math.cos(ang),-24+yy,10+2.25*math.sin(ang)))
sf=[tuple(reversed(range(8))),tuple(range(8,16))]+[(j,(j+1)%8,(j+1)%8+8,j+8) for j in range(8)]
mesh=bpy.data.meshes.new('Octagonal traffic sign');mesh.from_pydata(sv,[],sf);mesh.materials.append(M['red']);o=bpy.data.objects.new('Inappropriate reversed STOP sign',mesh);C['27 Annex signs'].objects.link(o)
def lettering(name,body,pos,size=1,rotation=(0,0,0)):
    d=bpy.data.curves.new(name,'FONT');d.body=body;d.size=size;d.extrude=.006;d.materials.append(M['white']);o=bpy.data.objects.new(name,d);C['27 Annex signs'].objects.link(o);o.location=pos;o.rotation_euler=tuple(math.radians(v) for v in rotation);return o
o=lettering('Reversed STOP lettering','STOP',(-131.4,-24.115,9.4),1.25,(90,0,0));o.scale.x=-1
for room in rooms:
    # Labels sit on the floor just inside an entrance, leaving walls intentionally bland.
    x,y,z=room['center'];w,d,_=room['size'];lettering('Department floor marker '+room['name'],room['name'].split(' / ')[0],(x-w/2+2,y-d/2+2,z+.025),1.25)
for name,x,y0 in layout.STAIRS:lettering(name+' wayfinding','01 / DISPATCH',(x-5,y0-7,.035),.8)

for z,(vv,ff,mi) in trim_batches.items():
    mesh=bpy.data.meshes.new(f'Annex trim batch {z}');mesh.from_pydata(vv,[],ff)
    for m in M.values():mesh.materials.append(m)
    for p,i in zip(mesh.polygons,mi):p.material_index=i
    o=bpy.data.objects.new(mesh.name,mesh);C['28 Annex ground trim' if z==0 else '29 Annex upper trim'].objects.link(o)

def camera(name,pos,target,lens=24,ortho=None):
    o=bpy.data.objects.get(name)
    if not o:d=bpy.data.cameras.new(name);o=bpy.data.objects.new(name,d);bpy.data.collections['10 Cameras'].objects.link(o)
    o.location=pos;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler();o.data.clip_end=3000;o.data.lens=lens
    if ortho:o.data.type='ORTHO';o.data.ortho_scale=ortho
    return o
camera('CAM_01 Architectural cutaway',(850,-950,1100),(0,-4,0),ortho=1030)
camera('CAM_06 Furniture repository',(247,31,5.5),(283,62,6.8),22)
camera('CAM_07 Door interference',(158,82,6),(191,117,7),20)
camera('CAM_08 One small box',(290,233,5.5),(320,260,1),24)
camera('CAM_09 Empty room',(-347,28,5.5),(-310,68,6),23)
camera('CAM_10 Upper labyrinth',(-301,-180,21.5),(-264,-130,23),22)
camera('CAM_11 Annex overview',(840,-930,980),(0,-4,0),ortho=1020)
for name in ['05 Ceiling - toggle for cutaway','22 Annex ground ceilings','23 Annex upper ceilings']:bpy.data.collections[name].hide_viewport=True
scene.camera=bpy.data.objects['CAM_01 Architectural cutaway']
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':area.spaces.active.clip_end=4000;area.spaces.active.region_3d.view_perspective='CAMERA';area.spaces.active.shading.type='MATERIAL'
assert courtyard_hash()==before_hash,'Approved courtyard geometry changed unexpectedly.'
data['annex']={'bounds':[-360,-310,360,302],'ground_rooms':33,'upper_rooms':21,'rooms':rooms,'new_stairs':[{'name':n,'x':x,'y0':y} for n,x,y in layout.STAIRS],'openings':openings,'props':props,'courtyard_geometry_hash':before_hash,'courtyard_preserved':True,'ground_corridor_width':24,'upper_corridor_width':20,'room_link_width':16,'new_ground_area':len(new[0])*4,'new_upper_area':len(new[16])*4}
for room in rooms:room['prop_count']=sum(p['room']==room['name'] for p in props)
data['validation']['note']='Expansion changes connectivity; use Backrooms_expansion_validation.json for current checks. Timings require Roblox playtesting.'
(OUT/'Backrooms_layout.json').write_text(json.dumps(data,indent=2))
scene['AnnexExpansionApplied']=True;scene['AnnexExtent']='720 x 612 studs';scene['AnnexRooms']='33 ground + 21 upper';scene['CourtyardGeometryPreserved']=True
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Backrooms.blend'))
result={'saved':bpy.data.filepath,'objects':len(scene.objects),'new_rooms':len(rooms),'props':len(props),'new_ground_area':len(new[0])*4,'new_upper_area':len(new[16])*4,'opened_perimeter_connections':len(openings),'courtyard_preserved':True,'empty_rooms':sum(r['theme']=='empty' for r in rooms),'door_room_counts':[(r['name'],r['prop_count']) for r in rooms if r['theme']=='doors']}
