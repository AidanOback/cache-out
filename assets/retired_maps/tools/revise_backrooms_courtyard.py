"""Apply the user's enclosed window-courtyard reference to the existing item hall."""
import bpy, math, json, random, heapq
from pathlib import Path
from mathutils import Vector
ROOT=Path('C:/Users/Aidan/Desktop/Cache Out'); OUT=ROOT/'assets'; scene=bpy.context.scene
assert Path(bpy.data.filepath).name=='Backrooms.blend'
backup=OUT/'Backrooms_before_courtyard.blend'
assert not scene.get('CourtyardReferenceApplied'), 'Revision already applied; edit the existing courtyard instead.'
if not backup.exists(): bpy.ops.wm.save_as_mainfile(filepath=str(backup),copy=True)
data=json.loads((OUT/'Backrooms_layout.json').read_text()); removed=set()
def remove(o):
    removed.add(o.name); bpy.data.objects.remove(o,do_unlink=True)
def inside(o): return -40.1<=o.location.x<=40.1 and -38.1<=o.location.y<=30.1
def material(name,color,rough=.85,noise=0,emission=0):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF'); p.inputs['Base Color'].default_value=(*color,1); p.inputs['Roughness'].default_value=rough
    if noise:
        t=m.node_tree.nodes.new('ShaderNodeTexNoise'); t.inputs['Scale'].default_value=noise
        b=m.node_tree.nodes.new('ShaderNodeBump'); b.inputs['Strength'].default_value=.15; b.inputs['Distance'].default_value=.08
        m.node_tree.links.new(t.outputs['Fac'],b.inputs['Height']); m.node_tree.links.new(b.outputs['Normal'],p.inputs['Normal'])
    if emission: p.inputs['Emission Color'].default_value=(*color,1); p.inputs['Emission Strength'].default_value=emission
    return m
M={
 'wall':material('Courtyard / pale gray plaster',(.57,.585,.56),noise=15),
 'stone':material('Courtyard / weathered limestone',(.43,.42,.385),noise=32),
 'frame':material('Courtyard / blackened window frame',(.045,.052,.046),.6),
 'glass':material('Courtyard / dark green glass',(.055,.10,.084),.24),
 'curtain':material('Courtyard / dim curtains',(.10,.135,.117),.9),
 'grass':material('Courtyard / neglected grass',(.105,.17,.057),noise=70),
 'grass2':material('Courtyard / faded grass',(.125,.185,.067),noise=80),
 'warm':material('Courtyard / occupied warm window',(.50,.34,.12),emission=.65),
 'cool':material('Courtyard / occupied cool window',(.17,.29,.35),emission=.35),
 'ceiling':material('Courtyard / oppressive concrete ceiling',(.42,.43,.42),noise=8),
}
def collection(name):
    c=bpy.data.collections.new(name); scene.collection.children.link(c); return c
facades=collection('11 Courtyard facades'); garden=collection('12 Courtyard ground'); lighting=collection('13 Courtyard light')
verts=[(-.5,-.5,-.5),(-.5,-.5,.5),(-.5,.5,-.5),(-.5,.5,.5),(.5,-.5,-.5),(.5,-.5,.5),(.5,.5,-.5),(.5,.5,.5)]
faces=[(0,4,6,2),(1,3,7,5),(0,1,5,4),(2,6,7,3),(0,2,3,1),(4,5,7,6)]
def box(name,pos,size,mat='wall',col=facades,solid=False,yaw=0,side=None):
    mesh=bpy.data.meshes.new(name); mesh.from_pydata([(x*size[0],y*size[1],z*size[2]) for x,y,z in verts],[],faces); mesh.materials.append(M[mat])
    o=bpy.data.objects.new(name,mesh); col.objects.link(o); o.location=pos; o.rotation_euler.z=math.radians(yaw); o['CollisionRole']='Solid' if solid else 'Visual'
    if side: o['CourtyardSide']=side
    if solid: data['solids'].append({'name':o.name,'position':list(pos),'size':list(size),'yaw':yaw})
    return o
# Remove only the authored low office treatment inside the item chamber.
for o in list(scene.objects):
    if inside(o) and (o.name.startswith(('Cover ','Partition aluminum cap','Structural column','Column protective plinth','Column number','Steel office cabinet','Drawer seam','Recessed pull','Return air duct','Duct collar','Suspended ceiling','Fluorescent metal tray','Twin fluorescent diffuser','Fluorescent pool','Impossible door','Sealed door'))): remove(o)
    elif inside(o) and o.name.startswith(('L00 repetitive panel','L00 continuous reveal')): remove(o)
