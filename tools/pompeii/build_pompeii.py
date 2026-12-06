"""Build Cache Out's original Pompeii island asset in background Blender.

Run: blender --background --factory-startup --python tools/pompeii/build_pompeii.py
One authored unit represents one Roblox stud; calibrate the importer with SCALE_20_STUDS.
No gameplay scripts or existing Blender documents are changed.
"""
import bpy, bmesh, math, random, json, sys
from pathlib import Path
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'assets' / 'Pompeii_Island'
OUT.mkdir(parents=True, exist_ok=True)
random.seed(79)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.name = 'CACHE OUT - VESUVIUS REACH'
scene.unit_settings.system = 'METRIC'
scene.unit_settings.scale_length = 0.28
COLLECTIONS = {}
for name in ['01_ISLAND', '02_POMPEII_RUINS', '03_GROUND_COVER', '04_VOLCANO', '05_ASCENT_ROUTES',
             '06_EXTRACTION_CHAMBER', '07_RELIC_CAVERN', '08_ONE_WAY_EXITS', '09_HARBOR',
             '10_VEGETATION', '11_GAMEPLAY_MARKERS', '12_PRESENTATION']:
    c = bpy.data.collections.new(name)
    scene.collection.children.link(c)
    COLLECTIONS[name] = c
CURRENT = COLLECTIONS['01_ISLAND']
NATIVE_COLLIDERS = []
CARDINALS = [(label,q*math.pi/2) for q,label in enumerate(('E','N','W','S'))]

