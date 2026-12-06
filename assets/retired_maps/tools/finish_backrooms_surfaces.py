"""Remove coplanar overlap without removing intentional noncoplanar phasing."""
import bpy,bmesh,json,math,time
from pathlib import Path
from collections import defaultdict
from mathutils import Vector,Matrix
ROOT=Path('C:/Users/Aidan/Desktop/Cache Out');OUT=ROOT/'assets';start=time.time()
backup=OUT/'Backrooms_before_surface_cleanup.blend'
if not backup.exists():bpy.ops.wm.save_as_mainfile(filepath=str(backup),copy=True)
if bpy.context.scene.get('CoplanarSurfaceCleanup'):
    bpy.ops.wm.open_mainfile(filepath=str(backup))
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Backrooms.blend'))
for scene_update in bpy.data.scenes:
    for layer_update in scene_update.view_layers:layer_update.update()
# Every closed component gets outward normals; flat decal meshes keep their orientation.
meshes={o.data for o in bpy.context.scene.objects if o.type=='MESH'}
for mesh in meshes:
    bm=bmesh.new();bm.from_mesh(mesh);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(mesh);bm.free()
def ceiling_area():
    return sum(p.area for name in ['22 Annex ground ceilings','23 Annex upper ceilings'] for o in bpy.data.collections[name].objects if o.type=='MESH' for p in o.data.polygons if p.normal.z<-.9)
ceiling_before=ceiling_area()
def world_frame(o):
    rotation=o.rotation_quaternion.to_matrix() if o.rotation_mode=='QUATERNION' else o.rotation_euler.to_matrix()
    frame=Matrix.Translation(o.location)@rotation.to_4x4()@Matrix.Diagonal((*o.scale,1))
    return world_frame(o.parent)@o.matrix_parent_inverse@frame if o.parent else frame
def area(poly):return abs(sum(poly[i][0]*poly[(i+1)%len(poly)][1]-poly[(i+1)%len(poly)][0]*poly[i][1] for i in range(len(poly)))/2) if len(poly)>2 else 0
def half(poly,a,b,inside):
    out=[]
    if not poly:return out
    def side(p):return (b[0]-a[0])*(p[1]-a[1])-(b[1]-a[1])*(p[0]-a[0])
    prev=poly[-1];sp=side(prev);kp=sp>=-1e-8 if inside else sp<=1e-8
    for cur in poly:
        sc=side(cur);kc=sc>=-1e-8 if inside else sc<=1e-8
        if kc!=kp and abs(sp-sc)>1e-12:
            t=sp/(sp-sc);out.append((prev[0]+t*(cur[0]-prev[0]),prev[1]+t*(cur[1]-prev[1])))
        if kc:out.append(cur)
        prev=cur;sp=sc;kp=kc
    # Avoid zero edges left by intersections exactly at existing corners.
    cleaned=[]
    for p in out:
        if not cleaned or math.dist(p,cleaned[-1])>1e-7:cleaned.append(p)
    if len(cleaned)>1 and math.dist(cleaned[0],cleaned[-1])<1e-7:cleaned.pop()
    return cleaned
def subtract(subject,clip):
    inside=subject;outside=[]
    for i,a in enumerate(clip):
        b=clip[(i+1)%len(clip)];piece=half(inside,a,b,False)
        if area(piece)>1e-7:outside.append(piece)
        inside=half(inside,a,b,True)
        if not inside:break
    return outside