# Preserve the rest of each ceiling slab when it crosses the courtyard boundary.
roof=bpy.data.collections['05 Ceiling - toggle for cutaway']
for o in list(roof.objects):
    if not o.name.startswith('Acoustic ceiling slab') or abs(o.location.z-15.25)>.1: continue
    x1=o.location.x-o.dimensions.x/2; x2=o.location.x+o.dimensions.x/2; y1=o.location.y-o.dimensions.y/2; y2=o.location.y+o.dimensions.y/2
    ix1=max(x1,-40); ix2=min(x2,40); iy1=max(y1,-38); iy2=min(y2,30)
    if ix1>=ix2 or iy1>=iy2: continue
    remove(o)
    for a,b,c,d in [(x1,y1,ix1,y2),(ix2,y1,x2,y2),(ix1,y1,ix2,iy1),(ix1,iy2,ix2,y2)]:
        if c>a and d>b: box('Retained corridor ceiling',((a+c)/2,(b+d)/2,15.25),(c-a,d-b,.4),'ceiling',roof)
# Remove vinyl only within the new chamber; perimeter floor detail stays intact.
tile=bpy.data.objects.get('Ground mismatched vinyl tiles')
if tile:
    import bmesh
    bm=bmesh.new(); bm.from_mesh(tile.data)
    doomed=[f for f in bm.faces if -40<f.calc_center_median().x<40 and -38<f.calc_center_median().y<30]
    bmesh.ops.delete(bm,geom=doomed,context='FACES'); bm.to_mesh(tile.data); bm.free()
for o in scene.objects:
    if o.name.startswith('L00 wall') and ((abs(abs(o.location.x)-40)<.1 and -38<=o.location.y<=30) or (abs(o.location.y+38)<.1 and -40<=o.location.x<=40)):
        o.data.materials.clear(); o.data.materials.append(M['wall'])
data['solids']=[s for s in data['solids'] if s['name'] not in removed]

# New northern facade stops ahead of the existing upstairs dispatch footprint.
for x1,x2 in [(-40,-24),(-8,40)]: box('Courtyard north ground wall',((x1+x2)/2,30,7.5),(x2-x1,.7,15),solid=True,side='NORTH')
for side,pos,size in [('WEST',(-40, -4,41.5),(.7,68,53)),('EAST',(40,-4,41.5),(.7,68,53)),('SOUTH',(0,-38,41.5),(80,.7,53)),('NORTH',(0,30,41.5),(80,.7,53))]:
    box('Courtyard six-storey facade '+side,pos,size,solid=True,side=side)
box('Courtyard concrete lid',(0,-4,68.3),(80.7,68.7,.6),'ceiling',roof)
# Shallow skins rather than accessible openings: the window grid cannot be exploited.
rng=random.Random(513)
for side in ['NORTH','SOUTH','WEST','EAST']:
    us=[-32,-21,-10,1,12,23,34] if side in {'NORTH','SOUTH'} else [-31,-21,-11,-1,9,19]
    def panel(name,u,z,w,h,depth,mat,offset):
        if side=='NORTH': pos=(u,29.63-offset,z); size=(w,depth,h)
        elif side=='SOUTH': pos=(u,-37.63+offset,z); size=(w,depth,h)
        elif side=='WEST': pos=(-39.63+offset,u,z); size=(depth,w,h)
        else: pos=(39.63-offset,u,z); size=(depth,w,h)
        return box(name,pos,size,mat,side=side)
    for row in range(6):
        z=8+row*10
        for j,u in enumerate(us):
            gate=(side=='NORTH' and -27<u<-5) or (side=='SOUTH' and 5<u<23) or (side=='WEST' and -25<u<-7) or (side=='EAST' and 3<u<21)
            if row==0 and gate: continue
            label=f'Courtyard {side} window {row+1}-{j+1}'
            panel(label+' recess',u,z,6.2,6,.16,'frame',.0)
            kind='warm' if rng.random()<.055 else ('cool' if rng.random()<.07 else 'glass')
            panel(label+' pane',u,z,5.65,5.45,.06,kind,.12)
            panel(label+' sill',u,z-3.03,6.5,.16,.44,'stone',.12)
            panel(label+' mullion',u+.42,z,.12,5.5,.08,'frame',.19)
            if kind=='glass':
                for k in range(4): panel(label+' curtain fold',u-2.2+k*1.17,z,.12,5.2,.025,'curtain',.17)
            else: panel(label+' sash',u,z-.4,5.6,.1,.08,'frame',.19)
    # Subtle construction joints and perimeter skirting emphasize the scale.
    for z in [.45,16,36,56,67.6]: panel('Courtyard facade horizontal joint',-4 if side in {'WEST','EAST'} else 0,z,68 if side in {'WEST','EAST'} else 80,.12,.07,'stone',.04)

# The cross paths and four green rectangles make the reference recognizable.
box('Courtyard stone paving',(0,-4,.026),(79.2,67.2,.04),'stone',garden)
for i,(x,y,w,d) in enumerate([(-22,-19,24,23),(18,-20,26,21),(-23,14,22,20),(18,14,25,19)]):
    box('Courtyard sunken grass plot '+str(i+1),(x,y,.065),(w,d,.065),'grass' if i%2==0 else 'grass2',garden)
    for dx,dy,ww,dd in [(-w/2,0,.2,d+.2),(w/2,0,.2,d+.2),(0,-d/2,w,.2),(0,d/2,w,.2)]: box('Courtyard flush garden edge',(x+dx,y+dy,.085),(ww,dd,.07),'stone',garden)
