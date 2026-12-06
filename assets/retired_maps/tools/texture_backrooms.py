"""Bake a shared PBR atlas and remap the existing spatial chunks without moving surfaces.

Run with the existing optimized blend in background Blender. Outputs a sibling edition.
"""
import bpy, math, json
from pathlib import Path
from mathutils import Vector

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/Backrooms_Textured'
ROWS=json.loads((OUT/'materials.json').read_text())
SIDE=7; RES=2048; PAD=8; INSET=PAD/RES
SPAN=1/SIDE-2*INSET
scene=bpy.context.scene
visuals=sorted((o for o in scene.objects if o.type=='MESH' and o.name.startswith('BR_')),key=lambda o:o.name)
assert len(visuals)==210
paper=bpy.data.images.load(str(OUT/'Wallpaper_source.png'),check_existing=True)
old_engine=scene.render.engine
scene.render.engine='CYCLES';scene.cycles.samples=1
scene.render.bake.margin=0;scene.render.bake.use_clear=True

def material(row):
    name=' '.join(row['names']).lower(); category='paint'
    for words,kind in [('wallpaper','wallpaper'),('carpet','carpet'),('acoustic','ceiling'),('walnut oak wooden dado','wood'),
        ('upholstery linen cloth curtains','fabric'),('vinyl','vinyl'),('concrete plaster limestone paving gypsum','stone'),
        ('grass','grass'),('aluminum hardware iron brass','metal'),('glass monitor window','glass'),('paper cardboard tape','paper')]:
        if any(w in name for w in words.split()):category=kind;break
    row['category']=category;row['repeat_studs']=8 if category=='wallpaper' else 16 if category in {'wood','fabric','carpet','ceiling','vinyl'} else 32
    m=bpy.data.materials.new('Textured / '+row['names'][0]);m.use_nodes=True
    n=m.node_tree.nodes;l=m.node_tree.links;n.clear()
    def node(kind):return n.new(kind)
    def mathnode(op,a,b=0):
        v=node('ShaderNodeMath');v.operation=op
        for i,x in enumerate([a,b]):
            if isinstance(x,(int,float)):v.inputs[i].default_value=x
            else:l.new(x,v.inputs[i])
        return v.outputs[0]
    uv=node('ShaderNodeUVMap');uv.uv_map='TileUV'
    mapping=node('ShaderNodeVectorMath');mapping.operation='MULTIPLY'
    l.new(uv.outputs['UV'],mapping.inputs[0])
    mapping.inputs[1].default_value=(1,12,1) if category=='wood' else (1,1,1)
    noise=node('ShaderNodeTexNoise');noise.inputs['Scale'].default_value=18 if category=='wood' else 100 if category in {'carpet','fabric','grass','ceiling'} else 30
    noise.inputs['Detail'].default_value=3;noise.inputs['Roughness'].default_value=.7
    l.new(mapping.outputs[0],noise.inputs['Vector'])
    ramp=node('ShaderNodeValToRGB')
    contrast=.42 if category in {'wood','grass'} else .3 if category in {'carpet','ceiling','fabric'} else .14
    ramp.color_ramp.elements[0].color=(1-contrast,)*3+(1,)
    ramp.color_ramp.elements[1].color=(1+contrast*.4,)*3+(1,)
    l.new(noise.outputs['Fac'],ramp.inputs[0])
    color=node('ShaderNodeMixRGB');color.blend_type='MULTIPLY';color.inputs[0].default_value=1
    color.inputs[1].default_value=(*row['color'],1);l.new(ramp.outputs[0],color.inputs[2])
    height=noise.outputs['Fac']
    if category=='wallpaper':
        image=node('ShaderNodeTexImage');image.image=paper;image.extension='REPEAT'
        l.new(uv.outputs[0],image.inputs[0]);l.new(image.outputs['Color'],color.inputs[1])
        color.inputs[2].default_value=(1,1,1,1)
        gray=node('ShaderNodeRGBToBW');l.new(image.outputs[0],gray.inputs[0]);height=gray.outputs[0]
        # The two authored wallpaper colors remain distinct without tinting the motif away.
        tint=node('ShaderNodeMixRGB');tint.blend_type='MULTIPLY';tint.inputs[0].default_value=1
        tint.inputs[2].default_value=tuple(c/b for c,b in zip(row['color'],(.55,.44,.20)))+(1,)
        l.new(color.outputs[0],tint.inputs[1]);color=tint
    if category in {'ceiling','vinyl'}:
        xyz=node('ShaderNodeSeparateXYZ');l.new(uv.outputs[0],xyz.inputs[0])
        seams=[mathnode('LESS_THAN',mathnode('FRACT',mathnode('MULTIPLY',xyz.outputs[a],4)),.008) for a in ['X','Y']]
        seam=mathnode('MAXIMUM',*seams)
        mix=node('ShaderNodeMixRGB');l.new(seam,mix.inputs[0]);l.new(color.outputs[0],mix.inputs[1]);mix.inputs[2].default_value=tuple(c*.62 for c in row['color'])+(1,)
        color=mix; height=mathnode('SUBTRACT',height,mathnode('MULTIPLY',seam,.5))
    if category in {'fabric','carpet','paper'}:
        wave=node('ShaderNodeTexWave');wave.wave_type='BANDS';wave.bands_direction='X';wave.inputs['Scale'].default_value=60
        wave.inputs['Distortion'].default_value=2 if category=='carpet' else .3;l.new(uv.outputs[0],wave.inputs[0])
        height=mathnode('ADD',mathnode('MULTIPLY',height,.7),mathnode('MULTIPLY',wave.outputs[0],.3))
    bsdf=node('ShaderNodeBsdfPrincipled');l.new(color.outputs[0],bsdf.inputs['Base Color'])
    rough={'wallpaper':.89,'wood':.76,'carpet':.98,'ceiling':.93,'fabric':.92,'metal':.53,'glass':.24,'vinyl':.72,'stone':.85,'grass':.98,'paper':.91}.get(category,.68)
    l.new(mathnode('ADD',mathnode('MULTIPLY',noise.outputs['Fac'],.12),rough-.06),bsdf.inputs['Roughness'])
    bsdf.inputs['Metallic'].default_value=.7 if category=='metal' else 0
    bump=node('ShaderNodeBump');bump.inputs['Strength'].default_value=.08 if category=='wood' else .22
    bump.inputs['Distance'].default_value=.0014 if category=='wood' else .025 if category in {'carpet','ceiling','stone','grass'} else .009
    l.new(height,bump.inputs['Height']);l.new(bump.outputs[0],bsdf.inputs['Normal'])
    output=node('ShaderNodeOutputMaterial');l.new(bsdf.outputs[0],output.inputs['Surface'])
    return m

