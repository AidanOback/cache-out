"""Bake Roblox Parts/WedgeParts in Blender: no uploaded mesh collision or startup requests."""
import math, json, xml.etree.ElementTree as ET
from mathutils import Matrix, Vector

def export_native(scene,out):
    import bpy
    bpy.context.view_layer.update()
    convert=Matrix(((1,0,0),(0,0,1),(0,-1,0)))
    rows=[]; visuals=[]
    def emit(name,shape,p,axes,size,mat,solid=True,hidden=False):
        axes=convert@axes;p=convert@Vector(p)
        cf=[*p,*[axes[i][j] for i in range(3) for j in range(3)]]
        row=[name,shape,[round(max(.025,float(s)),5) for s in size],[round(float(v),6) for v in cf]]
        if solid: rows.append(row)
        visuals.append((row,mat,solid,hidden))
    def triangle(name,a,b,c,mat,solid,thickness=.06):
        ab,ac,bc=b-a,c-a,c-b
        if ab.length_squared>ac.length_squared and ab.length_squared>bc.length_squared:c,a=a,c
        elif ac.length_squared>bc.length_squared:a,b=b,a
        ab,ac,bc=b-a,c-a,c-b
        normal=ac.cross(ab)
        if normal.length<1e-6:return
        right=normal.normalized();back=bc.normalized();up=back.cross(right).normalized()
        h=abs(ab.dot(up))
        for p,r,bk,w in (((a+b)/2,right,back,abs(ab.dot(back))),((a+c)/2,-right,-back,abs(ac.dot(back)))):
            if h<.01 or w<.01:continue
            emit(name,'Wedge',p,Matrix((r,up,bk)).transposed(),(thickness,h,w),mat,solid)
    for o in list(scene.objects):
        if o.type!='MESH':continue
        role=o.get('collision_role','solid'); hidden=role=='marker'
        mat=o.data.materials[0].name;solid=role=='solid' and 'Ore' not in mat
        # Native fallback omits tiny trim; major architecture, cave rock, cover, boats and ore remain.
        if any(s in o.name for s in ('_Flute','_RoofImbrex','STREET_Paving','WATER_Foam','_Forestay')):continue
        if o.name=='ISLAND_WeatheredShore':
            emit(o.name,'Cylinder',(0,0,-.2),Matrix(((0,1,0),(0,0,1),(1,0,0))),(13,486,486),mat,True)
            continue
        if o.get('native_arc'):
            r0,r1,z0,z1,a0,a1,n=o['native_arc'];n=min(int(n),max(1,math.ceil((a1-a0)/math.radians(6))))
            for i in range(n):
                a=a0+(a1-a0)*(i+.5)/n;da=(a1-a0)/n
                corners=[o.matrix_world@Vector((r*math.cos(t),r*math.sin(t),(z0+z1)/2))
                         for r,t in ((r0,a-da/2),(r1,a-da/2),(r1,a+da/2),(r0,a+da/2))]
                triangle(o.name+'_'+str(i),corners[0],corners[1],corners[2],mat,solid,z1-z0)
                triangle(o.name+'_'+str(i),corners[0],corners[2],corners[3],mat,solid,z1-z0)
        elif o.get('native_ribbon'):
            raw=list(o['ribbon_points']);pts=[Vector(raw[i:i+3]) for i in range(0,len(raw),3)]
            for i,(a,b) in enumerate(zip(pts,pts[1:])):
                depth=o['ribbon_depth']
                corners=[o.matrix_world@o.data.vertices[k].co-Vector((0,0,depth/2)) for k in (i*4,(i+1)*4,(i+1)*4+1,i*4+1)]
                triangle(o.name+'_'+str(i),corners[0],corners[1],corners[2],mat,solid,depth)
                triangle(o.name+'_'+str(i),corners[0],corners[2],corners[3],mat,solid,depth)
        elif o.get('native_shape'):
            low=Vector([min(v.co[i] for v in o.data.vertices) for i in range(3)])
            high=Vector([max(v.co[i] for v in o.data.vertices) for i in range(3)])
            p=o.matrix_world@((low+high)/2);scale=o.matrix_world.to_scale()
            size=[(high[i]-low[i])*abs(scale[i]) for i in range(3)]
            shape=o['native_shape'];axes=o.matrix_world.to_quaternion().to_matrix()
            if shape=='Cylinder':
                axes=Matrix((axes.col[2],axes.col[0],axes.col[1])).transposed();size=[size[2],size[0],size[1]]
            emit(o.name,shape,p,axes,size,mat,solid,hidden)
        else:
            o.data.calc_loop_triangles()
            for tri in o.data.loop_triangles:
                if 'Roof' in o.name and tri.normal.z < .25:continue
                triangle(o.name,*[o.matrix_world@o.data.vertices[i].co for i in tri.vertices],o.data.materials[tri.material_index].name,solid)
    # Native template is an immediately playable fallback, authored from the same scene.
    root=ET.Element('roblox',version='4');model=ET.SubElement(root,'Item',{'class':'Model','referent':'Pompeii'})
    props=ET.SubElement(model,'Properties');ET.SubElement(props,'string',name='Name').text='Pompeii_Island'
    def prop(parent,kind,name,value):ET.SubElement(parent,kind,name=name).text=str(value).lower() if isinstance(value,bool) else str(value)
    def srgb(v):return 12.92*v if v<=.0031308 else 1.055*v**(1/2.4)-.055
    for index,(row,mat,solid,hidden) in enumerate(visuals):
        name,shape,size,cf=row
        node=ET.SubElement(model,'Item',{'class':'WedgePart' if shape=='Wedge' else 'Part','referent':'P'+str(index)})
        p=ET.SubElement(node,'Properties');prop(p,'string','Name',name)
        for key,value in dict(Anchored=True,CanCollide=solid,CanTouch=False,CanQuery=solid,CastShadow=not hidden).items():prop(p,'bool',key,value)
        prop(p,'float','Transparency',1 if hidden else 0)
        prop(p,'token','Material',288 if 'Ore' in mat else 1088 if mat in ('Ocean','Shallows') else 256)
        if shape!='Wedge':prop(p,'token','shape',{'Block':1,'Cylinder':2,'Ball':0}[shape])
        # Slightly inset decorative boxes so wall trim and repeated parapets do not share faces.
        size=list(size)
        if shape=='Block' and not hidden:
            inset=.008 if name.startswith(('CAVE_','ESCAPE_','SPAWN_')) else .008+(index%13)*.0007
            size=[max(.025,s-inset) for s in size]
        vec=ET.SubElement(p,'Vector3',name='size')
        for axis,value in zip('XYZ',size):ET.SubElement(vec,axis).text=str(value)
        frame=ET.SubElement(p,'CoordinateFrame',name='CFrame')
        for key,value in zip(['X','Y','Z']+['R'+str(i)+str(j) for i in range(3) for j in range(3)],cf):ET.SubElement(frame,key).text=str(value)
        col=ET.SubElement(p,'Color3',name='Color')
        for key,value in zip(('R','G','B'),bpy.data.materials[mat].diffuse_color[:3]):ET.SubElement(col,key).text=str(srgb(value))
        if 'Ore' in mat and index%3==0:
            light=ET.SubElement(node,'Item',{'class':'PointLight','referent':'L'+str(index)});lp=ET.SubElement(light,'Properties')
            prop(lp,'float','Brightness',.8);prop(lp,'float','Range',14);prop(lp,'bool','Shadows',False)
    ET.ElementTree(root).write(out/'Pompeii_Native.rbxmx',encoding='utf-8',xml_declaration=True)
    payload={'Boxes':rows,'Precise':[],'Glows':[]}
    (out/'Pompeii_NativeGeometry.json').write_text(json.dumps(payload))
    print('NATIVE MAP',len(visuals),'visual parts',len(rows),'solid parts',flush=True)
    return payload
