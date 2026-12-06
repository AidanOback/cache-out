"""Create a separate art-first Pompeii expansion; never changes live Rojo/runtime assets."""
import bpy, bmesh, math, random, json, sys, re
from pathlib import Path
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'assets/Pompeii_Vast'
OUT.mkdir(parents=True,exist_ok=True)
sys.path.insert(0,str(ROOT/'tools/pompeii'))
# Reuse the editable original buildings, palette and mesh helpers, before consolidation/export.
source=(ROOT/'tools/pompeii/build_pompeii.py').read_text()
prefix=source.split("\nsys.path.insert(0,str(ROOT/'tools/pompeii'))\nfrom revise_layout")[0]
prefix=prefix.replace("OUT = ROOT / 'assets' / 'Pompeii_Island'", "OUT = ROOT / 'assets' / 'Pompeii_Vast'")
g={'__file__':str(ROOT/'tools/pompeii/build_pompeii.py'),'__name__':'vast_base'}
exec(compile(prefix,'pompeii_editable_base','exec'),g)
from revise_layout import revise
revise(g)
scene=g['scene'];random.seed(41079)
box,rock,mesh,arc,ribbon,cylinder,beam,group,polar,light,marker=[g[k] for k in
    ('box','rock','mesh','arc','ribbon','cylinder','beam','group','polar','light','marker')]
def Z(z):return 8+(z-8)*1.65
def P(p):return Vector((p[0]*2.5,p[1]*2.5,Z(p[2])))
def remove(o):bpy.data.objects.remove(o,do_unlink=True)
def matrix_scale(center,factor=1.25):
    center=Vector(center)
    return Matrix.Translation(P(center))@Matrix.Diagonal((factor,factor,factor,1))@Matrix.Translation(-center)

# Preserve human-sized architecture while spreading districts over a 6.25x larger land area.
bpy.context.view_layer.update()
for o in list(scene.objects):
    if o.type=='LIGHT':remove(o);continue
    if o.type!='MESH':continue
    n=o.name;coll=o.users_collection[0].name
    if n.startswith(('CAVE_','ESCAPE_','ORE_','FX_','POMPEII_REVISION','CAVERN_Inner')):remove(o);continue
    if n.startswith(('RIM_BasaltMerlon','CRATER_ObsidianTooth','EXTRACTION_Landing')):remove(o);continue
    if n.startswith('WATER_Foam'):remove(o);continue
    if n=='SCALE_20_STUDS':continue
    if o.get('collision_role')=='marker':
        o.matrix_world=matrix_scale(o.matrix_world.translation,1)@o.matrix_world
        continue
    center=None
    match=re.match(r'(INSULA|SHORE_VILLA)_(\d)_(\d)',n)
    if match:
        kind,q,j=match.group(1),int(match.group(2)),int(match.group(3))
        r,off=(149,(23,48,73)[j]) if kind=='INSULA' else (199,(20,70)[j])
        center=polar(r,math.radians(q*90+off),8)
    elif n.startswith('FORUM_'):center=polar(197,math.radians(135),8)
    elif n.startswith('THEATRE_'):center=polar(197,math.radians(315),8)
    elif n.startswith('BATHS_'):center=polar(197,math.radians(45),8)
    elif n.startswith('BOAT_A'):center=(254,-34,.1)
    elif n.startswith('BOAT_B'):center=(255,34,.1)
    elif n.startswith('HARBOR_'):center=(245,-22 if o.matrix_world.translation.y<0 else 22,0)
    elif n.startswith('CYPRESS_'):center=(o.location.x,o.location.y,8)
    elif re.match(r'SPAWN_[ENWS]_',n):center=polar(208,'ENWS'.index(n[6])*math.pi/2,8)
    if center is not None:o.matrix_world=matrix_scale(center,1.35)@o.matrix_world
    elif coll in ('03_GROUND_COVER','09_HARBOR','10_VEGETATION') or n.startswith('VOLCANO_LavaOutcrop'):
        # Scene meshes with baked world vertices use their actual bounds center.
        center=sum((o.matrix_world@Vector(v) for v in o.bound_box),Vector())/8
        o.matrix_world=matrix_scale(center,1.35)@o.matrix_world
    elif n.startswith(('RELIC_','EXTRACTION_Dais','EXTRACTION_BronzeCircle','EXTRACTION_Radial')):
        o.matrix_world=Matrix.Translation((0,0,Z(28)-28 if n.startswith('RELIC') else Z(56)-56))@o.matrix_world
    else:
        o.matrix_world=Matrix.Translation((0,0,8-8*1.65))@Matrix.Diagonal((2.5,2.5,1.65,1))@o.matrix_world

