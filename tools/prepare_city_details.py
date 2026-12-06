"""Bake the requested city cleanup while preserving consolidated vertex palettes."""
import bpy, bmesh, json, sys
from pathlib import Path
from mathutils import Matrix, Vector
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'))
from city_surface_cleanup import clean
from city_expansion import build as expand_city
from city_prop_cleanup import clean as clean_props
ASSETS=Path('C:/Users/Aidan/Desktop/PVP Game Assets')
conversion=Matrix(((-1,0,0,0),(0,0,1,0),(0,1,0,0),(0,0,0,1)))
remove_words=['Interior crate','Interior desk','Road cover barrier','Spawn protection','Spawn sightline blocker',
              'Spawn pad label','Player sector sign','EXTRACT | solid cover','EXTRACT | curved cover curb',
              'EXTRACT | inner glass curb','EXTRACT | inner glass top cap','EXTRACT | glass top cap',
              'EXTRACT | glass frame upright','Extraction deck marking', 'Player identity fascia',
              'Case reinforced band', 'Case carry handle', 'Barrier yellow cap', 'Capture ground legend', ' storefront',
              ' entrance sign', ' mandatory sign', 'Street name plate', 'Street sign pole',
              'Worksite barricade','Barricade feet',' | Floor cornice']
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(ASSETS/'city1_before_optimization.fbx'))
regions={}; windows=[]; removed=[]; ball=None; walls=[]; frames=[]
source_manifest=json.loads((ASSETS/'city1_optimization_validation.json').read_text())['source_manifest']
car_parts=set()
def bounds(obj):
    points=[obj.matrix_world@Vector(p) for p in obj.bound_box]
    return tuple((min(p[i] for p in points),max(p[i] for p in points)) for i in range(3))
building_footprints=[bounds(o)[:2] for o in bpy.context.scene.objects if ' | Ground slab' in o.name]
building_footprints += [((x-(12 if i%2==0 else 13),x+(12 if i%2==0 else 13)),
                         (y-(13 if i%2==0 else 12),y+(13 if i%2==0 else 12)))
                        for i,(x,y) in enumerate(((96,88),(-88,96),(-96,-88),(88,-96)))]
lamp_parts=set()
for obj in bpy.context.scene.objects:
    if not obj.name.startswith('Streetlamp'): continue
    b=bounds(obj)
    if any(all(b[i][1]>f[i][0]-.3 and b[i][0]<f[i][1]+.3 for i in range(2)) for f in building_footprints):
        suffix=obj.name[obj.name.find('.'):] if '.' in obj.name else ''
        lamp_parts.update('Streetlamp '+kind+suffix for kind in ('pedestal','pole','arm','hood','luminous panel'))
for obj in bpy.context.scene.objects:
    if not obj.name.startswith('City car body'): continue
    color=obj.data.materials[0].diffuse_color
    if color[0] > .8 and .2 < color[1] < .8 and color[2] < .15:
        index=int(obj.name.split('.')[-1]) if '.' in obj.name else 0
        suffix=f'.{index:03}' if index else ''
        car_parts.update(['City car body'+suffix,'Car cabin'+suffix,'Car roof'+suffix])
        car_parts.update('Car tire'+(f'.{i:03}' if i else '') for i in range(index*4,index*4+4))
prop_parts,prop_validation=clean_props(bpy.context.scene.objects,bounds,building_footprints,car_parts|lamp_parts)
assert prop_validation['remaining_intersections']==0

def row(obj):
    low=Vector([min(v[i] for v in obj.bound_box) for i in range(3)])
    high=Vector([max(v[i] for v in obj.bound_box) for i in range(3)])
    frame=conversion@obj.matrix_world@Matrix.Translation((low+high)/2)
    scales=frame.to_scale(); size=[(high[i]-low[i])*abs(scales[i]) for i in range(3)]
    rotation=frame.to_3x3(); rotation.normalize()
    cf=[*frame.translation,*[rotation[r][c] for r in range(3) for c in range(3)]]
    return [obj.name,[round(x,6) for x in size],[round(x,6) for x in cf]],frame.inverted(),(high-low)/2
