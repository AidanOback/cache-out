"""Build a spatially batched visual export and exact component collision kit.

Run in background Blender with Backrooms.blend. Never overwrite the authoring file.
"""
import bpy,bmesh,json,math,hashlib,sys,xml.etree.ElementTree as ET
from pathlib import Path
from collections import defaultdict,Counter
from mathutils import Matrix,Vector
ROOT=Path('C:/Users/Aidan/Desktop/Cache Out');OUT=ROOT/'assets/Backrooms_Optimized';OUT.mkdir(exist_ok=True)
sys.path.insert(0,str(ROOT/'tools'))
CONVERT=Matrix(((1,0,0),(0,0,1),(0,-1,0)))
def world(o):
    m=Matrix.Translation(o.location)@o.rotation_euler.to_matrix().to_4x4()@Matrix.Diagonal((*o.scale,1))
    return world(o.parent)@o.matrix_parent_inverse@m if o.parent else m
def rounded(v):return [round(float(x),6) for x in v]
def frame(m):
    r=CONVERT@m.to_quaternion().to_matrix();p=CONVERT@m.translation
    return rounded([*p,*[r[i][j] for i in range(3) for j in range(3)]])

# Restore component definitions without opening or mutating the live document.
with bpy.data.libraries.load(str(ROOT/'assets/Backrooms_before_surface_cleanup.blend'),link=False) as (src,dst):dst.objects=src.objects
sources=[o for o in dst.objects if o and o.type=='MESH'];boxes=[];cones=[];cone_templates={};unsupported=[]
def components(mesh):
    adjacent=defaultdict(set)
    for edge in mesh.edges:
        a,b=edge.vertices;adjacent[a].add(b);adjacent[b].add(a)
    todo=set(range(len(mesh.vertices)))
    while todo:
        seed=todo.pop();group={seed};stack=[seed]
        while stack:
            for v in adjacent[stack.pop()]:
                if v in todo:todo.remove(v);group.add(v);stack.append(v)
        yield sorted(group)
def component_box(vs):
    if len(vs)!=8:return None
    a=vs[0];directions=sorted((v-a for v in vs[1:]),key=lambda v:v.length_squared)
    for u in directions:
        if u.length<1e-6:continue
        for v in directions:
            if abs(u.normalized().dot(v.normalized()))>1e-5:continue
            n=u.cross(v).normalized();axes=Matrix((u.normalized(),v.normalized(),n)).transposed()
            local=[axes.transposed()@p for p in vs];lo=Vector([min(p[i] for p in local) for i in range(3)]);hi=Vector([max(p[i] for p in local) for i in range(3)])
            if all(all(min(abs(p[i]-lo[i]),abs(p[i]-hi[i]))<.0001 for i in range(3)) for p in local):
                m=axes.to_4x4();m.translation=axes@((lo+hi)/2);return m,hi-lo
    return None
for o in sources:
    role=o.get('CollisionRole','Visual');name=o.name.rsplit('.',1)[0] if o.name.rsplit('.',1)[-1].isdigit() else o.name
    # The earlier authoring scene labeled roofs visual; roofs still require collision.
    solid=role in {'Solid','Walkable','Stair','Furniture'} or 'ceiling' in name.lower() or name=='Courtyard concrete lid'
    if not solid or 'grid' in name.lower():continue
    for ids in components(o.data):
        vs=[o.data.vertices[i].co.copy() for i in ids];fit=component_box(vs);wm=world(o)
        if fit:
            local,size=fit;m=wm@local;scale=m.to_scale();size=Vector([size[i]*abs(scale[i]) for i in range(3)])
            if min(size)<.001:continue
            boxes.append({'name':name,'size':rounded(size),'cf':frame(m),'source':o.get('PropType','architecture')})
        else:
            # Furniture's connected non-box primitives are closed convex cones/frusta.
            polys=[p for p in o.data.polygons if all(i in ids for i in p.vertices)]
            if not o.get('PropType'):
                unsupported.append((name,len(ids)));continue
            center=sum(vs,Vector())/len(vs);sz=Vector([max(v[i] for v in vs)-min(v[i] for v in vs) for i in range(3)])
            normalized=[Vector([(v[i]-center[i])/sz[i] for i in range(3)]) for v in vs]
            lookup={old:new for new,old in enumerate(ids)};fs=[tuple(lookup[i] for i in p.vertices) for p in polys]
            key=hashlib.sha256(repr(([[round(x,5) for x in v] for v in normalized],fs)).encode()).hexdigest()[:10]
            cone_templates.setdefault(key,(normalized,fs))
            m=wm@Matrix.Translation(center);scale=m.to_scale()
            cones.append({'template':'CO_'+key,'size':rounded([sz.x*abs(scale.x),sz.z*abs(scale.z),sz.y*abs(scale.y)]),'cf':frame(m@CONVERT.transposed().to_4x4()),'name':name})
