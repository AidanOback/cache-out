import bpy, json
from pathlib import Path
assets=Path('C:/Users/Aidan/Desktop/PVP Game Assets')
bpy.ops.wm.open_mainfile(filepath=str(assets/'city1_before_surface_revision.blend'))
names=['METRO MARKET | Ground slab','METRO MARKET | Floor main room','Continuous circular road surface','CITY 01 | circular foundation','City car body','Case reinforced band']
names += ['METRO MARKET | Floor cornice','METRO MARKET | Stair side strip','METRO MARKET | Window sill','CONSTRUCTION 1 closed structure','CONSTRUCTION 1 floor band']
for name in names:
    o=bpy.data.objects.get(name)
    print('SOURCE',name, o.type if o else None, list(o.matrix_world.translation) if o else None, list(o.dimensions) if o else None, len(o.data.polygons) if o and o.type=='MESH' else None)