for obj in bpy.context.scene.objects:
    if obj.type!='MESH': continue
    delete=any(word in obj.name for word in remove_words) or obj.name in prop_parts or obj.name.startswith('CONSTRUCTION ')
    glass='Blue glazing' in obj.name or 'Shop window' in obj.name
    if delete or glass:
        data,inv,half=row(obj); regions[obj.name]=(inv,half)
        if delete: removed.append(obj.name)
        if 'Shop window' in obj.name: windows.append(data)
    if obj.name.startswith('WRECKING BALL | forged steel'): ball=row(obj)[0]
    if ' | Entry wall' in obj.name: walls.append(row(obj))
assert len(windows)==64 and ball
for wall,inv,half in walls:
    window=next((w for w in windows if w[0].split(' | ')[0]==wall[0].split(' | ')[0]
                 and all(abs((inv@Vector(w[2][:3]))[i]) <= half[i]+.4 for i in range(3))),None)
    assert window,wall[0]
    regions[wall[0]]=(inv,half); removed.append(wall[0])
    cf=wall[2]; basis=Matrix(((cf[3],cf[4],cf[5],cf[0]),(cf[6],cf[7],cf[8],cf[1]),(cf[9],cf[10],cf[11],cf[2]),(0,0,0,1)))
    normal=min(range(3),key=lambda i:wall[1][i]); up=2; width=1-normal
    # Source boxes use Blender-local Z for vertical height.
    center=inv@Vector(window[2][:3]); opening=sorted(window[1])
    left,right=center[width]-opening[-1]/2,center[width]+opening[-1]/2
    bottom,top=center[up]-opening[-2]/2,center[up]+opening[-2]/2
    rectangles=[(-half[width],left,-half[up],half[up]),(right,half[width],-half[up],half[up]),
                (left,right,-half[up],bottom),(left,right,top,half[up])]
    for i,(a,b,c,d) in enumerate(rectangles):
        if b-a<.001 or d-c<.001: continue
        size=list(wall[1]);size[width]=b-a;size[up]=d-c
        offset=Vector((0,0,0));offset[width]=(a+b)/2;offset[up]=(c+d)/2
        position=basis@offset
        frames.append([wall[0]+' Frame '+str(i),[round(x,6) for x in size],[*position,*cf[3:]]])
def geometry(obj):
    # The source generator wound many boxes inward. Closed meshes can recover
    # outward normals; culled boxes need the surviving faces oriented explicitly.
    bm=bmesh.new(); bm.from_mesh(obj.data)
    if all(edge.is_manifold for edge in bm.edges):
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bm.to_mesh(obj.data)
    elif len(obj.data.vertices)<=8:
        center=sum((v.co for v in bm.verts),Vector())/max(1,len(bm.verts))
        bm.normal_update()
        for face in bm.faces:
            if face.normal.dot(face.calc_center_median()-center)<0: face.normal_flip()
        bm.to_mesh(obj.data)
    bm.free()
    colors=[tuple(m.diffuse_color) for m in obj.data.materials]
    mirrored=obj.matrix_world.determinant()<0
    return ([obj.matrix_world@v.co for v in obj.data.vertices],
            [(tuple(reversed(p.vertices)) if mirrored else tuple(p.vertices),colors[p.material_index] if colors else (.5,.5,.5,1),p.use_smooth) for p in obj.data.polygons])

# Remove objects by source identity, never by an overlapping spatial volume.
sources={name:geometry(bpy.data.objects[name]) for names in source_manifest.values() for name in names
         if name not in regions and bpy.data.objects.get(name)}
floor_words=('ground slab','floor main room','floor left strip','floor right strip','floor front strip',
             'floor rear strip','floor stair','circular foundation','road surface','sidewalk','pavement',
             'promenade','civic plaza','arrival landing','open-air civic skydeck',
             'stair front circulation','stair rear circulation','stair side strip','switchback landing')
floor_names=[name for name in sources if any(word in name.lower() for word in floor_words)]
original_bounds={name:tuple((min(v[i] for v in sources[name][0]),max(v[i] for v in sources[name][0])) for i in range(3)) for name in floor_names}
wall_colors={name:tuple(bpy.data.objects[name].data.materials[0].diffuse_color) for name in regions if ' | Entry wall' in name}
prop_probes=[]
for name in removed:
    if not any(word in name for word in ('Interior crate','Interior desk','Road cover barrier','City car body','Spawn protection')): continue
    obj=bpy.data.objects[name]; points=[obj.matrix_world@Vector(p) for p in obj.bound_box]
    low=Vector([min(p[i] for p in points) for i in range(3)]); high=Vector([max(p[i] for p in points) for i in range(3)])
    for x in (.2,.5,.8):
        for y in (.2,.5,.8): prop_probes.append((name,Vector((low.x+(high.x-low.x)*x,low.y+(high.y-low.y)*y,low.z+.05))))
