"""Clean and consolidate the Vast edition without rebuilding or replacing its source asset."""
import bpy,bmesh,math,json,sys,random,re,ast
from pathlib import Path
from mathutils import Vector,Matrix,noise
ROOT=Path(__file__).resolve().parents[2];SOURCE=ROOT/'assets/Pompeii_Vast'
OUT=ROOT/'assets/Pompeii_Vast_Optimized';OUT.mkdir(exist_ok=True)
(OUT/'Pompeii_Palette.png').write_bytes((SOURCE/'Pompeii_Palette.png').read_bytes())
sys.path.insert(0,str(ROOT/'tools/pompeii'))
bpy.ops.wm.open_mainfile(filepath=str(SOURCE/'Pompeii_Vast_Editable.blend'))
scene=bpy.context.scene;bpy.context.view_layer.update()
manifest=json.loads((SOURCE/'Pompeii_Vast_Manifest.json').read_text())
fixes=[];removed=[]
def remove(o):removed.append(o.name);bpy.data.objects.remove(o,do_unlink=True)
def polar(r,a,z):return Vector((r*math.cos(a),r*math.sin(a),z))
def box(name,p,size,mat,angle=0,collection='03_GROUND_COVER'):
    x,y,z=[v/2 for v in size]
    d=bpy.data.meshes.new(name);d.from_pydata([(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),(-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)],[],[(0,3,2,1),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)])
    o=bpy.data.objects.new(name,d);bpy.data.collections[collection].objects.link(o)
    o.location=p;o.rotation_euler.z=angle;d.materials.append(bpy.data.materials[mat]);o['native_shape']='Block';o['collision_role']='solid'
    return o
