"""Independent coplanar-overlap audit of the exported playable architecture."""
import bpy, sys, json
from pathlib import Path
from collections import defaultdict
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools/geometry_lib'))
from shapely import Polygon, union_all
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(root/'assets/city1_spaced.fbx'))
planes=defaultdict(list)
for obj in bpy.context.scene.objects:
    if obj.type!='MESH' or obj.name.startswith(('CITY SKYLINE','CITY GAMEPLAY','SPAWN','GLASS')): continue
    obj.data.calc_loop_triangles()
    for triangle in obj.data.loop_triangles:
        points=[obj.matrix_world@obj.data.vertices[i].co for i in triangle.vertices]
        normal=(points[1]-points[0]).cross(points[2]-points[0])
        if normal.length<1e-8: continue
        normal.normalize(); axis=max(range(3),key=lambda i:abs(normal[i]))
        if abs(normal[axis])<.99999: continue
        height=round(sum(p[axis] for p in points)/3,3); axes=[i for i in range(3) if i!=axis]
        polygon=Polygon([(round(p[axes[0]],3),round(p[axes[1]],3)) for p in points])
        if polygon.area>1e-8: planes[(axis,height,normal[axis]>0)].append(polygon)
overlaps=[]
for plane,polygons in planes.items():
    area=sum(p.area for p in polygons)-union_all(polygons).area
    if area>.02: overlaps.append((plane,area))
result=dict(planes=len(planes),overlapping_planes=overlaps,overlap_area=sum(row[1] for row in overlaps))
(root/'tools/city-surface-audit.json').write_text(json.dumps(result,indent=2))
print(json.dumps(result))
assert result['overlap_area'] < .1, 'Export still has visible coplanar overlap'