# The surface-revision export already culled floor faces under props. Recover
# only matching structural surfaces from the intact backup, retaining stairwells.
bpy.ops.wm.open_mainfile(filepath=str(ASSETS/'city1_before_surface_revision.blend'))
for obj in bpy.context.scene.objects:
    if obj.type=='FONT' and obj.name in sources:
        del sources[obj.name]; removed.append(obj.name)
restored=[]; floor_samples=[]
for name in floor_names:
    obj=bpy.data.objects.get(name)
    assert obj and obj.type=='MESH', ('Missing intact floor',name)
    data=geometry(obj)
    bounds=tuple((min(v[i] for v in data[0]),max(v[i] for v in data[0])) for i in range(3))
    assert max(abs(bounds[i][j]-original_bounds[name][i][j]) for i in range(2) for j in range(2)) < .6 and max(abs(bounds[2][j]-original_bounds[name][2][j]) for j in range(2)) < .6, ('Floor transform changed',name,bounds,original_bounds[name])
    def align_floor(point):
        point=point.copy()
        for axis in range(2):
            a,b=bounds[axis]; low,high=original_bounds[name][axis]
            point[axis]=low+(point[axis]-a)*(high-low)/(b-a)
        return point
    data=([align_floor(p) for p in data[0]],data[1])
    # Keep the structural foundation below the asphalt, with a real depth gap.
    if name=='CITY 01 | circular foundation':
        data=([Vector((p.x,p.y,min(p.z,-.35))) for p in data[0]],data[1])
    sources[name]=data; restored.append(name)
    # Sample every upward-facing source triangle, including former prop footprints.
    obj.data.calc_loop_triangles()
    for tri in obj.data.loop_triangles:
        points=[align_floor(obj.matrix_world@obj.data.vertices[i].co) for i in tri.vertices]
        normal=(points[1]-points[0]).cross(points[2]-points[0]).normalized()
        if normal.z > .99:
            point=sum(points,Vector())/3
            if name=='CITY 01 | circular foundation': point.z=min(point.z,-.35)
            floor_samples.append((name,point))
# Replace raised pavement boxes with flat, upward-facing surfaces. Clip them
# away from interiors and stop radial sidewalks before the circular traffic lane.
from shapely import Polygon, Point, box as rectangle, union_all, constrained_delaunay_triangles
footprints=union_all([rectangle(f[0][0]-.1,f[1][0]-.1,f[0][1]+.1,f[1][1]+.1) for f in building_footprints])
flattened=[]
for name in list(sources):
    if not any(word in name.lower() for word in ('sidewalk','block pavement')): continue
    verts,polys=sources[name]
    surface=Polygon([(v.x,v.y) for v in verts]).convex_hull.difference(footprints)
    if 'sidewalk' in name.lower(): surface=surface.intersection(Point(0,0).buffer(130,quad_segs=96))
    points=[]; faces=[]
    for tri in constrained_delaunay_triangles(surface).geoms:
        xy=list(tri.exterior.coords)[:3]
        if (xy[1][0]-xy[0][0])*(xy[2][1]-xy[0][1])-(xy[1][1]-xy[0][1])*(xy[2][0]-xy[0][0])<0: xy.reverse()
        start=len(points); points.extend(Vector((x,y,.025)) for x,y in xy)
        faces.append(((start,start+1,start+2),(.26,.3,.31,1),False))
    sources[name]=(points,faces); flattened.append(name); removed.append(name)
floor_samples=[r for r in floor_samples if r[0] not in flattened]
building_rows,building_windows,stair_checks,skyline_count=expand_city(sources,source_manifest,conversion)
# Frames are included in the same surface cleanup as their adjacent floors.
for name,size,cf in frames:
    basis=Matrix(((cf[3],cf[4],cf[5],cf[0]),(cf[6],cf[7],cf[8],cf[1]),(cf[9],cf[10],cf[11],cf[2]),(0,0,0,1)))
    frame=conversion.inverted()@basis
    from city_expansion import CUBE_FACES
    points=[frame@Vector((x*size[0]/2,y*size[1]/2,z*size[2]/2)) for x in (-1,1) for y in (-1,1) for z in (-1,1)]
    original=name.rsplit(' Frame ',1)[0]
    sources[name]=(points,[(face,wall_colors[original],False) for face in CUBE_FACES])
    for names in source_manifest.values():
        if original in names: names.append(name); break