def palette_uv(o):
    names=['Basalt','BasaltLight','Ash','Sand','Tuff','Limestone','Plaster','PompeianRed','Terracotta','TileLight','Wood','WoodLight','Bronze','Patina','Cypress','Olive','Ocean','Shallows','Foam','AmberOre','CyanOre','Obsidian','MosaicDark','MosaicGold','Sail','Soil']
    uv=o.data.uv_layers.active or o.data.uv_layers.new(name='PaletteUV')
    for p in o.data.polygons:
        idx=names.index(o.data.materials[p.material_index].name)
        for li in p.loop_indices:uv.data[li].uv=((idx%8+.5)/8,(idx//8+.5)/8)

# Reuse the vault generator, including an actual side portal where the terrace meets the bend.
def mesh(name,verts,faces,mat):
    d=bpy.data.meshes.new(name);d.from_pydata(verts,[],faces);d.update()
    o=bpy.data.objects.new(name,d);bpy.data.collections['07_RELIC_CAVERN'].objects.link(o)
    d.materials.append(bpy.data.materials[mat]);o['collision_role']='solid'
    bm=bmesh.new();bm.from_mesh(d);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(d);bm.free()
    return o
definition=next(n for n in ast.parse((ROOT/'tools/pompeii/build_vast.py').read_text()).body if isinstance(n,ast.FunctionDef) and n.name=='vault')
g={'MATS':{m.name:m for m in bpy.data.materials}}
exec(compile(ast.Module(body=[definition],type_ignores=[]),'vast_vault','exec'))
definition=next(n for n in ast.parse((ROOT/'tools/pompeii/build_pompeii.py').read_text()).body if isinstance(n,ast.FunctionDef) and n.name=='ribbon')
exec(compile(ast.Module(body=[definition],type_ignores=[]),'vast_ribbon','exec'))
for route in manifest['descent_routes']:
    name='CAVE_'+route['name']+'_SculptedVault';remove(bpy.data.objects[name])
    vault(name,[Vector(p) for p in route['points'][1:]],25,17,81,True)

# Replace displaced/collapsed spawn shelter transforms with intentional, grounded Roman walls.
for o in list(scene.objects):
    if re.match(r'SPAWN_[ENWS]_(RuinBack|RedWall|Cornice)',o.name):remove(o)
    elif o.name.startswith(('VAST_AshDrift','WATER_DeepSeaTile')):remove(o)
for q,label in enumerate('ENWS'):
    a=q*math.pi/2;side=Vector((-math.sin(a),math.cos(a),0));p=polar(520,a,8)
    box('SPAWN_'+label+'_RuinBack',p+polar(6,a,4.6),(2.7,17,9.2),'Tuff',a)
    for sign in (-1,1):box('SPAWN_'+label+'_RedWall',p+side*sign*8+Vector((0,0,4.6)),(10,2,9.2),'PompeianRed',a)
    box('SPAWN_'+label+'_Cornice',p+polar(6,a,9.6),(3.2,18,1),'Limestone',a)
for x in range(-2,2):
    for y in range(-2,2):
        o=box('WATER_OceanTile',((x+.5)*1900,(y+.5)*1900,-6.52),(1900,1900,.5),'Ocean',collection='01_ISLAND');o['collision_role']='decorative'
fixes.append('Rebuilt all four spawn shelters with correct transforms; reduced ocean from 64 to 16 tiles.')

# Move the four villas that were occupying the temple/baths/theatre footprints.
for q in range(4):
    delta=polar(490,math.radians(q*90+60),0)-polar(482,math.radians(q*90+44),0)
    for o in scene.objects:
        if o.name.startswith(f'VAST_INSULA_{q}_6_'):o.location+=delta
for o in scene.objects:
    if o.name.startswith('UPPER_Landing'):o.location.z+=.14
    if 'Parapet_' in o.name:o.scale.x*=.57
    if o.name=='FORUM_TriangularPediment':o.location.z-=.12
    if o.name.startswith('VAST_WeatheredRedDado'):o.location.z+=.05
    if 'WeatheredBluff' in o.name:
        angle='ENWS'.index(o.name[7])*math.pi/2
        o.location+=Vector((math.sin(angle),-math.cos(angle),0))*8
    if o.name.startswith('ORE_CavernCrystal'):
        suffix=int(o.name.rsplit('.',1)[1]) if '.' in o.name else 0
        o.location.z-=.55+(suffix%5)*.07
    if re.match(r'ESCAPE_[ENWS]_RockFloor',o.name):o.location.z+=.12
for route in manifest['exit_routes']:
    angle='ENWS'.index(route['name'])*math.pi/2
    route['points']=[list(polar(78+197*i/34,angle+math.radians(2.4)*math.sin(i/34*math.tau),41.12)) for i in range(35)]
    route['drop']+=.12
    for suffix in ('RockFloor','NaturalTunnel'):remove(bpy.data.objects['ESCAPE_'+route['name']+'_'+suffix])
    ribbon('ESCAPE_'+route['name']+'_RockFloor',[Vector(p) for p in route['points']],23,2,'BasaltLight')
    vault('ESCAPE_'+route['name']+'_NaturalTunnel',[Vector(p) for p in route['points']],27,18,91)
    # A vertical rock cliff supports each high tunnel mouth all the way to the island floor.
    pts=[Vector(p) for p in route['points'] if Vector(p[:2]).length>=224]
    pts[-1]-=(pts[-1]-pts[-2]).normalized()*.16
    verts=[];faces=[]
    for i,p in enumerate(pts):
        tangent=pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)];side=Vector((-tangent.y,tangent.x,0)).normalized()
        width=14.5+.5*math.sin(i*1.6)
        for z in (p.z-.35,7):
            for sign in (-1,1):
                v=p+side*width*sign;v.z=z;verts.append(v)
    for i in range(len(pts)-1):
        j=i*4;k=j+4
        faces.extend(((j,k,k+1,j+1),(j+2,j+3,k+3,k+2),(j,j+2,k+2,k),(j+1,k+1,k+3,j+3)))
    faces.extend(((0,1,3,2),tuple(4*(len(pts)-1)+j for j in (0,2,3,1))))
    cliff=mesh('ESCAPE_'+route['name']+'_GroundedCliff',verts,faces,'Basalt')
    cliff['cliff_points']=[float(v) for p in pts for v in (p.x,p.y,p.z-.35)]
    cliff.data.materials.append(bpy.data.materials['BasaltLight'])
    for p in cliff.data.polygons:p.material_index=int(p.index%5==1)
for o in scene.objects:
    if (o.name.startswith('ESCAPE_') and not any(s in o.name for s in ('RockFloor','NaturalTunnel','GroundedCliff'))) or re.match(r'ORE_[ENWS]_Amber',o.name) or o.name.startswith('FX_Exit_'):
        r=o.location.xy.length
        if r>78:
            factor=(78+(r-78)*197/222)/r;o.location.x*=factor;o.location.y*=factor
manifest['cave_lights']=[dict(position=list(o.location),color=list(o.data.color),range=30) for o in scene.objects if o.type=='LIGHT' and o.data.type=='POINT']
fixes.append('Separated terrace/ramp surfaces, trimmed overlapping parapets, recessed crystal roots, and relocated overlapping villas.')
from seal_vast_routes import apply as seal_routes
seal_routes(scene,manifest,mesh,ribbon,box,remove)
fixes.append('Closed all four ascent undersides to ground level and rebuilt eight widened, watertight cave floors.')

