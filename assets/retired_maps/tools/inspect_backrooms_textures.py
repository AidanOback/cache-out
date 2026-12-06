import bpy,json
from pathlib import Path
out=Path('C:/Users/Aidan/Desktop/Cache Out/assets/Backrooms_Textured')
palette={}; names={}
for o in bpy.context.scene.objects:
    if o.type not in {'MESH','FONT'} or o.name.startswith(('BR_','CO_')):continue
    for m in o.data.materials:
        if not m:continue
        key=tuple(round(float(c),5) for c in m.diffuse_color[:3])
        if key not in palette:palette[key]=len(palette)
        names.setdefault(key,[])
        if m.name not in names[key]:names[key].append(m.name)
rows=[{'index':i,'color':list(c),'names':names[c]} for c,i in palette.items()]
(out/'materials.json').write_text(json.dumps(rows,indent=2))
print(json.dumps(rows),flush=True)