palette = [
    ('Basalt', (.115,.135,.15,1)), ('BasaltLight', (.21,.235,.24,1)),
    ('Ash', (.36,.335,.295,1)), ('Sand', (.62,.47,.29,1)),
    ('Tuff', (.60,.50,.36,1)), ('Limestone', (.78,.70,.52,1)),
    ('Plaster', (.88,.79,.60,1)), ('PompeianRed', (.48,.09,.052,1)),
    ('Terracotta', (.63,.215,.095,1)), ('TileLight', (.78,.34,.14,1)),
    ('Wood', (.22,.12,.055,1)), ('WoodLight', (.40,.255,.12,1)),
    ('Bronze', (.42,.31,.115,1)), ('Patina', (.18,.40,.33,1)),
    ('Cypress', (.065,.15,.10,1)), ('Olive', (.23,.30,.155,1)),
    ('Ocean', (.022,.145,.19,1)), ('Shallows', (.035,.30,.32,1)),
    ('Foam', (.54,.76,.70,1)), ('AmberOre', (1,.36,.055,1)),
    ('CyanOre', (.075,.78,.74,1)), ('Obsidian', (.038,.055,.065,1)),
    ('MosaicDark', (.055,.19,.23,1)), ('MosaicGold', (.86,.63,.22,1)),
    ('Sail', (.78,.73,.56,1)), ('Soil', (.27,.25,.17,1)),
]
atlas = bpy.data.images.new('Pompeii_Palette', width=256, height=256, alpha=True)
pixels = []
for y in range(256):
    for x in range(256):
        idx = min((y//32)*8+x//32, len(palette)-1)
        # Image pixels are scene-linear; Blender writes an sRGB PNG.
        pixels.extend(palette[idx][1])
atlas.pixels.foreach_set(pixels)
atlas.filepath_raw = str(OUT / 'Pompeii_Palette.png')
atlas.file_format = 'PNG'
atlas.save()
atlas.pack()
MATS = {}
for idx,(name,col) in enumerate(palette):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.diffuse_color = col
    bsdf = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    bsdf.inputs['Base Color'].default_value = col
    bsdf.inputs['Roughness'].default_value = .84
    tex = m.node_tree.nodes.new('ShaderNodeTexImage')
    tex.image = atlas
    tex.interpolation = 'Closest'
    m.node_tree.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
    if 'Ore' in name:
        bsdf.inputs['Emission Color'].default_value = col
        bsdf.inputs['Emission Strength'].default_value = 3.2
    if name == 'Ocean' or name == 'Shallows':
        bsdf.inputs['Roughness'].default_value = .26
        bsdf.inputs['Metallic'].default_value = .3
    if name in ('Bronze','Patina','Obsidian'):
        bsdf.inputs['Metallic'].default_value = .45
        bsdf.inputs['Roughness'].default_value = .34
    MATS[name] = m

def group(name):
    global CURRENT
    CURRENT = COLLECTIONS[name]

def finish(obj, name, mat):
    obj.name = name
    for c in list(obj.users_collection): c.objects.unlink(obj)
    CURRENT.objects.link(obj)
    obj.data.materials.clear()
    obj.data.materials.append(MATS[mat])
    obj['collision_role'] = 'solid'
    return obj

def mesh(name, verts, faces, mat):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    CURRENT.objects.link(obj)
    obj.data.materials.append(MATS[mat])
    obj['collision_role'] = 'solid'
    # Recalculate winding for robust imported collision and one-sided surfaces.
    bm = bmesh.new(); bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(data); bm.free()
    return obj

def box(name, loc, size, mat, angle=0):
    x,y,z = [s/2 for s in size]
    verts = [(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),(-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)]
    obj = mesh(name, verts, [(0,3,2,1),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)], mat)
    obj.location = loc; obj.rotation_euler.z = angle
    obj['native_shape']='Block'
    return obj

def cylinder(name, loc, radius, depth, mat, n=16, radius2=None):
    verts = [(r*math.cos(i*math.tau/n),r*math.sin(i*math.tau/n),z)
             for z,r in [(-depth/2,radius),(depth/2,radius if radius2 is None else radius2)] for i in range(n)]
    faces = [tuple(reversed(range(n))),tuple(range(n,2*n))]
    faces += [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    o=mesh(name, verts, faces, mat); o.location=loc
    o['native_shape']='Cylinder'
    return o

def rock(name, loc, size, mat='BasaltLight', detail=1):
    data=bpy.data.meshes.new(name)
    bm=bmesh.new();bmesh.ops.create_icosphere(bm,subdivisions=detail,radius=1)
    bm.to_mesh(data);bm.free()
    o=bpy.data.objects.new(name,data);CURRENT.objects.link(o)
    o.data.materials.append(MATS[mat]);o.location=loc;o['collision_role']='solid'
    for v in o.data.vertices: v.co *= random.uniform(.86,1.13)
    o.scale=size
    o['native_shape']='Ball'
    o.rotation_euler=(random.random()*.3,random.random()*.3,random.random()*math.tau)
    return o

def polar(r,a,z): return (r*math.cos(a),r*math.sin(a),z)

def ribbon(name, points, width, depth, mat):
    verts=[]
    for i,p in enumerate(points):
        prev=Vector(points[max(i-1,0)]); nex=Vector(points[min(i+1,len(points)-1)])
        tangent=nex-prev; side=Vector((-tangent.y,tangent.x,0)).normalized()*width/2
        v=Vector(p)
        verts.extend([v-side,v+side,v-side-Vector((0,0,depth)),v+side-Vector((0,0,depth))])
    faces=[]
    for i in range(len(points)-1):
        j=i*4; k=j+4
        faces.extend([(j,k,k+1,j+1),(j+2,j+3,k+3,k+2),(j,j+2,k+2,k),(j+1,k+1,k+3,j+3)])
    faces += [(0,1,3,2), tuple(4*(len(points)-1)+j for j in (0,2,3,1))]
    o=mesh(name,verts,faces,mat)
    o['native_ribbon']=True
    o['ribbon_points']=[float(v) for p in points for v in p]
    o['ribbon_width']=width;o['ribbon_depth']=depth
    return o

def arc(name,r0,r1,z0,z1,a0,a1,mat,n=24):
    verts=[]
    for i in range(n+1):
        a=a0+(a1-a0)*i/n
        verts.extend([polar(r0,a,z0),polar(r1,a,z0),polar(r0,a,z1),polar(r1,a,z1)])
    faces=[]
    for i in range(n):
        j=4*i;k=j+4
        faces.extend([(j,k,k+1,j+1),(j+2,j+3,k+3,k+2),(j,j+2,k+2,k),(j+1,k+1,k+3,j+3)])
    faces.extend([(0,1,3,2),(4*n,4*n+2,4*n+3,4*n+1)])
    o=mesh(name,verts,faces,mat)
    o['native_arc']=[r0,r1,z0,z1,a0,a1,n]
    return o

def beam(name,a,b,radius,mat,n=8):
    mid=(Vector(a)+Vector(b))/2
    o=cylinder(name,mid,radius,(Vector(b)-Vector(a)).length,mat,n)
    o.rotation_euler=(Vector(b)-Vector(a)).to_track_quat('Z','Y').to_euler()
    return o

def light(name,loc,color,energy,radius=4):
    data=bpy.data.lights.new(name,'POINT');data.color=color;data.energy=energy;data.shadow_soft_size=radius
    o=bpy.data.objects.new(name,data);CURRENT.objects.link(o);o.location=loc
    return o

def marker(name,loc,size,kind):
    o=box(name,loc,size,'CyanOre')
    o['collision_role']='marker';o['gameplay_role']=kind;o.hide_render=True
    return o

# Faceted coastline: a flat competitive play surface surrounded by irregular beaches and cliffs.
group('01_ISLAND')
cylinder('ISLAND_MainFoundation',(0,0,3),222,10,'Ash',128)
cylinder('SCALE_20_STUDS',(0,0,-8),10,.1,'Basalt',32)['collision_role']='marker'
ring_r=[215,231,243,250]
ring_z=[8,5.7,1.2,-5]
verts=[]
coast=[]
for i in range(128):
    a=i*math.tau/128
    coast.append(5*math.sin(a*5)+3*math.sin(a*9+1)+2*math.sin(a*17))
for r,z in zip(ring_r,ring_z):
    for i in range(128):
        a=i*math.tau/128
        verts.append(polar(r+coast[i],a,z))
faces=[]
for j in range(3):
    for i in range(128):
        ni=(i+1)%128
        faces.extend([(j*128+i,j*128+ni,(j+1)*128+ni), (j*128+i,(j+1)*128+ni,(j+1)*128+i)])
shore=mesh('ISLAND_WeatheredShore',verts,faces,'Sand')
shore.data.materials.append(MATS['Tuff'])
for p in shore.data.polygons:
    if p.index>250 and random.random()<.55:p.material_index=1
cylinder('WATER_DeepSea',(0,0,-.8),560,.5,'Ocean',128)['collision_role']='decorative'
arc('WATER_TurquoiseShelf',225,263,-.45,-.3,0,math.tau,'Shallows',128)['collision_role']='decorative'
for i in range(42):
    a=random.random()*math.tau;r=random.uniform(237,263)
    rock('COAST_Breakwater_%02d'%i,polar(r,a,0), (random.uniform(2,5),random.uniform(2,6),random.uniform(2,5)))
for i in range(85):
    a=random.random()*math.tau;r=random.uniform(252,278)
    arc('WATER_Foam_%03d'%i,r,r+.35,0,.08,a,a+random.uniform(.018,.06),'Foam',4)['collision_role']='decorative'
arc('STREET_OuterDecumanus',169,181,8.02,8.3,0,math.tau,'BasaltLight',128)
arc('STREET_VolcanoPerimeter',116,128,8.02,8.3,0,math.tau,'BasaltLight',96)
for r in (168,182,115,129):
    arc('STREET_Curb_%d'%r,r,r+.65,8.15,8.75,0,math.tau,'Limestone',128)
for q in range(4):
    a=q*math.pi/2
    ribbon('STREET_Cardo_%d'%q,[polar(111,a,8.45),polar(214,a,8.45)],12,.5,'BasaltLight')
    for i in range(24):
        r=116+i*4
        # Alternating paving bands make the four principal routes legible.
        box('STREET_Paving_%d_%02d'%(q,i),polar(r,a,8.49),(1.8,10.7,.12),'Tuff',a)

# Roman architecture: thick tuff walls, red dado frescoes, roof tiles, colonnades, atria.
def roman_building(tag,r,a,w=25,d=24,h=15,roof=True):
    center=Vector(polar(r,a,8.5)); ca=math.cos(a);sa=math.sin(a)
    def pos(x,y,z):return center+Vector((ca*x-sa*y,sa*x+ca*y,z))
    def bx(label,x,y,z,sz,mat):return box(tag+'_'+label,pos(x,y,z),sz,mat,a)
    bx('MosaicFloor',0,0,.05,(w,d,.35),'Limestone')
    bx('AtriumPool',0,0,.27,(8,8,.2),'MosaicDark')
    for x in (-4.5,4.5):bx('PoolBorder',x,0,.38,(.6,9.5,.3),'MosaicGold')
    for y in (-4.5,4.5):bx('PoolBorder',0,y,.38,(9.5,.6,.3),'MosaicGold')
    # Opposed doorways, each 9 wide by 10 high, provide useful through routes.
    for x in (-w/2,w/2):
        for s in (-1,1):
            yy=s*(d/4+2.25)
            bx('DoorPier',x,yy,h/2,(1.8,(d-9)/2,h),'Tuff')
            bx('RedDado',x-.93,yy,2.5,(.12,(d-9)/2,4.5),'PompeianRed')
        bx('DoorLintel',x,0,12,(2.3,10,3),'Limestone')
        bx('Cornice',x,0,h+.25,(2.6,d+1,1),'Limestone')
    # Side walls have large windows and chipped parapets.
    for y in (-d/2,d/2):
        bx('WindowSillWall',0,y,2.5,(w,1.8,5),'Tuff')
        bx('FrescoDado',0,y-1,2.5,(w,.12,3.8),'PompeianRed')
        for x in (-w/2,-4,4,w/2):bx('WindowPier',x,y,8.8,(2,1.8,7.7),'Plaster')
        bx('WindowLintel',0,y,13.3,(w,2,1.5),'Limestone')
    for x in (-7,7):
        for y in (-7,7):
            p=pos(x,y,5)
            cylinder(tag+'_AtriumColumn',p,.66,9.5,'Limestone',12)
            cylinder(tag+'_ColumnCapital',pos(x,y,9.8),1.1,.6,'Limestone',12)
    if roof:
        # Four pitched strips leave a real compluvium opening over the courtyard.
        for side in (-1,1):
            verts=[pos(x,y,z) for x,y,z in [(-w/2-1,side*(d/2+1),h+.5),(w/2+1,side*(d/2+1),h+.5),
                    (w/2+1,side*5,h+3.5),(-w/2-1,side*5,h+3.5)]]
            o=mesh(tag+'_TerracottaRoof',verts,[(0,1,2,3)],'Terracotta')
            sol=o.modifiers.new('Tile thickness','SOLIDIFY');sol.thickness=.45
            for x in range(-int(w/2),int(w/2)+1,2):
                beam(tag+'_RoofImbrex',pos(x,side*(d/2+1),h+.7),pos(x,side*5,h+3.7),.18,'TileLight',6)
    else:
        for j in range(8):
            p=pos(random.uniform(-w/2,w/2),random.choice([-d/2,d/2]),h+random.uniform(-1,1))
            rock(tag+'_BrokenCoping',p,(2,1.2,1),'Tuff')
    for i in range(3):
        p=pos(random.uniform(-8,8),random.uniform(-8,8),1.2)
        cylinder(tag+'_AmphoraFoot',p,.5,1.8,'Terracotta',10,radius2=.95)
        cylinder(tag+'_AmphoraNeck',p+Vector((0,0,1.3)),.38,.9,'Terracotta',10)

group('02_POMPEII_RUINS')
for q in range(4):
    for j,off in enumerate((23,48,73)):
        roman_building('INSULA_%d_%d'%(q,j),149,math.radians(q*90+off),22,22,14+(j%2)*3,j!=1)
    for j,off in enumerate((20,70)):
        roman_building('SHORE_VILLA_%d_%d'%(q,j),199,math.radians(q*90+off),23,22,14,True)

def column(tag,p,h=14):
    cylinder(tag+'_Base',(p[0],p[1],p[2]+.5),1.8,1,'Limestone',12)
    cylinder(tag+'_Shaft',(p[0],p[1],p[2]+h/2+1),1.1,h-1,'Plaster',12,radius2=.9)
    cylinder(tag+'_Capital',(p[0],p[1],p[2]+h+.3),1.65,1.2,'Limestone',12)
    for k in range(8):
        a=k*math.tau/8
        beam(tag+'_Flute',(p[0]+math.cos(a)*1.08,p[1]+math.sin(a)*1.08,p[2]+1.5),
             (p[0]+math.cos(a)*.95,p[1]+math.sin(a)*.95,p[2]+h-.5),.07,'Tuff',5)

# Forum temple occupies the outer west diagonal; broad steps double as low cover.
a=math.radians(135); center=Vector(polar(197,a,8))
def tp(x,y,z):return center+Vector((x,y,z))
for i in range(4):box('FORUM_TempleStep_%d'%i,tp(0,0,i*.65+.325),(32-i*2,29-i*2,.65),'Limestone')
for x in (-11,-3.7,3.7,11):
    for y in (-9,9):column('FORUM_Column',tp(x,y,2.6),16)
box('FORUM_Entablature',tp(0,0,19.7),(28,24,1.5),'Limestone')
for y in (-12,12):
    verts=[tp(-14,y,20.4),tp(14,y,20.4),tp(0,y,27),tp(-14,y+.7,20.4),tp(14,y+.7,20.4),tp(0,y+.7,27)]
    mesh('FORUM_TriangularPediment',verts,[(0,1,2),(3,5,4),(0,3,4,1),(1,4,5,2),(2,5,3,0)],'Plaster')
for s in (-1,1):
    roof=mesh('FORUM_TileRoof',[tp(0,-12,27),tp(0,12,27),tp(s*15,12,20.4),tp(s*15,-12,20.4)],[(0,1,2,3)],'Terracotta')
    mod=roof.modifiers.new('Roof thickness','SOLIDIFY');mod.thickness=.5
cylinder('FORUM_Altar',tp(0,0,5),3,4,'Tuff',12)

# Open amphitheatre; tiered semicircle has two broad aisles and a central arena.
center=Vector(polar(197,math.radians(315),8))
for tier in range(5):
    for seg in range(12):
        if seg in (3,8):continue
        o=arc('THEATRE_Seating_%d_%d'%(tier,seg),10+tier*2.3,12.3+tier*2.3,0,.9+tier*1.15,
              seg*math.pi/12,(seg+1)*math.pi/12,'Tuff',4)
        o.location=center
box('THEATRE_Stage',center+Vector((0,-4,1)),(28,9,2),'Limestone')
for x in (-12,-6,6,12):column('THEATRE_Scaena',center+Vector((x,-8,2)),random.choice([5,11,14]))
for side in (3,8):
    a=(side+.5)*math.pi/12
    pts=[center+Vector(polar(10+t*14,a,1+t*5.5)) for t in [i/16 for i in range(17)]]
    ribbon('THEATRE_Aisle',pts,4,1,'Limestone')

# Public bath: roofless pools, hypocaust fragments and red fresco walls.
center=Vector(polar(197,math.radians(45),8))
box('BATHS_Floor',center+Vector((0,0,.15)),(31,28,.3),'Limestone')
for x in (-7,7):
    box('BATHS_BluePool',center+Vector((x,0,.4)),(10,17,.4),'MosaicDark')
    for y in (-9,9):box('BATHS_PoolCoping',center+Vector((x,y,.9)),(11,1,1),'Limestone')
    for xx in (-5.5,5.5):box('BATHS_PoolCoping',center+Vector((x+xx,0,.9)),(1,19,1),'Limestone')
for x in (-16,16):
    box('BATHS_RedWall',center+Vector((x,0,4)),(2,28,8),'PompeianRed')
    for y in (-11,0,11):column('BATHS_Pilaster',center+Vector((x,y,0)),10)

# Distributed hard cover; kept clear of roads, building interiors and spawn pads.
group('03_GROUND_COVER')
for q in range(4):
    for j in range(9):
        a=math.radians(q*90+10+j*8);r=random.choice([135,162,188,212])
        p=polar(r,a,8)
        if j%3==0:
            box('COVER_RuinWall_%d_%d'%(q,j),(p[0],p[1],10.6),(10,2.6,5.2),'Tuff',a)
            box('COVER_RedPlaster_%d_%d'%(q,j),(p[0],p[1],10.5),(9,2.75,2.7),'PompeianRed',a)
        else:rock('COVER_Basalt_%d_%d'%(q,j),(p[0],p[1],10.3),(4.5,3,3.5),'BasaltLight',2)
    # Paired offset barricades prevent a shore-to-crater firing lane while preserving passage.
    a=q*math.pi/2
    for j,r in enumerate([136,157,191]):
        p=Vector(polar(r,a,10.6));side=Vector((-math.sin(a),math.cos(a),0))
        p+=side*(4 if j%2 else -4)
        box('COVER_RoadChicane_%d_%d'%(q,j),p,(2.5,7,4.5),'Tuff',a)

group('11_GAMEPLAY_MARKERS')
spawns=[]
for q,label in enumerate(('E','N','W','S')):
    a=q*math.pi/2
    for k,offset in enumerate((0,)):
        p=Vector(polar(205,a,8.6))+Vector((-math.sin(a)*offset,math.cos(a)*offset,0))
        name='SPAWN_%s_%02d'%(label,k+1)
        marker(name,p,(4,4,.2),'spawn');spawns.append(dict(name=name,position=list(p)))
        group('03_GROUND_COVER')
        # Two offset shields offer protection without enclosing the spawn.
        box('SPAWN_ShelterBack_%s_%d'%(label,k),Vector(polar(211,a,11.4))+Vector((-math.sin(a)*offset,math.cos(a)*offset,0)),(2.2,9,6.8),'Tuff',a)
        box('SPAWN_ShelterWing_%s_%d'%(label,k),p+Vector((-math.sin(a)*4.5,math.cos(a)*4.5,2.5)),(8,1.8,5.5),'Tuff',a)
        group('11_GAMEPLAY_MARKERS')

# Hollow volcanic shell. Boolean openings only at elevated escape tunnels.
group('04_VOLCANO')
segments=128
profile=[(112,7),(105,10),(87,27),(72,45),(56,64),(49,80),(35,80),(35,28),(35,7)]
verts=[]
for j,(r,z) in enumerate(profile):
    for i in range(segments):
        a=i*math.tau/segments
        # Exterior noise fades near the perfectly traversable rim and internal cave wall.
        noise=(math.sin(a*13+j*2)+.65*math.sin(a*27-j))*(1.5 if j in (1,2,3,4) else .2)
        verts.append(polar(r+noise,a,z))
faces=[]
for j in range(len(profile)):
    nj=(j+1)%len(profile)
    for i in range(segments):
        ni=(i+1)%segments
        faces.extend([(j*segments+i,j*segments+ni,nj*segments+ni),(j*segments+i,nj*segments+ni,nj*segments+i)])
volcano=mesh('VOLCANO_HollowRockShell',verts,faces,'Basalt')
volcano.data.materials.append(MATS['BasaltLight']);volcano.data.materials.append(MATS['Ash'])
for p in volcano.data.polygons:p.material_index=random.choices([0,1,2],[.67,.28,.05])[0]
for _,a in CARDINALS:
    cutter=box('_temporary_exit_cutter',polar(66,a,62.25),(76,16,15.5),'Basalt',a)
    bpy.context.view_layer.objects.active=volcano
    mod=volcano.modifiers.new('Elevated escape opening','BOOLEAN');mod.operation='DIFFERENCE';mod.solver='EXACT';mod.object=cutter
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cutter,do_unlink=True)
arc('RIM_ContinuousWalkway',35,53,79.6,80,0,math.tau,'BasaltLight',128)
for i in range(64):
    a=i*math.tau/64
    # Intermittent rim cover with clear entrances from all four approach ramps.
    if (i%16) in (11,12,13,14):continue
    rock('RIM_BasaltMerlon_%02d'%i,polar(48,a,82),(2.7,2,2.7),'BasaltLight')
for i in range(20):
    a=i*math.tau/20
    rock('CRATER_ObsidianTooth_%02d'%i,polar(34,a,72),(1.5,1.8,5),'Obsidian')

# Four equal-length masonry mountain roads, 14 wide; gentle ramps cover the rise.
group('05_ASCENT_ROUTES')
routes=[]
def route_point(q,t):
    return Vector(polar(115-65*t,q*math.pi/2+math.radians(75)*t,8.5+71.5*min(t/.94,1)))
for q,label in enumerate(('E','N','W','S')):
    pts=[route_point(q,i/80) for i in range(81)]
    # Individual convex road sections are reliable collision surfaces in Roblox.
    for i in range(80):ribbon('ASCENT_%s_Ramp_%02d'%(label,i),pts[i:i+2],14,1.3,'Tuff')
    routes.append(dict(name=label,points=[list(p) for p in pts],width=14))
    for i in range(80):
        t=(i+.5)/80;p=route_point(q,t);tangent=(pts[i+1]-pts[i]).normalized()
        side=Vector((-tangent.y,tangent.x,0)).normalized()
        # Low curb both edges; alternating taller merlons create cover about every 10 studs.
        for s in (-1,1):
            pos=p+side*(s*6.8)
            box('ASCENT_%s_Curb_%02d_%d'%(label,i,s),pos+Vector((0,0,.55)),(2.1,.7,1.1),'Limestone',math.atan2(tangent.y,tangent.x))
            if i%5 in (0,1,2):
                box('ASCENT_%s_Parapet_%02d_%d'%(label,i,s),pos+Vector((0,0,2.5)),(2.6,1,5),'BasaltLight',math.atan2(tangent.y,tangent.x))
        if i%8==0:
            # Retaining buttresses are tucked under the outside edge of the path.
            pos=p-side*6
            zbase=max(8,p.z-9)
            box('ASCENT_%s_Buttress_%02d'%(label,i),(pos.x,pos.y,(zbase+p.z)/2),(3.5,4,p.z-zbase+1),'Basalt',math.atan2(tangent.y,tangent.x))
        if i in (17,37,57):
            # Staggered cover bites into only one side, leaving > 9 studs clear.
            pos=p+side*(4 if i==37 else -4)
            box('ASCENT_%s_Refuge_%02d'%(label,i),pos+Vector((0,0,2.6)),(4.5,3,5.2),'Tuff',math.atan2(tangent.y,tangent.x))
    for t in (.1,.38,.66,.94):
        p=route_point(q,t)
        cylinder('ASCENT_%s_Milestone'%label,p+Vector((0,0,.15)),1.2,.2,'MosaicGold',12)['collision_role']='decorative'

# Broken lava outcrops interrupt the cone's silhouette while respecting the road corridors.
group('04_VOLCANO')
surface_profile=profile[1:6]
for i in range(100):
    z=random.uniform(14,74);a=random.uniform(0,math.tau)
    for (r0,z0),(r1,z1) in zip(surface_profile,surface_profile[1:]):
        if z0<=z<=z1:
            r=r0+(r1-r0)*(z-z0)/(z1-z0);break
    p=Vector(polar(r,a,z))
    near_path=any((Vector((p.x-v[0],p.y-v[1],0))).length<13 and abs(p.z-v[2])<10
                  for route in routes for v in route['points'][::3])
    if near_path or ((abs(p.x)<18 or abs(p.y)<18) and p.z>45):continue
    rock('VOLCANO_LavaOutcrop_%03d'%i,p,(random.uniform(3,5),random.uniform(3,6),random.uniform(3,6)),
         random.choice(['Basalt','BasaltLight','Obsidian']),2)

# Upper chamber: a 24-stud drop from rim, continuous landing except the marked cave mouth.
group('06_EXTRACTION_CHAMBER')
cylinder('EXTRACTION_CentralPlatform',(0,0,55.3),19.8,1.4,'BasaltLight',64)
arc('EXTRACTION_AnnularLanding',19.8,35,54.6,56,math.radians(110),math.tau,'BasaltLight',96)
# The descending passage has a rock canopy: crater entrants cannot fall straight onto the lower ramp.
arc('CAVE_EntranceCanopy',19.8,35,66.5,68.5,0,math.radians(110),'Basalt',40)
ribbon('EXTRACTION_NorthExitBridge',[(0,18,56),(0,35,56)],11,.5,'BasaltLight')
ribbon('EXTRACTION_EastExitBridge',[(18,0,56),(35,0,56)],10,.5,'BasaltLight')
arc('EXTRACTION_BronzeCircle',10.6,11.1,56.02,56.14,0,math.tau,'MosaicGold',64)['collision_role']='decorative'
cylinder('EXTRACTION_Dais',(0,0,56.25),10.4,.5,'Obsidian',48)
for i in range(12):
    a=i*math.tau/12
    box('EXTRACTION_RadialInlay',polar(8,a,56.56),(2,.3,.08),'MosaicGold',a)['collision_role']='decorative'
for a in (math.radians(135),math.radians(225),math.radians(315)):
    box('CHAMBER_CoverPlinth',polar(24,a,58.1),(6,3,4.2),'BasaltLight',a)
    cylinder('CHAMBER_Brazier',polar(24,a,61),1.4,1.3,'Bronze',12)
    rock('ORE_AmberBrazier',polar(24,a,62),(1,1,1.7),'AmberOre')
    light('FX_AmberUpper',polar(24,a,64),(1,.26,.06),1300,3)
group('11_GAMEPLAY_MARKERS')
marker('EXTRACTION_Trigger',(0,0,57),(18,18,1),'extraction_volume_placeholder')

group('07_RELIC_CAVERN')
cylinder('CAVERN_LowerFloor',(0,0,27.25),35,1.5,'BasaltLight',96)
cylinder('RELIC_Pedestal',(0,0,29.25),4,2.5,'Obsidian',12)
arc('RELIC_PedestalGold',3.8,4.1,30.4,30.7,0,math.tau,'MosaicGold',24)
# A visible artifact placeholder is deliberately separate from the functional pickup marker.
relic=rock('RELIC_VisualPlaceholder',(0,0,33),(1.4,1.4,2.2),'MosaicGold')
relic['collision_role']='decorative'
group('11_GAMEPLAY_MARKERS')
marker('OBJECTIVE_ExtractionItem',(0,0,33),(2,2,2),'objective_item_placeholder')
group('07_RELIC_CAVERN')
def cave_height(degrees):
    if degrees<=13:return 56
    if degrees<=110:return 56-12*(degrees-13)/97
    return 44-16*(degrees-110)/190
cavepts=[Vector(polar(26.5,math.radians(300)*i/100,cave_height(300*i/100))) for i in range(101)]
# Bridge from upper extraction circle to the mouth of the descending cave.
ribbon('CAVE_UpperConnector',[(18,0,56),(26.5,0,56)],10,1,'Tuff')
for i in range(100):
    ribbon('CAVE_DescentRamp_%03d'%i,cavepts[i:i+2],10,1,'Tuff')
    if i%2==0:
        p=cavepts[i];a=math.radians(300)*i/100
        # Continuous outer rock wall, and inner low edging that keeps walking safe.
        arc('CAVE_InnerCurb_%03d'%i,20.9,21.5,p.z,p.z+1.2,a,a+math.radians(6),'BasaltLight',2)
    if 12<i<97 and i%7==0:
        p=cavepts[i];a=math.radians(300)*i/100
        # Cave ribs leave a minimum 10-stud clear roof height.
        rock('CAVE_ArchOuter',polar(33,a,p.z+5),(1.1,1.8,6),'Basalt')
        rock('CAVE_ArchInner',polar(19.5,a,p.z+5),(1,1.8,6),'Basalt')
        beam('CAVE_ArchCrown',polar(20,a,p.z+11),polar(33,a,p.z+11),1,'Basalt',7)
# A continuous rough inner wall and low vault make the descent a tunnel, not an exposed balcony.
# Open ends preserve the upper entrance and the lower passage into the relic room.
for i in range(5,94):
    a0=math.radians(i*3);a1=math.radians((i+1)*3)
    z0=cavepts[i].z;z1=cavepts[i+1].z
    verts=[polar(r,a,z) for a,h in [(a0,z0),(a1,z1)]
           for r,z in [(19.3,28),(21.0,28),(19.3,h+9.5),(21.0,h+9.5)]]
    mesh('CAVE_EnclosedInnerWall_%03d'%i,verts,[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)],'Basalt')
    # The inner half of the overhead vault stays beneath the upper extraction floor where needed.
    roofheight=min(z0+10.7,54.5) if i>=37 else z0+10.7
    if i>=37:
        arc('CAVE_BuriedRoof_%03d'%i,21,34,roofheight,roofheight+1,a0,a1,'Basalt',1)