# Keep complete dressing assemblies and trees out of occupied building footprints.
bpy.context.view_layer.update()
footprints=[]
for o in scene.objects:
    if o.type=='MESH' and (o.name.endswith('MosaicFloor') or o.name in ('BATHS_Floor','FORUM_TempleStep_0','THEATRE_Stage')):
        m=o.matrix_world.copy();s=o.dimensions;footprints.append((m.translation.copy(),m.to_quaternion().to_matrix(),s.x/2,s.y/2,o.name))
def crowded(p,margin):
    for center,axes,x,y,_ in footprints:
        d=axes.transposed()@(p-center)
        if abs(d.x)<x+margin and abs(d.y)<y+margin:return True
    return False
def clear_position(p,margin):
    if not crowded(p,margin):return p.copy()
    for radius in (12,24,36,48,60,72):
        for i in range(16):
            candidate=p+polar(radius,i*math.tau/16,0)
            if 318<candidate.xy.length<548 and min(abs(candidate.x),abs(candidate.y))>42 and not crowded(candidate,margin):return candidate
    raise RuntimeError('No clear dressing placement near '+str(p))
def named(prefix,index):return bpy.data.objects.get(prefix+(f'.{index:03d}' if index else ''))
relocated=0
for index in range(48):
    wall=named('VAST_ExcavatedWall',index)
    if wall is None:continue
    target=clear_position(wall.location,22);delta=target-wall.location
    if delta.length<.01:continue
    members=[wall,named('VAST_WeatheredRedDado',index),named('VAST_FallenColumn',index)]
    for prefix,count in (('VAST_WallCoping',5),('VAST_AbandonedAmphora',4),('VAST_AmphoraRim',4),('VAST_ExcavationScree',14)):
        members.extend(named(prefix,index*count+j) for j in range(count))
    for o in members:
        if o:o.location+=delta
    relocated+=1
trees=[o for o in scene.objects if o.name.startswith(('CYPRESS_Trunk','VAST_CypressTrunk'))]
for trunk in trees:
    target=clear_position(trunk.location,7);delta=target-trunk.location
    if delta.length<.01:continue
    center=trunk.location.copy();family='CYPRESS_' if trunk.name.startswith('CYPRESS_') else 'VAST_Cypress'
    for o in scene.objects:
        if o.name.startswith(family) and (o.location.xy-center.xy).length<.02:o.location+=delta
    relocated+=1
fixes.append(f'Relocated {relocated} tree/dressing assemblies away from building footprints.')

# Remove redundant close-packed roof flutes, and keep tiny dressing out of physical collision.
for o in list(scene.objects):
    n=o.name
    if '_RoofImbrex' in n or '_Flute' in n:
        suffix=int(n.rsplit('.',1)[1]) if '.' in n and n.rsplit('.',1)[1].isdigit() else 0
        if suffix%2:remove(o)
    elif any(s in n for s in ('Scree','Amphora','_PoolBorder','RedDado','FrescoDado','_Cornice','_Capital')):o['collision_role']='decorative'
# Give randomly placed atrium amphorae deterministic separated positions, preserving each neck.
bpy.context.view_layer.update()
for o in scene.objects:
    if 'AmphoraFoot' not in o.name:continue
    prefix,suffix=o.name.split('AmphoraFoot');j=int(suffix[1:]) if suffix else 0
    floor=bpy.data.objects.get(prefix+'MosaicFloor')
    if floor is None:continue
    target=floor.matrix_world@Vector(((-6,0,6)[j%3],-7,1.2))
    delta=target-o.location;o.location+=delta
    neck=bpy.data.objects.get(prefix+'AmphoraNeck'+suffix)
    if neck:neck.location+=delta

# Bake the ground variation into a single portable texture instead of overlapping patch meshes.
random.seed(731);size=1024;pixels=[]
for y in range(size):
    for x in range(size):
        u=x/size;v=y/size
        broad=noise.noise(Vector((u*18,v*18,.7)));fine=noise.noise(Vector((u*440,v*440,2.4)))
        grain=random.random()-.5;f=1+broad*.18+fine*.065+grain*.022
        pixels.extend((.36*f,.335*f,.295*f,1))