assert not unsupported,unsupported
for o in dst.objects:
    if o:bpy.data.objects.remove(o,do_unlink=True)

# Drop colliders fully enclosed by another box of the same prop. This changes no union.
grouped=defaultdict(list)
for b in boxes:grouped[b['name']].append(b)
kept=[];contained=0
for name,group in grouped.items():
    records=[]
    for b in group:
        cf=b['cf'];r=Matrix((cf[3:6],cf[6:9],cf[9:12]));p=Vector(cf[:3]);s=Vector(b['size'])/2
        records.append((b,r,p,s))
    for i,(b,r,p,s) in enumerate(records):
        inside=False
        for j,(other,rr,pp,ss) in enumerate(records):
            if i==j or math.prod(other['size'])<math.prod(b['size'])+.000001:continue
            corners=[rr.transposed()@(p+r@Vector((x*s.x,y*s.y,z*s.z))-pp) for x in [-1,1] for y in [-1,1] for z in [-1,1]]
            if all(all(abs(c[k])<=ss[k]+.000001 for k in range(3)) for c in corners):inside=True;break
        if inside:contained+=1
        else:kept.append(b)
boxes=kept

scene=bpy.context.scene
for c in bpy.data.collections:c.hide_viewport=False
bpy.context.view_layer.update()
original=[o for o in scene.objects if o.type in {'MESH','FONT'}]
original_meshes=sum(o.type=='MESH' for o in original)
fonts=[o for o in original if o.type=='FONT']
bpy.ops.object.select_all(action='DESELECT')
for o in fonts:o.select_set(True)
if fonts:bpy.context.view_layer.objects.active=fonts[0];bpy.ops.object.convert(target='MESH')

# A single palette texture prevents material splits on import, with original colors.
palette={};material_key={}
for o in original:
    for mat in o.data.materials:
        if mat:
            key=tuple(round(float(c),5) for c in mat.diffuse_color[:3]);material_key[mat.name]=key
            if key not in palette:palette[key]=len(palette)
side=math.ceil(math.sqrt(len(palette)));tile=16;res=side*tile
img=bpy.data.images.new('Backrooms palette',width=res,height=res,alpha=False)
pixels=[0.0]*(res*res*4)
def srgb(v):return 12.92*v if v<=.0031308 else 1.055*v**(1/2.4)-.055
for color,index in palette.items():
    x0=index%side*tile;y0=index//side*tile
    for y in range(y0,y0+tile):
        for x in range(x0,x0+tile):pixels[(y*res+x)*4:(y*res+x)*4+4]=[*map(srgb,color),1]
