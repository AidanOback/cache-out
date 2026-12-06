import bpy
from pathlib import Path
scene=bpy.context.scene;scene.camera=bpy.data.objects['CAM_07 Door interference']
for o in scene.objects:
    if o.type=='LIGHT' and (o.location-scene.camera.location).length>115:o.hide_render=True
scene.render.engine='CYCLES';scene.cycles.samples=16;scene.cycles.use_denoising=True
scene.render.resolution_x=1200;scene.render.resolution_y=760;scene.render.resolution_percentage=100
scene.render.filepath='C:/Users/Aidan/Desktop/Cache Out/assets/Backrooms_Optimized/doors_preview.png'
bpy.ops.render.render(write_still=True)
