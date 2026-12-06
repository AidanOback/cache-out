"""Resolve the checked upper-office entrance and remove old trim across new gates."""
import bpy,json
from pathlib import Path
ROOT=Path('C:/Users/Aidan/Desktop/Cache Out');OUT=ROOT/'assets';data=json.loads((OUT/'Backrooms_layout.json').read_text())
assert bpy.context.scene.get('AnnexExpansionApplied')
removed=set();created=[]
def box(name,pos,size,material,collection,solid=True,role='Solid'):
    vv=[(x*size[0]/2,y*size[1]/2,z*size[2]/2) for x in [-1,1] for y in [-1,1] for z in [-1,1]]
    ff=[(2,6,4,0),(5,7,3,1),(4,5,1,0),(3,7,6,2),(1,3,2,0),(6,7,5,4)]
    m=bpy.data.meshes.new(name);m.from_pydata(vv,[],ff);m.materials.append(material);o=bpy.data.objects.new(name,m);collection.objects.link(o);o.location=pos;o['CollisionRole']=role if solid else 'Visual'
    if solid:created.append({'name':o.name,'position':list(pos),'size':list(size),'yaw':0,'role':role})
    return o
if not bpy.context.scene.get('UpperOfficeConnectionFixed'):
    for s in data['solids']:
        x,y,z=s['position'];w,d,h=s['size']
        if not s['name'].startswith('Annex boundary L16') or w>.8 or min(abs(x-130),abs(x-134))>.1:continue
        a=y-d/2;b=y+d/2
        if a>=-92 or b<=-108:continue
        o=bpy.data.objects[s['name']];mat=o.data.materials[0];coll=o.users_collection[0]
        removed.add(o.name);bpy.data.objects.remove(o,do_unlink=True)
        for aa,bb in [(a,min(b,-108)),(max(a,-92),b)]:
            if bb>aa:box('U02 retained doorway wall',(x,(aa+bb)/2,z),(w,bb-aa,h),mat,coll)
    wall=bpy.data.materials['Annex / nicotine wallpaper'];floor=bpy.data.materials['Annex / damp beige carpet'];ceiling=bpy.data.materials['Annex / acoustic fiber'];coll=bpy.data.collections['21 Annex upper structure']
    box('U02 corridor connection floor',(132,-100,15.65),(4,16,.7),floor,coll,role='Walkable');data['floors'].append({'level':16,'rect':[130,-108,134,-92]})
    for y in [-108,-92]:box('U02 corridor connection side',(132,y,23.5),(4,.7,15),wall,coll)
    box('U02 corridor connection ceiling',(132,-100,31.25),(4,16,.4),ceiling,bpy.data.collections['23 Annex upper ceilings'],False)
    # Remove cosmetic rail faces where the two new openings cross the batched wall trim.
    import bmesh
    o=bpy.data.objects['Annex trim batch 16'];bm=bmesh.new();bm.from_mesh(o.data)
    bad=[]
    for f in bm.faces:
        p=f.calc_center_median()
        if min(abs(p.x-130),abs(p.x-134))<.7 and -109<p.y<-91 and 16<p.z<30.9:bad.append(f)
    bmesh.ops.delete(bm,geom=bad,context='FACES');bm.to_mesh(o.data);bm.free()
    bpy.context.scene['UpperOfficeConnectionFixed']=True
# Existing long skirting strips must not visually span the carved annex gates.
for o in list(bpy.data.collections['02 Panelwork'].objects):
    for gate in data['annex']['openings']:
        z=gate['level'];vertical=gate['axis']=='Y';axis=o.location.x if vertical else o.location.y;along=o.location.y if vertical else o.location.x;length=o.dimensions.y if vertical else o.dimensions.x
        if z<=o.location.z<z+15 and abs(axis-gate['line'])<.6 and along+length/2>gate['start'] and along-length/2<gate['end']:
            removed.add(o.name);bpy.data.objects.remove(o,do_unlink=True);break
data['solids']=[s for s in data['solids'] if s['name'] not in removed]+created
data['annex']['upper_office_connection_fixed']=True
(OUT/'Backrooms_layout.json').write_text(json.dumps(data,indent=2))
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
result={'removed_crossing_geometry':len(removed),'new_solids':len(created),'saved':bpy.data.filepath}