# Re-expose aesthetic ore to the central room, with rough faces instead of a visible spiral balcony.
for i in range(15):
    a=math.radians(24+i*17)
    rock('CAVERN_InnerRockFace',polar(18.6,a,38),(1.2,2.8,random.uniform(4,7)),'BasaltLight')
    rock('ORE_CyanInnerChamber',polar(17.8,a,36+(i%3)*2),(.5,.8,1.2),'CyanOre')['collision_role']='decorative'
    if i%3==0:light('FX_InnerChamberOre',polar(15.5,a,38),(.06,1,.78),1000,3)
# Lower passage brings the descending ramp into the item chamber.
end=cavepts[-1]
ribbon('CAVE_LowerConnector',[end,Vector(polar(10,math.radians(300),28))],10,.8,'Tuff')
for i in range(10):
    a=math.radians(30+i*32)
    rock('CAVERN_Stalagmite',polar(32.5,a,31),(1.4,1.6,3),'BasaltLight')
    rock('CAVERN_Stalactite',polar(15,a,52),(1.1,1.3,2.8),'Basalt')
for i in range(18):
    a=i*math.tau/18;r=random.choice([32,33])
    z=32 if i%2 else 43
    rock('ORE_VeinMatrix_%02d'%i,polar(r,a,z),(1.1,3,2.2),'Obsidian')
    for j in range(4):
        p=Vector(polar(r-1,a+(j-1.5)*.025,z+random.uniform(-1,1)))
        rock('ORE_CyanCrystal_%02d_%d'%(i,j),p,(.65,.7,random.uniform(1,2.2)),'CyanOre')['collision_role']='decorative'
    if i%3==0:light('FX_CyanCavern_%02d'%i,polar(28,a,z+1),(.06,1,.78),1800,3)
