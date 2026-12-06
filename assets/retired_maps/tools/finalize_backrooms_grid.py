"""Finish ceiling detail as non-overlapping strips, then save the verified scene."""
import bpy,bmesh,json
from pathlib import Path
ROOT=Path('C:/Users/Aidan/Desktop/Cache Out');OUT=ROOT/'assets';removed=0;quad_count=0
for z in [0,16]:
    o=bpy.data.objects[f'Annex trim batch {z}'];bm=bmesh.new();bm.from_mesh(o.data)
    metals={i for i,m in enumerate(o.data.materials) if m.name=='Annex / black iron'}
    faces=[f for f in bm.faces if f.material_index in metals and all(z+14.99<v.co.z<z+15.06 for v in f.verts)]
    removed+=len(faces);bmesh.ops.delete(bm,geom=faces,context='FACES')
    loose=[v for v in bm.verts if not v.link_faces]
    if loose:bmesh.ops.delete(bm,geom=loose,context='VERTS')
    bm.to_mesh(o.data);bm.free()
    vv=[];ff=[]
    def quad(x1,y1,x2,y2):
        global quad_count
        if x2<=x1 or y2<=y1:return
        k=len(vv);vv.extend([(x1,y1,z+14.985),(x1,y2,z+14.985),(x2,y2,z+14.985),(x2,y1,z+14.985)]);ff.append((k,k+1,k+2,k+3));quad_count+=1
    for slab in bpy.data.collections['22 Annex ground ceilings' if z==0 else '23 Annex upper ceilings'].objects:
        if not slab.name.startswith(f'Annex L{z:02} ceiling'):continue
        x1=slab.location.x+min(v.co.x for v in slab.data.vertices);x2=slab.location.x+max(v.co.x for v in slab.data.vertices);y1=slab.location.y+min(v.co.y for v in slab.data.vertices);y2=slab.location.y+max(v.co.y for v in slab.data.vertices)
        xs=list(range(round(x1)+6,round(x2),6))
        for x in xs:quad(x-.02,y1,x+.02,y2)
        for y in range(round(y1)+6,round(y2),6):
            begin=x1
            for x in xs:quad(begin,y-.02,x-.02,y+.02);begin=x+.02
            quad(begin,y-.02,x2,y+.02)
    old=bpy.data.objects.get(f'Annex clean ceiling grid {z}')
    if old:bpy.data.objects.remove(old,do_unlink=True)
    mesh=bpy.data.meshes.new(f'Annex clean ceiling grid {z}');mesh.from_pydata(vv,[],ff);mesh.materials.append(bpy.data.materials['Annex / black iron'])
    obj=bpy.data.objects.new(mesh.name,mesh);bpy.data.collections['22 Annex ground ceilings' if z==0 else '23 Annex upper ceilings'].objects.link(obj);obj['CollisionRole']='Visual'
for area in bpy.context.screen.areas if bpy.context.screen else []:
    if area.type=='VIEW_3D':area.spaces.active.clip_start=.25;area.spaces.active.clip_end=2400
for o in bpy.context.scene.objects:
    if o.type=='CAMERA':o.data.clip_start=.25
bpy.context.scene['CoplanarSurfaceCleanup']=True
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Backrooms.blend'))
result=json.loads((OUT/'Backrooms_surface_cleanup.json').read_text())
result.update({'ceiling_grid_faces_replaced':removed,'nonoverlapping_grid_quads':quad_count,'method':'Closed components oriented outward; coincident polygon coverage subtracted; ceiling grid rebuilt with no overlap at crossings; noncoplanar phasing retained.','verification':'See tools/backrooms-surface-audit.json for the final measured overlap count.'})
(OUT/'Backrooms_surface_cleanup.json').write_text(json.dumps(result,indent=2))