# A horizon-sized ocean and gentle, irregular surf give the enlarged coast a sense of distance.
remove(bpy.data.objects['WATER_DeepSea'])
group('01_ISLAND')
for x in range(-4,4):
    for y in range(-4,4):
        box('WATER_DeepSeaTile',((x+.5)*1000,(y+.5)*1000,Z(-.8)),(1000,1000,.5),'Ocean')['collision_role']='decorative'
for i in range(160):
    a=i*math.tau/160;r=640+15*math.sin(a*5)+8*math.sin(a*9+1)
    arc('WATER_BreakingSurf',r,r+random.uniform(.5,1.5),Z(-.3)+.1,Z(-.3)+.16,a,a+random.uniform(.01,.026),'Foam',4)['collision_role']='decorative'

# The old broad circle becomes a broken ceremonial terrace with relief stonework.
group('06_EXTRACTION_CHAMBER')
for q in range(4):
    a=q*math.pi/2
    arc('UPPER_Landing',49.5,86.5,Z(56)-1.6,Z(56),a+math.radians(78),a+math.pi/2,'BasaltLight',8)
    for j in range(8):
        t=a+math.radians(80+j)
        rock('UPPER_FracturedLedge',polar(83,t,Z(56)-1.2),(3,2.6,2.5),'BasaltLight',2)
    for j in range(7):
        t=a+math.radians(12+j*10)
        arc('UPPER_RomanMosaic',33,34,Z(56)+.035,Z(56)+.13,t,t+.025,'MosaicGold',2)['collision_role']='decorative'
    for r in (20,34,44):
        a1=a+.30
        box('UPPER_BrokenPillarBase',polar(r,a1,Z(56)+.8),(3.2,3.2,1.6),'Limestone',a1)
        cylinder('UPPER_ColumnStump',polar(r,a1,Z(56)+3),1.2,4.4,'Tuff',12)

# Rock materials retain the existing baked palette; additional strata are geometry, not shaders.
def spike(name,p,r,h,mat='BasaltLight',seed=0,down=False):
    rng=random.Random(seed);verts=[];rings=7;n=9
    for j in range(rings):
        t=j/(rings-1);rr=r*(1-t)**.72+.08
        offset=Vector((math.sin(t*3+seed)*r*.17*t,math.cos(t*4+seed)*r*.15*t,0))
        for k in range(n):
            a=k*math.tau/n;noise=rng.uniform(.82,1.14)
            verts.append(Vector(p)+offset+Vector((rr*math.cos(a)*noise,rr*math.sin(a)*noise,(-1 if down else 1)*h*t)))
    faces=[tuple(reversed(range(n)))]
    for j in range(rings-1):
        for k in range(n):faces.append((j*n+k,j*n+(k+1)%n,(j+1)*n+(k+1)%n,(j+1)*n+k))
    faces.append(tuple((rings-1)*n+k for k in range(n)))
    o=mesh(name,verts,faces,mat)
    o.data.materials.append(g['MATS']['Basalt'])
    for poly in o.data.polygons:poly.material_index=int(poly.index%9 in (2,3))
    return o

