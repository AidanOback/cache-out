"""Cheap collision proxies for the cleaned Vast scene; derived from actual world transforms."""
import math
from mathutils import Vector,Matrix

def build(scene,manifest):
    convert=Matrix(((1,0,0),(0,0,1),(0,-1,0)));rows=[]
    def emit(name,shape,p,axes,size):
        rot=convert@axes;p=convert@Vector(p)
        rows.append([name,shape,[round(max(.04,float(v)),5) for v in size],
            [round(float(v),6) for v in (*p,*(rot[i][j] for i in range(3) for j in range(3)))]])
    def lane(name,pts,width,depth,stride=1):
        points=[Vector(p) for p in pts[::stride]]
        if (points[-1]-Vector(pts[-1])).length>.01:points.append(Vector(pts[-1]))
        for i,(a,b) in enumerate(zip(points,points[1:])):
            right=(b-a).normalized();side=Vector((-right.y,right.x,0)).normalized();up=right.cross(side)
            emit(name+str(i),'Block',(a+b)/2-up*depth/2,Matrix((right,up,-side)).transposed(),((b-a).length+.8,depth,width))
    def tunnel(name,raw,width,height):
        pts=[Vector(p) for p in raw[::4]]
        if (pts[-1]-Vector(raw[-1])).length>.01:pts.append(Vector(raw[-1]))
        # Tangential boxes surround the horseshoe; each segment remains open down its center.
        for i,(a,b) in enumerate(zip(pts,pts[1:])):
            tangent=Vector((b.x-a.x,b.y-a.y,0)).normalized();side=Vector((-tangent.y,tangent.x,0))
            for j in range(6):
                if name.startswith('DESCENT_') and i==0 and j<2:continue
                t0=j*math.pi/6;t1=(j+1)*math.pi/6
                pa=side*(math.cos(t0)*width/2)+Vector((0,0,math.sin(t0)*height-.35))
                pb=side*(math.cos(t1)*width/2)+Vector((0,0,math.sin(t1)*height-.35))
                cross=(pb-pa).normalized();normal=tangent.cross(cross).normalized()
                mid=(a+b+pa+pb)/2
                outward=side*math.cos((t0+t1)/2)+Vector((0,0,math.sin((t0+t1)/2)))
                if normal.dot(outward)<0:normal=-normal
                # Right-handed axes; the slab starts just inside the visual rock, never in the lane.
                axes=Matrix((tangent,normal,tangent.cross(normal))).transposed()
                emit(name+f'{i}_{j}','Block',mid+normal*1.45,axes,((b-a).length+.15,2.5,(pb-pa).length+.2))
    for key,width,depth in (('ascent_routes',35,1.8),('descent_routes',22,1.8),('exit_routes',23,2)):
        for route in manifest[key]:
            if key=='descent_routes' and manifest.get('route_seals'):
                lane(key+'_'+route['name']+'_Entrance',route['points'][:2],13,2.4)
                lane(key+'_'+route['name'],route['points'][1:],route['width'],2.4)
            else:
                lane(key+'_'+route['name'],route['points'],route.get('width',width),depth)
            if key=='ascent_routes' and manifest.get('route_seals'):
                for i,(aa,bb) in enumerate(zip(route['points'],route['points'][1:])):
                    a,b=Vector(aa),Vector(bb);delta=Vector((b.x-a.x,b.y-a.y,0));right=delta.normalized();up=Vector((0,0,1))
                    top=min(a.z,b.z)-1.0;bottom=6.8
                    center=(a+b)/2;center.z=(top+bottom)/2
                    emit('SEALED_ASCENT_'+route['name']+str(i),'Block',center,Matrix((right,up,right.cross(up))).transposed(),(delta.length+.8,top-bottom,35))
    for route in manifest['descent_routes']:tunnel('DESCENT_VAULT_'+route['name'],route['points'][1:],25,17)
    for route in manifest['exit_routes']:tunnel('ESCAPE_VAULT_'+route['name'],route['points'],27,18)
    for o in scene.objects:
        if o.type!='MESH':continue
        o['import_collision']='none';n=o.name
        if o.get('collision_role')!='solid':continue
        if o.get('cliff_points'):
            raw=o['cliff_points'];pts=[Vector(raw[i:i+3]) for i in range(0,len(raw),3)]
            lane(n,pts,28,pts[0].z-7);continue
        if n in ('VOLCANO_HollowRockShell','ISLAND_WeatheredShore') or n.startswith(('BOAT_A_Hull','BOAT_B_Hull')):
            o['import_collision']='precise';continue
        if n.startswith('CAVERN_CoverSpire') or 'WeatheredBluff' in n:
            o['import_collision']='hull';continue
        if o.get('native_ribbon') or 'SculptedVault' in n or 'NaturalTunnel' in n:continue
        if n.startswith(('CAVERN_Ceiling','CAVERN_Hanging','ORE_','WATER_','VOLCANO_Lava','COAST_','VAST_Ash','SHORE_Scrub')):continue
        if any(s in n for s in ('_Flute','_RoofImbrex','Amphora','_Rubble','Scree','Coping','RedDado','FrescoDado','RedPlaster','WeatheredRedDado','_Cornice','_ColumnCapital','_Capital','_PoolBorder','_AtriumPool','STREET_')):continue
        if o.get('native_arc'):
            r0,r1,z0,z1,a0,a1,_=o['native_arc'];scale=o.matrix_world.to_scale()
            radius=(r0+r1)/2;count=max(1,math.ceil(abs(a1-a0)*radius*abs(scale.x)/10))
            for i in range(count):
                a=a0+(a1-a0)*(i+.5)/count;da=(a1-a0)/count
                p=o.matrix_world@Vector((radius*math.cos(a),radius*math.sin(a),(z0+z1)/2))
                right=Vector((-math.sin(a),math.cos(a),0));up=Vector((0,0,1))
                emit(n+str(i),'Block',p,Matrix((right,up,right.cross(up))).transposed(),
                    (abs(da)*radius*abs(scale.x)+.05,(z1-z0)*abs(scale.z),(r1-r0)*abs(scale.x)))
            continue
        if o.get('native_shape'):
            lo=Vector([min(v.co[i] for v in o.data.vertices) for i in range(3)])
            hi=Vector([max(v.co[i] for v in o.data.vertices) for i in range(3)])
            scale=o.matrix_world.to_scale();size=[(hi[i]-lo[i])*abs(scale[i]) for i in range(3)]
            if max(size)<3.5:continue
            shape=o['native_shape'];axes=o.matrix_world.to_quaternion().to_matrix()
            if shape=='Ball':size=[v*.91 for v in size]
            if shape=='Cylinder':axes=Matrix((axes.col[2],axes.col[0],axes.col[1])).transposed();size=[size[2],size[0],size[1]]
            emit(n,shape,o.matrix_world@((lo+hi)/2),axes,size)
        elif 'Roof' in n:
            # Pitched slabs use their actual upper face, leaving the courtyard opening intact.
            for poly in o.data.polygons:
                if poly.normal.z<.5:continue
                vs=[o.matrix_world@o.data.vertices[i].co for i in poly.vertices]
                if len(vs)!=4:continue
                right=(vs[1]-vs[0]).normalized();back=(vs[-1]-vs[0]).normalized();up=back.cross(right)
                if up.z<0:up=-up
                emit(n,'Block',sum(vs,Vector())/4-up*.2,Matrix((right,up,right.cross(up))).transposed(),((vs[1]-vs[0]).length,.4,(vs[-1]-vs[0]).length))
    return rows
