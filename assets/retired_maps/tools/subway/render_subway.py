import bpy,sys
from pathlib import Path
OUT=Path(__file__).resolve().parents[2]/'assets/Abandoned_Subway'
bpy.ops.wm.open_mainfile(filepath=str(OUT/'Abandoned_Subway.blend'))
scene=bpy.context.scene
views=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else ['Upper','Platform','Train','Stair','Cutaway']
for name in views:
    for o in scene.objects:
        if o.name.startswith('ROOF_'):o.hide_render=name=='Cutaway'
    scene.camera=bpy.data.objects['CAM_'+name];scene.render.filepath=str(OUT/('Preview_'+name+'.png'))
    bpy.ops.render.render(write_still=True)