def vault(name,pts,width=23,height=16,seed=1,side_entry=False):
    """Closed rock shell around an open-ended irregular horseshoe passage."""
    n=12;verts=[];rng=random.Random(seed)
    for i,p in enumerate(pts):
        tangent=Vector(pts[min(i+1,len(pts)-1)])-Vector(pts[max(i-1,0)])
        side=Vector((-tangent.y,tangent.x,0)).normalized()
        for layer in (0,1):
            for j in range(n+1):
                t=j*math.pi/n
                jitter=.35*math.sin(i*1.7+j*2.1)+.24*math.sin(j*4.7+i*.6)
                w=width/2+(3.4 if layer else 0)+jitter
                h=height+(3.5 if layer else 0)+jitter*1.8
                verts.append(Vector(p)+side*(math.cos(t)*w)+Vector((0,0,math.sin(t)*h-.35)))
    faces=[];stride=2*(n+1)
    for i in range(len(pts)-1):
        for layer in (0,1):
            for j in range(n):
                if side_entry and i<4 and j<4:continue
                k=i*stride+layer*(n+1)+j
                faces.append((k,k+1,k+stride+1,k+stride))
        for j in (0,n):
            if side_entry and i<4 and j==0:continue
            k=i*stride+j;faces.append((k,k+stride,k+stride+n+1,k+n+1))
        if side_entry and i<4:
            k=i*stride+4;faces.append((k,k+n+1,k+stride+n+1,k+stride))
    for end in (0,len(pts)-1):
        for j in range(n):
            if side_entry and end==0 and j<4:continue
            k=end*stride+j;faces.append((k,k+n+1,k+n+2,k+1))
    if side_entry:
        for j in range(4):
            k=4*stride+j;faces.append((k,k+1,k+n+2,k+n+1))
    o=mesh(name,verts,faces,'Basalt')
    o.data.materials.append(g['MATS']['BasaltLight'])
    for poly in o.data.polygons:poly.material_index=int(poly.index%7 in (0,1))
    return o

descent_routes=[];exit_routes=[];floor=Z(28);upper=Z(56)
for q,label in enumerate('ENWS'):
    a=q*math.pi/2
    group('07_RELIC_CAVERN')
    pts=[Vector(polar(66.25,a+math.radians(74)*i/48,upper-(upper-floor-18)*max(0,(i-8)/40))) for i in range(49)]
    route=[Vector(polar(47,a,upper))]+pts
    ribbon('CAVE_'+label+'_NaturalDescent',route,22,1.8,'BasaltLight')
    vault('CAVE_'+label+'_SculptedVault',pts,25,17,seed=81,side_entry=True)
    # Crater-facing high rock canopy closes the shortcut onto the descending floor.
    for i in range(26):
        t=a+math.radians(74)*i/25
        rock('CAVE_'+label+'_BuriedCrown',polar(66.25,t,upper+22),(8.5,8,5.5),'Basalt',2)
    # Natural inner chamber faces, with shared geometry rotated exactly around the four sides.
    for i in range(22):
        t=a+math.radians(10+57*i/21)
        ztop=upper+11-(upper-floor-18)*i/24
        height=ztop-floor
        rng=random.getstate();random.seed(520+i)
        face=rock('CAVERN_'+label+'_ColumnarWall',polar(49,t,floor+height/2),(4.3,5,height*.54),'BasaltLight',2)
        face.rotation_euler=(0,0,t)
        random.setstate(rng)
    # Detailed falls: rock lips, lateral stalagmites and a clear flat landing in the lower cave.
    tip=pts[-1];ta=a+math.radians(74);side=Vector((math.cos(ta),math.sin(ta),0))
    for sign in (-1,1):
        spike('DROP_'+label+'_StoneButtress',tip+side*sign*13-Vector((0,0,18)),3.2,20,'Basalt',99+sign)
        for j in range(3):
            rock('DROP_'+label+'_Fracture',tip+side*sign*(10.5+j*.6)-Vector((0,0,3+j*4)),(2,2.7,3),'BasaltLight',2)['collision_role']='decorative'
    for j in range(4,46,8):
        p=pts[j];t=a+math.radians(74)*j/48
        for k in range(4):
            spike('ORE_'+label+'_Descent',p+Vector((math.cos(t)*10.6,math.sin(t)*10.6,3+k*.8)),.4,1.8,'CyanOre',j+k)['collision_role']='decorative'
        light('FX_Descent_'+label,p+Vector((0,0,6)),(.10,.75,1),1800,4)
    descent_routes.append(dict(name=label,points=[list(p) for p in route],drop=18,width=22))
    # Same winding lower escape passage on every side. Its exterior is buried in a rocky buttress.
    ptsout=[]
    for i in range(35):
        r=78+222*i/34;t=a+math.radians(2.4)*math.sin(i/34*math.pi*2)
        ptsout.append(Vector(polar(r,t,floor)))
    group('08_ONE_WAY_EXITS')
    ribbon('ESCAPE_'+label+'_RockFloor',ptsout,23,2,'BasaltLight')
    vault('ESCAPE_'+label+'_NaturalTunnel',ptsout,27,18,91)
    for i in range(4,33,5):
        p=ptsout[i]
        side=Vector((-math.sin(a),math.cos(a),0))
        spike('ESCAPE_'+label+'_Stalactite',p+side*8+Vector((0,0,16)),1.2,4.4,'BasaltLight',i,True)
        rock('ORE_'+label+'_Amber',p-side*12+Vector((0,0,6)),(1.3,1,2),'AmberOre',2)['collision_role']='decorative'
        light('FX_Exit_'+label,p+Vector((0,0,7)),(1,.36,.12),1500,4)
    # Preserve the mouth's one-way drop, and keep the nearby climb corridor free.
    for r in (238,257,278,295):
        for sign in (-1,):
            t=a-math.radians(6)
            rock('ESCAPE_'+label+'_WeatheredBluff',polar(r,t,27),(21,13,24),'Basalt',2)
        rock('ESCAPE_'+label+'_VaultedMouthRock',polar(r,a,floor+23),(18,20,6),'BasaltLight',2)
    exit_routes.append(dict(name=label,points=[list(p) for p in ptsout],width=23,drop=floor-8))