im=bpy.data.images.new('Vast_AshGround',width=size,height=size,alpha=False);im.pixels.foreach_set(pixels)
im.filepath_raw=str(OUT/'Vast_AshGround.png');im.file_format='PNG';im.save();im.pack()
ground=bpy.data.materials['Ash'].copy();ground.name='Vast_AshGround'
next(n for n in ground.node_tree.nodes if n.type=='TEX_IMAGE').image=im
o=bpy.data.objects['ISLAND_MainFoundation'];o.data.materials.clear();o.data.materials.append(ground)
for li,loop in enumerate(o.data.loops):
    p=o.matrix_world@o.data.vertices[loop.vertex_index].co;o.data.uv_layers.active.data[li].uv=((p.x+555)/1110,(p.y+555)/1110)
fixes.append('Replaced all overlapping ash patch geometry with one baked ground texture.')

# Small scenery gets a simpler silhouette; retain the detailed cavern and major rock formations.
for o in scene.objects:
    if o.type!='MESH':continue
    if o.name.startswith(('VAST_CypressCrown','CYPRESS_Crown','VAST_ExcavationScree','CAVERN_MineralScree','VAST_AshScrub')) and len(o.data.vertices)>25:
        bm=bmesh.new();bmesh.ops.create_icosphere(bm,subdivisions=1,radius=1)
        for v in bm.verts:v.co*=random.uniform(.93,1.07)
        bm.to_mesh(o.data);bm.free()
    if not o.data.uv_layers or o.name.startswith(('VAST_CypressCrown','CYPRESS_Crown','VAST_ExcavationScree','CAVERN_MineralScree','VAST_AshScrub')):palette_uv(o)
    # Imported UVs already carry color; remove redundant vertex colors from this export edition.
    for attribute in list(o.data.color_attributes):o.data.color_attributes.remove(attribute)
bpy.context.view_layer.update()
from vast_collision import build
native=build(scene,manifest)
marker=bpy.data.objects['POMPEII_VAST_REVISION4'];marker.name='POMPEII_VAST_OPTIMIZED_REVISION6'
scene['edition']='Vast Optimized Revision 6';scene['cleanup']='; '.join(fixes)
manifest['cleanup']=fixes;manifest['removed_source_objects']=len(removed)
manifest['building_entrances']=[]
for o in scene.objects:
    if not o.name.endswith('MosaicFloor'):continue
    right=o.matrix_world.to_quaternion().to_matrix().col[0];half=o.dimensions.x/2+2
    center=o.matrix_world.translation.copy();center.z+=o.dimensions.z/2
    manifest['building_entrances'].append(dict(name=o.name,points=[list(center-right*half),list(center+right*half)]))
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Pompeii_Vast_Optimized_Editable.blend'))
print('CLEAN SOURCE SAVED; native collision parts',len(native),flush=True)

