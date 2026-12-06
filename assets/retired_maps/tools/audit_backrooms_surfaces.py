"""Find overlapping, similarly facing coplanar mesh polygons in world space."""
import bpy,math,json,time
from pathlib import Path
from collections import defaultdict,Counter
from mathutils import Vector,Matrix
start=time.time();groups=defaultdict(list);face_count=0
def world_frame(o):
    rotation=o.rotation_quaternion.to_matrix() if o.rotation_mode=='QUATERNION' else o.rotation_euler.to_matrix()
    frame=Matrix.Translation(o.location)@rotation.to_4x4()@Matrix.Diagonal((*o.scale,1))
    return world_frame(o.parent)@o.matrix_parent_inverse@frame if o.parent else frame
for o in bpy.context.scene.objects:
    if o.type!='MESH':continue
    frame=world_frame(o);normal_matrix=frame.to_3x3().inverted().transposed()
    for p in o.data.polygons:
        if p.area<.0005:continue
        n=(normal_matrix@p.normal).normalized();pts=[frame@o.data.vertices[i].co for i in p.vertices]
        plane=n.dot(pts[0]);axis=max(range(3),key=lambda a:abs(n[a]));other=[a for a in range(3) if a!=axis]
        key=tuple(round(v,5) for v in n)+(round(plane,3),)
        poly=[(v[other[0]],v[other[1]]) for v in pts]
        area=sum(poly[i][0]*poly[(i+1)%len(poly)][1]-poly[(i+1)%len(poly)][0]*poly[i][1] for i in range(len(poly)))/2
        if area<0:poly.reverse()
        bounds=(min(v[0] for v in poly),min(v[1] for v in poly),max(v[0] for v in poly),max(v[1] for v in poly))
        if abs(area)<.0005:continue
        groups[key].append((bounds,o.name,p.index,poly));face_count+=1
def overlap(subject,clip):
    out=subject
    for i,a in enumerate(clip):
        b=clip[(i+1)%len(clip)];old=out;out=[]
        if not old:break
        def side(p):return (b[0]-a[0])*(p[1]-a[1])-(b[1]-a[1])*(p[0]-a[0])
        prev=old[-1];sp=side(prev)
        for cur in old:
            sc=side(cur)
            if (sc>=0)!=(sp>=0):
                t=sp/(sp-sc);out.append((prev[0]+t*(cur[0]-prev[0]),prev[1]+t*(cur[1]-prev[1])))
            if sc>=0:out.append(cur)
            prev=cur;sp=sc
    return abs(sum(out[i][0]*out[(i+1)%len(out)][1]-out[(i+1)%len(out)][0]*out[i][1] for i in range(len(out)))/2) if len(out)>2 else 0
hits=[]
for key,items in groups.items():
    if len(items)<2:continue
    items.sort(key=lambda r:r[0][0]);active=[]
    for item in items:
        a,name,index,poly=item;active=[q for q in active if q[0][2]>a[0]+.0001]
        for other in active:
            b,oname,oi,opoly=other
            if min(a[3],b[3])-max(a[1],b[1])<=.0001:continue
            area=overlap(poly,opoly)
            if area>.001:hits.append({'a':name,'b':oname,'face_a':index,'face_b':oi,'area':round(area,5),'normal':key[:3],'plane':key[3]})
        active.append(item)
counts=Counter(tuple(sorted((h['a'],h['b']))) for h in hits)
result={'faces_examined':face_count,'overlaps':len(hits),'seconds':round(time.time()-start,2),'largest_pairs':[{'objects':k,'count':v} for k,v in counts.most_common(40)],'details':hits}
(Path('C:/Users/Aidan/Desktop/Cache Out/tools')/'backrooms-surface-audit.json').write_text(json.dumps(result,indent=2))
result={k:v for k,v in result.items() if k!='details'}
