import bpy,json,numpy as np
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
ROOT=Path('C:/Users/Aidan/Desktop/Cache Out');OUT=ROOT/'assets/Backrooms_Textured'
current={o.name:o for o in bpy.context.scene.objects if o.type=='MESH' and o.name.startswith('BR_')}
with bpy.data.libraries.load(str(ROOT/'assets/Backrooms_Optimized/Backrooms_Optimized.blend'),link=False) as (src,dst):
    dst.objects=[n for n in src.objects if n.startswith('BR_')]
maximum=0;checks=0;max_reverse=0;count=0;errors=[]
fallbacks=0
def geometry(mesh):
    triangles=np.array([[tuple(mesh.vertices[i].co) for i in t.vertices] for t in mesh.loop_triangles],dtype=np.float64)
    return triangles,triangles.min(axis=1),triangles.max(axis=1)
def precise_near(point,geometry):
    # Blender's single-precision closest-point calculation is unstable for very
    # long, narrow trim triangles. Independently evaluate nearby faces in float64.
    tris,low,high=geometry;p=np.array(point,dtype=np.float64)
    tris=tris[np.all(low<=p+.001,axis=1)&np.all(high>=p-.001,axis=1)]
    if not len(tris):return float('inf')
    a,b,c=tris[:,0],tris[:,1],tris[:,2];ab=b-a;ac=c-a;ap=p-a
    normal=np.cross(ab,ac);n2=np.sum(normal*normal,axis=1);safe=np.maximum(n2,1e-30)
    v=np.sum(np.cross(ap,ac)*normal,axis=1)/safe
    w=np.sum(np.cross(ab,ap)*normal,axis=1)/safe
    inside=(v>=-1e-7)&(w>=-1e-7)&(v+w<=1+1e-7)&(n2>1e-28)
    distance=np.where(inside,np.abs(np.sum(ap*normal,axis=1))/np.sqrt(safe),np.inf)
    for first,last in [(a,b),(b,c),(c,a)]:
        edge=last-first;t=np.clip(np.sum((p-first)*edge,axis=1)/np.maximum(np.sum(edge*edge,axis=1),1e-30),0,1)
        distance=np.minimum(distance,np.linalg.norm(p-first-edge*t[:,None],axis=1))
    return float(distance.min())
for source in dst.objects:
    name=source.name
    if name not in current:name=name.rsplit('.',1)[0]
    target=current[name];old=source.data;new=target.data
    old.calc_loop_triangles();new.calc_loop_triangles();count+=len(new.loop_triangles)
    old_geometry,new_geometry=geometry(old),geometry(new)
    tree=BVHTree.FromPolygons([v.co for v in new.vertices],[t.vertices for t in new.loop_triangles],all_triangles=True)
    for tri in old.loop_triangles:
        if tri.area<1e-9:continue
        center=sum((old.vertices[i].co for i in tri.vertices),Vector())/3
        nearest=tree.find_nearest(center);error=nearest[3] if nearest else float('inf')
        if error>.001:error=precise_near(center,new_geometry);fallbacks+=1
        maximum=max(maximum,error);checks+=1
        if error>.001:errors.append((name,'missing surface',error))
    original_tree=BVHTree.FromPolygons([v.co for v in old.vertices],[t.vertices for t in old.loop_triangles],all_triangles=True)
    for tri in new.loop_triangles:
        if tri.area<1e-9:continue
        center=sum((new.vertices[i].co for i in tri.vertices),Vector())/3
        nearest=original_tree.find_nearest(center);error=nearest[3] if nearest else float('inf')
        if error>.001:error=precise_near(center,old_geometry);fallbacks+=1
        max_reverse=max(max_reverse,error);checks+=1
        if error>.001:errors.append((name,'added surface',error))
    for axis in range(3):
        for fn in [min,max]:
            error=abs(fn(v.co[axis] for v in old.vertices)-fn(v.co[axis] for v in new.vertices))
            checks+=1
            if error>.001:errors.append((name,'calibration bounds',error))
    assert len(new.loop_triangles)<20000
report={'passed':not errors,'checks':checks,'max_original_to_textured_distance':maximum,'max_textured_to_original_distance':max_reverse,
    'visual_chunks':len(current),'triangles':count,'double_precision_fallbacks':fallbacks,'failures':errors[:30]}
(OUT/'surface_validation.json').write_text(json.dumps(report,indent=2));print(json.dumps(report),flush=True)
assert not errors