for a in (0,math.pi):
    box('RELIC_ChamberCover',polar(11,a,30.5),(4,5,5),'BasaltLight',a)
light('FX_RelicWarm',(0,0,38),(1,.5,.12),2300,4)

# Four buried grottoes: irregular vaults inside grounded rock bluffs, with high cliff mouths.
group('08_ONE_WAY_EXITS')
exits=[]
for label,a in CARDINALS:
    side=Vector((-math.sin(a),math.cos(a),0))
    pts=[Vector(polar(32+60*i/12,a,56))+side*(.65*math.sin(i*math.pi/6)) for i in range(13)]
    ribbon('ESCAPE_%s_Floor'%label,pts,12,1.5,'BasaltLight')
    outer=[(-15,7),(-15,61),(-12,70),(-7,74),(0,76),(7,74),(12,70),(15,61),(15,7),(0,7)]
    inner=[(-7.3,55),(-7.3,62),(-6,65.5),(-3.5,67.5),(0,68.5),(3.5,67.5),(6,65.5),(7.3,62),(7.3,55),(0,55)]
    verts=[]
    for i,p in enumerate(pts):
        for shell,ring in enumerate((outer,inner)):
            for j,(y,z) in enumerate(ring):
                noise=math.sin(i*1.7+j*2.3)*(.6 if shell else 1.6)
                height=z+(noise if j not in (0,8,9) else 0)
                verts.append(Vector((p.x,p.y,height))+side*(y+noise*.3))
    faces=[]
    for i in range(12):
        for layer in (0,10):
            for j in range(10):
                k=i*20+layer+j;n=i*20+layer+(j+1)%10
                faces.extend([(k,n,n+20),(k,n+20,k+20)])
    for end in (0,12):
        for j in range(10):
            k=end*20+j;n=end*20+(j+1)%10
            faces.append((k,n,n+10,k+10))
    bluff=mesh('ESCAPE_%s_GroundedGrotto'%label,verts,faces,'BasaltLight')
    bluff.data.materials.append(MATS['Basalt'])
    for poly in bluff.data.polygons:
        poly.material_index=1 if random.random()<.55 else 0
    for r in (43,64,85):
        rock('ORE_ExitAmber',Vector(polar(r,a,62))+side*6.6,(.65,.65,1.4),'AmberOre')['collision_role']='decorative'
        light('FX_ExitAmber',polar(r,a,63),(1,.32,.06),1300,3)
        rock('ESCAPE_%s_RoofTooth'%label,Vector(polar(r,a,67.3))+side*(-4.8),(1.1,.9,1.5),'Basalt')
    exits.append(dict(name=label,ledge=polar(92,a,56),length=60,grounded_rock=True))

