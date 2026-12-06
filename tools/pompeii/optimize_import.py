"""Consolidate palette-mapped visuals and bake cheap native collision for the Studio helper."""
import bpy, math, json
from mathutils import Matrix, Vector

def optimize(scene, out, root, native_payload=None):
    conversion=Matrix(((1,0,0),(0,0,1),(0,-1,0)))
    native=[]
    def collider(name,shape,position,axes,size):
        rot=conversion@axes
        p=conversion@Vector(position)
        cf=[*p,*[rot[i][j] for i in range(3) for j in range(3)]]
        native.append([name,shape,[round(max(.05,float(s)),5) for s in size],[round(float(v),6) for v in cf]])
    bpy.context.view_layer.update()
    original=[o for o in scene.objects if o.type=='MESH']
    before=len(original)
    for o in original:
        role=o.get('collision_role','solid')
        mats=[m.name for m in o.data.materials]
        cosmetic=role!='solid' or any('Ore' in m for m in mats) or any(s in o.name for s in ('_Flute','_RoofImbrex','STREET_Paving'))
        if cosmetic:
            o['import_collision']='none'
            continue
        if o.get('native_shape'):
            low=Vector([min(v.co[i] for v in o.data.vertices) for i in range(3)])
            high=Vector([max(v.co[i] for v in o.data.vertices) for i in range(3)])
            local=(low+high)/2;scale=o.matrix_world.to_scale()
            size=[(high[i]-low[i])*abs(scale[i]) for i in range(3)]
            axes=o.matrix_world.to_quaternion().to_matrix()
            shape=o['native_shape']
            if shape=='Cylinder':
                axes=Matrix((axes.col[2],axes.col[0],axes.col[1])).transposed()
                size=[size[2],size[0],size[1]]
            collider(o.name,shape,o.matrix_world@local,axes,size)
            o['import_collision']='native'
        elif o.get('native_ribbon'):
            coords=list(o['ribbon_points']);points=[Vector(coords[i:i+3]) for i in range(0,len(coords),3)]
            width=o['ribbon_width'];depth=o['ribbon_depth']
            for i,(a,b) in enumerate(zip(points,points[1:])):
                right=(b-a).normalized();side=Vector((-right.y,right.x,0)).normalized()
                up=right.cross(side).normalized();back=right.cross(up)
                axes=Matrix((right,up,back)).transposed()
                collider(o.name+'_%d'%i,'Block',(a+b)/2-up*depth/2,axes,[(b-a).length+.035,depth,width])
            o['import_collision']='native'
        else:o['import_collision']='precise'

    # One material per mesh is essential: multiple material slots can split objects during import.
    atlas=bpy.data.materials['Plaster'].copy();atlas.name='Pompeii_Atlas';atlas.diffuse_color=(1,1,1,1)
    bsdf=next(n for n in atlas.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    bsdf.inputs['Base Color'].default_value=(1,1,1,1)
    keep={'VOLCANO_HollowRockShell','CAVERN_LowerFloor','EXTRACTION_CentralPlatform',
          'BOAT_A_Hull','BOAT_B_Hull','RELIC_VisualPlaceholder'}
    keep.update('ESCAPE_%s_GroundedGrotto'%side for side in 'ENWS')
    batches={};precise=[];glows=[]
    for o in original:
        materials=[m.name for m in o.data.materials]
        mode='PHYS' if o['import_collision']=='precise' else 'VIS'
        if any('CyanOre'==m for m in materials):mode='GLOW_CYAN'
        elif any('AmberOre'==m for m in materials):mode='GLOW_AMBER'
        elif o.name.startswith('WATER_'):mode='WATER'
        if o.name in keep or o.get('collision_role')=='marker':
            chosen=bpy.data.materials['CyanOre' if mode=='GLOW_CYAN' else 'AmberOre'] if mode.startswith('GLOW') else atlas
            o.data.materials.clear();o.data.materials.append(chosen)
            for p in o.data.polygons:p.material_index=0
            if mode=='PHYS':precise.append(o.name)
            continue
        points=[o.matrix_world@Vector(c) for c in o.bound_box]
        center=sum(points,Vector())/8
        sector=int((math.atan2(center.y,center.x)%(math.tau))/(math.pi/2))
        collection=o.users_collection[0]
        # Four spatial quadrants per category allow streaming without thousands of uploads.
        key=(collection.name,mode,sector)
        batches.setdefault(key,[]).append(o)
    for (collection,mode,sector),objects in batches.items():
        chunks=[];chunk=[];count=0
        for o in objects:
            triangles=sum(len(p.vertices)-2 for p in o.data.polygons)
            if count+triangles>7000 and chunk:chunks.append(chunk);chunk=[];count=0
            chunk.append(o);count+=triangles
        if chunk:chunks.append(chunk)
        for index,chunk in enumerate(chunks):
            verts=[];faces=[];uvs=[];colors=[]
            for o in chunk:
                offset=len(verts);verts.extend(o.matrix_world@v.co for v in o.data.vertices)
                faces.extend(tuple(offset+i for i in p.vertices) for p in o.data.polygons)
                uvs.extend(tuple(l.uv) for l in o.data.uv_layers.active.data)
                colors.extend(tuple(l.color) for l in o.data.color_attributes.active_color.data)
                bpy.data.objects.remove(o,do_unlink=True)
            name='%s_%s_Q%d_%02d'%(mode,collection[3:],sector,index)
            data=bpy.data.meshes.new(name);data.from_pydata(verts,[],faces);data.update()
            o=bpy.data.objects.new(name,data);bpy.data.collections[collection].objects.link(o)
            # Recenter merged meshes so ore PointLights and selection pivots stay inside their chunk.
            center=sum(verts,Vector())/len(verts)
            for v in data.vertices:v.co-=center
            o.location=center
            uv=data.uv_layers.new(name='PaletteUV')
            color=data.color_attributes.new(name='Col',type='FLOAT_COLOR',domain='CORNER')
            for i,value in enumerate(uvs):uv.data[i].uv=value
            for i,value in enumerate(colors):color.data[i].color=value
            data.color_attributes.active_color=color
            material=bpy.data.materials['CyanOre' if mode=='GLOW_CYAN' else 'AmberOre'] if mode.startswith('GLOW') else atlas
            data.materials.append(material)
            o['collision_role']='solid' if mode=='PHYS' else 'decorative'
            if mode=='PHYS':precise.append(name)
            if mode.startswith('GLOW'):glows.append(name)
    result=[o for o in scene.objects if o.type=='MESH']
    assert len(result)<180, f'Import has too many parts: {len(result)}'
    assert all(len(o.data.materials)==1 for o in result), 'Material splitting would undo the optimization'
    assert all(sum(len(p.vertices)-2 for p in o.data.polygons)<10000 for o in result)
    payload=native_payload or {'Boxes':native,'Precise':precise,'Glows':glows}
    payload['Glows']=glows
    # The generated helper is self-contained: import FBX, select it, paste once in Command Bar.
    def luau(value):
        if isinstance(value,str):return json.dumps(value)
        if isinstance(value,(int,float)):return str(value)
        if isinstance(value,list):return '{'+','.join(luau(v) for v in value)+'}'
        return '{'+','.join(k+'='+luau(v) for k,v in value.items())+'}'
    template=(root/'tools/pompeii/StudioImportSetup.luau').read_text()
    (out/'Pompeii_ImportSetup.luau').write_text(template.replace('{} --[[POMPEII_COLLISION_DATA]]',luau(payload)))
    (root/'src/server/PompeiiCollisionData.luau').write_text('-- Generated from the validated Pompeii collision payload.\nreturn '+luau(payload)+'\n')
    stats=dict(source_meshes=before,export_meshes=len(result),native_colliders=len(payload['Boxes']),
               precise_collision_meshes=len(payload['Precise']),one_material_per_mesh=True,
               previous_meshes=3331,previous_fbx_bytes=13451708)
    (out/'Pompeii_ImportOptimization.json').write_text(json.dumps(stats,indent=2))
    print('OPTIMIZED IMPORT',stats,flush=True)
    return stats
