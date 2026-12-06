import bpy
from mathutils import Vector
bpy.ops.wm.open_mainfile(filepath='C:/Users/Aidan/Desktop/PVP Game Assets/city1_before_surface_revision.blend')
for o in bpy.context.scene.objects:
 if ' | Ground slab' not in o.name: continue
 top=max((o.matrix_world@v.co).z for v in o.data.vertices)
 faces=[]
 for p in o.data.polygons:
  pts=[o.matrix_world@o.data.vertices[i].co for i in p.vertices]
  if min(v.z for v in pts)>top-.001: faces.append((pts[1]-pts[0]).cross(pts[2]-pts[0]).normalized().z)
 print(o.name, 'det',o.matrix_world.determinant(), 'top normals',faces)