materials=[material(row) for row in ROWS]
# Bake the material definitions on one planar atlas. Padding is shaded too.
verts=[];faces=[]
for i in range(SIDE*SIDE):
    x,y=i%SIDE,i//SIDE;k=len(verts)
    verts.extend([(x,y,0),(x+1,y,0),(x+1,y+1,0),(x,y+1,0)]);faces.append((k,k+1,k+2,k+3))
mesh=bpy.data.meshes.new('Atlas bake surface');mesh.from_pydata(verts,[],faces)
for m in materials:mesh.materials.append(m)
tile=mesh.uv_layers.new(name='TileUV');atlas=mesh.uv_layers.new(name='UVMap')
border=INSET/SPAN
for poly in mesh.polygons:
    i=poly.index;poly.material_index=min(i,len(materials)-1)
    for li,coord in zip(poly.loop_indices,[(0,0),(1,0),(1,1),(0,1)]):
        tile.data[li].uv=(coord[0]*(1+2*border)-border,coord[1]*(1+2*border)-border)
        atlas.data[li].uv=((i%SIDE+coord[0])/SIDE,(i//SIDE+coord[1])/SIDE)
mesh.uv_layers.active=atlas;atlas.active_render=True
bake=bpy.data.objects.new('Atlas bake surface',mesh);scene.collection.objects.link(bake)
for o in scene.objects:o.select_set(False)
bake.select_set(True);bpy.context.view_layer.objects.active=bake
images={}
for label,kind in [('Color','DIFFUSE'),('Normal','NORMAL'),('Roughness','ROUGHNESS'),('Metalness','EMIT')]:
    size={'Color':2048,'Normal':1024,'Roughness':512,'Metalness':256}[label]
    img=bpy.data.images.new('Backrooms_'+label,size,size,alpha=False)
    if label!='Color':img.colorspace_settings.name='Non-Color'
    for m in materials:
        node=m.node_tree.nodes.new('ShaderNodeTexImage');node.image=img;m.node_tree.nodes.active=node
        if label=='Metalness':
            bsdf=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
            value=bsdf.inputs['Metallic'].default_value
            emission=m.node_tree.nodes.new('ShaderNodeEmission');emission.inputs[0].default_value=(value,value,value,1)
            output=next(n for n in m.node_tree.nodes if n.type=='OUTPUT_MATERIAL')
            m.node_tree.links.new(emission.outputs[0],output.inputs['Surface'])
    bpy.ops.object.bake(type=kind,pass_filter={'COLOR'} if kind=='DIFFUSE' else set())
    img.filepath_raw=str(OUT/('Backrooms_'+label+'.png'));img.file_format='PNG';img.save();images[label]=img
    print('BAKED '+label,flush=True)
bpy.data.objects.remove(bake,do_unlink=True)

shared=bpy.data.materials.new('Backrooms shared PBR atlas');shared.use_nodes=True;shared.diffuse_color=(1,1,1,1)
n=shared.node_tree.nodes;l=shared.node_tree.links;bsdf=n.get('Principled BSDF')
bsdf.inputs['Base Color'].default_value=(1,1,1,1)
for label in images:
    node=n.new('ShaderNodeTexImage');node.image=images[label]
    if label=='Normal':
        normal=n.new('ShaderNodeNormalMap');l.new(node.outputs['Color'],normal.inputs['Color']);l.new(normal.outputs[0],bsdf.inputs['Normal'])
    else:l.new(node.outputs['Color'],bsdf.inputs['Base Color' if label=='Color' else 'Metallic' if label=='Metalness' else label])

def clip(poly,axis,edge,keep_above):
    result=[]
    for a,b in zip(poly,poly[1:]+poly[:1]):
        da=(a[axis]-edge)*(1 if keep_above else -1);db=(b[axis]-edge)*(1 if keep_above else -1)
        if da>=-1e-8:result.append(a)
        if (da>1e-8 and db < -1e-8) or (da < -1e-8 and db>1e-8):result.append(a+(b-a)*(da/(da-db)))
    return result

report=[];before=after=0
for o in visuals:
    original=o.data;original.calc_loop_triangles();before+=len(original.loop_triangles)
    original_min=[min(v.co[i] for v in original.vertices) for i in range(3)]
    original_max=[max(v.co[i] for v in original.vertices) for i in range(3)]
    vv=[];ff=[];uvs=[];lookup={};max_plane_error=0
    for tri in original.loop_triangles:
        old_uv=original.uv_layers.active.data[tri.loops[0]].uv
        idx=min(len(ROWS)-1,int(old_uv.y*SIDE)*SIDE+int(old_uv.x*SIDE))
        repeat=ROWS[idx]['repeat_studs']
        poly=[original.vertices[i].co+o.location for i in tri.vertices]
        normal=tri.normal;drop=max(range(3),key=lambda i:abs(normal[i]));axes=[i for i in range(3) if i!=drop]
        # World-aligned planar coordinates keep adjoining chunks continuous.
        if drop==1:axes=[0,2]
        # Grain and fibers on small furniture faces need no repeated tiles. A
        # face-local origin avoids cutting thousands of chair/door components
        # at arbitrary world grid lines. Wallpaper stays globally continuous.
        offsets=[0,0]
        if ROWS[idx]['category']!='wallpaper':
            for k,axis in enumerate(axes):
                lo=min(v[axis] for v in poly);hi=max(v[axis] for v in poly)
                if hi-lo<repeat*.98:offsets[k]=lo
        # Projection offsets affect UVs only, never physical vertex positions.
        low=[math.floor((min(v[a] for v in poly)-off)/repeat) for a,off in zip(axes,offsets)]
        high=[math.floor((max(v[a] for v in poly)-off-1e-7)/repeat) for a,off in zip(axes,offsets)]
        for x in range(low[0],max(low[0],high[0])+1):
            for y in range(low[1],max(low[1],high[1])+1):
                clipped=poly
                for axis,cell,offset in zip(axes,[x,y],offsets):
                    clipped=clip(clipped,axis,cell*repeat+offset,True)
                    if not clipped:break
                    clipped=clip(clipped,axis,(cell+1)*repeat+offset,False)
                    if not clipped:break
                for j in range(1,len(clipped)-1):
                    points=[clipped[0],clipped[j],clipped[j+1]]
                    if (points[1]-points[0]).cross(points[2]-points[0]).length<1e-9:continue
                    face=[]
                    for point in points:
                        local=point-o.location;key=tuple(round(v,6) for v in local)
                        if key not in lookup:lookup[key]=len(vv);vv.append(local)
                        face.append(lookup[key])
                        max_plane_error=max(max_plane_error,abs((point-poly[0]).dot(normal)))
                        uvs.append(((idx%SIDE)/SIDE+INSET+((point[axes[0]]-offsets[0])/repeat-x)*SPAN,
                                    (idx//SIDE)/SIDE+INSET+((point[axes[1]]-offsets[1])/repeat-y)*SPAN))
                    ff.append(face)
    new=bpy.data.meshes.new(o.name+' textured');new.from_pydata(vv,[],ff);new.materials.append(shared);new.update()
    uv=new.uv_layers.new(name='UVMap')
    for dest,source in zip(uv.data,uvs):dest.uv=tuple(round(v,6) for v in source)
    new.calc_loop_triangles()
    triangle_count=len(new.loop_triangles)
    assert triangle_count<20000,(o.name,triangle_count)
    # Keep the same origin, bounds, names and collision calibration.
    for axis in range(3):
        assert abs(min(v.co[axis] for v in new.vertices)-original_min[axis])<.001
        assert abs(max(v.co[axis] for v in new.vertices)-original_max[axis])<.001
    assert max_plane_error<.001
    o.data=new;after+=triangle_count
    report.append({'name':o.name,'triangles':triangle_count,'plane_error':max_plane_error})
    print('TEXTURED '+o.name+' '+str(triangle_count),flush=True)
exports=visuals+[o for o in scene.objects if o.type=='MESH' and o.name.startswith('CO_')]
for o in scene.objects:
    o.select_set(False)
    if o.type in {'MESH','FONT'}:o.hide_render=o not in visuals
for o in exports:o.hide_viewport=False;o.select_set(True)
bpy.context.view_layer.objects.active=visuals[0]
bpy.ops.export_scene.fbx(filepath=str(OUT/'Backrooms_Textured.fbx'),use_selection=True,object_types={'MESH'},axis_forward='-Z',axis_up='Y',apply_unit_scale=False,global_scale=1,bake_anim=False,path_mode='COPY',embed_textures=False)
for img in images.values():img.pack()
paper.pack()
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Backrooms_Textured.blend'))
manifest={'resolution':RES,'material_count':len(ROWS),'mesh_assets':len(exports),'before_triangles':before,'after_triangles':after,'chunks':report,'materials':ROWS,
    'fbx_bytes':(OUT/'Backrooms_Textured.fbx').stat().st_size,'maps':{k:{'path':v.filepath_raw,'bytes':Path(v.filepath_raw).stat().st_size} for k,v in images.items()}}
(OUT/'texture_validation.json').write_text(json.dumps(manifest,indent=2))
print(json.dumps({k:v for k,v in manifest.items() if k not in {'chunks','materials'}}),flush=True)
