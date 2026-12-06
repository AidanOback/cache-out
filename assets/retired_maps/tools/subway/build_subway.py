"""Author Last Light Subway, its FBX, and simple native Roblox collision."""
import bpy,bmesh,math,json,random,sys
import numpy as np
from pathlib import Path
from mathutils import Vector,Matrix

ROOT=Path(__file__).resolve().parents[2];OUT=ROOT/'assets/Abandoned_Subway';OUT.mkdir(parents=True,exist_ok=True)
random.seed(90417)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene;scene.unit_settings.system='METRIC';scene.unit_settings.scale_length=.28
scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=True
scene.render.resolution_x=1500;scene.render.resolution_y=1000;scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new('Subterranean ambient');scene.world.use_nodes=True
scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.20,.26,.32,1)
scene.world.node_tree.nodes['Background'].inputs[1].default_value=.16
scene.view_settings.view_transform='AgX'
scene.view_settings.exposure=1.6
colors={'Concrete':(.30,.32,.32),'Tile':(.67,.67,.59),'Teal':(.08,.29,.28),'Rust':(.35,.15,.07),
 'Steel':(.16,.20,.22),'Dark':(.035,.045,.047),'Gold':(.77,.49,.12),'Cream':(.85,.79,.58),
 'Red':(.38,.08,.065),'Floor':(.37,.39,.37),'Ballast':(.15,.17,.16),'Wood':(.33,.24,.14),
 'Moss':(.18,.24,.12),'Paper':(.66,.62,.48),'Seat':(.22,.29,.30),'GlowWarm':(1,.65,.28),
 'GlowCool':(.40,.82,.83),'GlowRed':(.88,.07,.025),'White':(.80,.82,.77),'Cable':(.075,.08,.075)}