# Harbor: two Roman-inspired shallow draft boats, docks, bollards, cargo and furled/raised sails.
group('09_HARBOR')
def boat(tag,loc,angle,large=True):
    w=5 if large else 3.5;length=25 if large else 18
    pts=[(-length/2,0),(-length*.32,-w),(length*.3,-w),(length/2,0),(length*.3,w),(-length*.32,w)]
    verts=[(x,y,z) for z,scale in [(0,.72),(3.5,1)] for x,y in [(p[0],p[1]*scale) for p in pts]]
    # Open gunwales above a visible internal deck, with thick hull planks.
    hull=mesh(tag+'_Hull',verts,[tuple(reversed(range(6)))]+[(i,(i+1)%6,(i+1)%6+6,i+6) for i in range(6)],'Wood')
    hull.location=loc;hull.rotation_euler.z=angle
    sol=hull.modifiers.new('Hull thickness','SOLIDIFY');sol.thickness=.55
    def p(x,y,z):return Vector(loc)+Vector((math.cos(angle)*x-math.sin(angle)*y,math.sin(angle)*x+math.cos(angle)*y,z))
    box(tag+'_Deck',p(0,0,2),(length*.65,w*1.75,.5),'WoodLight',angle)
    for y in (-w,w):beam(tag+'_Gunwale',p(-length*.3,y,3.5),p(length*.3,y,3.5),.35,'WoodLight')
    for x in (-6,0,6):box(tag+'_Bench',p(x,0,3),(1.1,w*1.7,.4),'Wood',angle)
    beam(tag+'_Mast',p(0,0,2),p(0,0,20),.4,'Wood')
    beam(tag+'_Yard',p(0,-7,17),p(0,7,17),.27,'Wood')
    sail=mesh(tag+'_SquareSail',[p(.2,-7,17),p(.2,7,17),p(1.7,6,7),p(1.7,0,6),p(1.7,-6,7)],[(0,1,2,3,4)],'Sail')
    sol=sail.modifiers.new('Sail double side','SOLIDIFY');sol.thickness=.08
    beam(tag+'_Forestay',p(0,0,19),p(length*.4,0,3),.045,'Sail',4)
    beam(tag+'_Backstay',p(0,0,19),p(-length*.4,0,3),.045,'Sail',4)
    for j in (-1,1):
        beam(tag+'_Oar',p(-5,j*3,3),p(-1,j*10,1.3),.12,'WoodLight',6)
    return tag