# Large stone spikes make readable, meaningful fighting cover instead of wall boxes.
group('07_RELIC_CAVERN')
spikes=[]
for q in range(4):
    for j,(r,deg,h) in enumerate(((20,28,11),(32,48,16),(40,23,10),(29,72,8))):
        a=math.radians(q*90+deg);p=Vector(polar(r,a,floor-.3))
        spike('CAVERN_CoverSpire',p,3.2 if j%2 else 2.5,h,'BasaltLight',200+j)
        rock('CAVERN_SpireRoot',p+Vector((0,0,.6)),(4.6,4.2,1.6),'Basalt',2)
        spikes.append(dict(position=list(p),height=h,radius=3.2))
        for k in range(3):
            spike('CAVERN_SpireCluster',p+Vector((math.cos(a+k)*4,math.sin(a+k)*4,0)),.8,2.2+k,'BasaltLight',k)
    for j in range(5):
        a=math.radians(q*90+15+j*13)
        spike('CAVERN_HangingSpire',polar(40,a,upper-2),1.8,7+j%3*2,'Basalt',300+j,True)
    for j in range(18):
        a=math.radians(q*90+8+j*4.4);r=15+(j%5)*6
        rock('CAVERN_CeilingStrata',polar(r,a,upper-5),(8,6,3.8),'BasaltLight',2)
        if j%3==0:spike('CAVERN_CeilingTooth',polar(r,a,upper-7),1.2,5+j%4,'Basalt',320+j,True)
    for r in (25,44):
        a=math.radians(q*90+54)
        for k in range(5):
            spike('ORE_CavernCrystal',Vector(polar(r,a,floor+.4))+Vector((k*.7,0,0)),.65,2.3+k*.3,'CyanOre',k)['collision_role']='decorative'
        light('FX_CavernOre',polar(r,a,floor+4),(.10,.80,.95),3300,5)
