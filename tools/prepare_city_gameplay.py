"""Remove baked glazing; native server panes supply transparent, breakable windows."""
import bpy, bmesh, json
from pathlib import Path
from mathutils import Matrix, Vector
root = Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath='C:/Users/Aidan/Desktop/PVP Game Assets/city1.fbx')
anchors={obj.name:obj.matrix_world.translation.copy() for obj in bpy.context.scene.objects if obj.name.startswith('SPAWN')}
manifest=json.loads(Path('C:/Users/Aidan/Desktop/PVP Game Assets/city1_collision_manifest.json').read_text())
panes=[]
for box in manifest['boxes']:
    if 'Blue glazing' not in box['name']: continue
    cf=box['cf']; frame=Matrix(((cf[3],cf[4],cf[5],cf[0]),(cf[6],cf[7],cf[8],cf[1]),(cf[9],cf[10],cf[11],cf[2]),(0,0,0,1)))
    panes.append((box['name'].split(' | ')[0],frame.inverted(),Vector(box['size'])/2))
removed=0
pane_counts={id(inv):0 for _,inv,_ in panes}
for obj in bpy.context.scene.objects:
    if obj.type != 'MESH' or 'FLOOR' not in obj.name: continue
    candidates=[(inv,half) for name,inv,half in panes if obj.name.startswith(name+' FLOOR')]
    bm=bmesh.new(); bm.from_mesh(obj.data)
    faces=[]
    for face in bm.faces:
        points=[obj.matrix_world@v.co for v in face.verts]
        points=[Vector((-w.x,w.z,w.y)) for w in points]
        for inv,half in candidates:
            if all(all(abs((inv@p)[i]) <= half[i]+.003 for i in range(3)) for p in points):
                faces.append(face); pane_counts[id(inv)]+=1; break
    removed+=len(faces)
    bmesh.ops.delete(bm,geom=faces,context='FACES'); bm.to_mesh(obj.data); bm.free()
assert all(count >= 4 for count in pane_counts.values()), sorted(pane_counts.values())
# A hidden marker allows runtime validation without relying on renamed model roots.
bpy.ops.mesh.primitive_cube_add(size=.01,location=(0,0,-2))
bpy.context.object.name='CITY GAMEPLAY GLASS READY'
out=root/'assets/city1_gameplay.fbx'
bpy.ops.export_scene.fbx(filepath=str(out),use_selection=False,object_types={'MESH'},add_leaf_bones=False,axis_forward='-Z',axis_up='Y',bake_anim=False)
(root/'tools/city-gameplay-validation.json').write_text(json.dumps(dict(removed_glass_triangles=removed,panes=len(panes),bytes=out.stat().st_size),indent=2))
print('Removed baked glass triangles',removed,'replacement FBX bytes',out.stat().st_size)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(out))
for name,position in anchors.items():
    assert (bpy.data.objects[name].matrix_world.translation-position).length < .001, name
floors=[o for o in bpy.context.scene.objects if o.type=='MESH' and 'FLOOR' in o.name]
assert all(len(o.data.color_attributes) for o in floors), 'Vertex palette missing from a building floor'
print('Round-trip verified',len(anchors),'spawn transforms and',len(floors),'building floor vertex palettes')