# Broad spatial cells consolidate tiny material/collection batches; gameplay-critical collision
# meshes stay separate. No whole-map merge, so surrounding districts can still be culled.
atlas=bpy.data.materials['Plaster'].copy();atlas.name='Vast_Atlas';atlas.diffuse_color=(1,1,1,1)
batches={};keep=[];matrices={};consumed=[];precise=[];hulls=[]
for o in list(scene.objects):
    if o.type!='MESH':continue
    if o.get('collision_role')=='marker':keep.append(o);continue
    mats=[m.name for m in o.data.materials];mode=o.get('import_collision')
    if mode in ('precise','hull'):
        o.name=('PHYS_' if mode=='precise' else 'HULL_')+o.name
        (precise if mode=='precise' else hulls).append(o.name);keep.append(o)
        o.data.materials.clear();o.data.materials.append(atlas)
        for p in o.data.polygons:p.material_index=0
        continue
    matrices[o.name]=o.matrix_world.copy();center=sum((matrices[o.name]@Vector(p) for p in o.bound_box),Vector())/8
    style='GLOW_CYAN' if 'CyanOre' in mats else 'GLOW_AMBER' if 'AmberOre' in mats else 'WATER' if o.name.startswith('WATER_') else 'GROUND' if 'Vast_AshGround' in mats else 'VIS'
    role='SOLID' if o.get('collision_role')=='solid' else 'DECOR'
    if style.startswith('GLOW'):cell=(int(math.atan2(center.y,center.x)%(math.tau)/(math.pi/2)),0)
    else:cell=(int(center.x//320),int(center.y//320))
    key=(style,role,*cell);batches.setdefault(key,[]).append(o)
chunks=[]
for key,objects in sorted(batches.items()):
    chunk=[];count=0
    for o in objects:
        triangles=sum(len(p.vertices)-2 for p in o.data.polygons)
        if count+triangles>9000 and chunk:chunks.append((key,chunk));chunk=[];count=0
        chunk.append(o);count+=triangles
    if chunk:chunks.append((key,chunk))
target=bpy.data.collections.new('OPTIMIZED_SPATIAL_CHUNKS');scene.collection.children.link(target)
for index,(key,objects) in enumerate(chunks):
    verts=[];faces=[];uvs=[]
    for o in objects:
        offset=len(verts);m=matrices[o.name];verts.extend(m@v.co for v in o.data.vertices)
        faces.extend(tuple(offset+i for i in p.vertices) for p in o.data.polygons)
        uvs.extend(tuple(l.uv) for l in o.data.uv_layers.active.data);consumed.append(o)
    name=f'{key[0]}_{key[1]}_CELL_{key[2]}_{key[3]}_{index}'
    d=bpy.data.meshes.new(name);d.from_pydata(verts,[],faces);d.update()
    o=bpy.data.objects.new(name,d);target.objects.link(o);center=sum(verts,Vector())/len(verts)
    for v in d.vertices:v.co-=center
    o.location=center;uv=d.uv_layers.new(name='ColorUV')
    for i,value in enumerate(uvs):uv.data[i].uv=value
    d.materials.append(bpy.data.materials['CyanOre'] if key[0]=='GLOW_CYAN' else bpy.data.materials['AmberOre'] if key[0]=='GLOW_AMBER' else ground if key[0]=='GROUND' else bpy.data.materials['Ocean'] if key[0]=='WATER' else atlas)
    o['collision_role']='solid' if key[1]=='SOLID' else 'decorative'
bpy.data.batch_remove(ids=consumed)
objects=[o for o in scene.objects if o.type=='MESH']
triangles=sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in objects)
largest=max(sum(len(p.vertices)-2 for p in o.data.polygons) for o in objects)
assert len(objects)<200,(len(objects),'mesh count too high')
assert largest<10000
assert all(max(o.dimensions)<2048 for o in objects)
manifest.update(export_meshes=len(objects),triangles=triangles,largest_mesh_triangles=largest,native_colliders=len(native),
    precise_collision_meshes=len(precise),hull_collision_meshes=len(hulls),previous_meshes=745,previous_triangles=333024,
    vertex_colors=False,texture_count=2,one_material_per_mesh=all(len(o.data.materials)==1 for o in objects))
payload=dict(Boxes=native,Precise=precise,Hulls=hulls,Lights=manifest['cave_lights'],
    SourceSpawns=[[o.location.x,o.location.z,-o.location.y] for o in [bpy.data.objects['SPAWN_'+s+'_01'] for s in 'ENW']])
(OUT/'Pompeii_Vast_Optimized_Collision.json').write_text(json.dumps(payload))
(OUT/'Pompeii_Vast_Optimized_Manifest.json').write_text(json.dumps(manifest,indent=2))
def luau(v):
    if isinstance(v,str):return json.dumps(v)
    if isinstance(v,(float,int)):return str(v)
    if isinstance(v,list):return '{'+','.join(luau(x) for x in v)+'}'
    return '{'+','.join(k+'='+luau(x) for k,x in v.items())+'}'
template=(ROOT/'tools/pompeii/VastOptimizedSetup.luau').read_text()
(OUT/'Pompeii_Vast_Optimized_ImportSetup.luau').write_text(template.replace('{} --[[VAST_DATA]]',luau(payload)))
bpy.ops.object.select_all(action='DESELECT')
for o in objects:o.select_set(True)
bpy.ops.export_scene.fbx(filepath=str(OUT/'Pompeii_Vast_Optimized.fbx'),use_selection=True,object_types={'MESH'},apply_unit_scale=True,
    global_scale=1,axis_forward='-Z',axis_up='Y',use_triangles=True,bake_anim=False,path_mode='COPY',embed_textures=True)
bpy.ops.object.select_all(action='DESELECT');scene.camera=bpy.data.objects['CAM_VastOverview']
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Pompeii_Vast_Optimized.blend'))
print('OPTIMIZED',len(objects),'meshes',triangles,'triangles',len(native),'native colliders',flush=True)
for name in ('Overview','Cavern','Descent','Street','Coast'):
    if '--skip-render' in sys.argv:break
    scene.camera=bpy.data.objects['CAM_Vast'+name];scene.render.filepath=str(OUT/('Preview_'+name+'.png'))
    bpy.ops.render.render(write_still=True)
    print('RENDER',name,flush=True)