light('FX_PedestalWarm',(0,0,floor+10),(1,.66,.24),4200,5)
# Stone flags suggest an excavated sanctuary inside the natural cave, without filling the chamber.
for i in range(40):
    a=i*math.tau/40;r=12+random.random()*30
    if min(abs(math.sin(2*a)),abs(math.cos(2*a)))<.18:continue
    box('CAVERN_AncientFlagstone',polar(r,a,floor+.045),(random.uniform(1.4,3),random.uniform(1,2.2),.08),'Tuff',a)['collision_role']='decorative'

# Raised mineral seams and loose scree enrich the cavern floor without creating ankle-high blockers.
for i in range(180):
    a=random.random()*math.tau;r=random.uniform(10,45)
    rock('CAVERN_MineralScree',polar(r,a,floor+.09),(random.uniform(.15,.65),random.uniform(.2,.7),.12),random.choice(('Basalt','BasaltLight','Tuff')))['collision_role']='decorative'

# Add districts at human scale: villas, alleys, ruins and workshops across the enlarged island.
group('02_POMPEII_RUINS')
for q in range(4):
    for j,(r,off) in enumerate(((340,18),(360,42),(344,69),(415,13),(416,36),(430,59),(482,44),(500,82))):
        g['roman_building']('VAST_INSULA_%d_%d'%(q,j),r,math.radians(q*90+off),random.choice((24,28,32)),random.choice((24,28)),random.choice((15,18,21)),j%3!=0)
    # Roadside portico gives the vast approach a sequence of usable cover landmarks.
    a=q*math.pi/2
    for i in range(12):
        p=Vector(polar(320+i*15,a,8))+Vector((-math.sin(a),math.cos(a),0))*24
        cylinder('VAST_PorticoBase',p+Vector((0,0,.6)),2,1.2,'Limestone',12)
        cylinder('VAST_PorticoColumn',p+Vector((0,0,6.8)),1.2,12,'Tuff',12)
        if i%3!=2:box('VAST_PorticoLintel',p+Vector((math.cos(a)*7.5,math.sin(a)*7.5,13.5)),(17,4,1.5),'Limestone',a)
    for j in range(9):
        r=310+j*23;side=Vector((-math.sin(a),math.cos(a),0))
        p=Vector(polar(r,a,8))+side*(10 if j%2 else -10)
        box('VAST_RoadsideRuin',p+Vector((0,0,3)),(6,2.5,6),'Tuff',a)
        for k in range(3):rock('VAST_RuinRubble',p+side*(4+k*1.6),(1.4,1.2,1),'Tuff')

# Cracked lava terraces and ash fans ground the mountain in the island.
group('04_VOLCANO')
ascent_routes=[dict(name=r['name'],points=[list(P(p)) for p in r['points']],width=35) for r in g['routes']]
def near_route(p,clearance=23):
    return any((Vector((p.x-v[0],p.y-v[1],0))).length<clearance and abs(p.z-v[2])<14 for r in ascent_routes for v in r['points'][::2])
for i in range(230):
    a=random.random()*math.tau;z=random.uniform(14,119)
    # Interpolate the old cone's profile, then transform to the new world.
    originalz=8+(z-8)/1.65;profile=g['profile'][:6]
    for (r0,z0),(r1,z1) in zip(profile,profile[1:]):
        if z0<=originalz<=z1:r=2.5*(r0+(r1-r0)*(originalz-z0)/(z1-z0));break
    else:continue
    p=Vector(polar(r,a,z))
    if near_route(p) or (min(abs(p.x),abs(p.y))<35 and z<70):continue
    rock('VOLCANO_LavaStratum',p,(random.uniform(4,10),random.uniform(4,10),random.uniform(3,8)),'BasaltLight' if i%4 else 'Obsidian',2)
# Replace the toy-like small crenellations with long fractured volcanic rim rocks.
for i in range(84):
    a=i*math.tau/84
    if i%21 in (16,17,18):continue
    rock('RIM_FracturedBasalt',polar(119,a,Z(80)+3),(4.4,3.8,5),'BasaltLight',2)