def clean(objects,world):
    groups=defaultdict(list);replacement={};objmap={o.name:o for o in objects};count=0
    for o in objects:
        frame=world_frame(o) if world else None; nm=frame.to_3x3().inverted().transposed() if world else None
        for p in o.data.polygons:
            n=(nm@p.normal).normalized() if world else p.normal.copy();points=[frame@o.data.vertices[i].co if world else o.data.vertices[i].co.copy() for i in p.vertices]
            if n.length<.1:continue
            plane=n.dot(points[0]);axis=max(range(3),key=lambda k:abs(n[k]));other=[i for i in range(3) if i!=axis];poly=[(v[other[0]],v[other[1]]) for v in points]
            signed=sum(poly[i][0]*poly[(i+1)%len(poly)][1]-poly[(i+1)%len(poly)][0]*poly[i][1] for i in range(len(poly)))/2
            if signed<0:poly.reverse()
            if abs(signed)<1e-7:continue
            bounds=(min(v[0] for v in poly),min(v[1] for v in poly),max(v[0] for v in poly),max(v[1] for v in poly))
            key=(o.name if not world else 'SCENE',)+tuple(round(v,5) for v in n)+(round(plane,3),)
            groups[key].append((bounds,o.name,p.index,poly,n,plane,axis,other))
    for key,items in groups.items():
        if len(items)<2:continue
        items.sort(key=lambda r:r[0][0]);active=[]
        for item in items:
            bounds,name,index,poly,n,plane,axis,other=item;active=[q for q in active if q[0][2]>bounds[0]+1e-6];pieces=[poly]
            for q in active:
                b,oname,oi,clip,*_=q
                if world and name==oname:continue # already resolved in local mesh pass
                if min(bounds[3],b[3])-max(bounds[1],b[1])<=1e-6:continue
                # Check actual overlap before cutting (bounding boxes alone are insufficient).
                intersect=poly
                for j,a in enumerate(clip):intersect=half(intersect,a,clip[(j+1)%len(clip)],True)
                if area(intersect)<=1e-6:continue
                updated=[]
                for piece in pieces:updated.extend(subtract(piece,clip))
                pieces=updated
                if not pieces:break
            if len(pieces)!=1 or abs(sum(area(p) for p in pieces)-area(poly))>1e-6:
                rebuilt=[]
                for piece in pieces:
                    vs=[]
                    for uv in piece:
                        v=Vector((0,0,0));v[other[0]]=uv[0];v[other[1]]=uv[1];v[axis]=(plane-n[other[0]]*uv[0]-n[other[1]]*uv[1])/n[axis];vs.append(v)
                    winding=sum((vs[i].cross(vs[(i+1)%len(vs)]) for i in range(len(vs))),Vector((0,0,0)))
                    if winding.dot(n)<0:vs.reverse()
                    if world:
                        inv=world_frame(objmap[name]).inverted();vs=[inv@v for v in vs]
                    rebuilt.append(vs)
                replacement[(name,index)]=rebuilt;count+=1
            active.append(item)
    names={name for name,index in replacement}
    for name in names:
        o=objmap[name];mesh=o.data
        if world and mesh.users>1:mesh=mesh.copy();o.data=mesh
        vv=[];ff=[];mi=[];smooth=[]
        for p in mesh.polygons:
            pieces=replacement.get((name,p.index))
            if pieces is None:pieces=[[mesh.vertices[i].co.copy() for i in p.vertices]]
            for piece in pieces:
                if len(piece)<3:continue
                k=len(vv);vv.extend(piece);ff.append(tuple(range(k,k+len(piece))));mi.append(p.material_index);smooth.append(p.use_smooth)
        mesh.clear_geometry();mesh.from_pydata(vv,[],ff)
        for p,i,s in zip(mesh.polygons,mi,smooth):p.material_index=i;p.use_smooth=s
        mesh.update()
    return count,len(names)
# Clean each instanced furniture mesh once before resolving scene-level coincidences.
unique=[];seen=set()
for o in bpy.context.scene.objects:
    if o.type=='MESH' and o.data not in seen:unique.append(o);seen.add(o.data)
local_count,local_objects=clean(unique,False)
for scene_update in bpy.data.scenes:
    for layer_update in scene_update.view_layers:layer_update.update()
world_count,world_objects=clean([o for o in bpy.context.scene.objects if o.type=='MESH'],True)
ceiling_after=ceiling_area()
assert ceiling_after>=ceiling_before*.995, ('Ceiling coverage changed',ceiling_before,ceiling_after)
for area_ui in bpy.context.screen.areas if bpy.context.screen else []:
    if area_ui.type=='VIEW_3D':area_ui.spaces.active.clip_start=.25;area_ui.spaces.active.clip_end=2400
for o in bpy.context.scene.objects:
    if o.type=='CAMERA':o.data.clip_start=.25
bpy.context.scene['CoplanarSurfaceCleanup']=True
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Backrooms.blend'))
result={'shared_mesh_faces_resolved':local_count,'shared_meshes_cleaned':local_objects,'scene_faces_resolved':world_count,'scene_meshes_cleaned':world_objects,'ceiling_area_before':ceiling_before,'ceiling_area_after':ceiling_after,'seconds':round(time.time()-start,2),'method':'Subtract coincident polygon coverage; retain noncoplanar prop intersections and the visible surface union. Correct closed-component normals.'}
(OUT/'Backrooms_surface_cleanup.json').write_text(json.dumps(result,indent=2))