from mathutils.bvhtree import BVHTree
floor_vertices=[]; floor_polygons=[]
for name in restored:
    if name in flattened: continue
    points,polygons=sources[name]; offset=len(floor_vertices)
    floor_vertices.extend(points); floor_polygons.extend(tuple(offset+i for i in p[0]) for p in polygons)
floor_tree=BVHTree.FromPolygons(floor_vertices,floor_polygons)
footprint_checks=0
for name,point in prop_probes:
    hit=floor_tree.ray_cast(point,Vector((0,0,-1)),10)
    if hit[0] is not None: floor_samples.append((name,hit[0])); footprint_checks+=1
assert footprint_checks > 500, ('Insufficient former-prop floor coverage',footprint_checks)
cleanup=clean(sources)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(ASSETS/'city1.fbx'))
anchors={o.name:o.matrix_world.translation.copy() for o in bpy.context.scene.objects if o.name.startswith('SPAWN')}
palette=bpy.data.materials.new('CityPalette')
palette.use_nodes=True
attribute=palette.node_tree.nodes.new('ShaderNodeVertexColor'); attribute.layer_name='Color'
palette.node_tree.links.new(attribute.outputs['Color'],palette.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
rebuilt=0
for name in source_manifest:
    if bpy.data.objects.get(name) is None:
        obj=bpy.data.objects.new(name,bpy.data.meshes.new(name)); bpy.context.collection.objects.link(obj)
for obj in list(bpy.context.scene.objects):
    if obj.type!='MESH': continue
    originals=source_manifest.get(obj.name,[])
    assert originals, ('Missing source identity',obj.name)
    vertices=[]; faces=[]; colors=[]; smooth=[]
    inverse=obj.matrix_world.inverted()
    for name in originals:
        if name not in sources: continue
        points,polygons=sources[name]; offset=len(vertices)
        vertices.extend(inverse@p for p in points)
        for indices,color,shading in polygons:
            faces.append(tuple(offset+i for i in indices)); colors.append(color); smooth.append(shading)
    mesh=bpy.data.meshes.new(obj.name+' Repaired')
    mesh.from_pydata(vertices,[],faces); mesh.materials.append(palette)
    layer=mesh.color_attributes.new(name='Color',type='FLOAT_COLOR',domain='CORNER')
    for polygon,color,shading in zip(mesh.polygons,colors,smooth):
        polygon.use_smooth=shading
        for index in polygon.loop_indices: layer.data[index].color=color
    obj.data=mesh; rebuilt+=1
    if not len(obj.data.polygons): bpy.data.objects.remove(obj,do_unlink=True)
for name in ['CITY GAMEPLAY GLASS READY','CITY GAMEPLAY DETAIL READY','CITY GAMEPLAY SURFACE READY','CITY GAMEPLAY URBAN READY','CITY GAMEPLAY REFINED READY','CITY GAMEPLAY SPACED READY']:
    bpy.ops.mesh.primitive_cube_add(size=.01,location=(0,0,-2))
    bpy.context.object.name=name
out=ROOT/'assets/city1_spaced.fbx'
bpy.ops.export_scene.fbx(filepath=str(out),object_types={'MESH'},add_leaf_bones=False,axis_forward='-Z',axis_up='Y',bake_anim=False)
def lua_row(r): return '{'+json.dumps(r[0])+',{'+','.join(map(str,r[1]))+'},{'+','.join(map(str,r[2]))+'}}'
lines=['-- Generated by tools/prepare_city_details.py from authored city geometry.','return {','Windows = {']
lines += [lua_row(r)+',' for r in windows]+['},','Frames = {']+[lua_row(r)+',' for r in frames]+['},','Removed = {']
lines += ['['+json.dumps(n)+'] = true,' for n in removed]+['},','Buildings = {']
lines += [lua_row(r)[:-1]+','+json.dumps(r[3])+'},' for r in building_rows]+['},','WreckingBall = '+lua_row(ball)+',','}']
(ROOT/'src/server/CityDetailData.luau').write_text('\n'.join(lines))
validation=dict(shop_windows=len(windows),removed_objects=len(removed),removed_car_parts=len(car_parts),
                rebuilt_groups=rebuilt,restored_floors=restored,bytes=out.stat().st_size,ball=ball,
                surface_cleanup=cleanup,building_parts=len(building_rows),building_windows=len(building_windows),skyline_buildings=skyline_count,
                removed_lamp_parts=len(lamp_parts),flattened_pavements=flattened,prop_cleanup=prop_validation)
(ROOT/'tools/city-detail-validation.json').write_text(json.dumps(validation,indent=2))
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=str(out))
for name,p in anchors.items(): assert (bpy.data.objects[name].matrix_world.translation-p).length<.001
assert all(o.data.color_attributes for o in bpy.context.scene.objects if o.type=='MESH' and 'FLOOR' in o.name)
from mathutils.bvhtree import BVHTree
vertices=[]; polygons=[]
for obj in bpy.context.scene.objects:
    if obj.type!='MESH': continue
    offset=len(vertices)
    vertices.extend(conversion@obj.matrix_world@v.co for v in obj.data.vertices)
    polygons.extend(tuple(offset+i for i in p.vertices) for p in obj.data.polygons)