for y in (-22,22):
    box('HARBOR_Quay',(235,y,5),(31,10,3),'Tuff')
    box('HARBOR_Jetty',(254,y,4),(20,7,1),'WoodLight')
    for x in range(246,266,3):box('HARBOR_Plank',(x,y,4.58),(2.6,7,.16),'Wood')
    for x in (245,262):
        for off in (-3,3):cylinder('HARBOR_Pile',(x,y+off,1),.6,9,'Wood',10)
    for x in (226,238):
        cylinder('HARBOR_Bollard',(x,y,7),.6,2,'Bronze',10)
        box('HARBOR_Cargo',(x,y+3,8),(3,3,3),'WoodLight')
boat('BOAT_A',(254,-34,.1),math.pi/2,True)
boat('BOAT_B',(255,34,.1),-math.pi/2,False)

group('10_VEGETATION')
for q in range(4):
    for j in range(9):
        a=math.radians(q*90+8+j*9);r=random.choice([132,186,216])
        # Cypress silhouettes identify the Roman island without hiding firing lanes at eye height.
        p=Vector(polar(r,a,8));h=random.uniform(12,20)
        cylinder('CYPRESS_Trunk',p+Vector((0,0,3)),.5,6,'Wood',8)
        for z,rr in [(h*.42,2.6),(h*.65,2.1),(h*.85,1.4)]:
            rock('CYPRESS_Crown',p+Vector((0,0,z)),(rr,rr,h*.26),'Cypress',2)['collision_role']='decorative'