# The shore gets cliffs, coves, beach boulders, scattered columns, and smaller vegetation.
group('01_ISLAND')
for i in range(180):
    a=i*math.tau/180;r=574+14*math.sin(a*5)+8*math.cos(a*9)
    rock('COAST_LayeredCliff',polar(r,a,1.5),(random.uniform(7,15),random.uniform(5,12),random.uniform(4,10)),random.choice(('Tuff','Sand','BasaltLight')),2)
group('10_VEGETATION')
for i in range(230):
    a=random.random()*math.tau;r=random.uniform(322,549)
    if abs(math.sin(a*2))<.10:continue
    p=Vector(polar(r,a,8))
    if i%4==0:
        cylinder('VAST_CypressTrunk',p+Vector((0,0,3)),.55,6,'Wood',9)
        for z,radius in ((8,2.7),(12,2.1),(16,1.2)):rock('VAST_CypressCrown',p+Vector((0,0,z)),(radius,radius,5),'Cypress',2)['collision_role']='decorative'
    else:rock('VAST_AshScrub',p+Vector((0,0,.5)),(2.4,2,1),'Olive')['collision_role']='decorative'

# Human-scale excavation detail breaks up the wide ash plain: ancient plot walls, stone paving,
# abandoned amphorae, collapsed columns and scattered gravel around each district.
group('03_GROUND_COVER')
for q in range(4):
    for j in range(12):
        a=math.radians(q*90+9+j*6.5);r=(332,395,467,525)[j%4]
        p=Vector(polar(r,a,8));side=Vector((-math.sin(a),math.cos(a),0))
        box('VAST_ExcavatedWall',p+Vector((0,0,2.7)),(13,2.2,5.4),'Tuff',a)
        box('VAST_WeatheredRedDado',p+Vector((0,0,1.6)),(12.8,2.26,2.7),'PompeianRed',a)
        for k in range(5):
            rock('VAST_WallCoping',p+Vector((math.cos(a)*(k-2)*2.5,math.sin(a)*(k-2)*2.5,5.3)),(1.3,1.1,.55),'Limestone',2)
        for k in range(4):
            pp=p+side*(5+k*1.7)+Vector((math.cos(a)*((k%2)*2-1),math.sin(a)*((k%2)*2-1),0))
            cylinder('VAST_AbandonedAmphora',pp+Vector((0,0,1.2)),.6,2.4,'Terracotta',10,radius2=.95)
            cylinder('VAST_AmphoraRim',pp+Vector((0,0,2.6)),.4,.5,'TileLight',10)
        beam('VAST_FallenColumn',p-side*7+Vector((-3,0,1.3)),p-side*7+Vector((5,2,1.3)),1.3,'Limestone',12)
        for k in range(14):
            pp=p+Vector((random.uniform(-15,15),random.uniform(-15,15),.12))
            rock('VAST_ExcavationScree',pp,(random.uniform(.3,1.4),random.uniform(.3,1.4),.18),random.choice(('Tuff','BasaltLight','Limestone')))['collision_role']='decorative'
group('01_ISLAND')
for i in range(170):
    a=random.random()*math.tau;r=random.uniform(315,548)
    if abs(math.sin(a*2))<.12:continue
    # Low, irregular ash patches sit slightly above the foundation, avoiding coplanar surfaces.
    p=Vector(polar(r,a,8.03));n=9
    vs=[p]+[p+Vector((math.cos(k*math.tau/n)*random.uniform(5,12),math.sin(k*math.tau/n)*random.uniform(5,12),random.uniform(.01,.07))) for k in range(n)]
    mesh('VAST_AshDrift',vs,[(0,k+1,(k+1)%n+1) for k in range(n)],'Soil' if i%3 else 'Sand')['collision_role']='decorative'