img.colorspace_settings.name='Non-Color';img.pixels=pixels;img.filepath_raw=str(OUT/'Backrooms_palette.png');img.file_format='PNG';img.save();img.colorspace_settings.name='sRGB'
mat=bpy.data.materials.new('Backrooms shared palette');mat.use_nodes=True
tex=mat.node_tree.nodes.new('ShaderNodeTexImage');tex.image=img;tex.interpolation='Closest';bsdf=mat.node_tree.nodes.get('Principled BSDF');bsdf.inputs['Roughness'].default_value=.82;mat.node_tree.links.new(tex.outputs['Color'],bsdf.inputs['Base Color'])
chunks=defaultdict(lambda:([],[],[]));original_triangles=0
for o in original:
    if o.type!='MESH':continue
    wm=world(o);mesh=o.data;mesh.calc_loop_triangles();original_triangles+=len(mesh.loop_triangles)
    # Split by triangle location, keeping the identical surface; long faces stay intact.
    for tri in mesh.loop_triangles:
        vs=[wm@mesh.vertices[i].co for i in tri.vertices];p=sum(vs,Vector())/3
        key=(math.floor(p.x/96),math.floor(p.y/96),math.floor((p.z+.8)/16))
        vv,ff,uvs=chunks[key];n=len(vv);vv.extend(vs);ff.append((n,n+1,n+2))
        source=mesh.materials[tri.material_index] if mesh.materials else None;color=material_key[source.name] if source else next(iter(palette));idx=palette[color]
        uv=((idx%side+.5)/side,(idx//side+.5)/side);uvs.extend([uv]*3)
outcol=bpy.data.collections.new('Roblox optimized visuals');scene.collection.children.link(outcol);exports=[];manifest=[]
for cell,(vv,ff,uvs) in sorted(chunks.items()):
    # Stay well below Roblox's 20k limit, with headroom for importer triangulation.
    for begin in range(0,len(ff),9000):
        end=min(begin+9000,len(ff));name='BR_%d_%d_%d_%d'%(*cell,begin//9000)
        unique=[];lookup={};indices=[]
        for v in vv[begin*3:end*3]:
            key=tuple(v)
            if key not in lookup:lookup[key]=len(unique);unique.append(v)
            indices.append(lookup[key])
        mesh=bpy.data.meshes.new(name);mesh.from_pydata(unique,[],[indices[i:i+3] for i in range(0,len(indices),3)]);mesh.materials.append(mat)
        uv=mesh.uv_layers.new(name='UVMap')
        for loop,coord in zip(uv.data,uvs[begin*3:end*3]):loop.uv=coord
        mesh.update()
        o=bpy.data.objects.new(name,mesh);outcol.objects.link(o)
        lo=Vector([min(v.co[i] for v in mesh.vertices) for i in range(3)]);hi=Vector([max(v.co[i] for v in mesh.vertices) for i in range(3)]);center=(lo+hi)/2
        for v in mesh.vertices:v.co-=center
        o.location=center;exports.append(o);manifest.append({'name':name,'center':rounded(CONVERT@center),'size':rounded((hi.x-lo.x,hi.z-lo.z,hi.y-lo.y)),'triangles':len(ff[begin:end])})
for key,(vs,fs) in sorted(cone_templates.items()):
    mesh=bpy.data.meshes.new('CO_'+key);mesh.from_pydata(vs,[],fs);o=bpy.data.objects.new(mesh.name,mesh);outcol.objects.link(o);o.location=(500+len(exports)*2,0,0);exports.append(o)
for o in original:o.hide_render=True;o.hide_viewport=True
bpy.ops.object.select_all(action='DESELECT')
for o in exports:o.select_set(True)
bpy.context.view_layer.objects.active=exports[0];bpy.context.view_layer.update()
bpy.ops.export_scene.fbx(filepath=str(OUT/'Backrooms_Optimized.fbx'),use_selection=True,object_types={'MESH'},axis_forward='-Z',axis_up='Y',apply_unit_scale=False,global_scale=1,bake_anim=False,use_custom_props=False,path_mode='COPY',embed_textures=False)
payload={'chunks':manifest,'cones':cones,'boxes':boxes,'cone_templates':len(cone_templates)}
(OUT/'geometry.json').write_text(json.dumps(payload,separators=(',',':')))
stats={'source_meshes':original_meshes,'source_triangles':original_triangles,'visual_chunks':len(manifest),'collision_mesh_templates':len(cone_templates),'fbx_meshes':len(exports),'visual_triangles':sum(m['triangles'] for m in manifest),'max_chunk_triangles':max(m['triangles'] for m in manifest),'native_box_colliders':len(boxes),'convex_mesh_colliders':len(cones),'enclosed_colliders_removed':contained,'source_fbx_bytes':(ROOT/'assets/Backrooms.fbx').stat().st_size,'optimized_fbx_bytes':(OUT/'Backrooms_Optimized.fbx').stat().st_size,'palette_colors':len(palette),'palette_resolution':res}
(OUT/'performance.json').write_text(json.dumps(stats,indent=2));print(json.dumps(stats),flush=True)
# Save a separate review file, without changing the open source document.
for o in exports:
    if o.name.startswith('CO_'):o.hide_render=True
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Backrooms_Optimized.blend'))
exec((ROOT/'tools/package_backrooms_optimized.py').read_text())
