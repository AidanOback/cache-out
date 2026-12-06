"""Re-export visuals using the already generated collision component cache."""
import bpy,json,math,sys,hashlib
from pathlib import Path
from collections import defaultdict,Counter
from mathutils import Matrix,Vector
ROOT=Path('C:/Users/Aidan/Desktop/Cache Out');OUT=ROOT/'assets/Backrooms_Optimized'
CONVERT=Matrix(((1,0,0),(0,0,1),(0,-1,0)))
def world(o):
    return Matrix.Translation(o.location)@o.rotation_euler.to_matrix().to_4x4()@Matrix.Diagonal((*o.scale,1))
def rounded(v):return [round(float(x),6) for x in v]
data=json.loads((OUT/'geometry.json').read_text());boxes=data['boxes'];cones=data['cones'];contained=2
with bpy.data.libraries.load(str(OUT/'Backrooms_Optimized.blend'),link=False) as (src,dst):dst.meshes=[name for name in src.meshes if name.startswith('CO_')]
cone_templates={m.name[3:].split('.')[0]:([v.co.copy() for v in m.vertices],[tuple(p.vertices) for p in m.polygons]) for m in dst.meshes}
for m in dst.meshes:bpy.data.meshes.remove(m)
for library in list(bpy.data.libraries):
    if Path(library.filepath).resolve()==(OUT/'Backrooms_Optimized.blend').resolve():bpy.data.libraries.remove(library)
source=(ROOT/'tools/optimize_backrooms.py').read_text();exec(source[source.index('scene=bpy.context.scene'):])