# Inspectable gameplay markers keep the former map contract, but the art export is independent.
group('11_GAMEPLAY_MARKERS')
marker('POMPEII_VAST_REVISION4',(0,0,-18),(1,1,1),'revision')
for n,z in [('OBJECTIVE_ExtractionItem',floor+5),('EXTRACTION_Trigger',upper+1)]:bpy.data.objects[n].location.z=z
scene['asset_title']='VESUVIUS REACH — THE ASHEN COAST'
scene['design']='2.5x island width, 6.25x land area, four equal cave descents, natural stone cover, one-way lower exits.'
scene['ore_rule']='Decorative only. Collision and gameplay setup supplied separately.'
print('VAST ART BUILT',len([o for o in scene.objects if o.type=='MESH']),flush=True)

# Apply all modifiers, then bake palette color/UVs; renderer-only lights never enter the FBX.
for o in list(scene.objects):
    if o.type!='MESH':continue
    bpy.context.view_layer.objects.active=o
    for mod in list(o.modifiers):bpy.ops.object.modifier_apply(modifier=mod.name)
    bm=bmesh.new();bm.from_mesh(o.data)
    open_edges=any(e.is_boundary for e in bm.edges)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(o.data);bm.free()
    if open_edges:
        mod=o.modifiers.new('Portable closed surface','SOLIDIFY');mod.thickness=.06;mod.offset=-1
        bpy.ops.object.modifier_apply(modifier=mod.name)
    uv=o.data.uv_layers.new(name='PaletteUV')
    color=o.data.color_attributes.new(name='Col',type='FLOAT_COLOR',domain='CORNER')
    for poly in o.data.polygons:
        mat=o.data.materials[poly.material_index]
        idx=next(i for i,entry in enumerate(g['palette']) if entry[0]==mat.name)
        for li in poly.loop_indices:
            uv.data[li].uv=((idx%8+.5)/8,(idx//8+.5)/8)
            color.data[li].color=g['palette'][idx][1]
    o.data.color_attributes.active_color=color

# Validate authored walking lanes before reducing object count.
bpy.context.view_layer.update()
solid=[o for o in scene.objects if o.type=='MESH' and o.get('collision_role')=='solid']
verts=[];faces=[]
for o in solid:
    offset=len(verts);verts.extend(o.matrix_world@v.co for v in o.data.vertices)
    faces.extend(tuple(offset+i for i in p.vertices) for p in o.data.polygons)
geo=BVHTree.FromPolygons(verts,faces);checks=[]
def check(name,ok,detail=''):
    checks.append(dict(name=name,passed=bool(ok),detail=detail))
    if not ok:print('FAIL',name,detail,flush=True)
for routeset in (ascent_routes,descent_routes,exit_routes):
    for route in routeset:
        for i in range(2,len(route['points'])-1,4):
            p=Vector(route['points'][i]);hit=geo.ray_cast(p+Vector((0,0,1)),Vector((0,0,-1)),2.5)
            check(route['name']+' floor '+str(p),hit[0] is not None and abs(hit[0].z-p.z)<.65,str(hit[0]))
            hit=geo.ray_cast(p+Vector((0,0,.3)),Vector((0,0,1)),7)
            check(route['name']+' headroom '+str(p),hit[0] is None,str(hit[0]))
check('Four spawns',sum(o.name in ['SPAWN_'+s+'_01' for s in 'ENWS'] for o in scene.objects)==4)
check('Sixteen meaningful cavern cover spires',len(spikes)==16)
manifest=dict(title=scene['asset_title'],width_multiplier=2.5,land_area_multiplier=6.25,playable_diameter=1110,
    volcano_height=Z(80)-8,objective=list(bpy.data.objects['OBJECTIVE_ExtractionItem'].location),
    extraction=list(bpy.data.objects['EXTRACTION_Trigger'].location),
    ascent_routes=ascent_routes,descent_routes=descent_routes,exit_routes=exit_routes,cover_spires=spikes,
    checks=checks,geometry_passed=all(c['passed'] for c in checks))
(OUT/'Pompeii_Vast_Manifest.json').write_text(json.dumps(manifest,indent=2))
assert manifest['geometry_passed'], 'Resolve route clearance failures before export'

# Art-first consolidation: retain detail and divide into spatial/material chunks for Roblox.
from vast_export import export
export(scene,OUT,g,manifest)