# Low walls retain different tactical angles while opening the chamber vertically.
oldcovers=[(-23,-17,13,2,-7),(-26,9,2,15,0),(-12,23,17,2,6),(14,20,2,14,-8),(25,3,13,2,0),(18,-20,2,13,9),(-3,-24,12,2,0),(-6,7,9,2,-12)]
for i,(x,y,w,d,angle) in enumerate(oldcovers):
    box('Courtyard low garden wall '+str(i+1),(x,y,2.5),(w,d,5),'wall',garden,True,angle)
    box('Courtyard garden coping',(x,y,5.08),(w+.16,d+.16,.16),'stone',garden,yaw=angle)
# Circular paving is flush and walkable; the original item and pickup marker remain.
vv=[(-2,0,.11)]+[(-2+7*math.cos(a*math.tau/64),7*math.sin(a*math.tau/64),.11) for a in range(64)]
ff=[(0,i+1,(i+1)%64+1) for i in range(64)]
mesh=bpy.data.meshes.new('Courtyard round meeting point'); mesh.from_pydata(vv,[],ff); mesh.materials.append(M['stone']); o=bpy.data.objects.new(mesh.name,mesh); garden.objects.link(o)
for o in list(scene.objects):
    if o.name.startswith('Item amber perimeter'): remove(o)
    elif o.name=='Item island plinth': o.data.materials.clear(); o.data.materials.append(M['stone'])
    elif o.name=='Objective floor label': o.location=(-7,-8,.12)
# Paving seams, intentionally offset where the old office grid meets the courtyard.
for x in range(-38,40,8): box('Courtyard paving expansion joint',(x,-4,.05),(.035,66,.012),'frame',garden)
for y in range(-36,30,8): box('Courtyard paving expansion joint',(0,y,.05),(78,.035,.012),'frame',garden)
# Broad light under the sealed ceiling matches the flat, unsettling reference.
for i,(x,y,power) in enumerate([(-24,-18,45000),(23,-17,65000),(-23,16,38000),(24,16,48000)]):
    d=bpy.data.lights.new('Courtyard diffuse ceiling bounce','AREA'); d.energy=power; d.shape='DISK'; d.size=26; d.color=(.93,.96,1)
    o=bpy.data.objects.new(d.name,d); lighting.objects.link(o); o.location=(x,y,65.5)
# Recessed ceiling strips explain illumination without a suspended office grid.
for x in [-36,36]: box('Courtyard recessed ceiling diffuser',(x,-4,67.94),(.6,58,.08),'cool',roof)
for name,pos,target,lens in [('CAM_02 Combat hall',(-34,-30,13),(8,15,28),20),('CAM_05 Courtyard eye level',(-33,-26,5.2),(5,10,19),20)]:
    o=bpy.data.objects.get(name)
    if not o: d=bpy.data.cameras.new(name); o=bpy.data.objects.new(name,d); bpy.data.collections['10 Cameras'].objects.link(o)
    o.location=pos; o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler(); o.data.lens=lens; o.data.clip_end=1200
scene['CourtyardReferenceApplied']=True; scene['CourtyardClearHeight']=68
scene['Note']='Central item courtyard follows the supplied enclosed garden reference; sealed windows are scenery. Roblox server logic binds the objective markers.'
# Recompute real spawn distances against the revised ground obstacles.
solids=data['solids']; ground=set()
for f in data['floors']:
    if f['level']==0:
        x1,y1,x2,y2=f['rect']; ground.update((x,y) for x in range(x1//2,x2//2) for y in range(y1//2,y2//2))
source=(ROOT/'tools/build_backrooms.py').read_text(); exec(source[source.index('def blocked(x,y):'):source.index('spawn_regions=')])
for s in data['spawns']:
    p=((s['position'][0]-1)//2,(s['position'][1]-1)//2); s['distance_to_item_approach']=round(dist[p],2); s['walk_seconds_at_18']=round(dist[p]/18,2)
spread=max(s['distance_to_item_approach'] for s in data['spawns'])-min(s['distance_to_item_approach'] for s in data['spawns'])
data['validation'].update({'spawn_distance_spread':round(spread,2),'unreachable_walk_cells':len(walk-set(dist)),'courtyard_clear_height':68,'corridor_clear_height':15})
data['courtyard_reference']={'bounds':[-40,-38,40,30],'window_rows':6,'sealed_windows':True,'grass_plots':4,'center_circle_radius':7}
(OUT/'Backrooms_layout.json').write_text(json.dumps(data,indent=2))
scene.camera=bpy.data.objects['CAM_02 Combat hall']; roof.hide_viewport=False
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D': area.spaces.active.region_3d.view_perspective='CAMERA'; area.spaces.active.shading.type='MATERIAL'
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Backrooms.blend'))
result={'saved':bpy.data.filepath,'objects':len(scene.objects),'spawns':data['spawns'],'validation':data['validation']}
