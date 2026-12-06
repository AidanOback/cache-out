"""Spatially batch the expanded artwork and preserve its editable source scene."""
import bpy, math, json
from mathutils import Vector

def export(scene,out,g,manifest):
    group=g['group'];group('12_PRESENTATION')
    world=bpy.data.worlds.new('Ashen Coast atmosphere');scene.world=world;world.use_nodes=True
    bg=world.node_tree.nodes.get('Background');bg.inputs['Color'].default_value=(.30,.40,.52,1);bg.inputs['Strength'].default_value=.8
    light=bpy.data.lights.new('Late Mediterranean sun','SUN');light.energy=3;light.angle=math.radians(12);light.color=(1,.83,.65)
    o=bpy.data.objects.new('Late Mediterranean sun',light);scene.collection.objects.link(o);o.rotation_euler=(.45,-.5,-.75)
    def camera(name,p,target,ortho=None,lens=25):
        data=bpy.data.cameras.new(name);o=bpy.data.objects.new(name,data);scene.collection.objects.link(o)
        o.location=p;o.rotation_euler=(Vector(target)-Vector(p)).to_track_quat('-Z','Y').to_euler()
        data.lens=lens;data.clip_end=7000;data.clip_start=.1
        if ortho:data.type='ORTHO';data.ortho_scale=ortho
        return o
    cameras=[(camera('CAM_VastOverview',(880,-1130,880),(0,0,30),1470),'Overview'),
        (camera('CAM_VastCavern',(22,-12,manifest['objective'][2]+2),(-17,18,manifest['objective'][2]+3),None,19),'Cavern'),
        (camera('CAM_VastDescent',(65,8,93),(51,36,86),None,19),'Descent'),
        (camera('CAM_VastCoast',(590,-160,45),(270,20,47),None,24),'Coast'),
        (camera('CAM_VastStreet',(426,63,17),(230,30,62),None,24),'Street'),
        (camera('CAM_VastCrater',(45,-64,152),(0,0,76),None,21),'Crater')]
    scene.camera=cameras[0][0]
    scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=True
    scene.render.resolution_x=1500;scene.render.resolution_y=1100;scene.render.resolution_percentage=100
    scene.render.image_settings.file_format='PNG';scene.view_settings.view_transform='AgX';scene.view_settings.exposure=.5
    scene['SourceMeshes']=len([o for o in scene.objects if o.type=='MESH'])
    manifest['cave_lights']=[dict(position=list(o.location),color=list(o.data.color),range=30)
        for o in scene.objects if o.type=='LIGHT' and o.data.type=='POINT']
    # Save the unbatched, fully editable work before import consolidation.
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'Pompeii_Vast_Editable.blend'))
    atlas=g['MATS']['Plaster'].copy();atlas.name='Pompeii_Vast_Atlas';atlas.diffuse_color=(1,1,1,1)
    batches={};markers=[];matrices={};consumed=[]
    for o in list(scene.objects):
        if o.type!='MESH':continue
        if o.get('collision_role')=='marker':markers.append(o);continue
        matrices[o.name]=o.matrix_world.copy()
        corners=[o.matrix_world@Vector(p) for p in o.bound_box];center=sum(corners,Vector())/8
        material=o.data.materials[0].name
        style='GLOW_CYAN' if material=='CyanOre' else 'GLOW_AMBER' if material=='AmberOre' else 'WATER' if o.name.startswith('WATER_') else 'STONE'
        # Separate physics categories so cosmetic vegetation/ore never create invisible blockers.
        collision='SOLID' if o.get('collision_role')=='solid' and not style.startswith('GLOW') else 'DECOR'
        key=(o.users_collection[0].name,style,collision,int(center.x//96),int(center.y//96))
        batches.setdefault(key,[]).append(o)
    chunks=[]
    for key,objects in sorted(batches.items()):
        chunk=[];n=0
        for o in objects:
            count=sum(len(p.vertices)-2 for p in o.data.polygons)
            if count>9000:raise RuntimeError('Source mesh needs partitioning: '+o.name)
            if n+count>7000 and chunk:chunks.append((key,chunk));chunk=[];n=0
            chunk.append(o);n+=count
        if chunk:chunks.append((key,chunk))
    for index,(key,objects) in enumerate(chunks):
        verts=[];faces=[];uvs=[];colors=[]
        for o in objects:
            offset=len(verts);transform=matrices[o.name];verts.extend(transform@v.co for v in o.data.vertices)
            faces.extend(tuple(offset+i for i in p.vertices) for p in o.data.polygons)
            uvs.extend(tuple(v.uv) for v in o.data.uv_layers.active.data)
            colors.extend(tuple(v.color) for v in o.data.color_attributes.active_color.data)
            consumed.append(o)
        name='%s_%s_%s_%04d'%(key[1],key[2],key[0][3:],index)
        data=bpy.data.meshes.new(name);data.from_pydata(verts,[],faces);data.update()
        o=bpy.data.objects.new(name,data);bpy.data.collections[key[0]].objects.link(o)
        center=sum(verts,Vector())/len(verts)
        for v in data.vertices:v.co-=center
        o.location=center
        uv=data.uv_layers.new(name='PaletteUV');col=data.color_attributes.new(name='Col',type='FLOAT_COLOR',domain='CORNER')
        for i,value in enumerate(uvs):uv.data[i].uv=value
        for i,value in enumerate(colors):col.data[i].color=value
        data.color_attributes.active_color=col
        mat=g['MATS']['CyanOre'] if key[1]=='GLOW_CYAN' else g['MATS']['AmberOre'] if key[1]=='GLOW_AMBER' else g['MATS']['Ocean'] if key[1]=='WATER' else atlas
        data.materials.append(mat);o['collision_role']='solid' if key[2]=='SOLID' else 'decorative'
        if index%100==0:print('VAST BATCH',index,'/',len(chunks),flush=True)
    bpy.data.batch_remove(ids=consumed)
    meshes=[o for o in scene.objects if o.type=='MESH']
    triangles=sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in meshes)
    largest=max(sum(len(p.vertices)-2 for p in o.data.polygons) for o in meshes)
    manifest.update(export_meshes=len(meshes),source_meshes=scene['SourceMeshes'],triangles=triangles,largest_mesh_triangles=largest,
                    one_material_per_mesh=all(len(o.data.materials)==1 for o in meshes))
    assert largest<10000
    (out/'Pompeii_Vast_Manifest.json').write_text(json.dumps(manifest,indent=2))
    bpy.ops.object.select_all(action='DESELECT')
    for o in meshes:o.select_set(True)
    bpy.ops.export_scene.fbx(filepath=str(out/'Pompeii_Vast.fbx'),use_selection=True,object_types={'MESH'},
        apply_unit_scale=True,global_scale=1.0,axis_forward='-Z',axis_up='Y',add_leaf_bones=False,
        use_mesh_modifiers=True,mesh_smooth_type='FACE',use_triangles=True,bake_anim=False,path_mode='COPY',embed_textures=True,colors_type='SRGB')
    bpy.ops.object.select_all(action='DESELECT')
    scene.camera=cameras[0][0]
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'Pompeii_Vast.blend'))
    print('VAST EXPORT',len(meshes),'meshes',triangles,'triangles',flush=True)
    for camera,name in cameras:
        if '--skip-render' in __import__('sys').argv:continue
        scene.camera=camera;scene.render.filepath=str(out/('Preview_'+name+'.png'))
        bpy.ops.render.render(write_still=True)
        print('VAST RENDER',name,flush=True)
    print('VAST BUILD COMPLETE',flush=True)
