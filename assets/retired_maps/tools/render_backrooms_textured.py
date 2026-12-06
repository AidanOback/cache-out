import bpy,sys
from pathlib import Path
OUT=Path('C:/Users/Aidan/Desktop/Cache Out/assets/Backrooms_Textured')
mode=sys.argv[sys.argv.index('--')+1] if '--' in sys.argv else 'doors'
scene=bpy.context.scene
scene.camera=bpy.data.objects[{'doors':'CAM_07 Door interference','furniture':'CAM_06 Furniture repository','interior':'CAM_02 Combat hall'}[mode]]
for c in bpy.data.collections:c.hide_render=False
for o in scene.objects:
    if o.type in {'MESH','FONT'}:o.hide_render=not o.name.startswith('BR_')
    if o.type=='LIGHT':o.hide_render=(o.location-scene.camera.location).length>115
scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=True
scene.render.resolution_x=1280;scene.render.resolution_y=900;scene.render.resolution_percentage=100
scene.render.filepath=str(OUT/(mode+'_preview.png'))
bpy.ops.render.render(write_still=True)