tree=BVHTree.FromPolygons(vertices,polygons)
for row in windows+building_windows:
    name,size,cf=row[:3]
    axis=min(range(3),key=lambda i:size[i])
    normal=Vector((cf[3+axis],cf[6+axis],cf[9+axis]))
    center=Vector(cf[:3])
    distance=.12 if name.startswith('CITY TOWER') else 1.5
    hit=tree.ray_cast(center-normal*distance,normal,distance*2)
    assert hit[0] is None, ('Wall still covers shop window',name,hit[0])
print('All existing shop and new tower windows have clear openings through the architectural mesh')
for point,_ in stair_checks:
    point=conversion@point
    hit=tree.ray_cast(point+Vector((0,.02,0)),Vector((0,-1,0)),.04)
    assert hit[0] is not None, ('Missing tower tread',list(point))
    head=tree.ray_cast(point+Vector((0,.05,0)),Vector((0,1,0)),5.5)
    assert head[0] is None, ('Tower stair headroom blocked',list(point),head[0])
validation['tower_stair_checks']=len(stair_checks)
# Dense ground-floor samples catch missing faces beneath stairs and former props.
# Isolate upward floor faces: at the foot of a staircase its underside can
# coincide with the floor, and a two-sided BVH may otherwise return that face.
ground_polygons=[]
for indices in polygons:
    pts=[vertices[i] for i in indices]
    if min(p.y for p in pts)>.64 and max(p.y for p in pts)<.66:
        normal=(pts[1]-pts[0]).cross(pts[2]-pts[0])
        if normal.length>1e-8 and normal.normalized().y>.99: ground_polygons.append(indices)
ground_tree=BVHTree.FromPolygons(vertices,ground_polygons)
ground_checks=0
for footprint in building_footprints:
    for ix in range(1,10):
        for iy in range(1,10):
            x=footprint[0][0]+(footprint[0][1]-footprint[0][0])*ix/10
            y=footprint[1][0]+(footprint[1][1]-footprint[1][0])*iy/10
            hit=ground_tree.ray_cast(conversion@Vector((x,y,.67)),Vector((0,-1,0)),.05)
            assert hit[0] is not None and hit[1].y>.99, ('Ground floor exposes the road',x,y,hit)
            ground_checks+=1
validation['ground_floor_checks']=ground_checks
for name,point in floor_samples:
    point=conversion@point
    hit=tree.ray_cast(point+Vector((0,.02,0)),Vector((0,-1,0)),.04)
    assert hit[0] is not None, ('Missing restored floor surface',name,list(point))
validation['floor_surface_checks']=len(floor_samples)
validation['former_prop_footprint_checks']=footprint_checks
validation['meshes']=sum(o.type=='MESH' for o in bpy.context.scene.objects)
validation['triangles']=sum(len(o.data.loop_triangles) for o in bpy.context.scene.objects if o.type=='MESH')
(ROOT/'tools/city-detail-validation.json').write_text(json.dumps(validation,indent=2))
print('Restored floor surface checks passed:',len(floor_samples))
print(json.dumps(validation))
