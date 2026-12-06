"""Close unused spaces beneath ascent paths and seal cave floors into their walls."""
import bpy,math,bmesh
from mathutils import Vector

def apply(scene,manifest,mesh,ribbon,box,remove):
    manifest['route_seals']=True
    manifest['underpath_probes']=[]
    # Replace the old oversized rectangular shell cuts with the actual winding exit shape.
    remove(bpy.data.objects['VOLCANO_HollowRockShell'])
    n=32;profile=[(112,7),(105,10),(87,27),(72,45),(56,64),(49,80),(35,80),(35,7)]
    verts=[(r*2.5*math.cos(i*math.tau/n),r*2.5*math.sin(i*math.tau/n),8+(z-8)*1.65) for r,z in profile for i in range(n)]
    faces=[]
    for j in range(len(profile)):
        for i in range(n):
            k=(i+1)%n;nj=(j+1)%len(profile)
            faces.append((j*n+i,j*n+k,nj*n+k,nj*n+i))
    volcano=mesh('VOLCANO_HollowRockShell',verts,faces,'Basalt')
    for route in manifest['exit_routes']:
        pts=[Vector(p) for p in route['points']];verts=[];faces=[];stride=13
        for i,p in enumerate(pts):
            tangent=pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]
            side=Vector((-tangent.y,tangent.x,0)).normalized()
            for j in range(stride):
                a=j*math.pi/(stride-1)
                verts.append(p+side*(14.1*math.cos(a))+Vector((0,0,19.2*math.sin(a)-.8)))
        for i in range(len(pts)-1):
            for j in range(stride):
                k=(j+1)%stride;a=i*stride;b=a+stride
                faces.append((a+j,a+k,b+k,b+j))
        faces.extend((tuple(reversed(range(stride))),tuple((len(pts)-1)*stride+j for j in range(stride))))
        cutter=mesh('_ConformingExitCut',verts,faces,'Basalt')
        bpy.context.view_layer.update();bpy.context.view_layer.objects.active=volcano
        modifier=volcano.modifiers.new('Conforming lower exit','BOOLEAN');modifier.operation='DIFFERENCE';modifier.solver='EXACT';modifier.object=cutter
        bpy.ops.object.modifier_apply(modifier=modifier.name);remove(cutter)
    volcano.data.materials.append(bpy.data.materials['BasaltLight'])
    for p in volcano.data.polygons:p.material_index=int(p.index%7==0)
    for route in manifest['ascent_routes']:
        name='ASCENT_'+route['name']+'_Ramp_Continuous'
        old=bpy.data.objects.get(name)
        if old:remove(old)
        pts=[Vector(p) for p in route['points']];verts=[];faces=[];materials=[]
        # Shared vertices form one closed retaining embankment, with no openings below the road.
        for i,p in enumerate(pts):
            tangent=pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]
            side=Vector((-tangent.y,tangent.x,0)).normalized()*17.5
            for fraction in (0,.34,.68,1):
                for sign in (-1,1):
                    v=p+side*sign;v.z=6.6+(p.z-6.6)*fraction;verts.append(v)
        for i in range(len(pts)-1):
            j=i*8;k=j+8
            faces.extend(((j,k,k+1,j+1),(j+6,j+7,k+7,k+6)));materials.extend((1,0))
            for band in range(3):
                a=j+band*2;b=k+band*2
                faces.extend(((a,a+2,b+2,b),(a+1,b+1,b+3,a+3)));materials.extend((1+band%2,1+band%2))
        faces.extend(((0,1,3,5,7,6,4,2),tuple(8*(len(pts)-1)+j for j in (0,2,4,6,7,5,3,1))))
        materials.extend((1,1))
        o=mesh(name,verts,faces,'Tuff');o.data.materials.append(bpy.data.materials['Basalt']);o.data.materials.append(bpy.data.materials['BasaltLight'])
        for p,index in zip(o.data.polygons,materials):p.material_index=index
        o['native_ribbon']=True;o['sealed_underpass']=True
        for i in (10,25,40,55,70):
            p=pts[i];t=pts[i+1]-pts[i-1];side=Vector((-t.y,t.x,0)).normalized()
            for sign in (-1,1):
                start=p+side*sign*20.5;start.z=(8+p.z)/2
                manifest['underpath_probes'].append(dict(name=route['name']+str(i)+str(sign),start=list(start),direction=list(-side*sign),distance=8))
    for route in manifest['descent_routes']:
        name='CAVE_'+route['name']+'_NaturalDescent';remove(bpy.data.objects[name])
        for p in route['points']:p[2]+=.06
        route['width']=31;route['drop']+=.06
        # Build the curved strip separately, then union a flat entrance tongue into it. This avoids
        # folding a wide ribbon around the sharp right-angle transition from the terrace.
        pts=[Vector(p) for p in route['points'][1:]]
        floor=ribbon(name,pts,31,2.4,'BasaltLight')
        angle='ENWS'.index(route['name'])*math.pi/2
        center=Vector((59*math.cos(angle),59*math.sin(angle),pts[0].z-1.2))
        tongue=box('_FloorEntranceUnion',center,(26,13,2.4),'BasaltLight',angle)
        bpy.context.view_layer.update();bpy.context.view_layer.objects.active=floor
        modifier=floor.modifiers.new('Watertight entrance','BOOLEAN');modifier.operation='UNION';modifier.solver='EXACT';modifier.object=tongue
        bpy.ops.object.modifier_apply(modifier=modifier.name);remove(tongue)
        floor['sealed_cave_floor']=True
    for route in manifest['exit_routes']:
        name='ESCAPE_'+route['name']+'_RockFloor';remove(bpy.data.objects[name])
        route['width']=34
        floor=ribbon(name,[Vector(p) for p in route['points']],34,2.4,'BasaltLight')
        floor['sealed_cave_floor']=True