names=list(colors);size=1024;cell=128
rng=np.random.default_rng(92);pixels=np.ones((size,size,4),dtype=np.float32)
yy,xx=np.mgrid[:cell,:cell]
for index,(name,color) in enumerate(colors.items()):
    noise=rng.random((cell,cell))*.18-.09
    mottled=.05*np.sin(xx*.13+np.sin(yy*.07)*3)*np.cos(yy*.09)
    factor=1+noise+mottled
    if name in ('Tile','Floor'):
        grout=(xx%32<2)|(yy%32<2);factor[grout]*=.60
    if name in ('Steel','Teal','Rust'):
        factor-=.14*np.maximum(0,np.sin(xx*.07+yy*.015))**16
    if name.startswith('Glow'):factor=np.ones_like(factor)
    x,y=(index%8)*cell,(index//8)*cell
    pixels[y:y+cell,x:x+cell,:3]=np.clip(factor[:,:,None]*color,0,1)
atlas=bpy.data.images.new('Subway_WeatheredAtlas',width=size,height=size)
atlas.pixels.foreach_set(pixels.ravel());atlas.filepath_raw=str(OUT/'Subway_WeatheredAtlas.png');atlas.file_format='PNG';atlas.save();atlas.pack()
mats={}
for name,color in colors.items():
    m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
    bsdf=m.node_tree.nodes.get('Principled BSDF');bsdf.inputs['Roughness'].default_value=.84
    if name in ('Steel','Teal','Rust'):bsdf.inputs['Metallic'].default_value=.36;bsdf.inputs['Roughness'].default_value=.60
    tex=m.node_tree.nodes.new('ShaderNodeTexImage');tex.image=atlas;m.node_tree.links.new(tex.outputs['Color'],bsdf.inputs['Base Color'])
    if name.startswith('Glow'):
        bsdf.inputs['Emission Color'].default_value=(*color,1);bsdf.inputs['Emission Strength'].default_value=3
    mats[name]=m
collections={};current='01_Structure';native=[];routes=[];lights=[];markers=[]
convert=Matrix(((1,0,0),(0,0,1),(0,-1,0)))
def coll(name):
    if name not in collections:
        c=bpy.data.collections.new(name);scene.collection.children.link(c);collections[name]=c
    return collections[name]
def uvmap(o,mat):
    idx=names.index(mat);uv=o.data.uv_layers.new(name='AtlasUV')
    # Every face stays inside its palette tile; floor grids give consistent visible tile scale.
    for p in o.data.polygons:
        idx=names.index('Concrete') if o.name.startswith('UpperFloor_') and p.normal.z<.5 else names.index(mat)
        axis=max(range(3),key=lambda k:abs(p.normal[k]));dims=[k for k in range(3) if k!=axis]
        coords=[o.data.vertices[o.data.loops[i].vertex_index].co for i in p.loop_indices]
        lo=[min(v[k] for v in coords) for k in dims];hi=[max(v[k] for v in coords) for k in dims]
        for li,v in zip(p.loop_indices,coords):
            uvs=[.04+.92*(v[k]-lo[j])/max(.001,hi[j]-lo[j]) for j,k in enumerate(dims)]
            uv.data[li].uv=((idx%8+uvs[0])/8,(idx//8+uvs[1])/8)
def mesh(name,vs,fs,mat,solid=False,group=None):
    d=bpy.data.meshes.new(name);d.from_pydata(vs,[],fs);d.update()
    bm=bmesh.new();bm.from_mesh(d);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(d);bm.free()
    o=bpy.data.objects.new(name,d);coll(group or current).objects.link(o);d.materials.append(mats[mat]);uvmap(o,mat)
    o['solid']=solid;o['style']=mat;return o
def proxy(name,p,size,axes=None,shape='Block'):
    axes=axes or Matrix.Identity(3);rot=convert@axes;pos=convert@Vector(p)
    native.append([name,shape,list(size),[float(v) for v in (*pos,*(rot[i][j] for i in range(3) for j in range(3)))]])
def box(name,p,size,mat='Concrete',solid=True,angle=0,group=None):
    x,y,z=[v/2 for v in size]
    o=mesh(name,[(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),(-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)],
        [(0,3,2,1),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)],mat,solid,group)
    o.location=p;o.rotation_euler.z=angle
    if solid:proxy(name,p,size,Matrix.Rotation(angle,3,'Z'))
    return o
def floor(name,x0,x1,y0,y1,z,depth=1.5,mat='Floor'):
    nx=max(1,math.ceil((x1-x0)/10));ny=max(1,math.ceil((y1-y0)/10));vs=[];fs=[]
    for zz in (z-depth,z):
        for j in range(ny+1):
            for i in range(nx+1):vs.append((x0+(x1-x0)*i/nx,y0+(y1-y0)*j/ny,zz))
    stride=(nx+1)*(ny+1)
    for j in range(ny):
        for i in range(nx):
            k=j*(nx+1)+i;q=(k,k+1,k+nx+2,k+nx+1)
            fs.extend((tuple(reversed(q)),tuple(v+stride for v in q)))
    boundary=list(range(nx+1))+[j*(nx+1)+nx for j in range(1,ny+1)]+[ny*(nx+1)+i for i in range(nx-1,-1,-1)]+[j*(nx+1) for j in range(ny-1,0,-1)]
    for a,b in zip(boundary,boundary[1:]+boundary[:1]):fs.append((a,b,b+stride,a+stride))
    o=mesh(name,vs,fs,mat,True);proxy(name,((x0+x1)/2,(y0+y1)/2,z-depth/2),(x1-x0,y1-y0,depth));return o
def rod(name,a,b,r,mat='Steel',solid=False,n=10):
    a,b=Vector(a),Vector(b);direction=b-a;length=direction.length
    verts=[(r*math.cos(i*math.tau/n),r*math.sin(i*math.tau/n),z) for z in (-length/2,length/2) for i in range(n)]
    faces=[tuple(reversed(range(n))),tuple(range(n,n*2))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    o=mesh(name,verts,faces,mat,solid);o.location=(a+b)/2;o.rotation_euler=direction.to_track_quat('Z','Y').to_euler()
    if solid:proxy(name,o.location,(r*2,r*2,length),o.rotation_euler.to_matrix())
    return o
def text(name,body,p,size=2,angle=0,mat='Cream'):
    curve=bpy.data.curves.new(name,'FONT');curve.body=body;curve.size=size;curve.align_x='CENTER';curve.align_y='CENTER';curve.extrude=.006;curve.resolution_u=3
    o=bpy.data.objects.new(name,curve);coll(current).objects.link(o);o.location=p;o.rotation_euler=(math.pi/2,0,angle)
    bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.convert(target='MESH');o.select_set(False)
    o.data.materials.append(mats[mat]);uvmap(o,mat);o['solid']=False;o['style']=mat
    return o
def sign(name,body,x,y,z,width=22,size=2,angle=0):
    box(name+'_Housing',(x,y,z),(width,.55,4),'Teal',False,angle)
    p=Vector((x,y,z))+Matrix.Rotation(angle,3,'Z')@Vector((0,-.32,0))
    text(name+'_Lettering',body,p,size,angle)
def lamp(name,p,color='GlowCool',power=750,radius=16):
    box(name+'_Cage',Vector(p)+Vector((0,0,.22)),(7,1.5,.5),'Steel',False)
    box(name+'_Tube',p,(6.3,.65,.25),color,False)
    d=bpy.data.lights.new(name,'AREA');d.energy=power;d.color=colors[color];d.shape='DISK';d.size=8
    o=bpy.data.objects.new(name,d);coll('09_Lights').objects.link(o);o.location=Vector(p)-Vector((0,0,.4))
    lights.append(dict(position=list(o.location),color=list(d.color),range=radius,brightness=2.4))
def marker(name,p,size=(2,2,.2)):
    o=box(name,p,size,'Gold',False,group='10_Gameplay_Markers');o.hide_render=True;o['marker']=True;markers.append(name);return o
rail_posts=set()
def rail(a,b,z,guard=True):
    a,b=Vector((*a,z)),Vector((*b,z));delta=b-a
    if guard:
        mid=(a+b)/2;mid.z=z+2.1
        proxy('GuardCollision',mid,(delta.length,.28,4.2),Matrix.Rotation(math.atan2(delta.y,delta.x),3,'Z'))
    for height in (1.9,4.1):rod('Guard_Rail',a+Vector((0,0,height)),b+Vector((0,0,height)),.13,'Steel')
    n=max(1,math.ceil(delta.length/7))
    for i in range(n+1):
        p=a.lerp(b,i/n);key=tuple(round(v,3) for v in p)
        if key in rail_posts:continue
        rail_posts.add(key);rod('Guard_Post',p,p+Vector((0,0,4.2)),.16)

# Upper concourse is partitioned around four real stair voids and four atrium light wells.
current='01_Structure'
xs=[-150,-114,-94,-70,-12,12,70,94,114,150];ys=[-112,-104,-40,-30,-12,12,30,40,104,112]
upper_cells=[]
for x0,x1 in zip(xs,xs[1:]):
    for y0,y1 in zip(ys,ys[1:]):
        x=(x0+x1)/2;y=(y0+y1)/2
        if 94<abs(x)<114 and 40<abs(y)<104:continue
        if 12<abs(x)<70 and 12<abs(y)<30:continue
        name='UpperFloor_%02d'%len(upper_cells)
        floor(name,x0,x1,y0,y1,32);upper_cells.append((x0,x1,y0,y1))
# One support retained by name for discovery, only created by the Studio setup.
floor_row=next(row for row in native if row[0].startswith('UpperFloor_') and abs(row[3][0])<.01 and abs(row[3][2])<.01)
floor_row[0]='SUBWAY_UpperFloor'
floor('LowerTrackBed',-150,150,-72,72,0,2,'Ballast')
for side in (-1,1):
    for a,b in zip([-148,-114,-94,94,114],[-114,-94,94,114,148]):
        floor('Platform_'+str(side),a,b,min(side*10,side*40),max(side*10,side*40),2,2,'Floor')
        if abs((a+b)/2)!=104:floor('Platform_'+str(side),a,b,min(side*40,side*72),max(side*40,side*72),2,2,'Floor')
for side in (-1,1):
    box('UpperSideWall',(0,side*113.5,43),(303,3,22),'Concrete')
    for a,b in [(-151.5,-114.5),(-93.5,93.5),(114.5,151.5)]:
        box('LowerSideWall',((a+b)/2,side*73.5,14.65),(b-a,3,31.9),'Concrete')
    for x in range(-144,145,12):
        box('UpperEnamelTile',(x,side*111.8,37),(11.8,.3,9.7),'Tile',False)
        box('UpperOxbloodBand',(x,side*111.57,41),(11.8,.12,1.1),'Red',False)
        if abs(abs(x)-104)>17:
            box('LowerEnamelTile',(x,side*71.8,8),(11.8,.3,11.5),'Tile',False)
            box('LowerTealBand',(x,side*71.57,10),(11.8,.12,1.1),'Teal',False)
        if x%24==0 and abs(abs(x)-104)>17:
            for z in (6,10,14):box('Retaining_Brick',(x+.17*z,side*71.6,z),(7,.25,1.7),'Rust',False)
    for x in (-132,-62,0,62,132):sign('StationSign','LAST LIGHT  /  09',x,side*71.3,17,24,1.6,math.pi if side<0 else 0)
for side in (-1,1):
    box('UpperEndWall',(side*151.5,0,43),(3,224,22),'Concrete')
    box('LowerEndWall',(side*151.5,0,16),(3,144,32),'Concrete')
    # Closed service shutters read as boundaries, never fake walkable tunnels.
    box('SealedTunnelDoor',(side*149.7,0,10),(.4,22,20),'Dark',False)
    for z in range(1,20,2):box('TunnelShutterSlat',(side*149.3,0,z),(.35,21.7,1.65),'Steel',False)
    box('EndStopBuffer',(side*141,0,2),(3,15,4),'Gold')

# Fully filled stair wedges with stepped treads; collision is one smooth slope per flight.
current='02_Stairways';stairs=[]
for sx,sy,label in [(-1,-1,'A'),(1,-1,'B'),(1,1,'C'),(-1,1,'D')]:
    x=sx*104;y0=sy*40;y1=sy*104;low=Vector((x,y0,2));high=Vector((x,y1,32));steps=40
    vs=[];fs=[]
    # Individual steps are solid to the foundation, so no unused underside is accessible.
    for i in range(steps):
        ya=y0+(y1-y0)*i/steps;yb=y0+(y1-y0)*(i+1)/steps;top=2+30*(i+1)/steps
        box('Stair_'+label+'_Tread',(x,(ya+yb)/2,(top-.8)/2),(20,abs(yb-ya),top+.8),'Concrete',False)
        box('Stair_'+label+'_Nosing',(x,(ya+yb)/2-sy*.57,top+.035),(19.7,.35,.07),'Gold',False)
    # Collision slope uses a single closed wedge, emitted as a Roblox WedgePart.
    # Local wedge rises toward +Y; rotate the south flights by pi.
    v=[(-10,-32,-.8),(10,-32,-.8),(-10,32,-.8),(10,32,-.8),(-10,-32,2),(10,-32,2),(-10,32,32),(10,32,32)]
    o=mesh('Stair_'+label+'_SolidCore',v,[(0,2,3,1),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5),(4,5,7,6)],'Concrete',False)
    # This backing ends just below the step surfaces to avoid a second coplanar walking face.
    o.hide_render=True;o['omit_export']=True
    # Emit wedge with bottom at 2, plus solid base filling down to ground.
    rot=Matrix.Rotation(0 if sy>0 else math.pi,3,'Z')
    # Roblox wedge axes: local X is width, Y is height, +Z is its high end.
    right=Vector((1,0,0));up=Vector((0,0,1));back=Vector((0,sy,0))
    right=up.cross(back);axes=Matrix((right,up,back)).transposed()
    proxy('StairCollision_'+label,(x,sy*72,17),(20,30,64),axes,'Wedge')
    proxy('StairBaseCollision_'+label,(x,sy*72,1),(20,64,2))
    for edge in (-1,1):
        # Opaque full-height cheeks seal the sides, including the hollow behind each tread.
        box('Stair_'+label+'_Cheek',(x+edge*10.5,sy*72,15.53),(1.2,64,33.26),'Concrete')
        rail((x+edge*10.5,y0),(x+edge*10.5,y1),32,False)
        rod('Stair_Handrail',(x+edge*8.8,y0,5.5),(x+edge*8.8,y1,35.5),.16,'Gold')
    sign('Down_'+label,'PLATFORM 09   v',x,sy*106,39,19,1.55,math.pi if sy<0 else 0)
    routes.append(dict(name='Stair_'+label,points=[list(high),list(low)],width=16,kind='stair'))
    stairs.append(dict(name=label,x=x,sign=sy))

# Railings protect the four light wells, leaving cross-shaped access to the cache.
current='03_Upper_Concourse'
for sx in (-1,1):
    for sy in (-1,1):
        xa,xb=sorted((sx*12,sx*70));ya,yb=sorted((sy*12,sy*30))
        for a,b in [((xa,ya),(xb,ya)),((xa,yb),(xb,yb)),((xa,ya),(xa,yb)),((xb,ya),(xb,yb))]:rail(a,b,32)
        # Raised ticket-machine banks break sightlines from each protected spawn.
        x=sx*122;y=sy*69
        box('TicketBank_Cover',(x,y,37),(15,6,10),'Teal')
        for dx in (-4.8,0,4.8):
            box('TicketMachine_Face',(x+dx,y-sy*3.12,38),(3.7,.2,5),'Steel',False)
            box('TicketMachine_DeadScreen',(x+dx,y-sy*3.26,39),(2.8,.06,2.0),'Dark',False)
            box('TicketMachine_Slot',(x+dx,y-sy*3.27,36.9),(1.3,.08,.3),'Gold',False)
        # Return wall blocks cross-spawn fire while leaving two wide ways out.
        box('Spawn_TileReturn',(sx*117,sy*88,37),(3,18,10),'Tile')
        box('Spawn_SupplyCrate',(sx*138,sy*72,35),(9,7,6),'Wood')
        marker('SUBWAY_SPAWN_'+('ABCD'[[(-1,-1),(1,-1),(1,1),(-1,1)].index((sx,sy))]),(sx*132,sy*88,32.1))
        # Low luggage / service carts are intentional waist-high cover, not abstract spawn pads.
        for xx,yy in ((sx*63,sy*66),(sx*32,sy*91),(sx*82,sy*89)):
            box('MaintenanceCart',(xx,yy,34.8),(10,6,4),'Steel')
            box('Cart_WoodTop',(xx,yy,36.94),(10.5,6.5,.2),'Wood',False)
            for k in range(3):
                box('Cart_DrawerPanel',(xx,yy-3.07,33.5+k),(8.8,.10,.75),'Teal',False)
                rod('Cart_DrawerGrip',(xx-1.5,yy-3.2,33.5+k),(xx+1.5,yy-3.2,33.5+k),.08,'Cream')
            rod('Cart_Handle',(xx+5.4,yy-2,36.5),(xx+5.4,yy+2,36.5),.14,'Rust')
            for dx in (-3.8,3.8):
                for dy in (-3.1,3.1):rod('Cart_Wheel',(xx+dx,yy+dy-.2,32.7),(xx+dx,yy+dy+.2,32.7),.7,'Dark')
        box('Upper_InformationMonolith',(sx*44,sy*42,37),(7,4,10),'Tile')
        box('Monolith_MapPanel',(sx*44,sy*42-sy*2.08,38),(5.3,.12,6.3),'Teal',False)
        for k in range(5):box('MapDiagram_Line',(sx*44,sy*42-sy*2.16,36+k*.8),(4.5,.06,.06),'Cream',False)
# Cache pedestal is empty; existing server gameplay supplies the item.
box('Cache_Plinth',(0,0,33.2),(7,7,2.4),'Concrete')
box('Cache_PlinthSteelTop',(0,0,34.5),(7.4,7.4,.2),'Steel',False)
marker('SUBWAY_OBJECTIVE',(0,0,35.8));marker('SUBWAY_EXTRACTION',(0,0,2.1),(64,13,.2))
marker('SUBWAY_REVISION_1',(0,0,-6));marker('SUBWAY_SCALE_20',(0,0,-8),(20,.2,.2))
for y in (-20,20):sign('Cache_Header','CACHE TRANSFER',0,y,43,25,2.0,0 if y>0 else math.pi)
for sx in (-1,1):
    for sy in (-1,1):
        routes.append(dict(name=f'Upper_{sx}_{sy}',kind='upper',width=6,points=[[sx*132,sy*88,32],[sx*145,sy*88,32],[sx*145,sy*34,32],[sx*84,sy*34,32],[sx*18,sy*34,32],[0,sy*42,32],[0,sy*8,32]]))

# Heavy columns, roof ribs and exposed service pipes make the station feel built, not boxed in.
current='04_Architecture'
for x in (-132,-78,-26,26,78,132):
    for y in (-55,55):
        box('UpperColumn',(x,y,43),(3.5,3.5,22),'Concrete')
        box('Column_TileSleeve',(x,y,35.7),(3.8,3.8,7.2),'Tile',False)
        box('Column_RedBand',(x,y,39.5),(3.92,3.92,.35),'Red',False)
        box('Column_Capital',(x,y,52.5),(5,5,1),'Steel',False)
for x in (-140,-100,-60,-20,20,60,100,140):
    box('ROOF_UpperRib',(x,0,54),(2,223,3),'Concrete')
    for y in (-82,-42,0,42,82):lamp('ConcourseLight',(x,y,52),'GlowWarm' if (int(x)+int(y))%3==0 else 'GlowCool',1100,38)
for x0,x1 in [(-150,-76),(-76,0),(0,76),(76,150)]:box('ROOF_Concourse',((x0+x1)/2,0,57),(x1-x0,224,3),'Concrete')
for y in (-104,104):
    for z in (48,49.8):
        rod('ServicePipe',(-148,y,z),(148,y,z),.45,'Rust')
        for x in range(-138,139,23):rod('PipeCollar',(x-.35,y,z),(x+.35,y,z),.62,'Steel')
    for x in range(-136,137,34):box('VentilationGrille',(x,y,50.8),(12,3,1.5),'Dark',False)

# Lower platforms, tactile warnings, rails and cover islands with cross-platform flanks.
current='05_Lower_Platform'
for side in (-1,1):
    for x in range(-144,145,8):
        box('Platform_TactileStrip',(x,side*11.1,2.06),(7.8,1.5,.12),'Gold',False)
        for dx in (-2.4,0,2.4):box('Tactile_Ridge',(x+dx,side*11.1,2.15),(.25,1.3,.05),'Cream',False)
    for x in (-126,-74,-26,26,74,126):
        box('LowerColumn',(x,side*53,16),(4,4,28),'Concrete')
        box('LowerColumn_TealBase',(x,side*53,5.06),(4.2,4.2,6),'Teal',False)
        lamp('PlatformLight',(x,side*40,26),'GlowWarm',1000,34)
    for x in (-66,0,66):
        box('Platform_BenchSeat',(x,side*46,4),(15,4,1),'Wood')
        box('Platform_BenchBack',(x,side*47.7,6),(15,.6,3),'Wood')
        for dx in (-5,5):box('BenchLeg',(x+dx,side*46,2.8),(.7,3,1.5),'Steel',False)
    for x in (-128,-50,50,128):
        box('Platform_ServiceChest',(x,side*30,4.7),(9,7,5.4),'Teal')
        box('Chest_RustLid',(x,side*30,7.46),(9.3,7.3,.12),'Rust',False)
        for dx in (-3,3):box('Chest_RivetedBand',(x+dx,side*30-side*3.58,4.7),(.35,.1,4.8),'Steel',False)
        box('Chest_Latch',(x,side*30-side*3.66,5.9),(.7,.18,1.2),'Gold',False)
    # Paths pass beside, rather than through, cover and column bases.
    for sx in (-1,1):routes.append(dict(name=f'Lower_{sx}_{side}',kind='lower',width=6,points=[[sx*104,side*40,2],[sx*90,side*24,2],[sx*22,side*24,2],[sx*22,side*8,2],[sx*10,0,2]]))
for y in (-5.8,5.8):
    box('RunningRail',(0,y,.37),(284,.4,.65),'Steel',False)
for x in range(-140,141,5):box('Sleeper',(x,0,.08),(1.8,17,.3),'Wood',False)

# Three accessible carriages. Actual wall/door/window geometry; no collision hull over doors.
current='06_Train';door_centers=[]
for car,cx in enumerate((-80,0,80)):
    name='SUBWAY_ExtractionTrainFloor' if car==1 else f'Train_{car}_Floor'
    floor(name,cx-38,cx+38,-9,9,2,1.0,'Dark')
    # Segments omit two twelve-stud door openings on each side.
    for side in (-1,1):
        for lo,hi in [(-38,-28),(-16,16),(28,38)]:
            mid=cx+(lo+hi)/2;width=hi-lo
            box('Train_SideSkirt',(mid,side*9.5,3.8),(width,1,3.6),'Teal')
            box('Train_Cantrail',(mid,side*9.5,12.5),(width,1,2),'Teal')
            for x in np.arange(lo+.8,hi,8):box('Train_WindowMullion',(cx+float(x),side*9.5,8.5),(1,1,6),'Steel')
            # Visible security bars provide honest cover; the gaps remain open to fire.
            for xx in np.arange(lo+1.5,hi,2.5):rod('Train_WindowSecurityBar',(cx+float(xx),side*9.5,5.65),(cx+float(xx),side*9.5,11.45),.12,'Rust',True)
            box('Train_CreamStripe',(mid,side*10.035,5.75),(width,.07,.65),'Cream',False)
        for dx in (-22,22):
            door_centers.append((cx+dx,side*9.5,2))
            box('Train_DoorLintel',(cx+dx,side*9.5,12.8),(12,1,1.4),'Steel')
            for edge in (-1,1):box('Train_DoorJamb',(cx+dx+edge*6.1,side*9.55,7.03),(.3,1.1,9.9),'Gold',False)
            floor('Train_DoorThreshold',cx+dx-6,cx+dx+6,min(side*8.95,side*10.05),max(side*8.95,side*10.05),2.025,.2,'Steel')
        # Seats leave a wide continuous central fighting aisle.
        for dx in (-32,-8,8,32):
            box('Train_SeatBase',(cx+dx,side*6.8,3.25),(7,3,2.5),'Seat')
            box('Train_SeatBack',(cx+dx,side*8.0,5),(7,.5,3),'Seat')
    box('Train_Roof',(cx,0,14),(76,20,1),'Teal')
    for dx in (-24,0,24):
        lamp('CarriageLight',(cx+dx,0,13.1),'GlowWarm',250,21)
        for side in (-1,1):rod('Train_GrabRail',(cx+dx-7,side*5,11),(cx+dx+7,side*5,11),.09,'Steel')
    for dx in (-29,29):
        box('Train_Bogie',(cx+dx,0,.65),(9,13,1),'Dark',False)
        for side in (-1,1):rod('Train_Wheel',(cx+dx,side*6-.35,.65),(cx+dx,side*6+.35,.65),1,'Steel')
    for end in (-1,1):
        ex=cx+end*38.5
        for sy in (-1,1):box('Train_EndWall',(ex,sy*6,7.5),(1,6,11),'Teal')
        box('Train_EndLintel',(ex,0,12.8),(1,6,1.4),'Steel')
    if car==1:
        for side in (-1,1):sign('ExtractionCarSign','EXTRACTION  /  09',0,side*10.3,12.6,24,1.3,math.pi if side<0 else 0)
for x in (-40,40):
    floor('Train_Gangway',x-2.1,x+2.1,-3,3,2.04,.35,'Steel')
    for sy in (-1,1):box('Train_Bellows',(x,sy*3.5,6.9),(3.7, .8,10.3),'Dark')
    box('Train_GangwayRoof',(x,0,12.3),(3.7,7.5,.6),'Dark')
for sx in (-1,1):
    box('Train_CabClosedDoor',(sx*119,0,7),(1,6,10),'Steel')
    for sy in (-1,1):
        box('Train_Headlight',(sx*119.56,sy*6,5),(.14,1.6,1.1),'GlowRed',False)

# Environmental storytelling: shuttered kiosks, timetable boards, graffiti and light debris.
current='07_Dressing'
for side in (-1,1):
    for x in (-62,62):
        box('Closed_Kiosk',(x,side*104,37),(22,12,10),'Red')
        box('Kiosk_Shutter',(x,side*97.85,37),(19,.2,7),'Steel',False)
        for z in np.arange(34,40,.65):box('Kiosk_ShutterRib',(x,side*97.68,float(z)),(18.8,.1,.12),'Dark',False)
        sign('KioskSign','NEWS  /  CLOSED',x,side*97.4,42,21,1.5,math.pi if side<0 else 0)
    for x in (-40,40):
        sign('Upper_Wayfinding','09  TRAINS BELOW',x,side*109,47,29,2,math.pi if side<0 else 0)
    for x in (-84,84):
        box('TimetableFrame',(x,side*71.35,17),(16,.5,9),'Rust',False)
        box('TimetableFace',(x,side*71.02,17),(15,.1,8),'Dark',False)
        for k in range(6):box('TimetableRow',(x,side*70.93,14.2+k),(12,.07,.05),'Cream',False)
for side in (-1,1):
    text('Wall_Graffiti','NO SERVICE',(-34,side*71.32,7),3.5,math.pi if side<0 else 0,'Red')
    text('Wall_Graffiti','STILL HERE',(97,side*111.31,38),2.8,math.pi if side<0 else 0,'Dark')
    for x in (-136,-85,-16,24,85,136):
        # Jagged mineral stains and missing plaster sit proud of the wall, without coplanar decals.
        vs=[(x-2.1,side*111.90,51),(x+2.8,side*111.90,50.4),(x+1.7,side*111.90,46),
            (x+.4,side*111.90,43.2),(x-.2,side*111.90,47),(x-1.6,side*111.90,44.5)]
        mesh('Wall_LeachedStain',vs,[tuple(range(6))],'Rust',False)
        # Chipped, noncolliding tile fragments stay along wall edges away from the walking lanes.
        for k in range(5):
            xx=x+k*1.1;yy=side*(108.8+random.uniform(-.6,.6));zz=32.13+k*.012
            if 90<abs(xx)<118:continue
            mesh('BrokenTileFragment',[(xx-.4,yy-.35,zz),(xx+.7,yy-.23,zz+.07),(xx+.25,yy+.6,zz),(xx-.45,yy+.4,zz+.03)],[(0,1,2,3)],'Tile',False)
paper_positions=[]
for i in range(150):
    x=random.uniform(-143,143);y=random.choice((-1,1))*random.uniform(77,108)
    # Debris stays out of stair voids and is noncolliding, with separated paper heights.
    if 91<abs(x)<117:continue
    if any(math.hypot(x-a,y-b)<3 for a,b in paper_positions):continue
    paper_positions.append((x,y))
    box('DiscardedPaper',(x,y,32.05+i*.0001),(random.uniform(.5,1.8),random.uniform(.5,1.3),.04),'Paper',False,random.random()*math.tau)
for side in (-1,1):
    for x in (-136,-85,15,90,137):
        for i in range(4):
            box('Wall_SpalledPatch',(x+i*.81,side*111.43,34+i*.73),(1.3,.08,.55),'Concrete',False,0)
        for k in range(3):
            pts=[Vector((x+k*.4,side*70.9,24)),Vector((x+k*.4+3,side*70.7,19)),Vector((x+k*.4-1,side*70.6,14))]
            for a,b in zip(pts,pts[1:]):rod('DanglingCable',a,b,.07,'Cable')

# Save the individually editable artwork, then consolidate by spatial cell and display type.
bpy.context.view_layer.update()
for o in list(scene.objects):
    if o.get('omit_export'):bpy.data.objects.remove(o,do_unlink=True)
def camera(name,p,target,lens=24,ortho=None):
    d=bpy.data.cameras.new(name);o=bpy.data.objects.new(name,d);coll('11_Cameras').objects.link(o)
    o.location=p;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler();d.lens=lens
    if ortho:d.type='ORTHO';d.ortho_scale=ortho
    return o
camera('CAM_Upper',(100,-100,44),(0,0,36),22)
camera('CAM_Platform',(125,-23,10),(0,0,7),22)
camera('CAM_Train',(32,-1,8),(-26,0,6),20)
camera('CAM_Stair',(104,99,36.5),(104,42,8),22)
camera('CAM_Cutaway',(330,-390,360),(0,0,15),ortho=420)
scene.camera=bpy.data.objects['CAM_Upper']
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Abandoned_Subway_Editable.blend'))
source_objects=[o for o in scene.objects if o.type=='MESH'];batches={}
for o in source_objects:
    if o.get('marker'):continue
    center=sum((o.matrix_world@Vector(p) for p in o.bound_box),Vector())/8
    kind='ROOF' if o.name.startswith('ROOF_Concourse') else 'GLOW' if o['style'].startswith('Glow') else 'VIS'
    # Preserve different emissive colours while ordinary surfaces share one atlas material.
    key=(kind,o['style'] if kind=='GLOW' else '',int(center.x//80),int(center.y//64),int(center.z//30))
    batches.setdefault(key,[]).append(o)
atlasmat=mats['Concrete'].copy();atlasmat.name='Subway_Atlas';atlasmat.diffuse_color=(1,1,1,1)
for key,objects in sorted(batches.items()):
    chunks=[];chunk=[];count=0
    for o in objects:
        tris=sum(len(p.vertices)-2 for p in o.data.polygons)
        if chunk and count+tris>8500:chunks.append(chunk);chunk=[];count=0
        chunk.append(o);count+=tris
    if chunk:chunks.append(chunk)
    for part,chunk in enumerate(chunks):
        vs=[];fs=[];uvs=[]
        for o in chunk:
            offset=len(vs);vs.extend(o.matrix_world@v.co for v in o.data.vertices)
            fs.extend(tuple(offset+i for i in p.vertices) for p in o.data.polygons)
            uvs.extend(tuple(l.uv) for l in o.data.uv_layers.active.data)
        name='_'.join(map(str,(*key,part)));d=bpy.data.meshes.new(name);d.from_pydata(vs,[],fs);d.update()
        o=bpy.data.objects.new(name,d);coll('12_Export_Chunks').objects.link(o)
        center=sum(vs,Vector())/len(vs)
        for v in d.vertices:v.co-=center
        o.location=center;uv=d.uv_layers.new(name='AtlasUV')
        for i,value in enumerate(uvs):uv.data[i].uv=value
        d.materials.append(mats[key[1]] if key[0]=='GLOW' else atlasmat)
for o in source_objects:
    if not o.get('marker'):bpy.data.objects.remove(o,do_unlink=True)
objects=[o for o in scene.objects if o.type=='MESH'];bpy.context.view_layer.update()
triangles=sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in objects)
manifest=dict(name='Abandoned Subway',edition='Last Light / Revision 1',unit_studs=1,upper_height=32,lower_height=2,
    bounds=[300,224],spawns=[[-132,-88,32.1],[132,-88,32.1],[132,88,32.1],[-132,88,32.1]],
    objective=[0,0,35.8],extraction=[0,0,2],routes=routes,stairs=stairs,doors=door_centers,markers=markers,
    source_objects=len(source_objects),export_meshes=len(objects),triangles=triangles,native_colliders=len(native),
    lights=len(lights),upper_cells=upper_cells,texture_count=1,
    largest_mesh_triangles=max(sum(len(p.vertices)-2 for p in o.data.polygons) for o in objects))
assert manifest['largest_mesh_triangles']<10000 and len(objects)<220
payload=dict(Boxes=native,Lights=lights,SourceSpawns=[[p[0],p[2],-p[1]] for p in manifest['spawns']],Markers=markers)
(OUT/'Abandoned_Subway_Collision.json').write_text(json.dumps(payload))
(OUT/'Abandoned_Subway_Manifest.json').write_text(json.dumps(manifest,indent=2))
def luau(v):
    if isinstance(v,str):return json.dumps(v)
    if isinstance(v,(float,int)):return str(v)
    if isinstance(v,list):return '{'+','.join(luau(x) for x in v)+'}'
    return '{'+','.join(k+'='+luau(x) for k,x in v.items())+'}'
template=(ROOT/'tools/subway/ImportSetup.luau').read_text()
(OUT/'Abandoned_Subway_ImportSetup.luau').write_text(template.replace('{} --[[SUBWAY_DATA]]',luau(payload)))
bpy.ops.object.select_all(action='DESELECT')
for o in objects:o.select_set(True)
bpy.ops.export_scene.fbx(filepath=str(OUT/'Abandoned_Subway.fbx'),use_selection=True,object_types={'MESH'},apply_unit_scale=True,
    global_scale=1,axis_forward='-Z',axis_up='Y',use_triangles=True,bake_anim=False,path_mode='COPY',embed_textures=True)
bpy.ops.object.select_all(action='DESELECT');bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Abandoned_Subway.blend'))
print('SUBWAY BUILT',json.dumps({k:manifest[k] for k in ('export_meshes','triangles','native_colliders','lights')}),flush=True)
if '--skip-render' not in sys.argv:
    for name in ('Upper','Platform','Train','Stair','Cutaway'):
        for o in objects:
            if o.name.startswith('ROOF_'):o.hide_render=name=='Cutaway'
        scene.camera=bpy.data.objects['CAM_'+name];scene.render.filepath=str(OUT/('Preview_'+name+'.png'))
        bpy.ops.render.render(write_still=True)
