"""Subtract coplanar overlap with GEOS while preserving the surface union."""
import sys
from pathlib import Path
from collections import defaultdict
from mathutils import Vector
from mathutils.geometry import tessellate_polygon
sys.path.insert(0,str(Path(__file__).resolve().parent/'geometry_lib'))
from shapely import Polygon, union_all, constrained_delaunay_triangles

def clean(sources):
    occupied={}; output=defaultdict(lambda:([],[])); removed_area=0; touched=0
    def append(name,points,color,smooth):
        vertices,faces=output[name]; start=len(vertices); vertices.extend(points)
        faces.append((tuple(range(start,len(vertices))),color,smooth))
    order=sorted(sources,key=lambda n:(not any(w in n.lower() for w in ('floor main','ground slab','circulation','side strip')),n))
    for index,name in enumerate(order):
        if name.startswith('Skyline'):
            output[name]=sources[name]; continue
        if index%500==0: print('Surface cleanup',index,'/',len(order),flush=True)
        vertices,faces=sources[name]
        for indices,color,smooth in faces:
            face_points=[vertices[i] for i in indices]
            for triangle in tessellate_polygon([face_points]):
                triangle=[face_points[i] if isinstance(i,int) else i for i in triangle]
                normal=(triangle[1]-triangle[0]).cross(triangle[2]-triangle[0])
                if normal.length<1e-8: continue
                normal.normalize(); axis=max(range(3),key=lambda i:abs(normal[i]))
                if abs(normal[axis])<.99999:
                    append(name,triangle,color,smooth); continue
                other=[i for i in range(3) if i!=axis]; height=round(sum(p[axis] for p in triangle)/3,3)
                key=(axis,height,normal[axis]>0)
                coords=[(round(p[other[0]],3),round(p[other[1]],3)) for p in triangle]
                poly=Polygon(coords)
                if poly.area<1e-8: continue
                previous=occupied.get(key)
                remaining=poly.difference(previous) if previous is not None else poly
                overlap=poly.area-remaining.area
                if overlap>1e-5: touched+=1; removed_area+=overlap
                occupied[key]=union_all([previous,poly]) if previous is not None else poly
                clockwise=(coords[1][0]-coords[0][0])*(coords[2][1]-coords[0][1])-(coords[1][1]-coords[0][1])*(coords[2][0]-coords[0][0])<0
                for tri in constrained_delaunay_triangles(remaining).geoms:
                    xy=list(tri.exterior.coords)[:3]
                    ccw=(xy[1][0]-xy[0][0])*(xy[2][1]-xy[0][1])-(xy[1][1]-xy[0][1])*(xy[2][0]-xy[0][0])>0
                    if ccw==clockwise: xy.reverse()
                    points=[]
                    for x,y in xy:
                        p=Vector((0,0,0)); p[axis]=height; p[other[0]],p[other[1]]=x,y; points.append(p)
                    append(name,points,color,smooth)
    sources.clear(); sources.update(output)
    return dict(overlapping_triangles=touched,duplicate_surface_area=round(removed_area,4))