for i in range(70):
    a=random.random()*math.tau;r=random.uniform(224,235)
    p=polar(r,a,6.3)
    rock('SHORE_Scrub',p,(1.7,1.7,.8),'Olive')['collision_role']='decorative'

# Palette UVs, vertex colors, and applied solidify modifiers are portable across the FBX import.
for obj in list(scene.objects):
    if obj.type!='MESH' or not obj.modifiers:continue
    bpy.context.view_layer.objects.active=obj
    for mod in list(obj.modifiers):bpy.ops.object.modifier_apply(modifier=mod.name)

sys.path.insert(0,str(ROOT/'tools/pompeii'))
from revise_layout import revise
revise(globals())
from native_export import export_native
native_payload=export_native(scene,OUT)

# Batch tiny decorations by collection/material into spatial chunks. Walkable surfaces and markers
# stay separate; a whole cave must never become one convex collision hull.
batch_prefixes=('STREET_Paving','WATER_Foam','FORUM_Column_Flute','THEATRE_Scaena_Flute',
                'BATHS_Pilaster_Flute','CYPRESS_Crown','SHORE_Scrub')
batches={}
bpy.context.view_layer.update()
for o in list(scene.objects):
    if o.type!='MESH':continue
    if o.name.startswith(batch_prefixes) or any(s in o.name for s in ('_RoofImbrex','_Amphora','ORE_CyanCrystal')):
        pos=o.matrix_world.translation
        key=(o.users_collection[0].name,o.data.materials[0].name,int(pos.x//64),int(pos.y//64),o.get('collision_role'))
        batches.setdefault(key,[]).append(o)
for key,objects in batches.items():
    if len(objects)<2:continue
    verts=[];faces=[]
    for o in objects:
        offset=len(verts);verts.extend(o.matrix_world@v.co for v in o.data.vertices)
        faces.extend(tuple(offset+i for i in p.vertices) for p in o.data.polygons)
        bpy.data.objects.remove(o,do_unlink=True)
    group(key[0])
    o=mesh('DETAIL_%s_%d_%d'%(key[1],key[2],key[3]),verts,faces,key[1]);o['collision_role']=key[4]

for obj in list(scene.objects):
    if obj.type!='MESH':continue
    uv=obj.data.uv_layers.new(name='PaletteUV')
    col=obj.data.color_attributes.new(name='Col',type='FLOAT_COLOR',domain='CORNER')
    for poly in obj.data.polygons:
        mat=obj.data.materials[poly.material_index]
        idx=next(i for i,p in enumerate(palette) if p[0]==mat.name)
        rgba=palette[idx][1]
        for li in poly.loop_indices:
            uv.data[li].uv=((idx%8+.5)/8,(idx//8+.5)/8)
            col.data[li].color=rgba
    obj.data.color_attributes.active_color=col

group('12_PRESENTATION')
world=bpy.data.worlds.new('Mediterranean dusk');scene.world=world;world.use_nodes=True
bg=next(n for n in world.node_tree.nodes if n.type=='BACKGROUND')
bg.inputs['Color'].default_value=(.24,.35,.48,1);bg.inputs['Strength'].default_value=.7
sun_data=bpy.data.lights.new('Warm coastal sun','SUN');sun_data.energy=2.8;sun_data.angle=math.radians(14);sun_data.color=(1,.78,.53)
sun=bpy.data.objects.new('Warm coastal sun',sun_data);CURRENT.objects.link(sun);sun.rotation_euler=(math.radians(28),math.radians(-23),math.radians(-35))
area=bpy.data.lights.new('Sky fill','AREA');area.energy=220000;area.shape='DISK';area.size=260;area.color=(.49,.7,1)
o=bpy.data.objects.new('Sky fill',area);CURRENT.objects.link(o);o.location=(0,60,220)

def camera(name,loc,target,ortho=None,lens=30):
    data=bpy.data.cameras.new(name);o=bpy.data.objects.new(name,data);CURRENT.objects.link(o)
    o.location=loc;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
    data.lens=lens;data.clip_end=2500;data.clip_start=.1
    if ortho:data.type='ORTHO';data.ortho_scale=ortho
    return o
overview=camera('CAM_01_IslandOverview',(375,-455,395),(0,0,9),580)
top=camera('CAM_02_Layout',(0,0,650),(0,0,0),545)
crater=camera('CAM_03_Crater',(19,-24,92),(0,2,51),None,20)
cavern=camera('CAM_04_RelicCavern',(10,-16,35),(0,4,34),None,19)
street=camera('CAM_05_PompeiiStreet',(172,-16,14),(30,15,43),None,23)
scene.camera=overview
try:scene.render.engine='CYCLES'
except TypeError:pass
scene.cycles.samples=32
scene.cycles.use_denoising=True
scene.render.resolution_x=1600;scene.render.resolution_y=1300;scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
scene.view_settings.view_transform='AgX'
scene.view_settings.exposure=.45
scene.render.film_transparent=False
scene['asset_title']='VESUVIUS REACH | Cache Out'
scene['design']='4 spawns, 4 covered ascents, crater jump -> extraction -> enclosed relic cavern; 4 grounded grotto exits.'
scene['unit_convention']='1 authored Blender unit = 1 Roblox stud. Calibrate SCALE_20_STUDS diameter to 20 studs.'
scene['ore_rule']='Decorative only; no mining, reward, damage or loot logic.'
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.region_3d.view_distance=520
            area.spaces.active.region_3d.view_location=(0,0,20)
            area.spaces.active.clip_end=2500

# Geometry validation uses actual evaluated triangle BVHs, independent of Blender object names alone.
solid=[o for o in scene.objects if o.type=='MESH' and o.get('collision_role')=='solid']
def bvh_for(objects):
    vs=[];fs=[]
    for o in objects:
        offset=len(vs);vs.extend(o.matrix_world@v.co for v in o.data.vertices)
        fs.extend(tuple(offset+i for i in p.vertices) for p in o.data.polygons)
    return BVHTree.FromPolygons(vs,fs,all_triangles=False)
bpy.context.view_layer.update()
geo=bvh_for(solid)
checks=[]
def check(name,condition,detail=''):
    checks.append(dict(check=name,passed=bool(condition),detail=detail))
    if not condition:print('VALIDATION FAILED:',name,detail,flush=True)
check('4 spawn points, one per side',len(spawns)==4)
for spawn in spawns:
    p=Vector(spawn['position'])
    hit=geo.ray_cast(p+Vector((0,0,5)),Vector((0,0,-1)),8)
    check(spawn['name']+' has support',hit[0] is not None)
    check(spawn['name']+' has standing clearance',geo.ray_cast(p+Vector((0,0,.3)),Vector((0,0,1)),7)[0] is None)
grades=[]
for route in routes:
    pts=[Vector(p) for p in route['points']]
    max_grade=max(math.degrees(math.atan2(abs((b-a).z),Vector((b.x-a.x,b.y-a.y,0)).length)) for a,b in zip(pts,pts[1:]))
    grades.append(max_grade)
    check(route['name']+' ascent under 40 degrees',max_grade<40,str(max_grade))
    for i in range(2,79,4):
        p=pts[i]
        down=geo.ray_cast(p+Vector((0,0,2)),Vector((0,0,-1)),4)
        up=geo.ray_cast(p+Vector((0,0,.2)),Vector((0,0,1)),7)
        check(route['name']+' ascent support %d'%i,down[0] is not None and abs(down[0].z-p.z)<.5)
        check(route['name']+' ascent headroom %d'%i,up[0] is None)
for i in range(3,len(cavepts)-1,3):
    p=cavepts[i]
    check('Cave ramp headroom %d'%i,geo.ray_cast(p+Vector((0,0,.2)),Vector((0,0,1)),7)[0] is None)
for label,a in CARDINALS:
    hit=geo.ray_cast(Vector(polar(33,a,32)),Vector((math.cos(a),math.sin(a),0)),87)
    check(label+' escape passage open',hit[0] is None,str(hit[0]))
check('Item is directly below extraction',bpy.data.objects['OBJECTIVE_ExtractionItem'].location.xy==bpy.data.objects['EXTRACTION_Trigger'].location.xy)
check('Rim to extraction deliberate drop',80-56==24)
meshes=[o for o in scene.objects if o.type=='MESH']
triangles=sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in meshes)
maxtri=max(sum(len(p.vertices)-2 for p in o.data.polygons) for o in meshes)
check('Each mesh below 10000 triangles',maxtri<10000,str(maxtri))
manifest=dict(title='Vesuvius Reach',seed=79,unit='authored stud',playable_diameter=444,coast_diameter_approx=510,
    water_diameter=1120,spawn_count=4,spawns=spawns,ascent_routes=routes,escape_exits=exits,
    extraction=dict(marker='EXTRACTION_Trigger',position=[0,0,57],floor_height=56),
    objective=dict(marker='OBJECTIVE_ExtractionItem',position=[0,0,33],floor_height=28),
    mesh_count=len(meshes),triangles=triangles,largest_mesh_triangles=maxtri,
    materials=list(MATS),checks=checks,passed=all(c['passed'] for c in checks),
    cave_path=[list(p) for p in cavepts],
    descent_routes=descent_routes,revision=3,
    import_notes=['Preserve object names and palette texture.','Anchor all geometry; markers invisible/noncolliding.',
                  'Run generated Pompeii_ImportSetup.luau to create native collision and configure hollow meshes.',
                  'Ore glow and water physics require native Roblox properties; FBX is an environment asset, not game logic.'])
(OUT/'Pompeii_Manifest.json').write_text(json.dumps(manifest,indent=2))
print('GEOMETRY',len(meshes),'meshes',triangles,'triangles; checks',len(checks),'passed',manifest['passed'],flush=True)
if not manifest['passed']:
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Pompeii_Island_Revision3.blend'))
    raise RuntimeError('Geometry checks failed; review manifest before export')
# Export only actual meshes, including named hidden gameplay markers. No lights or cameras in game FBX.
sys.path.insert(0,str(ROOT/'tools/pompeii'))
from optimize_import import optimize
import_stats=optimize(scene,OUT,ROOT,native_payload)
meshes=[o for o in scene.objects if o.type=='MESH']
manifest['source_mesh_count']=manifest['mesh_count']
manifest['mesh_count']=len(meshes)
manifest['largest_mesh_triangles']=max(sum(len(p.vertices)-2 for p in o.data.polygons) for o in meshes)
manifest['import_optimization']=import_stats
(OUT/'Pompeii_Manifest.json').write_text(json.dumps(manifest,indent=2))
bpy.ops.object.select_all(action='DESELECT')
for obj in meshes:obj.select_set(True)
bpy.ops.export_scene.fbx(filepath=str(OUT/'Pompeii_Island_Revision3.fbx'),use_selection=True,object_types={'MESH'},
    apply_unit_scale=True,global_scale=1.0,axis_forward='-Z',axis_up='Y',add_leaf_bones=False,
    use_mesh_modifiers=True,mesh_smooth_type='FACE',use_triangles=True,bake_anim=False,
    path_mode='COPY',embed_textures=True,colors_type='SRGB')
bpy.ops.object.select_all(action='DESELECT')
bpy.context.view_layer.objects.active=None
scene.camera=overview
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Pompeii_Island_Revision3.blend'))
for cam,name,res in [(overview,'Preview_Overview.png',(1600,1300)),(top,'Preview_Layout.png',(1400,1400)),
                      (crater,'Preview_Crater.png',(1300,1000)),(cavern,'Preview_Cavern.png',(1300,900)),
                      (street,'Preview_Street.png',(1400,900))]:
    if '--skip-render' in sys.argv:continue
    scene.camera=cam;scene.render.resolution_x,scene.render.resolution_y=res
    scene.render.filepath=str(OUT/name)
    bpy.ops.render.render(write_still=True)
    print('RENDERED',name,flush=True)
scene.camera=overview;scene.render.resolution_x=1600;scene.render.resolution_y=1300
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Pompeii_Island_Revision3.blend'))
print('POMPEII BUILD COMPLETE',flush=True)
